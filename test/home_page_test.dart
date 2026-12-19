import 'package:black_lock/main.dart';
import 'package:black_lock/premium.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('black_lock');
  late bool allowed;
  late String lockResult;
  late Map<String, Object>? quota;
  late List<MethodCall> calls;

  setUp(() {
    final binding = TestWidgetsFlutterBinding.instance;
    final view = binding.platformDispatcher.views.first;
    view.physicalSize = const Size(1080, 2400); // a typical phone
    view.devicePixelRatio = 2.75;
    binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    allowed = false;
    lockResult = 'ok';
    quota = null;
    Premium.active.value = false;
    calls = [];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return switch (call.method) {
        'canDrawOverlays' => allowed,
        'canAddTile' => true,
        'addTile' => 'added',
        'getUnlockShape' => null,
        'lock' => lockResult,
        'getQuota' => quota,
        'takeOpenPremium' => false,
        _ => null,
      };
    });
  });

  List<String> methods() => calls.map((c) => c.method).toList();

  testWidgets('asks for setup and does not lock until allowed', (tester) async {
    await tester.pumpWidget(const BlackLockApp());
    await tester.pumpAndSettle();

    expect(find.text('Setup needed'), findsOneWidget);
    expect(find.text('Lock in 5 seconds'), findsNothing);
    expect(find.text('Add Quick Settings tile'), findsNothing);

    await tester.tap(find.text('Lock now'));
    await tester.pump();
    expect(methods(), isNot(contains('lock')));

    await tester.tap(find.text('Open settings'));
    expect(calls.last.method, 'openOverlaySettings');
  });

  testWidgets('tapping the orb locks straight away', (tester) async {
    allowed = true;
    await tester.pumpWidget(const BlackLockApp());
    await tester.pumpAndSettle();

    expect(find.text('Open settings'), findsNothing);
    expect(find.text('Ready'), findsOneWidget);

    await tester.tap(find.text('Lock now'));
    expect(calls.last.method, 'lock');
    expect(calls.last.arguments, {'delayMs': 0});
  });

  testWidgets('counts down after "Lock in 5 seconds" and can cancel', (
    tester,
  ) async {
    allowed = true;
    await tester.pumpWidget(const BlackLockApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lock in 5 seconds'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    expect(calls.last.arguments, {'delayMs': 5000});
    expect(find.text('4'), findsOneWidget);
    expect(find.text('Open your video or music app now'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'unlock');
    expect(find.text('Lock in 5 seconds'), findsOneWidget);
  });

  testWidgets('countdown ends by itself after 5 seconds', (tester) async {
    allowed = true;
    await tester.pumpWidget(const BlackLockApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lock in 5 seconds'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('Lock now'), findsOneWidget);
  });

  testWidgets('adds the Quick Settings tile', (tester) async {
    allowed = true;
    await tester.pumpWidget(const BlackLockApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Quick Settings tile'));
    await tester.pumpAndSettle();
    expect(find.text('Tile added to Quick Settings'), findsOneWidget);
  });

  testWidgets('free users see their hours left', (tester) async {
    allowed = true;
    await tester.pumpWidget(const BlackLockApp());
    await tester.pumpAndSettle();
    expect(find.text('30 h left'), findsOneWidget);
    expect(find.text('Free: 30 h every 30 days'), findsOneWidget);

    quota = {
      'limitMs': 30 * 3600000,
      'remainingMs': 12 * 3600000 + 20 * 60000,
      'periodEndMs': DateTime(2027, 1, 18).millisecondsSinceEpoch,
    };
    await tester.pumpWidget(const BlackLockApp(key: ValueKey(2)));
    await tester.pumpAndSettle();
    expect(find.text('12 h 20 min left'), findsOneWidget);
    expect(find.text('Free · renews 18 Jan'), findsOneWidget);
  });

  testWidgets('Premium users see no free-time row', (tester) async {
    allowed = true;
    Premium.active.value = true;
    await tester.pumpWidget(const BlackLockApp());
    await tester.pumpAndSettle();
    expect(find.text('Go Premium'), findsNothing);
  });

  testWidgets('with no time left, Lock opens Premium instead', (tester) async {
    allowed = true;
    lockResult = 'no_time';
    quota = {
      'limitMs': 30 * 3600000,
      'remainingMs': 0,
      'periodEndMs': DateTime(2027, 1, 18).millisecondsSinceEpoch,
    };
    await tester.pumpWidget(const BlackLockApp());
    await tester.pumpAndSettle();
    expect(find.text('No free time left'), findsOneWidget);

    await tester.tap(find.text('Lock in 5 seconds'));
    await tester.pumpAndSettle();
    expect(find.text('Black Lock Premium'), findsOneWidget);
    expect(
      find.text(
        'Your 30 free hours are used up. They come back on 18 Jan. '
        'Premium has no limit.',
      ),
      findsOneWidget,
    );
    expect(find.text('Open your video or music app now'), findsNothing);
  });
}
