#!/usr/bin/env ruby
require "digest"
require "fileutils"
require "open3"
require "tmpdir"
require "yaml"

ROOT = File.expand_path("..", __dir__)
abort "Release archive checks require macOS" unless RUBY_PLATFORM.include?("darwin")

def run!(*command)
  stdout, stderr, status = Open3.capture3(*command)
  abort "#{command.join(' ')} failed:\n#{stdout}#{stderr}" unless status.success?
end

def load_workflow(filename, repo)
  workflow = YAML.safe_load(File.read(File.join(ROOT, ".github/workflows", filename)))
  cask_job = workflow.fetch("jobs").fetch("update-cask")
  sync = cask_job.fetch("steps").find { |step| step["name"] == "Sync cask with published release" }.fetch("run")
  resolve = cask_job.fetch("steps").find { |step| step["name"] == "Resolve release tag" }.fetch("run")
  events = workflow["on"] || workflow[true]
  abort "#{filename}: must support scheduled and manual runs" unless events["schedule"].any? && events.key?("workflow_dispatch")
  abort "#{filename}: must retain queued runs" unless workflow.dig("concurrency", "queue") == "max"
  abort "#{filename}: archive verification requires a macOS runner" unless cask_job["runs-on"].to_s.start_with?("macos-")
  abort "#{filename}: release downloads must target #{repo}" unless cask_job.dig("env", "GH_REPO") == repo
  abort "#{filename}: only manual inputs may supply the release tag" unless cask_job.dig("env", "RELEASE_TAG") == '${{ inputs.tag }}'
  [resolve, sync]
end

def archive(directory, app_name:, executable:, bundle_id:, zip_name:, version:, archs:, bad_signature: false)
  app = File.join(directory, "#{app_name}.app")
  FileUtils.mkdir_p(File.join(app, "Contents/MacOS"))
  plist = File.join(app, "Contents/Info.plist")
  File.write(plist, <<~PLIST)
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0"><dict>
    <key>CFBundleIdentifier</key><string>#{bundle_id}</string>
    <key>CFBundleExecutable</key><string>#{executable}</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>#{version}</string>
    </dict></plist>
  PLIST
  source = File.join(directory, "main.c")
  File.write(source, "int main(void) { return 0; }\n")
  binary = File.join(app, "Contents/MacOS", executable)
  if archs.length == 1
    run!("xcrun", "clang", "-arch", archs.first, source, "-o", binary)
  else
    slices = archs.map do |arch|
      slice = File.join(directory, "#{executable}-#{arch}")
      run!("xcrun", "clang", "-arch", arch, source, "-o", slice)
      slice
    end
    run!("xcrun", "lipo", "-create", *slices, "-output", binary)
  end
  run!("codesign", "--force", "--sign", "-", "--timestamp=none", app)
  File.write(plist, File.read(plist).sub(bundle_id, "#{bundle_id}.modified")) if bad_signature
  zip = File.join(directory, zip_name)
  run!("ditto", "-c", "-k", "--keepParent", app, zip)
  checksum = Digest::SHA256.file(zip).hexdigest
  File.write("#{zip}.sha256", "#{checksum}  #{File.basename(zip)}\n")
  checksum
end

def write_mock_gh(bin_dir, expected_repo)
  gh = File.join(bin_dir, "gh")
  File.write(gh, <<~MOCK)
    #!/usr/bin/env ruby
    require "fileutils"
    expected_repo = #{expected_repo.inspect}
    abort "Unexpected release repository" unless ENV["GH_REPO"] == expected_repo
    if ARGV == ["api", "--paginate", "repos/\#{expected_repo}/releases?per_page=100", "--jq", ".[] | select(.draft == false and .prerelease == false) | .tag_name"]
      puts ENV.fetch("LATEST_TAG")
      exit
    end
    abort "Unexpected gh request" unless ARGV[0] == "release" && ARGV[2] == ENV.fetch("RELEASE_TAG")
    case ARGV[1]
    when "view"
      puts %w[draft prerelease].include?(ENV["RELEASE_KIND"])
    when "download"
      destination = ARGV.fetch(ARGV.index("--dir") + 1)
      matches = ARGV.each_cons(2).select { |flag, _| flag == "--pattern" }
                    .map { |_, pattern| File.join(ENV.fetch("RELEASE_ASSETS"), pattern) }
                    .select { |path| File.file?(path) }
      abort "No matching release assets" if matches.empty?
      FileUtils.cp(matches, destination)
    else
      abort "Unexpected gh request"
    end
  MOCK
  File.chmod(0755, gh)
end

wink_resolve, wink_sync = load_workflow("update-cask.yml", "phucisstupid/wink")

total_resolutions = 0
total_cases = 0

Dir.mktmpdir("wink-release-test") do |directory|
  bin = File.join(directory, "bin")
  FileUtils.mkdir_p(bin)
  write_mock_gh(bin, "phucisstupid/wink")

  resolutions = [
    ["wink scheduled highest stable version", "", "v9.9.9\nv9.9.10\nv9.9.8\nv10.0.0-beta", "v9.9.10", true],
    ["wink manual tag", "v9.9.8", "v9.9.9", "v9.9.8", true],
    ["wink invalid manual tag", "main", "v9.9.9", nil, false],
    ["wink invalid latest tag", "", "v9.9.9-beta", nil, false]
  ]
  resolutions.each do |name, tag, latest, expected, success|
    environment = File.join(directory, "github-env")
    File.write(environment, "")
    env = { "PATH" => "#{bin}:#{ENV.fetch('PATH')}", "GH_REPO" => "phucisstupid/wink",
            "RELEASE_TAG" => tag, "LATEST_TAG" => latest, "GITHUB_ENV" => environment }
    stdout, stderr, status = Open3.capture3(env, "bash", "-c", wink_resolve)
    value = expected ? "RELEASE_TAG=#{expected}\n" : ""
    abort "FAIL: #{name}\n#{stdout}#{stderr}" unless status.success? == success && File.read(environment) == value
  end
  total_resolutions += resolutions.length

  fixtures = %w[good older intel bad-signature missing zip-only sha-only checksum].to_h do |name|
    path = File.join(directory, name)
    FileUtils.mkdir_p(path)
    [name, path]
  end
  common = { app_name: "Wink", executable: "Wink", bundle_id: "test.wink", zip_name: "Wink-macos-arm64.zip" }
  checksum = archive(fixtures["good"], **common, version: "9.9.9", archs: ["arm64"])
  archive(fixtures["older"], **common, version: "9.9.8", archs: ["arm64"])
  archive(fixtures["intel"], **common, version: "9.9.9", archs: ["x86_64"])
  archive(fixtures["bad-signature"], **common, version: "9.9.9", archs: ["arm64"], bad_signature: true)
  FileUtils.cp(File.join(fixtures["good"], "Wink-macos-arm64.zip"), fixtures["zip-only"])
  FileUtils.cp(File.join(fixtures["good"], "Wink-macos-arm64.zip.sha256"), fixtures["sha-only"])
  FileUtils.cp(Dir.glob(File.join(fixtures["good"], "*.zip*")), fixtures["checksum"])
  File.write(File.join(fixtures["checksum"], "Wink-macos-arm64.zip.sha256"), "#{'0' * 64}  Wink-macos-arm64.zip\n")

  base = File.read(File.join(ROOT, "Casks/wink.rb"))
             .sub(/^  version ".*"$/, '  version "9.9.8"')
             .sub(/^  sha256 ".*"$/, "  sha256 \"#{'a' * 64}\"")
  current = base.sub('  version "9.9.8"', '  version "9.9.9"').sub('a' * 64, checksum)
  cases = [
    ["wink publish sync", "good", "v9.9.9", base, current, true, "stable"],
    ["wink idempotent retry", "good", "v9.9.9", current, current, true, "stable"],
    ["wink older release", "older", "v9.9.8", current, current, true, "stable"],
    ["wink draft release", "missing", "v9.9.9", base, base, true, "draft"],
    ["wink prerelease", "missing", "v9.9.9", base, base, true, "prerelease"],
    ["wink missing assets", "missing", "v9.9.9", base, base, false, "stable"],
    ["wink missing checksum", "zip-only", "v9.9.9", base, base, false, "stable"],
    ["wink missing ZIP", "sha-only", "v9.9.9", base, base, false, "stable"],
    ["wink wrong checksum", "checksum", "v9.9.9", base, base, false, "stable"],
    ["wink wrong app version", "older", "v9.9.9", base, base, false, "stable"],
    ["wink wrong architecture", "intel", "v9.9.9", base, base, false, "stable"],
    ["wink bad signature", "bad-signature", "v9.9.9", base, base, false, "stable"]
  ]
  cases.each do |name, fixture, tag, source, expected, success, kind|
    Dir.mktmpdir("case-", directory) do |work|
      FileUtils.mkdir_p([File.join(work, "scripts"), File.join(work, "Casks")])
      FileUtils.cp(File.join(ROOT, "scripts/update-cask.rb"), File.join(work, "scripts"))
      cask = File.join(work, "Casks/wink.rb")
      File.write(cask, source)
      env = { "PATH" => "#{bin}:#{ENV.fetch('PATH')}", "GH_REPO" => "phucisstupid/wink", "RELEASE_TAG" => tag,
              "RELEASE_ASSETS" => fixtures.fetch(fixture), "RELEASE_KIND" => kind }
      stdout, stderr, status = Open3.capture3(env, "bash", "-c", wink_sync, chdir: work)
      abort "FAIL: #{name}\n#{stdout}#{stderr}" unless status.success? == success && File.read(cask) == expected
    end
  end
  total_cases += cases.length
end

[["nocaps", "NoCaps", "app.nocaps.NoCaps"], ["veil", "Veil", "local.veil.Veil"]].each do |slug, app_name, bundle_id|
  resolve, sync = load_workflow("update-#{slug}-cask.yml", "phucisstupid/#{slug}")
  Dir.mktmpdir("#{slug}-release-test") do |directory|
    bin = File.join(directory, "bin")
    FileUtils.mkdir_p(bin)
    write_mock_gh(bin, "phucisstupid/#{slug}")

    resolutions = [
      ["#{slug} scheduled highest stable version", "", "v2.2\nv2.1.1\nv2.3\nv3.0-beta", "v2.3", true],
      ["#{slug} scheduled three-part patch higher than two-part", "", "v2.2\nv2.2.1\nv2.1", "v2.2.1", true],
      ["#{slug} manual two-part tag", "v2.3", "v2.2", "v2.3", true],
      ["#{slug} manual three-part tag", "v2.2.1", "v2.2", "v2.2.1", true],
      ["#{slug} invalid manual tag", "main", "v2.3", nil, false],
      ["#{slug} invalid latest tag", "", "v2.3-beta", nil, false]
    ]
    resolutions.each do |name, tag, latest, expected, success|
      environment = File.join(directory, "github-env")
      File.write(environment, "")
      env = { "PATH" => "#{bin}:#{ENV.fetch('PATH')}", "GH_REPO" => "phucisstupid/#{slug}",
              "RELEASE_TAG" => tag, "LATEST_TAG" => latest, "GITHUB_ENV" => environment }
      stdout, stderr, status = Open3.capture3(env, "bash", "-c", resolve)
      value = expected ? "RELEASE_TAG=#{expected}\n" : ""
      abort "FAIL: #{name}\n#{stdout}#{stderr}" unless status.success? == success && File.read(environment) == value
    end
    total_resolutions += resolutions.length

    fixtures = %w[good older arm64-only wrong-id bad-signature missing zip-only sha-only checksum].to_h do |name|
      path = File.join(directory, name)
      FileUtils.mkdir_p(path)
      [name, path]
    end
    common = { app_name: app_name, executable: app_name, bundle_id: bundle_id, zip_name: "#{app_name}.zip" }
    checksum = archive(fixtures["good"], **common, version: "2.3", archs: %w[arm64 x86_64])
    archive(fixtures["older"], **common, version: "2.2", archs: %w[arm64 x86_64])
    archive(fixtures["arm64-only"], **common, version: "2.3", archs: ["arm64"])
    archive(fixtures["wrong-id"], **common, bundle_id: "com.example.Wrong", version: "2.3", archs: %w[arm64 x86_64])
    archive(fixtures["bad-signature"], **common, version: "2.3", archs: %w[arm64 x86_64], bad_signature: true)
    FileUtils.cp(File.join(fixtures["good"], "#{app_name}.zip"), fixtures["zip-only"])
    FileUtils.cp(File.join(fixtures["good"], "#{app_name}.zip.sha256"), fixtures["sha-only"])
    FileUtils.cp(Dir.glob(File.join(fixtures["good"], "*.zip*")), fixtures["checksum"])
    File.write(File.join(fixtures["checksum"], "#{app_name}.zip.sha256"), "#{'0' * 64}  #{app_name}.zip\n")

    base = File.read(File.join(ROOT, "Casks/#{slug}.rb"))
               .sub(/^  version ".*"$/, '  version "2.2"')
               .sub(/^  sha256 ".*"$/, "  sha256 \"#{'a' * 64}\"")
    current = base.sub('  version "2.2"', '  version "2.3"').sub('a' * 64, checksum)
    cases = [
      ["#{slug} publish sync", "good", "v2.3", base, current, true, "stable"],
      ["#{slug} idempotent retry", "good", "v2.3", current, current, true, "stable"],
      ["#{slug} older release", "older", "v2.2", current, current, true, "stable"],
      ["#{slug} draft release", "missing", "v2.3", base, base, true, "draft"],
      ["#{slug} prerelease", "missing", "v2.3", base, base, true, "prerelease"],
      ["#{slug} missing assets", "missing", "v2.3", base, base, false, "stable"],
      ["#{slug} missing checksum", "zip-only", "v2.3", base, base, false, "stable"],
      ["#{slug} missing ZIP", "sha-only", "v2.3", base, base, false, "stable"],
      ["#{slug} wrong checksum", "checksum", "v2.3", base, base, false, "stable"],
      ["#{slug} wrong app version", "older", "v2.3", base, base, false, "stable"],
      ["#{slug} non-universal architecture", "arm64-only", "v2.3", base, base, false, "stable"],
      ["#{slug} wrong bundle identifier", "wrong-id", "v2.3", base, base, false, "stable"],
      ["#{slug} bad signature", "bad-signature", "v2.3", base, base, false, "stable"]
    ]
    cases.each do |name, fixture, tag, source, expected, success, kind|
      Dir.mktmpdir("case-", directory) do |work|
        FileUtils.mkdir_p([File.join(work, "scripts"), File.join(work, "Casks")])
        FileUtils.cp(File.join(ROOT, "scripts/update-cask.rb"), File.join(work, "scripts"))
        cask = File.join(work, "Casks/#{slug}.rb")
        File.write(cask, source)
        env = { "PATH" => "#{bin}:#{ENV.fetch('PATH')}", "GH_REPO" => "phucisstupid/#{slug}", "RELEASE_TAG" => tag,
                "RELEASE_ASSETS" => fixtures.fetch(fixture), "RELEASE_KIND" => kind }
        stdout, stderr, status = Open3.capture3(env, "bash", "-c", sync, chdir: work)
        abort "FAIL: #{name}\n#{stdout}#{stderr}" unless status.success? == success && File.read(cask) == expected
      end
    end
    total_cases += cases.length
  end
end

puts "PASS: #{total_cases} release sync checks, #{total_resolutions} tag resolution checks, and workflow guards."
