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

## Fourth image (23.12.2026)

The sources of the third image, unchanged (the same OpenWrt tree and feed commits, so the release carries the same source
archives), with a driver fix and mwan3 built in.

**Byte counters.** In 1G mode (RGMII and SGMII; the L-71W uses them on all three Ethernet ports) the MAC counts bytes in
32-bit registers, and the `al_eth` driver passed those values on unchanged. `rx/tx bytes` in `/proc/net/dev`, `ip -s link`
and LuCI started again from zero every 4 GiB, about every 34 seconds at 1 Gbit/s.
[`kernel-patches/900-al_eth-keep-64-bit-counters.patch`](kernel-patches/900-al_eth-keep-64-bit-counters.patch) keeps
64-bit totals in the driver: it reads the hardware counters every 10 seconds and adds the 32-bit difference since the
last read. `ethtool -S` is not changed. We reported the problem in the
[pull request](https://github.com/openwrt/openwrt/pull/24057#issuecomment-7970436050); if the port gets its own fix,
a later image will use that one.

**mwan3** (several internet connections: failover or load balancing) is built in with its LuCI app and the Russian
translation, [`mwan3.config`](mwan3.config). mwan3's own default configuration has its IPv6 members (`wan6`, `wanb6`)
disabled, and a policy with no member online rejects the traffic (`last_resort` defaults to `unreachable`). With that
configuration IPv6 traffic to the internet would be rejected until mwan3 is set up.
[`feed-fixes/mwan3-last-resort-default.diff`](feed-fixes/mwan3-last-resort-default.diff) adds
`option last_resort 'default'` to the five default policies: when none of their members is online, traffic uses the main
routing table, as without mwan3. A configuration you wrote yourself is not touched: `sysupgrade` keeps
`/etc/config/mwan3`, and the default one is only used when there is none (a fresh install, or an upgrade from an image
without mwan3).

The package set is that of the third image plus `mwan3`, `luci-app-mwan3`, `luci-i18n-mwan3-ru` and what they pull in
(`iptables-nft`, `ip6tables-nft`, `ipset` and a few kernel modules): 314 packages, none removed. The built-in (`=y`) part of
the kernel configuration is the same as in the third image except `CONFIG_NETFILTER_XTABLES_LEGACY=y`, which comes with
the iptables modules; kernel `6.18.68~ec09ec8f…`, so kernel modules of the third image do not fit this one.

[`build-image-20261223.sh`](build-image-20261223.sh) is self-contained like the script of the third image. We first built
the image with this script before the mwan3 fix was added to it (with the download folder of the third image linked in,
the same source files); that image runs on our unit. Then we applied the diff in the same tree and rebuilt: the release
image has the same kernel and packages, except the rebuilt `mwan3` package. The final script was checked from scratch
up to `CONFIG_OK`: the same configuration and the same patched files as the tree of the release image.

On our unit we upgraded from the third image with `sysupgrade` and kept settings (about two minutes until SSH answered),
then sent 4.8 GB through a LAN port: `ip -s link` showed 5.0 GB sent on `eth1`, without restarting from zero. Our unit
runs the build from before the mwan3 fix; it has its own mwan3 configuration, so the default one is not used there.

## Fifth image (24.12.2026)

The fourth image with a different counter fix. On 23 Dec 2026 the author of the pull request added his own one, so ours is
no longer needed. [`900-al_eth-count-packets-and-bytes-in-software.patch`](kernel-patches/900-al_eth-count-packets-and-bytes-in-software.patch)
is his change, unmodified: the difference of `al_eth.c` between commits `2e24477a80` (used in this image) and `35bef23de1`
of the pull request. The rest of the pull request stays at `2e24477a80`.

The driver now counts packets and bytes itself, in 64 bits, instead of reading the MAC registers. The byte counters
include the 14-byte Ethernet header, as the kernel documentation (`if_link.h`) asks; the MAC registers, and so our patch,
leave it out. Frames that the address filter drops are no longer counted. `ethtool -S` still shows the hardware counters.

The configuration, the 314 packages and the kernel hash are those of the fourth image, so its Japanese packages fit.
[`build-image-20261224.sh`](build-image-20261224.sh) is the script of the fourth image with the other patch. The release
image was built in the tree of the fourth image after `make target/linux/clean`. Our unit runs an image that differs from it
only in the text of `/etc/l71w-build`; the kernel and all other files are byte-identical.

Checked on our unit: 4.8 GB in each direction through `eth1` (RGMII) without restarting from zero, and the packet counts
match the MAC counters; [details](https://github.com/openwrt/openwrt/pull/24057#issuecomment-8039102334).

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
`luci-japanese-r39547-20261223.tar.gz` was built in the tree of the fourth image with one more line in `.config`,
`CONFIG_PACKAGE_luci-i18n-mwan3-ja=m`, and `mwan3` added to the list of apps: 11 packages. `apk add --simulate` of all 11
on the fourth image passes.

The packages are `bin/packages/*/luci/luci-i18n-*-ja-*.apk`. Restore the previous `.config` afterwards: otherwise the next
image build includes them (`LUCI_LANG_ja` turns them into `=y`).
