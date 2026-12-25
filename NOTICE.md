# 第三方组件与权利说明

本仓库**不包含**下列第三方项目的源码、模型权重或附属数据；脚本仅通过命令行或 Python 调用已安装的上游环境。请以各项目的官方仓库和 LICENSE 文件为准。

| 组件 | 在本项目中的用途 | 许可/说明 | 链接 |
|---|---|---|---|
| RVC-Project / Retrieval-based-Voice-Conversion-WebUI | RVC v2 训练、推理模块；RMVPE 在 RVC 中的实现 | MIT | <https://github.com/RVC-Project/Retrieval-based-Voice-Conversion-WebUI> |
| facebookresearch / Demucs | 原曲人声与伴奏分离 | MIT | <https://github.com/facebookresearch/demucs> |
| RMVPE | F0（音高）提取 | 独立仓库未附明确许可证；RVC 随附的 RMVPE 源文件标注 MIT，单独使用请核对上游 | <https://github.com/yxlllc/RMVPE> |
| HuBERT / fairseq（Facebook AI Research） | 768 维语音特征 | fairseq 代码为 MIT；预训练权重的许可条款以发布方为准 | <https://github.com/facebookresearch/fairseq> |
| FFmpeg | 音频解码、重采样、MP3 编码 | LGPL / GPL（取决于构建配置）；本仓库只调用外部命令，不包含其源码或二进制 | <https://ffmpeg.org/> |
| NumPy / SoundFile / Librosa | 音频数组处理、读写、重采样 | 各自的开源许可证（BSD 等） | <https://numpy.org/> <https://python-soundfile.readthedocs.io/> <https://librosa.org/> |

## 模型与数据的权利

- **RVC 预训练底模** `f0G32k.pth`、`f0D32k.pth` 由上游发布，本仓库不重新分发；使用者应遵守上游模型发布页的许可。
- **音色模型** `kyoka8_e20_s51275.pth` 和 `kyoka8.index` 涉及《公主连结！Re:Dive》冰川镜华（CV：小仓唯）的角色与语音权利，**不在本仓库中**。
- 训练音频、切片、特征、测试歌曲《放生》及完整翻唱成品均不随仓库发布。
- 本项目与 Cygames、小仓唯及《放生》相关权利方无关联，也未获得其授权或背书。

如你是权利方并认为本仓库内容有问题，请通过 GitHub Issues 联系维护者处理。
