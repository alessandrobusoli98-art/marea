cask "marea" do
  version "1.1"
  sha256 "065fc1b50f14fca7a7d89cc200bf54f856d56449d0683fc62280e98bc8b8938b"

  url "https://github.com/alessandrobusoli98-art/marea/releases/download/v#{version}/Marea-#{version}.dmg"
  name "Marea"
  desc "Edge panel showing AI usage limits and credits"
  homepage "https://github.com/alessandrobusoli98-art/marea"

  depends_on macos: ">= :tahoe"
  depends_on arch: :arm64

  app "Marea.app"

  uninstall quit: "com.raiseyouraudience.marea"
  zap trash: "~/Library/Preferences/com.raiseyouraudience.marea.plist"
end
