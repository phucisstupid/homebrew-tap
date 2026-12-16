cask "wink" do
  version "1.1.0"
  sha256 "d30d9174c32a6dc6cf88d939f07d995aa978a1e6a04229fbe6550d982a1fa399"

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
