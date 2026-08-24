import 'package:flutter_test/flutter_test.dart';
import 'package:openenglish_words/core/glm_client.dart';
import 'package:openenglish_words/core/models.dart';

void main() {
  group('extractJsonObject', () {
    test('直接 JSON', () {
      final obj = extractJsonObject('{"english":"cat","confidence":0.9}');
      expect(obj!['english'], 'cat');
    });

    test('markdown 代码块包裹', () {
      const raw = '''
好的，这是识别结果：
```json
{"english":"banana","translations":{"zh":"香蕉"},"confidence":1.0}
```
''';
      final obj = extractJsonObject(raw);
      expect(obj!['english'], 'banana');
      expect(obj['translations']['zh'], '香蕉');
    });

    test('前后带文字', () {
      const raw = '我识别到它是一个 {"english":"apple","confidence":0.95}，希望有帮助。';
      final obj = extractJsonObject(raw);
      expect(obj!['english'], 'apple');
    });

    test('无 JSON 返回 null', () {
      expect(extractJsonObject('没有识别出来'), isNull);
    });
  });

  group('RecognitionResult', () {
    test('完整解析', () {
      final r = RecognitionResult.fromJson({
        'english': 'coffee mug',
        'phonetic': '/ˈkɔːfi mʌɡ/',
        'translations': {'zh': '咖啡杯', 'ja': 'マグカップ'},
        'example': {'en': 'I drink milk.', 'zh': '我喝牛奶。'},
        'confidence': 0.97,
      }, modelUsed: 'glm-4v-flash');
      expect(r.english, 'coffee mug');
      expect(r.translations['ja'], 'マグカップ');
      expect(r.isRecognized, isTrue);
      expect(r.toJson()['confidence'], 0.97);
    });

    test('低置信度判定为未识别', () {
      final r = RecognitionResult.fromJson(
          {'english': 'x', 'confidence': 0.2});
      expect(r.isRecognized, isFalse);
    });

    test('translationsJson 序列化', () {
      final r = RecognitionResult.fromJson({
        'english': 'cat',
        'translations': {'zh': '猫'},
        'example': {'en': 'The cat.'},
        'confidence': 0.9,
      });
      expect(r.translationsJson, contains('猫'));
      expect(r.exampleJson, contains('The cat.'));
    });
  });
}
