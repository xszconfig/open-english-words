import 'dart:convert';

/// 一次识别结果（GLM 返回的结构化 JSON）。
class RecognitionResult {
  final String english;
  final String phonetic;
  final Map<String, String> translations;
  final Map<String, String> example; // {'en': ..., 'zh': ...}
  final double confidence;
  final String modelUsed;
  final bool isMock;

  const RecognitionResult({
    required this.english,
    required this.phonetic,
    required this.translations,
    required this.example,
    required this.confidence,
    required this.modelUsed,
    this.isMock = false,
  });

  bool get isRecognized =>
      english.isNotEmpty && confidence >= 0.5;

  factory RecognitionResult.fromJson(Map<String, dynamic> json,
      {String modelUsed = '', bool isMock = false}) {
    final tr = <String, String>{};
    final trRaw = json['translations'];
    if (trRaw is Map) {
      trRaw.forEach((k, v) => tr[k.toString()] = v.toString());
    }
    final ex = <String, String>{};
    final exRaw = json['example'];
    if (exRaw is Map) {
      exRaw.forEach((k, v) => ex[k.toString()] = v.toString());
    }
    final conf = json['confidence'];
    return RecognitionResult(
      english: (json['english'] ?? '').toString().trim(),
      phonetic: (json['phonetic'] ?? '').toString().trim(),
      translations: tr,
      example: ex,
      confidence: conf is num ? conf.toDouble() : 0,
      modelUsed: modelUsed,
      isMock: isMock,
    );
  }

  Map<String, dynamic> toJson() => {
        'english': english,
        'phonetic': phonetic,
        'translations': translations,
        'example': example,
        'confidence': confidence,
      };

  String get translationsJson => jsonEncode(translations);
  String get exampleJson => jsonEncode(example);
}

/// 贴纸墙词条（数据库行对应的领域对象）。
class WordEntry {
  final int? id;
  final String english;
  final String phonetic;
  final Map<String, String> translations;
  final Map<String, String> example;
  final String photoPath;
  final String stickerPath;
  final double confidence;
  final String modelUsed;
  final bool isMock;
  final DateTime createdAt;

  const WordEntry({
    this.id,
    required this.english,
    required this.phonetic,
    required this.translations,
    required this.example,
    required this.photoPath,
    required this.stickerPath,
    required this.confidence,
    required this.modelUsed,
    required this.isMock,
    required this.createdAt,
  });

  factory WordEntry.fromMap(Map<String, dynamic> m) => WordEntry(
        id: m['id'] as int?,
        english: m['english'] as String,
        phonetic: (m['phonetic'] as String?) ?? '',
        translations: jsonDecode((m['translations'] as String?) ?? '{}')
            .cast<String, String>(),
        example: jsonDecode((m['example'] as String?) ?? '{}')
            .cast<String, String>(),
        photoPath: m['photo_path'] as String,
        stickerPath: m['sticker_path'] as String,
        confidence: (m['confidence'] as num?)?.toDouble() ?? 0,
        modelUsed: (m['model_used'] as String?) ?? '',
        isMock: (m['is_mock'] as int?) == 1,
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}
