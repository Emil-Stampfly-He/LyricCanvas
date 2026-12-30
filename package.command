#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
mkdir -p work
stage=$(mktemp -d "$PWD/work/package.XXXXXX")
trap 'rm -rf "$stage"' EXIT
export TMPDIR="$stage/tmp"
mkdir -p "$TMPDIR" "$stage/root" "$stage/src"
cp -R Sources Resources Browser Windows Tests build.command "$stage/src/"
(cd "$stage/src" && ./build.command --stage)
app="$stage/root/Lyric Canvas.app"
ditto "$stage/src/work/Lyric Canvas.app" "$app"
bin="$app/Contents/MacOS/LyricCanvas"
for arch in arm64 x86_64; do
  if [[ "$arch" == "$(uname -m)" ]]; then
    cp "$bin" "$stage/$arch"
  else
    swiftc -swift-version 5 -target "$arch-apple-macosx14.0" -module-cache-path "$stage/src/work/modules" Sources/*.swift -o "$stage/$arch"
  fi
done
lipo -create "$stage/arm64" "$stage/x86_64" -output "$bin"
lipo "$bin" -verify_arch arm64 x86_64
cp LICENSE "$app/Contents/Resources/LICENSE"
codesign --force --sign - "$app"
codesign --verify --strict --all-architectures "$app"
ln -s /Applications "$stage/root/Applications"
version=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
name="LyricCanvas-$version-universal.dmg"
hdiutil create -volname "Lyric Canvas $version" -fs HFS+ -srcfolder "$stage/root" -format UDZO "$stage/$name"
hdiutil verify "$stage/$name"
mkdir -p work/releases
mv "$stage/$name" work/releases/
cd work/releases
shasum -a 256 "$name" | tee "$name.sha256"
