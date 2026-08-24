# OpenEnglishWords 拍照学单词 📸🔤

拍一张生活物品的照片 → **自动抠出主体变成贴纸** → **识别英文名与多语言译名（中/日/韩/西）+ 例句** → 收藏进**当日贴纸墙**。面向儿童/语言学习者的"把英语学习融入日常生活"App，复刻 [CapWords](https://capwords.app) 的核心体验（Android 版，CapWords 仅有 iOS）。

## MVP 功能（M1–M5 已全部实现）

| 模块 | 说明 |
| --- | --- |
| M1 拍照 | 相机拍摄 + 相册选图，本地落盘 |
| M2 识别 | **GLM-V** 云端一次调用：英文名 + 音标 + 多语言译名 + 例句（`glm-4v-flash` 免费档默认，可切 `glm-4.5v`）；未配置 key 时自动 **Mock 模式** 全链路可跑 |
| M3 抠图 | 端侧 **U²-Netp ONNX**（4.5MB）显著性抠图 → RGBA 贴纸 PNG，完全离线（Android 原生 + ONNX Runtime 1.20） |
| M4 贴纸墙 | 按日期分组的 3 列贴纸网格，点击详情、长按删除 |
| M5 发音 | 系统 TTS 朗读单词/例句；设置页可切换目标语言与模型档位 |

## 快速开始

### 0. 环境（自包含，不污染系统）

- Flutter SDK：`toolchain/flutter`（3.47.1）
- JDK：`toolchain/jdk`（回退使用 Homebrew OpenJDK 21）
- Android SDK：复用 `~/Library/Android/sdk`（需已装 platforms + build-tools）
- 所有缓存（pub/gradle/dart 配置）都收在仓库目录内

```bash
# 一键构建 + 自验证（analyze + test + APK）
bash scripts/build.sh
# APK: app/build/app/outputs/flutter-apk/app-debug.apk
adb install -r app/build/app/outputs/flutter-apk/app-debug.apk
```

### 1. GLM API Key（两种方式）

```bash
# 方式 A：构建时注入（key 只进 APK，不进代码/git）
export ZHIPU_API_KEY=你的key && bash scripts/build.sh

# 方式 B：App 内"设置"页粘贴（运行时生效）
```

不配置 key 时 App 自动进入示例（Mock）模式，UI 全链路可体验。

### 2. 抠图模型

已内置 `app/android/app/src/main/assets/models/u2netp.onnx`（4.5MB）。
重新下载：`bash scripts/get_model.sh`。想换更高精度的 BiRefNet：下载后替换 assets 模型并在 `CutoutModule.kt` 调整输入尺寸（512）。

## 架构

```
拍照 → ┬─【端侧】U²-Netp ONNX 抠图 → 贴纸 PNG（离线，~100-300ms）
       └─【云端】GLM-4V 识别+多语言命名+例句（免费档，~2s）
       → 结果卡片（发音 TTS）→ SQLite 存储 → 当日贴纸墙
```

技术栈：Flutter（Android 首发，iOS 可迁移）+ Riverpod + sqflite + Dio + flutter_tts + MethodChannel/ONNX Runtime。
扣图与发音完全离线；识别时照片临时发送给智谱 AI，处理完即弃（不落服务器）。

## 文档

- [技术方案设计（三方案对比 + 决策）](docs/tech-design.md)
- [方案 A 落地设计](docs/implementation-plan-a-flutter.md)
- [CapWords 产品调研](docs/capwords-app-research.md)
- 模型调研：[识别/抠图](docs/tech-notes/01-detection-segmentation.md) · [翻译/发音](docs/tech-notes/02-translation-tts.md) · [VLM](docs/tech-notes/03-vlm.md)
- [验收清单](docs/ACCEPTANCE.md)

## 已知限制（v0.1）

- 识别需联网（设计如此）；抠图/发音/贴纸墙离线可用
- 抠图默认 U²-Netp（轻快）；追求边缘质量可换 BiRefNet
- 无云同步 / 账号系统（v2 规划：SRS 复习、OCR 识文字、iCloud/自建同步）
- 示例模式结果为内置假数据（带 [示例] 徽标），勿当作真实识别
