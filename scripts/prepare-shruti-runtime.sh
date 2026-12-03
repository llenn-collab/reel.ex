#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
base=https://huggingface.co/Cactus-Compute/cactus/resolve/4e822c9036be2eb0e47ef556df32a818bb1572ef/releases/4.1.0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fL --retry 2 "$base/manifest.json" -o "$tmp/manifest.json"
for platform in ios-arm64 ios-sim-arm64; do
  mkdir -p "$tmp/$platform/Headers"
  curl -fL --retry 2 "$base/$platform/libcactus.a" -o "$tmp/$platform/libcactus.a"
  curl -fL --retry 2 "$base/$platform/cactus.h" -o "$tmp/$platform/Headers/cactus.h"
  printf 'module CactusRuntime { header "cactus.h" export * }\n' > "$tmp/$platform/Headers/module.modulemap"
done
curl -fL --retry 2 "$base/LICENSE" -o "$tmp/LICENSE"
python3 - "$tmp" <<'PY'
import hashlib, json, pathlib, sys
root = pathlib.Path(sys.argv[1])
manifest = json.loads((root/'manifest.json').read_text())['files']
for platform in ('ios-arm64', 'ios-sim-arm64'):
    for name in ('libcactus.a', 'cactus.h'):
        p = root/platform/('Headers/cactus.h' if name == 'cactus.h' else name)
        assert hashlib.sha256(p.read_bytes()).hexdigest() == manifest[f'{platform}/{name}']['sha256'], p
assert hashlib.sha256((root/'LICENSE').read_bytes()).hexdigest() == manifest['LICENSE']['sha256']
PY
xcodebuild -create-xcframework -library "$tmp/ios-arm64/libcactus.a" -headers "$tmp/ios-arm64/Headers" -library "$tmp/ios-sim-arm64/libcactus.a" -headers "$tmp/ios-sim-arm64/Headers" -output "$tmp/CactusRuntime.xcframework"
mkdir -p ios/Vendor
rm -rf ios/Vendor/CactusRuntime.xcframework
mv "$tmp/CactusRuntime.xcframework" ios/Vendor/
cp "$tmp/LICENSE" ios/Vendor/Cactus-LICENSE
