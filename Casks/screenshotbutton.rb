cask "screenshotbutton" do
  version "0.0.9"
  sha256 "09191dedc4de3823d34b1a31caca14b6bdd476c62cb135b6ed2a88fedca7eabe"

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
