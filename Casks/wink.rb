cask "wink" do
  version "1.1.1"
  sha256 "5f6bef6d585900c860fcc4a10ef02e6b658b616cf3a27394094cdece2ce90500"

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
