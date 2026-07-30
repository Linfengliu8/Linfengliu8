---
title: "Oceanside/CX11970 录音 dB 范围与 Windows 处理说明"
author: "Technical Note"
---

# Oceanside/CX11970 录音 dB 范围与 Windows 处理说明

本文依据 *Oceanside-A0 Specification (CX11970)* 与 Microsoft Learn（Core Audio / HD Audio Class Driver）整理：**Codec 录音侧支持的 dB 范围**、**Windows 如何查询与显示**，以及相关换算公式（文中公式以 Word 域公式形式给出）。

---

## 1. 文档范围

| 项目 | 内容 |
|------|------|
| Codec | CX11970（Oceanside-A0）模拟录音通路 |
| Windows | HD Audio 类驱动、KS Volume、DeviceTopology、录音属性“级别”页、EndpointVolume |
| 不包含 | 应用层 AGC/APO 自定义曲线（除非特别说明） |

---

## 2. Codec 录音支持的 dB 值（Oceanside-A0）

### 2.1 ADC 电气性能（§1.4.2）

测试条件概要：环境温度 25°C，DVDD/AVDD = 3.3 V ±5%，1 kHz 正弦，采样率 48 kHz，带宽约 10 Hz–20 kHz。

| 参数 | Typical | 单位 | 说明 |
|------|---------|------|------|
| Full Scale input Voltage | 1.0 | Vrms | 对应数字满幅 0 dBFS（Boost=0、ADC Gain=0 时） |
| S/N (A-weighted) | 90 | dBFSA | ADC 信噪比 |
| THD+N | −80 | dBFS | 失真+噪声相对满幅 |

总览描述中亦写：ADC SNR 约 **90 dB**。

### 2.2 平台输入要求（§1.4）

| 输入类型 | Full-scale 输入电压 | Dynamic Range（有信号，A-wt） |
|----------|---------------------|-------------------------------|
| Analog Line In | 0.707 Vrms | ≥ 90 dB FS Awt |
| Analog Mic In（20 dB boost 测试条件） | 0.071 Vrms | ≥ 85 dB FS Awt |

### 2.3 Port Boost（输入 Pin Mic Boost）

HDA Input Amp Capabilities（Port B/D/C 等，规格响应 `0x002F0300`）：

| 字段 | 值 | 含义 |
|------|-----|------|
| Step Size | 12 dB | 每档 12 dB |
| Num Steps | 4（index 0…3） | 共 4 档 |
| Offset | 0 | index 0 = 0 dB |

| Gain Index | Port Boost |
|------------|------------|
| 0 | 0 dB（POR 默认） |
| 1 | +12 dB |
| 2 | +24 dB |
| 3 | +36 dB |

对应 §1.4.5：**Gain range (input) = 0 … 36 dB**。

### 2.4 ADC Gain（ADC Widget）

ADC1/ADC2 Input Amp：

| 字段 | 值 | 含义 |
|------|-----|------|
| Step Size | 1 dB | 每档 1 dB |
| Num Steps | 80（HD Audio：有效档 0…NumSteps） | 与 Offset 共同决定范围 |
| Offset | 74 | index 74 = 0 dB |

对应 §1.4.5：**Gain range (ADC) = −74 … +6 dB**；POR 默认约 **0 dB**。

### 2.5 录音链路总增益

```
Mic / Line 输入
  → Port Boost（0/12/24/36 dB）
  → ADC Gain（−74 … +6 dB）
  → 数字 PCM（满幅 = 0 dBFS）
```

总增益：

$$G_{\mathrm{total}} = G_{\mathrm{PortBoost}} + G_{\mathrm{ADC}}$$

硬件最大总增益示例：

$$G_{\mathrm{total,max}} = 36\,\mathrm{dB} + 6\,\mathrm{dB} = 42\,\mathrm{dB}$$

---

## 3. Codec 侧公式（增益 / 电平 / 满幅）

### 3.1 HDA Amp 增益（由 Amp Capabilities 换算）

设：

- $S$：Step Size（dB/档）
- $N$：Num Steps（最大 index）
- $O$：Offset（0 dB 对应的 index）
- $i$：当前 gain index

则：

$$G_{\mathrm{dB}}(i) = (i - O) \times S$$

最小 / 最大增益：

$$G_{\min} = (0 - O) \times S$$

$$G_{\max} = (N - O) \times S$$

**Oceanside ADC 例：** $S=1$，$O=74$，$N=80$

$$G_{\min} = -74\,\mathrm{dB},\quad G_{\max} = +6\,\mathrm{dB}$$

**Oceanside Port Boost 例：** $S=12$，$O=0$，$N=3$

$$G \in \{0, 12, 24, 36\}\,\mathrm{dB}$$

### 3.2 数字电平（dBFS）

样点幅度相对满幅：

$$L_{\mathrm{dBFS}} = 20\log_{10}\left(\frac{|x|}{x_{\mathrm{FS}}}\right)$$

数字峰值上限为 **0 dBFS**（再大削波）。

### 3.3 模拟输入电压 ↔ 数字电平（含 Boost / ADC Gain）

以 §1.4.2 满幅输入 $V_{\mathrm{FS0}} = 1.0\,\mathrm{Vrms}$ 为 Boost=0、ADC=0 时的参考：

$$L_{\mathrm{dBFS}} = 20\log_{10}\left(\frac{V_{\mathrm{in}}}{V_{\mathrm{FS0}}}\right) + G_{\mathrm{PortBoost}} + G_{\mathrm{ADC}}$$

等价地，当前增益下的输入满幅电压：

$$V_{\mathrm{FS,in}} = \frac{V_{\mathrm{FS0}}}{10^{(G_{\mathrm{PortBoost}}+G_{\mathrm{ADC}})/20}}$$

**20 dB boost 测试点核对：**

$$V_{\mathrm{FS,in}}(20\,\mathrm{dB}) = \frac{1.0}{10^{20/20}} = 0.1\,\mathrm{Vrms}$$

规格 Mic 表给出 0.071 Vrms（相对另一组 0.707 Vrms Line-In 满幅参考时）：

$$\frac{0.707}{10^{20/20}} = 0.0707\,\mathrm{Vrms} \approx 0.071\,\mathrm{Vrms}$$

说明：硬件 Boost 步进为 12 dB，规格中的 “20 dB boost” 为测试/平台条件，实际档位常由 Boost + ADC 微调近似。

### 3.4 SNR 定义（规格测法）

$$\mathrm{SNR(dBFSA)} = L_{\mathrm{signal@FS}} - L_{\mathrm{noise(A\text{-}wt)}}$$

Oceanside ADC typical：**90 dBFSA**。

---

## 4. Windows 如何查询 Codec 的 dB 范围

### 4.1 硬件查询（HD Audio Verb）

HD Audio 类驱动枚举 widget 时发送：

| Verb | Parameter | 含义 |
|------|-----------|------|
| `F00` Get Parameter | `0x0D` | Input Amplifier Capabilities |
| `F00` Get Parameter | `0x12` | Output Amplifier Capabilities |

响应含 Mute / Step Size / Num Steps / Offset。驱动用 **§3.1** 公式得到 $[G_{\min}, G_{\max}]$ 与步进。

当前增益再通过 **Get Amplifier Gain/Mute**（如 `B00`/`B20`）读取 index，换算为 dB。

### 4.2 驱动 / KS 暴露

有硬件 Amp 时，类驱动创建拓扑节点（如 `KSNODETYPE_VOLUME`，以及 Mic Boost 相关节点），属性：

- `KSPROPERTY_AUDIO_VOLUMELEVEL`

KS dB 定点单位（Microsoft 文档）：

$$1\,\mathrm{dB} = 65536 = 0\mathrm{x}00010000$$

即分辨率为 $1/65536$ dB。示例：

| 物理 dB | KS 编码（示意） |
|---------|-----------------|
| +12 dB | `0x000C0000` |
| 0 dB | `0x00000000` |
| −2 dB | `0xFFFE0000` |

无硬件 Volume 节点时，Windows 可插入**软件音量 APO**；其默认范围来自 OS 表，而非 Codec Amp Cap。

参考：

- [KSPROPERTY_AUDIO_VOLUMELEVEL](https://learn.microsoft.com/en-us/windows-hardware/drivers/audio/ksproperty-audio-volumelevel)
- [Customizing HD Audio Driver Volume Settings](https://learn.microsoft.com/en-us/windows-hardware/drivers/audio/customizing-default-audio-volume-settings)
- [Software Volume Control Support](https://learn.microsoft.com/en-us/windows-hardware/drivers/audio/software-volume-control-support)

### 4.3 用户态 API

录音属性“级别”页中的麦克风 / 麦克风增强，通常经 DeviceTopology：

```
IDeviceTopology → IPart → IAudioVolumeLevel
                 → IPerChannelDbLevel::GetLevelRange / GetLevel
```

`GetLevelRange` 返回的 min / max / stepping（float dB）即来自上述 Amp Cap 换算结果（再量化到硬件步进）。

---

## 5. Windows 上百分比与 dB 的处理

### 5.1 两类控件不要混用

| 控件 | 典型 API | dB 含义 | 百分比含义 |
|------|----------|---------|------------|
| 录音“麦克风 / 增强” | `IAudioVolumeLevel` | ≈ Codec Amp 真实增益 | UI 在 $[G_{\min},G_{\max}]$ 上的位置 |
| 系统/端点主音量 | `IAudioEndpointVolume` | Endpoint 音量（dB API） | **Audio-taper Scalar**（0.0–1.0） |

### 5.2 录音级别页（硬件拓扑音量）——常见 UI 映射

设控件范围为 $[G_{\min}, G_{\max}]$，当前增益为 $G$（已被步进量化）：

$$\mathrm{percent} \approx \frac{G - G_{\min}}{G_{\max} - G_{\min}} \times 100\%$$

$$G \approx G_{\min} + \frac{\mathrm{percent}}{100}\times(G_{\max}-G_{\min})$$

**ADC（麦克风）示意：** $G_{\min}=-74$，$G_{\max}=+6$

$$\mathrm{percent} \approx \frac{G + 74}{80} \times 100\%$$

**Port Boost（麦克风增强）示意：** $G_{\min}=0$，$G_{\max}=36$，且仅 4 档

$$\mathrm{percent} \approx \frac{G}{36} \times 100\%$$

| Boost (dB) | 约等于百分比 |
|------------|--------------|
| 0 | 0% |
| 12 | ≈33% |
| 24 | ≈67% |
| 36 | 100% |

说明：Microsoft **未**在公开文档中把 CPL 滑条百分比规定为必须使用上式；上式为硬件音量控件常见实现与工程核对方法。精确值应以 `GetLevel` / `GetLevelRange` 为准。

### 5.3 EndpointVolume（Audio-Tapered）——无公开封闭公式

依据 [Audio-Tapered Volume Controls](https://learn.microsoft.com/en-us/windows/win32/coreaudio/audio-tapered-volume-controls)：

- 百分比对应 Scalar：

$$\mathrm{percent} = s \times 100,\quad s \in [0.0, 1.0]$$

- Scalar 与幅度之间为**非线性 audio-taper 曲线**；Vista 起为 audio-taper 与 linear-taper 的折中；**曲线未公开，且可能随 Windows 版本变化**。
- **禁止**把系统滑条当作：

$$s = 10^{L_{\mathrm{dB}}/20}\quad\text{（错误：不是 Windows 滑条算法）}$$

正确做法：

- 百分比：`Get/SetMasterVolumeLevelScalar`
- dB：`Get/SetMasterVolumeLevel` + `GetVolumeRange`

幅度比的物理定义（与滑条算法无关）仍为：

$$\frac{A}{A_{\mathrm{FS}}} = 10^{L_{\mathrm{dB}}/20}$$

文档中 −96 dB 示意：

$$20\log_{10}\left(\frac{1}{65535}\right) \approx -96\,\mathrm{dB}$$

仅表示 16-bit 满幅相对次小台阶，**不是**百分比换算公式。

---

## 6. 三层对应关系总表（CX11970）

| 层级 | 值 / 范围 |
|------|-----------|
| 数字峰值最大 | 0 dBFS |
| ADC SNR（规格 typical） | 90 dBFSA |
| Port Boost | 0 / 12 / 24 / 36 dB |
| ADC Gain | −74 … +6 dB |
| 最大总增益 | 42 dB |
| Windows 级别页 dB | ≈ 上表硬件增益（经 KS 1/65536 dB） |
| Windows 级别页 % | 大致按该控件 $[G_{\min},G_{\max}]$ 归一化 |
| EndpointVolume % ↔ dB | 系统内部 taper，无 MSDN 封闭公式 |

---

## 7. 本机核对建议

1. 对 Codec 读 Amp Cap / Gain（或 `hda-verb` 等价操作），用 §3.1 计算 $G$。
2. 用户态 `IAudioVolumeLevel::GetLevelRange` / `GetLevel`，核对是否约为 −74…+6 与 0…36。
3. 拖动录音属性滑条，观察百分比与 `GetLevel` 是否符合 §5.2 归一化关系。
4. 不要用 EndpointVolume 的 taper 公式去解释 Mic Boost 滑条。

---

## 8. 参考

1. Oceanside-A0 Specification（CX11970）：§1.4 / §1.4.2 / §1.4.5；Port/ADC Widget Amp Capabilities（Node 13/14/18/19/1A 等）
2. Microsoft Learn：Audio-Tapered Volume Controls  
3. Microsoft Learn：KSPROPERTY_AUDIO_VOLUMELEVEL  
4. Microsoft Learn：Customizing HD Audio Driver Volume Settings  
5. Microsoft Learn：IAudioVolumeLevel / IPerChannelDbLevel::GetLevelRange  
6. Microsoft Learn：Software Volume Control Support  

---

*本文公式均以可导入 Word 的数学公式形式编写；若使用 Pandoc 生成 .docx，公式将转换为 Word OMML 公式对象。*
