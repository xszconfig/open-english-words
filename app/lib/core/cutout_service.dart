import 'dart:io';

import 'package:flutter/services.dart';

/// 端侧抠图服务：通过 MethodChannel 调用 Android 原生 ONNX Runtime 推理。
///
/// - 成功：返回贴纸 PNG 路径；
/// - 失败（模型缺失/原生模块异常）：降级返回原图路径，App 不崩溃。
class CutoutService {
  static const _channel = MethodChannel('openenglish/cutout');

  /// 抠图。返回贴纸 PNG 路径；失败时降级返回 [photoPath] 本身。
  Future<String> cutout(String photoPath, String outPath) async {
    try {
      final result = await _channel.invokeMethod<String>('cutout', {
        'photoPath': photoPath,
        'outPath': outPath,
      });
      if (result != null && File(result).existsSync()) {
        return result;
      }
    } on MissingPluginException {
      // 无原生实现（如单元测试环境）
    } on PlatformException catch (e) {
      debugPrint('CutoutService: $e');
    }
    // 降级：贴纸 = 原图
    if (!File(outPath).existsSync() && File(photoPath).existsSync()) {
      await File(photoPath).copy(outPath);
    }
    return outPath;
  }

  static void debugPrint(String msg) {
    // ignore: avoid_print
    print(msg);
  }
}
