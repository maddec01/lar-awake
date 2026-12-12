#!/usr/bin/env bash
# Builds Lar Awake as a universal (arm64 + x86_64) macOS app, packages a .dmg
# (with Applications shortcut) and .zip, writes SHA256SUMS, and (when signed)
# signs with Developer ID + hardened runtime, notarizes, staples, and generates
# the EdDSA-signed Sparkle appcast.xml.
#
# Usage:
#   bash scripts/build-release.sh [--unsigned] [--version <v>] [--build-number <n>]
#                                 [--tag <tag>] [--output-dir <dir>]

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Lar Awake"
ARTIFACT_PREFIX="lar-awake"
SPARKLE_VERSION="2.10.1"
SPARKLE_TARBALL_URL="https://github.com/sparkle-project/Sparkle/releases/download/${SPARKLE_VERSION}/Sparkle-${SPARKLE_VERSION}.tar.xz"
GITHUB_REPO="maddec01/lar-awake"

UNSIGNED=0
VERSION=""
BUILD_NUMBER=""
TAG=""
OUTPUT_DIR="$REPO_ROOT/release-assets"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --unsigned) UNSIGNED=1; shift ;;
    --version) VERSION="$2"; shift 2 ;;
    --build-number) BUILD_NUMBER="$2"; shift 2 ;;
    --tag) TAG="$2"; shift 2 ;;
    --output-dir) OUTPUT_DIR="$2"; shift 2 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

PLIST_PATH="$REPO_ROOT/LarAwake/Info.plist"
if [[ -z "$VERSION" ]]; then
  VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST_PATH")
fi
if [[ -z "$BUILD_NUMBER" ]]; then
  BUILD_NUMBER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST_PATH")
fi
if [[ -z "$TAG" ]]; then
  TAG="v${VERSION}"
fi

WORK_DIR=$(mktemp -d)
KEYCHAIN_PATH=""
KEY_FILE=""

cleanup() {
  if [[ -n "$KEYCHAIN_PATH" && -f "$KEYCHAIN_PATH" ]]; then
    security delete-keychain "$KEYCHAIN_PATH" >/dev/null 2>&1 || true
  fi
  if [[ -n "$KEY_FILE" && -f "$KEY_FILE" ]]; then
    rm -f "$KEY_FILE"
  fi
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

derive_sparkle_public_key() {
  # Derives the base64 32-byte Ed25519 public key from Sparkle's exported private key
  # (supports both 32-byte seed and 64/96-byte legacy Sparkle key formats).
  local script_file="$WORK_DIR/derive-sparkle-key.swift"
  cat > "$script_file" <<'SWIFT'
import CryptoKit
import Foundation

let input = FileHandle.standardInput.readDataToEndOfFile()
guard let rawString = String(data: input, encoding: .utf8)?
    .trimmingCharacters(in: .whitespacesAndNewlines),
      let decoded = Data(base64Encoded: rawString) else {
    fputs("build-release: SPARKLE_EDDSA_PRIVATE_KEY is not valid base64.\n", stderr)
    exit(1)
}

if decoded.count == 32 {
    let key = try Curve25519.Signing.PrivateKey(rawRepresentation: decoded)
    print(key.publicKey.rawRepresentation.base64EncodedString())
} else if decoded.count == 64 || decoded.count == 96 {
    print(decoded.suffix(32).base64EncodedString())
} else {
    fputs("build-release: unexpected SPARKLE_EDDSA_PRIVATE_KEY length (\(decoded.count) bytes).\n", stderr)
    exit(1)
}
SWIFT
  swift "$script_file"
}

if [[ "$UNSIGNED" -eq 0 ]]; then
  missing=0
  for var in CSC_LINK CSC_KEY_PASSWORD APPLE_API_KEY APPLE_API_KEY_ID APPLE_API_ISSUER APPLE_TEAM_ID SPARKLE_EDDSA_PRIVATE_KEY; do
    if [[ -z "${!var:-}" ]]; then
      echo "build-release: missing required environment variable: $var" >&2
      missing=1
    fi
  done
  if [[ "$missing" -ne 0 ]]; then
    echo "build-release: pass --unsigned for an unsigned local build." >&2
    exit 1
  fi
fi

mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"
DERIVED_DATA="$WORK_DIR/DerivedData"

echo "==> Building universal Release ($VERSION, build $BUILD_NUMBER)..."
HARDENED_FLAG="YES"
if [[ "$UNSIGNED" -eq 1 ]]; then
  HARDENED_FLAG="NO"
fi

xcodebuild \
  -project "$REPO_ROOT/LarAwake.xcodeproj" \
  -scheme "$APP_NAME" \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -derivedDataPath "$DERIVED_DATA" \
  ARCHS="arm64 x86_64" \
  ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGN_STYLE=Manual \
  ENABLE_HARDENED_RUNTIME="$HARDENED_FLAG" \
  build

BUILT_APP="$DERIVED_DATA/Build/Products/Release/${APP_NAME}.app"
# AppKit selects the legacy switch appearance for apps linked against pre-26 SDKs.
SDK_VERSION=$(plutil -extract DTPlatformVersion raw "$BUILT_APP/Contents/Info.plist")
if [[ "${SDK_VERSION%%.*}" -lt 26 ]]; then
  echo "build-release: macOS SDK 26 or newer required for the native menu switch (built with $SDK_VERSION)." >&2
  exit 1
fi

STAGE_APP="$WORK_DIR/${APP_NAME}.app"
cp -R "$BUILT_APP" "$STAGE_APP"

echo "==> Updating bundle version metadata..."
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$STAGE_APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$STAGE_APP/Contents/Info.plist"

# GitHub's "latest" URL excludes prereleases. Nightlies follow the rolling feed.
if [[ "$VERSION" == *-nightly.* ]]; then
  /usr/libexec/PlistBuddy -c "Set :SUFeedURL https://github.com/${GITHUB_REPO}/releases/download/nightly-feed/appcast.xml" "$STAGE_APP/Contents/Info.plist"
fi

if [[ "$UNSIGNED" -eq 0 ]]; then
  SPARKLE_PUBLIC_KEY="${SPARKLE_EDDSA_PUBLIC_KEY:-}"
  if [[ -z "$SPARKLE_PUBLIC_KEY" ]]; then
    SPARKLE_PUBLIC_KEY=$(printf '%s' "$SPARKLE_EDDSA_PRIVATE_KEY" | derive_sparkle_public_key)
  fi
  /usr/libexec/PlistBuddy -c "Set :SUPublicEDKey $SPARKLE_PUBLIC_KEY" "$STAGE_APP/Contents/Info.plist"

  echo "==> Importing Developer ID certificate into temporary keychain..."
  KEYCHAIN_PATH="$WORK_DIR/release-signing.keychain-db"
  KEYCHAIN_PASS=$(openssl rand -base64 24)
  P12_FILE="$WORK_DIR/cert.p12"
  printf '%s' "$CSC_LINK" | base64 --decode > "$P12_FILE"

  security create-keychain -p "$KEYCHAIN_PASS" "$KEYCHAIN_PATH"
  security set-keychain-settings -lut 21600 "$KEYCHAIN_PATH"
  security unlock-keychain -p "$KEYCHAIN_PASS" "$KEYCHAIN_PATH"
  curl -fsSL "https://www.apple.com/certificateauthority/DeveloperIDG2CA.cer" -o "$WORK_DIR/DeveloperIDG2CA.cer"
  security import "$WORK_DIR/DeveloperIDG2CA.cer" -k "$KEYCHAIN_PATH" -T /usr/bin/codesign >/dev/null
  security import "$P12_FILE" -k "$KEYCHAIN_PATH" -P "$CSC_KEY_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security
  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASS" "$KEYCHAIN_PATH" >/dev/null
  # Prepend temporary keychain while keeping existing search list intact.
  EXISTING_KEYCHAINS=()
  while IFS= read -r kc; do
    kc="${kc//\"/}"
    kc="${kc#"${kc%%[![:space:]]*}"}"
    [[ -n "$kc" ]] && EXISTING_KEYCHAINS+=("$kc")
  done < <(security list-keychains -d user)
  security list-keychains -d user -s "$KEYCHAIN_PATH" "${EXISTING_KEYCHAINS[@]}"

  IDENTITY=$(security find-identity -v -p codesigning "$KEYCHAIN_PATH" | awk -F'"' '/Developer ID Application/ { print $2; exit }')
  if [[ -z "$IDENTITY" ]]; then
    echo "build-release: no Developer ID Application identity found in CSC_LINK." >&2
    exit 1
  fi
  echo "==> Signing with identity: $IDENTITY"

  sign_item() {
    codesign --force --options runtime --timestamp --keychain "$KEYCHAIN_PATH" --sign "$IDENTITY" "$@"
  }

  # Sign Sparkle nested components inside-out.
  SPARKLE_FW="$STAGE_APP/Contents/Frameworks/Sparkle.framework"
  if [[ -d "$SPARKLE_FW/Versions/B/XPCServices" ]]; then
    for xpc in "$SPARKLE_FW"/Versions/B/XPCServices/*.xpc; do
      [[ -e "$xpc" ]] && sign_item "$xpc"
    done
  fi
  [[ -e "$SPARKLE_FW/Versions/B/Updater.app" ]] && sign_item "$SPARKLE_FW/Versions/B/Updater.app"
  [[ -e "$SPARKLE_FW/Versions/B/Autoupdate" ]] && sign_item "$SPARKLE_FW/Versions/B/Autoupdate"
  sign_item "$SPARKLE_FW"

  # Sign privileged helper binary with hardened runtime.
  sign_item "$STAGE_APP/Contents/Library/HelperTools/works.lar.awake.helper"

  # Sign main app bundle with entitlements.
  sign_item --entitlements "$REPO_ROOT/LarAwake/LarAwake.entitlements" "$STAGE_APP"

  echo "==> Verifying code signature..."
  codesign --verify --deep --strict --verbose=2 "$STAGE_APP"
else
  echo "==> Ad-hoc signing unsigned build so it launches locally..."
  SPARKLE_FW="$STAGE_APP/Contents/Frameworks/Sparkle.framework"
  if [[ -d "$SPARKLE_FW/Versions/B/XPCServices" ]]; then
    for xpc in "$SPARKLE_FW"/Versions/B/XPCServices/*.xpc; do
      [[ -e "$xpc" ]] && codesign --force --sign - "$xpc"
    done
  fi
  [[ -e "$SPARKLE_FW/Versions/B/Updater.app" ]] && codesign --force --sign - "$SPARKLE_FW/Versions/B/Updater.app"
  [[ -e "$SPARKLE_FW/Versions/B/Autoupdate" ]] && codesign --force --sign - "$SPARKLE_FW/Versions/B/Autoupdate"
  codesign --force --sign - "$SPARKLE_FW"
  codesign --force --sign - "$STAGE_APP/Contents/Library/HelperTools/works.lar.awake.helper"
  codesign --force --sign - "$STAGE_APP"
fi

echo "==> Verifying universal binaries..."
for bin in \
  "$STAGE_APP/Contents/MacOS/$APP_NAME" \
  "$STAGE_APP/Contents/Library/HelperTools/works.lar.awake.helper" \
  "$STAGE_APP/Contents/Frameworks/Sparkle.framework/Sparkle"; do
  archs=$(lipo -archs "$bin")
  echo "    $(basename "$bin"): $archs"
  if [[ "$archs" != *"arm64"* || "$archs" != *"x86_64"* ]]; then
    echo "build-release: expected universal (arm64 + x86_64) binary for $bin, got: $archs" >&2
    exit 1
  fi
done

ZIP_NAME="${ARTIFACT_PREFIX}-${VERSION}-universal.zip"
DMG_NAME="${ARTIFACT_PREFIX}-${VERSION}-universal.dmg"
ZIP_PATH="$OUTPUT_DIR/$ZIP_NAME"
DMG_PATH="$OUTPUT_DIR/$DMG_NAME"

if [[ "$UNSIGNED" -eq 0 ]]; then
  KEY_FILE="$WORK_DIR/AuthKey_${APPLE_API_KEY_ID}.p8"
  if [[ -f "$APPLE_API_KEY" ]]; then
    cp "$APPLE_API_KEY" "$KEY_FILE"
  else
    printf '%s' "$APPLE_API_KEY" > "$KEY_FILE"
  fi

  echo "==> Submitting app for notarization..."
  NOTARY_ZIP="$WORK_DIR/notarize-app.zip"
  ditto -c -k --keepParent "$STAGE_APP" "$NOTARY_ZIP"
  xcrun notarytool submit "$NOTARY_ZIP" \
    --key "$KEY_FILE" \
    --key-id "$APPLE_API_KEY_ID" \
    --issuer "$APPLE_API_ISSUER" \
    --wait

  echo "==> Stapling notarization ticket to app..."
  xcrun stapler staple "$STAGE_APP"
fi

echo "==> Creating ZIP archive ($ZIP_NAME)..."
rm -f "$ZIP_PATH"
ditto -c -k --keepParent "$STAGE_APP" "$ZIP_PATH"

echo "==> Creating DMG image ($DMG_NAME)..."
DMG_STAGE="$WORK_DIR/dmg-stage"
mkdir -p "$DMG_STAGE"
cp -R "$STAGE_APP" "$DMG_STAGE/${APP_NAME}.app"
ln -s /Applications "$DMG_STAGE/Applications"
rm -f "$DMG_PATH"
hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$DMG_STAGE" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

if [[ "$UNSIGNED" -eq 0 ]]; then
  echo "==> Signing, notarizing and stapling DMG..."
  codesign --force --timestamp --keychain "$KEYCHAIN_PATH" --sign "$IDENTITY" "$DMG_PATH"
  xcrun notarytool submit "$DMG_PATH" \
    --key "$KEY_FILE" \
    --key-id "$APPLE_API_KEY_ID" \
    --issuer "$APPLE_API_ISSUER" \
    --wait
  xcrun stapler staple "$DMG_PATH"

  echo "==> Generating EdDSA-signed Sparkle appcast.xml..."
  SPARKLE_TOOLS_DIR="$WORK_DIR/sparkle-tools"
  mkdir -p "$SPARKLE_TOOLS_DIR"
  curl -fsSL "$SPARKLE_TARBALL_URL" -o "$WORK_DIR/Sparkle.tar.xz"
  tar -xf "$WORK_DIR/Sparkle.tar.xz" -C "$SPARKLE_TOOLS_DIR"

  APPCAST_STAGE="$WORK_DIR/appcast-stage"
  mkdir -p "$APPCAST_STAGE"
  cp "$ZIP_PATH" "$APPCAST_STAGE/$ZIP_NAME"

  printf '%s' "$SPARKLE_EDDSA_PRIVATE_KEY" | "$SPARKLE_TOOLS_DIR/bin/generate_appcast" \
    --ed-key-file - \
    --download-url-prefix "https://github.com/${GITHUB_REPO}/releases/download/${TAG}/" \
    -o "$OUTPUT_DIR/appcast.xml" \
    "$APPCAST_STAGE"
else
  rm -rf "$OUTPUT_DIR/${APP_NAME}.app"
  cp -R "$STAGE_APP" "$OUTPUT_DIR/${APP_NAME}.app"
fi

echo "==> Writing SHA256SUMS..."
(
  cd "$OUTPUT_DIR"
  shasum -a 256 -- "$DMG_NAME" "$ZIP_NAME" > SHA256SUMS
  cat SHA256SUMS
)

echo "==> Done. Artifacts in $OUTPUT_DIR"
