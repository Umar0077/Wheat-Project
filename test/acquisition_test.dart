import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wheatguard/screens/home_screen.dart';
import 'package:wheatguard/theme.dart';

void main() {
  const channel = MethodChannel('plugins.flutter.io/image_picker');
  testWidgets(
    'Picker cancellation and permission failure leave usable controls',
    (tester) async {
      var deny = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'retrieveLostData') return null;
            if (deny) throw PlatformException(code: 'camera_access_denied');
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await tester.pumpWidget(
        MaterialApp(theme: buildTheme(), home: const HomeScreen()),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Gallery'));
      await tester.tap(find.text('Gallery'));
      await tester.pumpAndSettle();
      expect(find.text('No image selected'), findsOneWidget);
      deny = true;
      await tester.tap(find.text('Camera'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Could not access the camera or gallery'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Camera'))
            .onPressed,
        isNotNull,
      );
    },
  );
  for (final size in [const Size(320, 640), const Size(640, 320)]) {
    testWidgets('Home at $size with large text has no overflow', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
