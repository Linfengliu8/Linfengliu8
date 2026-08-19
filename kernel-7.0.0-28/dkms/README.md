# DKMS：在目标机上编译并安装 snd-hda-codec-conexant.ko

把 Linux 7.0 的 `conexant.c` 和 HDA 内部头文件打成 **out-of-tree DKMS**。目标机只需 `dkms` + 对应版本的 `linux-headers`，不必解整棵内核源码。编出来的模块装到 `/lib/modules/$(uname -r)/updates/dkms/`，depmod 会优先于发行版自带的 in-tree `.ko`。

针对 Ubuntu 24.04 HWE **7.0.0-28-generic**（也适用于其它 7.x，HDA 目录布局需是 6.17+ 那套）。

## 目标机一键安装

```bash
sudo apt install dkms linux-headers-$(uname -r) build-essential
cd kernel-7.0.0-28/dkms
sudo ./install.sh
```

`install.sh` 会：写入 `/usr/src/snd-hda-codec-conexant-1.0`，执行 `dkms add/build/install`，并加上 depmod override。

装完后短暂重载音频：

```bash
sudo rmmod snd_hda_codec_conexant
sudo modprobe snd_hda_codec_conexant
# 或: sudo alsa force-reload
```

确认走的是 DKMS 副本：

```bash
modinfo snd-hda-codec-conexant | grep filename
# 应含 .../updates/dkms/snd-hda-codec-conexant.ko
```

以后换 7.x 内核时，只要装了对应 `linux-headers`，DKMS 会 `AUTOINSTALL` 自动重编。

## 改驱动后再编

编辑本目录的 `conexant.c`，然后：

```bash
sudo ./install.sh
```

脚本会先 `dkms remove` 再重装。改完后记得 `rmmod` / `modprobe`，否则还在跑旧模块。

## 卸载

```bash
sudo ./uninstall.sh
```

## 手工 DKMS 命令

```bash
PKG=snd-hda-codec-conexant
VER=1.0
sudo cp -a kernel-7.0.0-28/dkms /usr/src/${PKG}-${VER}
sudo dkms add -m $PKG -v $VER
sudo dkms install -m $PKG -v $VER -k $(uname -r)
```

## 树内文件

| 路径 | 作用 |
| --- | --- |
| `conexant.c` | 要编的 codec 驱动（Linux v7.0） |
| `include/` | in-tree 才有的 HDA 头：`hda_local.h`、`generic.h` 等 |
| `helpers/` | `conexant.c` 直接 `#include` 的 thinkpad / ideapad 片段 |
| `Makefile` | `obj-m := snd-hda-codec-conexant.o` |
| `dkms.conf` | `DEST_MODULE_LOCATION=/updates/dkms`，仅编 7.x |

## 注意

- **不要**用主线 headers 去编 Ubuntu 7.0.0-28 的模块。`install.sh` 用的是 `/lib/modules/$(uname -r)/build`，vermagic 跟正在跑的内核一致。
- 内部头文件来自 **Linux v7.0**，必须和正在跑的 `snd-hda-codec.ko` / `snd-hda-codec-generic.ko` ABI 一致。7.0.0-28 可以；其它大版本不要硬套。
- 开了 **Secure Boot** 时，DKMS 模块要签名（Ubuntu 可用 MOK），否则 `Key was rejected by service`。
- `BUILD_EXCLUSIVE_KERNEL="^7\."`：非 7.x 内核 DKMS 会跳过。若要在 6.17–6.19 上试，改掉这一行（那批内核已是 `sound/hda/codecs/` 布局）。
