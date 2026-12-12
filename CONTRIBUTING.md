# Contributing

## Develop

Xcode 26+ with the macOS 26 SDK or newer (plus Node 20+ for CI/release script tests), from the repository root:

```bash
swift test --package-path Packages/LarAwakeCore            # core unit tests
node --test .github/scripts/*.test.cjs                     # release plan & commit checks
bash scripts/release-secrets.test.sh                       # secrets wizard tests
bash scripts/build-release.sh --unsigned                   # universal unsigned app, .dmg and .zip in release-assets/
```

The app still runs on macOS 14 and later. Packaging checks the SDK version because older SDKs make AppKit use the legacy menu switch even on newer Macs.

You can also open `LarAwake.xcodeproj` in Xcode and run the **Lar Awake** scheme directly.

Note:
- Unsigned local builds use ad-hoc signing (`ENABLE_HARDENED_RUNTIME=NO`) so the app launches locally without a Developer ID certificate.
- Lid-closed mode (`SMAppService.daemon`) and Sparkle automatic updates require a signed build.

## Commits & Pull Requests

Use [Conventional Commits](https://www.conventionalcommits.org/) with scopes `app`, `helper`, `ci`, `icon`, or `docs`. Never push `main`; open a PR against `main`.

## Release

The Release workflow builds a universal (`arm64` + `x86_64`) app, signs it and the privileged helper with the maintainer's Developer ID (hardened runtime), notarizes and staples both the app and `.dmg`, generates an EdDSA-signed Sparkle `appcast.xml`, and publishes `.dmg`, `.zip`, `appcast.xml`, and `SHA256SUMS` to GitHub Releases.

Before the first Release, and whenever the certificate, API key, or Sparkle EdDSA key changes, run:

```bash
bash scripts/release-secrets.sh          # needs gh logged in as a repo admin
bash scripts/release-secrets.sh --dry-run # preview without changing GitHub
```

Start a Release from **Actions → Release → Run workflow** on `main`:
- `nightly` builds `main`'s head once `CI` passed for that commit (published as a prerelease). After publication, the workflow copies the signed appcast to the persistent `nightly-feed` prerelease and checks the public download against the generated file. Nightly builds use that feed because GitHub excludes prereleases from `releases/latest`.
- `stable` rebuilds the latest Nightly's commit as `v<version>` and marks it as the latest release (which updates `releases/latest/download/appcast.xml`).

To ship a stable release:
1. Bump `CFBundleShortVersionString` in `LarAwake/Info.plist` (and `LarAwakeHelper/Info.plist`) and merge to `main`.
2. Wait for `CI` to pass on `main`, then run **Release** with `channel: nightly`.
3. Once the Nightly publishes and checks out, run **Release** with `channel: stable`.
