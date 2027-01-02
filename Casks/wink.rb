cask "wink" do
  version "1.1.4"
  sha256 "486241d42046704dba987a12f6503c4ff50d51c880974fa1920389f7dd5da22c"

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
