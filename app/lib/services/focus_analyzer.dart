import 'dart:io' show Platform;
import 'dart:ui' show Size;
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'focus_tracker.dart';

/// يشغّل الكاميرا الأمامية ويحلل الإطارات على الجهاز فقط.
/// لا يوجد CameraPreview في التطبيق (لا تُعرض الصورة للطالب)،
/// ولا تُحفظ الإطارات ولا تُرسل لأي مكان: يُستخرج منها تصنيف واحد كل ثانية ثم تُهمل.
class FocusAnalyzer {
  CameraController? _ctrl;
  final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(enableClassification: true, performanceMode: FaceDetectorMode.fast),
  );
  bool _busy = false;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  void Function(FocusKind kind)? onSample;

  static const _orient = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  Future<bool> start() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) return false;
      final cam = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => cams.first);
      _ctrl = CameraController(
        cam,
        ResolutionPreset.low,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      await _ctrl!.initialize();
      await _ctrl!.startImageStream(_onImage);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> stop() async {
    try {
      if (_ctrl?.value.isStreamingImages == true) await _ctrl!.stopImageStream();
    } catch (_) {}
    try {
      await _ctrl?.dispose();
    } catch (_) {}
    _ctrl = null;
  }

  Future<void> dispose() async {
    await stop();
    await _detector.close();
  }

  Future<void> _onImage(CameraImage img) async {
    final now = DateTime.now();
    if (_busy || now.difference(_last) < const Duration(seconds: 1)) return;
    _busy = true;
    _last = now;
    try {
      final input = _toInput(img);
      if (input == null) return;
      final faces = await _detector.processImage(input);
      onSample?.call(_classify(faces));
    } catch (_) {
      // نتجاهل أي إطار فاشل
    } finally {
      _busy = false;
    }
  }

  FocusKind _classify(List<Face> faces) {
    if (faces.isEmpty) return FocusKind.absent;
    final sorted = [...faces]..sort((a, b) =>
        (b.boundingBox.width * b.boundingBox.height).compareTo(a.boundingBox.width * a.boundingBox.height));
    final f = sorted.first;
    final yaw = f.headEulerAngleY ?? 0; // يمين/يسار
    final pitch = f.headEulerAngleX ?? 0; // سالب = ينظر للأسفل (طبيعي أثناء القراءة والكتابة)
    if (yaw.abs() > 35 || pitch > 25 || pitch < -40) return FocusKind.away;
    final l = f.leftEyeOpenProbability, r = f.rightEyeOpenProbability;
    if (l != null && r != null && l < 0.25 && r < 0.25) return FocusKind.eyesClosed;
    return FocusKind.focused;
  }

  InputImage? _toInput(CameraImage image) {
    final ctrl = _ctrl;
    if (ctrl == null) return null;
    final cam = ctrl.description;
    final sensor = cam.sensorOrientation;
    InputImageRotation? rotation;
    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(sensor);
    } else if (Platform.isAndroid) {
      var comp = _orient[ctrl.value.deviceOrientation];
      if (comp == null) return null;
      comp = cam.lensDirection == CameraLensDirection.front ? (sensor + comp) % 360 : (sensor - comp + 360) % 360;
      rotation = InputImageRotationValue.fromRawValue(comp);
    }
    if (rotation == null) return null;
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null ||
        (Platform.isAndroid && format != InputImageFormat.nv21) ||
        (Platform.isIOS && format != InputImageFormat.bgra8888)) {
      return null;
    }
    if (image.planes.length != 1) return null;
    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }
}
