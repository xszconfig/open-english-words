/// 全局配置。
///
/// API Key 通过编译期 --dart-define=ZHIPU_API_KEY=xxx 注入（不进入源码/git）；
/// 运行时可在设置页覆盖（存入本地 DB）。
class AppConfig {
  AppConfig._();

  /// 编译期注入的 key（来自 scripts/build.sh）
  static const String builtinApiKey = String.fromEnvironment('ZHIPU_API_KEY');

  /// GLM 开放平台 chat/completions 端点
  static const String glmEndpoint =
      'https://open.bigmodel.cn/api/paas/v4/chat/completions';

  /// 免费档（默认）
  static const String glmFlashModel = 'glm-4v-flash';

  /// 高精度付费档
  static const String glmProModel = 'glm-4.5v';

  /// 默认目标语言（代码 → 显示名）
  static const Map<String, String> allLangs = {
    'zh': '中文',
    'ja': '日语',
    'ko': '韩语',
    'es': '西班牙语',
  };

  static const List<String> defaultLangs = ['zh', 'ja', 'ko', 'es'];

  /// TTS 语言代码映射
  static const Map<String, String> ttsLocales = {
    'en': 'en-US',
    'zh': 'zh-CN',
    'ja': 'ja-JP',
    'ko': 'ko-KR',
    'es': 'es-ES',
  };
}
