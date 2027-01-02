#!/usr/bin/env ruby
require "json"
require "open3"
require "tmpdir"
require "rbconfig"

UPDATER = File.expand_path("update-cask.rb", __dir__)
OLD_SHA = "a" * 64
NEW_SHA = "b" * 64
BASE = [
  "# Keep this comment and every unrelated setting.",
  'cask "wink" do',
  '  version "1.9.9"',
  "  sha256 \"#{OLD_SHA}\"",
  '  url "https://github.com/phucisstupid/wink/releases/download/v#{version}/Wink-macos.zip"',
  '  depends_on macos: :ventura',
  '  app "Wink.app"',
  "end\n"
].join("\n")

NOCAPS_BASE = [
  "# Keep this comment and every unrelated setting.",
  'cask "nocaps" do',
  '  version "2.2"',
  "  sha256 \"#{OLD_SHA}\"",
  '  url "https://github.com/phucisstupid/nocaps/releases/download/v#{version}/NoCaps.zip"',
  '  depends_on macos: :ventura',
  '  app "NoCaps.app"',
  "end\n"
].join("\n")

def check(name, source, version, sha, expected, filename: "wink.rb", success: true)
  Dir.mktmpdir("cask-test") do |directory|
    path = File.join(directory, filename)
    File.write(path, source)
    stdout, stderr, status = Open3.capture3(RbConfig.ruby, UPDATER, version, sha, path)
    unless status.success? == success && File.read(path) == expected
      abort "FAIL: #{name}\n#{stdout}#{stderr}"
    end
  end
end

arm64 = BASE.sub("Wink-macos.zip", "Wink-macos-arm64.zip")
            .sub("  depends_on macos:", "  depends_on arch: :arm64\n  depends_on macos:")
updated = arm64.sub('  version "1.9.9"', '  version "1.10.0"').sub(OLD_SHA, NEW_SHA)
check("migrate URL, architecture, version and checksum together", BASE, "1.10.0", NEW_SHA, updated)
check("idempotent repeat", updated, "1.10.0", NEW_SHA, updated)
check("skip downgrade", updated, "1.9.9", OLD_SHA, updated)
check("skip downgrade before migration", BASE, "1.9.8", NEW_SHA, BASE)
check("repair same-version checksum", arm64, "1.9.9", NEW_SHA, arm64.sub(OLD_SHA, NEW_SHA))
check("migrate same-version release", BASE, "1.9.9", NEW_SHA, arm64.sub(OLD_SHA, NEW_SHA))

[
  ["invalid version", BASE, "1.10.0-beta", NEW_SHA],
  ["invalid checksum length", BASE, "1.10.0", "b" * 63],
  ["uppercase checksum", BASE, "1.10.0", "B" * 64],
  ["missing version", BASE.sub('  version "1.9.9"', ""), "1.10.0", NEW_SHA],
  ["missing checksum", BASE.sub("  sha256 \"#{OLD_SHA}\"", ""), "1.10.0", NEW_SHA],
  ["ambiguous version", BASE + "  version \"1.9.9\"\n", "1.10.0", NEW_SHA],
  ["ambiguous checksum", BASE + "  sha256 \"#{OLD_SHA}\"\n", "1.10.0", NEW_SHA],
  ["malformed extra version", "  version \"invalid\"\n" + BASE, "1.10.0", NEW_SHA],
  ["malformed extra checksum", "  sha256 \"invalid\"\n" + BASE, "1.10.0", NEW_SHA],
  ["unsupported archive", BASE.sub("Wink-macos.zip", "Other.zip"), "1.10.0", NEW_SHA],
  ["ambiguous URL", BASE + '  url "https://example.com/Other.zip"' + "\n", "1.10.0", NEW_SHA],
  ["unsupported architecture", arm64.sub("arch: :arm64", "arch: :intel"), "1.10.0", NEW_SHA],
  ["ambiguous architecture", arm64 + "  depends_on arch: :arm64\n", "1.10.0", NEW_SHA],
  ["missing macOS requirement", BASE.sub('  depends_on macos: :ventura', ""), "1.10.0", NEW_SHA]
].each do |name, source, version, sha|
  check(name, source, version, sha, source, success: false)
end

nocaps_updated = NOCAPS_BASE.sub('  version "2.2"', '  version "2.3"').sub(OLD_SHA, NEW_SHA)
nocaps_patch = NOCAPS_BASE.sub('  version "2.2"', '  version "2.2.1"').sub(OLD_SHA, NEW_SHA)
check("nocaps update two-part version", NOCAPS_BASE, "2.3", NEW_SHA, nocaps_updated, filename: "nocaps.rb")
check("nocaps update three-part patch version", NOCAPS_BASE, "2.2.1", NEW_SHA, nocaps_patch, filename: "nocaps.rb")
check("nocaps upgrade from three-part to two-part", nocaps_patch, "2.3", OLD_SHA,
      nocaps_updated.sub(NEW_SHA, OLD_SHA), filename: "nocaps.rb")
check("nocaps idempotent repeat", nocaps_updated, "2.3", NEW_SHA, nocaps_updated, filename: "nocaps.rb")
check("nocaps skip downgrade", nocaps_updated, "2.2.1", OLD_SHA, nocaps_updated, filename: "nocaps.rb")
check("nocaps repair same-version checksum", NOCAPS_BASE, "2.2", NEW_SHA,
      NOCAPS_BASE.sub(OLD_SHA, NEW_SHA), filename: "nocaps.rb")

[
  ["nocaps invalid version", NOCAPS_BASE, "2.3-beta", NEW_SHA],
  ["nocaps single-number version", NOCAPS_BASE, "2", NEW_SHA],
  ["nocaps unexpected arch constraint", NOCAPS_BASE.sub("  depends_on macos:", "  depends_on arch: :arm64\n  depends_on macos:"), "2.3", NEW_SHA],
  ["nocaps unsupported archive", NOCAPS_BASE.sub("NoCaps.zip", "Other.zip"), "2.3", NEW_SHA],
  ["nocaps missing macOS requirement", NOCAPS_BASE.sub('  depends_on macos: :ventura', ""), "2.3", NEW_SHA],
  ["unsupported cask name", NOCAPS_BASE.sub('cask "nocaps" do', 'cask "other" do'), "2.3", NEW_SHA]
].each do |name, source, version, sha|
  check(name, source, version, sha, source, filename: "nocaps.rb", success: false)
end

root = File.expand_path("..", __dir__)
veil = File.read(File.join(root, "Casks/veil.rb"))
           .sub(/^  version ".*"$/, '  version "1.8"')
           .sub(/^  sha256 ".*"$/, "  sha256 \"#{OLD_SHA}\"")
updated_veil = veil.sub('  version "1.8"', '  version "1.8.1"').sub(OLD_SHA, NEW_SHA)
check("veil patch update", veil, "1.8.1", NEW_SHA, updated_veil, filename: "veil.rb")
check("veil skip downgrade", updated_veil, "1.8", OLD_SHA, updated_veil, filename: "veil.rb")
wrong_url = veil.sub("Veil.zip", "NoCaps.zip")
check("veil wrong archive", wrong_url, "1.9", NEW_SHA, wrong_url, filename: "veil.rb", success: false)

renames = JSON.parse(File.read(File.join(root, "cask_renames.json")))
abort "Expected openaway -> wink rename entry" unless renames["openaway"] == "wink"
abort "Expected Casks/wink.rb to exist and Casks/openaway.rb to be removed" unless File.file?(File.join(root, "Casks/wink.rb")) && !File.exist?(File.join(root, "Casks/openaway.rb"))
abort "Expected Casks/nocaps.rb to exist" unless File.file?(File.join(root, "Casks/nocaps.rb"))

puts "PASS: 35 cask updater checks and cask rename migration."
