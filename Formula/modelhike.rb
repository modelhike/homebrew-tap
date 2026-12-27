class Modelhike < Formula
  desc "Deterministic model-driven code-generation toolchain CLI"
  homepage "https://www.modelhike.com/"
  url "https://github.com/modelhike/modelhike-cli/archive/refs/tags/v0.4.0.tar.gz"
  sha256 "9699e85ee9004b7e0a51f4017413cbe8009a26b3f10f8a7e37e6b73de74a224b"
  license "MIT"

  livecheck do
    url :stable
    regex(/^v?(\d+(?:\.\d+)+)$/i)
  end

  BLOOD_VERSION = "0.0.22".freeze

  depends_on macos: :sequoia

  uses_from_macos "git"

  on_linux do
    depends_on "llvm"
  end

  allow_network_access! :build

  def user_home
    Pathname(ENV.fetch("HOMEBREW_USER_CONFIG_HOME")).dirname
  end

  def installed_blood
    root = Pathname(ENV.fetch("BLOOD_HOME", user_home/".blood"))
    toolchain = root/"toolchains"/"v#{BLOOD_VERSION}"
    blood = toolchain/"blood"
    return unless blood.executable?
    return unless (toolchain/"std-store"/"sysroot.k2").file?

    blood
  end

  def install
    if OS.mac? && !Hardware::CPU.arm?
      odie "ModelHike requires Apple Silicon on macOS; Blood #{BLOOD_VERSION} has no Intel macOS build."
    end

    blood = installed_blood
    unless blood
      odie <<~EOS
        Blood #{BLOOD_VERSION} is required to build ModelHike.
        Install it with Blood's official installer:
          curl -fsSLO https://raw.githubusercontent.com/anomalyco/blood/v#{BLOOD_VERSION}/tools/install/install.sh
          sh install.sh --version #{BLOOD_VERSION}
          export PATH="$HOME/.blood/bin:$PATH"
      EOS
    end

    cache = HOMEBREW_CACHE/"blood-pkg-cache"
    cache.mkpath
    user_cache = user_home/".cache/blood/pkgs"
    cp_r user_cache.children, cache if cache.children.empty? && user_cache.directory?

    ENV["BLOOD_TOOLCHAIN"] = "local"
    ENV["BLOOD_PKG_CACHE"] = cache.to_s
    ENV.prepend_path "PATH", formula_opt_bin("llvm") if OS.linux?

    system blood, "pkg", "lock"
    system blood, "build", "modelhike_cli.main", "--release", "-o", "modelhike"
    bin.install "modelhike"
  end

  test do
    assert_match "validate: valid=true", shell_output("#{bin}/modelhike devtester")
  end
end
