# OpenEnglishWords 拍照学单词 📸🔤

拍一张生活物品的照片 → **自动抠出主体变成贴纸** → **识别英文名与多语言译名（中/日/韩/西）+ 例句** → 收藏进**贴纸墙**，并通过**每日单词测验**（答对放烟花 🎆）巩固记忆。面向儿童/语言学习者的"把英语学习融入日常生活"App，复刻 [CapWords](https://capwords.app) 的核心体验（Android 版，CapWords 仅有 iOS）。

## ✨ 功能总览

### 拍照与识别
- **全屏沉浸式相机预览**（cover 裁剪），支持**双指缩放**（带倍率指示）
- **闪光灯三态**：自动闪光（默认，画面暗才闪）/ 常亮 / 关闭
- 拍照后**"风把背景吹走"过渡动画**：主体保留，背景如被风吹散，自然呈现抠图贴纸
- **GLM-V 云端识别**（`glm-4v-flash` 免费档默认，可切 `glm-4.5v`）：英文名 + 音标 + 多语言译名 + 例句，一次调用完成；无 key 自动 **Mock 模式**全链路可跑
- **端侧抠图**：U²-Netp ONNX（4.5MB）→ RGBA 贴纸，完全离线（Android 原生 + ONNX Runtime）
- 横拍照片方向自动转正（EXIF + 拍照瞬间设备方向双保险）

### 贴纸墙
- 按日期分组的 3 列贴纸网格（今天/昨天/日期），点击详情、长按删除
- 数据完全本地（SQLite + 应用私有目录），离线可用

### 每日单词测验 🎆
- **每天 20:00 半屏提醒**：当天未完成只提示一次；贴纸墙右上角常驻入口可随时开测
- **三种题型**：看图猜词（贴纸）· 听音辨义（TTS 发音）· 词义匹配；每次 5 或 10 题随机抽词
- **答对庆典动画**：彩纸球打开 → 彩带落地 → 地面 2~3 枚礼花升空爆炸成圆形彩色烟花（循环播放直到点击继续）
- **满分奖杯双聚光灯**：5/5 时两束黄色舞台光（左上+右下）聚焦奖杯 🏆
- 一天可多次刷分，**只保存当天最好成绩**
- **成绩日历**：月历按红（<50%）/黄（50~79%）/绿（≥80%）三档标识每天成绩，点按看详情
- 测验记录页：每日最好成绩 + 与上次对比的提升趋势 + 当天测验次数

## 快速开始

### 0. 环境（自包含，不污染系统）

- Flutter SDK：`toolchain/flutter`（3.47.1）；JDK：`toolchain/jdk`（回退 Homebrew OpenJDK 21）
- Android SDK：复用 `~/Library/Android/sdk`（仓库内 SDK 自动补 build-tools 36）
- 所有缓存（pub/gradle/dart 配置）都收在仓库目录内

```bash
# 一键构建 + 自验证（analyze + test + debug/release APK）
bash scripts/build.sh

# 交付 APK（release/arm64 推荐装机）
adb install -r app/build/app/outputs/flutter-apk/app-release.apk

# 华为真机：安装器有多屏安全确认，用 huawei-adb-install / huawei-adb-fast-install
# skill 自动驱动（本机 ~/.agents/skills/ 下）
```

### 1. GLM API Key（两种方式）

```bash
# 方式 A：构建时注入（key 只进 APK，不进代码/git）
export ZHIPU_API_KEY=你的key && bash scripts/build.sh

# 方式 B：App 内"设置"页粘贴（运行时生效）
```

不配置 key 时 App 自动进入示例（Mock）模式，UI 全链路可体验（带 [示例] 徽标）。

### 2. 抠图模型

已内置 `app/android/app/src/main/assets/models/u2netp.onnx`（4.5MB）。
重新下载：`bash scripts/get_model.sh`。升级路线（BiRefNet-T int8 / 点选+SAM 等）见 [抠图质量调研](docs/tech-notes/04-cutout-quality.md)。

## 架构

```
拍照 → ┬─【端侧】U²-Netp ONNX 抠图 → 贴纸 PNG（离线，~100-300ms）
       │      → "风吹背景"过渡动画 → 结果卡片
       └─【云端】GLM-4V 识别+多语言命名+例句（免费档，~2s）
            → 结果卡片（发音 TTS）→ SQLite 存储 → 贴纸墙
测验 → 贴纸墙随机抽词 → 三题型 → 答对庆典动画 → quiz_daily 每日最好成绩
                                       → 成绩日历（红黄绿）/ 记录页（趋势）
```

技术栈：Flutter（Android 首发，iOS 可迁移）+ Riverpod + sqflite + Dio + flutter_tts + MethodChannel/ONNX Runtime。
抠图与发音完全离线；识别时照片临时发送给智谱 AI，处理完即弃（不落服务器）。

## 测试与验收

- `flutter analyze` 0 问题；**44/44 单元/组件测试全绿**（`app/test/`）
- 回归环境：Android 12 / API 31 模拟器（`bash scripts/emulator.sh`）+ 华为真机（HBN-AL00 / Android 12，已验收）
- 验收证据（截图/录屏）：`docs/screenshots/`

## 文档

- **工程规范**：[AGENTS.md](AGENTS.md)（核心原则 / 事故索引 / 每日迭代日志约定）
- **迭代日志**：[docs/changelog/](docs/changelog/)（按天整理：功能/修复/技术决策/调研/测试/提交）
- **事故库**：[docs/incidents/](docs/incidents/)（完整复盘；检索：`bash scripts/incident.sh <关键词>`）
- **方案设计**：[技术方案总设计](docs/tech-design.md) · [方案 A 落地设计](docs/implementation-plan-a-flutter.md)
- **调研报告**：[CapWords 产品调研](docs/capwords-app-research.md) · [识别/抠图](docs/tech-notes/01-detection-segmentation.md) · [翻译/发音](docs/tech-notes/02-translation-tts.md) · [VLM](docs/tech-notes/03-vlm.md) · [抠图质量升级](docs/tech-notes/04-cutout-quality.md)
- [验收清单](docs/ACCEPTANCE.md)

## 已知限制（v0.1）

- 识别需联网（GLM API）；抠图/发音/贴纸墙/测验离线可用
- 抠图模型为轻量 U²-Netp（边界质量一般）；升级路线见抠图质量调研（已调研未实施）
- 无云同步 / 账号系统（v2 规划：SRS 复习、OCR 识文字、iCloud/自建同步）
- 示例模式结果为内置假数据（带 [示例] 徽标），勿当作真实识别
