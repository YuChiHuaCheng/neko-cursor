cask "cat-cursor" do
  version "1.0.0"
  sha256 "c0a4c0be300a045805a47031992e31b605a808bfa24565e3ee7d87190de59f28"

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
