#!/bin/bash
set -e
SDK_URL="https://downloads.openwrt.org/releases/25.12.2/targets/ramips/mt7621/openwrt-sdk-25.12.2-ramips-mt7621_gcc-14.3.0_musl.Linux-x86_64.tar.zst"
echo "=== 下载 SDK ==="
curl -L --retry 3 -o sdk.tar.zst "$SDK_URL"
mkdir -p sdk && tar --zstd -xf sdk.tar.zst -C sdk --strip-components=1
SDKDIR=$PWD/sdk
KDIR=$(find "$SDKDIR/build_dir" -type d -name 'linux-6.12.74' | head -1)
TC=$(find "$SDKDIR/staging_dir" -type d -name 'toolchain-mipsel_24kc_gcc-14.3.0_musl' | head -1)
export PATH="$TC/bin:$SDKDIR/staging_dir/host/bin:$PATH"
echo "KDIR=$KDIR"
echo "TC=$TC"

echo "=== 安装 bc ==="
sudo apt-get update -qq && sudo apt-get install -y -qq bc

echo "=== 编译驱动 ==="
cd driver
# 直接用内核 build 系统编译（out-of-tree 标准方式）
make ARCH=mips CROSS_COMPILE=mipsel-openwrt-linux-musl- \
  -C "$KDIR" M="$PWD" \
  EXTRA_CFLAGS="-I$PWD/include -I$PWD/platform -DCONFIG_LITTLE_ENDIAN -DCONFIG_IOCTL_CFG80211 -DRTW_USE_CFG80211_STA_EVENT -DCONFIG_RADIO_WORK -DPLATFORM_LINUX -DCONFIG_PHL_PLATFORM_LINUX -DCONFIG_PHL_ARCH" \
  modules 2>&1 | tail -100 || true

echo "=== 产物 ==="
find . -name '*.ko' -type f -print
ls -la *.ko 2>/dev/null || true
