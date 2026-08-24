import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openenglish_words/core/models.dart';
import 'package:openenglish_words/core/state.dart';
import 'package:openenglish_words/features/result_page.dart';

// 1×1 透明 PNG
final Uint8List kTinyPng = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x62, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

/// 注意：testWidgets 运行在 FakeAsync 时区，真实 I/O 异步操作不会完成，
/// 因此这里全部用同步 API 准备文件。
String _prepareDir() {
  final dir = Directory(
      '${Directory.systemTemp.path}/result_widget_${DateTime.now().microsecondsSinceEpoch}');
  dir.createSync();
  File('${dir.path}/p.jpg').writeAsBytesSync(kTinyPng);
  File('${dir.path}/s.png').writeAsBytesSync(kTinyPng);
  return dir.path;
}

void main() {
  testWidgets('结果卡片渲染：英文名/多语言/例句', (tester) async {
    final dir = _prepareDir();

    final outcome = RecognizeOutcome(
      RecognitionResult(
        english: 'banana',
        phonetic: '/bəˈnænoʊ/',
        translations: const {'zh': '香蕉', 'ja': 'バナナ', 'ko': '바나나', 'es': 'plátano'},
        example: const {'en': 'I eat a banana.', 'zh': '我吃一根香蕉。'},
        confidence: 0.96,
        modelUsed: 'mock',
        isMock: true,
      ),
      null,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: ResultPage(
            photoPath: '$dir/p.jpg',
            stickerPath: '$dir/s.png',
            outcome: outcome,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('banana'), findsOneWidget);
    expect(find.text('/bəˈnænoʊ/'), findsOneWidget);
    expect(find.text('香蕉'), findsOneWidget);
    expect(find.text('バナナ'), findsOneWidget);
    expect(find.text('plátano'), findsOneWidget);
    expect(find.text('I eat a banana.'), findsOneWidget);
    expect(find.text('[示例]'), findsOneWidget);
    expect(find.text('存入贴纸墙'), findsOneWidget);

    Directory(dir).deleteSync(recursive: true);
  });

  testWidgets('识别失败警告展示', (tester) async {
    final dir = _prepareDir();
    final outcome = RecognizeOutcome(
      RecognitionResult(
        english: '',
        phonetic: '',
        translations: const {},
        example: const {},
        confidence: 0,
        modelUsed: '',
      ),
      '没认出主体物体，换个角度再拍试试',
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: ResultPage(
            photoPath: '$dir/p.jpg',
            stickerPath: '$dir/s.png',
            outcome: outcome,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('未识别'), findsOneWidget);
    expect(find.text('没认出主体物体，换个角度再拍试试'), findsOneWidget);
    Directory(dir).deleteSync(recursive: true);
  });
}
