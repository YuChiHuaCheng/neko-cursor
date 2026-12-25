cask "cat-cursor" do
  version "1.0.0"
  sha256 "5f51085f66dccc13006b0dbbb75e11f398954f18d5c10a48eb9187ad835c3cd5"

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
