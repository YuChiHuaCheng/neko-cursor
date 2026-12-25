cask "cat-cursor" do
  version "1.0.0"
  sha256 "55b1ae5e6b5451393429592f9a7e26ec338cbd2dc8fac85dff5b984b759651ff"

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
