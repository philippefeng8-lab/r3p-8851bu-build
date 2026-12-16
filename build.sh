#!/bin/bash
set -euo pipefail
SDK_URL="https://downloads.openwrt.org/releases/25.12.2/targets/ramips/mt7621/openwrt-sdk-25.12.2-ramips-mt7621_gcc-14.3.0_musl.Linux-x86_64.tar.zst"

echo "=== Download SDK ==="
curl -L --retry 3 -o sdk.tar.zst "$SDK_URL"
mkdir -p sdk && tar --zstd -xf sdk.tar.zst -C sdk --strip-components=1
SDKDIR=$PWD/sdk
KDIR=$(find "$SDKDIR/build_dir" -type d -name 'linux-6.12.74' | head -1)
TC=$(find "$SDKDIR/staging_dir" -type d -name 'toolchain-mipsel_24kc_gcc-14.3.0_musl' | head -1)
export PATH="$TC/bin:$SDKDIR/staging_dir/host/bin:$PATH"
export STAGING_DIR="$SDKDIR/staging_dir"
echo "KDIR=$KDIR"
echo "TC=$TC"

echo "=== Build driver via its own Makefile ==="
cd driver
make KSRC="$KDIR" \
     ARCH=mips \
     CROSS_COMPILE=mipsel-openwrt-linux-musl- \
     KBUILD_MODPOST_WARN=1 \
     KCFLAGS="-Wno-error -Wno-error=enum-conversion -Wno-error=incompatible-pointer-types -Wno-error=int-conversion" \
     modules 2>&1 | tee /tmp/build.log | tail -150

echo "=== Products ==="
find . -name '*.ko' -type f -print
ls -la ./*.ko 2>/dev/null || true
# 若没有 .ko，打印错误并失败
if ! ls ./*.ko >/dev/null 2>&1; then
  echo "ERROR: no .ko produced"
  grep -iE "error|No rule|undefined|failed" /tmp/build.log | head -40 || true
  exit 1
fi
echo "BUILD OK"
