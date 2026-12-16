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

echo "=== Build driver against backports-6.18.7 headers ==="
# R3P runtime cfg80211/mac80211 is OpenWrt backports-6.18.7, whose struct wiphy
# layout differs from stock 6.12 kernel headers (3120 vs 3214 bytes).
# Compile against backport headers so ABI matches, otherwise wiphy_register
# returns -EINVAL (freq_offset >= 1000 WARN at core.c:917).
BP="$PWD/backports"
if [ ! -f "$BP/include/net/cfg80211.h" ]; then
  echo "ERROR: backport headers missing at $BP"
  exit 1
fi
BPCFG="-DCPTCFG_CFG80211=1 -DCPTCFG_MAC80211=1 -DCPTCFG_WLAN=1 -DCPTCFG_CFG80211_CERTIFICATION_ONUS=1 -DCPTCFG_MAC80211_MESH=1 -DCPTCFG_MAC80211_RC_MINSTREL=1 -DCPTCFG_MAC80211_RC_MINSTREL_HT=1 -DCPTCFG_MAC80211_RC_DEFAULT_MINSTREL=1"

# Overlay backport headers into the SDK kernel tree so #include <net/cfg80211.h>
# resolves to the 6.18.7 layout matching R3P runtime (struct wiphy 3214 vs 3120).
# EXTRA_CFLAGS -I loses to kernel's own -I order, so physical overlay is required.
echo "=== Overlay backport headers into kernel tree ==="
# Only overlay include/ (contains struct wiphy in net/cfg80211.h).
# Do NOT overlay backport-include/ — those use #include_next and would break
# if copied into the same dir as kernel headers.
cp -a "$BP/include/." "$KDIR/include/"
grep -q 'freq_offset' "$KDIR/include/net/cfg80211.h" && echo "overlay OK"

cd driver
make KSRC="$KDIR" \
     ARCH=mips \
     CROSS_COMPILE=mipsel-openwrt-linux-musl- \
     KBUILD_MODPOST_WARN=1 \
     USER_EXTRA_CFLAGS="-I$BP/backport-include -include linux/hrtimer.h $BPCFG" \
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
