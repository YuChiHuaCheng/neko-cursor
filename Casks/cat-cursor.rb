cask "cat-cursor" do
  version "1.0.0"
  sha256 "888b393ef9dd48f5dec48a49ef1f8a0047a84b92de30b11b620511371f8ea513"

  url "https://github.com/YuChiHuaCheng/neko-cursor/releases/download/v#{version}/CatCursor-v#{version}-macOS-arm64.dmg"
  name "CatCursor"
  desc "Animated 3D sticker cat mouse cursor for macOS with live custom coat hot-reload"
  homepage "https://github.com/YuChiHuaCheng/neko-cursor"

  depends_on macos: ">= :sonoma"
  depends_on arch: :arm64

  app "CatCursor.app"

  zap trash: [
    "~/Library/Application Support/CatCursor",
    "~/Library/Preferences/com.catcursor.desktop.plist",
  ]
end
