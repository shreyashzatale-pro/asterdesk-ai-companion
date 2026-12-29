#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-$HOME/Library/Android/sdk}}"
BT="$SDK/build-tools/35.0.0"
API="$SDK/platforms/android-35/android.jar"
[[ -x "$BT/aapt2" && -f "$API" ]] || { echo "Install Android SDK platform 35 and build-tools 35.0.0 first.";exit 1; }
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/classes" "$WORK/dex"
if [[ -n "${ECJ_JAR:-}" ]];then
 java -jar "$ECJ_JAR" -source 8 -target 8 -encoding UTF-8 -bootclasspath "$API:$BT/core-lambda-stubs.jar" -d "$WORK/classes" src/com/shreyash/astermobile/*.java
else
 javac -source 8 -target 8 -encoding UTF-8 -bootclasspath "$API:$BT/core-lambda-stubs.jar" -d "$WORK/classes" src/com/shreyash/astermobile/*.java
fi
"$BT/aapt2" compile --dir res -o "$WORK/resources.zip"
"$BT/aapt2" link -I "$API" --manifest AndroidManifest.xml -A assets -o "$WORK/unsigned.apk" "$WORK/resources.zip"
(cd "$WORK/classes" && zip -qr "$WORK/classes.jar" .)
"$BT/d8" --lib "$API" --min-api 26 --output "$WORK/dex" "$WORK/classes.jar"
(cd "$WORK/dex" && zip -q "$WORK/unsigned.apk" classes.dex)
"$BT/zipalign" -f 4 "$WORK/unsigned.apk" "$WORK/aligned.apk"
IDENTITY="$HOME/.asterdesk-mobile-signing"
umask 077
mkdir -p "$IDENTITY"
if [[ ! -f "$IDENTITY/mobile.p12" ]];then
 openssl rand -hex 24 > "$IDENTITY/password"
 keytool -genkeypair -keystore "$IDENTITY/mobile.p12" -storepass:file "$IDENTITY/password" -alias astermobile -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=AsterDesk Mobile Local,O=AsterDesk"
fi
"$BT/apksigner" sign --ks "$IDENTITY/mobile.p12" --ks-pass "file:$IDENTITY/password" --ks-key-alias astermobile --out AsterDesk-Mobile-local.apk "$WORK/aligned.apk"
"$BT/apksigner" verify --verbose AsterDesk-Mobile-local.apk
echo "Built AsterDesk-Mobile-local.apk. The first locally signed build cannot update an APK signed with a different key; back up shared memory before changing signing identities."
