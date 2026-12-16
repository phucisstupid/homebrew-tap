cask "nocaps" do
  version "2.1.1"
  sha256 "c84e34c217355cb9fa5d1af2137a5a3a10b840a345b49bcffeafdf6dce1deaa8"

  url "https://github.com/phucisstupid/nocaps/releases/download/v#{version}/NoCaps.zip"
  name "NoCaps"
  desc "Tap Caps Lock for Escape, hold it for Control"
  homepage "https://github.com/phucisstupid/nocaps"

  depends_on macos: :ventura

  app "NoCaps.app"

  uninstall quit: "app.nocaps.NoCaps",
            login_item: "NoCaps"
end
