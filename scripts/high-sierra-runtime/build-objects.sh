#!/bin/bash
set -euo pipefail
out=${1:?pass object output directory}
src=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$out"
flags=(-arch x86_64 -mmacosx-version-min=10.13 -Os)
xcrun --sdk macosx clang "${flags[@]}" -c "$src/stack-probe.S" -o "$out/ncode-stack-probe.o"
xcrun --sdk macosx clang "${flags[@]}" -fvisibility=hidden -c "$src/aligned-alloc.c" -o "$out/ncode-aligned-alloc.o"
nm -gjU "$out/ncode-stack-probe.o" | grep -Fxq ____chkstk_darwin
nm -gjU "$out/ncode-aligned-alloc.o" | grep -Fxq _aligned_alloc
