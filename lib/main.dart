import 'dart:async';

import 'package:flutter/material.dart';

import 'ads.dart';
import 'analytics.dart';
import 'lock_channel.dart';
import 'lock_orb.dart';
import 'premium.dart';
import 'premium_page.dart';
import 'shape_pages.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BlackLockApp());
  unawaited(_start());
}

Future<void> _start() async {
  await Analytics.init();
  await Premium.init(); // the saved answer; Google Play is asked in the background
  // No ads (and no ad consent form) for Premium users.
  if (!Premium.active.value) Ads.init();
}

class BlackLockApp extends StatelessWidget {
  const BlackLockApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Black Lock',
      debugShowCheckedModeBanner: false,
      theme: BL.theme(),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const _delay = Duration(seconds: 5);

  bool? _allowed; // null while checking
  bool _canAddTile = false;
  List<double>?
  _shape; // null: the default V (also for free users with a shape saved)
  FreeTime? _freeTime;

  /// Drains from 1 to 0 during "Lock in 5 seconds". Kept running even with
  /// reduced motion, because the seconds are information, not decoration.
  late final AnimationController _countdown = AnimationController(
    vsync: this,
    duration: _delay,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Premium.active.addListener(_refresh);
    _countdown.addStatusListener((status) {
      if (status == AnimationStatus.dismissed) {
        setState(() => _countdown.value = 1);
      }
    });
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Premium.active.removeListener(_refresh);
    _countdown.dispose();
    super.dispose();
  }

  // Coming back from the "Display over other apps" settings page.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final allowed = await LockChannel.canDrawOverlays();
    final canAddTile = await LockChannel.canAddTile();
    final shape = await LockChannel.getUnlockShape();
    final freeTime = await LockChannel.getQuota();
    final openPremium = await LockChannel.takeOpenPremium();
    if (!mounted) return;
    setState(() {
      _allowed = allowed;
      _canAddTile = canAddTile;
      _shape = Premium.active.value ? shape : null;
      _freeTime = freeTime;
    });
    if (openPremium) _openPremium(PremiumReason.noTime);
  }

  Future<void> _openPremium([PremiumReason reason = PremiumReason.home]) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PremiumPage(reason: reason, renews: _freeTime?.periodEnd),
      ),
    );
    _refresh();
  }

  /// Locks now or after [delay]. False when a free user has no time left
  /// (the Premium screen opens instead).
  Future<bool> _lock({Duration delay = Duration.zero}) async {
    if (await LockChannel.lock(delay: delay) == 'ok') return true;
    if (mounted) await _openPremium(PremiumReason.noTime);
    return false;
  }

  bool get _counting => _countdown.isAnimating;

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1B2130),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  Future<void> _lockLater() async {
    if (!await _lock(delay: _delay)) return;
    _countdown.reverse(from: 1); // the AnimatedBuilder redraws the orb
  }

  Future<void> _cancel() async {
    await LockChannel.unlock();
    setState(() {
      _countdown.stop();
      _countdown.value = 1;
    });
  }

  Future<void> _openShape() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => ShapePage(shape: _shape)));
    _refresh();
  }

  Future<void> _addTile() async {
    final result = await LockChannel.addTile();
    _toast(switch (result) {
      'added' => 'Tile added to Quick Settings',
      'already' => 'The tile is already in Quick Settings',
      'declined' => 'Tile not added',
      _ => 'Could not add the tile. Add it by editing Quick Settings.',
    });
  }

  @override
  Widget build(BuildContext context) {
    final allowed = _allowed;
    return Scaffold(
      bottomNavigationBar: const HomeBanner(),
      body: SafeArea(
        child: allowed == null
            ? const SizedBox.shrink()
            : LayoutBuilder(
                builder: (context, box) => AnimatedBuilder(
                  animation: _countdown,
                  builder: (context, _) => _content(allowed, box),
                ),
              ),
      ),
    );
  }

  /// One screen: top bar, the orb centred, the unlock hint and tile button at the bottom.
  /// Scrolls only when the phone is too short (or the text too large) to fit it.
  Widget _content(bool allowed, BoxConstraints box) {
    const pad = EdgeInsets.fromLTRB(24, 12, 24, 28);
    final mode = !allowed
        ? OrbMode.setup
        : _counting
        ? OrbMode.countdown
        : OrbMode.ready;
    return SingleChildScrollView(
      padding: pad,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: (box.maxHeight - pad.vertical).clamp(0, double.infinity),
        ),
        child: IntrinsicHeight(
          child: Column(
            children: [
              _TopBar(ready: allowed),
              const Spacer(),
              const SizedBox(height: 32),
              LockOrb(mode: mode, countdown: _countdown, onTap: _lock),
              const SizedBox(height: 22),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, ?current],
                ),
                child: KeyedSubtree(
                  key: ValueKey(mode),
                  child: switch (mode) {
                    OrbMode.setup => _SetupPrompt(
                      onOpen: LockChannel.openOverlaySettings,
                    ),
                    OrbMode.ready => _DelayLink(
                      seconds: _delay.inSeconds,
                      onPressed: _lockLater,
                    ),
                    OrbMode.countdown => _CountdownHint(onCancel: _cancel),
                  },
                ),
              ),
              const Spacer(),
              const SizedBox(height: 32),
              _Footer(
                freeTime: Premium.active.value ? null : _freeTime,
                onOpenPremium: _openPremium,
                shape: _shape,
                onOpenShape: _openShape,
                showTile: allowed,
                canAddTile: _canAddTile,
                onAddTile: _addTile,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.ready});

  final bool ready;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          const BrandGlyph(size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Black Lock',
              style: BL.display(17, FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: ready ? BL.good : BL.amber,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            ready ? 'Ready' : 'Setup needed',
            style: const TextStyle(fontSize: 13, color: BL.muted),
          ),
        ],
      ),
    );
  }
}

/// Under the orb before the overlay permission is granted.
class _SetupPrompt extends StatelessWidget {
  const _SetupPrompt({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          width: 280,
          child: Text(
            'Allow Black Lock to display over other apps to get started.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: BL.muted, height: 1.45),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(onPressed: onOpen, child: const Text('Open settings')),
      ],
    );
  }
}

/// Under the orb when ready: the delayed lock, for locking over a video.
class _DelayLink extends StatelessWidget {
  const _DelayLink({required this.seconds, required this.onPressed});

  final int seconds;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.timer_outlined, size: 19),
          label: Text('Lock in $seconds seconds'),
        ),
        const SizedBox(height: 2),
        const Text(
          'Time to switch to your video or music',
          style: TextStyle(fontSize: 12.5, color: BL.muted),
        ),
      ],
    );
  }
}

/// Under the orb while counting down.
class _CountdownHint extends StatelessWidget {
  const _CountdownHint({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 30,
          child: Center(
            child: Text(
              'Open your video or music app now',
              textAlign: TextAlign.center,
              style: BL.display(15, FontWeight.w500),
            ),
          ),
        ),
        TextButton(onPressed: onCancel, child: const Text('Cancel')),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.freeTime,
    required this.onOpenPremium,
    required this.shape,
    required this.onOpenShape,
    required this.showTile,
    required this.canAddTile,
    required this.onAddTile,
  });

  final FreeTime? freeTime; // null for Premium users
  final VoidCallback onOpenPremium;
  final List<double>? shape;
  final VoidCallback onOpenShape;
  final bool showTile;
  final bool canAddTile;
  final VoidCallback onAddTile;

  @override
  Widget build(BuildContext context) {
    const hint = TextStyle(fontSize: 12.5, color: BL.muted, height: 1.5);
    return Column(
      children: [
        if (freeTime case final time?) ...[
          _FreeTimeRow(time: time, onTap: onOpenPremium),
          const SizedBox(height: 10),
        ],
        _ShapeRow(shape: shape, onTap: onOpenShape),
        const SizedBox(height: 12),
        const SizedBox(
          width: 290,
          child: Text(
            'To unlock: draw your shape, press power, '
            'or tap Unlock in the notification.',
            textAlign: TextAlign.center,
            style: hint,
          ),
        ),
        ValueListenableBuilder(
          valueListenable: Ads.privacyOptions,
          builder: (context, show, _) => show
              ? const TextButton(
                  onPressed: Ads.showPrivacyOptions,
                  child: Text('Privacy settings'),
                )
              : const SizedBox.shrink(),
        ),
        if (showTile) ...[
          const SizedBox(height: 14),
          if (canAddTile)
            OutlinedButton.icon(
              onPressed: onAddTile,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Quick Settings tile'),
            )
          else
            const SizedBox(
              width: 290,
              child: Text(
                'Tip: add the Black Lock tile in Quick Settings '
                '(tap the pencil) to lock from any app.',
                textAlign: TextAlign.center,
                style: hint,
              ),
            ),
        ],
      ],
    );
  }
}

/// "Unlock shape" row: a small picture of the current shape; opens [ShapePage].
class _ShapeRow extends StatelessWidget {
  const _ShapeRow({required this.shape, required this.onTap});

  final List<double>? shape;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Row(
    onTap: onTap,
    leading: ShapePreview(
      points: shape ?? defaultV,
      strokeWidth: 2.4,
      showEnds: false,
    ),
    title: 'Unlock shape',
    subtitle: shape == null ? 'V (default)' : 'Your own shape',
    action: 'View',
  );
}

/// Free users: how much black-screen time is left, and the way to Premium.
class _FreeTimeRow extends StatelessWidget {
  const _FreeTimeRow({required this.time, required this.onTap});

  final FreeTime time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final left = time.remaining;
    final low = left < const Duration(hours: 1);
    final end = time.periodEnd;
    return _Row(
      onTap: onTap,
      leading: Icon(
        Icons.hourglass_bottom_rounded,
        size: 22,
        color: low ? BL.amber : BL.accentHi,
      ),
      title: left == Duration.zero
          ? 'No free time left'
          : '${hoursMinutes(left)} left',
      titleColor: low ? BL.amber : null,
      subtitle: end == null
          ? 'Free: ${time.limit.inHours} h every 30 days'
          : 'Free · renews ${shortDate(end)}',
      action: 'Go Premium',
    );
  }
}

/// A tappable row with a hairline border: a 44px picture, two lines of text, an action.
class _Row extends StatelessWidget {
  const _Row({
    required this.onTap,
    required this.leading,
    required this.title,
    this.titleColor,
    required this.subtitle,
    required this.action,
  });

  final VoidCallback onTap;
  final Widget leading;
  final String title;
  final Color? titleColor;
  final String subtitle;
  final String action;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: BL.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1420),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: leading,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 12.5, color: BL.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                action,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: BL.accentHi,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
