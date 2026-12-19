import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';

/// Firebase Analytics for the Flutter screens. Lock and unlock events are logged on the
/// Android side (Analytics.kt), where the black cover lives.
///
/// Without android/app/google-services.json Firebase can't start, and every call here
/// does nothing, so the app still builds and runs.
class Analytics {
  static FirebaseAnalytics? _fa;

  static Future<void> init() async {
    try {
      await Firebase.initializeApp();
      _fa = FirebaseAnalytics.instance;
    } catch (_) {
      _fa = null;
    }
  }

  static void setUserProperty(String name, String value) {
    _fa?.setUserProperty(name: name, value: value).catchError((_) {});
  }

  static void log(String event, [Map<String, Object>? params]) {
    _fa?.logEvent(name: event, parameters: params).catchError((_) {});
  }
}
