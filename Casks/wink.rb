cask "wink" do
  version "1.0.0"
  sha256 "94f8445ca928cfa5de300a7fb5d038f54cc341e37ce63a88e23926e37c2f2fff"

  url "https://github.com/phucisstupid/wink/releases/download/v#{version}/Wink-macos-arm64.zip"
  name "Wink"
  desc "Native screen break and wellness reminders"
  homepage "https://github.com/phucisstupid/wink"

  depends_on arch: :arm64
  depends_on macos: :ventura

  app "Wink.app"

  caveats <<~EOS
    Wink is ad-hoc signed and not notarized.
    If macOS blocks it, open System Settings > Privacy & Security and choose Open Anyway.
  EOS
end
