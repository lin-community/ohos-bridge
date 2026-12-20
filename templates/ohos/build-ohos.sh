#!/usr/bin/env bash
# Cross-compile a Lin library for OpenHarmony with zero OHOS NDK!
#
# Lin compiles directly to native ELF64 OpenHarmony shared (.so) and static (.a)
# libraries for:
#   - aarch64-ohos     -> libs/arm64-v8a/
#   - riscv64-ohos     -> libs/riscv64/
#   - loongarch64-ohos -> libs/loongarch64/
#
# Usage:
#   ./build-ohos.sh [--shared | --static]
#   LIN_ENTRY=src/lib.lin LIB_NAME=my_lib_lin TARGETS="aarch64-ohos riscv64-ohos loongarch64-ohos" ./build-ohos.sh
set -euo pipefail

LIN_BIN="${LIN_BIN:-lin}"
LIN_ENTRY="${LIN_ENTRY:-src}"
LIB_NAME="${LIB_NAME:-lin_native_lin}"
OUT_DIR="${OUT_DIR:-libs}"
LINK_MODE="${LINK_MODE:-shared}"
TARGETS="${TARGETS:-aarch64-ohos riscv64-ohos loongarch64-ohos}"

for arg in "$@"; do
  case "$arg" in
    --static) LINK_MODE="static" ;;
    --shared) LINK_MODE="shared" ;;
    -h|--help)
      echo "Usage: $0 [--shared | --static]"
      echo "Env vars: LIN_BIN, LIN_ENTRY, LIB_NAME, OUT_DIR, TARGETS"
      exit 0
      ;;
  esac
done

if [ "$LINK_MODE" = "static" ]; then
  BUILD_FLAG="--static"
  EXT="a"
else
  BUILD_FLAG="--shared"
  EXT="so"
fi

for target in $TARGETS; do
  case "$target" in
    aarch64-ohos)     ohos_abi="arm64-v8a" ;;
    riscv64-ohos)     ohos_abi="riscv64" ;;
    loongarch64-ohos) ohos_abi="loongarch64" ;;
    *)
      echo "Unsupported OpenHarmony target: $target (expected aarch64-ohos, riscv64-ohos, or loongarch64-ohos)" >&2
      exit 1
      ;;
  esac
  mkdir -p "$OUT_DIR/$ohos_abi"
  out_path="$OUT_DIR/$ohos_abi/lib${LIB_NAME}.${EXT}"
  echo "[ohos-bridge] $LIN_BIN build $LIN_ENTRY --target $target $BUILD_FLAG -o $out_path"
  "$LIN_BIN" build "$LIN_ENTRY" --target "$target" "$BUILD_FLAG" -o "$out_path"
done
