#!/bin/sh
# Builds .build/Codex Micro Mapper Blood.app. It has its own name and bundle id, so the Swift app stays as it is.
#   blood/build.sh           build
#   blood/build.sh test      the Blood tests too
#   blood/build.sh run       build, then start it
set -e
cd "$(dirname "$0")"
export BLOOD_TOOLCHAIN="${BLOOD_TOOLCHAIN:-0.0.26}"
blood="$HOME/.blood/toolchains/v$BLOOD_TOOLCHAIN/blood"
app="../.build/Codex Micro Mapper Blood.app"
if [ "$1" = test ]; then
    # By name: a bare check also reads pkg/objc, seven of whose helpers no app may use.
    "$blood" check micro app
    "$blood" test micro
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
"$blood" build app.main -o "$app/Contents/MacOS/mapper"
cp Info.plist "$app/Contents/Info.plist"
cp ../Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
cp ../Resources/caps/*.svg "$app/Contents/Resources/"
codesign --force --sign "${CODESIGN_IDENTITY:--}" "$app"
if [ "$1" = run ]; then open "$app"; fi
