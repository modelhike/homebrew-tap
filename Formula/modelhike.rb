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

  # Probes a Blood executable without resolving or downloading any toolchain:
  # the neutral working directory keeps it outside every package, and
  # BLOOD_TOOLCHAIN=local skips the manifest pin lookup entirely.
  # Kernel.system is required here: a formula's `system` raises BuildError on
  # failure instead of returning false and does not accept environment or
  # directory options.
  def blood_runs?(candidate)
    return false unless candidate.executable?

    Kernel.system({ "BLOOD_TOOLCHAIN" => "local" }, candidate.to_s, "--version",
                  chdir: HOMEBREW_CACHE, out: File::NULL, err: File::NULL) == true
  end

  # Finds a working Blood installation. Any version can bootstrap the build:
  # the compiler toolchain is pinned by the source package's manifest and
  # Blood resolves it automatically during the build.
  #
  # brew filters the user environment down to a fixed allowlist plus HOMEBREW_*
  # variables before any formula code runs, and superenv resets PATH to its shim
  # directories, so BLOOD_HOME and PATH lookups cannot work here. HOMEBREW_BLOOD
  # is the one user-controllable channel; the default is the official install
  # location in the user's real home (not the throwaway build HOME).
  def bootstrap_blood
    override = ENV.fetch("HOMEBREW_BLOOD", nil)
    if override
      candidate = Pathname(override)
      return candidate if blood_runs?(candidate)

      opoo "HOMEBREW_BLOOD=#{override} is not a working Blood executable."
      return
    end

    candidate = user_home/".blood"/"bin"/"blood"
    candidate if blood_runs?(candidate)
  end

  def install
    if OS.mac? && !Hardware::CPU.arm?
      odie "ModelHike requires Apple Silicon on macOS; Blood has no Intel macOS build."
    end

    blood = bootstrap_blood
    unless blood
      odie <<~EOS
        Blood is required to build ModelHike.
        Install it with Blood's official installer, then retry `brew install`:
          curl -fsSL https://blood-lang.org/install.sh | sh
          export PATH="$HOME/.blood/bin:$PATH"
          blood --version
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

    # Homebrew gives builds a throwaway HOME, but Blood resolves and installs
    # toolchains under HOME. Point HOME at a persistent cache directory so the
    # toolchain pinned by this release's manifest is downloaded once and reused.
    blood_home = HOMEBREW_CACHE/"blood-home"
    blood_home.mkpath
    blood_home.chmod(0700)

    ENV["HOME"] = blood_home.to_s
    ENV.delete("BLOOD_HOME")
    ENV.delete("BLOOD_TOOLCHAIN")
    ENV["BLOOD_TOOLCHAIN_ACTIVE"] = "0"
    ENV["BLOOD_TOOLCHAIN_AUTO"] = "1"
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
