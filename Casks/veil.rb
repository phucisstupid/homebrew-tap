cask "veil" do
  version "1.8"
  sha256 "a65eec8751ce191b5f0fd30efcf01059f6393f670e917816b9b4f473cc270d6b"

  url "https://github.com/phucisstupid/veil/releases/download/v#{version}/Veil.zip"
  name "Veil"
  desc "Customizable desktop bar for AeroSpace"
  homepage "https://github.com/phucisstupid/veil"

  depends_on macos: :sonoma

  app "Veil.app"

  uninstall quit: "local.veil.Veil"

  caveats <<~EOS
    Install AeroSpace for workspace switching and automatic window spacing.
    Veil is ad-hoc signed and has no Apple notarization.
  EOS
end
