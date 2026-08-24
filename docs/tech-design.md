# 技术方案设计：拍照学单词 App（OpenEnglishWords）

- **设计日期**：2026-08-24
- **✅ 决策记录（2026-08-24）**：识别方案选定 **方案 A（云端 GLM-V 一体化 + 端侧抠图）**；客户端框架选定 **Flutter**；首版平台 Android（架构预留 iOS）。落地级设计见 [implementation-plan-a-flutter.md](./implementation-plan-a-flutter.md)。
- **依据**：本仓库四份调研报告
  - [capwords-app-research.md](./capwords-app-research.md)（CapWords 产品与竞品调研）
  - [tech-notes/01-detection-segmentation.md](./tech-notes/01-detection-segmentation.md)（物体识别/抠图模型）
  - [tech-notes/02-translation-tts.md](./tech-notes/02-translation-tts.md)（翻译/命名/发音）
  - [tech-notes/03-vlm.md](./tech-notes/03-vlm.md)（免费/低成本 VLM 一体化）

---

## 1. 需求与约束

**MVP 功能**：

1. 拍照 → 识别照片中的主体物体；
2. 给出该物体的**英文名称**（可切换日/韩/西等语言，最好带例句）；
3. 把主体**抠图**成"贴纸"效果；
4. **当日贴纸墙**：当天拍的照片按"贴纸"形式列成列表/网格，可浏览（按日期分组）。

**技术约束（来自需求方）**：

- 第一版只做 **Android**，但客户端用**跨端框架**（KMP 或 Flutter），便于后续出 iOS 版；
- 希望**尽量用单个 VLM** 同时完成"识别 + 命名 + 翻译"；
- 模型**免费或有免费额度/低成本**即可，**个人自用为主**；
- 已有 **DeepSeek API** 与 **GLM（智谱）API** 账号；
- **对准确度有明确要求**：主体识别（抠对东西）和内容识别（名字叫对）都很重要。

---

## 2. 总体架构与核心链路

无论选哪个方案，App 的形态都一样，只有"识别+翻译"这一段（虚线框）的部署位置不同：

```
┌──────────────── Android App（KMP/CMP 或 Flutter）────────────────┐
│                                                                  │
│  Camera（CameraX / camera 插件）                                  │
│      │  拍摄原图                                                  │
│      ├──────────────▶ 【端侧抠图】BiRefNet / U²-Net ONNX ──▶ 贴纸PNG
│      │                                                           │
│      └─(缩到 ≤1024px)▶ 【识别+命名+翻译】  ◀── 方案 A/B/C 的差异点  │
│                             │                                    │
│                             ▼                                    │
│                    {英文名, 多语言译名, 例句, 音标}                 │
│                                                                  │
│  【发音】端侧 Piper / Sherpa-ONNX（离线 TTS，英/日/韩/西/中）        │
│                                                                  │
│  【存储】SQLDelight(KMP) / Drift(Flutter) + 本地图片文件           │
│      words(id, en, translations, example, sticker_path, photo,   │
│             created_at)   →  按日期分组渲染"当日贴纸墙"            │
└──────────────────────────────────────────────────────────────────┘
```

**关键设计决策**（提前说明两个全局结论）：

1. **抠图不要指望"单 VLM 连掩码一起输出"**。调研结论：能直接出掩码的开源 VLM 只有 Sa2VA（4B/8B 起步，手机偏重），其余是研究原型；主流最短链路是"显著性抠图（BiRefNet/rembg）独立完成"或"VLM 出框 → SAM 系出掩码"。所以**抠图统一用端侧模型**（Android 没有 iOS 那种系统级主体提取能力，必须自带模型）。
2. **"识别+命名+翻译"确实可以一个 VLM 搞定**——这就是方案 A 和方案 B 的核心；方案 C 是省成本的轻量备选。

---

## 3. 三大可选方案

### 方案 A：云端 VLM 一体化 + 端侧抠图（⭐ 推荐）

**思路**：完全复刻 CapWords 的实际做法（CapWords = VisionKit 抠图 + ChatGPT-4 识物），把 ChatGPT-4 换成你自己的 GLM 账号；抠图换成 Android 端侧模型。

| 环节 | 选型 | 许可证/费用 | 说明 |
| --- | --- | --- | --- |
| 识别+命名+翻译（一次调用） | **GLM-4.5V**（起步可用免费的 **GLM-4V-Flash**） | Flash **完全免费**（有速率限制）；4.5V ≈ ¥4/M 输入 + ¥12/M 输出（以官方定价页为准） | 一个 VLM 同时给出：主体名称（英文）+ 日/韩/西译名 + 例句，JSON 输出 |
| 兜底/文本后处理 | **DeepSeek API**（可选） | 你已有账号，文本极便宜 | DeepSeek API **不支持图片输入**，只能做"英文名 → 多语言润色/例句"的文本兜底 |
| 抠图（端侧） | **rembg（BiRefNet 或 U²-Netp）**，ONNX Runtime 推理 | rembg 库 MIT；U²-Net Apache-2.0；BiRefNet MIT（需最终核实） | 显著性抠图，单主体照片直接出贴纸，**无需 VLM 定位**，几十~一两百 ms |
| 发音（端侧） | **Piper（MIT）或 Sherpa-ONNX（Apache-2.0）** | 免费、离线无限 | 英/日/韩/西/中多语言声音，模型几十 MB |
| 客户端 | Flutter 或 KMP（见 §5） | — | — |

**成本估算（个人自用）**：GLM-4V-Flash 档 ≈ **¥0/月**；GLM-4.5V 档按 1000 张/月 ≈ **¥5~7/月**；抠图与 TTS 端侧零成本。

**优点**：✅ 最贴合"单 VLM"愿望，开发最快；✅ 准确度最高档（GLM-4.5V 为 106B 级多模态，日常物体识别+多语言命名可靠）；✅ 开放词汇（不限 COCO 80 类，任何物体都能命名）；✅ 自带例句能力；✅ 许可证风险极低（App 不打包受限于许可的模型）。

**缺点**：❌ 识别需联网；免费档有速率限制；照片会传给第三方（个人自用可接受）。

---

### 方案 B：本地开源 VLM 一体化（隐私/离线向）

**思路**：用 Apache-2.0 的开源 VLM 自部署，识别+框+多语言命名一次推理完成，完全离线、零 API 成本。

| 环节 | 选型 | 许可证/费用 | 说明 |
| --- | --- | --- | --- |
| 识别+命名+翻译（一次调用） | **Qwen3-VL-8B** 或 **Qwen2.5-VL-7B**（备选 MiniCPM-V 4.5、InternVL3-8B） | **Apache-2.0**（已核实模型卡），免费 | Qwen 系自带 **grounding（直接输出主体检测框）** + 29+ 语言 + 强 OCR，识别+定位一体，多语言命名可靠 |
| 部署形态（v1） | **你自己的 Mac 本地跑**（llama.cpp / Ollama / MLX，INT4 ≈ 4~5 GB），安卓 App 局域网调用 | 零 API 成本 | 手机直接跑 7~8B 太重（需中高端机、耗电），个人自用推荐"Mac 当私有推理服务器" |
| 手机端侧（v2 可选） | **Qwen3-VL-4B/2B** 或 **MiniCPM-V 4.5 INT4** | Apache-2.0 | 真正打包进 App，中高端手机可跑，精度略降 |
| 抠图（端侧） | **VLM 出框 → MobileSAM / EdgeSAM 掩码**；或仍用 BiRefNet 显著性抠图 | MobileSAM/EdgeSAM Apache-2.0 | Qwen 给的框喂给轻量 SAM，多主体照片也能精确抠出"对的那个" |
| 发音 | 同方案 A（Piper / Sherpa-ONNX） | 免费 | — |
| 客户端 | 同 §5 | — | — |

**成本**：**¥0/月**（一次性硬件/电费忽略）。

**优点**：✅ 完全离线、隐私最好、无速率限制；✅ Qwen 系 grounding 是开源最强，"识别+定位"精度有口碑（文档/OCR/grounding 对标甚至超过 GPT-4o）；✅ Apache-2.0 未来商用无风险。

**缺点**：❌ 工程量最大（要搭本地推理服务/或做端侧量化）；❌ v1 依赖"Mac 一直开机"；❌ 手机端侧跑 7B 在普通安卓机仍吃力；❌ 本地 7~8B 的识别精度整体略低于 106B 级云端模型。

---

### 方案 C：轻量本地识别 + 你已有 API/词典翻译（最省电最便宜）

**思路**：识别放端侧（毫秒级、零流量），"英文名 → 多语言"用 DeepSeek 文本 API 或离线词典。**注意**：此方案不满足"单 VLM"，作为对照方案。

| 环节 | 选型 | 许可证/费用 | 说明 |
| --- | --- | --- | --- |
| 识别（端侧） | **Florence-2-base**（MIT，0.23B，开放词汇检测+英文描述）或 **MediaPipe 物体检测**（Apache-2.0，COCO 80 类） | 免费、离线、<100ms | Florence-2 能检测任意物体并给英文标签；MediaPipe 集成最简但仅 80 类 |
| 翻译/命名 | ① **DeepSeek API**（文本）给多语言译名+例句；② 或纯离线词典 **ConceptNet（多语言名词）+ ECDICT（英中释义）** 打包 SQLite | ① 你已有账号，极便宜；② 免费离线；ConceptNet 数据 CC BY-SA（内置只读风险低） | 词典路线名词最"干净"、零成本，但无例句生成 |
| 抠图（端侧） | rembg（BiRefNet / U²-Netp） | 同方案 A | — |
| 发音 | Piper / Sherpa-ONNX | 免费 | — |
| 客户端 | 同 §5 | — | — |

**成本**：DeepSeek 翻译 ≈ **¥0.001/次级别**；词典路线 **¥0**。

**优点**：✅ 识别离线毫秒级、最省电省流量；✅ 模型小（<50MB）、低端机流畅；✅ 英文命名可靠。

**缺点**：❌ 不是单 VLM；❌ Florence-2 命名粒度/准确度低于 7B+ VLM，且描述仅英文、无例句；❌ MediaPipe 路线类别受限（80 类），拍到生僻物体会认不出。

---

## 4. 抠图（贴纸）专项：为什么选显著性抠图

- **推荐组件**：`rembg` 库（MIT）加载 **BiRefNet**（当前开源显著性抠图精度标杆）或 **U²-Netp**（1M 参数超轻量），ONNX Runtime 端侧推理。
- **理由**：儿童拍照场景**通常单主体居中**，显著性抠图一次搞定，不需要"检测框"这一跳；主体边缘质量好、贴纸观感佳。
- **升级路径**（多主体/复杂场景）：方案 B 的 "VLM 框 → MobileSAM 掩码"，或 Grounding DINO-Tiny + SAM2.1-Tiny（均 Apache-2.0）。
- **明确避开**：Ultralytics YOLO 全系（**AGPL-3.0**，商用需企业授权）、YOLO-NAS 权重（**非商用**）。

## 5. 跨端客户端框架：KMP vs Flutter

| 维度 | **Flutter** | **KMP + Compose Multiplatform** |
| --- | --- | --- |
| 跨平台成熟度 | 非常成熟（iOS/Android 双端多年） | CMP iOS 自 **1.8.0（2025-05）起稳定、生产可用**（[JetBrains 公告](https://blog.jetbrains.com/kotlin/2025/05/compose-multiplatform-1-8-0-released-compose-multiplatform-for-ios-is-stable-and-production-ready/)） |
| 相机 | 官方 `camera`/`camerax` 插件，现成 | CameraX（Android）+ expect/actual 封装 AVFoundation（iOS） |
| 端侧推理 | `google_mlkit_*` 官方插件、`tflite_flutter`、社区 ONNX 插件，生态最全 | **Google ML Kit 已有官方 KMP 支持**；ONNX Runtime 有社区 KMP 封装（官方 Android AAR/iOS 包可用） |
| UI 开发效率 | 极快，贴纸墙这类自绘 UI 顺手 | Compose 同样高效，与 Android 原生无缝 |
| 团队要求 | Dart | Kotlin（Android 团队零切换） |
| 结论 | 适合快速出双端、插件即插即用 | 适合 Kotlin/Android 背景团队、想共享更多业务代码 |

**说明**：无论选哪个，上文的模型链路完全一致；框架只影响相机/推理/存储的具体插件选型。两条路都有官方级 ML 集成支持，**按团队语言栈选择即可**。

## 6. 数据存储与贴纸墙

- **本地存储**：KMP 用 SQLDelight、Flutter 用 Drift/isar，存 `words(id, en_name, translations_json, example, sticker_path, photo_path, created_at)`；图片与贴纸 PNG 存应用私有目录。
- **贴纸墙**：`SELECT * WHERE date(created_at)=today ORDER BY created_at`，LazyVerticalGrid / GridView 按日期分组渲染，长按可删除/重新识别。MVP 不做云端同步（后续需要可加自建或 iCloud）。

## 7. 方案对比总表

| 维度 | A 云端 VLM（GLM） | B 本地 VLM（Qwen） | C 轻量本地+API/词典 |
| --- | --- | --- | --- |
| 单 VLM 完成识别+命名+翻译 | ✅ | ✅ | ❌（识别与翻译分离） |
| 识别准确度 | ⭐⭐⭐⭐（106B 云端） | ⭐⭐⭐½（7~8B 本地，grounding 强） | ⭐⭐⭐（Florence-2 英文命名可靠，粒度粗） |
| 主体抠图准确度 | ⭐⭐⭐⭐（BiRefNet） | ⭐⭐⭐⭐⭐（框+SAM，多主体也准） | ⭐⭐⭐⭐（BiRefNet） |
| 离线能力 | 识别需联网（抠图/发音离线） | ✅ 完全离线 | ✅ 识别离线（翻译可离线词典） |
| 月成本（个人） | ¥0（Flash）~¥7（4.5V/千张） | ¥0 | ≈¥0 |
| 开发工作量 | ⭐ 最小 | ⭐⭐⭐⭐ 最大 | ⭐⭐ |
| 隐私 | 照片传第三方 | 最好 | 好 |
| 许可证/商用风险 | 极低 | 低（Apache-2.0） | 低（注意 CC BY-SA 词典数据） |
| 扩展性 | 例句/OCR/多语言直接可用 | 同样可用 | 例句需另接 LLM |

## 8. 许可证风险清单（调研中确认的"雷"）

1. ❌ **Ultralytics YOLO 全系 = AGPL-3.0**：闭源商用需购买企业授权。
2. ❌ **YOLO-NAS 权重 = 非商用研究许可**；**NLLB-200 权重 = CC-BY-NC-4.0**（禁商用）。
3. ⚠️ 多处"代码许可 ≠ 权重许可"：CLIP 权重、Grounding DINO 大权重、IS-Net/DIS、BiRefNet 等，商用前需逐一核对模型卡。
4. ⚠️ ConceptNet/Wiktionary 数据 = CC BY-SA（share-alike）；LibreTranslate/Free Dictionary = AGPL/GPL。
5. ✅ 本方案选用的核心组件均为干净许可：Florence-2（MIT）、Qwen2.5/3-VL（Apache-2.0）、SAM/MobileSAM（Apache-2.0）、U²-Net（Apache-2.0）、ONNX Runtime（MIT）、Piper（MIT）、Sherpa-ONNX（Apache-2.0）、ECDICT（MIT）。

## 9. 成本估算汇总（个人自用，约 1000 张/月）

| 方案 | 识别/翻译 | 抠图 | 发音 | 合计 |
| --- | --- | --- | --- | --- |
| A（GLM-4V-Flash） | ¥0 | ¥0（端侧） | ¥0（端侧） | **¥0** |
| A（GLM-4.5V） | ~¥5~7 | ¥0 | ¥0 | **<¥10** |
| B（本地 Qwen） | ¥0（电费忽略） | ¥0 | ¥0 | **¥0** |
| C（Florence-2 + DeepSeek） | ~¥1 | ¥0 | ¥0 | **~¥1** |

## 10. 下一步：POC 验证清单（选定方案后）

1. 准备 50 张常见生活物品照片（杯子/水果/玩具/文具等），逐张核对：**名称对不对**（识别准确度）、**抠图边缘是否干净**（主体准确度）、延迟体感；
2. 方案 A：用 GLM-4V-Flash 打一遍，统计错误率与速率限制触发情况；不满意再切 GLM-4.5V 对比；
3. 抠图：BiRefNet ONNX 在目标安卓机（低端机）上测单张延迟；
4. 客户端：用选定的框架跑通「拍照 → 抠图 → 结果卡片 → 当日贴纸墙」最小闭环；
5. 确认后进入开发排期。

---

## 参考链接（关键一手来源）

- GLM-4V-Flash 免费上线：[智谱开放平台](https://open.bigmodel.cn/pricing) · [报道](https://hub.baai.ac.cn/view/41730#1)
- Qwen2.5-VL：[GitHub](https://github.com/QwenLM/Qwen2.5-VL) · [官方博客](https://qwenlm.github.io/blog/qwen2.5-vl/)；Qwen3-VL：[官方博客](https://qwenlm.github.io/blog/qwen3-vl/)
- Florence-2：[GitHub](https://github.com/microsoft/Florence-2) · [HF base](https://huggingface.co/microsoft/Florence-2-base)
- rembg：[GitHub](https://github.com/danielgatis/rembg)；BiRefNet：[GitHub](https://github.com/ZhengPeng7/BiRefNet)；U²-Net：[GitHub](https://github.com/xuebinqin/U-2-Net)
- MobileSAM：[GitHub](https://github.com/ChaoningZhang/MobileSAM)；SAM 2.1：[GitHub](https://github.com/facebookresearch/sam2)
- MediaPipe：[文档](https://ai.google.dev/edge/mediapipe)；ML Kit：[文档](https://developers.google.com/ml-kit)
- ONNX Runtime：[GitHub](https://github.com/microsoft/onnxruntime)
- Piper：[GitHub](https://github.com/rhasspy/piper)；Sherpa-ONNX：[GitHub](https://github.com/k2-fsa/sherpa-onnx)
- ECDICT：[GitHub](https://github.com/skywind3000/ECDICT)；ConceptNet：[GitHub](https://github.com/commonsense/conceptnet5)
- Compose Multiplatform 1.8.0（iOS 稳定）：[JetBrains Blog](https://blog.jetbrains.com/kotlin/2025/05/compose-multiplatform-1-8-0-released-compose-multiplatform-for-ios-is-stable-and-production-ready/)
- CapWords 技术揭秘：[Apple 开发者故事（中文）](https://developer.apple.com/cn/articles/capwords/)
