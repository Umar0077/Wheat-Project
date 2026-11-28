import 'dart:io';
import 'package:flutter/foundation.dart';
import 'severity_service.dart';

import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

/// Offline neural inference and independent color-based severity estimate.
class ScanResult {
  /// Module 1: wheat-image validation.
  final SeverityResult? severity;
  final bool isWheat;
  final double wheatProbability;

  /// Module 1: disease detection (null when the image was rejected).
  final String? disease;
  final double? confidence;
  final List<MapEntry<String, double>> ranking;

  const ScanResult({
    this.severity,
    required this.isWheat,
    required this.wheatProbability,
    this.disease,
    this.confidence,
    this.ranking = const [],
  });
}

class ClassifierService {
  ClassifierService._();
  static final ClassifierService instance = ClassifierService._();

  static const int _size = 224;
  static const double blockerThreshold = 0.5; // sigmoid output, 1 = Wheat
  static const double lowConfidence = 0.60;

  static const _blockerAsset =
      'assets/models/wheat_blocker_mobilenetv2_float16.tflite';
  static const _diseaseAsset =
      'assets/models/wheat_disease_float16_VALID.tflite';
  static const _labelsAsset = 'assets/models/labels.txt';

  Interpreter? _blocker;
  Interpreter? _disease;
  IsolateInterpreter? _blockerWorker, _diseaseWorker;
  List<String> _labels = const [];

  Future<void>? _loading;
  Future<void> load() => _loading ??= _load().catchError((Object e) {
    _loading = null;
    throw e;
  });

  Future<void> _load() async {
    if (_blockerWorker != null && _diseaseWorker != null) return;
    _blocker = await Interpreter.fromAsset(_blockerAsset);
    _disease = await Interpreter.fromAsset(_diseaseAsset);
    for (final model in [_blocker!, _disease!]) {
      if (!listEquals(model.getInputTensor(0).shape, [1, 224, 224, 3]) ||
          model.getInputTensor(0).type != TensorType.float32) {
        throw Exception('Unsupported model input.');
      }
    }
    final raw = await rootBundle.loadString(_labelsAsset);
    _labels = raw
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (!listEquals(_blocker!.getOutputTensor(0).shape, [1, 1]) ||
        !listEquals(_disease!.getOutputTensor(0).shape, [1, _labels.length]) ||
        _labels.length != 5) {
      throw Exception('Model output does not match the label file.');
    }
    _blockerWorker = await IsolateInterpreter.create(
      address: _blocker!.address,
    );
    _diseaseWorker = await IsolateInterpreter.create(
      address: _disease!.address,
    );
  }

  /// Validates wheat, classifies disease, then estimates leaf severity.
  Future<ScanResult> analyze(File file) async {
    await load();

    if (await file.length() > 25 * 1024 * 1024) {
      throw Exception(
        'This image is too large. Choose a photo smaller than 25 MB.',
      );
    }
    var image = await compute(_decodeImage, await file.readAsBytes());
    if (image == null) {
      throw Exception('Could not read this image. Try another photo.');
    }

    final resized = img.copyResize(
      image,
      width: _size,
      height: _size,
      interpolation: img.Interpolation.average,
    );

    // ---- Module 1: wheat validation (model expects RGB in 0..1) ----
    final blockerOut = [List<double>.filled(1, 0.0)];
    await _blockerWorker!.run(_toTensor(resized, 1 / 255.0), blockerOut);
    final wheatProb = blockerOut[0][0];

    if (!wheatProb.isFinite || wheatProb < 0 || wheatProb > 1) {
      throw Exception('Invalid wheat validation output.');
    }
    if (wheatProb < blockerThreshold) {
      return ScanResult(isWheat: false, wheatProbability: wheatProb);
    }

    // ---- Disease classification in Module 1 (model expects RGB in 0..255) ----
    final diseaseOut = [List<double>.filled(_labels.length, 0.0)];
    await _diseaseWorker!.run(_toTensor(resized, 1.0), diseaseOut);
    final probs = diseaseOut[0];
    if (probs.any((v) => !v.isFinite || v < 0 || v > 1) ||
        (probs.reduce((a, b) => a + b) - 1).abs() > .02) {
      throw Exception(
        'The model returned invalid probabilities. Please try again.',
      );
    }

    final ranking = List.generate(
      _labels.length,
      (i) => MapEntry(_labels[i], probs[i]),
    )..sort((a, b) => b.value.compareTo(a.value));

    return ScanResult(
      isWheat: true,
      wheatProbability: wheatProb,
      disease: ranking.first.key,
      confidence: ranking.first.value,
      ranking: ranking,
      severity: ranking.first.value < lowConfidence
          ? const SeverityResult(
              warning:
                  'Prediction is uncertain. Retake the photo before estimating severity.',
            )
          : await compute(_estimateSeverity, (image, ranking.first.key)),
    );
  }

  List<List<List<List<double>>>> _toTensor(img.Image image, double scale) {
    return [
      List.generate(
        _size,
        (y) => List.generate(_size, (x) {
          final px = image.getPixel(x, y);
          return [px.r * scale, px.g * scale, px.b * scale];
        }),
      ),
    ];
  }

  static String prettyName(String label) => label.replaceAll('_', ' ');
}

SeverityResult _estimateSeverity((img.Image, String) request) =>
    SeverityService.analyze(request.$1, request.$2);

img.Image? _decodeImage(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  return decoded == null ? null : img.bakeOrientation(decoded);
}
