import 'dart:math';

import 'models.dart';

/// Mock 识别器：无 API key / 网络失败时的降级与开发调试用。
///
/// 根据照片文件名的 hash 从内置样本中选一个稳定结果，保证 UI 全链路可跑。
class MockRecognizer {
  static const _samples = <Map<String, dynamic>>[
    {
      'english': 'banana',
      'phonetic': '/bəˈnænoʊ/',
      'translations': {'zh': '香蕉', 'ja': 'バナナ', 'ko': '바나나', 'es': 'plátano'},
      'example': {'en': 'I eat a banana.', 'zh': '我吃一根香蕉。'},
      'confidence': 0.96,
    },
    {
      'english': 'apple',
      'phonetic': '/ˈæpl/',
      'translations': {'zh': '苹果', 'ja': 'リンゴ', 'ko': '사과', 'es': 'manzana'},
      'example': {'en': 'This apple is red.', 'zh': '这个苹果是红的。'},
      'confidence': 0.97,
    },
    {
      'english': 'cat',
      'phonetic': '/kæt/',
      'translations': {'zh': '猫', 'ja': 'ネコ', 'ko': '고양이', 'es': 'gato'},
      'example': {'en': 'The cat is on the table.', 'zh': '猫在桌子上。'},
      'confidence': 0.95,
    },
    {
      'english': 'coffee mug',
      'phonetic': '/ˈkɔːfi mʌɡ/',
      'translations': {'zh': '咖啡杯', 'ja': 'マグカップ', 'ko': '머그컵', 'es': 'taza de café'},
      'example': {'en': 'I drink milk from my mug.', 'zh': '我用我的杯子喝牛奶。'},
      'confidence': 0.94,
    },
    {
      'english': 'book',
      'phonetic': '/bʊk/',
      'translations': {'zh': '书', 'ja': '本', 'ko': '책', 'es': 'libro'},
      'example': {'en': 'I read a book.', 'zh': '我读一本书。'},
      'confidence': 0.93,
    },
  ];

  Future<RecognitionResult> recognize(String photoPath) async {
    // 模拟网络延迟，让进度动画可见
    await Future<void>.delayed(const Duration(milliseconds: 900));
    final seed = photoPath.codeUnits.fold<int>(0, (a, b) => a + b);
    final pick = _samples[seed % _samples.length];
    return RecognitionResult.fromJson(
      Map<String, dynamic>.from(pick),
      modelUsed: 'mock',
      isMock: true,
    );
  }
}

/// 随机样本（测试用）
Map<String, dynamic> randomMockSample() {
  return Map<String, dynamic>.from(
      MockRecognizer._samples[Random().nextInt(MockRecognizer._samples.length)]);
}
