#!/bin/zsh
set -eu
cd "${0:A:h}"
export TMPDIR="$PWD/work/tmp"
mkdir -p "$TMPDIR" work/ui
sed '/^MainActor.assumeIsolated {$/,$d' Sources/main.swift > work/ui/main.swift
cat Tests/Windows.swift >> work/ui/main.swift
swiftc -swift-version 5 -module-cache-path "$PWD/work/modules" Sources/{Core,Design,Campaign,VisualSearch,Matching,AutoType,Assistant,PhonePage,PhoneLink,Browser,NetEase,Spotify,Player,Canvas,Extras,Lettering,Ribbon}.swift work/ui/main.swift -o work/ui/windows
work/ui/windows "$@"
