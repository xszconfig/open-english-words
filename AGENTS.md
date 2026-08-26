# AGENTS.md — 迭代协作规则

> 给后续每一轮迭代（人类与 AI agent 共同遵守）。

## 0. 核心工程原则（每次迭代必守 ⭐）

1. **老功能不受影响**：新功能/修复上线，绝不能破坏已有功能（如贴纸墙、拍照、抠图）。改动前先想"对老数据/老路径的影响"。
2. **重要老功能必须回测**：每次迭代除了新功能的验证，必须对核心老路径做回归（贴纸墙展示、拍照→抠图→识别→保存、测验流程），且尽量落到自动化测试里（`app/test/` 下的回测用例）。
3. **验收证据**：每个功能迭代结束，必须产出 **1~2 条核心路径的测试证据**（截图或录屏），存放到 `docs/screenshots/`（命名：`<YYYYMMDD>-<功能>.png/mp4`），并在交付总结中给出文件路径。
4. **选取原则**：只发核心路径的 case（如"拍照 → 抠图过渡 → 识别 → 贴纸墙"整链路），不堆砌数量、不提交无关截图。
5. **录屏优先**用于动画/交互类改动（如过渡动画）；**静态截图**用于页面/布局类改动。
6. 证据在模拟器或真机上产出均可，但交付时必须标注环境（模拟器版本/API 级别，或真机型号/系统版本）。
7. 无法截图时（如纯逻辑改动），用测试用例输出替代，并说明原因。

## 0.1 历史事故档案（踩过的坑，严禁重犯）

- **贴纸墙白屏（2026-08-26）**：日期分组标题曾用 `DateFormat('M月d日 EEEE', 'zh_CN')`——intl 未初始化中文 locale 数据时会抛异常，release 包渲染异常 = 白屏，且只在出现"3 天前的词条"时触发（模拟器数据都是当天的所以测不出来）。**修复**：日期格式化一律手写，禁止依赖未初始化的 locale 数据；已有回测 `app/test/wall_regression_test.dart` 兜底。
- **release 包 R8 混淆导致 ONNX 崩溃**：`ai.onnxruntime.**` 必须 keep（见 §2）。
- **横拍照片方向**：只依赖 EXIF 会失效（很多设备不写 EXIF），必须叠加"拍照瞬间设备横竖屏状态"兜底（见 §2）。

## 1. 构建与验证（每次迭代必做）

- 一律 `bash scripts/build.sh`（内部：pub get + analyze + test + debug/release APK）。
- 构建在**临时干净目录**进行：仓库目录名含特殊字符（`\x08`），直接在仓库内构建 release 会因 AGP 增量 XML 报错；脚本已自动 rsync 到 `$TMPDIR/oew_build` 并拷回产物。
- 交付 APK：`app/build/app/outputs/flutter-apk/app-release.apk`（arm64，推荐装机）。
- GLM key 通过 `--dart-define=ZHIPU_API_KEY` 注入，**绝不写入代码/git**；无 key 时 App 自动走 Mock 模式（带 [示例] 徽标）。
- 改动必须过：`flutter analyze` 0 问题、`flutter test` 全绿（当前 16 用例）。

## 2. 端侧模型 / 原生改动注意事项

- 抠图模型：`app/android/app/src/main/assets/models/u2netp.onnx`（U²-Netp，4.5MB）。换模型必须同步验证：
  - ONNX Runtime 1.20 API（`OrtSession.Result` 是 Iterable，用 `get(name)` 取 `OnnxValue`）；
  - **R8 keep 规则**：`ai.onnxruntime.**` 必须保留（`app/android/app/proguard-rules.pro`），否则 release 包 native 崩溃。
- Android 12+ 相机必须显式请求运行时权限（camera 插件不会自动弹框）；拍照页已有 permission_handler 处理。
- 新增原生依赖尽量选预编译 AAR；Flutter gradle 插件会强制下载 NDK（本仓库已在 `toolchain/flutter/.../FlutterPlugin.kt` 打补丁跳过，因为工程无原生代码——换工具链版本时需重新检查）。
- 抠图模型升级路线与许可证坑（RMBG-2.0=CC BY-NC、EdgeSAM=非商用、RVM=GPL）见 `docs/tech-notes/04-cutout-quality.md`。

## 3. 模拟器回归（核心路径 case）

- 环境：AVD `test31`（Android 12 / API 31 / arm64），一键启动 `bash scripts/emulator.sh`。
- 核心路径 case：主界面 → 拍一张 → 权限弹窗 → 全屏预览 → 快门 → 风吹过渡 → 结果卡片（真实 GLM 识别）→ 存入贴纸墙（"今天"分组）。
- UI 自动化定位：用 `adb shell uiautomator dump` 找语义节点（快门节点 content-desc=`拍照快门`）再 tap，比硬编码坐标稳；关键坐标参考：拍一张 FAB (868,2178)。
- 已知模拟器问题：软渲染极慢（整链路 30~40s）、systemui 可能 ANR（点 Wait 即可）——**性能/流畅度类结论以真机为准**，模拟器只验证功能与崩溃。

## 4. 磁盘与工具链

- 工具链自包含在 `toolchain/`（Flutter SDK、JDK、Android SDK 组件）；Gradle/pub 缓存在仓库内（`.gradle-home/`、`.pub-cache/`）。
- 磁盘低于 ~3GB 时清理顺序：`app/build` → `$TMPDIR/oew_build` → `toolchain/flutter/bin/cache/artifacts/engine/` 中 ios/x86 等无用架构 → `.gradle-home/caches/9.3.1`（可重建）。
- 网络限制：plugins.gradle.org 直连会挂死；已通过 `scripts/mirrors.gradle.kts`（env.sh 自动部署）走阿里云镜像。
- Android SDK 相关 Java 工具（sdkmanager/avdmanager）需要 `JAVA_TOOL_OPTIONS="-Djava.net.preferIPv4Stack=true -Duser.home=<仓库内home>"`，否则写系统目录被沙箱拒绝。

## 5. 已知限制（v0.1）

- 识别需联网（GLM API）；抠图/发音/贴纸墙离线可用。
- 抠图模型为轻量 U²-Netp（边界质量一般）；升级路线见 `docs/tech-notes/04-cutout-quality.md`（已调研未实施）。
- 无云同步/账号/SRS 复习（v2 规划）。
