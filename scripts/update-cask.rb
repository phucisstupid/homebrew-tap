require "rubygems"

version, checksum, path = ARGV
abort "Usage: ruby scripts/update-cask.rb VERSION SHA256 CASK_PATH" unless ARGV.length == 3
abort "Invalid SHA256" unless checksum.match?(/\A[a-f0-9]{64}\z/)

contents = File.read(path)
cask_names = contents.scan(/^cask "([a-z0-9_-]+)" do$/)
abort "Expected one cask stanza" unless cask_names.length == 1
cask_name = cask_names.first.first

case cask_name
when "wink"
  version_regex = /\d+\.\d+\.\d+/
  url_pattern = /^  url "https:\/\/github\.com\/phucisstupid\/wink\/releases\/download\/v#\{version\}\/Wink-macos(?:-arm64)?\.zip"$/
  label = "Wink"
when "nocaps"
  version_regex = /\d+\.\d+(?:\.\d+)?/
  url_pattern = /^  url "https:\/\/github\.com\/phucisstupid\/nocaps\/releases\/download\/v#\{version\}\/NoCaps\.zip"$/
  label = "NoCaps"
when "veil"
  version_regex = /\d+\.\d+(?:\.\d+)?/
  url_pattern = /^  url "https:\/\/github\.com\/phucisstupid\/veil\/releases\/download\/v#\{version\}\/Veil\.zip"$/
  label = "Veil"
else
  abort "Unsupported cask: #{cask_name}"
end

abort "Invalid release version" unless version.match?(/\A#{version_regex}\z/)

version_line = /^  version "(#{version_regex})"$/
versions = contents.scan(version_line)
checksums = contents.scan(/^  sha256 "([a-f0-9]{64})"$/)
abort "Expected one version and SHA256 stanza" unless versions.length == 1 && checksums.length == 1 &&
  contents.scan(/^[ \t]*version\b/).length == 1 && contents.scan(/^[ \t]*sha256\b/).length == 1
abort "Expected one supported release URL" unless contents.scan(url_pattern).length == 1 &&
  contents.scan(/^[ \t]*url\b/).length == 1
architectures = contents.scan(/^[ \t]*depends_on[ \t]+arch:.*$/)
if cask_name == "wink"
  abort "Unexpected architecture requirement" unless architectures.empty? || architectures == ["  depends_on arch: :arm64"]
else
  abort "Unexpected architecture requirement" unless architectures.empty?
end
abort "Expected one macOS requirement" unless contents.scan(/^  depends_on macos:.*$/).length == 1

if Gem::Version.new(version) < Gem::Version.new(versions.first.first)
  puts "Skipping older release #{version}"
  exit
end

updated = contents.sub(version_line, "  version \"#{version}\"")
                  .sub(/^  sha256 "[a-f0-9]{64}"$/, "  sha256 \"#{checksum}\"")
if cask_name == "wink"
  updated = updated.sub(url_pattern) { |url| url.sub("Wink-macos.zip", "Wink-macos-arm64.zip") }
  if architectures.empty?
    updated = updated.sub(/^  depends_on macos:/, "  depends_on arch: :arm64\n  depends_on macos:")
  end
end

if updated == contents
  puts "Cask is already current"
else
  File.write(path, updated)
  puts "Updated #{label} cask to #{version}"
end
