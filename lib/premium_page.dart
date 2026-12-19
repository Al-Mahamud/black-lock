import 'dart:async';

import 'package:flutter/material.dart';

import 'analytics.dart';
import 'premium.dart';
import 'shape_pages.dart';
import 'theme.dart';

/// Why the Premium screen was opened; changes the note at the top and is logged.
enum PremiumReason { home, noTime, shape }

/// What Premium gives, the price, Buy and Restore.
class PremiumPage extends StatefulWidget {
  const PremiumPage({super.key, this.reason = PremiumReason.home, this.renews});

  final PremiumReason reason;

  /// When a free user's hours come back (for [PremiumReason.noTime]).
  final DateTime? renews;

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  StreamSubscription<String>? _messages;

  @override
  void initState() {
    super.initState();
    Analytics.log('premium_viewed', {'source': widget.reason.name});
    _messages = Premium.messages.stream.listen(_toast);
  }

  @override
  void dispose() {
    _messages?.cancel();
    super.dispose();
  }

  void _toast(String text) {
    if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    const pad = EdgeInsets.fromLTRB(12, 8, 24, 28);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: pad,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (box.maxHeight - pad.vertical).clamp(
                  0,
                  double.infinity,
                ),
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const BackTopBar(title: 'Premium'),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 12),
                        child: _body(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    final note = switch (widget.reason) {
      PremiumReason.noTime =>
        'Your 30 free hours are used up.'
            '${widget.renews == null ? '' : ' They come back on ${shortDate(widget.renews!)}.'}'
            ' Premium has no limit.',
      PremiumReason.shape => 'Your own unlock shape comes with Premium.',
      PremiumReason.home => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text('Black Lock Premium', style: BL.display(26, FontWeight.w600)),
        const SizedBox(height: 8),
        const Text(
          'Pay once. Keep it forever.',
          style: TextStyle(fontSize: 14, height: 1.45, color: BL.muted),
        ),
        if (note != null) ...[const SizedBox(height: 18), _Note(text: note)],
        const SizedBox(height: 26),
        const _Feature(
          icon: Icons.all_inclusive_rounded,
          title: 'Unlimited black-screen time',
          free: 'Free: 30 hours every 30 days',
        ),
        const _Feature(
          icon: Icons.gesture_rounded,
          title: 'Your own unlock shape',
          free: 'Free: draw a V',
        ),
        const _Feature(
          icon: Icons.block_rounded,
          title: 'No ads',
          free: 'Free: a small banner on the home screen',
        ),
        const Spacer(),
        const SizedBox(height: 24),
        ValueListenableBuilder(
          valueListenable: Premium.active,
          builder: (context, active, _) =>
              active ? const _Owned() : const _BuyButtons(),
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: BoxDecoration(
      color: BL.amber.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: BL.amber.withValues(alpha: 0.35)),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 13.5, height: 1.45, color: BL.ink),
    ),
  );
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.title, required this.free});

  final IconData icon;
  final String title;
  final String free;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFF0F1420),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 22, color: BL.accentHi),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                free,
                style: const TextStyle(fontSize: 12.5, color: BL.muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _BuyButtons extends StatelessWidget {
  const _BuyButtons();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ListenableBuilder(
        listenable: Listenable.merge([Premium.product, Premium.busy]),
        builder: (context, _) {
          final price = Premium.product.value?.price;
          return FilledButton(
            onPressed: Premium.busy.value ? null : Premium.buy,
            child: Premium.busy.value
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(price == null ? 'Get Premium' : 'Get Premium · $price'),
          );
        },
      ),
      const SizedBox(height: 6),
      const TextButton(
        onPressed: Premium.restore,
        child: Text('Restore purchase'),
      ),
      const SizedBox(height: 4),
      const Text(
        'One-time payment through Google Play. Not a subscription.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: BL.muted),
      ),
    ],
  );
}

class _Owned extends StatelessWidget {
  const _Owned();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        decoration: BoxDecoration(
          color: BL.good.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: BL.good.withValues(alpha: 0.4)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_rounded, size: 20, color: BL.good),
            SizedBox(width: 10),
            Flexible(
              child: Text(
                'You have Premium. Thank you!',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: () => Navigator.of(context).maybePop(),
        child: const Text('Done'),
      ),
    ],
  );
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "18 Jan".
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// "29 h 40 min", "45 min".
String hoursMinutes(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  return h == 0 ? '$m min' : (m == 0 ? '$h h' : '$h h $m min');
}
