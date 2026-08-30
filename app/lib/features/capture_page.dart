import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/app_db.dart';
import '../core/orientation.dart';
import 'process_page.dart';

/// 双指缩放的目标倍率（纯函数，便于测试）。
double clampZoomLevel({
  required double base,
  required double scale,
  required double minZoom,
  required double maxZoom,
}) {
  final next = base * scale;
  if (next < minZoom) return minZoom;
  if (next > maxZoom) return maxZoom;
  return next;
}

/// 闪光灯模式循环（纯函数，便于测试）：自动 → 常亮 → 关闭 → 自动。
FlashMode nextFlashMode(FlashMode current) => switch (current) {
      FlashMode.auto => FlashMode.torch,
      FlashMode.torch => FlashMode.off,
      _ => FlashMode.auto,
    };

/// 闪光灯模式的中文标签。
String flashModeLabel(FlashMode mode) => switch (mode) {
      FlashMode.auto => '自动闪光',
      FlashMode.torch => '常亮',
      FlashMode.off => '关闭',
      _ => '自动闪光',
    };

/// 拍照页：相机 + 相册选图。拍完存盘并进入处理页。
class CapturePage extends ConsumerStatefulWidget {
  const CapturePage({super.key});

  @override
  ConsumerState<CapturePage> createState() => _CapturePageState();
}

class _CapturePageState extends ConsumerState<CapturePage>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _ready = false;
  bool _shooting = false;
  String? _cameraError;
  double _zoomLevel = 1.0;
  double _zoomBase = 1.0;
  double _minZoom = 1.0;
  double _maxZoom = 1.0;
  FlashMode _flashMode = FlashMode.auto; // 默认自动闪光（暗才闪）
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      // Android 12+ 必须显式请求运行时权限（camera 插件不会自动弹框，缺失会直接崩溃）
      var status = await Permission.camera.status;
      if (!status.isGranted) {
        status = await Permission.camera.request();
      }
      if (!status.isGranted) {
        setState(() => _cameraError = status.isPermanentlyDenied
            ? '相机权限被永久拒绝，请到系统设置里允许'
            : '需要相机权限才能拍照');
        return;
      }
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _cameraError = '未检测到相机');
        return;
      }
      final c = CameraController(
        cameras.first,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      // 读取变焦范围（部分设备是固定焦距，min==max）
      var minZ = 1.0;
      var maxZ = 1.0;
      try {
        minZ = await c.getMinZoomLevel();
        maxZ = await c.getMaxZoomLevel();
      } catch (_) {}
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _controller = c;
        _ready = true;
        _cameraError = null;
        _minZoom = minZ;
        _maxZoom = maxZ;
        _zoomLevel = minZ;
        _zoomBase = minZ;
      });
      // 应用默认闪光模式（自动：画面暗时拍照才闪）
      try {
        await c.setFlashMode(_flashMode);
      } catch (_) {}
    } catch (e) {
      setState(() => _cameraError = '相机不可用：$e');
    }
  }

  /// 循环切换闪光灯：自动 → 常亮 → 关闭 → 自动
  Future<void> _cycleFlash() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final next = nextFlashMode(_flashMode);
    try {
      await c.setFlashMode(next);
      if (mounted) setState(() => _flashMode = next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('闪光灯不可用')));
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      c.dispose();
      setState(() => _ready = false);
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _onPhoto(String path,
      {String ext = 'jpg', bool? deviceIsLandscape}) async {
    if (_shooting) return;
    setState(() => _shooting = true);
    try {
      final dest = await AppDb.instance.newPhotoPath(ext);
      await File(path).copy(dest);
      // 方向归一化：EXIF 转正 + 拍照时的设备横竖屏状态兜底
      await normalizePhotoOrientation(dest,
          deviceIsLandscape: deviceIsLandscape);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ProcessPage(photoPath: dest),
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存照片失败：$e')));
      }
    } finally {
      if (mounted) setState(() => _shooting = false);
    }
  }

  Future<void> _takePicture() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _shooting) return;
    try {
      // 拍照瞬间的界面横竖屏状态（与用户所见一致，不依赖 EXIF）
      final isLandscape =
          MediaQuery.of(context).orientation == Orientation.landscape;
      final x = await c.takePicture();
      await _onPhoto(x.path, deviceIsLandscape: isLandscape);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('拍照失败：$e')));
      }
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      // 不带 maxWidth/quality：保留原始文件与 EXIF，方向归一化统一在 _onPhoto 做
      final x = await _picker.pickImage(source: ImageSource.gallery);
      if (x != null) {
        await _onPhoto(x.path, ext: 'jpg'); // 相册场景无设备状态，仅 EXIF
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('选图失败：$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _ready && _controller != null
        ? CameraPreview(_controller!)
        : Container(
            color: Colors.black87,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      _cameraError ?? '相机启动中…',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  if (_cameraError != null &&
                      _cameraError!.contains('系统设置')) ...[
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => openAppSettings(),
                      child: const Text('去系统设置开启'),
                    ),
                  ],
                ],
              ),
            ),
          );

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('拍照'),
        actions: [
          IconButton(
            tooltip: '闪光灯：${flashModeLabel(_flashMode)}（点击切换）',
            icon: Icon(switch (_flashMode) {
              FlashMode.auto => Icons.flash_auto,
              FlashMode.torch => Icons.flash_on,
              _ => Icons.flash_off,
            }),
            onPressed: _ready ? _cycleFlash : null,
          ),
          IconButton(
            tooltip: '从相册选图',
            icon: const Icon(Icons.photo_library_outlined),
            onPressed: _shooting ? null : _pickFromGallery,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _ready && _controller != null
                ? Builder(
                    builder: (context) {
                      final c = _controller!;
                      final ps = c.value.previewSize;
                      final minZ = _minZoom;
                      final maxZ = _maxZoom;
                      final zoomable = maxZ - minZ > 0.05;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        // 双指缩放
                        onScaleStart: (_) => _zoomBase = _zoomLevel,
                        onScaleUpdate: zoomable
                            ? (details) {
                                final next = clampZoomLevel(
                                  base: _zoomBase,
                                  scale: details.scale,
                                  minZoom: minZ,
                                  maxZoom: maxZ,
                                );
                                if ((next - _zoomLevel).abs() < 0.01) return;
                                setState(() => _zoomLevel = next);
                                c.setZoomLevel(next).catchError((_) {});
                              }
                            : null,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Center(
                              child: SizedBox.expand(
                                child: FittedBox(
                                  fit: BoxFit.cover,
                                  clipBehavior: Clip.hardEdge,
                                  child: SizedBox(
                                    width: ps?.height ?? 1080,
                                    height: ps?.width ?? 1920,
                                    child: preview,
                                  ),
                                ),
                              ),
                            ),
                            // 变焦指示
                            if (zoomable &&
                                _zoomLevel > minZ + 0.05)
                              Positioned(
                                top: 14,
                                left: 0,
                                right: 0,
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.black
                                          .withValues(alpha: 0.55),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      '${_zoomLevel.toStringAsFixed(1)}×',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  )
                : preview,
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 24),
              color: Colors.black,
              child: Column(
                children: [
                  const Text(
                    '对准一个物体，拍一张 📸',
                    style: TextStyle(color: Colors.white70, fontSize: 15),
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    label: '拍照快门',
                    button: true,
                    child: GestureDetector(
                      onTap: _shooting ? null : _takePicture,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                        ),
                        child: Center(
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
