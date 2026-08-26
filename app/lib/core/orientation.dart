import 'dart:io';

import 'package:image/image.dart' as img;

/// 照片方向归一化。
///
/// 两步：
/// 1. 先按 EXIF Orientation 转正（兼容相册导入、部分相机文件）；
/// 2. 若调用方提供了拍照时的设备横竖屏状态（[deviceIsLandscape]），
///    且转正后的像素方向与设备状态不一致，再旋转 90° 兜底
///    —— 因为不少设备/相机插件拍照时根本不写 EXIF 标记，
///    只靠 EXIF 会失效，必须以拍照瞬间的设备状态为准。
///
/// [deviceIsLandscape] 传 null 表示未知（相册场景），仅做 EXIF 归一化。
Future<void> normalizePhotoOrientation(
  String path, {
  bool? deviceIsLandscape,
}) async {
  try {
    final bytes = await File(path).readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return;

    var im = img.bakeOrientation(decoded);
    final isLandscape = im.width > im.height;
    if (deviceIsLandscape != null && isLandscape != deviceIsLandscape) {
      im = img.copyRotate(im, angle: 90);
    }

    if (!identical(im, decoded)) {
      await File(path).writeAsBytes(img.encodeJpg(im, quality: 92));
    }
  } catch (_) {
    // 归一化失败不影响主流程
  }
}
