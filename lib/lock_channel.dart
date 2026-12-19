import 'package:flutter/services.dart';

/// Talks to the Android side (android/app/src/main/kotlin/.../MainActivity.kt),
/// which owns the black cover, its service, the Quick Settings tile and the unlock shape.
///
/// Strokes travel as flat lists of logical pixels (dp): x0, y0, x1, y1, …
class LockChannel {
  static const _channel = MethodChannel('black_lock');

  static Future<bool> canDrawOverlays() async =>
      await _channel.invokeMethod<bool>('canDrawOverlays') ?? false;
  static Future<void> openOverlaySettings() =>
      _channel.invokeMethod('openOverlaySettings');

  /// 'ok', or 'no_time' when a free user has used up their hours (nothing happens then).
  static Future<String> lock({Duration delay = Duration.zero}) async =>
      await _channel.invokeMethod<String>('lock', {
        'delayMs': delay.inMilliseconds,
      }) ??
      'ok';
  static Future<void> unlock() => _channel.invokeMethod('unlock');
  static Future<bool> canAddTile() async =>
      await _channel.invokeMethod<bool>('canAddTile') ?? false;
  static Future<String> addTile() async =>
      await _channel.invokeMethod<String>('addTile') ?? 'error';

  /// The saved unlock shape (centred on 0,0, longer side 1), or null for the default V.
  static Future<List<double>?> getUnlockShape() =>
      _channel.invokeListMethod<double>('getUnlockShape');

  /// 'ok', or why the stroke can't be an unlock shape: 'too_small', 'too_short' or 'too_straight'.
  static Future<String> checkShape(List<double> points) async =>
      await _channel.invokeMethod<String>('checkShape', {'points': points}) ??
      'too_small';

  /// Whether two strokes are the same shape, drawn in the same direction.
  static Future<bool> shapesMatch(List<double> a, List<double> b) async =>
      await _channel.invokeMethod<bool>('shapesMatch', {'a': a, 'b': b}) ??
      false;

  /// Saves the stroke as the unlock shape and returns it as stored.
  static Future<List<double>?> saveUnlockShape(List<double> points) =>
      _channel.invokeListMethod<double>('saveUnlockShape', {'points': points});

  /// Free users' black-screen time (see Quota.kt).
  static Future<FreeTime> getQuota() async {
    final m = await _channel.invokeMapMethod<String, Object?>('getQuota');
    return FreeTime(
      limit: Duration(
        milliseconds: (m?['limitMs'] as num?)?.toInt() ?? 108000000,
      ),
      remaining: Duration(
        milliseconds: (m?['remainingMs'] as num?)?.toInt() ?? 108000000,
      ),
      periodEnd: switch ((m?['periodEndMs'] as num?)?.toInt()) {
        null || 0 => null,
        final ms => DateTime.fromMillisecondsSinceEpoch(ms),
      },
    );
  }

  /// The Premium flag as last saved (works offline). Google Play is the real source: see premium.dart.
  static Future<bool> isPremium() async =>
      await _channel.invokeMethod<bool>('isPremium') ?? false;
  static Future<void> setPremium(bool premium) =>
      _channel.invokeMethod('setPremium', {'premium': premium});

  /// True once after the Quick Settings tile found the free time used up.
  static Future<bool> takeOpenPremium() async =>
      await _channel.invokeMethod<bool>('takeOpenPremium') ?? false;

  /// Goes back to the default: draw a V.
  static Future<void> resetUnlockShape() =>
      _channel.invokeMethod('resetUnlockShape');
}

/// A free user's black-screen time in the current 30-day period.
class FreeTime {
  const FreeTime({
    required this.limit,
    required this.remaining,
    required this.periodEnd,
  });

  final Duration limit;
  final Duration remaining;

  /// When the hours come back; null before the first lock.
  final DateTime? periodEnd;
}
