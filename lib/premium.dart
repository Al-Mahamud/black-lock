import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'analytics.dart';
import 'lock_channel.dart';

/// Black Lock Premium: a one-time Google Play purchase ("managed product", not a subscription).
/// Unlimited black-screen time, your own unlock shape, no ads.
///
/// Google Play is the source of truth. The answer is also saved on the Android side, so the
/// cover and the Quick Settings tile know it offline and with the app closed.
class Premium {
  /// The product ID in the Play Console (Monetize → Products → In-app products).
  static const productId = 'black_lock_premium';

  /// Whether this user has Premium. False in widget tests unless a test sets it.
  static final active = ValueNotifier<bool>(false);

  /// The product as Google Play describes it (with the local price), once loaded.
  static final product = ValueNotifier<ProductDetails?>(null);

  /// A purchase is in progress (the Google Play sheet is open).
  static final busy = ValueNotifier<bool>(false);

  /// Short messages for the user: payment pending, failed, restored, …
  static final messages = StreamController<String>.broadcast();

  static bool _started = false;
  static StreamSubscription<List<PurchaseDetails>>? _sub;

  /// Reads the saved answer now, then asks Google Play in the background.
  static Future<void> init() async {
    if (_started) return;
    _started = true;
    await _set(await LockChannel.isPremium(), save: false);
    unawaited(_connect());
  }

  static Future<void> _connect() async {
    try {
      final iap = InAppPurchase.instance;
      // No Play Store (some emulators, other stores): keep the saved answer.
      if (!await iap.isAvailable()) return;
      _sub ??= iap.purchaseStream.listen(
        _onPurchases,
        onError: (Object _) => busy.value = false,
      );
      final response = await iap.queryProductDetails({productId});
      product.value = response.productDetails
          .where((p) => p.id == productId)
          .firstOrNull;
      await recheck();
    } catch (_) {
      // Billing trouble must never stop the app; the saved answer stands.
    }
  }

  /// Asks Google Play what this account owns. A refund turns Premium off here.
  /// Returns null if Google Play couldn't be reached.
  static Future<bool?> recheck() async {
    final android = InAppPurchase.instance
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final response = await android.queryPastPurchases();
    if (response.error != null) return null;
    var owned = false;
    for (final p in response.pastPurchases) {
      if (p.productID != productId) continue;
      if (p.status == PurchaseStatus.purchased ||
          p.status == PurchaseStatus.restored) {
        owned = true;
        // Google refunds purchases that aren't acknowledged within 3 days.
        if (p.pendingCompletePurchase) {
          await InAppPurchase.instance.completePurchase(p);
        }
      }
    }
    if (owned || !_debugFake) await _set(owned);
    return owned;
  }

  /// Opens Google Play's purchase sheet. The answer arrives on the purchase stream.
  static Future<void> buy() async {
    final details = product.value;
    if (details == null) {
      if (kDebugMode) {
        // No product (not on Play yet, or an emulator): pretend, so the app can be tried out.
        // The screen then shows "You have Premium", so no extra message.
        _debugFake = true;
        await _set(true);
      } else {
        messages.add(
          'Premium isn\'t available right now. Check your connection and that '
          'Google Play is signed in.',
        );
      }
      return;
    }
    busy.value = true;
    try {
      await InAppPurchase.instance.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: details),
      );
    } catch (_) {
      busy.value = false;
      messages.add('Could not open Google Play. Try again.');
    }
  }

  /// "Restore purchase": for a new phone or after reinstalling.
  static Future<void> restore() async {
    try {
      switch (await recheck()) {
        case true:
          Analytics.log(
            'premium_restored',
          ); // the screen shows "You have Premium"
        case false:
          messages.add('No Premium purchase found on this Google account.');
        case null:
          messages.add('Could not reach Google Play. Try again.');
      }
    } catch (_) {
      messages.add('Could not reach Google Play. Try again.');
    }
  }

  static bool _debugFake = false;

  static Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (p.productID != productId) continue;
      switch (p.status) {
        case PurchaseStatus.pending:
          messages.add(
            'Payment pending. Premium turns on when the payment goes through.',
          );
        case PurchaseStatus.purchased:
          await _set(true);
          Analytics.log('premium_bought');
        case PurchaseStatus.restored:
          await _set(true);
        case PurchaseStatus.error:
          // "Already owned" ends up here too: check what the account really has.
          final owned = await recheck().catchError((_) => null);
          if (owned != true) messages.add('The purchase didn\'t go through.');
        case PurchaseStatus.canceled:
          break;
      }
      if (p.status != PurchaseStatus.pending) busy.value = false;
      if (p.pendingCompletePurchase && p.status != PurchaseStatus.pending) {
        await InAppPurchase.instance.completePurchase(p);
      }
    }
  }

  static Future<void> _set(bool value, {bool save = true}) async {
    active.value = value;
    if (save) await LockChannel.setPremium(value);
    Analytics.setUserProperty('premium', value ? 'yes' : 'no');
  }
}
