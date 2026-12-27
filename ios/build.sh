#!/bin/bash
# 我的搜题 HD - iOS 打包脚本（Linux 交叉编译，产物未签名 ipa）
# 依赖：
#   CLANG  指向带 ld64.lld 的 clang
#   SDK    指向 iPhoneOS SDK（如 iPhoneOS16.5.sdk）
# 用法：VERSION=2.7 BUILD_NUM=7 bash ios/build.sh
set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CLANG="${CLANG:-/home/user/toolchain/llvm/bin/clang}"
SDK="${SDK:-/home/user/toolchain/sdk_tmp/sdks-master/iPhoneOS16.5.sdk}"
export LD_LIBRARY_PATH="${LD_LIBRARY_PATH:-/home/user/toolchain/libshim}"

APP_NAME="SouTiHD"
VERSION="${VERSION:-2.7}"
BUILD_NUM="${BUILD_NUM:-7}"
OUT="$ROOT/build/ios"
APP="$OUT/Payload/$APP_NAME.app"

rm -rf "$OUT"
mkdir -p "$APP"

CFLAGS="-target arm64-apple-ios14.0 -isysroot $SDK -fobjc-arc -O2 -Wall -Wno-unused-variable -Wno-deprecated-declarations -I$ROOT/ios/src"

echo "== 编译"
OBJS=()
for f in "$ROOT"/ios/src/*.m; do
  o="$OUT/$(basename "${f%.m}").o"
  echo "   $(basename "$f")"
  $CLANG $CFLAGS -c "$f" -o "$o"
  OBJS+=("$o")
done

echo "== 链接"
$CLANG -target arm64-apple-ios14.0 -isysroot "$SDK" -fuse-ld=lld \
  -o "$APP/$APP_NAME" "${OBJS[@]}" \
  -framework UIKit -framework Foundation -framework CoreGraphics \
  -framework QuartzCore -framework UniformTypeIdentifiers \
  -Wl,-platform_version -Wl,ios -Wl,14.0 -Wl,16.5 \
  -Wl,-dead_strip

echo "== 组装 app（版本号写进 Info.plist）"
python3 - "$ROOT/ios/res/Info.plist" "$APP/Info.plist" "$VERSION" "$BUILD_NUM" <<'PY'
import re, sys
src, dst, ver, bn = sys.argv[1:5]
s = open(src, encoding='utf-8').read()
s = re.sub(r'(<key>CFBundleShortVersionString</key>\s*<string>)[^<]*(</string>)', lambda m: m.group(1) + ver + m.group(2), s, count=1)
s = re.sub(r'(<key>CFBundleVersion</key>\s*<string>)[^<]*(</string>)', lambda m: m.group(1) + bn + m.group(2), s, count=1)
open(dst, 'w', encoding='utf-8').write(s)
PY
if [ -f "$ROOT/ios/res/bank.json" ]; then cp "$ROOT/ios/res/bank.json" "$APP/bank.json"; fi
if [ -d "$ROOT/ios/res/icons" ]; then cp "$ROOT"/ios/res/icons/*.png "$APP/" 2>/dev/null || true; fi

echo "== 打 ipa"
cd "$OUT"
IPA="$OUT/SouTiHD-iOS-v$VERSION.ipa"
rm -f "$IPA"
zip -qry "$IPA" Payload
ls -lh "$IPA"
echo "== 完成：$IPA（版本 $VERSION，build $BUILD_NUM）"
