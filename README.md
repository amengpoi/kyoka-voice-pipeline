# 冰川镜华 RVC v2 音色转换流程（kyoka8）

> 毕业设计项目：音频数据处理与音色建模在语音合成中的应用  
> 本仓库**只包含自行编写的流程脚本、说明和实验数据**。模型权重、索引、训练音频、测试歌曲和翻唱成品均不随仓库发布。

## 1. 项目简介

本项目基于开源 RVC v2（Retrieval-based Voice Conversion）框架，使用《公主连结！Re:Dive》冰川镜华（CV：小仓唯）的游戏语音，训练了一个 32 kHz 的音色转换模型 `kyoka8`，并用它完成了整曲翻唱验证。

- 任务类型：歌声/语音音色转换（Many-to-One Voice Conversion）
- 数据规模：切片 2281 段，有效训练 1972 段，总时长约 5730 秒，32 kHz 单声道
- 训练：20 轮 / 51275 步；20 轮逐轮累加约 **22 小时 5 分**（22:04:58）；墙钟约 31.6 小时（含中断等待）
- 训练硬件：显卡显存仅 4 GB，实际使用 CPU 训练
- 验证歌曲：范逸臣《放生》；推荐参数为 **pitch +12、index-rate 0、protect 0.4**
- 原始模型：`kyoka8_e20_s51275.pth`（约 54 MB），**不在本仓库**

> 说明：音色来源作品、角色及声优的权利归权利方所有。本仓库与 Cygames、小仓唯等权利方无关联，也未获得其授权或背书；项目仅用于学习和研究，不得用于冒充真人、商用或其他侵权用途。

## 2. 流程

![流程图](docs/流程图.png)

1. **数据清洗**：从游戏剧情/语音视频中提取语音，剔除歌曲、路人男声和其他角色，按语义与听感核对，切成 2.5 秒左右的片段。
2. **特征提取**：RMVPE 提取 F0，HuBERT 提取 768 维语音特征，生成 RVC 训练所需的 filelist。
3. **训练**：以 `f0G32k.pth` / `f0D32k.pth` 为预训练底模，训练 RVC v2、32 kHz、f0 输入的音色模型。
4. **推理**：分离出原歌曲的伴奏和人声，对人声做 RVC 音色转换；验证曲为男声，使用 +12 半音，伴奏不移调。
5. **混音**：统一采样率后按 RMS 比例混合人声与伴奏，导出 320 kbps MP3。

## 3. 环境依赖

- 已安装并可运行的 [RVC WebUI](https://github.com/RVC-Project/Retrieval-based-Voice-Conversion-WebUI)（RVC v2）
- Python 3 及 PyTorch（使用 RVC 自带依赖环境）
- [Demucs](https://github.com/facebookresearch/demucs)：用于人声/伴奏分离（外部工具，本仓库不包含其代码）
- `ffmpeg` / `ffprobe`：音频转码、时长读取
- `numpy`、`soundfile`、`librosa`：分析、拼接与混音

原始实验在 Linux 环境完成，脚本使用 Bash。Windows 用户建议在 WSL 或兼容的 Bash 环境中运行。

**本仓库不附带**：RVC 代码、预训练底模、`kyoka8` 模型权重/索引、训练语音、测试歌曲及翻唱成品。使用前需自行准备 RVC 环境和合法授权的素材、权重。

## 4. 使用方法

把 RVC 仓库放在任意位置，并准备自己的数据与权重：

```bash
export RVC_ROOT=/path/to/Retrieval-based-Voice-Conversion-WebUI
export DATA_ROOT=/path/to/experiment-data
export PYTHON=/path/to/rvc-venv/bin/python

# 原始实验由 kyoka6、kyoka7 两批语音合并；换成自己的目录即可
export RAW_A="$DATA_ROOT/dataset_raw/kyoka6"
export RAW_B="$DATA_ROOT/dataset_raw/kyoka7"
```

### 4.1 预处理与训练

```bash
bash scripts/prep_kyoka8.sh
bash scripts/run_train_direct.sh
```

`prep_kyoka8.sh` 会合并 `RAW_A`、`RAW_B`，生成切片、RMVPE F0、HuBERT 特征和 filelist，并建立索引；`run_train_direct.sh` 使用 RVC v2 训练 20 轮。训练过程会写入 `$RVC_ROOT/logs/` 和 `$RVC_ROOT/assets/weights/`。

训练得到的权重可放在 `$RVC_ROOT/assets/weights/kyoka8_e20_s51275.pth`；本仓库不提供该文件。

### 4.2 分离人声与伴奏

使用 Demucs 等已安装的工具分离原曲，例如：

```bash
demucs --two-stems=vocals -o separated song.wav
```

得到 `vocals.wav`（人声）和 `no_vocals.wav`（伴奏）。具体路径以 Demucs 实际输出为准。

### 4.3 推理与混音

```bash
export SRC="$DATA_ROOT/separated/vocals.wav"
export OUT_VOCAL="$DATA_ROOT/kyoka_vocal.wav"
# 若权重不在默认路径，可设置：
# export MODEL=assets/weights/your_model.pth

bash scripts/infer_pitch12.sh

"$PYTHON" scripts/mix_pitch12.py \
  --vocal "$OUT_VOCAL" \
  --inst "$DATA_ROOT/separated/no_vocals.wav" \
  --outdir output
```

- `infer_pitch12.sh` 默认 `PITCH=12`、`index-rate 0`、`protect 0.4`，按 25 秒分块、1 秒重叠推理，再按 24 秒步长拼接。
- `mix_pitch12.py` 默认输出 `output/cover_full.mp3` 与 `output/cover_vocal_only.mp3`。

## 5. 关键参数

| 参数 | 取值 | 依据 |
|---|---|---|
| pitch | +12 半音 | 镜华真实人声 f0 中位为 463.6 Hz，原唱中位为 212.9 Hz；+12 后中位 414.2 Hz，KS 距离降到 0.160 |
| index-rate | 0 | 关闭索引检索后频谱平坦度下降、谐波性提升，电音感更轻 |
| protect | 0.4 | 与 index-rate 0 的组合在实验中音质指标最好 |
| 输出 | 32 kHz RVC 推理，44.1 kHz 混音，320 kbps MP3 | 与 RVC v2 训练采样率及最终试听/交付格式一致 |
| 伴奏 | 不移调 | 只转换人声音色，保留原曲旋律和伴奏 |

## 6. 实验数据摘要

实验使用《放生》整曲人声（272 秒）；镜华真实音色参照取自训练集的 200 条抽样。详细定义、样本量和局限见 [docs/实验数据.md](docs/实验数据.md)。

### 6.1 音域（F0）与音色相似度

| 对象 | F0 中位 | F0 p90 | 相对镜华的 KS 距离 ↓ | 说话人余弦相似度 ↑ |
|---|---:|---:|---:|---:|
| 镜华真实人声（真实参照） | 463.6 Hz | 664.8 Hz | — | 0.993（同人上限参照） |
| 原唱（范逸臣《放生》） | 212.9 Hz | 334.4 Hz | 0.701 | 0.763 |
| 翻唱 +7 | 319.7 Hz | 530.0 Hz | 0.403 | 0.893 |
| 翻唱 +10 | 367.9 Hz | 597.4 Hz | 0.264 | 0.922 |
| 翻唱 +12 | **414.2 Hz** | **658.2 Hz** | **0.160** | **0.934** |

结论：+12 半音时翻唱的音域和说话人相似度都最接近镜华；旋律跟随（chroma 余弦）为 0.897，反转错配基线为 0.570。

### 6.2 音质对照（index-rate / protect）

| index-rate | protect | 频谱平坦度 ↓ | 高频能量 ↓ | 谐波性 ↑ |
|---:|---:|---:|---:|---:|
| 0.75 | 0.33 | 0.0177 | 1.6 dB | 0.362 |
| 0.30 | 0.50 | 0.0154 | 1.1 dB | 0.380 |
| **0.00** | **0.40** | **0.0136** | **0.7 dB** | **0.385** |

### 6.3 主观盲听（n=6，已回收）

6 位同学/室友匿名盲听：先听镜华真实语音参照（13.2 秒），再听同一段《放生》随机编号的 A/B/C 三个样本，按“相似度（像不像镜华）”和“自然度（有无电音）”各打 1—5 分；原始答卷中 5 处 0 分按量表下限 1 分计。

| 样本 | 真实版本 | 相似度（像不像镜华） | 自然度 |
|---|---|---|---:|---:|
| A | +7 翻唱 | 2.67 ± 1.03 | 2.17 ± 0.98 |
| B | +12 翻唱 | 2.83 ± 0.98 | 2.67 ± 0.82 |
| C | 原唱 | 1.00 ± 0.00 | 4.83 ± 0.41 |

结果：+12 与 +7 的相似度基本持平（3 人偏 +7、3 人偏 +12）；+12 自然度略高 0.5 分但不显著；原唱作为下限参照，6 位评分者相似度均给 1 分。客观指标支持 +12，主观听感只是持平或略优，两者不完全一致（参照为说话语音、样本为歌唱；n=6；评分者间标准差约 1 分）。

## 7. 局限

- 镜华参照取自媒体训练集，存在“自己比自己”偏高的可能；理想情况应使用未参与训练的镜华音频。
- 说话人编码器主要在语音上预训练，用于歌声时存在域偏移，只能作相对参考。
- 频谱平坦度、高频能量、谐波性和 chroma 是本项目自建组合，不是行业唯一标准。
- 盲听为 6 人课程级验证，未与其他模型做同曲同条件的听感对比。

## 8. 目录结构

```text
kyoka-voice-pipeline/
├── README.md
├── LICENSE
├── NOTICE.md
├── .gitignore
├── scripts/
│   ├── prep_kyoka8.sh
│   ├── run_train_direct.sh
│   ├── infer_pitch12.sh
│   └── mix_pitch12.py
└── docs/
    ├── 实验数据.md
    └── 流程图.png
```

## 9. 第三方与许可

本仓库中自行编写的脚本与文档采用 MIT 许可证（见 [LICENSE](LICENSE)）。RVC、Demucs、RMVPE、HuBERT/fairseq、FFmpeg 等属于独立第三方项目，**不在本仓库内**，其代码、模型和许可证请见各上游仓库；署名和链接见 [NOTICE.md](NOTICE.md)。

## 10. 免责声明

本项目仅供学习、研究和非商业性技术验证。不得利用本流程模仿、冒充真实人物，不得侵犯声音提供者、作品、角色、声优或其他权利方的合法权益；不得用于制作违法、侵权、欺诈或误导性内容。使用者应自行确认训练数据、音色模型、歌曲和输出作品的授权与版权状态。
