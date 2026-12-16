#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")" && pwd)"
module="$root/multiple_flutters_module"
host="$root/multiple_flutters_android"
case "${1:-android-arm64}" in
  android-arm64) target=android-arm64; abi=arm64-v8a ;;
  android-x64) target=android-x64; abi=x86_64 ;;
  android-arm) target=android-arm; abi=armeabi-v7a ;;
  *) echo 'Usage: build_android_deferred_repro.sh [android-arm64|android-x64|android-arm]' >&2; exit 2 ;;
esac
command -v flutter >/dev/null
command -v python3 >/dev/null
sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [[ ! -d "$sdk" ]]; then
  echo 'Set ANDROID_HOME to your Android SDK with API 36 installed.' >&2
  exit 2
fi
export ANDROID_HOME="$(cd "$sdk" && pwd)"

# Resolve this module without resolving the entire samples workspace.
override="$module/pubspec_overrides.yaml"
if [[ ! -e "$override" ]]; then
  printf 'resolution:\n' > "$override"
  trap 'rm -f "$override"' EXIT
fi
(cd "$module" && flutter pub get)
(cd "$host" && ./gradlew :app:assembleRelease "-Ptarget-platform=$target")

apk="$host/app/build/outputs/apk/release/app-release.apk"
python3 "$root/verify_deferred_apk.py" "$apk" "$abi"
