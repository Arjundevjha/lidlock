cask "lidlock" do
  version "1.0.0"
  sha256 :no_check

  url "https://github.com/Arjundevjha/lidlock/releases/download/v#{version}/LidLock.zip"
  name "LidLock"
  desc "Menu bar utility to force macOS to stay awake even with the lid closed"
  homepage "https://github.com/Arjundevjha/lidlock"

  depends_on macos: ">= :ventura"

  app "LidLock.app"

  postflight do
    system_command "/usr/bin/xattr",
                   args: ["-r", "-d", "com.apple.quarantine", "#{appdir}/LidLock.app"],
                   must_succeed: false
  end

  uninstall quit:   "com.lidlock.app",
            script: {
              executable:   "/usr/bin/pmset",
              args:         ["-a", "disablesleep", "0"],
              sudo:         true,
              must_succeed: false,
            },
            delete: [
              "/usr/local/bin/lidlock-helper",
              "/etc/sudoers.d/lidlock",
            ]

  caveats <<~EOS
    Open LidLock from Applications and click "Grant Sleep Permission…" in the menu bar
    to complete the one-time administrator setup for lid-closed sleep.
  EOS
end
