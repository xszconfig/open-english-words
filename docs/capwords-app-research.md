# CapWords App 调研报告

- **调研日期**：2026-08-24
- **调研方式**：以 Apple iTunes Lookup API、App Store 页面、官方站点、Apple 开发者官网文章等一手来源为主，GitHub API 辅助核对开源组件数据。

---

## 结论摘要（TL;DR）

- **确切名称**：**CapWords**（单写一个词，非 "Cap words"；不同地区 App Store 副标题不同，如 "CapWords: AI Language Tutor"、"CapWords: AI 口语教练"、"CapWords: AI 拍照学单词"）。用户记忆的 "Cap words" 基本正确，正式名称为 **CapWords**。
- **开发者**：**HappyPlan Tech**（创始人 Ace Lee，中国北京，3 人团队），Bundle ID 为 `com.HappyPlanTech.SnapWords`。
- **平台**：**仅 iOS**（iPhone + iPad，要求 iOS 17+）。**无官方安卓版**。
- **核心功能**：拍照识别真实物体 → 用 VisionKit 做"主体提取/抠图"变成"词汇贴纸"→ 显示目标语言单词、发音与例句 → 收藏到词汇本并做间隔重复复习。覆盖 **10 种目标语言**：英/中/西/法/日/韩/德/意/俄/葡。
- **荣誉**：**2025 Apple 设计大奖"乐趣横生"（Delight and Fun）得主**、App Store 年度 App、编辑精选、今日 App。
- **技术栈启示**：CapWords 本身**没有自研大模型**，抠图靠苹果原生 VisionKit，识别/翻译靠 ChatGPT-4 一次性调用；对"自建同类 App"最具参考价值的开源组合是 **YOLO / Grounding DINO + SAM / rembg（或 BiRefNet）+ ONNX Runtime（或 TFLite / ML Kit）+ 词典/翻译 API**。
- **最接近的开源完整项目**：GitHub 上**没有成熟（高 star）的完整开源项目**实现"拍照→检测→抠图→显示单词"；最接近的只有几个 0 star 的小型项目（详见第 4 节）。

---

## 1. App 确切身份

| 项目 | 内容 | 来源 |
| --- | --- | --- |
| 正式名称 | **CapWords** | [App Store（美区）](https://apps.apple.com/us/app/capwords-ai-language-tutor/id6738896465) |
| 各地区副标题 | 美区 "AI Language Tutor"；国区 "AI 口语教练"；新加坡 "AI 拍照学单词"；港台 "AI 相機學語言" | [iTunes Lookup（us）](https://itunes.apple.com/lookup?id=6738896465&country=us)、[iTunes Lookup（cn）](https://itunes.apple.com/lookup?id=6738896465&country=cn) |
| 开发者 | **HappyPlan Tech**（创始人 Ace Lee，北京，团队 3 人） | [开发者页面](https://apps.apple.com/us/developer/happyplan-tech/id1631297811)、[Apple 开发者故事（中文）](https://developer.apple.com/cn/articles/capwords/) |
| Bundle ID | `com.HappyPlanTech.SnapWords` | [iTunes Lookup](https://itunes.apple.com/lookup?id=6738896465&country=us) |
| 平台 | iOS 通用（iPhone + iPad），最低 iOS 17.0 | [iTunes Lookup](https://itunes.apple.com/lookup?id=6738896465&country=us) |
| 类别 | 教育（Education，副类 Utilities/工具） | [iTunes Lookup](https://itunes.apple.com/lookup?id=6738896465&country=us) |
| 价格 | 免费下载（Freemium）；高级版需订阅（月会员 / 年会员，可解锁无限拍照识别、完整例句、智能复习等） | [App Store 国区描述](https://apps.apple.com/cn/app/capwords-ai-%E5%8F%A3%E8%AF%AD%E6%95%99%E7%BB%83/id6738896465) |
| 首发时间 | **2025-02-14** | [iTunes Lookup（releaseDate）](https://itunes.apple.com/lookup?id=6738896465&country=us) |
| 当前版本 | 2.0.2（2026-08-19 更新） | [iTunes Lookup](https://itunes.apple.com/lookup?id=6738896465&country=us) |
| 体积 | 约 206 MB | [iTunes Lookup](https://itunes.apple.com/lookup?id=6738896465&country=us) |
| 年龄分级 | 4+ | [iTunes Lookup](https://itunes.apple.com/lookup?id=6738896465&country=us) |
| 评分 | 美区 4.64（455 条）；国区 4.77（5596 条） | [iTunes Lookup（us）](https://itunes.apple.com/lookup?id=6738896465&country=us)、[（cn）](https://itunes.apple.com/lookup?id=6738896465&country=cn) |
| 官方站点 | https://capwords.app | [官网](https://capwords.app) |
| 官方社媒/榜单 | 曾上线 [Product Hunt](https://www.producthunt.com/products/capwords) | [Product Hunt](https://www.producthunt.com/products/capwords) |

**结论**：用户记忆的名称基本正确 —— 这款 App 就是 **CapWords**（不是记错），功能描述（拍照识物、抠图、多语言显示单词、面向儿童）与真实产品高度吻合。App 上线后经历了一次定位扩展：从最早的"拍照识**物体**变贴纸"，扩展到也支持"拍照识**文字/标识**（OCR）"与"口语教练"。

> 备注：App 副标题随地区而异（口语教练 / 拍照学单词 / 相機學語言 / Photo Vocabulary / Language Tutor），但 App ID 均为 `6738896465`，为同一产品。

---

## 2. 功能清单（一手来源整理）

### 2.1 拍照识别（物体 + 文字）
- 国区官方描述："**拍照识词：AI 实时识别物体**，生成双语单词卡与例句"、"**日常翻译器**：旅行、购物时即拍即译菜单、标签、标识"——即同时支持**物体识别**与**文字/标识 OCR 翻译**两类能力。[App Store 国区描述](https://apps.apple.com/cn/app/capwords-ai-%E5%8F%A3%E8%AF%AD%E6%95%99%E7%BB%83/id6738896465)
- 美区官方描述强调 OCR 场景："Point your camera at any text … AI instantly recognizes and extracts words … Get smart definitions with context"。[App Store 美区描述](https://apps.apple.com/us/app/capwords-ai-language-tutor/id6738896465)
- 官方站点："Take a photo of any object. CapWords recognizes it and gives you the word, pronunciation, and sticker in your target language."（拍任意物体，给出目标语言的**单词、发音和贴纸**）。[官网 FAQ](https://capwords.app)

### 2.2 主体提取 / 抠图（核心签名功能）
- 官方站点："language learning app that helps you learn new words by snapping photos of real-world objects and **turning them into vocabulary stickers**"（把物体变成"词汇贴纸"）。[官网](https://capwords.app)
- Apple 开发者故事确认了完整技术链路与产品流程：**"拍摄 → 去背景 → 确认 → 显示结果"**；"对准日常物品（比如杯子）拍张照，App 就能利用 AI 将照片变成贴纸，并分享物品的名称和发音"；"生成的贴纸会直接收藏在 App 中"。[Apple 开发者故事（中文）](https://developer.apple.com/cn/articles/capwords/)
- 抠图实现方式：**使用苹果原生 VisionKit**（配合 AVFoundation）做背景移除，而不是 App 内集成大模型——"我们在 VisionKit 中找到了简洁高效的解法。它效果特别好，还不用在 App 中集成大模型"。[Apple 开发者故事（中文）](https://developer.apple.com/cn/articles/capwords/)

### 2.3 多语言支持
- 目标语言共 **10 种**：**英、中、西、法、日、韩、德、意、俄、葡**。[App Store 国区描述](https://apps.apple.com/cn/app/capwords-ai-%E5%8F%A3%E8%AF%AD%E6%95%99%E7%BB%83/id6738896465)
- App 自身界面（UI）语言为 8 种：英、法、德、意、日、韩、简中、西。[iTunes Lookup（languageCodesISO2A）](https://itunes.apple.com/lookup?id=6738896465&country=us)

### 2.4 发音 / 音频
- 官方站点 FAQ：CapWords 使用 **AVSpeechSynthesizer**（带 **Neural Voice** 支持）做高质量语音播放，使用 **AVAudioEngine** 播放音频。[官网](https://capwords.app)
- 国区描述："例句配发音，口语练习一步到位"。[App Store 国区描述](https://apps.apple.com/cn/app/capwords-ai-%E5%8F%A3%E8%AF%AD%E6%95%99%E7%BB%83/id6738896465)
- Apple 开发者故事："我们用 AVAudioEngine 播放音频，用 Neural Voice 让声音更自然"。[Apple 开发者故事（中文）](https://developer.apple.com/cn/articles/capwords/)

### 2.5 单词本 / 闪卡收藏
- "**我的词汇本**：自动保存所有已拍词汇，随时查看与复习"。[App Store 国区描述](https://apps.apple.com/cn/app/capwords-ai-%E5%8F%A3%E8%AF%AD%E6%95%99%E7%BB%83/id6738896465)
- 美区描述："Words automatically saved to your vocabulary"、"**Photo-linked flashcards**"（与照片关联的闪卡）、"Export to other apps"（导出到其他 App）。[App Store 美区描述](https://apps.apple.com/us/app/capwords-ai-language-tutor/id6738896465)

### 2.6 测验 / 复习（间隔重复）
- "**智能复习**：根据扫描记录，智能推送需要复习的词汇"；"学习统计：直观展示已学词数与连续学习天数"；"自定义提醒"。[App Store 国区描述](https://apps.apple.com/cn/app/capwords-ai-%E5%8F%A3%E8%AF%AD%E6%95%99%E7%BB%83/id6738896465)
- 美区描述："Review with intelligent **spaced repetition**"、"Progress tracking"。[App Store 美区描述](https://apps.apple.com/us/app/capwords-ai-language-tutor/id6738896465)

### 2.7 儿童友好设计
- 官方站点 FAQ："Can kids use CapWords? — Yes! CapWords is simple, visual, and safe, perfect for learners of all ages."。[官网](https://capwords.app)
- 年龄分级 **4+**；产品灵感源自创始人 3 岁女儿（"这个用英语怎么说？"）。[iTunes Lookup](https://itunes.apple.com/lookup?id=6738896465&country=us)、[Apple 开发者故事（中文）](https://developer.apple.com/cn/articles/capwords/)

### 2.8 离线能力
- 美区描述列出 "**Offline word bank**"（离线单词本——指已收藏词汇可离线查看），**并非离线识别**；识别本身依赖网络（照片需传给第三方 AI）。[App Store 美区描述](https://apps.apple.com/us/app/capwords-ai-language-tutor/id6738896465)

### 2.9 相册导入
- **未找到可靠的一手来源**明确写出"从相册导入照片识别"这一独立功能。官方站点与 App Store 描述均只强调"相机拍照"。官方站点 FAQ 提到用 **CloudKit** 同步"review progress 和 image-based content（基于图像的内容）"，暗示贴纸/图片内容会在 iPhone 与 iPad 间同步，但不能等同于"相册导入识别"功能。[官网](https://capwords.app)
  - 结论：相册导入功能**未确认**，标注为"未找到可靠来源"。

### 2.10 AI 技术与隐私说明
- 识别/翻译用 **ChatGPT-4**：团队"不断把 VisionKit 抠出来的各种物品喂给 ChatGPT，问它'这是什么？请用中文、法语、西班牙语……告诉我'"。[Apple 开发者故事（中文）](https://developer.apple.com/cn/articles/capwords/)
- 使用到的 Apple 框架（官方站点 FAQ 自述）：`AVSpeechSynthesizer`（发音，Neural Voice）、`VisionKit` + `AVFoundation`（拍摄与背景移除）、`CloudKit`（iPhone/iPad 间同步）、`Speech` / `SFSpeechRecognizer`（语音识别，对应后来的"口语教练"能力）。[官网](https://capwords.app)
- 隐私：**CapWords 不运营任何服务器**；用户照片会**临时传输给第三方 AI 模型做一次性识别，处理完立即丢弃**——不保存在本地、也不上传到任何 CapWords 服务器。[官网](https://capwords.app)、[Apple 开发者故事（中文）](https://developer.apple.com/cn/articles/capwords/)
  - 注意：官网 FAQ 里另有一句 "CapWords processes images locally on your device"（图片在本地处理）与上述"传输给第三方 AI 模型"的说明**存在措辞矛盾**；Apple 开发者故事与"数据如何处理"小节均明确为"传到 AI 模型一次性识别后删除"，以此为准。

---

## 3. 安卓实现情况

### 3.1 官方安卓版：**没有**
- 开发者 HappyPlan Tech 在 App Store 名下**只有两款 iOS 应用**：`CapWords` 与 `CapMusic`（2026-08-17 上线的照片生成歌单 App），**均无安卓版**。[开发者页面](https://apps.apple.com/us/developer/happyplan-tech/id1631297811)
- 在 Google Play 及官网均未发现 HappyPlan Tech 发布的官方 CapWords 安卓版。**结论：CapWords 暂无官方安卓版。**

> ⚠️ 注意防混淆：安卓上存在一款名为 **"SnapWords - Scan & Learn Words"** 的第三方应用（Bundle ID `com.aiany.snapwords`，开发者 aiany），名称/文案模仿 CapWords（页面标题含 "Scan CapWords"），但**不是** HappyPlan Tech 官方产品，疑似山寨/蹭名。[APKPure 页面](https://apkpure.com/cn/snapwords-scan-capwords/com.aiany.snapwords)

### 3.2 功能最接近的安卓同类 App
以下为"拍照识物 / 拍照学单词 / 拍照翻译"类安卓应用（功能接近 CapWords）：

- **Google Lens**（谷歌镜头）：物体/文字/地标识别 + 翻译，是最通用的底层能力来源。[Google Play](https://play.google.com/store/apps/details?id=com.google.ar.lens)
- **LingoLens**（`com.acquilearning.lingolens`）：拍照学语言类。[AppBrain](https://www.appbrain.com/app/lingolens/com.acquilearning.lingolens)
- **LanVizy: AI Snap Language Word**（`dev.cokale.lanvizy`）：拍照学单词。[AppBrain](https://www.appbrain.com/app/lanvizy-ai-snap-language-word/dev.cokale.lanvizy)
- **CamLingo**：拍照翻译学语言。[CamLingo 支持页](https://mrvincent2025.github.io/camlingo-support/index.html)
- **Glyphz**（`com.waypost`）：视觉化单词学习。[Google Play](https://play.google.com/store/apps/details?id=com.waypost&hl=en_US)

> 说明：以上多数为"拍照识物/翻译"通用型，**主体提取（抠图变贴纸）+ 儿童友好闪卡**这一 CapWords 差异化体验在安卓端没有明显对等的成熟产品。

---

## 4. 开源实现调研

### 4.1 完整开源项目：**没有成熟方案**
在 GitHub 上以多组关键词检索（"camera vocabulary language learning"、"photo flashcard translation"、"object detection language learning" 等），**未发现任何高 star 的完整开源项目**直接实现"拍照 → 物体检测 → 主体分割/抠图 → 显示单词/翻译"完整链路。

**最接近的小型项目（均 0 star、无许可证、属原型/课程作品级）**：

| 项目 | 技术栈 | 说明 | 链接 |
| --- | --- | --- | --- |
| `valentinho13/catch_lingo` | Flutter/Dart | "turns real-world objects into vocabulary using camera" | [GitHub](https://github.com/valentinho13/catch_lingo) |
| `thanh-dong/read-things` | Expo/React + TypeScript | "Camera-first vocabulary learning app — point at objects, learn their names" | [GitHub](https://github.com/thanh-dong/read-things) |
| `linhle15-ll/LinguaLens` | Android/Kotlin | "turns your camera into a vocabulary teacher"（安卓端，最贴近 CapWords 形态） | [GitHub](https://github.com/linhle15-ll/LinguaLens) |
| `zhaohuan2021gz-ux/Wordsnap-Echo` | HTML | "Snap a photo or paste text — AI extracts vocabulary" | [GitHub](https://github.com/zhaohuan2021gz-ux/Wordsnap-Echo) |

**结论**：要自建同类 App，现实路线是**用下述成熟开源组件自行拼装**，而非找现成的完整项目。

### 4.2 关键开源组件（截至 2026-08-24，star/许可证来自 GitHub API）

#### 物体检测 / 识别
| 组件 | Star | 许可证 | 说明 | 链接 |
| --- | --- | --- | --- | --- |
| **YOLO**（ultralytics） | 60,915 | AGPL-3.0 | 目标检测/实例分割，端侧可导出 TFLite/ONNX | [GitHub](https://github.com/ultralytics/ultralytics) |
| **CLIP**（OpenAI） | 34,218 | MIT | 图文对比学习，零样本"图→词/描述"匹配 | [GitHub](https://github.com/openai/CLIP) |
| **Grounding DINO**（IDEA-Research） | 10,514 | Apache-2.0 | 开放集文字提示目标检测（"说名字找物体"） | [GitHub](https://github.com/IDEA-Research/GroundingDINO) |
| **MobileNet** | —（属 tensorflow/models，197,384★） | Apache-2.0 | 轻量分类/检测骨干，移动端友好 | [GitHub（tensorflow/models）](https://github.com/tensorflow/models) |

> 补充：MobileNet 本身作为模型集合分布在 [tensorflow/models](https://github.com/tensorflow/models)（Apache-2.0）等仓库，未单独统计 star。

#### 主体分割 / 抠图
| 组件 | Star | 许可证 | 说明 | 链接 |
| --- | --- | --- | --- | --- |
| **Segment Anything（SAM）** | 54,754 | Apache-2.0 | Meta 的通用分割模型（提示式分割） | [GitHub](https://github.com/facebookresearch/segment-anything) |
| **SAM 2** | 19,749 | Apache-2.0 | SAM 的视频/实时扩展 | [GitHub](https://github.com/facebookresearch/sam2) |
| **rembg**（U²-Net） | 24,410 | MIT | 一键去背景 CLI/Python 库，简单易集成 | [GitHub](https://github.com/danielgatis/rembg) |
| **BiRefNet** | 4,088 | MIT | 高分辨率二分分割（抠图），边缘质量高 | [GitHub](https://github.com/ZhengPeng7/BiRefNet) |

#### 端侧推理框架
| 组件 | Star | 许可证 | 说明 | 链接 |
| --- | --- | --- | --- | --- |
| **ONNX Runtime** | 21,621 | MIT | 跨平台推理引擎（iOS/Android 均有） | [GitHub](https://github.com/microsoft/onnxruntime) |
| **TensorFlow / TensorFlow Lite** | 197,384 | Apache-2.0 | 移动端推理（TFLite）；TFLite Support 工具包 | [GitHub](https://github.com/tensorflow/tensorflow)、[tflite-support](https://github.com/tensorflow/tflite-support) |
| **Google ML Kit** | —（闭源 SDK，官方文档） | 商业 SDK | 谷歌官方端侧 API：物体检测、图像标记、OCR、翻译 | [官方文档](https://developers.google.com/ml-kit) |

#### 翻译 / 词典
| 组件 | Star | 许可证 | 说明 | 链接 |
| --- | --- | --- | --- | --- |
| **Free Dictionary API** | 3,586 | GPL-3.0 | 免费英文词典 JSON API | [GitHub](https://github.com/meetDeveloper/freeDictionaryAPI) |
| **LibreTranslate** | 16,117 | AGPL-3.0 | 开源自托管机器翻译 API，可离线 | [GitHub](https://github.com/LibreTranslate/LibreTranslate) |

> 说明：CapWords 用 ChatGPT-4 做识别+翻译（见 §2.10），因此"检测→翻译"一步可被单个多模态大模型（CLIP / GPT-4V / Grounding DINO + LLM）替代；而"抠图"更推荐本地模型（SAM / rembg / BiRefNet）或直接调用系统能力（iOS VisionKit）。

---

## 5. iOS 系统内置能力（与 CapWords 的技术关系）

CapWords 的"抠图/主体提取"直接复用了苹果系统能力，与下列 iOS 系统功能同源：

### 5.1 长按抠图 / 主体提取（Lift Subject）
- iOS 16 起，用户可在照片中**长按主体**把主体"抠"出来（复制/拖拽到其他 App）。官方支持页："Lift a subject from the photo or video background on iPhone"。[Apple 支持](https://support.apple.com/en-md/guide/iphone/iphfe4809658/18.0/ios/18.0)
- 开发者可编程调用的对应接口在 **Vision** 框架（`VNGenerateForegroundInstanceMaskRequest` 等，VisionKit 包装），这正是 CapWords 开发者所说的"用 VisionKit 做背景移除"的底层来源。[Apple 开发者故事（中文）](https://developer.apple.com/cn/articles/capwords/)

### 5.2 视觉查找（Visual Look Up）
- 系统"照片"App 的 **Visual Look Up** 可识别照片中的植物、动物、地标、艺术品等并给出信息（系统级"识物"）。官方支持页："Look up what's in a photo with your iPhone or iPad" / "Use Visual Look Up to identify objects in your photos and videos on iPhone"。[Apple 支持 1](https://support.apple.com/en-au/104962)、[Apple 支持 2](https://support.apple.com/is-is/guide/iphone/iph21c29a1cf/18.0/ios/18.0)

### 5.3 与 CapWords 的关系（技术结论）
- **抠图/主体提取**：CapWords 直接调用系统 VisionKit，能力与 iOS 16"长按抠图"同源，无需自研分割模型。
- **识物**：CapWords **没有用** Visual Look Up 的识物结果，而是把抠出的主体图发给 ChatGPT-4 做识别与多语言翻译（Visual Look Up 只支持有限类别、不支持按需多语言词汇输出）。[Apple 开发者故事（中文）](https://developer.apple.com/cn/articles/capwords/)
- 因此 CapWords ≈ **系统 VisionKit（抠图）+ ChatGPT-4（识物/翻译/例句）+ Apple 语音框架（发音）** 的整合产品，这也是它能以 3 人团队、约 4 个月快速上线的关键。[Apple 开发者故事（中文）](https://developer.apple.com/cn/articles/capwords/)

---

## 6. 主要引用来源汇总

**App 与开发者**
- [CapWords · App Store（美区）](https://apps.apple.com/us/app/capwords-ai-language-tutor/id6738896465)
- [CapWords · App Store（国区）](https://apps.apple.com/cn/app/capwords-ai-%E5%8F%A3%E8%AF%AD%E6%95%99%E7%BB%83/id6738896465)
- [HappyPlan Tech 开发者页面](https://apps.apple.com/us/developer/happyplan-tech/id1631297811)
- [CapWords 官方网站](https://capwords.app)
- [Apple 开发者故事 · 走进 CapWords 打动人心的妙趣设计（中文）](https://developer.apple.com/cn/articles/capwords/)
- [Apple Developer · Behind the appealing design of CapWords（英文）](https://developer.apple.com/articles/capwords/)
- [CapWords · Product Hunt](https://www.producthunt.com/products/capwords)
- [Apple 设计大奖 2025 获奖名单](https://developer.apple.com/cn/design/awards/)

**iOS 系统能力**
- [Lift a subject from the photo or video background on iPhone（Apple 支持）](https://support.apple.com/en-md/guide/iphone/iphfe4809658/18.0/ios/18.0)
- [Look up what's in a photo with your iPhone or iPad（Apple 支持）](https://support.apple.com/en-au/104962)
- [Use Visual Look Up to identify objects（Apple 支持）](https://support.apple.com/is-is/guide/iphone/iph21c29a1cf/18.0/ios/18.0)

**安卓同类**
- [Google Lens · Google Play](https://play.google.com/store/apps/details?id=com.google.ar.lens)
- [SnapWords（第三方山寨，开发者 aiany）· APKPure](https://apkpure.com/cn/snapwords-scan-capwords/com.aiany.snapwords)

**开源（GitHub）**
- [ultralytics/ultralytics](https://github.com/ultralytics/ultralytics) · [openai/CLIP](https://github.com/openai/CLIP) · [IDEA-Research/GroundingDINO](https://github.com/IDEA-Research/GroundingDINO) · [facebookresearch/segment-anything](https://github.com/facebookresearch/segment-anything) · [facebookresearch/sam2](https://github.com/facebookresearch/sam2) · [danielgatis/rembg](https://github.com/danielgatis/rembg) · [ZhengPeng7/BiRefNet](https://github.com/ZhengPeng7/BiRefNet) · [microsoft/onnxruntime](https://github.com/microsoft/onnxruntime) · [tensorflow/tensorflow](https://github.com/tensorflow/tensorflow) · [tensorflow/tflite-support](https://github.com/tensorflow/tflite-support) · [meetDeveloper/freeDictionaryAPI](https://github.com/meetDeveloper/freeDictionaryAPI) · [LibreTranslate/LibreTranslate](https://github.com/LibreTranslate/LibreTranslate) · [Google ML Kit 文档](https://developers.google.com/ml-kit)

---

## 附注（不确定项 / 缺失项）
- **相册导入识别**：未找到一手来源，标注"未找到可靠来源"。
- **离线识别**：不支持离线识别（识别需联网调第三方 AI）；仅"离线单词本"可离线查看。
- **安卓官方版**：不存在；Google Play 无官方 CapWords。
- GitHub star 数与许可证为调研日（2026-08-24）通过 [GitHub REST API](https://api.github.com) 实时读取，会随版本演进变化。
