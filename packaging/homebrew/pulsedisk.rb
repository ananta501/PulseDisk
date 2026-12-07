cask "pulsedisk" do
  version "1.0.1"
  sha256 "08ac4d74fb55a78172200eaf8060bc2701193333c75ee096f7b87b53f1fa3ec8"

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
