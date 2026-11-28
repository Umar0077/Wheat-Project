import 'dart:io';
import 'dart:convert';
import 'package:wheatguard/services/severity_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:wheatguard/screens/signup_screen.dart';
import 'package:wheatguard/screens/home_screen.dart';
import 'package:wheatguard/theme.dart';
import 'package:wheatguard/main.dart';
import 'package:wheatguard/services/auth_service.dart';
import 'package:wheatguard/services/classifier_service.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Future<void> screenshot(String name, WidgetTester tester) async {
    await tester.pumpAndSettle();
    final bytes = await binding.takeScreenshot(name);
    await File(
      '/data/user/0/com.wheatguard.wheatguard/files/$name.png',
    ).writeAsBytes(bytes);
  }

  testWidgets('Offline account lifecycle, navigation and native inference', (
    tester,
  ) async {
    final auth = AuthService.instance;
    await auth.signOut();
    await tester.pumpWidget(const WheatGuardApp());
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();
    await screenshot('login', tester);
    await tester.ensureVisible(find.text('Sign Up'));
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    expect(find.byType(SignUpScreen), findsOneWidget);
    await screenshot('registration', tester);
    await tester.ensureVisible(find.text('Log In'));
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Try demo account'));
    await tester.tap(find.text('Try demo account'));
    await tester.pumpAndSettle();
    expect(find.text('Camera'), findsOneWidget);
    await screenshot('home', tester);
    expect(auth.currentUser!.email, 'demo@wheatguard.com');
    expect((await auth.restoreSession())!.email, 'demo@wheatguard.com');
    await expectLater(
      auth.signIn(email: 'demo@wheatguard.com', password: 'wrong'),
      throwsA(isA<AuthException>()),
    );
    await tester.tap(find.byTooltip('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(await auth.restoreSession(), isNull);
    await tester.ensureVisible(find.text('Sign Up'));
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    final formEmail = 'ui${DateTime.now().microsecondsSinceEpoch}@example.com';
    await tester.enterText(find.byType(TextFormField).at(0), 'UI Farmer');
    await tester.enterText(find.byType(TextFormField).at(1), formEmail);
    await tester.enterText(find.byType(TextFormField).at(2), 'Test@123');
    await tester.enterText(find.byType(TextFormField).at(3), 'Wrong');
    await tester.ensureVisible(find.text('Sign Up'));
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(3), 'Test@123');
    await tester.ensureVisible(find.text('Sign Up'));
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    expect(find.text('Camera'), findsOneWidget);
    expect(auth.currentUser!.email, formEmail);
    await tester.tap(find.byTooltip('Log out'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), formEmail);
    await tester.enterText(find.byType(TextFormField).at(1), 'wrong');
    await tester.ensureVisible(find.text('Log In'));
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    expect(find.text('Incorrect email or password.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), 'Test@123');
    await tester.tap(find.byIcon(Icons.visibility_off));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.visibility), findsOneWidget);
    await tester.ensureVisible(find.text('Log In'));
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    expect(find.text('Camera'), findsOneWidget);
    await tester.tap(find.byTooltip('Log out'));
    await tester.pumpAndSettle();
    final email = 'test${DateTime.now().microsecondsSinceEpoch}@example.com';
    await auth.signUp(name: 'Test Farmer', email: email, password: 'Test@123');
    await auth.signOut();
    await auth.signIn(email: email, password: 'Test@123');
    expect(auth.currentUser!.email, email);
    await expectLater(
      auth.signUp(name: 'Duplicate', email: email, password: 'Test@123'),
      throwsA(isA<AuthException>()),
    );
    await auth.signOut();
    final file = File('${Directory.systemTemp.path}/invalid.jpg');
    await file.writeAsString('not an image');
    await expectLater(
      ClassifierService.instance.analyze(file),
      throwsException,
    );
    final im = img.Image(width: 224, height: 224);
    img.fill(im, color: img.ColorRgb8(180, 180, 180));
    await file.writeAsBytes(img.encodeJpg(im));
    final first = await ClassifierService.instance.analyze(file);
    final second = await ClassifierService.instance.analyze(file);
    expect(first.wheatProbability, inInclusiveRange(0, 1));
    expect(second.wheatProbability, closeTo(first.wheatProbability, 1e-6));
    debugPrint(
      'NATIVE_INFERENCE uniform image wheat=${first.wheatProbability} accepted=${first.isWheat} disease=${first.disease} confidence=${first.confidence}',
    );
    await file.delete();
    final samples = Directory(
      '/data/user/0/com.wheatguard.wheatguard/files/samples',
    );
    expect(
      samples.existsSync(),
      isTrue,
      reason: 'Install fixtures with tools/device_fixtures.py first',
    );
    final rawModel = await Interpreter.fromAsset(
      'assets/models/wheat_disease_float16_VALID.tflite',
    );
    final records = <Map<String, dynamic>>[];
    for (final sample in samples.listSync().whereType<File>()) {
      final result = await ClassifierService.instance.analyze(sample);
      expect(result.wheatProbability, inInclusiveRange(0, 1));
      if (result.isWheat) {
        expect(result.ranking.length, 5);
        expect(result.confidence, result.ranking.first.value);
        final decoded = img.bakeOrientation(
          img.decodeImage(await sample.readAsBytes())!,
        );
        final resized = img.copyResize(
          decoded,
          width: 224,
          height: 224,
          interpolation: img.Interpolation.average,
        );
        final input = [
          List.generate(
            224,
            (y) => List.generate(224, (x) {
              final p = resized.getPixel(x, y);
              return [p.r.toDouble(), p.g.toDouble(), p.b.toDouble()];
            }),
          ),
        ];
        final output = [List<double>.filled(5, 0)];
        rawModel.run(input, output);
        expect(
          result.confidence,
          closeTo(output[0].reduce((a, b) => a > b ? a : b), 1e-6),
        );
      }
      final severity = result.severity;
      if (sample.path.endsWith('WFD_leaf_rust_44.jpg')) {
        expect(result.isWheat, isTrue);
        expect(severity?.percentage, isNotNull);
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(),
            home: Scaffold(
              appBar: AppBar(title: const Text('WheatGuard')),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ScanResultView(result: result),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await screenshot('severity', tester);
      }
      if (severity?.percentage != null) {
        expect(
          severity!.percentage,
          severity.infectedPixels / severity.leafPixels * 100,
        );
        expect(
          severity.stage,
          const SeverityThresholds().stage(severity.percentage!),
        );
        expect(img.decodePng(severity.overlay!), isNotNull);
        await File(
          '/data/user/0/com.wheatguard.wheatguard/files/overlay_${sample.uri.pathSegments.last}',
        ).writeAsBytes(severity.overlay!);
      }
      records.add({
        'file': sample.uri.pathSegments.last,
        'wheat': result.wheatProbability,
        'disease': result.disease,
        'confidence': result.confidence,
        'severity': severity?.percentage,
        'leafPixels': severity?.leafPixels,
        'infectedPixels': severity?.infectedPixels,
        'warning': severity?.warning,
      });
      debugPrint(
        'REAL_SAMPLE ${sample.uri.pathSegments.last}: wheat=${result.wheatProbability}, disease=${result.disease}, confidence=${result.confidence}, severity=${result.severity?.percentage}, warning=${result.severity?.warning}',
      );
    }
    await File(
      '/data/user/0/com.wheatguard.wheatguard/files/results.json',
    ).writeAsString(jsonEncode(records));
    debugPrint('RESULTS_JSON ${jsonEncode(records)}');
    rawModel.close();
    await auth.signIn(email: 'demo@wheatguard.com', password: 'Demo@123');
  });
}
