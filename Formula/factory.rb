class Factory < Formula
  desc "Bootstrap and check projects for Codex, Claude Code and OpenCode"
  homepage "https://softwareaifactory.sh/"
  license "MIT"

  depends_on "gh"

  on_macos do
    on_arm do
      url "https://github.com/anoop2811/software-factory-template/releases/download/v0.4.2/factory-bootstrap-v0.4.2-darwin-arm64", using: :nounzip
      sha256 "909fad8d688a41dbd51324605385be8d44e1bbd6ba0868166e85d1e9451e61a8"
    end
    on_intel do
      url "https://github.com/anoop2811/software-factory-template/releases/download/v0.4.2/factory-bootstrap-v0.4.2-darwin-amd64", using: :nounzip
      sha256 "54354d2b87f2b9d6e78eb432623c8443afe36a5130ff77013205cc509dc2c281"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/anoop2811/software-factory-template/releases/download/v0.4.2/factory-bootstrap-v0.4.2-linux-arm64", using: :nounzip
      sha256 "24dd6d7939e4a72b04b002fd56f54270a14efdda7b9e596ce23c4e1bd098a938"
    end
    on_intel do
      url "https://github.com/anoop2811/software-factory-template/releases/download/v0.4.2/factory-bootstrap-v0.4.2-linux-amd64", using: :nounzip
      sha256 "a5cf664d0557690abe78872f67b30aaf44a816fcc0dfd7d481290be99612f819"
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
