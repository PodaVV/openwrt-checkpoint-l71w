#!/usr/bin/env bash
# Fifth image (24.12.2026): the fourth image with another counter fix, i.e. the sources of the third image (OpenWrt main 03e16606c9 + the five commits of pull request
# 24057, the same feeds), plus
#   - kernel-patches/900-al_eth-count-packets-and-bytes-in-software.patch: counter fix by the author of the pull request;
#   - mwan3 + luci-app-mwan3 + luci-i18n-mwan3-ru built in (mwan3.config), with
#     feed-fixes/mwan3-last-resort-default.diff: a policy with no member online uses the main routing table.
# Self-contained: it downloads everything into a new folder and does not use the trees of the earlier images.
# Usage (Ubuntu 24.04, normal user): build-image-20261224.sh <new folder> [jobs]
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
# mwan3 default policies fall back to the main routing table: see "Fourth image" in README.md
tr -d '\r' <"$here/feed-fixes/mwan3-last-resort-default.diff" | patch -d feeds-src/packages -p1

cd openwrt
# The driver patch: the kernel build applies it after files-6.18 is copied into the kernel tree.
pd=target/linux/alpine/patches-6.18
[ -d "$pd" ] || { echo "no $pd"; exit 2; }
[ -e "$pd/900-al_eth-count-packets-and-bytes-in-software.patch" ] && { echo "patch name taken"; exit 2; }
tr -d '\r' <"$here/kernel-patches/900-al_eth-count-packets-and-bytes-in-software.patch" >"$pd/900-al_eth-count-packets-and-bytes-in-software.patch"

./scripts/feeds update -a >"$top/logs/feed-update.log" 2>&1
./scripts/feeds install -a >"$top/logs/feed-install.log" 2>&1
mkdir -p files/etc/uci-defaults
tr -d '\r' <"$here/99-l71w-language" >files/etc/uci-defaults/99-l71w-language
chmod 755 files/etc/uci-defaults/99-l71w-language
printf 'Check Point L-71W, OpenWrt %s (main 03e16606c9 + PR 24057 at 2e24477a80), build 2026-12-24: 2026-12-23 image with the al_eth counter fix of PR 24057 at 35bef23de1\n' \
    "$(./scripts/getver.sh)" >files/etc/l71w-build

{ tr -d '\r' <"$here/requested.config"
  tr -d '\r' <"$here/extra-packages.config" | sed 's/=m$/=y/'
  tr -d '\r' <"$here/image-20261212.config"
  tr -d '\r' <"$here/mwan3.config"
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
echo BUILD_DONE
# Checks: the patched driver is what was compiled, mwan3 and its default config are in the image.
k=$(ls -d build_dir/target-*/linux-alpine_al21200/linux-6.18.*/ | head -1)
[ "$(git hash-object "$k/drivers/net/ethernet/al/al_eth.c")" = a6fdde7616ac99b2d726be621409bd4dcd85960d ] && echo "CHECK al_eth.c = PR 24057 at 35bef23de1: yes" \
    || { echo "CHECK al_eth.c = PR 24057 at 35bef23de1: NO"; exit 3; }
out=bin/targets/alpine/al21200
for p in mwan3 luci-app-mwan3 luci-i18n-mwan3-ru; do
    grep -q "^$p - " "$out"/*.manifest && echo "CHECK $p in manifest: yes" || { echo "CHECK $p in manifest: NO"; exit 3; }
done
n=$(grep -c "last_resort 'default'" build_dir/target-*/root-alpine/etc/config/mwan3)
[ "$n" = 5 ] && echo "CHECK mwan3 default policies with last_resort default: 5" || { echo "CHECK mwan3 last_resort: $n, expected 5"; exit 3; }
(cd "$out" && sha256sum *.bin)
echo "BUILD_OK: $top/openwrt/$out"
