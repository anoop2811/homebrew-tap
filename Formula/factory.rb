class Factory < Formula
  desc "Bootstrap and check projects for Codex, Claude Code and OpenCode"
  homepage "https://softwareaifactory.sh/"
  license "MIT"

  depends_on "gh"

  on_macos do
    on_arm do
      url "https://github.com/anoop2811/software-factory-template/releases/download/v0.4.0/factory-bootstrap-v0.4.0-darwin-arm64", using: :nounzip
      sha256 "bb502219f42139797fc66faf9e2ba71da52f3fcd3b7754f90a600a610b16c1ab"
    end
    on_intel do
      url "https://github.com/anoop2811/software-factory-template/releases/download/v0.4.0/factory-bootstrap-v0.4.0-darwin-amd64", using: :nounzip
      sha256 "2736274314b3b48d7bb8b33380dc80c002b9f109de173a90c77e06fe83383309"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/anoop2811/software-factory-template/releases/download/v0.4.0/factory-bootstrap-v0.4.0-linux-arm64", using: :nounzip
      sha256 "06c3c226f5dac06f6864d42527d032bffc768d4e38f16e43be1bd1ae2455f38e"
    end
    on_intel do
      url "https://github.com/anoop2811/software-factory-template/releases/download/v0.4.0/factory-bootstrap-v0.4.0-linux-amd64", using: :nounzip
      sha256 "877167afad91a8f1a532c0416131dd7e340ef2c37d6ad50bc7d9c3f7e99bba6d"
    end
  end

  def install
    bin.install File.basename(stable.url) => "factory"
  end

  test do
    assert_match "factory <command>", shell_output("#{bin}/factory help")
    assert_match "Default: v#{version}", shell_output("#{bin}/factory init --help")
    refute_path_exists testpath/"factory.yaml"
  end
end
