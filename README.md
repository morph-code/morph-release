# Morph Releases

Official desktop app releases for **Morph**.

> All installable binaries (`.dmg`, `.zip`) and checksums (`SHA256SUMS.txt`) are published under [**GitHub Releases**](https://github.com/morph-code/morph-release/releases).

## macOS (Apple Silicon) Beta Installation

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
