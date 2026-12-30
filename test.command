#!/bin/zsh
set -eu
cd "${0:A:h}"
export TMPDIR="$PWD/work/tmp"
mkdir -p "$TMPDIR"
swiftc -swift-version 5 -module-cache-path "$PWD/work/modules" Sources/{Core,Design,Campaign,VisualSearch,Matching,Browser,NetEase,Spotify}.swift Tests/Verify.swift -o work/Verify
work/Verify
