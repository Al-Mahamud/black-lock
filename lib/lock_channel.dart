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
  static Future<void> lock({Duration delay = Duration.zero}) =>
      _channel.invokeMethod('lock', {'delayMs': delay.inMilliseconds});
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

  /// Goes back to the default: draw a V.
  static Future<void> resetUnlockShape() =>
      _channel.invokeMethod('resetUnlockShape');
}
