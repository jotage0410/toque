# Homebrew cask for Toque: the model kept in this repository.
#
# Homebrew only accepts apps that pass Gatekeeper, so this needs a notarized release (docs/releasing.md).
# Copy it to Casks/toque.rb in a tap (github.com/jotage0410/homebrew-tap) and install with
#   brew install --cask jotage0410/tap/toque
# After each release: scripts/update-cask.sh <version> <sha256 of the DMG from SHA256SUMS.txt>.
cask "toque" do
  version "0.1.0"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"

  url "https://github.com/jotage0410/toque/releases/download/v#{version}/Toque-#{version}.dmg"
  name "Toque"
  desc "Touch Bar customisation with themes, widgets and live integrations"
  homepage "https://jotage0410.github.io/toque/"

  livecheck do
    url :url
    strategy :github_latest
  end

  # Sparkle updates the app by itself once the release feed is on.
  auto_updates true
  # Keep in step with LSMinimumSystemVersion (MACOSX_DEPLOYMENT_TARGET), today macOS 12.
  depends_on macos: ">= :monterey"

  app "Toque.app"

  uninstall quit: "io.github.jotage0410.Toque"

  zap trash: [
    "~/Library/Application Support/Toque",
    "~/Library/Caches/io.github.jotage0410.Toque",
    "~/Library/HTTPStorages/io.github.jotage0410.Toque",
    "~/Library/HTTPStorages/io.github.jotage0410.Toque.binarycookies",
    "~/Library/Preferences/io.github.jotage0410.Toque.plist",
    "~/Library/Saved Application State/io.github.jotage0410.Toque.savedState",
  ]
end
