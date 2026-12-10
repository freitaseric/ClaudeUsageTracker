cask "claude-usage-tracker" do
  version "1.0"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"

  url "https://github.com/freitaseric/ClaudeUsageTracker/releases/download/v#{version}/ClaudeUsageTracker-#{version}.zip"
  name "Claude Usage Tracker"
  desc "Menu bar app that tracks your Claude usage limits"
  homepage "https://freitaseric.github.io/ClaudeUsageTracker/"

  app "ClaudeUsageTracker.app"

  # O app não é notarizado pela Apple (sem Apple Developer Program).
  # Remove a quarentena para que o Gatekeeper não bloqueie a abertura.
  postflight do
    system_command "/usr/bin/xattr",
                   args: ["-dr", "com.apple.quarantine", "#{appdir}/ClaudeUsageTracker.app"],
                   must_succeed: false
  end

  zap trash: [
    "~/Library/Application Support/ClaudeUsageTracker",
    "~/Library/Preferences/com.freitaseric.ClaudeUsageTracker.plist",
  ]

  caveats <<~EOS
    #{token} não é assinado/notarizado pela Apple. A quarentena do macOS é
    removida na instalação; revise o código-fonte em
    https://github.com/freitaseric/ClaudeUsageTracker antes de instalar.
  EOS
end
