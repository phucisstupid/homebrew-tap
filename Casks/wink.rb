cask "wink" do
  version "1.1.3"
  sha256 "b4aa7623d0bd903c34aa99dec12c6a48f46934d13d101d6f8661ed9f60276fe8"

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
