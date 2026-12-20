#!/usr/bin/env bash
# Regenerate the obfuscated secrets header. The C source itself is compiled
# directly into the app binaries (linux runner CMake + Android CMake), so no
# standalone shared library is produced anymore.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
python3 "$HERE/gen_secrets.py"
# Sync generated sources into the Android native dir.
cp "$HERE/zsbtapi.cpp" "$HERE/../../android/app/src/main/cpp/f0.cpp"
cp "$HERE/secrets.inc" "$HERE/../../android/app/src/main/cpp/secrets.inc"
mkdir -p "$HERE/../../android/app/src/main/cpp"
if [ ! -f "$HERE/../../android/app/src/main/cpp/CMakeLists.txt" ]; then
cat > "$HERE/../../android/app/src/main/cpp/CMakeLists.txt" <<'CM'
cmake_minimum_required(VERSION 3.18)
project(f0 LANGUAGES CXX)
# Obfuscated config store, baked into a neutrally-named library. No plaintext
# strings: everything is XOR-encrypted bytes generated at build time.
add_library(f0 SHARED f0.cpp)
target_compile_options(f0 PRIVATE -Os -fvisibility=hidden -std=c++26 -fno-exceptions -fno-rtti)
CM
fi
