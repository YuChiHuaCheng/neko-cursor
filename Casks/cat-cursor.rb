cask "cat-cursor" do
  version "1.4.0"
  sha256 "02869b473eee720d9cf6fad6f19a6a94fa569d6b6290254a45a57710b87121e8"

  url "https://github.com/YuChiHuaCheng/neko-cursor/releases/download/v#{version}/NekoCursor-v#{version}-macOS-universal.dmg"
  name "NekoCursor"
  desc "Animated 3D sticker cat & French Bulldog mouse cursor for macOS (Apple Silicon & Intel)"
  homepage "https://github.com/YuChiHuaCheng/neko-cursor"

  depends_on macos: ">= :ventura"

  app "NekoCursor.app"

  zap trash: [
    "~/Library/Application Support/CatCursor",
    "~/Library/Preferences/com.catcursor.desktop.plist",
  ]
end
