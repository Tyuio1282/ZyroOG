#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
command -v xcodegen >/dev/null || brew install xcodegen
if [ -f icon.png ]; then
  mkdir -p ZyroOG/Assets.xcassets/AppIcon.appiconset
  sips -z 1024 1024 icon.png --out ZyroOG/Assets.xcassets/AppIcon.appiconset/icon-1024.png >/dev/null
  printf '{"images":[{"filename":"icon-1024.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}' > ZyroOG/Assets.xcassets/AppIcon.appiconset/Contents.json
  printf '{"info":{"author":"xcode","version":1}}' > ZyroOG/Assets.xcassets/Contents.json
fi
xcodegen generate
rm -rf build out
xcodebuild -project ZyroOG.xcodeproj -scheme ZyroOG -configuration Release -sdk iphoneos \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
mkdir -p out/Payload && cp -R build/Build/Products/Release-iphoneos/ZyroOG.app out/Payload/
(cd out && zip -qry ../ZyroOG-unsigned.ipa Payload)
echo "OK -> ZyroOG-unsigned.ipa  (sign with Sideloadly / Feather / ESign)"
