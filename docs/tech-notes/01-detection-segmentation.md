# 拍照识物 + 主体抠图（贴纸）开源模型与框架调研

- **调研日期**：2026-08-24
- **调研目的**：为"拍照 → 识别主体物体 → 抠出主体（贴纸效果）→ 显示物体名称"的手机 App 核心能力，梳理 2025–2026 年当前可用的**开源**模型与框架，逐项给出仓库/官方链接、许可证、参数量、端侧可行性、性能/延迟与商用注意点。
- **方法**：以 GitHub README、Hugging Face 模型卡、官方文档/站点等一手来源为主，web 检索辅助核对。
- **配套文档**：本报告与本仓库已有的 [capwords-app-research.md](../capwords-app-research.md)（CapWords App 产品调研）互为补充；后者确认 CapWords 本体**不自研大模型**，抠图用苹果原生 VisionKit、识别用 ChatGPT-4。

---

## 结论摘要（TL;DR）

- **许可证最大风险点**：**Ultralytics（YOLOv8/YOLO11/YOLO12）代码为 AGPL-3.0**，闭源/商用 App 需购买其企业授权，否则触发 AGPL 传染与商标条款；**YOLO-NAS 权重为非商用研究许可**。二者是"看起来最顺手的检测器，却最容易踩商用雷"。
- **最省心的路线（推荐 MVP）**：**显著性抠图直接出贴纸 + 轻量分类器出名称**。单主体拍照场景下，用 **rembg（BiRefNet / U²-Net）** 或 **BiRefNet 本体** 一次抠图得到贴纸，再用 **MobileNetV3 / Florence-2-base / ML Kit 分类** 给出物体名，全程 Apache-2.0 / MIT，无 AGPL 风险，且模型小、端侧可跑。
- **iOS 上甚至零模型成本**：苹果原生 **Vision 框架（VNClassifyImageRequest 分类）+ VisionKit 主体提取（iOS 16+ subject lifting，iOS 17 起有 VNGenerateForegroundInstanceMaskRequest）** 即可复刻 CapWords 的核心链路，无需打包任何第三方模型。
- **开放词汇/未来扩展**：Florence-2（MIT，base 0.23B）或 Grounding DINO + SAM2.1-Tiny（均 Apache-2.0）是"识别任意物体名 + 精确掩码"的开放词汇方案，端侧可行但更重。
- **总体判断**：**端侧可行**（所有推荐模型均有 <50M 或 ~0.2B 级别规格，配合 TFLite / ONNX Runtime Mobile / Core ML 可跑通）；**商业风险集中在少数"权重非商用 / AGPL"模型**，逐项见下表。

---

## 1. 物体检测

### 1.1 对比总表

| 模型/方案 | 仓库 / 官方链接 | 许可证 | 参数量（约） | 端侧可行 | 性能/延迟 | 商用注意点 |
| --- | --- | --- | --- | --- | --- | --- |
| **YOLOv8 / YOLO11 / YOLO12**（ultralytics） | [ultralytics/ultralytics](https://github.com/ultralytics/ultralytics)、[官方许可证页](https://www.ultralytics.com/license)、[文档](https://docs.ultralytics.com) | **代码 AGPL-3.0**；另售 **Ultralytics Enterprise License** | n≈2.6–3.2M、s≈9–11M、m≈20–26M、l/x 更大 | 是（n/s 档经 TFLite/NCNN/ONNX 可跑） | nano/small 在手机 CPU 上约 20–100ms（取决于设备与输入尺寸） | **最高风险**：闭源商用需企业授权；AGPL 传染 + 商标限制 |
| **YOLO-NAS**（Deci，已并入 NVIDIA） | [super-gradients（现 gradient-ai）](https://github.com/gradient-ai/super-gradients)、[LICENSE.YOLONAS.md](https://github.com/gradient-ai/super-gradients/blob/master/LICENSE.YOLONAS.md) | 代码 Apache-2.0；**权重单独 LICENSE.YOLONAS.md（非商用研究）** | s/m/l 三档（约 10–70M 量级） | 是（经 ONNX/TensorRT） | 精度高、与 YOLO 系列接近 | **权重禁止商用**，商用需 Deci/NVIDIA 授权 |
| **RT-DETR**（百度） | [PaddlePaddle/PaddleDetection](https://github.com/PaddlePaddle/PaddleDetection) | **Apache-2.0**（PaddleDetection 项目） | r18/r50/r101 三种骨干 | 边缘可用（r18 更轻） | 实时（RT 即 Real-Time），mAP 对标 YOLO 高端 | 较友好；需确认具体权重无附加限制 |
| **MediaPipe 物体检测**（EfficientDet-Lite） | [google-ai-edge/mediapipe](https://github.com/google-ai-edge/mediapipe)、[物体检测模型卡](https://ai.google.dev/edge/mediapipe/solutions/vision/object_detector) | 框架 Apache-2.0；模型 EfficientDet-Lite0/1/2 **Apache-2.0** | Lite0≈3.5M、Lite1/Lite2 更大 | 是（TFLite，专为端侧） | 手机 CPU 上 <100ms，实时性最好的一档 | 友好；仅 80 类 COCO 类别 |
| **Google ML Kit 物体检测/跟踪** | [ML Kit Object detection and tracking](https://developers.google.com/ml-kit/vision/object-detection) | **免费 SDK，但非开源**（Google 服务条款） | 未公开（闭源，内置分类+跟踪） | 是（端侧/离线可用） | 极快、免模型管理 | 受 Google 条款约束；功能范围受 SDK 限制 |
| **MobileNet SSD** | [tensorflow/models（Model Garden）](https://github.com/tensorflow/models) | **Apache-2.0** | 数十 M（SSDLite 更小） | 是（TFLite） | 较老但稳定 | 友好 |
| **EfficientDet** | [tensorflow/models（Model Garden）](https://github.com/tensorflow/models) | **Apache-2.0** | D0≈4M 起，D1–D7 递增 | D0/D1 可端侧 | D0 在手机 CPU 上约几十 ms | 友好 |

### 1.2 关键结论与细节

- **Ultralytics 系列**：YOLOv8、YOLO11、YOLO12 同出一库，代码均标注 **AGPL-3.0**（repo 文件头 `AGPL-3.0 License - https://ultralytics.com/license`）。含义：**只要你的 App 闭源或作为商业产品分发，就需要 Ultralytics 的企业授权**，否则面临 AGPL 传染义务与商标违规风险。企业授权为商业付费订阅。[ultralytics.com/license](https://www.ultralytics.com/license) 为其官方许可说明。nano/small 规格模型本身很小、端侧性能好，是工程上最"顺手"的检测器，但**商用前必须解决授权**。
- **YOLO-NAS**：代码库（SuperGradients）为 Apache-2.0，但**预训练权重单独适用 `LICENSE.YOLONAS.md`，限制为非商用研究用途**，商用需另行取得 Deci（现 NVIDIA 旗下）授权。适合评估/研究，不适合直接商用打包。[LICENSE.YOLONAS.md](https://github.com/gradient-ai/super-gradients/blob/master/LICENSE.YOLONAS.md)
- **RT-DETR**：百度提出的实时 DETR，官方实现位于 PaddleDetection（Apache-2.0），商用相对友好，且精度/实时性俱佳；端侧可选 r18 骨干。若团队愿意引入 Paddle 生态，这是**替代 YOLO 的 Apache-2.0 实时检测器首选**。[PaddleDetection](https://github.com/PaddlePaddle/PaddleDetection)
- **MediaPipe EfficientDet-Lite**：官方为移动端优化的检测器，Apache-2.0，实时性最好、集成最简（Android/iOS/Web 都有官方 Tasks API），但类别固定为 COCO 80 类，适合"杯子/猫/汽车"等常见物体，不适合任意名词。[MediaPipe 文档](https://ai.google.dev/edge/mediapipe/solutions/vision/object_detector)
- **ML Kit 物体检测/跟踪**：Google 的免模型管理方案，端侧离线可用、免费，但**非开源**（SDK 闭源、按 Google 条款）。适合快速验证，不适合"完全自持/可审计"的诉求。[ML Kit 文档](https://developers.google.com/ml-kit/vision/object-detection)

---

## 2. 图像分类（备选：给出最可能的类别名称）

### 2.1 常规分类器

| 模型 | 仓库 | 许可证 | 参数量（约） | 端侧 | 说明 |
| --- | --- | --- | --- | --- | --- |
| **MobileNetV3** | [pytorch/vision](https://github.com/pytorch/vision) | 代码 BSD-3-Clause；ImageNet 权重按 torchvision 附带条款 | Small≈2.9M、Large≈5.4M | 是（TFLite/Core ML 官方导出成熟） | 端侧分类事实标准 |
| **EfficientNet** | [pytorch/vision](https://github.com/pytorch/vision) | 同上 | B0≈5.3M 起 | B0–B2 可端侧 | 精度/效率均衡 |
| **ConvNeXt** | [facebookresearch/ConvNeXt](https://github.com/facebookresearch/ConvNeXt) | 代码 MIT（需核实）；权重按 PyTorch Hub/torchvision 条款 | Tiny≈28M、Small≈50M | 偏重，边缘可用 | 精度高但更重 |

> 说明：torchvision 代码为 BSD-3-Clause；其 **ImageNet 预训练权重**随 torchvision 发布，但不同权重可能附带各自条款（部分源自原始论文作者），**商用前以 torchvision 权重页面为准**（标注"需进一步核实"）。

### 2.2 开放词汇识别（识别任意物体名，不限于固定类别）

| 模型 | 仓库 / 模型卡 | 许可证 | 参数量（约） | 端侧 | 说明 |
| --- | --- | --- | --- | --- | --- |
| **CLIP（OpenAI）** | [openai/CLIP](https://github.com/openai/CLIP) | 代码 MIT；**权重许可需进一步核实** | ViT-B/32 等（百 M 量级） | 可行但偏重 | 图文对齐，零样本分类 |
| **OpenCLIP** | [mlfoundations/open_clip](https://github.com/mlfoundations/open_clip) | **需进一步核实**（代码/权重条款各异） | ViT-B/L/H 多档 | 可行但偏重 | 复现版 CLIP，权重更全 |
| **Grounding DINO** | [IDEA-Research/GroundingDINO](https://github.com/IDEA-Research/GroundingDINO)、[HF grounding-dino-tiny](https://huggingface.co/IDEA-Research/grounding-dino-tiny) | 代码 Apache-2.0；tiny 权重模型卡标 **apache-2.0**；**更大权重需逐个核实** | Tiny≈170M 量级（需核实），Base 更大 | Tiny 边缘可行，Base 偏重 | 开放词汇**检测**（文本提示 → 框），常与 SAM 搭配 |
| **OWL-ViT / OWLv2（Google）** | [HF google/owlv2-base-patch16](https://huggingface.co/google/owlv2-base-patch16)、[google-research/scenic](https://github.com/google-research/scenic) | **Apache-2.0**（代码与权重） | base/large（基于 CLIP ViT-B/L） | base 边缘可行 | 开放词汇检测，许可证最干净的开放词汇检测器之一 |
| **Florence-2（微软）** | [microsoft/Florence-2](https://github.com/microsoft/Florence-2)、[HF microsoft/Florence-2-base](https://huggingface.co/microsoft/Florence-2-base) | **MIT**（模型卡明确 `license: mit`） | **base≈0.23B、large≈0.77B** | base 可端侧（ONNX 导出有官方/社区支持） | 一体式：检测+描述+OCR+分割，prompt 化 |

### 2.3 关键结论

- **要"显示物体名称"，本质是分类问题**。MVP 用 **MobileNetV3（ImageNet 1000 类）或 ML Kit 分类**即可覆盖常见物体；类别粒度粗（如只能到"茶杯/咖啡杯"这一类），但对"拍照学单词"足够。
- **要任意/开放词汇的物体名**，用 **Florence-2-base**（MIT、0.23B、端侧可行）性价比最高——它一次推理能同时给检测框、描述文本（可当物体名）、甚至分割，最贴合本 App 需求，且**无许可证风险**。
- **Grounding DINO + SAM** 是社区最主流的开放词汇精确抠图组合（Grounded-SAM 生态），但 Grounding DINO 端侧偏重，**大权重许可需逐个核实**；其 tiny 权重标 Apache-2.0 较友好。
- **OWLv2** 是许可证最干净的开放词汇检测器（Apache-2.0），但只出框、不出掩码，需再接分割。

---

## 3. 主体分割 / 抠图

### 3.1 对比总表

| 模型/库 | 仓库 / 模型卡 | 许可证 | 参数量（约） | 端侧 | 说明 |
| --- | --- | --- | --- | --- | --- |
| **SAM（Meta）** | [facebookresearch/segment-anything](https://github.com/facebookresearch/segment-anything) | **Apache-2.0** | 图像编码器 ViT-B≈91M / ViT-L≈308M / ViT-H≈636M | ViT-B 边缘可用，L/H 偏重 | 需提示（框/点） |
| **SAM2 / SAM 2.1（Meta）** | [facebookresearch/sam2](https://github.com/facebookresearch/sam2) | **Apache-2.0** | tiny / small / base+ / large 多档；**SAM 2.1 Tiny ≈38.9M** | Tiny 可端侧 | 支持视频，需提示 |
| **MobileSAM** | [ChaoningZhang/MobileSAM](https://github.com/ChaoningZhang/MobileSAM) | **Apache-2.0（以 repo LICENSE 为准）** | ≈10M（蒸馏 ViT-Tiny） | 是 | SAM 蒸馏版，速度快很多 |
| **EfficientSAM** | [yformer/EfficientSAM](https://github.com/yformer/EfficientSAM) | **Apache-2.0** | Ti/S 档（~10M 量级） | 是 | 掩码预训练，无需蒸馏 |
| **rembg（库）** | [danielgatis/rembg](https://github.com/danielgatis/rembg) | **库 MIT**；内置各模型许可各异（见下） | 取决于所选模型 | 是（onnxruntime） | 一键抠图 CLI/库 |
| ├ U²-Net | [xuebinqin/U-2-Net](https://github.com/xuebinqin/U-2-Net) | **Apache-2.0** | U²-Net≈44M、U²-Netp（轻量）≈1M | 是（U²-Netp） | 显著性抠图，老而稳 |
| ├ IS-Net / DIS | [xuebinqin/DIS](https://github.com/xuebinqin/DIS) | **需进一步核实**（repo LICENSE） | 数十 M 量级 | 是 | 高精度二值分割 |
| └ BiRefNet | [ZhengPeng7/BiRefNet](https://github.com/ZhengPeng7/BiRefNet) | **MIT（据 GitHub LICENSE，需进一步核实）** | Swin-T 骨干（数十 M） | 是（有 ONNX/TFLite 社区导出） | 当前显著性抠图 SOTA |
| **PaddleSeg / PP-Matting** | [PaddlePaddle/PaddleSeg](https://github.com/PaddlePaddle/PaddleSeg) | **Apache-2.0** | 多种规格 | 是 | 分割/抠图全家桶 |

### 3.2 关键结论

- **SAM/SAM2 是"通用分割引擎"，但本身不输出类别名**，需要外接检测框/点作为提示；直接用于本 App 会多一跳。其 Apache-2.0 许可与 SAM 2.1-Tiny（~38.9M）、MobileSAM（~10M）让端侧部署可行。
- **显著性抠图（U²-Net / BiRefNet / rembg）是"无需检测、直接出贴纸"的最短路径**：模型判断"谁是主体"，直接给前景掩码。对"拍照场景通常只有单个主体"的 MVP 尤其合适。
- **rembg** 只是封装库（MIT），内部可切换多模型；**务必注意库 MIT ≠ 所有内置模型都可商用**——例如 U²-Net 为 Apache-2.0（友好），IS-Net/DIS、BiRefNet 的许可证需分别核实（BiRefNet 通常标 MIT，但以 repo/LICENSE 为准）。
- **BiRefNet 是当前开源显著性抠图的精度标杆**，社区有 ONNX 导出（如 [onnx-community/BiRefNet_512x512-ONNX](https://huggingface.co/onnx-community/BiRefNet_512x512-ONNX)），是"直接出贴纸"路线的首选。

---

## 4. 端侧推理框架

| 框架 | 仓库 | 许可证 | 平台 | 说明 |
| --- | --- | --- | --- | --- |
| **ONNX Runtime（含 Mobile）** | [microsoft/onnxruntime](https://github.com/microsoft/onnxruntime) | **MIT** | Android/iOS/桌面 | 跨平台最通用；Mobile 包体积更小 |
| **TensorFlow Lite / LiteRT** | [tensorflow](https://github.com/tensorflow/tensorflow)、[LiteRT](https://ai.google.dev/edge/litert) | **Apache-2.0** | Android/iOS/嵌入式 | Google 生态，模型转换成熟 |
| **PyTorch Mobile → ExecuTorch** | [pytorch/executorch](https://github.com/pytorch/executorch) | **BSD-3-Clause** | Android/iOS/嵌入式 | **PyTorch Mobile 已弃用**，官方转向 ExecuTorch |
| **MediaPipe Tasks** | [google-ai-edge/mediapipe](https://github.com/google-ai-edge/mediapipe) | **Apache-2.0** | Android/iOS/Web | 自带检测/分割/分类的封装 API |
| **Core ML（Apple）** | [Apple 文档](https://developer.apple.com/documentation/coreml) | 免费系统框架（闭源 SDK） | iOS/macOS | Apple 原生推理，硬件加速最佳 |
| **TFLite/NCNN 等其它** | — | 多为 BSD/Apache/MIT | — | NCNN（腾讯，BSD）等国内常用 |

> 端侧建议：跨平台开源统一走 **ONNX Runtime Mobile 或 TFLite/LiteRT**；iOS 若要最佳能效可额外走 **Core ML**（Apple 框架免费、免许可费）。

---

## 5. 系统级"免费/原生"能力（零模型成本）

### 5.1 Android
- **Google ML Kit**：物体检测/跟踪、图像标注（Image Labeling，含分类器，~数千类）、图像分割（selfie 分割等）均**免费、端侧离线**；但 SDK 闭源、按 Google 条款使用。[ML Kit 文档](https://developers.google.com/ml-kit)
- **MediaPipe Tasks**：Apache-2.0 开源，提供物体检测（EfficientDet-Lite）、图像分割（Interactive Segmenter）、图像分类等现成 API。[MediaPipe 文档](https://ai.google.dev/edge/mediapipe)

### 5.2 iOS
- **Core ML**：Apple 系统级推理框架（免费），可跑自行转换的 `.mlpackage` 模型。
- **Vision 框架**：
  - **`VNClassifyImageRequest`**：内置约 1500 类图像分类，免费、离线，可直接给出物体类别名。[Apple 文档](https://developer.apple.com/documentation/vision/vnclassifyimagerequest)
  - **iOS 17+ `VNGenerateForegroundInstanceMaskRequest`**：生成主体前景实例掩码（可直接用于"抠主体"）。[Apple 文档](https://developer.apple.com/documentation/vision/vngenerateforegroundinstancemaskrequest)
- **VisionKit 主体提取（subject lifting）**：iOS 16 起系统级的"提取主体"能力（CapWords 正是用它做抠图），零模型成本、效果受苹果托管优化。[Apple 开发者故事](https://developer.apple.com/cn/articles/capwords/)

> 结论：**iOS 侧几乎可以用系统原生能力零成本复刻"分类 + 抠图"**（Vision 分类 + VisionKit/VNGenerateForegroundInstanceMaskRequest 抠图）；Android 侧用 **ML Kit（免费闭源）或 MediaPipe（Apache-2.0 开源）** 对应覆盖。这是"最快 MVP、最低合规风险"的路线。

---

## 6. 常用组合方案（社区主流实践）

| 方案 | 链路 | 优点 | 缺点 | 许可证风险 |
| --- | --- | --- | --- | --- |
| **A. 检测框 + SAM 抠图** | Grounding DINO / YOLO → SAM(SAM2 / MobileSAM) | 开放词汇、可抠任意提示物体、掩码精确 | 多模型、体积大、端侧更重、需外接分类/命名 | Grounding DINO 大权重、YOLO(AGPL)、SAM 系 Apache-2.0 |
| **B. 纯显著性抠图 + 分类** | rembg / BiRefNet 直接出贴纸 + MobileNetV3 / Florence-2 / ML Kit 出名称 | **最简单、单主体场景最稳、全 Apache/MIT** | 多主体会只抠"最显著"一个；类别名需另接 | 低（逐个核实 U²-Net/BiRefNet/DIS 权重许可） |
| **C. Florence-2 一体式** | 单模型：检测 + 描述 + 分割 | 一次推理出框+名+掩码、MIT、0.23B 端侧可行 | 输出需后处理；中文/物体名粒度需调 prompt | 低（MIT） |
| **D. 纯系统级** | iOS：Vision 分类 + VisionKit 抠图；Android：ML Kit / MediaPipe | 零模型、零许可、最省事 | 类别受限、跨平台不统一、效果不可控 | 低（受平台条款） |

### MVP 推荐（2–3 种）

1. **推荐①（最快落地，跨平台纯开源）：显著性抠图 + 轻量分类**
   - 抠图：**BiRefNet（或 rembg 的 u2netp/isnet-general-use）** 经 ONNX/TFLite 端侧推理，直接得到贴纸前景。
   - 命名：**MobileNetV3（ImageNet 1000 类）或 Florence-2-base** 给出物体名。
   - 理由：单主体拍照场景下无需检测框，链路最短；模型 <50M、端侧流畅；许可证 Apache-2.0/MIT，**完全规避 AGPL 与权重非商用雷区**。
2. **推荐②（iOS 优先的极致 MVP）：系统原生**
   - 分类用 **`VNClassifyImageRequest`**，抠图用 **VisionKit 主体提取 / `VNGenerateForegroundInstanceMaskRequest`**。
   - 理由：与 CapWords 同思路，**零第三方模型、零许可成本**，最快验证产品假设；Android 侧可并行用 ML Kit/MediaPipe 对应实现。
3. **推荐③（开放词汇/产品化长期路线）：Florence-2 一体式，或 Grounding DINO(-Tiny) + SAM2.1-Tiny**
   - 用 **Florence-2-base（MIT，0.23B）** 单模型完成检测+命名（+可选分割）；或 **OWLv2/Grounding DINO-Tiny（Apache-2.0）+ SAM2.1-Tiny（Apache-2.0）** 做"任意名词→框→掩码"。
   - 理由：摆脱固定类别、支持任意物体与多语言描述，许可证友好；代价是模型更大、端侧需量化/蒸馏。

---

## 7. 许可证风险点汇总（商用必读）

1. **Ultralytics YOLO 全系 = AGPL-3.0**：闭源/商业分发需购买 [Ultralytics Enterprise License](https://www.ultralytics.com/license)。**最容易误用的头号风险**。
2. **YOLO-NAS 权重 = 非商用研究许可**（[LICENSE.YOLONAS.md](https://github.com/gradient-ai/super-gradients/blob/master/LICENSE.YOLONAS.md)），商用需 Deci/NVIDIA 授权。
3. **"代码许可" ≠ "权重许可"**：CLIP（权重）、Grounding DINO（大权重）、IS-Net/DIS、BiRefNet、torchvision ImageNet 权重等，**均存在代码与权重许可分离或标注不清的情况**，商用前须逐一核对各模型卡/LICENSE（本报告标注"需进一步核实"处即此意）。
4. **rembg 库 MIT ≠ 内置模型都可商用**：库本身 MIT，但内部 U²-Net（Apache-2.0）、IS-Net（核实）、BiRefNet（核实）许可各异。
5. **ML Kit / Core ML / Vision / VisionKit 是"免费 SDK/框架"而非开源**：免费、端侧可用，但受 Google/Apple 服务条款约束，且能力范围固定。
6. **相对安全的一批**（Apache-2.0 / MIT / BSD-3）：SAM/SAM2、MobileSAM、EfficientSAM、RT-DETR（PaddleDetection）、MediaPipe、MobileNet SSD、EfficientDet、OWLv2、Florence-2（MIT）、PaddleSeg/PP-Matting、ONNX Runtime（MIT）、TFLite/LiteRT（Apache-2.0）、ExecuTorch（BSD-3）、torchvision 代码（BSD-3）。

---

## 8. 参考链接（一手来源）

- Ultralytics：https://github.com/ultralytics/ultralytics · https://www.ultralytics.com/license · https://docs.ultralytics.com
- YOLO-NAS：https://github.com/gradient-ai/super-gradients · https://github.com/gradient-ai/super-gradients/blob/master/LICENSE.YOLONAS.md
- RT-DETR / PaddleDetection：https://github.com/PaddlePaddle/PaddleDetection
- MediaPipe：https://github.com/google-ai-edge/mediapipe · https://ai.google.dev/edge/mediapipe
- ML Kit：https://developers.google.com/ml-kit/vision/object-detection
- TensorFlow Model Garden（MobileNet SSD / EfficientDet）：https://github.com/tensorflow/models
- torchvision（MobileNetV3/EfficientNet）：https://github.com/pytorch/vision · ConvNeXt：https://github.com/facebookresearch/ConvNeXt
- CLIP：https://github.com/openai/CLIP · OpenCLIP：https://github.com/mlfoundations/open_clip
- Grounding DINO：https://github.com/IDEA-Research/GroundingDINO · https://huggingface.co/IDEA-Research/grounding-dino-tiny
- OWLv2：https://huggingface.co/google/owlv2-base-patch16 · https://github.com/google-research/scenic
- Florence-2：https://github.com/microsoft/Florence-2 · https://huggingface.co/microsoft/Florence-2-base
- SAM：https://github.com/facebookresearch/segment-anything · SAM2：https://github.com/facebookresearch/sam2
- MobileSAM：https://github.com/ChaoningZhang/MobileSAM · EfficientSAM：https://github.com/yformer/EfficientSAM
- rembg：https://github.com/danielgatis/rembg · U²-Net：https://github.com/xuebinqin/U-2-Net · DIS/IS-Net：https://github.com/xuebinqin/DIS · BiRefNet：https://github.com/ZhengPeng7/BiRefNet
- PaddleSeg / PP-Matting：https://github.com/PaddlePaddle/PaddleSeg
- ONNX Runtime：https://github.com/microsoft/onnxruntime · LiteRT：https://ai.google.dev/edge/litert · ExecuTorch：https://github.com/pytorch/executorch
- Core ML / Vision：https://developer.apple.com/documentation/vision/vngenerateforegroundinstancemaskrequest · https://developer.apple.com/documentation/vision/vnclassifyimagerequest · https://developer.apple.com/cn/articles/capwords/
