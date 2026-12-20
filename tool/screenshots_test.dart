// Renders real screenshots of the Flutter screen at phone size, with the real fonts.
// Run: flutter test tool/screenshots_test.dart --update-goldens   (PNGs land in tool/screenshots/)
import 'dart:io';

import 'package:black_lock/main.dart';
import 'package:black_lock/premium.dart';
import 'package:black_lock/premium_page.dart';
import 'package:black_lock/shape_pages.dart';
import 'package:black_lock/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFonts() async {
  final dir =
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> font(String f) async =>
      ByteData.sublistView(await File('$dir/$f').readAsBytes());
  await (FontLoader('Roboto')
        ..addFont(font('Roboto-Regular.ttf'))
        ..addFont(font('Roboto-Medium.ttf'))
        ..addFont(font('Roboto-Bold.ttf')))
      .load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(font('MaterialIcons-Regular.otf'))).load();
  // The app's own heading font, from its assets.
  await (FontLoader('Sora')..addFont(
        Future.value(
          ByteData.sublistView(File('assets/fonts/Sora.ttf').readAsBytesSync()),
        ),
      ))
      .load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('black_lock');
  var allowed = false;

  setUpAll(_loadFonts);
  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(
      1080,
      2160,
    ); // 2:1, the tallest Google Play accepts
    view.devicePixelRatio = 2.75;
    TestWidgetsFlutterBinding
        .instance
        .platformDispatcher
        .accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) async => switch (call.method) {
            'canDrawOverlays' => allowed,
            'canAddTile' => true,
            'checkShape' => 'ok',
            'shapesMatch' => true,
            'getQuota' => {
              'limitMs': 30 * 3600000,
              'remainingMs': 18 * 3600000 + 20 * 60000,
              'periodEndMs': DateTime(2027, 1, 18).millisecondsSinceEpoch,
            },
            _ => null,
          },
        );
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const BlackLockApp());
    await tester.pumpAndSettle();
  }

  testWidgets('1 permission needed', (tester) async {
    allowed = false;
    await open(tester);
    await expectLater(
      find.byType(BlackLockApp),
      matchesGoldenFile('screenshots/1-permission.png'),
    );
  });

  testWidgets('2 ready', (tester) async {
    allowed = true;
    await open(tester);
    await expectLater(
      find.byType(BlackLockApp),
      matchesGoldenFile('screenshots/2-ready.png'),
    );
  });

  testWidgets('3 counting down', (tester) async {
    allowed = true;
    await open(tester);
    await tester.tap(find.text('Lock in 5 seconds'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1300));
    await expectLater(
      find.byType(BlackLockApp),
      matchesGoldenFile('screenshots/3-delay.png'),
    );
  });

  // A Z, as the Android side saves it: centred on 0,0, longer side 1.
  const zShape = <double>[-0.5, -0.5, 0.5, -0.5, -0.5, 0.5, 0.5, 0.5];

  testWidgets('4 unlock shape', (tester) async {
    Premium.active.value = true;
    addTearDown(() => Premium.active.value = false);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: BL.theme(),
        home: const ShapePage(shape: zShape),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('screenshots/4-unlock-shape.png'),
    );
  });

  testWidgets('5 draw it again', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: BL.theme(),
        home: const DrawShapePage(),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> drawZ(Offset shift) async {
      final pad = tester.getRect(find.byKey(const Key('shape-pad')));
      final corners = [
        pad.topLeft + const Offset(70, 70),
        pad.topRight + const Offset(-70, 70),
        pad.bottomLeft + const Offset(70, -70),
        pad.bottomRight + const Offset(-70, -70),
      ];
      final g = await tester.startGesture(corners.first + shift);
      for (var s = 0; s < 3; s++) {
        for (var i = 1; i <= 12; i++) {
          await g.moveTo(
            Offset.lerp(corners[s], corners[s + 1], i / 12)! + shift,
          );
        }
      }
      await g.up();
      await tester.pumpAndSettle();
    }

    await drawZ(Offset.zero);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await drawZ(const Offset(14, 22));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('screenshots/5-draw-again.png'),
    );
  });

  testWidgets('6 premium', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: BL.theme(),
        home: const PremiumPage(),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('screenshots/6-premium.png'),
    );
  });
}
