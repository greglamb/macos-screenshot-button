cask "screenshotbutton" do
  version "0.0.11"
  sha256 "b958905e2cbcd95267072a80446c89c21607f74c0997b3dc48dc8faa4e694fe9"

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
