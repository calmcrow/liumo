#!/usr/bin/env bash
# Regenerate the obfuscated configuration header. The C source itself is compiled
# directly into the app binaries (linux runner CMake + Android CMake), so no
# standalone shared library is produced anymore.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
python3 "$HERE/gen_secrets.py"
# Sync generated sources into the Android native dir.
mkdir -p "$HERE/../../android/app/src/main/cpp"
cp "$HERE/zsbtapi.cpp" "$HERE/../../android/app/src/main/cpp/f0.cpp"
cp "$HERE/secrets.inc" "$HERE/../../android/app/src/main/cpp/secrets.inc"
cp "$HERE/android.CMakeLists.txt" "$HERE/../../android/app/src/main/cpp/CMakeLists.txt"
