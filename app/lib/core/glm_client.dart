import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:image/image.dart' as img;

import 'config.dart';
import 'models.dart';

/// 识物 Prompt：目标语言由调用方注入。
String buildRecognitionPrompt(List<String> langCodes) {
  final names = langCodes
      .map((c) => AppConfig.allLangs[c] ?? c)
      .join('、');
  return '你是儿童语言学习 App 的识物引擎。用户拍了一张照片，照片里通常有一个主体物体。\n'
      '任务：\n'
      '1. 识别照片里的主体物体，给出最准确的英文单词（名词，用日常说法，如 "coffee mug" 而不是 "cup"）。\n'
      '2. 输出音标（美式 IPA）。\n'
      '3. 翻译成目标语言：$names。\n'
      '4. 给一句英文例句（8 词以内、适合儿童）及其中文翻译。\n'
      '5. 如果无法确定物体，confidence 给 0，english 留空。\n'
      '只输出 JSON，不要输出其他内容。格式示例：\n'
      '{"english":"coffee mug","phonetic":"/ˈkɔːfi mʌɡ/",'
      '"translations":{"zh":"咖啡杯","ja":"マグカップ","ko":"머그컵","es":"taza de café"},'
      '"example":{"en":"I drink milk from my mug.","zh":"我用我的杯子喝牛奶。"},'
      '"confidence":0.97}';
}

/// 从模型原始输出中提取 JSON 对象（容忍 markdown 代码块包裹）。
Map<String, dynamic>? extractJsonObject(String raw) {
  final text = raw.trim();
  final candidates = <String>[text];
  final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```');
  for (final m in fence.allMatches(text)) {
    candidates.add(m.group(1)!);
  }
  final brace = RegExp(r'\{[\s\S]*\}');
  for (final c in candidates) {
    final m = brace.firstMatch(c.trim());
    if (m != null) {
      try {
        final obj = jsonDecode(m.group(0)!);
        if (obj is Map<String, dynamic>) return obj;
      } catch (_) {
        // 尝试下一个候选
      }
    }
  }
  return null;
}

/// 把本地照片处理成 API 用的 base64 JPEG（缩到 ≤1024px、q85，控制 token）。
Future<String> imageToBase64Jpeg(String photoPath) async {
  final bytes = await File(photoPath).readAsBytes();
  var decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('无法解码图片');
  }
  final longest = decoded.width > decoded.height ? decoded.width : decoded.height;
  if (longest > 1024) {
    decoded = img.copyResize(decoded, width: decoded.width > decoded.height ? 1024 : null, height: decoded.height >= decoded.width ? 1024 : null);
  }
  final jpeg = img.encodeJpg(decoded, quality: 85);
  return base64Encode(Uint8List.fromList(jpeg));
}

/// GLM 云端识别客户端。
class GlmClient {
  final Dio _dio;

  GlmClient({this.apiKey})
      : _dio = Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 60),
          sendTimeout: const Duration(seconds: 30),
        ));

  final String? apiKey;

  /// 调用 GLM-V 识别主体物体。
  Future<RecognitionResult> recognize({
    required String photoPath,
    required List<String> langCodes,
    required String model,
    String? keyOverride,
  }) async {
    final key = keyOverride ?? apiKey;
    if (key == null || key.isEmpty) {
      throw const ApiKeyMissingException();
    }
    final b64 = await imageToBase64Jpeg(photoPath);
    final resp = await _dio.post(
      AppConfig.glmEndpoint,
      options: Options(headers: {
        'Authorization': 'Bearer $key',
        'Content-Type': 'application/json',
      }),
      data: jsonEncode({
        'model': model,
        'temperature': 0.2,
        'messages': [
          {
            'role': 'user',
            'content': [
              {
                'type': 'image_url',
                'image_url': {'url': 'data:image/jpeg;base64,$b64'},
              },
              {'type': 'text', 'text': buildRecognitionPrompt(langCodes)},
            ],
          }
        ],
      }),
    );
    final data = resp.data;
    if (data is! Map || data['choices'] is! List) {
      throw RecognitionException('响应结构异常: ${resp.data}');
    }
    final choices = data['choices'] as List;
    if (choices.isEmpty) {
      throw const RecognitionException('模型未返回结果');
    }
    final content =
        (choices.first['message']?['content'] ?? '').toString();
    final obj = extractJsonObject(content);
    if (obj == null) {
      throw RecognitionException('无法解析模型输出: ${content.substring(0, content.length > 200 ? 200 : content.length)}');
    }
    return RecognitionResult.fromJson(obj, modelUsed: model);
  }
}

class ApiKeyMissingException implements Exception {
  const ApiKeyMissingException();
  @override
  String toString() => '未配置 API Key（设置页可填写，或构建时注入）';
}

class RecognitionException implements Exception {
  const RecognitionException(this.message);
  final String message;
  @override
  String toString() => message;
}
