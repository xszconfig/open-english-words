import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openenglish_words/features/capture_page.dart';

void main() {
  group('clampZoomLevel（双指缩放倍率）', () {
    test('正常范围内：base × scale', () {
      expect(
        clampZoomLevel(base: 1.0, scale: 2.0, minZoom: 1.0, maxZoom: 4.0),
        2.0,
      );
    });

    test('超出上限截断', () {
      expect(
        clampZoomLevel(base: 3.0, scale: 3.0, minZoom: 1.0, maxZoom: 4.0),
        4.0,
      );
    });

    test('低于下限截断（双指缩小回 1×）', () {
      expect(
        clampZoomLevel(base: 1.2, scale: 0.5, minZoom: 1.0, maxZoom: 4.0),
        1.0,
      );
    });

    test('连续缩放以手势开始时的倍率为基准', () {
      // 从 2× 开始，放大 1.5 倍 → 3×
      expect(
        clampZoomLevel(base: 2.0, scale: 1.5, minZoom: 1.0, maxZoom: 8.0),
        3.0,
      );
    });
  });

  group('nextFlashMode（闪光灯模式循环）', () {
    test('自动 → 常亮 → 关闭 → 自动', () {
      expect(nextFlashMode(FlashMode.auto), FlashMode.torch);
      expect(nextFlashMode(FlashMode.torch), FlashMode.off);
      expect(nextFlashMode(FlashMode.off), FlashMode.auto);
    });

    test('未知模式回落到自动', () {
      expect(nextFlashMode(FlashMode.always), FlashMode.auto);
    });
  });

  group('flashModeLabel（中文标签）', () {
    test('三种模式标签', () {
      expect(flashModeLabel(FlashMode.auto), '自动闪光');
      expect(flashModeLabel(FlashMode.torch), '常亮');
      expect(flashModeLabel(FlashMode.off), '关闭');
    });
  });
}
