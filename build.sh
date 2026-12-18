#!/bin/zsh
# dist/Votex.app ni yig'adi.
set -euo pipefail
cd "${0:A:h}"
[[ -d vendor/tinyasr/src && -f models/uz.tzf ]] || ./scripts/setup.sh
(cd vendor/tinyasr && cargo build --release --features c-api --quiet)
APP=dist/Votex.app
FLAGS=()
[[ -n "${SNAPSHOT:-}" ]] && { APP=dist/Snapshot.app; FLAGS=(-D SNAPSHOT) }
[[ -f AppIcon.icns ]] || swift scripts/icon.swift
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/models"
swiftc -O $FLAGS -swift-version 5 -target arm64-apple-macos14.0 -I CTinyASR Sources/*.swift \
  vendor/tinyasr/target/release/libtinyasr.a -o "$APP/Contents/MacOS/Votex"
cp Info.plist "$APP/Contents/"
cp AppIcon.icns "$APP/Contents/Resources/"
cp models/*.tzf models/silero_vad.onnx "$APP/Contents/Resources/models/"
# Doimiy imzo: qayta yig'ilganda macOS ruxsatlari saqlanib qoladi. Sertifikat bo'lmasa, vaqtinchalik imzo.
ID=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
codesign --force --sign "${ID:--}" "$APP"
echo "Tayyor: $PWD/$APP"
