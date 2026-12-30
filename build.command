#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
export TMPDIR="$PWD/work/tmp" CLANG_MODULE_CACHE_PATH="$PWD/work/modules"
mkdir -p "$TMPDIR" "$CLANG_MODULE_CACHE_PATH" Library/Lyrics
app="Lyric Canvas.app"
out="work/$app/Contents"
mkdir -p "$out/MacOS" "$out/Resources"
flags=(-swift-version 5 -target "$(uname -m)-apple-macosx14.0" -module-cache-path "$CLANG_MODULE_CACHE_PATH")
if [[ ! -f work/Canvas.icns || Tests/Artwork.swift -nt work/Canvas.icns ]]; then
  swiftc $flags -O Tests/Artwork.swift -o work/artwork
  mkdir -p work/Canvas.iconset
  work/artwork
  iconutil -c icns work/Canvas.iconset -o work/Canvas.icns
fi
cp work/Canvas.icns work/Scene*.png "$out/Resources/"
ditto Resources/Phone "$out/Resources/Phone"
cp Windows/styles.json "$out/Resources/Phone/"
ditto Browser "$out/Resources/Browser"
ditto Resources/Fonts "$out/Resources/Fonts"
cp Resources/Info.plist "$out/"
swiftc $flags Sources/*.swift -o "$out/MacOS/LyricCanvas"
codesign --force --sign - "work/$app"
if [[ "${1:-}" == "--stage" ]]; then exit 0; fi
mkdir -p "$app"
ditto "work/$app" "$app"
codesign --verify --strict "$app"
echo "完成  $PWD/$app"
