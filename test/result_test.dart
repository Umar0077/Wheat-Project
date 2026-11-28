import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wheatguard/screens/home_screen.dart';
import 'package:wheatguard/services/classifier_service.dart';
import 'package:wheatguard/services/severity_service.dart';
import 'package:wheatguard/theme.dart';

void main() {
  testWidgets(
    'Uncertain prediction retains model score and withholds severity',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: ScanResultView(
                result: ScanResult(
                  isWheat: true,
                  wheatProbability: .9,
                  disease: 'Brown_Rust',
                  confidence: .42,
                  ranking: [MapEntry('Brown_Rust', .42)],
                  severity: SeverityResult(warning: 'Prediction is uncertain.'),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Uncertain prediction: Brown Rust'), findsOneWidget);
      expect(find.text('Confidence: 42.0%'), findsOneWidget);
      expect(find.text('Severity unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Rejected image never displays disease or severity', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ScanResultView(
            result: ScanResult(isWheat: false, wheatProbability: .1),
          ),
        ),
      ),
    );
    expect(find.text('Not a wheat image'), findsOneWidget);
    expect(find.text('Leaf severity estimate'), findsNothing);
  });
}
