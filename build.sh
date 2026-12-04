#!/bin/sh
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
for arch in arm64 x86_64; do
	swiftc -O -target "$arch-apple-macos12" -o "$tmp/$arch" src/main.swift
done
lipo -create -output bin/twofaces "$tmp/arm64" "$tmp/x86_64"
