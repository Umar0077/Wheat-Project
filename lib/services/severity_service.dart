import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

class SeverityThresholds {
  final double earlyMax, moderateMax;
  const SeverityThresholds({this.earlyMax = 25, this.moderateMax = 50})
    : assert(earlyMax > 0 && moderateMax > earlyMax && moderateMax < 100);
  String stage(double percent) => percent == 0
      ? 'Healthy'
      : percent <= earlyMax
      ? 'Early'
      : percent <= moderateMax
      ? 'Moderate'
      : 'Severe';
}

class SeverityResult {
  final double? percentage;
  final String? stage;
  final String? warning;
  final String? coverageNote;
  final Uint8List? overlay;
  final int leafPixels, infectedPixels;
  const SeverityResult({
    this.coverageNote,
    this.percentage,
    this.stage,
    this.warning,
    this.overlay,
    this.leafPixels = 0,
    this.infectedPixels = 0,
  });
}

/// Conservative color estimate for a single isolated leaf, not a diagnosis.
class SeverityService {
  static SeverityResult analyze(
    img.Image source,
    String disease, {
    SeverityThresholds thresholds = const SeverityThresholds(),
  }) {
    SeverityResult reject(String reason) => SeverityResult(warning: reason);
    if (disease == 'Loose_Smut') {
      return reject(
        'Loose smut affects spikes. Leaf-area severity is not applicable to this prediction.',
      );
    }
    if (source.width < 100 || source.height < 100) {
      return reject('Image is too small. Use a sharp close-up of one leaf.');
    }
    final im = img.copyResize(
      source,
      width: source.width >= source.height ? 384 : null,
      height: source.height > source.width ? 384 : null,
    );
    final w = im.width, h = im.height, n = w * h;
    final mask = Uint8List(n), lesions = Uint8List(n);
    var dark = 0, bright = 0;
    double edgeSum = 0, edgeSquared = 0;
    var edgeCount = 0;
    double gray(int x, int y) {
      final p = im.getPixel(x, y);
      return .299 * p.r + .587 * p.g + .114 * p.b;
    }

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = im.getPixel(x, y);
        final r = p.r / 255, g = p.g / 255, b = p.b / 255;
        final v = math.max(r, math.max(g, b)),
            low = math.min(r, math.min(g, b)),
            d = v - low;
        final s = v == 0 ? 0.0 : d / v;
        double hue = 0;
        if (d > 0) {
          hue = v == r
              ? 60 * ((g - b) / d % 6)
              : v == g
              ? 60 * ((b - r) / d + 2)
              : 60 * ((r - g) / d + 4);
        }
        if (hue < 0) hue += 360;
        if (v < .16) dark++;
        if (low > .96) bright++;
        final green = hue >= 65 && hue <= 165 && s > .22 && v > .18;
        final yellow = hue >= 35 && hue < 65 && s > .30 && v > .25;
        final brown = hue >= 10 && hue < 45 && s > .28 && v > .18 && v < .85;
        final tan =
            hue >= 25 && hue < 65 && s > .16 && s < .60 && v > .30 && v < .88;
        final suspect = switch (disease) {
          'Yellow_Rust' => yellow || brown,
          'Brown_Rust' => brown,
          'Septoria' => brown || tan,
          _ => yellow || brown || tan,
        };
        final i = y * w + x;
        if (green || yellow || brown || tan) mask[i] = 1;
        if (suspect) lesions[i] = 1;
        if (x > 0 && y > 0 && x < w - 1 && y < h - 1) {
          final e =
              4 * gray(x, y) -
              gray(x - 1, y) -
              gray(x + 1, y) -
              gray(x, y - 1) -
              gray(x, y + 1);
          edgeSum += e;
          edgeSquared += e * e;
          edgeCount++;
        }
      }
    }
    if (dark / n > .30 || bright / n > .45) {
      return reject(
        'Lighting is unsuitable. Retake in even daylight without deep shadows or glare.',
      );
    }
    final sharpness =
        edgeSquared / edgeCount - math.pow(edgeSum / edgeCount, 2);
    if (sharpness < 12) {
      return reject(
        'The photo appears blurry or lacks detail. Focus on one leaf and retake.',
      );
    }
    final seen = Uint8List(n);
    var largest = <int>[];
    var total = 0;
    for (var i = 0; i < n; i++) {
      if (mask[i] == 0 || seen[i] == 1) continue;
      final component = <int>[i];
      seen[i] = 1;
      for (var k = 0; k < component.length; k++) {
        final a = component[k], x = a % w, y = a ~/ w;
        for (final next in [
          if (x > 0) a - 1,
          if (x < w - 1) a + 1,
          if (y > 0) a - w,
          if (y < h - 1) a + w,
        ]) {
          if (mask[next] == 1 && seen[next] == 0) {
            seen[next] = 1;
            component.add(next);
          }
        }
      }
      total += component.length;
      if (component.length > largest.length) largest = component;
    }
    if (largest.length < n * .08 ||
        largest.length > n * .85 ||
        largest.length < total * .85) {
      return reject(
        'Cannot isolate one leaf reliably. Place a single leaf against a plain neutral background, with its edges visible.',
      );
    }
    var border = 0, infected = 0;
    var left = 0, right = 0, top = 0, bottom = 0;
    for (final i in largest) {
      final x = i % w, y = i ~/ w;
      if (x == 0) left++;
      if (x == w - 1) right++;
      if (y == 0) top++;
      if (y == h - 1) bottom++;
      if (x == 0 || y == 0 || x == w - 1 || y == h - 1) border++;
      if (lesions[i] == 1) infected++;
    }
    // A clearly isolated section on neutral paper can be measured, but its
    // percentage describes only the visible section, never the whole leaf.
    var neutralBackground = 0, background = 0;
    for (var i = 0; i < n; i++) {
      if (mask[i] != 0) continue;
      background++;
      final p = im.getPixel(i % w, i ~/ w);
      final high = math.max(p.r, math.max(p.g, p.b));
      final low = math.min(p.r, math.min(p.g, p.b));
      if (high > 80 && (high - low) / high < .25) neutralBackground++;
    }
    final oppositeEnds =
        (left > 0 &&
            right > 0 &&
            top == 0 &&
            bottom == 0 &&
            left < h * .60 &&
            right < h * .60) ||
        (top > 0 &&
            bottom > 0 &&
            left == 0 &&
            right == 0 &&
            top < w * .60 &&
            bottom < w * .60);
    final isolatedSection =
        oppositeEnds &&
        background > n * .25 &&
        neutralBackground / background > .90;
    if (border > (w + h) * .12 && !isolatedSection) {
      return reject(
        'The leaf or background fills the frame. Include the whole leaf against a neutral background.',
      );
    }
    final percent = infected / largest.length * 100;
    if (disease == 'Healthy' && infected > 0) {
      return reject(
        'The classifier suggests healthy, but discolored regions were found. Severity is withheld because the results disagree.',
      );
    }
    if (disease != 'Healthy' && infected == 0) {
      return reject(
        'No matching lesion colors could be isolated. Zero severity cannot be confirmed for this disease prediction.',
      );
    }
    final overlay = img.Image.from(im);
    final selected = Uint8List(n);
    for (final i in largest) {
      selected[i] = 1;
    }
    for (var i = 0; i < n; i++) {
      final p = im.getPixel(i % w, i ~/ w);
      if (selected[i] == 0) {
        overlay.setPixelRgb(i % w, i ~/ w, p.r * .35, p.g * .35, p.b * .35);
      } else if (lesions[i] == 1) {
        overlay.setPixelRgb(i % w, i ~/ w, 255, p.g * .25, 110);
      }
    }
    return SeverityResult(
      coverageNote: border > 0
          ? 'Estimate covers only the visible leaf section; it does not represent the entire leaf.'
          : null,
      percentage: percent,
      stage: thresholds.stage(percent),
      overlay: Uint8List.fromList(img.encodePng(overlay)),
      leafPixels: largest.length,
      infectedPixels: infected,
    );
  }
}
