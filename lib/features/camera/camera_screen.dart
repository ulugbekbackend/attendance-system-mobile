import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../core/device/photo.dart';

/// Selfi olish: FAQAT old kamera, galereyadan tanlash yo'q.
/// Rasm olingach ML Kit bilan kadrda bitta yetarli kattalikdagi yuz borligi tekshiriladi.
/// Natija — siqilgan JPEG baytlari (`Navigator.pop`), bekor qilinsa `null`.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.title, this.hint});

  final String title;
  final String? hint;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  CameraController? _controller;
  final _detector = FaceDetector(
    options: FaceDetectorOptions(performanceMode: FaceDetectorMode.accurate, minFaceSize: 0.2),
  );
  String? _error;
  String? _warning;
  bool _busy = false;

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
        setState(() => _error = 'Telefonda old kamera topilmadi.');
        return;
      }
      final controller = CameraController(front, ResolutionPreset.high, enableAudio: false);
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } on CameraException catch (e) {
      setState(() => _error = "Kamerani ochib bo'lmadi (${e.code}).");
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _controller = null;
      controller.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || _busy) return;
    setState(() {
      _busy = true;
      _warning = null;
    });
    File? file;
    try {
      final shot = await controller.takePicture();
      file = File(shot.path);
      final faces = await _detector.processImage(InputImage.fromFilePath(shot.path));
      if (faces.isEmpty) {
        _warn("Yuz topilmadi. Yuzingiz ramka ichida va yaqinroq bo'lsin.");
        return;
      }
      if (faces.length > 1) {
        _warn("Kadrda faqat o'zingiz bo'ling.");
        return;
      }
      final Uint8List compressed = await compressPhoto(await file.readAsBytes());
      if (mounted) Navigator.of(context).pop(compressed);
    } on CameraException catch (e) {
      _warn("Rasmga olib bo'lmadi (${e.code}). Qayta urinib ko'ring.");
    } finally {
      // Asl rasm telefonda qolmasin.
      if (file != null && await file.exists()) await file.delete();
      if (mounted) setState(() => _busy = false);
    }
  }

  void _warn(String message) {
    if (mounted) setState(() => _warning = message);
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
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(widget.title), backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
              ),
            )
          : controller == null || !controller.value.isInitialized
              ? const Center(child: CircularProgressIndicator())
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(child: CameraPreview(controller)),
                    const _FaceFrame(),
                    Positioned(
                      left: 16,
                      right: 16,
                      top: 16,
                      child: _Banner(text: _warning ?? widget.hint ?? "Yuzingizni ramka ichiga joylang", warning: _warning != null),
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
                            onPressed: _busy ? null : _capture,
                            style: FilledButton.styleFrom(shape: const CircleBorder(), padding: EdgeInsets.zero),
                            child: _busy
                                ? const CircularProgressIndicator(color: Colors.white)
                                : const Icon(Icons.camera_alt, size: 36),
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
  const _FaceFrame();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.7,
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: OvalBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.8), width: 3)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.warning});

  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: (warning ? Colors.orange.shade800 : Colors.black).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 16), textAlign: TextAlign.center),
      ),
    );
  }
}
