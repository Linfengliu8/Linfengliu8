# 在 kernel 7.0.0-28 里编译 snd-hda-codec-conexant.ko

Ubuntu 24.04 HWE 内核 `7.0.0-28-generic`（源码包 `linux-hwe-7.0`，版本 `7.0.0-28.28~24.04.1`）已经把 Conexant HDA codec 做成独立模块。源码从旧路径 `sound/pci/hda/patch_conexant.c` 挪到了：

```
sound/hda/codecs/conexant.c
```

对应配置项：

```
CONFIG_SND_HDA_CODEC_CONEXANT=m
```

发行版镜像一般已经带了这个 `.ko`。**在目标机上改驱动并安装，优先用 DKMS**（不必解整棵内核源码）：

```bash
sudo apt install dkms linux-headers-$(uname -r) build-essential
cd kernel-7.0.0-28/dkms
sudo ./install.sh
```

说明见 [`dkms/README.md`](dkms/README.md)。下面是不用 DKMS、在完整内核树里只编这一个模块的做法。不要用主线 `v7.0` 裸树硬编去加载发行版内核，vermagic / `Module.symvers` 对不上就装不进去。

## 1. 准备编译环境和匹配头文件

```bash
uname -r    # 目标应是 7.0.0-28-generic

sudo apt update
sudo apt install --no-install-recommends \
    build-essential flex bison libssl-dev libelf-dev bc dwarves \
    linux-headers-7.0.0-28-generic
```

确认 Kbuild 目录存在：

```bash
ls /lib/modules/7.0.0-28-generic/build
# 通常是 /usr/src/linux-headers-7.0.0-28-generic 的符号链接
```

发行版配置里这个选项必须是模块：

```bash
grep CONFIG_SND_HDA_CODEC_CONEXANT /boot/config-7.0.0-28-generic
# 期望: CONFIG_SND_HDA_CODEC_CONEXANT=m
```

## 2. 取和 7.0.0-28 对得上的 Ubuntu 源码

头文件包里没有 `conexant.c`，必须用同 ABI 的 Ubuntu 树。

先打开 `deb-src`，再拉源码包：

```bash
sudo apt update
cd "$HOME"
apt-get source linux-hwe-7.0
# 得到类似 linux-hwe-7.0-7.0.0/ 的目录
```

或按 HWE 分支精确 checkout（git tag 里 `~` 写成 `_`）：

```bash
git clone --depth 1 \
  -b Ubuntu-hwe-7.0-7.0.0-28.28_24.04.1 \
  https://git.launchpad.net/~ubuntu-kernel/ubuntu/+source/linux/+git/noble \
  linux-hwe-7.0-28
```

源码包对不上时，用分支再检出 tag：

```bash
git clone -b hwe-7.0 \
  https://git.launchpad.net/~ubuntu-kernel/ubuntu/+source/linux/+git/noble \
  linux-hwe-7.0
cd linux-hwe-7.0
git checkout Ubuntu-hwe-7.0-7.0.0-28.28_24.04.1
```

确认文件在：

```bash
ls sound/hda/codecs/conexant.c
grep CONFIG_SND_HDA_CODEC_CONEXANT sound/hda/codecs/Kconfig
grep snd-hda-codec-conexant sound/hda/codecs/Makefile
```

Makefile 里是：

```
snd-hda-codec-conexant-y := conexant.o
obj-$(CONFIG_SND_HDA_CODEC_CONEXANT) += snd-hda-codec-conexant.o
```

## 3. 只编这一个 .ko（推荐）

用**已安装的 7.0.0-28-generic 头文件**当 Kbuild，只把 `M=` 指到源码里的 codec 目录，这样 vermagic 跟正在跑的内核一致：

```bash
KVER=7.0.0-28-generic
KBUILD=/lib/modules/${KVER}/build
SRC=/path/to/linux-hwe-7.0-7.0.0   # 改成你的源码树

make -C "$KBUILD" M="${SRC}/sound/hda/codecs" \
    snd-hda-codec-conexant.ko -j"$(nproc)"
```

产物：

```
${SRC}/sound/hda/codecs/snd-hda-codec-conexant.ko
```

检查 vermagic：

```bash
modinfo "${SRC}/sound/hda/codecs/snd-hda-codec-conexant.ko"
# vermagic 必须含 7.0.0-28-generic
```

仓库里的脚本封装了同样步骤：

```bash
chmod +x kernel-7.0.0-28/build-snd-hda-codec-conexant.sh
./kernel-7.0.0-28/build-snd-hda-codec-conexant.sh --src /path/to/linux-hwe-7.0-7.0.0
```

未解过源码时，在已启用 `deb-src` 的机器上：

```bash
./kernel-7.0.0-28/build-snd-hda-codec-conexant.sh --fetch-source
```

## 4. 从完整内核树编（不靠发行版 headers）

只在没有 `linux-headers-7.0.0-28-generic` 时用。必须把发行版 `.config` 和 `Module.symvers` 拷进来，否则模块可能编出来却加载失败。

```bash
cd "$SRC"
cp /boot/config-7.0.0-28-generic .config
cp /usr/src/linux-headers-7.0.0-28-generic/Module.symvers .
scripts/config --module SND_HDA_CODEC_CONEXANT
make olddefconfig
make prepare modules_prepare
make -j"$(nproc)" sound/hda/codecs/snd-hda-codec-conexant.ko
```

`CONFIG_LOCALVERSION` 要和发行版一致（generic 镜像一般是空的 `CONFIG_LOCALVERSION=""`，发行版号在 `EXTRAVERSION` / ABI 里）。用第 3 节的 `-C /lib/modules/.../build` 更不容易踩这个坑。

## 5. 加载

Ubuntu 模块常是 `.ko.zst`。临时替换：

```bash
sudo rmmod snd_hda_codec_conexant
sudo insmod /path/to/snd-hda-codec-conexant.ko
```

装进模块目录并长期生效：

```bash
KVER=7.0.0-28-generic
DEST=/lib/modules/${KVER}/kernel/sound/hda/codecs
sudo cp snd-hda-codec-conexant.ko "$DEST/"
# 若系统用 zstd 压缩模块：
sudo zstd -f --rm "$DEST/snd-hda-codec-conexant.ko"
sudo depmod -a "$KVER"
sudo modprobe -r snd_hda_codec_conexant
sudo modprobe snd_hda_codec_conexant
```

依赖：`snd-hda-codec-generic`、`snd-hda-codec`、`snd-hda-core`。控制器仍是 `snd-hda-intel`（或 SOF 路径上的 HDA 控制器）。先加载 generic codec，再加载 conexant。

开了 Secure Boot 时，未签名模块会拒绝加载。用 MOK 签一下，或临时关 Secure Boot 做实验：

```bash
sudo kmodsign sha256 /path/to/MOK.priv /path/to/MOK.der \
    snd-hda-codec-conexant.ko
```

## 6. 常见失败

| 现象 | 原因 |
| --- | --- |
| `conexant.c: No such file` | 还在找 `sound/pci/hda/patch_conexant.c`。7.0 已改到 `sound/hda/codecs/conexant.c` |
| `disagrees about version of symbol` / vermagic 不对 | 没用 `linux-headers-7.0.0-28-generic`，或源码 ABI 不是 `7.0.0-28.28~24.04.1` |
| `Invalid module format` | 编的是主线 v7.0，不是 Ubuntu HWE 树 |
| `Key was rejected by service` | Secure Boot，模块未签名 |
| 只改了 conexant.c 但行为没变 | 还在用 initramfs 里的旧 `.ko.zst`。改完后 `sudo update-initramfs -u -k 7.0.0-28-generic` |

## 7. 和 Senarytech codec 的关系

同一目录还有 `snd-hda-codec-senarytech.ko`（`sound/hda/codecs/senarytech.c`，`CONFIG_SND_HDA_CODEC_SENARYTECH`）。编译方式相同，把目标换成：

```bash
make -C /lib/modules/7.0.0-28-generic/build \
    M="${SRC}/sound/hda/codecs" snd-hda-codec-senarytech.ko
```

Conexant SN6140 / CX11880（vendor id `0x14f11f86` / `0x14f11f87`）仍走 `snd-hda-codec-conexant`，不走 senarytech 模块。
