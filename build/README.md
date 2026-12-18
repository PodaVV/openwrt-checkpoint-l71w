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

The packages are `bin/packages/*/luci/luci-i18n-*-ja-*.apk`. Restore the previous `.config` afterwards: otherwise the next
image build includes them (`LUCI_LANG_ja` turns them into `=y`).
