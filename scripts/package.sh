#!/bin/bash
set -euo pipefail

name=DewSpace
config=release
identity=-
case "$1" in
  dev) name="DewSpace Dev"; config=debug ;;
  production) ;;
  distribution) identity=${CODESIGN_IDENTITY:?}; : "${SPARKLE_PUBLIC_KEY:?}" ;;
  *) exit 2 ;;
esac

swift build -c "$config"
bin=$(swift build -c "$config" --show-bin-path)
stage=$(mktemp -d .build/package.XXXXXX)
trap 'rm -rf "$stage"' EXIT
app="$stage/$name.app"
contents="$app/Contents"
resources="$contents/Resources"
info="$contents/Info.plist"
mkdir -p "$contents/MacOS" "$resources" "$contents/Frameworks"
cp "$bin/DewSpace" "$contents/MacOS/"
cp -R Resources/*.lproj "$resources/"
cp .build/checkouts/Alamofire/LICENSE "$resources/Alamofire-LICENSE.txt"
ditto "$bin/Alamofire_Alamofire.bundle" "$resources/Alamofire_Alamofire.bundle"
cp Info.plist "$info"
if [[ $1 == dev ]]; then
  plutil -replace CFBundleIdentifier -string dev.deweyou.dewspace.dev "$info"
  plutil -replace CFBundleName -string "$name" "$info"
elif [[ $1 == distribution ]]; then
  plutil -insert SUFeedURL -string https://github.com/deweyou/dewspace/releases/latest/download/appcast.xml "$info"
  plutil -insert SUPublicEDKey -string "$SPARKLE_PUBLIC_KEY" "$info"
  for key in SURequireSignedFeed SUVerifyUpdateBeforeExtraction; do
    plutil -insert "$key" -bool true "$info"
  done
  for key in SUEnableAutomaticChecks SUAllowsAutomaticUpdates SUSendProfileInfo; do
    plutil -insert "$key" -bool false "$info"
  done
fi
python3 scripts/notes.py "$contents"
xcrun actool AppIcon.icon Assets.xcassets --app-icon AppIcon \
  --platform macosx --minimum-deployment-target 26.0 --compile "$resources" \
  --output-format human-readable-text --output-partial-info-plist "$stage/icon.plist"
/usr/libexec/PlistBuddy -c "Merge $stage/icon.plist" "$info"

sign=(--force --sign "$identity")
if [[ $identity != - ]]; then sign+=(--options runtime --timestamp); fi
framework="$contents/Frameworks/Sparkle.framework"
ditto "$bin/Sparkle.framework" "$framework"
cp .build/artifacts/sparkle/Sparkle/LICENSE "$resources/Sparkle-LICENSE.txt"
current="$framework/Versions/Current"
for component in "$current/Autoupdate" "$current/Updater.app" "$current"/XPCServices/*.xpc; do
  codesign "${sign[@]}" --preserve-metadata=entitlements "$component"
done
codesign "${sign[@]}" "$framework"
codesign "${sign[@]}" "$app"
codesign --verify --deep --strict "$app"
if [[ $1 == distribution ]]; then
  mv "$app" "${2:?}/"
else
  rm -rf ".build/$name.app"
  mv "$app" .build/
fi
