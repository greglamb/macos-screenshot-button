cask "screenshotbutton" do
  version "0.0.12"
  sha256 "9cadf6a2f34081c881b76eac56010e41b82dbb6d8488d79c389fe6300592b7fb"

  url "https://github.com/greglamb/macos-screenshot-button-app/releases/download/v#{version}/ScreenshotButton-#{version}.dmg"
  name "ScreenshotButton"
  desc "Menu bar app for window, area, and full-screen shots to Preview, a folder, or the clipboard"
  homepage "https://github.com/greglamb/macos-screenshot-button-app"

  depends_on macos: :sonoma

  app "ScreenshotButton.app"

  zap trash: [
    "~/Library/Preferences/dev.greglamb.ScreenshotButton.plist",
  ]
end
