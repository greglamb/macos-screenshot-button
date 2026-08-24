cask "screenshotbutton" do
  version "0.0.10"
  sha256 "87bf6753945a0cd7a85ad1be58046bdbd4a8830d5b0972b0736ee3d522ee505e"

  url "https://github.com/greglamb/macos-screenshot-button-app/releases/download/v#{version}/ScreenshotButton-#{version}.dmg"
  name "ScreenshotButton"
  desc "Menu bar app for window, area, and full-screen shots to Preview, a folder, or the clipboard"
  homepage "https://github.com/greglamb/macos-screenshot-button-app"

  depends_on macos: ">= :sonoma"

  app "ScreenshotButton.app"

  zap trash: [
    "~/Library/Preferences/dev.greglamb.ScreenshotButton.plist",
  ]
end
