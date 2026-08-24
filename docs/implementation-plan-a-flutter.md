# 落地设计：方案 A（云端 GLM-V 一体化）+ Flutter

- **日期**：2026-08-24
- **上游决策**：见 [tech-design.md](./tech-design.md)（方案 A + Flutter，首版 Android，预留 iOS）
- **目标**：把 MVP（拍照 → 抠图贴纸 + 识别英文名/多语言 → 当日贴纸墙）拆成可开工的工程级设计。

---

## 1. 总体架构

```
Flutter App（Android 首发，iOS 预留）
│
├─ 拍照页（camera/camerax 插件）
│     └─ 拍完 → 缩图 1024px JPEG 存临时文件
│
├─ 【并行两路处理】
│    ├─ 路 1 识别（网络）: GLM-4V  API ──▶ {英文名, 音标, 多语言译名, 例句}
│    └─ 路 2 抠图（本地）: MethodChannel → Android 原生 ONNX Runtime
│                           BiRefNet/U²-Netp ──▶ 前景 alpha → 贴纸 PNG
│
├─ 结果卡片页：贴纸 PNG + 大字英文 + 音标 + 多语言行 + 例句 + 发音按钮
├─ 存储（Drift/SQLite + 私有目录图片文件）
├─ 贴纸墙页：按日期分组 LazyVerticalGrid（3 列贴纸卡片，点击详情、长按删除）
└─ 发音：flutter_tts（系统 TTS，v1）；Piper/Sherpa-ONNX（离线升级路径）
```

**关键点**：抠图与识别互不依赖，同时发起；识别返回前可先展示"贴纸进行中"动效，感知延迟低。

---

## 2. 技术栈清单

| 类别 | 选型 | 许可证 | 说明 |
| --- | --- | --- | --- |
| 客户端 | **Flutter**（Dart 3.x） | BSD-3 | 官方支持 Android/iOS |
| 相机 | `camera` 或 `camerax`（官方插件） | BSD-3 | 拍静态照片即可，无需实时预览分析 |
| 网络 | `dio` | MIT | GLM API 调用（base64 图片） |
| 图片处理 | `image`（pub） | MIT | 缩放、JPEG 编码、alpha 合成贴纸 PNG |
| 端侧推理 | **MethodChannel + Android 原生 `com.microsoft.onnxruntime:onnxruntime-android` AAR** | MIT | 跑 BiRefNet/U²-Netp ONNX；iOS 后续用 ORT pod 或 Core ML，同一 Channel 接口 |
| 抠图模型 | **BiRefNet**（备选 **U²-Netp**，1M 参数兜底低端机） | MIT / Apache-2.0（商用前核对模型卡） | 显著性抠图直接出贴纸；ONNX 可取自 onnx-community 导出 |
| 识别模型 | **GLM-4V-Flash**（免费，默认）/ **GLM-4.5V**（高精度，可切换） | 智谱服务条款 | 单次调用输出结构化 JSON |
| 文本兜底 | **DeepSeek API**（可选） | 服务条款 | 图片识别失败/需要润色时，用英文名做文本翻译（API 不支持图片） |
| 发音 | `flutter_tts`（系统 TTS，v1）→ 升级 `sherpa_onnx`/Piper | MIT / Apache-2.0 | 系统 TTS 免费且多语言；离线质量升级走 Piper/Sherpa |
| 状态管理 | `flutter_riverpod` | MIT | 简单可靠 |
| 存储 | `drift` + `sqlite3_flutter_libs` | MIT | 词条 + 设置；图片文件存 `path_provider` 应用私有目录 |
| 路由 | `go_router`（可选） | BSD-3 | 3~4 个页面也可直接 Navigator |

---

## 3. 数据模型

```sql
CREATE TABLE words (
  id           INTEGER PRIMARY KEY AUTOINCREMENT,
  english      TEXT NOT NULL,            -- 英文名（主语言）
  phonetic     TEXT,                     -- 音标（API 返回）
  translations TEXT NOT NULL,            -- JSON: {"zh":"猫","ja":"猫","ko":"고양이","es":"gato"}
  example      TEXT,                     -- 例句（英文 + 目标语言对照，JSON）
  photo_path   TEXT NOT NULL,            -- 原图（压缩后）
  sticker_path TEXT NOT NULL,            -- 抠图贴纸 PNG（RGBA）
  confidence   REAL,                     -- 识别置信度（若 API 提供）
  model_used   TEXT,                     -- 'glm-4v-flash' | 'glm-4.5v'
  created_at   TEXT NOT NULL             -- ISO8601，贴纸墙按 date(created_at) 分组
);

CREATE TABLE settings (
  key   TEXT PRIMARY KEY,
  value TEXT
);
-- keys: target_langs=["zh","ja","ko","es"], glm_model='glm-4v-flash', 
--       fallback_deepseek='1', tts_engine='system'
```

---

## 4. GLM 识别服务设计

**端点**：`POST https://open.bigmodel.cn/api/paas/v4/chat/completions`（Authorization: Bearer `<你的 API Key>`）
（模型代码以智谱控制台当前为准：`glm-4v-flash`、`glm-4.5v`）

**图片**：拍照原图缩到 **≤1024px**、JPEG q85 → base64（`image_url` 字段），控制 token 与费用。

**Prompt 模板（核心）**：

```
你是儿童语言学习 App 的识物引擎。用户拍了一张照片，照片里通常有一个主体物体。
任务：
1. 识别照片里的主体物体，给出最准确的英文单词（名词，用日常说法，如 "coffee mug" 而不是 "cup"）。
2. 输出音标（美式 IPA）。
3. 翻译成用户设定的目标语言（默认：中文、日语、韩语、西班牙语）。
4. 给一句英文例句（8 词以内、适合儿童）及其中文翻译。
5. 如果无法确定物体，confidence 给 0，english 留空。

只输出 JSON，不要输出其他内容。格式示例：
{"english":"coffee mug","phonetic":"/ˈkɔːfi mʌɡ/","translations":{"zh":"咖啡杯","ja":"マグカップ","ko":"머그컵","es":"taza de café"},"example":{"en":"I drink milk from my mug.","zh":"我用我的杯子喝牛奶。"},"confidence":0.97}
```

**参数**：`temperature=0.2`、`response_format` 若模型支持则开启 JSON mode；不支持则解析时剥离代码块标记。

**容错**：
- 解析失败/`confidence<0.5`：走 DeepSeek 文本兜底（传 `english` 或原图描述给 DeepSeek 生成多语言+例句）；再失败提示"没认出来，换个角度拍试试"。
- 速率限制（429）/超时：指数退避重试 2 次，仍失败则提示稍后再试（抠图结果可先展示）。

**成本**（1000 张/月）：Flash 档 ¥0（有速率限制）；4.5V 档约 ¥5~7。设置页可切换模型档位。

---

## 5. 端侧抠图模块设计（Android 原生 + MethodChannel）

**为什么走原生 Channel 而不是纯 Dart 插件**：BiRefNet 的 Flutter 生态里没有第一方插件；`onnxruntime-android` AAR 是微软官方维护（MIT），原生 Kotlin 集成最稳；iOS 后接 ORT pod 即可复用同一套模型与逻辑。

```
Flutter                          Android (Kotlin)
CutoutService (Dart)             CutoutModule.kt
  cutout(photoPath) ──MethodChannel("app.cutout")──▶
     1. Bitmap 读图 → 缩到 512×512 → float32 归一化
     2. ORT session 推理 BiRefNet → [1,1,512,512] alpha
     3. 还原原图尺寸 → alpha 合成 RGBA PNG → 存 sticker 目录
     ◀── 返回贴纸 PNG 路径
```

- **模型**：首选 `BiRefNet`（512×512，边缘质量最好）；低端机兜底 `U²-Netp`（~1M 参数，更快）。模型文件放 `android/app/src/main/assets/models/`（或首次启动按需下载，包体优化）。
- **依赖**：`com.microsoft.onnxruntime:onnxruntime-android:latest`（MIT）。
- **性能预期**：中端安卓单张 100~300ms（CPU），完全离线。
- **iOS 迁移路径**：同一 MethodChannel，Swift 侧用 `onnxruntime-objc` pod（或转 Core ML 后走系统推理），Dart 层零改动。

**备选（纯 Dart）**：`tflite_flutter` + BiRefNet 的 TFLite 导出，免写原生代码，但量化/算子兼容需先验证，可作为 v2 简化项。

---

## 6. 页面与交互流程

| 页面 | 内容 |
| --- | --- |
| 1. 拍照页 | 全屏相机预览 + 快门；引导文案"对准一个物体拍一张"；底部显示今日已拍数量 |
| 2. 处理页 | 两路并行进度动效（贴纸描边动画 + "正在认出它…"）；成功后自动跳结果卡片 |
| 3. 结果卡片页 | 抠图贴纸（大图）+ 英文大字 + 音标 + 多语言译名行（目标语言 chips 可切换高亮）+ 例句 + 🔊 发音按钮 + [存入我的贴纸墙] / [重拍] |
| 4. 贴纸墙页 | 当日贴纸按拍摄时间排列：`LazyVerticalGrid`（3 列），卡片=贴纸 PNG+英文名；点击看详情；长按删除；上滑加载历史日期分组（`date(created_at)` 分组头） |
| 5. 设置页（可并入结果页菜单） | 目标语言多选、GLM 档位切换（Flash/4.5V）、发音引擎、清缓存 |

**MVP 不做**：账号系统、云同步、SRS 间隔复习（留 v2）、OCR 识文字。

---

## 7. 里程碑与任务分解

| 里程碑 | 内容 | 验收标准 |
| --- | --- | --- |
| **M1 骨架 + 拍照** | Flutter 工程、相机拍照、缩图存储、Drift 建表 | 能拍照、原图落盘、DB 可查 |
| **M2 识别链路** | GLM 客户端 + Prompt + JSON 解析 + 结果卡片页 | 拍 20 张常见物品，名称正确率 ≥90%，含多语言与例句 |
| **M3 抠图贴纸** | 原生 CutoutModule + ORT + BiRefNet + Channel | 贴纸 PNG 边缘干净；中端机单张 ≤300ms |
| **M4 贴纸墙** | 当日网格 + 日期分组 + 详情/删除 | 当天照片按序成墙，历史可按日期浏览 |
| **M5 发音与打磨** | flutter_tts 接入、语言切换、错误重试 UX、模型档位设置 | 单词/例句可发音，日/韩/西切换正确 |

**POC 先行（开工前 1~2 天）**：
1. 50 张生活物品照片 → GLM-4V-Flash 与 GLM-4.5V 各跑一遍，对比名称准确率与速率限制体验；
2. BiRefNet ONNX 在你的目标安卓机上实测单张延迟与边缘质量；
3. 若 Flash 免费档准确率/限流不达预期 → 默认档切 4.5V（月成本仍 <¥10）。

---

## 8. 关键风险与对策

| 风险 | 对策 |
| --- | --- |
| GLM-4V-Flash 免费档限流/精度不足 | 设置页一键切 GLM-4.5V；请求排队+退避重试；保留 DeepSeek 文本兜底 |
| 识别偶尔叫错名 | 结果卡片提供"改名字"入口（写入本地词典缓存，下次优先）；v2 可加置信度阈值提示 |
| ONNX 模型增大包体 | 模型文件放 assets（~10~30MB）可接受；后续改首次启动按需下载 |
| 系统 TTS 缺少某语言包 | 检测 `flutter_tts` 可用语言，缺失时引导下载/切 Piper 离线引擎 |
| 抠图边缘不完美 | U²-Netp ↔ BiRefNet 双模型开关；v2 升级"GLM 出框 + MobileSAM"精确抠图路径 |

---

## 9. 目录结构（建议）

```
lib/
  main.dart
  core/
    net/glm_client.dart          # GLM API 封装（含重试/降级）
    net/deepseek_client.dart     # 文本兜底
    cutout/cutout_service.dart   # MethodChannel 封装
    tts/tts_service.dart
    db/app_database.dart         # Drift
  features/
    capture/    capture_page.dart, capture_controller.dart
    recognition/ recognition_service.dart, prompt.dart, models.dart
    result/     result_page.dart, result_controller.dart
    wall/       wall_page.dart, wall_controller.dart, widgets/
android/app/src/main/
  kotlin/.../MainActivity.kt
  kotlin/.../cutout/CutoutModule.kt
  assets/models/birefnet.onnx  (u2netp.onnx)
```

---

## 10. 参考链接

- GLM 开放平台 API 文档与定价：https://open.bigmodel.cn/pricing
- DeepSeek API 文档：https://api-docs.deepseek.com
- onnxruntime-android（Maven）：https://mvnrepository.com/artifact/com.microsoft.onnxruntime/onnxruntime-android
- BiRefNet ONNX 导出：https://huggingface.co/onnx-community/BiRefNet_512x512-ONNX
- U²-Net：https://github.com/xuebinqin/U-2-Net
- Drift：https://drift.simonbinder.eu · flutter_tts：https://pub.dev/packages/flutter_tts · image：https://pub.dev/packages/image
