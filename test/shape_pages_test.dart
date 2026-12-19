import 'package:black_lock/main.dart';
import 'package:black_lock/premium.dart';
import 'package:black_lock/shape_pages.dart';
import 'package:black_lock/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('black_lock');
  const savedShape = <double>[-0.5, -0.5, 0.5, -0.5, -0.5, 0.5, 0.5, 0.5];

  late List<MethodCall> calls;
  late List<double>? storedShape;
  late String checkResult;
  late bool matchResult;

  setUp(() {
    final binding = TestWidgetsFlutterBinding.instance;
    final view = binding.platformDispatcher.views.first;
    view.physicalSize = const Size(1080, 2400);
    view.devicePixelRatio = 2.75;
    binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    calls = [];
    Premium.active.value =
        true; // custom shapes are Premium; free users are tested at the end
    storedShape = null;
    checkResult = 'ok';
    matchResult = true;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return switch (call.method) {
        'canDrawOverlays' => true,
        'canAddTile' => true,
        'getUnlockShape' => storedShape,
        'checkShape' => checkResult,
        'shapesMatch' => matchResult,
        'saveUnlockShape' => storedShape = savedShape,
        'resetUnlockShape' => storedShape = null,
        'setPremium' => null,
        _ => null,
      };
    });
  });

  List<String> methods() => calls.map((c) => c.method).toList();

  Widget app(Widget home) => MaterialApp(theme: BL.theme(), home: home);

  /// Draws a Z on the pad with one finger.
  Future<void> drawZ(WidgetTester tester) async {
    final pad = tester.getRect(find.byKey(const Key('shape-pad')));
    final gesture = await tester.startGesture(
      pad.topLeft + const Offset(60, 60),
    );
    for (final to in [
      pad.topRight + const Offset(-60, 60),
      pad.bottomLeft + const Offset(60, -60),
      pad.bottomRight + const Offset(-60, -60),
    ]) {
      await gesture.moveTo(to);
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('home shows the default V and opens the shape page', (
    tester,
  ) async {
    await tester.pumpWidget(const BlackLockApp());
    await tester.pumpAndSettle();

    expect(find.text('Unlock shape'), findsOneWidget);
    expect(find.text('V (default)'), findsOneWidget);

    await tester.tap(find.text('Unlock shape'));
    await tester.pumpAndSettle();
    expect(find.text('Your unlock shape'), findsOneWidget);
    expect(find.text('Draw your own'), findsOneWidget);
    final reset = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Reset to V'),
    );
    expect(reset.onPressed, isNull);
  });

  testWidgets('home shows a saved shape', (tester) async {
    storedShape = savedShape;
    await tester.pumpWidget(const BlackLockApp());
    await tester.pumpAndSettle();
    expect(find.text('Your own shape'), findsOneWidget);
  });

  testWidgets('draw, confirm and save a new shape', (tester) async {
    await tester.pumpWidget(app(const ShapePage(shape: null)));
    await tester.tap(find.text('Draw your own'));
    await tester.pumpAndSettle();

    expect(find.text('Draw your unlock shape'), findsOneWidget);
    FilledButton next() =>
        tester.widget(find.widgetWithText(FilledButton, 'Next'));
    expect(next().onPressed, isNull);

    await drawZ(tester);
    expect(methods(), contains('checkShape'));
    expect(next().onPressed, isNotNull);
    final firstStroke = calls.last.arguments['points'] as List;
    expect(firstStroke.length, greaterThan(4));

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Draw it again'), findsOneWidget);
    expect(find.text('Matches'), findsNothing);

    await drawZ(tester);
    expect(calls.last.method, 'shapesMatch');
    expect(calls.last.arguments['a'], firstStroke);
    expect(find.text('Matches'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'saveUnlockShape');
    expect(calls.last.arguments['points'], firstStroke);

    // Back on the shape page, now showing the saved shape.
    expect(find.text('Your unlock shape'), findsOneWidget);
    expect(find.text('Redraw'), findsOneWidget);
  });

  testWidgets('a shape that is too small is refused', (tester) async {
    checkResult = 'too_small';
    await tester.pumpWidget(app(const DrawShapePage()));
    await drawZ(tester);

    expect(find.text('Too small. Draw it bigger.'), findsOneWidget);
    final next = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Next'),
    );
    expect(next.onPressed, isNull);
  });

  testWidgets('a second drawing that does not match cannot be saved', (
    tester,
  ) async {
    matchResult = false;
    await tester.pumpWidget(app(const DrawShapePage()));
    await drawZ(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await drawZ(tester);

    expect(
      find.text('Didn\'t match. Try again, or start over.'),
      findsOneWidget,
    );
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Save'),
    );
    expect(save.onPressed, isNull);

    await tester.tap(find.text('Start over'));
    await tester.pumpAndSettle();
    expect(find.text('Draw your unlock shape'), findsOneWidget);
    expect(methods(), isNot(contains('saveUnlockShape')));
  });

  testWidgets('reset goes back to the V', (tester) async {
    storedShape = savedShape;
    await tester.pumpWidget(app(const ShapePage(shape: savedShape)));
    expect(find.text('Redraw'), findsOneWidget);

    await tester.tap(find.text('Reset to V'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'resetUnlockShape');
    expect(find.text('Draw your own'), findsOneWidget);
  });

  testWidgets('free users see the V even with a shape saved', (tester) async {
    Premium.active.value = false;
    storedShape = savedShape;
    await tester.pumpWidget(const BlackLockApp());
    await tester.pumpAndSettle();
    expect(find.text('V (default)'), findsOneWidget);
  });

  testWidgets('a free user drawing their own shape goes to Premium first', (
    tester,
  ) async {
    Premium.active.value = false;
    await tester.pumpWidget(app(const ShapePage(shape: null)));
    await tester.tap(find.text('Draw your own'));
    await tester.pumpAndSettle();
    expect(find.text('Black Lock Premium'), findsOneWidget);
    expect(
      find.text('Your own unlock shape comes with Premium.'),
      findsOneWidget,
    );

    // Debug builds pretend to buy, since there is no Google Play here.
    await tester.ensureVisible(find.text('Get Premium'));
    await tester.tap(find.text('Get Premium'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'setPremium');
    expect(find.text('You have Premium. Thank you!'), findsOneWidget);

    await tester.ensureVisible(find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Draw your unlock shape'), findsOneWidget);
  });
}
