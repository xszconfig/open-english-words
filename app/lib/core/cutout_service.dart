import 'dart:io';

import 'package:flutter/services.dart';

/// 抠图结果。
class CutoutResult {
  /// 贴纸 PNG 路径（降级时与原图内容一致）。
  final String path;

  /// true = 抠图失败已降级（贴纸就是原图，前端应跳过"风吹背景"过渡动画）。
  final bool degraded;

  const CutoutResult(this.path, {required this.degraded});
}

/// 端侧抠图服务：通过 MethodChannel 调用 Android 原生 ONNX Runtime 推理。
///
/// - 成功：返回主体贴纸 PNG（透明背景）；
/// - 失败（模型缺失/原生模块异常）：降级返回原图，App 不崩溃。
class CutoutService {
  static const _channel = MethodChannel('openenglish/cutout');

  Future<CutoutResult> cutout(String photoPath, String outPath) async {
    try {
      final result = await _channel.invokeMethod<String>('cutout', {
        'photoPath': photoPath,
        'outPath': outPath,
      });
      if (result != null && File(result).existsSync()) {
        return CutoutResult(result, degraded: false);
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
    return CutoutResult(outPath, degraded: true);
  }

  static void debugPrint(String msg) {
    // ignore: avoid_print
    print(msg);
  }
}
