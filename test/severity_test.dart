import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:wheatguard/services/severity_service.dart';

void main() {
  test('Provisional stage boundaries and configuration', () {
    const t = SeverityThresholds();
    expect(<double>[0, .1, 25, 25.1, 50, 50.1, 100].map(t.stage), [
      'Healthy',
      'Early',
      'Early',
      'Moderate',
      'Moderate',
      'Severe',
      'Severe',
    ]);
    expect(
      const SeverityThresholds(earlyMax: 10, moderateMax: 40).stage(15),
      'Moderate',
    );
  });
  img.Image leaf(int infectedColumns) {
    final im = img.Image(width: 200, height: 200);
    img.fill(im, color: img.ColorRgb8(180, 180, 180));
    for (var y = 20; y < 180; y++) {
      for (var x = 60; x < 140; x++) {
        final texture = (x + y) % 3 * 8;
        im.setPixelRgb(
          x,
          y,
          x < 60 + infectedColumns ? 160 + texture : 40 + texture,
          x < 60 + infectedColumns ? 95 + texture : 150 + texture,
          35,
        );
      }
    }
    return im;
  }

  for (final columns in [8, 32, 56]) {
    test('Pixel ratio and overlay for $columns infected columns', () {
      final r = SeverityService.analyze(leaf(columns), 'Brown_Rust');
      expect(r.warning, isNull);
      expect(r.percentage, closeTo(columns / 80 * 100, 2));
      expect(r.overlay, isNotNull);
      expect(r.percentage, r.infectedPixels / r.leafPixels * 100);
    });
  }
  test('Healthy requires no detected discoloration', () {
    expect(SeverityService.analyze(leaf(0), 'Healthy').percentage, 0);
    expect(SeverityService.analyze(leaf(8), 'Healthy').percentage, isNull);
  });
  test('Dark, tiny, uniform and spike inputs withhold severity', () {
    expect(
      SeverityService.analyze(
        img.Image(width: 200, height: 200),
        'Brown_Rust',
      ).percentage,
      isNull,
    );
    expect(
      SeverityService.analyze(
        img.Image(width: 20, height: 20),
        'Healthy',
      ).warning,
      isNotNull,
    );
    expect(SeverityService.analyze(leaf(8), 'Loose_Smut').percentage, isNull);
    final uniform = img.Image(width: 200, height: 200);
    img.fill(uniform, color: img.ColorRgb8(40, 150, 35));
    expect(SeverityService.analyze(uniform, 'Healthy').percentage, isNull);
  });
}
