# CX11970 Port C DigMic L/R Swap

依据 Oceanside-A0 规格 **Codec_Test2 bit6**：Swap digital mic1（Port C）左右声道。

## 寄存器

| 项 | 值 |
|----|-----|
| NID | `0x1c` |
| Get verb | `0xa20`（Codec_Test2） |
| Set verb | `0x220` |
| Bit | **bit6 = 1** 打开 Port C DigMic1 L/R swap |
| bit7 | Port H DigMic2 L/R swap（本补丁未改） |

## 快速验证（不改内核）

```bash
# 读 Codec_Test2
hda-verb /dev/snd/hwC0D0 0x1c 0xa20 0

# 置 bit6（保留其它位：先读再或上 0x40）
# 假设读回为 0x0，则：
hda-verb /dev/snd/hwC0D0 0x1c 0x220 0x40
```

## 打补丁

新内核树（`sound/hda/codecs/conexant.c`）：

```bash
patch -p1 < patches/0001-ALSA-hda-conexant-swap-Port-C-DMIC-LR-on-CX11970.patch
```

旧树（`sound/pci/hda/patch_conexant.c`）：

```bash
patch -p1 < patches/0001-ALSA-hda-conexant-swap-Port-C-DMIC-LR-on-CX11970-pci-path.patch
```

CX11970（vendor id `0x14f120d0`）在 `cx_init()` 中自动写入，S3/resume 后也会再次生效。
