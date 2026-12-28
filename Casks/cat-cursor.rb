cask "cat-cursor" do
  version "1.3.0"
  sha256 "377aa60f58f5f740273c8e8699629861dd9c29e268676db11ef2440ca14c8899"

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
