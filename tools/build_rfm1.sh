#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-only
# AURORA for RemoteFM1 (remotefm1.com, the iOS / Android apps): an .rfm1, the firmware's host build in WebAssembly
# (the format: github.com/Quixotic7/remotefm1format), built with FM1VST's toolchain and its Dinghy family glue.
#   tools/build_rfm1.sh [X.Y]          -> build/aurora_fm1-X.Y.rfm1 (default version: dev)
#   GRIMM_REF    the GR!MM commit to build on (tools/build_fwsc.sh's)
#   FM1VST_REF   FM1VST's branch rfm1-manager at a tested commit (its .rfm1 toolchain)
#   RFM1_CMAKE_ARGS  more FM1VST options. LTO, wasm-opt -O3 and -fno-math-errno are on: 0.7x -> 1.8x real time in
#                    wasm3 (the iOS app's interpreter) on a GitHub runner
#   needs Emscripten 6.0.13 (emcc, emnm, wasm-opt on PATH), CMake 3.22+, Python 3 with Pillow and fontTools
set -e
cd "$(dirname "$0")/.."
ROOT="$(pwd)"
VER="${1:-dev}"
GRIMM_REF="${GRIMM_REF:-$(sed -n 's/^GRIMM_REF="\${GRIMM_REF:-\([0-9a-f]*\)}"$/\1/p' tools/build_fwsc.sh)}"
FM1VST_REF="${FM1VST_REF:-e50e77ec41dedd8d8c041186a7d01978c80570e2}"
[ -n "$GRIMM_REF" ] || { echo "build_rfm1: no GRIMM_REF"; exit 1; }
mkdir -p build

# GR!MM's tree with aurora.c in it, without a .git (the .rfm1's commit is AURORA's)
G="$ROOT/build/rfm1-grimm"
rm -rf "$G" build/grimm-rfm1.git
git init -q build/grimm-rfm1.git
git -C build/grimm-rfm1.git fetch -q --depth 1 https://github.com/GRiMMBIENT/grimm "$GRIMM_REF"
mkdir -p "$G"
git -C build/grimm-rfm1.git archive FETCH_HEAD | tar -x -C "$G"
rm -rf build/grimm-rfm1.git
cp firmware/src/aurora.c "$G/firmware/src/aurora.c"

# FM1VST at its commit, AURORA's glue in its Dinghy folder, this checkout as cores/aurora_fm1
F="${FM1VST:-$ROOT/build/fm1vst}"
if [ ! -d "$F/.git" ]; then
    git clone -q --filter=blob:none https://github.com/Quixotic7/FM1VST "$F"
fi
git -C "$F" fetch -q origin "$FM1VST_REF" 2>/dev/null || true
git -C "$F" checkout -q "$FM1VST_REF"
cp -R tools/rfm1/. "$F/core-glue/dinghy/"
mkdir -p "$F/cores"
rm -rf "$F/cores/aurora_fm1"
ln -s "$ROOT" "$F/cores/aurora_fm1"

cmake -S "$F" -B build/rfm1-cmake -DFM1_RFM1_ONLY=ON -DFM1_PUBLIC_BUILD=ON -DFM1_ONLY_CORES=aurora_fm1 \
      -DFM1_RFM1_TKDEMO=OFF -DAURORA_RFM1_VERSION="$VER" \
      -DFM1_RFM1_LTO=ON -DFM1_RFM1_POST_OPT=-O3 -DFM1_RFM1_EXTRA_CFLAGS=-fno-math-errno $RFM1_CMAKE_ARGS
cmake --build build/rfm1-cmake --target rfm1_aurora_fm1 rfm1_run -j"$(nproc 2>/dev/null || echo 4)"
OUT="build/rfm1-cmake/rfm1/aurora_fm1-$VER.rfm1"
python3 -I "$F/tools/rfm1_check.py" "$OUT"
build/rfm1-cmake/rfm1_run "$OUT"
cp "$OUT" "build/aurora_fm1-$VER.rfm1"
echo "build_rfm1: build/aurora_fm1-$VER.rfm1"
