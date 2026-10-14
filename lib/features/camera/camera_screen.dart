import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../core/device/photo.dart';
import '../../core/theme.dart';
import 'face_guide.dart';
import 'liveness.dart';

/// Selfi olish: FAQAT old kamera, galereyadan tanlash yo'q.
///
/// Kamera oqimida yuz jonli aniqlanadi: yuz ramka ichida va yetarli kattalikda bo'lsa ramka yashil bo'ladi
/// va tugma yoqiladi. ML Kit ishlamasa (qurilma muammosi) — rasmga olish baribir ruxsat etiladi,
/// yuz serverda tekshiriladi. Natija — siqilgan JPEG (`Navigator.pop`), bekor qilinsa `null`.
///
/// [challenge] berilsa (Keldim / Ketdim): avval server tanlagan harakat bajariladi (ko'z yumib ochish, bosh burish),
/// so'ng yuz yana to'g'ri qaraganda rasm **avtomatik** olinadi. 20 s ichida bajarilmasa — qayta urinish.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.title, this.hint, this.challenge});

  final String title;
  final String? hint;
  final LivenessAction? challenge;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  CameraController? _controller;
  // Harakat tekshiruvi uchun: ko'z ochiqligi (classification) va bosh burchagi (faqat accurate rejimda kafolatlangan).
  late final _detector = FaceDetector(
    options: FaceDetectorOptions(
      enableClassification: widget.challenge != null,
      performanceMode: widget.challenge != null ? FaceDetectorMode.accurate : FaceDetectorMode.fast,
    ),
  );
  late final LivenessTracker? _tracker = widget.challenge == null ? null : LivenessTracker(widget.challenge!);
  final _challengeClock = Stopwatch(); // monoton — telefon soatiga bog'liq emas
  bool _timedOut = false;
  static const _challengeTimeout = Duration(seconds: 20);
  Timer? _countdown; // teskari sanoq ekranini yangilab turish uchun
  double? _yaw; // bosh burilish burchagi (burish harakatida ko'rsatiladi)
  FaceGuide _guide = FaceGuide.searching;
  bool _detecting = false;
  bool _streaming = false;
  int _detectorErrors = 0;
  bool _busy = false;
  String? _fatal;
  String? _error;

  /// ML Kit bir necha marta ketma-ket xato bersa — jonli tekshiruvsiz davom etamiz.
  bool get _detectorBroken => _detectorErrors >= 5;

  /// Harakatli rejimda rasm avtomatik olinadi; qo'lda — faqat ML Kit ishlamay qolsa (zaxira yo'l).
  bool get _canCapture => !_busy && (_detectorBroken || (_tracker == null && _guide == FaceGuide.ready));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
    if (widget.challenge != null) {
      _countdown = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _challengeClock.isRunning && !_timedOut) {
          setState(() {});
          if (_challengeClock.elapsed > _challengeTimeout && _tracker!.step != LivenessStep.done) {
            setState(() => _timedOut = true);
          }
        }
      });
    }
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
      final rotated =
          input.metadata!.rotation == InputImageRotation.rotation90deg ||
          input.metadata!.rotation == InputImageRotation.rotation270deg;
      final size = rotated
          ? Size(image.height.toDouble(), image.width.toDouble())
          : Size(image.width.toDouble(), image.height.toDouble());
      final guide = evaluateFaces(faces.map((f) => f.boundingBox).toList(), size);
      _detectorErrors = 0;
      if (mounted && guide != _guide) setState(() => _guide = guide);
      if (_tracker != null && faces.length == 1) _trackChallenge(faces.single, guide);
    } on Object catch (e) {
      _detectorErrors++;
      if (mounted && _detectorBroken) {
        setState(() => _error = 'Yuzni jonli aniqlash ishlamadi: ${_describe(e)}');
      }
    } finally {
      _detecting = false;
    }
  }

  void _trackChallenge(Face face, FaceGuide guide) {
    final tracker = _tracker!;
    if (_timedOut || !mounted) return;
    // Taymer yuz birinchi marta ramkaga to'g'ri kirganda boshlanadi.
    if (!_challengeClock.isRunning && guide == FaceGuide.ready) _challengeClock.start();
    if (!_challengeClock.isRunning) return;

    final yaw = face.headEulerAngleY;
    if (yaw != null && (_yaw == null || (yaw - _yaw!).abs() >= 1)) setState(() => _yaw = yaw);
    final before = tracker.step;
    final step = tracker.update(
      leftEyeOpen: face.leftEyeOpenProbability,
      rightEyeOpen: face.rightEyeOpenProbability,
      yaw: face.headEulerAngleY,
    );
    if (step != before) setState(() {});
    if (step == LivenessStep.done && guide == FaceGuide.ready) {
      _capture(auto: true);
    } else if (step != LivenessStep.done && _challengeClock.elapsed > _challengeTimeout) {
      setState(() => _timedOut = true);
    }
  }

  void _restartChallenge() {
    _tracker?.reset();
    _challengeClock
      ..stop()
      ..reset();
    setState(() => _timedOut = false);
  }

  /// Harakatli rejimdagi ko'rsatma.
  String _challengeHint() {
    final tracker = _tracker!;
    if (_timedOut) return "Harakat bajarilmadi. Qayta urinib ko'ring.";
    if (!_challengeClock.isRunning) return _guide.message;
    return switch (tracker.step) {
      LivenessStep.waiting => tracker.action.instruction,
      LivenessStep.returnToCenter => "Endi kameraga to'g'ri qarang",
      LivenessStep.done => _guide == FaceGuide.ready ? 'Rasmga olinmoqda...' : "Kameraga to'g'ri qarang",
    };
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

  Future<void> _capture({bool auto = false}) async {
    final controller = _controller;
    if (controller == null || _busy || (!auto && !_canCapture)) return;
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
    _countdown?.cancel();
    super.dispose();
  }

  int get _secondsLeft {
    final left = _challengeTimeout - _challengeClock.elapsed;
    return left.isNegative ? 0 : (left.inMilliseconds / 1000).ceil();
  }

  /// Burish harakatida: "Burchak: +24° / Kerak: +20°" (foydalanuvchi o'z tomoni bo'yicha).
  String? get _angleText {
    final action = widget.challenge;
    final yaw = _yaw;
    if (yaw == null || action == null || action == LivenessAction.blink) return null;
    final toward = action == LivenessAction.turnLeft ? yaw * leftTurnSign : -yaw * leftTurnSign;
    return 'Burchak: ${toward >= 0 ? '+' : ''}${toward.round()}° / Kerak: +20°';
  }

  IconData? get _actionIcon => switch (widget.challenge) {
    LivenessAction.turnLeft => Icons.arrow_back,
    LivenessAction.turnRight => Icons.arrow_forward,
    LivenessAction.blink => Icons.visibility_outlined,
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = _guide == FaceGuide.ready;
    final frameColor = ready ? AppColors.cameraAccent : Colors.white.withValues(alpha: 0.7);
    final hint = _detectorBroken
        ? (widget.hint ?? 'Yuzingizni ramka ichiga joylab, rasmga oling')
        : _tracker != null
        ? _challengeHint()
        : (ready || widget.hint == null ? _guide.message : '${widget.hint}\n${_guide.message}');
    final challengeActive = _tracker != null && !_detectorBroken && _challengeClock.isRunning;
    final waitingAction = challengeActive && _tracker.step == LivenessStep.waiting && !_timedOut;
    return Scaffold(
      backgroundColor: AppColors.cameraBg,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: AppColors.cameraBg,
        foregroundColor: Colors.white,
        actions: [
          if (challengeActive && !_timedOut)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Chip(
                avatar: const Icon(Icons.timer_outlined, size: 18, color: Colors.white),
                label: Text('${_secondsLeft}s'),
                labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                backgroundColor: Colors.white12,
                side: BorderSide.none,
              ),
            ),
        ],
      ),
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
                // Ramka atrofi xiralashtirilgan (dizayndagi to'q ko'k qatlam).
                const IgnorePointer(child: ColoredBox(color: Color(0x660B1A2A))),
                _FaceFrame(color: frameColor, thick: ready),
                Positioned(
                  left: 16,
                  right: 16,
                  top: 16,
                  child: Column(
                    children: [
                      _InstructionPill(
                        text: hint,
                        icon: waitingAction ? _actionIcon : null,
                        color: _timedOut
                            ? Colors.orange.shade800
                            : (waitingAction || ready ? const Color(0xFF1E9E5A) : const Color(0xCC0B1A2A)),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: _tracker != null ? 110 : 140,
                  child: Column(
                    children: [
                      if (ready && !_timedOut)
                        const _SmallPill(icon: Icons.check_circle_outline, text: "Holat to'g'ri", color: Color(0xFF1E9E5A)),
                      if (waitingAction && _angleText != null) ...[
                        const SizedBox(height: 8),
                        _SmallPill(icon: Icons.circle, text: _angleText!, color: Colors.white12, iconSize: 10),
                      ],
                    ],
                  ),
                ),
                if (_error != null)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 180,
                    child: _InstructionPill(text: _error!, color: Colors.red.shade800),
                  ),
                if (_tracker != null && !_detectorBroken)
                  // Harakatli rejim: rasm avtomatik olinadi; vaqt tugasa — qayta urinish.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 40,
                    child: Center(
                      child: _busy
                          ? const CircularProgressIndicator(color: Colors.white)
                          : _timedOut
                          ? FilledButton.icon(
                              onPressed: _restartChallenge,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Qayta urinish'),
                              style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
                            )
                          : const SizedBox.shrink(),
                    ),
                  )
                else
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
                            minimumSize: const Size(80, 80),
                            backgroundColor: const Color(0xFF1E9E5A),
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
                shape: OvalBorder(
                  side: BorderSide(color: color, width: thick ? 6 : 3),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InstructionPill extends StatelessWidget {
  const _InstructionPill({required this.text, required this.color, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, color: Colors.white), const SizedBox(width: 8)],
            Flexible(
              child: Text(
                text,
                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallPill extends StatelessWidget {
  const _SmallPill({required this.icon, required this.text, required this.color, this.iconSize = 16});

  final IconData icon;
  final String text;
  final Color color;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: iconSize, color: Colors.white),
            const SizedBox(width: 6),
            Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
