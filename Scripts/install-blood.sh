#!/bin/sh
# Puts the Blood toolchain where blood/build.sh looks for it, after checking its checksum. Needs gh.
set -e
version="${BLOOD_TOOLCHAIN:-0.0.26}"
place="$HOME/.blood/toolchains/v$version"
if [ -x "$place/blood" ]; then exit 0; fi
file="blood-$version-macos-arm64.tar.gz"
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
gh release download "v$version" --repo anomalyco/blood --pattern "$file" --pattern SHA256SUMS.txt --dir "$temp"
(cd "$temp" && grep " $file\$" SHA256SUMS.txt | shasum -a 256 --check)
mkdir -p "$place"
tar -xzf "$temp/$file" -C "$place"
