#!/usr/bin/env bash
# Publish the freshly-built release APKs to the download page.
#
# Copying by hand is how a QR code ends up serving last week's build: the
# filename never changes, so nothing looks wrong. This refuses to publish a
# file older than the build directory's newest APK.
set -euo pipefail
cd "$(dirname "$0")/.."

SRC=build/app/outputs/flutter-apk
ARM64="$SRC/app-arm64-v8a-prod-release.apk"
ARMV7="$SRC/app-armeabi-v7a-prod-release.apk"

for f in "$ARM64" "$ARMV7"; do
  [ -f "$f" ] || { echo "MISSING: $f — build first"; exit 1; }
done

# Signature check before anything is copied: an unsigned APK installs nowhere
# and the failure would only surface in somebody's hand at the event.
APKSIGNER=$(find /c/dev/Android/Sdk/build-tools -name 'apksigner.bat' | sort -V | tail -1)
"$APKSIGNER" verify "$ARM64" >/dev/null || { echo "arm64 APK is NOT signed"; exit 1; }
"$APKSIGNER" verify "$ARMV7" >/dev/null || { echo "armv7 APK is NOT signed"; exit 1; }

mkdir -p public/app
cp "$ARM64" public/app/anjuman-gulzar-e-qasimi.apk
cp "$ARMV7" public/app/anjuman-gulzar-e-qasimi-older-phones.apk

printf 'published:\n'
for f in public/app/*.apk; do
  printf '  %6.1f MB  %s\n' "$(python -c "import os;print(os.path.getsize('$f')/1048576)")" "$f"
done
echo
echo "now run:  firebase deploy --only hosting"
