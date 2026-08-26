import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:openenglish_words/core/orientation.dart';

// 注意：normalizePhotoOrientation 内部用 dart:io 读写文件，
// 这里用普通 test()（非 testWidgets，避免 FakeAsync 卡真实 I/O）。
void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('orient_test');
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  String writeJpg(img.Image im) {
    final p = '${tmp.path}/t.jpg';
    File(p).writeAsBytesSync(Uint8List.fromList(img.encodeJpg(im, quality: 90)));
    return p;
  }

  test('无 EXIF 的横像素图 + 设备竖屏 → 转正为竖图', () async {
    // 2x1 横向像素（相机传感器横着输出）
    final im = img.Image(width: 2, height: 1);
    final p = writeJpg(im);

    await normalizePhotoOrientation(p, deviceIsLandscape: false);

    final out = img.decodeImage(File(p).readAsBytesSync())!;
    expect(out.width, 1);
    expect(out.height, 2);
  });

  test('无 EXIF 的横像素图 + 设备横屏 → 保持横图', () async {
    final im = img.Image(width: 2, height: 1);
    final p = writeJpg(im);

    await normalizePhotoOrientation(p, deviceIsLandscape: true);

    final out = img.decodeImage(File(p).readAsBytesSync())!;
    expect(out.width, 2);
    expect(out.height, 1);
  });

  test('EXIF Orientation=6（右转 90°）+ 设备横屏 → 双保险不双重旋转', () async {
    final im = img.Image(width: 2, height: 1);
    im.exif.imageIfd['Orientation'] = 6;
    final p = writeJpg(im);

    await normalizePhotoOrientation(p, deviceIsLandscape: true);

    // EXIF 转正后应为 1x2 竖图，但设备横屏 → 最终回到 2x1 横图
    final out = img.decodeImage(File(p).readAsBytesSync())!;
    expect(out.width, 2);
    expect(out.height, 1);
  });

  test('相册场景（deviceIsLandscape=null）仅按 EXIF 转正', () async {
    final im = img.Image(width: 2, height: 1);
    im.exif.imageIfd['Orientation'] = 6;
    final p = writeJpg(im);

    await normalizePhotoOrientation(p);

    final out = img.decodeImage(File(p).readAsBytesSync())!;
    expect(out.width, 1);
    expect(out.height, 2);
  });
}
