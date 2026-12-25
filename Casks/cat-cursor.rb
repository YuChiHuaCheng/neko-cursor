cask "cat-cursor" do
  version "1.0.0"
  sha256 "b3651be8822f0b098336f1363c43482eaaa9a1be737fc99400a30535162e51c7"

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
