class SoftwareAiFactory < Formula
  desc "Bootstrap and check projects for Codex, Claude Code and OpenCode"
  homepage "https://softwareaifactory.sh/"
  version "0.3.0"
  license "MIT"

  on_macos do
    on_arm do
      url "https://github.com/anoop2811/software-factory-template/releases/download/v#{version}/factory-bootstrap-v#{version}-darwin-arm64", using: :nounzip
      sha256 "524b2cb76c81db4bd7d60900918f925ef9df7b48acf4451c85160e16f2fcc46a"
    end
    on_intel do
      url "https://github.com/anoop2811/software-factory-template/releases/download/v#{version}/factory-bootstrap-v#{version}-darwin-amd64", using: :nounzip
      sha256 "47e86b254cbcf2aacb7cae60f8931edccd5c77cc0afff6d4e6e261e2ac50f74a"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/anoop2811/software-factory-template/releases/download/v#{version}/factory-bootstrap-v#{version}-linux-arm64", using: :nounzip
      sha256 "29b7b6b7283c97f8cf5348131c39da34f0d0f1016ae50579b53c197994c905f6"
    end
    on_intel do
      url "https://github.com/anoop2811/software-factory-template/releases/download/v#{version}/factory-bootstrap-v#{version}-linux-amd64", using: :nounzip
      sha256 "33d7d28d71cd6217cd9be20ccfda5aba3bee65206878e3b35d2f637a434fe5bb"
    end
  end

  depends_on "gh"

  def install
    bin.install File.basename(stable.url) => "factory"
  end

  test do
    assert_match "factory <command>", shell_output("#{bin}/factory help")
    assert_match "Default: v#{version}", shell_output("#{bin}/factory init --help")
    refute_path_exists testpath/"factory.yaml"
  end
end
