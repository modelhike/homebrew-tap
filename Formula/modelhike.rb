require "etc"

class Modelhike < Formula
  desc "Deterministic model-driven code-generation toolchain CLI"
  homepage "https://www.modelhike.com/"
  url "https://github.com/modelhike/modelhike-cli/archive/refs/tags/v0.6.1.tar.gz"
  sha256 "fe9036d7a1604e12201908235f4dec3008c2287dc84cb87aa065a793b7c9a823"
  license "MIT"

  livecheck do
    url :stable
    regex(/^v?(\d+(?:\.\d+)+)$/i)
  end

  BLOOD_VERSION = "0.0.25".freeze

  uses_from_macos "git"

  on_macos do
    depends_on macos: :sequoia
  end

  on_linux do
    depends_on "llvm"
  end

  allow_network_access! :build

  def user_home
    Pathname(Etc.getpwuid(Process.uid).dir)
  end

  def installed_blood
    root = Pathname(ENV.fetch("BLOOD_HOME", user_home/".blood"))
    toolchain = root/"toolchains"/"v#{BLOOD_VERSION}"
    blood = toolchain/"blood"
    return unless blood.executable?
    return unless (toolchain/"std-store"/"sysroot.k2").file?
    return unless Utils.safe_popen_read(blood, "--version").start_with?("blood #{BLOOD_VERSION} ")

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
        Install it with Blood's official installer, then verify it:
          curl -fsSLO https://raw.githubusercontent.com/anomalyco/blood/v#{BLOOD_VERSION}/tools/install/install.sh
          sh install.sh --version #{BLOOD_VERSION}
          export PATH="$HOME/.blood/bin:$PATH"
          blood --version
        Run these commands in the same shell, then retry `brew install`.
        Add the export line to your shell startup file to keep `blood` on PATH
        in new terminals (for example, ~/.zprofile for zsh or ~/.bashrc for bash).
      EOS
    end

    cache = HOMEBREW_CACHE/"blood-pkg-cache"
    cache.mkpath
    user_cache = user_home/".cache/blood/v1/pkgs"
    cp_r user_cache.children, cache if cache.children.empty? && user_cache.directory?
    cache.chmod(0700)
    blood_cache = HOMEBREW_CACHE/"blood-cache"
    blood_cache.mkpath
    blood_cache.chmod(0700)

    ENV["BLOOD_TOOLCHAIN"] = "local"
    ENV["BLOOD_CACHE_DIR"] = blood_cache.to_s
    ENV["BLOOD_PKG_CACHE"] = cache.to_s
    ENV.prepend_path "PATH", formula_opt_bin("llvm") if OS.linux?

    system blood, "pkg", "lock"
    system blood, "build", "modelhike_cli.main", "--release", "-o", "modelhike"
    bin.install "modelhike"
  end

  def caveats
    <<~EOS
      If `modelhike` is not found, initialize Homebrew's environment in this
      shell with:
        eval "$(#{HOMEBREW_PREFIX}/bin/brew shellenv)"
      Add that line to your shell startup file to keep it available in new
      terminals (for example, ~/.zprofile for zsh or ~/.bashrc for bash).

      The installed executable is:
        #{HOMEBREW_PREFIX}/bin/modelhike

      Blood is only needed to build ModelHike. If you also want the `blood`
      command available after installing it, add this to PATH:
        export PATH="$HOME/.blood/bin:$PATH"
      Add that line to your shell startup file (for example, ~/.zprofile for
      zsh or ~/.bashrc for bash).
    EOS
  end

  test do
    assert_match "validate: valid=true", shell_output("#{bin}/modelhike devtester")
  end
end
