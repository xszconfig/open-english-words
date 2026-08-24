import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_db.dart';
import 'config.dart';
import 'cutout_service.dart';
import 'glm_client.dart';
import 'mock_recognizer.dart';
import 'models.dart';
import 'tts_service.dart';

/// 应用设置（持久化到本地 DB）。
class AppSettings {
  final String apiKey; // 空 = 使用编译期注入的 builtinApiKey
  final String model;
  final List<String> langs;
  final bool mockOnly;

  const AppSettings({
    this.apiKey = '',
    this.model = AppConfig.glmFlashModel,
    this.langs = AppConfig.defaultLangs,
    this.mockOnly = false,
  });

  bool get hasAnyKey => effectiveApiKey.isNotEmpty;

  String get effectiveApiKey =>
      apiKey.isNotEmpty ? apiKey : AppConfig.builtinApiKey;

  bool get useMock => mockOnly || !hasAnyKey;

  AppSettings copyWith({
    String? apiKey,
    String? model,
    List<String>? langs,
    bool? mockOnly,
  }) =>
      AppSettings(
        apiKey: apiKey ?? this.apiKey,
        model: model ?? this.model,
        langs: langs ?? this.langs,
        mockOnly: mockOnly ?? this.mockOnly,
      );
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier() : super(const AppSettings());

  Future<void> load() async {
    final db = AppDb.instance;
    final key = await db.getSetting('api_key') ?? '';
    final model =
        await db.getSetting('glm_model') ?? AppConfig.glmFlashModel;
    final langsRaw = await db.getSetting('langs');
    final mockOnly = (await db.getSetting('mock_only')) == '1';
    state = AppSettings(
      apiKey: key,
      model: model,
      langs: langsRaw == null || langsRaw.isEmpty
          ? AppConfig.defaultLangs
          : langsRaw.split(','),
      mockOnly: mockOnly,
    );
  }

  Future<void> update(AppSettings next) async {
    state = next;
    final db = AppDb.instance;
    await db.setSetting('api_key', next.apiKey);
    await db.setSetting('glm_model', next.model);
    await db.setSetting('langs', next.langs.join(','));
    await db.setSetting('mock_only', next.mockOnly ? '1' : '0');
  }
}

/// 词条列表（贴纸墙数据源）。
class WordsNotifier extends StateNotifier<List<WordEntry>> {
  WordsNotifier() : super(const []);

  Future<void> refresh() async {
    state = await AppDb.instance.queryWords();
  }

  Future<void> add(WordEntry w) async {
    await AppDb.instance.insertWord(w);
    await refresh();
  }

  Future<void> remove(WordEntry w) async {
    if (w.id == null) return;
    await AppDb.instance.deleteWord(w.id!, w);
    await refresh();
  }
}

/// 识别编排：真实 GLM + 失败降级 Mock（结果带 isMock 标记）。
class RecognizeOutcome {
  final RecognitionResult result;
  final String? warning; // 非空表示降级/异常说明

  const RecognizeOutcome(this.result, this.warning);
}

class RecognitionService {
  const RecognitionService();

  Future<RecognizeOutcome> recognize({
    required String photoPath,
    required AppSettings settings,
  }) async {
    if (settings.useMock) {
      final r = await MockRecognizer().recognize(photoPath);
      return RecognizeOutcome(r, null);
    }
    try {
      final client = GlmClient(apiKey: settings.effectiveApiKey);
      final r = await client.recognize(
        photoPath: photoPath,
        langCodes: settings.langs,
        model: settings.model,
      );
      if (!r.isRecognized) {
        return const RecognizeOutcome(
          RecognitionResult(
              english: '',
              phonetic: '',
              translations: {},
              example: {},
              confidence: 0,
              modelUsed: ''),
          '没认出主体物体，换个角度再拍试试',
        );
      }
      return RecognizeOutcome(r, null);
    } catch (e) {
      // 网络/解析失败：降级 Mock，保证个人使用不中断
      final r = await MockRecognizer().recognize(photoPath);
      return RecognizeOutcome(r, '识别服务异常（$e），已显示示例数据');
    }
  }
}

// ---- Providers ----

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppSettings>(
        (ref) => SettingsNotifier());

final wordsProvider =
    StateNotifierProvider<WordsNotifier, List<WordEntry>>(
        (ref) => WordsNotifier());

final recognitionServiceProvider =
    Provider<RecognitionService>((ref) => const RecognitionService());

final cutoutServiceProvider =
    Provider<CutoutService>((ref) => CutoutService());

final ttsServiceProvider = Provider<TtsService>((ref) => TtsService());

/// 启动初始化：加载设置 + 词条
final bootstrapProvider = FutureProvider<void>((ref) async {
  await ref.read(settingsProvider.notifier).load();
  await ref.read(wordsProvider.notifier).refresh();
});
