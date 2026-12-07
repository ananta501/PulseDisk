cask "pulsedisk" do
  version "1.0.2"
  sha256 "14976db68def83ba3fdd60413584d0cffcc3b32637845ac0b95495f2baf6d793"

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
