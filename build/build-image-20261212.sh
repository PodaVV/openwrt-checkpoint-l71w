#!/usr/bin/env bash
# Second image (12.12.2026): the tree prepared by build-l71w.sh plus the 41 extra packages and the additions of
# image-20261212.config built in. Run as the build user after build-l71w.sh, with the vermagic pin NOT applied.
set -euo pipefail
export LC_ALL=C
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
export TZ=UTC
here="$(cd "$(dirname "$0")" && pwd)"
src="$HOME/openwrt"
feeds="$HOME/l71w-feeds"
cd "$src"
# ffmpeg 9.0.1: deinterlace_v4l2m2m has no configure dependencies and needs drm_fourcc.h; minidlna needs libffmpeg
# without libdrm here, so the filter is disabled whenever libdrm is off.
if ! grep -qF -- '--disable-filter=deinterlace_v4l2m2m' "$feeds/packages/multimedia/ffmpeg/Makefile"; then
    patch -d "$feeds/packages" -p1 < "$here/feed-fixes/ffmpeg-deinterlace-v4l2m2m.diff"
fi
mkdir -p files/etc
printf 'Check Point L-71W, OpenWrt r38194-72b9500ee1, build %s: built in UPnP/NAT-PMP, nlbwmon, WOL, minidlna, FAT/exFAT/NTFS, printer, USB modems/phones\n' "$(date -u +%F)" > files/etc/l71w-build
{ tr -d '\r' < "$here/requested.config"
  tr -d '\r' < "$here/extra-packages.config" | sed 's/=m$/=y/'
  tr -d '\r' < "$here/image-20261212.config"
} > .config
cp .config "$HOME/requested-20261212.config"
make defconfig >"$HOME/defconfig-20261212.log" 2>&1
while IFS= read -r line; do
    [[ "$line" == *=y ]] || continue
    grep -Fxq "$line" .config || { echo "Unresolved config $line"; exit 2; }
done <"$HOME/requested-20261212.config"
echo CONFIG_OK
./scripts/diffconfig.sh >"$HOME/selected-20261212.config"
make -j8 download >"$HOME/download-20261212.log" 2>&1
echo SOURCES_DOWNLOADED
make -j6 >"$HOME/compile-20261212.log" 2>&1 || make -j1 V=s >"$HOME/compile-20261212-j1.log" 2>&1
echo BUILD_OK
