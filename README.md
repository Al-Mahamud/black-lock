# Black Lock

<img src="docs/logo-512.png" width="96" alt="Black Lock logo">

Android app (Flutter UI + native Kotlin lock) that turns the screen pure black and ignores
touches, while whatever is underneath (video, music, navigation) keeps running.
To unlock, draw your **unlock shape** with one finger: a **V** by default, or any one-stroke shape you set in the app.

Website: https://al-mahamud.github.io/black-lock/ · [Privacy Policy](https://al-mahamud.github.io/black-lock/privacy.html) · Google Play listing texts and graphics: [`docs/store/`](docs/store/listing.md)

## Screenshots

<table>
  <tr>
    <td align="center"><img src="tool/screenshots/2-ready.png" width="200" alt="Home screen: Lock now button, Lock in 5 seconds link, free hours left with Go Premium, unlock shape row and Add Quick Settings tile button"></td>
    <td align="center"><img src="tool/screenshots/3-delay.png" width="200" alt="5-second countdown before locking"></td>
    <td align="center"><img src="tool/screenshots/1-permission.png" width="200" alt="One-time overlay permission setup"></td>
  </tr>
  <tr>
    <td align="center">Ready to lock</td>
    <td align="center">5 s countdown</td>
    <td align="center">One-time setup</td>
  </tr>
  <tr>
    <td align="center"><img src="tool/screenshots/4-unlock-shape.png" width="200" alt="Your unlock shape page showing a saved Z, with Redraw, Reset to V and Done"></td>
    <td align="center"><img src="tool/screenshots/5-draw-again.png" width="200" alt="Step 2 of 2: drawing the Z again, with a Matches badge and Save button"></td>
    <td align="center"><img src="tool/screenshots/6-premium.png" width="200" alt="Premium screen: unlimited time, your own unlock shape, no ads, with Get Premium and Restore purchase"></td>
  </tr>
  <tr>
    <td align="center">Your unlock shape</td>
    <td align="center">Setting a new shape</td>
    <td align="center">Premium</td>
  </tr>
</table>

## Usage: black out while a video plays (e.g. YouTube)

First time only: open Black Lock and tap **Open settings** to turn on "Display over other apps".

**Option 1 — Quick Settings tile (easiest)**

1. In Black Lock, tap **Add Quick Settings tile** at the bottom (or drag the "Black Lock" tile into Quick Settings yourself).
2. Start your video in YouTube.
3. Pull down the notification shade and tap the **Black Lock** tile. The shade closes and the screen goes black over the video.

**Option 2 — 5-second countdown**

1. Open Black Lock and tap **Lock in 5 seconds**.
2. Within 5 seconds, switch to YouTube (Recents button or swipe between apps).
3. When the countdown ends, the screen goes black over YouTube. The countdown runs in a background service, so it keeps going after you leave Black Lock.

> Don't use the big **Lock now** button for this: it locks immediately with Black Lock itself on screen, so YouTube would be in the background, where it usually pauses.

**While locked:** the video and sound keep playing, touches are ignored, the screen stays on, and the volume buttons still work.

**To unlock:**

- **Draw your unlock shape** on the screen with one finger. Until you set your own, that's a **V**: down to a point, then back up on the other side (either direction, within 1.5 s).
- Tap **Unlock** on the Black Lock notification, or tap the tile again.
- Press **Power**. This turns the screen off and ends the lock, and YouTube will usually pause because the screen is off.

## Free and Premium

| | Free | Premium (one-time purchase) |
| --- | --- | --- |
| Black-screen time | 30 hours every 30 days | Unlimited |
| Unlock shape | V | V or your own shape |
| Ads | One banner on the home screen | None |

- The 30 days start with the first lock. Once they are over, the next lock starts a fresh 30 hours.
- Only time with the screen actually black counts, not the countdown.
- A lock that is already on is never cut short: the limit only stops starting a new one. Lock, the countdown and the Quick Settings tile then open the Premium screen.
- The home screen shows the hours left and when they come back.
- Premium is bought through Google Play, and **Restore purchase** brings it back on a new phone. If a purchase is refunded, Premium turns off at the next app start. A saved shape stays saved, but the V is used until Premium is back.

## Set your own unlock shape (Premium)

1. On the home screen, tap **Unlock shape** to see your current shape.
2. Tap **Draw your own** (or **Redraw**) and draw the shape you want with one finger, in one stroke. Tap **Next**.
3. Draw it again to confirm. When it says **Matches**, tap **Save**.

On the black screen, draw it the same way: **size and position don't matter, but the direction does** (a ring marks where it starts). You get 4 s. Taps, tiny scribbles and short straight lines can't be saved, because they are too easy to trigger by accident.

**Reset to V** goes back to the default. Forgot your shape? Press **Power** or tap **Unlock** in the notification: those always work.

## How it works

| Part | File |
| --- | --- |
| Flutter home screen (lock orb, setup prompt, 5 s countdown with Cancel, Unlock shape row, unlock hint, Add tile button) | `lib/main.dart` |
| Unlock shape pages (view the shape; draw it, then draw it again to confirm) | `lib/shape_pages.dart` |
| Calls to the Android side (method channel `black_lock`) | `lib/lock_channel.dart` |
| Lock orb (thin ring, draining countdown ring) and the logo glyph drawn as vectors | `lib/lock_orb.dart` |
| Colours (pure black, one blue accent), Sora heading font, button styles | `lib/theme.dart`, `assets/fonts/` (SIL OFL) |
| Method channel `black_lock` (lock, tile, unlock shape: check, compare, save, reset) | `android/app/src/main/kotlin/com/blacklock/black_lock/MainActivity.kt` |
| Black cover (overlay window) held by a foreground service | `LockService.kt`, `BlackOverlayView.kt` |
| Default unlock rule: a V (one finger, ≤ 1.5 s, two slanted, fairly straight arms on opposite sides of the lowest point, each rising ≥ max(70dp, 15% of short side)) | `VGestureDetector.kt` |
| Own unlock shape: stroke resampled to 64 points, centred and scaled (longer side 1), compared point by point in drawing order; matches at an average distance ≤ 0.2. One finger, ≤ 4 s, ≥ 60dp. Saving needs ≥ 100dp, ≥ 250dp of path, and not a straight line | `UnlockShape.kt`, `UnlockGesture.kt` (`ShapeUnlockDetector`), `ShapeStore.kt` (saved in SharedPreferences) |
| Quick Settings tile (+ invisible starter activity) | `LockTileService.kt`, `StartLockActivity.kt` |
| Free time (30 h per 30 days) and the saved Premium flag | `Quota.kt` |
| Premium purchase (Google Play Billing: buy, acknowledge, restore, refund check) and its screen | `lib/premium.dart`, `lib/premium_page.dart` |
| Home banner and ad consent; Analytics | `lib/ads.dart`, `lib/analytics.dart`, `Analytics.kt` |

Other ways out: power button (screen off ends the lock), the notification's Unlock button,
or tapping the tile again. Touches in the first 0.6 s after locking are ignored.

Limits: Home and the notification shade can't be blocked by a normal app; Back is swallowed.

## Ads, analytics and Premium

- **Ads (AdMob):** one banner at the bottom of the home screen. There are never ads on the black cover and no full-screen ads. Users in the EU, UK and similar regions get Google's consent form first, and a **Privacy settings** link on the home screen to change their choice.
- **Analytics (Firebase):** counts how the app is used. These events are logged:

  | Event | When | Parameters |
  | --- | --- | --- |
  | `lock` | The cover goes up | `source`: `button`, `delayed` or `tile` |
  | `unlock` | The cover comes down | `method`: `v_shape`, `custom_shape`, `power`, `notification`, `tile` or `app`; `locked_seconds` |
  | `lock_cancelled` | A delayed lock is cancelled before it starts | `source` |
  | `shape_saved` / `shape_reset` | The unlock shape is changed | none |
  | `quota_used_up` | A free user with no hours left tries to lock | `source` |
  | `premium_viewed` | The Premium screen opens | `source`: `home`, `noTime` or `shape` |
  | `premium_bought` / `premium_restored` | Premium is bought or restored | none |

  The user property `premium` (`yes` / `no`) splits every report by free and Premium users.

  Analytics doesn't collect the advertising ID and isn't used for ad personalisation.

**Setup:**

1. **Firebase:** in the Firebase console, open the project, then **Project settings → Your apps → Android app** with package `com.blacklock.black_lock`. Download `google-services.json` into `android/app/`. It is git-ignored. Without it the app still builds, with Analytics off.
2. **AdMob IDs:** the **App ID** is `manifestPlaceholders["admobAppId"]` in `android/app/build.gradle.kts`, and the **banner ad unit ID** is `_realBanner` in `lib/ads.dart`. Only release builds use the real banner. Debug and profile builds always show Google's test ads.
3. **Consent form:** in AdMob, open **Privacy & messaging** and publish a GDPR message for the app.
4. **Premium product:** in the Play Console, open **Monetize with Play → Products → One-time products** and create the product `black_lock_premium` with a price. Purchases only work in a build installed from Google Play (Internal testing is enough), with your account added as a **license tester**. In debug builds, when the product can't be loaded, **Get Premium** turns Premium on for free, so the app can be tried out.

## Build and test

```bash
export PATH="$HOME/development/flutter/bin:$PATH" JAVA_HOME=$HOME/.jdks/jdk-17 ANDROID_HOME=$HOME/Android/Sdk
flutter test                                    # Flutter screen
(cd android && ./gradlew :app:testDebugUnitTest) # V rule and shape matching
flutter build apk --release --split-per-abi      # build/app/outputs/flutter-apk/
FLUTTER_ROOT=$HOME/development/flutter flutter test tool/screenshots_test.dart --update-goldens  # real screenshots → tool/screenshots/
```

## Logo

A padlock with a blue **V** drawn on it, ending in a fingertip ("draw a V to unlock"). Source: `docs/logo.svg` (512 px PNG beside it).
On Android: `res/drawable/ic_launcher_{background,foreground,monochrome}.xml` (adaptive + Android 13 themed icon)
and `ic_lock.xml` (status bar, notification, tile). Brand blue `#3D7BFF` also seeds the Flutter theme.
