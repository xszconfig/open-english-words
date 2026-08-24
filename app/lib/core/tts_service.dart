import 'package:flutter_tts/flutter_tts.dart';

import 'config.dart';

/// 发音服务：系统 TTS（v1）。目标语言缺失时自动回退英语。
class TtsService {
  final FlutterTts _tts = FlutterTts();
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    try {
      await _tts.awaitSpeakCompletion(true);
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(1.0);
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// 朗读文本；[langCode] 如 'en'/'zh'/'ja'。
  Future<void> speak(String text, String langCode) async {
    await init();
    if (!_ready) return;
    try {
      final locale = AppConfig.ttsLocales[langCode];
      if (locale != null) {
        final available = await _tts
            .getLanguages
            .then((v) => (v as List).map((e) => e.toString()).toSet());
        if (available.contains(locale)) {
          await _tts.setLanguage(locale);
        } else {
          await _tts.setLanguage('en-US');
        }
      }
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      // 发音失败静默降级
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
