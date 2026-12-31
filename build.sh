#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
command -v xcodegen >/dev/null || brew install xcodegen
mkdir -p ZyroOG/Assets.xcassets/AppIcon.appiconset
if [ -f icon.png ]; then
  sips -z 1024 1024 icon.png --out ZyroOG/Assets.xcassets/AppIcon.appiconset/icon-1024.png >/dev/null
else
  python3 -c "import zlib,struct; w=h=1024; raw=b''.join(b'\x00'+b'\x12\x15\x26'*w for _ in range(h)); png=b'\x89PNG\r\n\x1a\n'+b''.join(struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff) for t,d in [(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0)),(b'IDAT',zlib.compress(raw)),(b'IEND',b'')]); open('ZyroOG/Assets.xcassets/AppIcon.appiconset/icon-1024.png','wb').write(png)"
fi
printf '{"images":[{"filename":"icon-1024.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}' > ZyroOG/Assets.xcassets/AppIcon.appiconset/Contents.json
printf '{"info":{"author":"xcode","version":1}}' > ZyroOG/Assets.xcassets/Contents.json
xcodegen generate
rm -rf build out
set +e
xcodebuild -project ZyroOG.xcodeproj -scheme ZyroOG -configuration Release -sdk iphoneos \
  -destination 'generic/platform=iOS' -derivedDataPath build \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO build > build.log 2>&1
RC=$?
set -e
if [ $RC -ne 0 ]; then
  echo "=== COMPILER ERRORS ==="
  grep -E "error:" build.log || tail -n 40 build.log
  exit $RC
fi
mkdir -p out/Payload && cp -R build/Build/Products/Release-iphoneos/ZyroOG.app out/Payload/
(cd out && zip -qry ../ZyroOG-unsigned.ipa Payload)
echo "OK -> ZyroOG-unsigned.ipa"
