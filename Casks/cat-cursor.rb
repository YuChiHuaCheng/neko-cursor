cask "cat-cursor" do
  version "1.0.0"
  sha256 "ea92a49cda905a3dff4fdb5b24b7b81ee5cc4c63f1cf006fc7e3d41cbd71c66a"

  url "https://github.com/YuChiHuaCheng/neko-cursor/releases/download/v#{version}/CatCursor-v#{version}-macOS-universal.dmg"
  name "CatCursor"
  desc "Animated 3D sticker cat mouse cursor for macOS (Apple Silicon & Intel) with live custom coat hot-reload"
  homepage "https://github.com/YuChiHuaCheng/neko-cursor"

  depends_on macos: ">= :ventura"

  app "CatCursor.app"

  zap trash: [
    "~/Library/Application Support/CatCursor",
    "~/Library/Preferences/com.catcursor.desktop.plist",
  ]
end
