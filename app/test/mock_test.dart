import 'package:flutter_test/flutter_test.dart';
import 'package:openenglish_words/core/mock_recognizer.dart';
import 'package:openenglish_words/core/models.dart';

void main() {
  test('Mock 识别返回有效结果且确定性一致', () async {
    final mock = MockRecognizer();
    final a = await mock.recognize('/photos/photo_123.jpg');
    final b = await mock.recognize('/photos/photo_123.jpg');
    expect(a.isMock, isTrue);
    expect(a.english, isNotEmpty);
    expect(a.translations['zh'], isNotNull);
    expect(a.english, b.english);
  });

  test('不同照片可能给出不同样本（hash 分散）', () async {
    final mock = MockRecognizer();
    final results = <String>{};
    for (var i = 0; i < 10; i++) {
      results.add((await mock.recognize('/p/$i.jpg')).english);
    }
    expect(results.length, greaterThan(1));
  });

  test('randomMockSample 结构完整', () {
    final m = randomMockSample();
    final r = RecognitionResult.fromJson(m);
    expect(r.english, isNotEmpty);
    expect(r.confidence, greaterThan(0.9));
  });
}
