cask "pulsedisk" do
  version "1.0.3"
  sha256 "1daa4e4152e1d6c8e7b087bf859ade0f0553b14206f67f88943a05d9da63bb3a"

  url "https://github.com/ananta501/PulseDisk/releases/download/v#{version}/PulseDisk-#{version}-AppleSilicon-macOS.dmg"
  name "PulseDisk"
  desc "Free, open-source native macOS SSD S.M.A.R.T. health, lifespan & speed utility for Apple Silicon"
  homepage "https://github.com/ananta501/PulseDisk"

  depends_on arch: :arm64
  depends_on macos: ">= :ventura"

  app "PulseDisk.app"

  zap trash: [
    "~/Library/Application Support/PulseDisk",
    "~/Library/Caches/com.local.pulsedisk",
    "~/Library/Preferences/com.local.pulsedisk.plist",
  ]
end
