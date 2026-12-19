# How the release was built

## Sources (exact revisions)

| Tree | Repository | Commit |
|---|---|---|
| OpenWrt (PR #24057 head) | https://github.com/sanderpqr/openwrt (branch `checkpoint-l71`) | `72b9500ee163e4a0877ea01e4dd9d9f630c8fcc8` |
| packages feed | https://github.com/openwrt/packages | `5a7284c15af9074df840dfeb12b9b0d0f4e6a4e5` |
| luci feed | https://github.com/openwrt/luci | `4a3d16e914564ccf239802ad8dd57026c3860dd0` |
| routing feed | https://github.com/openwrt/routing | `ea8633da9c461a9bdc62a0323439d31180762e03` |

Because the pull-request branch may be rebased, the release also carries the source archives of these exact commits
(`openwrt.tar.gz`, `packages.tar.gz`, `luci.tar.gz`, `routing.tar.gz`, GitHub "archive" format).
Version string: `r38194-72b9500ee1`.

## Firmware image

[`build-l71w.sh`](build-l71w.sh) is the script that produced the release images (Ubuntu 24.04 in WSL2, as a normal
user). It takes one argument: a folder with the four source archives above. It unpacks them, links the feeds, adds
[`99-l71w-language`](99-l71w-language) (sets the LuCI language to Russian on first boot; drop it for English), writes
[`requested.config`](requested.config), runs `make defconfig`, checks that every requested option survived, and builds.
[`selected.config`](selected.config) is the resulting `diffconfig`.

## Extra packages (kernel modules) for this exact image

OpenWrt only accepts kernel modules whose `kernel` package matches the running image. The hash after the kernel
version (`6.18.60~e4fecbcbfe5c98cf96db934e2a417307`) is an md5 of every enabled kernel option, **including modules**.
Enabling more modules later changes the hash, so new `kmod-*` packages would refuse to install on the existing image.

To add modules without reflashing we pinned the hash, see [`vermagic-pin.diff`](vermagic-pin.diff), and enabled the
packages in [`extra-packages.config`](extra-packages.config) as `=m`. This is only safe if the built-in (`=y`) part of
the kernel does not change. We checked it before using the modules:

- `.config.set` of the kernel (the input the hash is computed from): no `=y` changes, only 14 new `=m` modules;
- the full kernel `.config` showed `RD_*`/`DECOMPRESS_*` differences, which turned out to be the difference between the
  initramfs and the normal kernel variant; the router's running kernel has those decompressors built in (`/proc/kallsyms`);
- `CONFIG_USB_SERIAL_GENERIC=y` belongs to the new `usbserial.ko` module itself.

On the router all 14 new modules load without "version magic" / "unknown symbol" errors.

Building more modules the same way: apply the diff, add `CONFIG_PACKAGE_kmod-…=m`, `make defconfig`,
`make target/linux/compile`, compare `=y` lines of `build_dir/target-*/linux-*/linux-6.18.60/.config.set` with the
original, and only then `make package/kernel/linux/compile`.

## Second image (12.12.2026)

Some features could not be added as packages: per-device traffic accounting (`nlbwmon`) needs
`kmod-nf-conntrack-netlink`, which turns on `CONFIG_NF_CONNTRACK_EVENTS=y` and `CONFIG_NETFILTER_NETLINK_GLUE_CT=y`
in the kernel itself. That changes the kernel hash, so the second image is a full rebuild without the vermagic pin
(kernel `6.18.60~7a850032399ab5e4d889654ba170ccce`).

[`build-image-20261212.sh`](build-image-20261212.sh) runs in the tree prepared by `build-l71w.sh`. It builds
`requested.config` + the 41 packages of [`extra-packages.config`](extra-packages.config) (as `=y`) +
[`image-20261212.config`](image-20261212.config): UPnP/NAT-PMP (`miniupnpd-nftables`), `nlbwmon`, Wake-on-LAN
(`etherwake`), DLNA (`minidlna`), `kmod-fs-vfat`/`exfat`/`ntfs3` and their LuCI apps with Russian translations.
The image has 288 packages (217 in the first one; none removed).

Two things needed fixing:

- `minidlna` depends on the full `libffmpeg`. With the video/DRM options off (they would pull in video support the
  router has no use for), ffmpeg 9.0.1 still builds the `deinterlace_v4l2m2m` filter, which has no configure
  dependencies and needs `drm_fourcc.h`. [`feed-fixes/ffmpeg-deinterlace-v4l2m2m.diff`](feed-fixes/ffmpeg-deinterlace-v4l2m2m.diff)
  disables the filter whenever libdrm is off; the script applies it to the packages feed.
- In WSL the Windows `PATH` is inherited; an entry with a space (`C:\Program Files\…`) makes `find -execdir` in the
  final install step fail. The script sets a clean `PATH`, as `build-l71w.sh` does.

After a `sysupgrade` with kept settings, init scripts that you added yourself (for example Tailscale from the recipes)
lose their `/etc/rc.d` start links: add those links to `/etc/sysupgrade.conf`, or run `/etc/init.d/<name> enable`
again after the upgrade.

## Third image (19.12.2026)

The pull request was rebased on 22-24 Nov 2026 (head `2e24477a80`: LED triggers for Wi-Fi, USB and SD, a common DTS file,
a config refresh), and OpenWrt main moved on with security fixes. The third image puts the five commits of the pull
request on top of OpenWrt main; they apply without conflicts.

| Tree | Repository | Commit |
|---|---|---|
| OpenWrt main | https://github.com/openwrt/openwrt | `03e16606c9cdfb02677352f8d66888ba474e25cd` |
| pull request #24057, five commits cherry-picked on top | https://github.com/openwrt/openwrt/pull/24057 | `2e24477a80ae9781f0137de0ff6a5dece9d50ce6` |
| packages feed | https://github.com/openwrt/packages | `e44b2171cf789ca2ae85cb9df3ddfaaee8851eb8` |
| luci feed | https://github.com/openwrt/luci | `1210823bb4b42fa326b9301ba5552866099a3c8a` |
| routing feed | https://github.com/openwrt/routing | `ea8633da9c461a9bdc62a0323439d31180762e03` |

Version `r39547+5-03e16606c9`, Linux 6.18.68 (`6.18.68~629ea43d84a8a5f9c814fee2c1270f0c`), GCC 15.3 (OpenWrt switched its
default from GCC 14). The requested packages are exactly those of the second image; the only addition is `ustp`, which is
now in OpenWrt's default set for routers. 289 packages.

[`build-image-20261219.sh`](build-image-20261219.sh) needs nothing from the earlier builds: it downloads the sources into
a new folder, applies the pull request and the ffmpeg fix, checks the configuration and builds. It took 56 minutes with
four threads. The release carries the source archives; `openwrt.tar.gz` there already contains the five commits. It has no
Git history, so write the version by hand before building from it: `echo 'r39547+5-03e16606c9' > version`.

We upgraded from the second image with `sysupgrade` and kept settings: 87 seconds until SSH answered, all services came up,
including the ones whose start links are listed in `/etc/sysupgrade.conf`.

## Japanese LuCI packages (18.12.2026)

`luci-japanese-r38194.tar.gz` was built in the tree of the second image, without rebuilding the image. Append
[`japanese-packages.config`](japanese-packages.config) to `.config`, then:

```sh
make defconfig
make package/feeds/luci/luci-base/compile
for a in firewall ksmbd minidlna nlbwmon p910nd package-manager sqm upnp wol; do
    make package/feeds/luci/luci-app-$a/compile
done
```

`luci-japanese-r39547.tar.gz` was built the same way in the tree of the third image.

The packages are `bin/packages/*/luci/luci-i18n-*-ja-*.apk`. Restore the previous `.config` afterwards: otherwise the next
image build includes them (`LUCI_LANG_ja` turns them into `=y`).
