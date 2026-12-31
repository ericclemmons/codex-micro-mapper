#!/bin/sh
# Builds .build/Codex Micro Mapper.app.
#   blood/build.sh           build
#   blood/build.sh test      the Blood tests too
# With CODESIGN_IDENTITY it is signed for release, and otherwise only for this Mac.
set -e
cd "$(dirname "$0")"
export BLOOD_TOOLCHAIN="${BLOOD_TOOLCHAIN:-0.0.26}"
blood="$HOME/.blood/toolchains/v$BLOOD_TOOLCHAIN/blood"
app="../.build/Codex Micro Mapper.app"
if [ "$1" = test ]; then
    # By name: a bare check also reads pkg/objc, seven of whose helpers no app may use.
    "$blood" check micro app
    "$blood" test micro
fi
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
"$blood" build app.main -o "$app/Contents/MacOS/Codex Micro Mapper"
cp ../Resources/Info.plist "$app/Contents/Info.plist"
cp ../Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
cp ../Resources/caps/*.svg "$app/Contents/Resources/"
if [ -n "$CODESIGN_IDENTITY" ]; then
    codesign --force --options runtime --timestamp --sign "$CODESIGN_IDENTITY" "$app"
else
    codesign --force --options runtime --sign - "$app"
fi
codesign --verify --deep --strict "$app"
