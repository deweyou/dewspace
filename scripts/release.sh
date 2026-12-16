#!/bin/bash
set -euo pipefail

tools=.build/artifacts/sparkle/Sparkle/bin
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
build=$(plutil -extract CFBundleVersion raw Info.plist)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $build =~ ^[1-9][0-9]*$ ]] || exit 2
base="DewSpace-$version-$build-arm64"
work=$(mktemp -d .build/release.XXXXXX)
trap 'rm -rf "$work"' EXIT
out="$work/artifacts"
mkdir "$out" "$work/disk"

load_release_environment() {
  local config="$HOME/.config/dewspace/release.plist"
  if [[ -f "$config" ]]; then
    CODESIGN_IDENTITY=${CODESIGN_IDENTITY:-$(plutil -extract CODESIGN_IDENTITY raw "$config")}
    NOTARY_PROFILE=${NOTARY_PROFILE:-$(plutil -extract NOTARY_PROFILE raw "$config")}
    SPARKLE_PUBLIC_KEY=${SPARKLE_PUBLIC_KEY:-$(plutil -extract SPARKLE_PUBLIC_KEY raw "$config")}
  fi
  : "${NOTARY_PROFILE:?}" "${SPARKLE_PUBLIC_KEY:?}" "${CODESIGN_IDENTITY:?}"
  export CODESIGN_IDENTITY SPARKLE_PUBLIC_KEY
  if [[ $CODESIGN_IDENTITY != "Developer ID Application: "* ]] ||
    ! security find-identity -v -p codesigning | grep -F "\"$CODESIGN_IDENTITY\"" >/dev/null; then
    echo "Developer ID Application identity unavailable" >&2
    exit 1
  fi
  if [[ $("$tools/generate_keys" --account dewspace-website -p) != "$SPARKLE_PUBLIC_KEY" ]]; then
    echo "DewSpace Sparkle key mismatch" >&2
    exit 1
  fi
  signer=("$tools/sign_update" --account dewspace-website)
}

case "$1" in
  preflight)
    load_release_environment
    # Exercise both private keys on a disposable executable, without packaging the app.
    echo 'int main(void) { return 0; }' | xcrun clang -x c - -o "$work/probe"
    codesign --options runtime --timestamp --sign "$CODESIGN_IDENTITY" "$work/probe"
    codesign --verify --strict "$work/probe"
    echo "Developer ID signing and timestamp verified"
    signature=$("${signer[@]}" -p "$work/probe")
    "${signer[@]}" --verify "$work/probe" "$signature"
    echo "DewSpace Sparkle key and signature verified"
    xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" --output-format json >/dev/null
    echo "Apple notary credentials verified"
    exit 0
    ;;
  check)
    export CODESIGN_IDENTITY=-
    (umask 077; swift -e '
      import CryptoKit
      import Foundation
      let key = Curve25519.Signing.PrivateKey()
      try key.rawRepresentation.base64EncodedString().write(
        toFile: CommandLine.arguments[1], atomically: true, encoding: .utf8)
      print(key.publicKey.rawRepresentation.base64EncodedString())
    ' "$work/key" > "$work/public")
    SPARKLE_PUBLIC_KEY=$(cat "$work/public")
    export SPARKLE_PUBLIC_KEY
    signer=("$tools/sign_update" --ed-key-file "$work/key")
    ;;
  release)
    target=".build/releases/$base"
    git rev-parse --verify HEAD >/dev/null
    if [[ -e "$target" || -n $(git status --porcelain) ]]; then
      echo "Require a clean commit and unused release directory: $target" >&2
      exit 1
    fi
    load_release_environment
    git rev-parse HEAD > "$out/commit.txt"
    ;;
  *) exit 2 ;;
esac

notarize() {
  local receipt="$out/$2.json"
  xcrun notarytool submit "$1" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json > "$receipt"
  cat "$receipt"
  [[ $(plutil -extract status raw "$receipt") == Accepted ]]
}

bash scripts/package.sh distribution "$work/disk"
app="$work/disk/DewSpace.app"
info="$app/Contents/Info.plist"
for key in SURequireSignedFeed SUVerifyUpdateBeforeExtraction; do
  [[ $(plutil -extract "$key" raw "$info") == true ]]
done
for key in SUEnableAutomaticChecks SUAllowsAutomaticUpdates SUSendProfileInfo; do
  [[ $(plutil -extract "$key" raw "$info") == false ]]
done
[[ $(plutil -extract SUPublicEDKey raw "$info") == "$SPARKLE_PUBLIC_KEY" ]]
[[ $(plutil -extract CFBundleIdentifier raw "$info") == dev.deweyou.dewspace ]]
lipo "$app/Contents/MacOS/DewSpace" -verify_arch arm64
zip="$out/$base.zip"
dmg="$out/$base.dmg"
if [[ $1 == release ]]; then
  ditto -c -k --keepParent "$app" "$work/notary.zip"
  notarize "$work/notary.zip" app-notarization
  xcrun stapler staple "$app"
  xcrun stapler validate "$app"
  spctl --assess --type execute --verbose "$app"
fi
ditto -c -k --keepParent "$app" "$zip"
ln -s /Applications "$work/disk/Applications"
hdiutil create -quiet -format UDZO -volname DewSpace -srcfolder "$work/disk" "$dmg"
if [[ $1 == release ]]; then
  codesign --timestamp --sign "$CODESIGN_IDENTITY" "$dmg"
  notarize "$dmg" dmg-notarization
  xcrun stapler staple "$dmg"
  xcrun stapler validate "$dmg"
  spctl --assess --type open --context context:primary-signature --verbose "$dmg"
fi
hdiutil verify -quiet "$dmg"
signature=$("${signer[@]}" -p "$zip")
"${signer[@]}" --verify "$zip" "$signature"
python3 scripts/notes.py "$app/Contents" "$zip" "$signature"
"${signer[@]}" "$out/appcast.xml"
"${signer[@]}" --verify "$out/appcast.xml"
(cd "$out"; shasum -a 256 "$base.zip" "$base.dmg" appcast.xml > SHA256SUMS; shasum -a 256 -c SHA256SUMS)
if [[ $1 == release ]]; then
  mkdir -p .build/releases
  mv "$out" "$target"
  echo "Local release ready: $target"
else
  echo "Dry run passed. Removing temporary artifacts and key."
fi
