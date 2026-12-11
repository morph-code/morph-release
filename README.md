# Morph Releases

Official desktop app and standalone `morph-computerd` daemon releases for **Morph**.

> All installable binaries (`.dmg`, `.zip`, `morph-computerd-*.tar.gz`) and checksums (`SHA256SUMS.txt`) are published under [**GitHub Releases**](https://github.com/morph-code/morph-release/releases).

## Headless Linux / macOS Server (`morph-computerd`)

Install the standalone `morph-computerd` daemon (static musl binaries on Linux `x86_64` / `aarch64`, native `aarch64` on macOS) with SHA-256 verification:

```sh
curl -fsSL https://raw.githubusercontent.com/morph-code/morph-release/main/install-computerd.sh | sh
```

Optional flags:

- Pin a specific version: `... | sh -s -- --version 0.1.0-beta.10`
- Install to a custom directory: `... | sh -s -- --dir /usr/local/bin`
- Direct archive download: grab `morph-computerd-<version>-<linux-x86_64|linux-aarch64|macos-aarch64>.tar.gz` from [Releases](https://github.com/morph-code/morph-release/releases).

After installing, open Morph → **Computers** → **Connect another computer** and run the generated `morph-computerd service install` command on your server to register and start the background daemon (`morph-computerd service status`, `logs`, `restart`, `uninstall`).

## macOS (Apple Silicon) Desktop Beta Installation

1. Download `Morph-<version>-macos-arm64.dmg` (or `.zip`) from the [Releases](https://github.com/morph-code/morph-release/releases) page.
2. Open the DMG and drag `Morph.app` into `/Applications`.
3. Verify the checksum (optional):
   ```bash
   shasum -a 256 -c SHA256SUMS.txt
   ```
4. During the Beta phase (before Apple Developer notarization is enabled), if macOS Gatekeeper blocks the first launch, run once in Terminal:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Morph.app
   ```
5. Launch **Morph** and sign up with your Beta invite code.

## Versioning

- **Beta**: `v0.x.y-beta.N` (marked as GitHub Pre-release)
- **Stable**: `v1.x.y`
