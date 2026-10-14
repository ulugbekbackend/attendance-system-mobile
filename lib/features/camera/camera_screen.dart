import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../core/device/photo.dart';
import 'face_guide.dart';

/// Selfi olish: FAQAT old kamera, galereyadan tanlash yo'q.
///
/// Kamera oqimida yuz jonli aniqlanadi: yuz ramka ichida va yetarli kattalikda bo'lsa ramka yashil bo'ladi
/// va tugma yoqiladi. ML Kit ishlamasa (qurilma muammosi) — rasmga olish baribir ruxsat etiladi,
/// yuz serverda tekshiriladi. Natija — siqilgan JPEG (`Navigator.pop`), bekor qilinsa `null`.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.title, this.hint});

  final String title;
  final String? hint;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  CameraController? _controller;
  final _detector = FaceDetector(options: FaceDetectorOptions(performanceMode: FaceDetectorMode.fast));
  FaceGuide _guide = FaceGuide.searching;
  bool _detecting = false;
  bool _streaming = false;
  int _detectorErrors = 0;
  bool _busy = false;
  String? _fatal;
  String? _error;

  /// ML Kit bir necha marta ketma-ket xato bersa — jonli tekshiruvsiz davom etamiz.
  bool get _detectorBroken => _detectorErrors >= 5;
  bool get _canCapture => !_busy && (_guide == FaceGuide.ready || _detectorBroken);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      final front = cameras.where((c) => c.lensDirection == CameraLensDirection.front).firstOrNull;
      if (front == null) {
        setState(() => _fatal = 'Telefonda old kamera topilmadi.');
        return;
      }
      final controller = CameraController(
        front,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
      await _startStream();
    } on Object catch (e) {
      if (mounted) setState(() => _fatal = "Kamerani ochib bo'lmadi: ${_describe(e)}");
    }
  }

  Future<void> _startStream() async {
    final controller = _controller;
    if (controller == null || _streaming) return;
    try {
      await controller.startImageStream(_onFrame);
      _streaming = true;
    } on Object catch (e) {
      // Oqim ishlamasa — jonli tekshiruvsiz (tugma baribir ishlaydi).
      setState(() {
        _detectorErrors = 99;
        _error = 'Jonli tekshiruv ishlamadi: ${_describe(e)}';
      });
    }
  }

  Future<void> _stopStream() async {
    final controller = _controller;
    if (controller == null || !_streaming) return;
    _streaming = false;
    try {
      await controller.stopImageStream();
    } on Object {
      // Oqim allaqachon to'xtagan bo'lishi mumkin.
    }
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_detecting || _busy || !mounted) return; // kadrlarni tashlab yuboramiz, navbat yig'ilmasin
    _detecting = true;
    try {
      final input = _toInputImage(image);
      if (input == null) return;
      final faces = await _detector.processImage(input);
      final rotated = input.metadata!.rotation == InputImageRotation.rotation90deg ||
          input.metadata!.rotation == InputImageRotation.rotation270deg;
      final size = rotated
          ? Size(image.height.toDouble(), image.width.toDouble())
          : Size(image.width.toDouble(), image.height.toDouble());
      final guide = evaluateFaces(faces.map((f) => f.boundingBox).toList(), size);
      _detectorErrors = 0;
      if (mounted && guide != _guide) setState(() => _guide = guide);
    } on Object catch (e) {
      _detectorErrors++;
      if (mounted && _detectorBroken) {
        setState(() => _error = 'Yuzni jonli aniqlash ishlamadi: ${_describe(e)}');
      }
    } finally {
      _detecting = false;
    }
  }

  InputImage? _toInputImage(CameraImage image) {
    final controller = _controller;
    if (controller == null || image.planes.isEmpty) return null;
    // Ilova faqat tik holatda — old kamera uchun burilish = sensor yo'nalishi.
    final rotation = InputImageRotationValue.fromRawValue(controller.description.sensorOrientation);
    if (rotation == null) return null;
    // NV21: Y (w*h) + interleaved VU (w*h/2). CameraX nv21 rejimida to'liq ma'lumot odatda birinchi plane'da;
    // aks holda plane'lar birlashtiriladi. Hajm mos kelmasa — kadr tashlab yuboriladi.
    final expected = image.width * image.height * 3 ~/ 2;
    final first = image.planes.first.bytes;
    final Uint8List bytes;
    if (first.length >= expected) {
      bytes = first.length == expected ? first : Uint8List.sublistView(first, 0, expected);
    } else {
      final joined = BytesBuilder(copy: false);
      for (final plane in image.planes) {
        joined.add(plane.bytes);
      }
      final all = joined.takeBytes();
      if (all.length < expected) return null;
      bytes = all.length == expected ? all : Uint8List.sublistView(all, 0, expected);
    }
    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: InputImageFormat.nv21,
        bytesPerRow: image.width,
      ),
    );
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || !_canCapture) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    File? file;
    try {
      await _stopStream();
      final shot = await controller.takePicture();
      file = File(shot.path);
      final Uint8List compressed = await compressPhoto(await file.readAsBytes());
      if (mounted) Navigator.of(context).pop(compressed);
      return;
    } on Object catch (e) {
      if (mounted) setState(() => _error = "Rasmga olib bo'lmadi: ${_describe(e)}");
    } finally {
      // Asl rasm telefonda qolmasin.
      if (file != null && await file.exists()) await file.delete();
      if (mounted) setState(() => _busy = false);
    }
    await _startStream();
  }

  String _describe(Object error) {
    if (error is CameraException) return '${error.code}${error.description == null ? '' : ' — ${error.description}'}';
    // Release'da ham to'liq matn — xodim xabarni menejerga yuborib, sababini aniqlash oson bo'lsin.
    final text = error.toString();
    return text.length > 200 ? '${text.substring(0, 200)}…' : text;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _streaming = false;
      _controller = null;
      controller.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _detector.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = _guide == FaceGuide.ready;
    final frameColor = ready ? Colors.greenAccent.shade400 : Colors.white.withValues(alpha: 0.8);
    final hint = _detectorBroken
        ? (widget.hint ?? 'Yuzingizni ramka ichiga joylab, rasmga oling')
        : (ready || widget.hint == null ? _guide.message : '${widget.hint}\n${_guide.message}');
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(widget.title), backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: _fatal != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_fatal!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
              ),
            )
          : controller == null || !controller.value.isInitialized
              ? const Center(child: CircularProgressIndicator())
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(child: CameraPreview(controller)),
                    _FaceFrame(color: frameColor, thick: ready),
                    Positioned(
                      left: 16,
                      right: 16,
                      top: 16,
                      child: _Banner(text: hint, color: ready ? Colors.green.shade700 : Colors.black),
                    ),
                    if (_error != null)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 128,
                        child: _Banner(text: _error!, color: Colors.red.shade800),
                      ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 32,
                      child: Center(
                        child: SizedBox(
                          width: 80,
                          height: 80,
                          child: FilledButton(
                            onPressed: _canCapture ? _capture : null,
                            style: FilledButton.styleFrom(
                              shape: const CircleBorder(),
                              padding: EdgeInsets.zero,
                              backgroundColor: Colors.green.shade600,
                              disabledBackgroundColor: Colors.grey.shade700,
                            ),
                            child: _busy
                                ? const CircularProgressIndicator(color: Colors.white)
                                : const Icon(Icons.camera_alt, size: 36, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _FaceFrame extends StatelessWidget {
  const _FaceFrame({required this.color, required this.thick});

  final Color color;
  final bool thick;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.7,
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: ShapeDecoration(
                shape: OvalBorder(side: BorderSide(color: color, width: thick ? 6 : 3)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: color.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 16), textAlign: TextAlign.center),
      ),
    );
  }
}
