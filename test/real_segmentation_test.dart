import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:wheatguard/services/severity_service.dart';

void main() {
  test('Real-photo segmentation smoke test and overlay export', () {
    final records = [];
    Directory('artifacts/overlays').createSync(recursive: true);
    for (final f
        in Directory('artifacts/samples').listSync().whereType<File>().where(
          (f) =>
              !f.path.contains('.overlay.') &&
              (f.path.endsWith('.jpg') || f.path.endsWith('.png')),
        )) {
      final im = img.decodeImage(f.readAsBytesSync())!;
      final label = f.path.contains('Healthy')
          ? 'Healthy'
          : f.path.contains('Septoria')
          ? 'Septoria'
          : f.path.contains('Yellow')
          ? 'Yellow_Rust'
          : 'Brown_Rust';
      final r = SeverityService.analyze(im, label);
      if (f.path.endsWith('WFD_leaf_rust_44.jpg')) {
        expect(r.percentage, inExclusiveRange(0, 100));
        expect(r.coverageNote, isNotNull);
        expect(r.stage, 'Moderate');
      }
      if (f.path.endsWith('BrownRust1018.png')) expect(r.percentage, isNull);
      if (r.percentage != null) {
        expect(r.percentage, r.infectedPixels / r.leafPixels * 100);
        File(
          'artifacts/overlays/${f.uri.pathSegments.last}.overlay.png',
        ).writeAsBytesSync(r.overlay!);
      }
      records.add({
        'file': f.uri.pathSegments.last,
        'label': label,
        'percentage': r.percentage,
        'leafPixels': r.leafPixels,
        'infectedPixels': r.infectedPixels,
        'warning': r.warning,
      });
    }
    File(
      'artifacts/segmentation_results.json',
    ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(records));
  });
}
