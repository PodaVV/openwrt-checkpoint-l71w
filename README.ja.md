# Check Point L-71W（1430/1450）向け OpenWrt

[English](README.md) | [Русский](README.ru.md)

> この日本語版は、英語版をAIで翻訳したもので、日本語話者による確認は受けていません。内容が異なる場合は[英語版](README.md)を優先してください。誤りを見つけた場合は、Issueで知らせていただけると助かります。

**Check Point L-71W**（セキュリティアプライアンス1430/1450として販売されていたハードウェア）向けの、非公式のOpenWrt SNAPSHOTビルドです。**Sander van Deijck**氏によるOpenWrtのプルリクエスト[#24057](https://github.com/openwrt/openwrt/pull/24057)をもとにしています。このプルリクエストは、Annapurna Labs AlpineターゲットとCheck Point L-71、L-71W、L-72のサポートを追加するものです。執筆時点ではまだオープンで、マージされていません。移植の功績はすべて、その作者とテスターの方々にあります。

このリポジトリで追加しているもの：

- 上記プルリクエストの、すぐに書き込めるビルド。便利なパッケージを含みます（HTTPS対応のLuCI、WireGuard、SQM、SMBサーバー、ext4/USBストレージ）。
- **mini-USBコンソール**経由で実際に書き込んだ記録に基づくインストール手順。
- このイメージ専用の追加カーネルモジュール（USBプリンター、USBモデムとスマートフォンのテザリング、USB LEDトリガー）。
- 簡単な[レシピ集](recipes/README.md)（英語）：前面パネルのLED、microSDのネットワーク共有フォルダー、USBプリントサーバー、スマートフォンを使ったバックアップ回線と自動切り替え、Tailscaleによるリモートアクセス。
- 個人情報を取り除いた、[実際に使用しているルーターの設定](example-config/README.md)（英語）。

> **無保証です。** これは未マージのプルリクエストのスナップショットです。書き込むとCheck Pointのファームウェアは置き換えられます。先にバックアップを取ってください（後述）。純正ファームウェアへの復元は**テストしていません**。

## ハードウェア

プルリクエストの情報による：

| | |
|---|---|
| SoC | Annapurna Labs AL21200、デュアルコア Cortex-A15 @ 1.7 GHz |
| RAM / フラッシュ | 1 GiB DDR3 / 1 GiB NAND |
| イーサネット | WAN、DMZ、LAN×6（Marvell 88E6172スイッチ） |
| Wi-Fi | Qualcomm Atheros QCA9880（802.11ac）、無線は1系統：**2.4 GHzまたは5 GHzのどちらか一方のみ（同時使用不可）** |
| USB | Renesas µPD720202 USB 3.0、USB-Aポート×1 |
| カードリーダー | microSD（内部USB接続のカードリーダー） |
| コンソール | 115200 8N1、mini-USBおよびRJ-45 |

OpenWrtでのインターフェース名：WAN = `eth0`、DMZ = `eth2`、LAN1～LAN6 = `lan1`…`lan6`。

## ダウンロード

[Releases](https://github.com/PodaVV/openwrt-checkpoint-l71w/releases)から入手できます。5種類のイメージがあります。

- [**r39547-20261224**](https://github.com/PodaVV/openwrt-checkpoint-l71w/releases/tag/r39547-20261224)（最新）：r39547-20261223の通信量カウンターの修正を、当方のものからプルリクエストの作者によるものに置き換えたもの。カーネルのドキュメントのとおり、バイト数にEthernetヘッダーが含まれるようになりました。その他はすべて同じです。
- [r39547-20261223](https://github.com/PodaVV/openwrt-checkpoint-l71w/releases/tag/r39547-20261223)：r39547-20261219と同じOpenWrtに、2つの変更を加えたもの。Ethernetポートの通信量カウンターが4 GiBごとにゼロに戻らなくなりました（ドライバーの修正）。また、mwan3（複数のインターネット接続のフェイルオーバーまたは負荷分散）を組み込みました。2026年12月23日から24日まで当方の実機で稼働。最新版で問題が起きた場合はこちらを使用してください。
- [r39547-20261219](https://github.com/PodaVV/openwrt-checkpoint-l71w/releases/tag/r39547-20261219)：2026年12月19日時点のOpenWrtのmainブランチに、プルリクエストのコミットを適用したもの。Linux 6.18.68。dnsmasq、Dropbear、Mbed TLSのセキュリティ修正を含みます。機能はr38194-20261212と同じです。2026年12月19日から23日まで当方の実機で稼働。
- [r38194-20261212](https://github.com/PodaVV/openwrt-checkpoint-l71w/releases/tag/r38194-20261212)：Linux 6.18.60。2026年12月13日から19日まで当方の実機で稼働。以下のすべてに加えて、UPnP/NAT-PMP、端末ごとの通信量の集計（nlbwmon）、DLNAサーバー、Wake-on-LAN、FAT32/exFAT/NTFS、および41個の追加パッケージを組み込み済み。
- [r38194-20261110](https://github.com/PodaVV/openwrt-checkpoint-l71w/releases/tag/r38194-20261110)：最初に公開した、より小さいイメージ。追加パッケージとソースアーカイブはこちらに添付しています。

| ファイル | 内容 |
|---|---|
| `openwrt-alpine-al21200-checkpoint_l-71w-initramfs-kernel.bin` | RAM上で動作するイメージ。初回インストール時にYMODEMで送信する |
| `openwrt-alpine-al21200-checkpoint_l-71w-squashfs-sysupgrade.bin` | NANDに書き込むファームウェア本体 |
| `extra-packages-r38194.tar.gz` | 追加パッケージ41個。r38194-20261110専用（後述） |
| `luci-japanese-r39547-20261223.tar.gz`、`luci-japanese-r39547.tar.gz`、`luci-japanese-r38194.tar.gz` | 日本語インターフェース用パッケージ。それぞれ同じリリースまたはリビジョンのイメージ用（後述） |
| `openwrt.tar.gz`、`packages.tar.gz`、`luci.tar.gz`、`routing.tar.gz` | 使用したコミットそのもののソースコード。r39547-20261224、r39547-20261223、r39547-20261219、r38194-20261110に添付 |
| `*.manifest`、`*.buildinfo`、`SHA256SUMS` | パッケージ一覧、ビルド情報、チェックサム |

最新のビルドはOpenWrt SNAPSHOT `r39547+5-03e16606c9`です（`+5`はプルリクエストのコミット数）。ビルド方法は[build/README.md](build/README.md)（英語）を参照してください。

## ファームウェアの内容

このデバイスの標準的なOpenWrtパッケージに加えて、次のものを含みます：`luci-ssl`、`luci-app-firewall`、`luci-app-package-manager`、`wireguard-tools` + `luci-proto-wireguard`、`sqm-scripts` + `luci-app-sqm` + `kmod-sched-cake`、`ksmbd-server` + `luci-app-ksmbd`、`block-mount`、`e2fsprogs`、`kmod-fs-ext4`、`kmod-usb-storage-uas`、`htop`、LuCIのロシア語翻訳。r39547-20261223とr39547-20261224には`mwan3` + `luci-app-mwan3`も含まれます。完全な一覧は、リリースに添付の`.manifest`ファイルにあります。

初回起動時、LuCIの表示言語は**ロシア語**に設定されています。*System → System → Language and Style*（ロシア語表示では*Система → Система → Язык и тема*）で英語に切り替えられます。LuCIの日本語翻訳はイメージには含まれていませんが、[追加パッケージ](#日本語インターフェース)で利用できます。

そのほかはOpenWrtの標準設定です：LANはLAN1～LAN6で`192.168.1.1/24`、WANはDHCPクライアント、DMZは未設定、Wi-Fiは無効、**rootパスワードは未設定**です。すぐにパスワードを設定してください（`passwd`、またはLuCI上部の案内から）。

## 実機で確認した内容

| 機能 | 状態 |
|---|---|
| mini-USBコンソール（FTDI、COMポートとして認識）経由のインストール、YMODEM、NANDへのsysupgrade | ✅ 2026年11月10日 |
| NANDからの起動、再起動、設定を保持した`sysupgrade` | ✅ |
| WAN（DHCPクライアント）、LANおよびWi-FiへのNAT | ✅ |
| LANポート | ✅ イメージの転送に使用。全ポートは確認していない |
| Wi-Fiアクセスポイント 2.4 GHz、WPA2、802.11n | ✅ 動作する。クライアントの速度は未測定 |
| Wi-Fiクライアント（ステーション）モード | ✅ 別のネットワークに接続し、インターネットを利用できた |
| Wi-Fi 5 GHz | ⬜ 未テスト（自動生成される無線設定の初期値はこちら） |
| microSDカード（ext4、32 GB） | ✅ |
| USBプリンターのネットワークプリンター化（Kyocera FS-1041、p910nd） | ✅ 追加パッケージを使用、テストページを印刷 |
| AndroidのUSBテザリングによるバックアップ回線、自動切り替え | ✅ 追加パッケージを使用（Pixel、`cdc_ncm`） |
| LED：Wi-Fi、インターネット、USB、SD | ✅ [レシピ](recipes/README.md#leds)を使用 |
| Tailscale（ユーザー空間ネットワーキング、サブネットルーター） | ✅ [レシピ](recipes/README.md#remote-access-with-tailscale-no-public-ip-needed)を参照 |
| microSDカードのSMB共有 | ✅ Windows 11からサインイン、書き込み、削除を確認 |
| 4 GiBを超える通信量カウンター（`ip -s link`） | ✅ r39547-20261224：LAN（`eth1`）経由で送受信それぞれ4.8 GBを転送し、ゼロに戻らないこと、パケット数がハードウェアのカウンターと一致することを確認 |
| mwan3：2つのインターネット接続、フェイルオーバー | ✅ 2つ目の接続への切り替えと、元の接続への復帰が自動で行われることを確認 |
| mwan3とIPv6 | ⬜ 未確認 |
| WireGuard、SQM | ⚠️ インストール済みだが、当方では設定していない |
| iPhoneのテザリング、USB LTEモデム | ⚠️ ドライバーは含まれるが未テスト |
| リセットボタン／再起動ボタン | ⬜ 未テスト |
| 純正Check Pointファームウェアへの復元 | ⬜ **未テスト** |

気づいた点：

- 起動時に`rtc-ds1307: hctosys: unable to read the hardware clock`と表示されますが、問題ありません。時計のドライバーは数秒後に読み込まれ、そこで時刻が設定されます（`setting system clock to …`）。当方の実機では、ネットワークなしで起動した直後も時刻は正確でした。
- `xhci-pci-renesas: failed to load firmware renesas_usb_fw.mem, fallback to ROM`：問題ありません。USBはROM内のファームウェアで動作します。
- プリンターをPCからルーターにつなぎ替えたところ、プリンターの電源を入れ直すまで認識されませんでした（`error -71`）。
- チャンネルを「auto」にすると、13チャンネルが選ばれました。12～13チャンネルが見えない機器もあるため、自動選択の範囲を1/6/11に限定しました（`uci set wireless.radio0.channels='1 6 11'`）。

## インストール

必要なもの：WindowsまたはLinuxのPC。CONSOLEポート用のmini-USBケーブル（または、Cisco互換のRJ-45コンソールケーブルとUSB-RS232アダプター）。YMODEM送信に対応した端末ソフト（WindowsではTera Term、Linuxでは`minicom` + `lrzsz`）。LANケーブル。所要時間は1時間ほどを見込んでください。YMODEMの転送だけで約10分かかります。

### 1. 純正ファームウェアをバックアップする

何かを変更する前に、元に戻す際に必要となるものを保存します。

- ブート環境変数：`fw_printenv`（`bootcmd`の値を控えておく。当方の実機では`run tf1_image2`でした）
- パーティションテーブル：`cat /proc/mtd`
- できれば、全NANDパーティションの完全なダンプ（`nanddump`）をUSBメモリーまたはPCに保存し、純正ファームウェアの設定も保存する

当方では完全なダンプを保管していますが、**純正ファームウェアへの復元は一度もテストしていません**。

### 2. Maintenance Modeのシェルに入る

以下の手順は、プルリクエスト（コミット`aa655bde57`の「Installation」）によるものです。

1. 115200 8N1でコンソールに接続します。Windowsでは、mini-USBコンソールは新しいCOMポート（FTDI USBシリアル）として認識されます。必要に応じてFTDIドライバーをインストールしてください。
2. 電源を入れ、案内が表示されたら**Ctrl+C**を押して起動を中断します。
3. **3番**の「Start in Maintenance Mode」を選びます。初回起動時は、パスワードの作成を求められる場合があります。
4. 次のシェルが表示されるまで待ちます。

   ```
   [Expert@MAINTENANCE_MODE]#
   ```

### 3. U-BootがNANDからOpenWrtを起動し、失敗時はYMODEMで受信するように設定する

```sh
fw_setenv bootcmd 'nand read.e 0x8000000 0x380000 0x1000000; bootm 0x8000000; loady 0x8000000; bootm 0x8000000; run tf1_image2'
fw_printenv bootcmd     # 内容を確認する
reboot
```

この時点ではNANDにOpenWrtがまだないため、U-Bootは、115200でのYMODEM受信の準備ができた旨を表示します。

### 4. YMODEMでinitramfsイメージを送信する

長いファイル名を扱えないソフトがあるため、initramfsイメージの名前を`initramfs.bin`に変更します。Tera Termでは*File → Transfer → YMODEM → Send*（日本語表示では *ファイル → 転送 → YMODEM → 送信*）を選びます。約10分かかります。途中で中断しないでください。転送が終わると、OpenWrtがRAM上で起動します。

> 注：当方の初回インストールでは、プルリクエストの作者が公開しているinitramfsイメージを使用しました。このリリースのinitramfsは同じソースと設定からビルドしたものですが、当方では実機での起動を確認していません。initramfsは手順5を実行するためだけに使うので、このリビジョンのL-71W用initramfsであればどれでも構いません。

### 5. ファームウェアをNANDに書き込む

PCをLANポートに接続すると、OpenWrtからアドレス（192.168.1.x）が割り当てられます。sysupgradeイメージをコピーし、設定を保持せずに書き込みます（`-n`を指定。この時点では保持すべき設定がないため）。

```sh
# PC側
scp -O openwrt-alpine-al21200-checkpoint_l-71w-squashfs-sysupgrade.bin root@192.168.1.1:/tmp/fw.bin
# ルーター側（コンソールまたは ssh root@192.168.1.1）
sha256sum /tmp/fw.bin          # SHA256SUMSと照合する
sysupgrade -T /tmp/fw.bin      # 検査。必ず成功すること
sysupgrade -n /tmp/fw.bin
```

ルーターはU-Bootを経て再起動し、NANDからOpenWrtを起動します。`cat /proc/mounts`で、`/rom`がsquashfs、`/overlay`がUBIFSになっていることを確認してください。将来NANDから起動できなくなった場合は、`bootcmd`に設定したフォールバックにより手順4の状態に戻ります。

以降の更新は、通常のOpenWrtのsysupgradeで行います（LuCIの*System → Backup / Flash Firmware*、またはシェルの`sysupgrade`）。

## 追加パッケージ

この節は**r38194-20261110**専用です。それより新しいイメージには、これらのパッケージが組み込まれています。

このイメージにはパッケージリポジトリがありません。OpenWrtの公式パッケージは未マージのターゲットに適合せず、カーネルモジュールはこのカーネルと完全に一致している必要があるためです（`kernel=6.18.60~e4fecbcbfe5c98cf96db934e2a417307`）。`extra-packages-r38194.tar.gz`には、同じソースツリーからビルドした41個のパッケージが入っています。

- 印刷：`kmod-usb-printer`、`p910nd`、`luci-app-p910nd`（+ ロシア語翻訳）
- USB LEDトリガー：`kmod-usb-ledtrig-usbport`
- スマートフォンとモデム：`kmod-usb-net-rndis`、`-cdc-ether`、`-cdc-ncm`、`-huawei-cdc-ncm`、`-ipheth`、`-qmi-wwan`、`-cdc-mbim`、`kmod-usb-serial-option`、`usbmuxd`（iPhone）、`uqmi`、`umbim`、`comgt`、`usb-modeswitch`、`luci-proto-3g/ncm/qmi/mbim`、およびそれらの依存パッケージ

インストール：

```sh
# アーカイブをルーターにコピーする。例：scp -O extra-packages-r38194.tar.gz root@192.168.1.1:/tmp/
cd /tmp && mkdir extra && tar -xzf extra-packages-r38194.tar.gz -C extra
apk add --allow-untrusted extra/*.apk
```

これらのパッケージはOpenWrtの鍵で署名されていないため、`--allow-untrusted`が必要です。アーカイブのコピーを（たとえばmicroSDカードに）保管しておいてください。ファームウェアを更新すると、設定は保持されますが、後から追加したパッケージは保持されません。

## 日本語インターフェース

イメージに含まれるLuCIの表示言語は、ロシア語と英語です。日本語は、ファームウェアを書き換えずに追加できます。使用中のイメージに合ったアーカイブを選んでください：[`luci-japanese-r39547-20261223.tar.gz`](https://github.com/PodaVV/openwrt-checkpoint-l71w/releases/download/r39547-20261223/luci-japanese-r39547-20261223.tar.gz)（11個、mwan3を含む。r39547-20261224にも使用可）、[`luci-japanese-r39547.tar.gz`](https://github.com/PodaVV/openwrt-checkpoint-l71w/releases/download/r39547-20261219/luci-japanese-r39547.tar.gz)、または[`luci-japanese-r38194.tar.gz`](https://github.com/PodaVV/openwrt-checkpoint-l71w/releases/download/r38194-20261212/luci-japanese-r38194.tar.gz)（それぞれ10個）。いずれも、イメージと同じLuCIのコミットからビルドした言語パッケージです。翻訳はLuCIコミュニティによるもので、完全ではありません。翻訳済みなのは基本画面とmwan3の画面の約3分の2で、プリンター、SQM、Wake-on-LANの画面ではさらに少なくなります。未翻訳の部分は英語で表示されます。

```sh
# r39547-20261224とr39547-20261223の場合。先にアーカイブをコピーする。例：scp -O luci-japanese-r39547-20261223.tar.gz root@192.168.1.1:/tmp/
# （r39547-20261219の場合はluci-japanese-r39547.tar.gz、r38194-20261212の場合はluci-japanese-r38194.tar.gzで同じ手順）
cd /tmp && mkdir ja && tar -xzf luci-japanese-r39547-20261223.tar.gz -C ja
apk add --allow-untrusted ja/*.apk
# r38194-20261110には一部のアプリがないため、luci-japanese-r38194.tar.gzを上記のように展開した後、次の5個だけをインストールする
cd /tmp/ja && apk add --allow-untrusted luci-i18n-base-ja-*.apk luci-i18n-firewall-ja-*.apk luci-i18n-ksmbd-ja-*.apk luci-i18n-package-manager-ja-*.apk luci-i18n-sqm-ja-*.apk
# 日本語に切り替える（または System → System → Language and Style で選択する）
uci set luci.main.lang=ja && uci commit luci
```

追加パッケージと同様に、ファームウェアを更新すると保持されないため、再度インストールする必要があります。

## 自分でビルドする

[build/README.md](build/README.md)（英語）を参照してください。使用したソースのコミット、ビルドスクリプトと設定、既存のイメージに合わせて追加カーネルモジュールをビルドした方法を記載しています。UPnP、端末ごとの通信量の集計（nlbwmon）、Wake-on-LAN、DLNAサーバー、FAT32/exFAT/NTFSを組み込んだ2つ目のイメージについても説明しています。3つ目のイメージは、同じパッケージ構成をより新しいOpenWrtでビルドしたもので、単独で動作する1つのスクリプトで作成できます。4つ目のイメージでは、ドライバーのカウンターを修正し、mwan3を組み込みました。5つ目のイメージでは、カウンターの修正をプルリクエストの作者によるものに置き換えました。

## ライセンスと謝辞

- AlpineターゲットとCheck Point L-71/L-71W/L-72へのOpenWrtの移植：Sander van Deijck氏、[openwrt/openwrt#24057](https://github.com/openwrt/openwrt/pull/24057)。同プルリクエストでは、Check PointのソースコードについてJulia Kittlinger氏に、またテスターの方々に謝意が示されています。
- OpenWrtとそのパッケージには、それぞれのライセンスが適用されます（多くはGPL-2.0）。使用したコミットのソースコードはリリースに含まれています。
- このリポジトリの文書とスクリプトはGPL-2.0です。[LICENSE](LICENSE)を参照してください。
- Check PointはCheck Point Software Technologies Ltd.の商標です。このプロジェクトは、Check PointおよびOpenWrtプロジェクトとは関係ありません。
