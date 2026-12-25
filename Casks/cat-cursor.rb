cask "cat-cursor" do
  version "1.0.0"
  sha256 "9108006fdd7ab1b3782ce9af192d3e752b0d9452772a5107ae142d6b0c1ef817"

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
