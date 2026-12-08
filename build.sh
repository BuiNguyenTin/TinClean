#!/bin/zsh
set -euo pipefail

cd -- "${0:A:h}"
stage=build/staging
app="$stage/TinClean.app"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
cp TinClean.icns "$app/Contents/Resources/"
xcrun swiftc -swift-version 5 -parse-as-library -O -target arm64-apple-macosx13.0 \
    TinClean.swift -o "$app/Contents/MacOS/TinClean"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ln -sfn /Applications "$stage/Applications"
hdiutil create -ov -srcfolder "$stage" -volname TinClean -format UDZO \
    "build/TinClean-$version-Apple-Silicon.dmg"
