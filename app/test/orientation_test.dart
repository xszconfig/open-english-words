import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// 验证"横拍照片方向归一化"依赖的 EXIF bake 行为：
/// 带 Orientation=6（相机右旋 90°）的 JPEG，bakeOrientation 后宽高应互换。
void main() {
  test('bakeOrientation 能按 EXIF 转正横拍图', () {
    // 2x1 的横向图
    final im = img.Image(width: 2, height: 1);
    im.setPixelRgb(0, 0, 255, 0, 0);
    im.setPixelRgb(1, 0, 0, 0, 255);
    // 写入 EXIF Orientation=6（顺时针 90°，即横拍右转）
    im.exif.imageIfd['Orientation'] = 6;

    final bytes = Uint8List.fromList(img.encodeJpg(im, quality: 90));
    final decoded = img.decodeImage(bytes)!;

    final baked = img.bakeOrientation(decoded);
    expect(baked.width, 1);
    expect(baked.height, 2);
  });

  test('无 EXIF 旋转时 bakeOrientation 保持原样', () {
    final im = img.Image(width: 3, height: 2);
    final bytes = Uint8List.fromList(img.encodeJpg(im, quality: 90));
    final decoded = img.decodeImage(bytes)!;
    final baked = img.bakeOrientation(decoded);
    expect(baked.width, 3);
    expect(baked.height, 2);
  });
}
