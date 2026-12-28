cask "cat-cursor" do
  version "1.3.0"
  sha256 "7233381425a54474ea5b23da4b698b21abe84b4e12106da008b5f9ae343f7590"

  url "https://github.com/YuChiHuaCheng/neko-cursor/releases/download/v#{version}/NekoCursor-v#{version}-macOS-universal.dmg"
  name "NekoCursor"
  desc "Animated 3D sticker cat mouse cursor for macOS (Apple Silicon & Intel) with live custom coat hot-reload"
  homepage "https://github.com/YuChiHuaCheng/neko-cursor"

  depends_on macos: ">= :ventura"

  app "NekoCursor.app"

  zap trash: [
    "~/Library/Application Support/CatCursor",
    "~/Library/Preferences/com.catcursor.desktop.plist",
  ]
end
