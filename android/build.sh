#!/bin/bash
# 我的搜题 HD - Android 打包脚本（aapt2 + javac + d8 + apksigner，不用 Gradle）
# 用法：ANDROID_SDK=~/android-sdk JAVA_HOME=~/jdk8 bash android/build.sh
set -e

SDK="${ANDROID_SDK:-$HOME/android-sdk}"
BT="${BUILD_TOOLS:-$SDK/build-tools/34.0.0}"
JAR="${PLATFORM_JAR:-$SDK/platforms/android-35/android.jar}"
JAVA_HOME="${JAVA_HOME:-$HOME/jdk21}"
export JAVA_HOME
export PATH="$JAVA_HOME/bin:$BT:$PATH"
JAVAC8="${JAVAC8:-$JAVA_HOME/bin/javac}"

PROJ="$(cd "$(dirname "$0")" && pwd)"
SRC="$PROJ/app/src/main"
OUT="$PROJ/build"
rm -rf "$OUT"
mkdir -p "$OUT/gen" "$OUT/classes" "$OUT/dex" "$OUT/res_flat"

echo "== 1. aapt2 compile"
"$BT/aapt2" compile --dir "$SRC/res" -o "$OUT/res_flat/res.zip"

echo "== 2. aapt2 link"
"$BT/aapt2" link \
  -o "$OUT/base.apk" \
  -I "$JAR" \
  --manifest "$SRC/AndroidManifest.xml" \
  $( [ -d "$SRC/assets" ] && echo "-A $SRC/assets" ) \
  --java "$OUT/gen" \
  --min-sdk-version 29 \
  --target-sdk-version 34 \
  --version-code 27 \
  --version-name 2.7 \
  "$OUT/res_flat/res.zip"

echo "== 3. javac"
find "$SRC/java" "$OUT/gen" -name "*.java" > "$OUT/sources.txt"
"$JAVAC8" -source 8 -target 8 -bootclasspath "$JAR" -classpath "$JAR" \
  -encoding UTF-8 -nowarn -d "$OUT/classes" @"$OUT/sources.txt" 2>&1 | grep -v "bootstrap class path" || true
if [ ! -f "$OUT/classes/com/mysouti/hd/MainActivity.class" ]; then
  echo "!! javac 失败"; exit 1
fi

echo "== 4. d8"
"$BT/d8" --release --min-api 29 --lib "$JAR" --output "$OUT/dex" \
  $(find "$OUT/classes" -name "*.class")

echo "== 5. 打包 dex"
cd "$OUT"
cp base.apk unaligned.apk
zip -q -j unaligned.apk dex/classes.dex

echo "== 6. zipalign"
"$BT/zipalign" -f -p 4 unaligned.apk aligned.apk

echo "== 7. 签名"
KS="$PROJ/debug.keystore"
if [ ! -f "$KS" ]; then
  keytool -genkeypair -v -keystore "$KS" -storepass android -keypass android \
    -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10950 \
    -dname "CN=Sou Ti HD, O=Personal, C=CN" >/dev/null 2>&1
fi
"$BT/apksigner" sign --ks "$KS" --ks-pass pass:android --key-pass pass:android \
  --ks-key-alias androiddebugkey --v1-signing-enabled true --v2-signing-enabled true \
  --v3-signing-enabled true --out "$PROJ/SouTiHD-Android-v2.7.apk" aligned.apk

echo "== 8. 校验"
"$BT/apksigner" verify --print-certs "$PROJ/SouTiHD-Android-v2.7.apk" | head -5
"$BT/aapt2" dump badging "$PROJ/SouTiHD-Android-v2.7.apk" | head -4
ls -lh "$PROJ/SouTiHD-Android-v2.7.apk"
