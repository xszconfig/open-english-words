import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/app_db.dart';
import 'process_page.dart';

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
      setState(() {
        _controller = c;
        _ready = true;
        _cameraError = null;
      });
    } catch (e) {
      setState(() => _cameraError = '相机不可用：$e');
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

  Future<void> _onPhoto(String path, {String ext = 'jpg'}) async {
    if (_shooting) return;
    setState(() => _shooting = true);
    try {
      final dest = await AppDb.instance.newPhotoPath(ext);
      await File(path).copy(dest);
      await _fixOrientation(dest); // 横拍照片：按 EXIF 转正，贴纸墙才不歪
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

  /// 按 EXIF Orientation 把照片转正（相机横拍时 JPEG 自带旋转标记，
  /// 不处理会导致贴纸墙/抠图全部竖着显示）。
  Future<void> _fixOrientation(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return;
      final baked = img.bakeOrientation(decoded);
      if (!identical(baked, decoded)) {
        await File(path).writeAsBytes(img.encodeJpg(baked, quality: 92));
      }
    } catch (_) {
      // 归一化失败不影响主流程
    }
  }

  Future<void> _takePicture() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _shooting) return;
    try {
      final x = await c.takePicture();
      await _onPhoto(x.path);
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
      if (x != null) await _onPhoto(x.path, ext: 'jpg');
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
                      // 全屏沉浸式预览：cover 裁剪填满可视区域（拍照仍是完整画面）
                      final ps = _controller!.value.previewSize;
                      return Center(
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
