# Homebrew

This repository is the canonical source for the `modelhike/tap` Homebrew tap
(`modelhike/homebrew-tap` on GitHub). Homebrew maps `modelhike/tap` to the
`modelhike/homebrew-tap` repository name and expects formulae below `Formula/`.
It is checked out as the `ecosystem/homebrew` submodule in the
`modelhike/modelhike-monorepo` workspace; commit formula changes here and
update the monorepo submodule pointer in the same change.
The formula builds the `modelhike` CLI from the tagged `modelhike-cli`
source archive. It accepts any working Blood installation as a bootstrap; the
build uses the compiler toolchain pinned by the release and caches it under
Homebrew's cache. If Blood is missing, the formula stops and prints Blood's
official installation instructions.

## Supported platforms

| Platform | Status |
|---|---|
| macOS 15+ on Apple Silicon | Supported |
| Linux x86-64 | Supported (Homebrew on Linux; `llvm` installed as a dependency) |
| Linux arm64 | Supported (Homebrew on Linux; `llvm` installed as a dependency) |
| macOS Intel | Not supported (Blood has no Intel macOS build) |

On Linux, the formula installs `llvm` and uses its Clang. Blood requires
glibc 2.27+ and Clang 16+.

The formula needs network access during `brew install` to fetch the source
archive and Blood dependencies. The installed `modelhike` binary is
self-contained; Blood is not needed at runtime.

## Cold install

For a machine without Blood installed (macOS or Linux):

1. Install Blood with Blood's official installer:

   ```sh
   curl -fsSL https://blood-lang.org/install.sh | sh
   export PATH="$HOME/.blood/bin:$PATH"
   blood --version
   ```

2. Install ModelHike from the tap:

   ```sh
   brew install modelhike/tap/modelhike
   ```

3. Initialize Homebrew in the current shell and check the CLI:

   ```sh
   eval "$(brew shellenv)"
   modelhike --help
   ```

If Blood is already installed, skip step 1; any working version can
bootstrap the build because the release pins its compiler toolchain and Blood
downloads the pin automatically. If Blood is missing, `brew install` stops and
prints the official installer instructions. The formula looks for Blood at
`~/.blood/bin/blood`; set `HOMEBREW_BLOOD` to a Blood executable path to use a
different installation.
Run the `export` and `blood --version` commands in the same terminal before
retrying `brew install`. To make `blood` available in future terminals, add
`export PATH="$HOME/.blood/bin:$PATH"` to your shell startup file (for example,
`~/.zprofile` for zsh or `~/.bashrc` for bash).
The `eval` command makes Homebrew's `bin` directory available in the current
terminal. To make that persistent, add it to your shell startup file (for
example, `~/.zprofile` for zsh or `~/.bashrc` for bash).

The fully qualified formula name makes Homebrew tap this repository if needed
and trust only the `modelhike` formula; it does not grant trust to the whole
tap.

If the shell reports `modelhike: command not found`, first check the installed
binary directly, then initialize Homebrew's shell environment as above:

```sh
"$(brew --prefix)/bin/modelhike" --help
eval "$(brew shellenv)"
modelhike --help
```

The formula installs the executable under Homebrew's prefix; it cannot update
the `PATH` of an already-open shell. Running `modelhike` without arguments is a
CLI usage error; use `modelhike --help` to see available commands.

## Test this formula from a checkout

Homebrew 7 does not install formula files by path. Tap the checkout as a
temporary tap, install and test it, then remove it:

```sh
brew tap modelhike/local-test "$(pwd)"
brew trust modelhike/local-test
brew install modelhike/local-test/modelhike
brew test modelhike/local-test/modelhike
"$(brew --prefix)/bin/modelhike" devtester
brew uninstall --force modelhike/local-test/modelhike
brew untap modelhike/local-test
```

This builds from source. On macOS it needs `brew`, `git`, and the Xcode Command
Line Tools. On Linux it needs Homebrew on Linux; the formula installs `llvm`
automatically.

From the monorepo root, `just test-homebrew` runs the same tap, install, and
test flow against `ecosystem/homebrew/Formula/modelhike.rb` in a throwaway tap.

## Verify the CLI

```sh
modelhike devtester
modelhike help
```

`modelhike devtester` is self-contained and exercises validation, explanation,
preflight, and generation over the embedded blueprints.

## Formula maintenance

The formula pins two kinds of inputs:

1. The `modelhike-cli` source tag and its GitHub archive SHA-256 (`url`/`sha256`).
   The tagged source pins its exact Blood compiler toolchain in its package
   manifest; the build resolves and downloads that toolchain automatically.
2. Supported platforms: macOS 15+ on Apple Silicon (`depends_on macos: :sequoia`)
   and Linux x86-64/arm64 (`llvm` dependency).

When cutting a release:

1. Bump `url` and `sha256` to the new `modelhike-cli` tag and archive checksum.
2. Run `brew style Formula/modelhike.rb`.
3. Follow "Test this formula from a checkout" to verify the install and test
   pass.
4. Commit and push this repository (`modelhike/homebrew-tap`), then commit the
   updated `ecosystem/homebrew` submodule pointer in the monorepo. Homebrew
   reads `Formula/modelhike.rb` directly from the repository root layout.
