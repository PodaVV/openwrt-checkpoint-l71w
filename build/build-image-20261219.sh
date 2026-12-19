#!/usr/bin/env bash
# Third image (19.12.2026): OpenWrt main + the five commits of pull request 24057, with the package set of the second
# image. Self-contained: it downloads everything into a new folder and does not use the trees of the earlier images.
# Usage (Ubuntu 24.04, normal user): build-image-20261219.sh <new folder> [jobs]
set -euo pipefail
export LC_ALL=C TZ=UTC
# A clean PATH: in WSL the Windows PATH has entries with spaces, which break `find -execdir` in the final install step.
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
here="$(cd "$(dirname "$0")" && pwd)"
top="$(realpath -m "$1")"
jobs="${2:-4}"
base=03e16606c9cdfb02677352f8d66888ba474e25cd   # openwrt/openwrt main, 19.12.2026
port=2e24477a80ae9781f0137de0ff6a5dece9d50ce6   # head of pull request 24057, 24.11.2026
mkdir "$top"
mkdir "$top/feeds-src" "$top/logs"
cd "$top"

# The full commit history (without old file contents) is needed for the revision number, r39547+5.
git clone -q --filter=blob:none --no-checkout --single-branch -b main https://github.com/openwrt/openwrt.git openwrt
git -C openwrt fetch -q --filter=blob:none https://github.com/openwrt/openwrt.git "$port"
git -C openwrt checkout -q -b l71w "$base"
git -C openwrt -c user.name=l71w-build -c user.email=build@localhost cherry-pick "$port~5..$port" >"$top/logs/cherry-pick.log"

feed() {
    git init -q "feeds-src/$1"
    git -C "feeds-src/$1" remote add origin "https://github.com/openwrt/$1.git"
    git -C "feeds-src/$1" fetch -q --filter=blob:none --depth="$3" origin "$2"
    git -C "feeds-src/$1" checkout -q --detach FETCH_HEAD
    echo "src-link $1 $top/feeds-src/$1" >>openwrt/feeds.conf
}
feed packages e44b2171cf789ca2ae85cb9df3ddfaaee8851eb8 1
feed luci 1210823bb4b42fa326b9301ba5552866099a3c8a 3500   # LuCI package versions are taken from its history
feed routing ea8633da9c461a9bdc62a0323439d31180762e03 1
# ffmpeg without libdrm: see "Second image" in README.md
tr -d '\r' <"$here/feed-fixes/ffmpeg-deinterlace-v4l2m2m.diff" | patch -d feeds-src/packages -p1

cd openwrt
./scripts/feeds update -a >"$top/logs/feed-update.log" 2>&1
./scripts/feeds install -a >"$top/logs/feed-install.log" 2>&1
mkdir -p files/etc/uci-defaults
tr -d '\r' <"$here/99-l71w-language" >files/etc/uci-defaults/99-l71w-language
chmod 755 files/etc/uci-defaults/99-l71w-language
printf 'Check Point L-71W, OpenWrt %s (main 03e16606c9 + PR 24057 at 2e24477a80), build 2026-12-19: package set of the 2026-12-12 image\n' \
    "$(./scripts/getver.sh)" >files/etc/l71w-build

{ tr -d '\r' <"$here/requested.config"
  tr -d '\r' <"$here/extra-packages.config" | sed 's/=m$/=y/'
  tr -d '\r' <"$here/image-20261212.config"
} >"$top/requested.config"
cp "$top/requested.config" .config
make defconfig >"$top/logs/defconfig.log" 2>&1
while IFS= read -r line; do
    [[ "$line" == *=y ]] || continue
    grep -Fxq "$line" .config || { echo "Unresolved config $line"; exit 2; }
done <"$top/requested.config"
echo CONFIG_OK
./scripts/diffconfig.sh >"$top/selected.config"
make -j8 download >"$top/logs/download.log" 2>&1
echo SOURCES_DOWNLOADED
make -j"$jobs" >"$top/logs/compile.log" 2>&1 || {
    grep -E '^ *ERROR:|failed to build|\*\*\*' "$top/logs/compile.log" | tail -n 15
    exit 1
}
echo "BUILD_OK: $top/openwrt/bin/targets/alpine/al21200"
