import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'analytics.dart';
import 'lock_channel.dart';
import 'premium.dart';
import 'premium_page.dart';
import 'theme.dart';

/// The default unlock shape, a V, in the same form as a saved shape.
const defaultV = <double>[-0.5, -0.5, 0, 0.5, 0.5, -0.5];

List<Offset> _offsets(List<double> flat) => [
  for (var i = 0; i + 1 < flat.length; i += 2) Offset(flat[i], flat[i + 1]),
];

List<double> _flatten(List<Offset> points) => [
  for (final p in points) ...[p.dx, p.dy],
];

/// Paints a stroke: the line, plus a ring where it starts and a dot where it ends.
void _paintStroke(
  Canvas canvas,
  List<Offset> points,
  double width, {
  bool showEnds = true,
}) {
  if (points.isEmpty) return;
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = BL.accent;
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  for (final p in points.skip(1)) {
    path.lineTo(p.dx, p.dy);
  }
  canvas.drawPath(path, line);
  if (!showEnds) return;
  canvas.drawCircle(points.last, width * 1.8, Paint()..color = BL.accent);
  canvas.drawCircle(points.first, width * 1.5, Paint()..color = BL.pad);
  canvas.drawCircle(
    points.first,
    width * 1.5,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width / 2
      ..color = BL.accentHi,
  );
}

/// Draws an unlock shape (as saved, or [defaultV]) fitted inside its box.
class ShapePreview extends StatelessWidget {
  const ShapePreview({
    super.key,
    required this.points,
    this.strokeWidth = 6,
    this.showEnds = true,
  });

  final List<double> points;
  final double strokeWidth;
  final bool showEnds;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PreviewPainter(points, strokeWidth, showEnds),
    child: const SizedBox.expand(),
  );
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.points, this.width, this.showEnds);

  final List<double> points;
  final double width;
  final bool showEnds;

  @override
  void paint(Canvas canvas, Size size) {
    final pts = _offsets(points);
    if (pts.length < 2) return;
    var left = pts.first.dx, right = left, top = pts.first.dy, bottom = top;
    for (final p in pts) {
      left = p.dx < left ? p.dx : left;
      right = p.dx > right ? p.dx : right;
      top = p.dy < top ? p.dy : top;
      bottom = p.dy > bottom ? p.dy : bottom;
    }
    final inset = math.max(width * 3, size.shortestSide * 0.18);
    final boxW = size.width - 2 * inset;
    final boxH = size.height - 2 * inset;
    final w = right - left, h = bottom - top;
    final scale = [
      if (w > 0) boxW / w,
      if (h > 0) boxH / h,
    ].fold<double>(double.infinity, (a, b) => b < a ? b : a);
    if (!scale.isFinite) return;
    final mid = Offset((left + right) / 2, (top + bottom) / 2);
    final centre = size.center(Offset.zero);
    _paintStroke(
      canvas,
      [for (final p in pts) centre + (p - mid) * scale],
      width,
      showEnds: showEnds,
    );
  }

  @override
  bool shouldRepaint(_PreviewPainter old) =>
      old.points != points || old.width != width || old.showEnds != showEnds;
}

class _StrokePainter extends CustomPainter {
  _StrokePainter(this.points, this.version);

  final List<Offset> points;
  final int
  version; // bumps on every new touch point, so the stroke repaints as it grows

  @override
  void paint(Canvas canvas, Size size) => _paintStroke(canvas, points, 6);

  @override
  bool shouldRepaint(_StrokePainter old) => old.version != version;
}

/// Back arrow and page title, shared by the shape pages.
/// Back button and a title, at the top of the inner pages.
class BackTopBar extends StatelessWidget {
  const BackTopBar({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: Row(
      children: [
        IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: BL.ink,
        ),
        const SizedBox(width: 2),
        Text(title, style: BL.display(17, FontWeight.w600)),
      ],
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading({this.step, required this.title, required this.text});

  final String? step;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (step != null) ...[
        Text(
          step!,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
            color: BL.muted,
          ),
        ),
        const SizedBox(height: 8),
      ],
      Text(title, style: BL.display(24, FontWeight.w600)),
      const SizedBox(height: 8),
      Text(
        text,
        style: const TextStyle(fontSize: 14, height: 1.45, color: BL.muted),
      ),
    ],
  );
}

BoxDecoration _padDecoration(Color border) => BoxDecoration(
  color: BL.pad,
  borderRadius: BorderRadius.circular(24),
  border: Border.all(color: border),
);

const _pagePadding = EdgeInsets.fromLTRB(12, 8, 24, 28);

/// Shows the current unlock shape, with Redraw and Reset to V.
class ShapePage extends StatefulWidget {
  const ShapePage({super.key, required this.shape});

  /// The saved shape, or null for the default V.
  final List<double>? shape;

  @override
  State<ShapePage> createState() => _ShapePageState();
}

class _ShapePageState extends State<ShapePage> {
  late List<double>? _shape = widget.shape;

  bool get _custom => _shape != null;

  Future<void> _redraw() async {
    if (!Premium.active.value) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const PremiumPage(reason: PremiumReason.shape),
        ),
      );
      if (!mounted || !Premium.active.value) return;
    }
    final saved = await Navigator.of(context).push<List<double>>(
      MaterialPageRoute(builder: (_) => const DrawShapePage()),
    );
    if (saved == null) return;
    Analytics.log('shape_saved');
    if (mounted) setState(() => _shape = saved);
  }

  Future<void> _reset() async {
    await LockChannel.resetUnlockShape();
    Analytics.log('shape_reset');
    if (mounted) setState(() => _shape = null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: _pagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const BackTopBar(title: 'Unlock shape'),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 16),
                      _Heading(
                        title: 'Your unlock shape',
                        text: _custom
                            ? 'Draw this on the black screen to unlock. '
                                  'Start at the ring and end at the dot.'
                            : 'The default: draw a V on the black screen, '
                                  'in either direction. You can set your own shape.',
                      ),
                      const SizedBox(height: 20),
                      Expanded(
                        child: DecoratedBox(
                          decoration: _padDecoration(BL.hairline),
                          child: Semantics(
                            label: _custom
                                ? 'Your saved unlock shape'
                                : 'The default unlock shape, a V',
                            child: ShapePreview(
                              points: _shape ?? defaultV,
                              showEnds: _custom,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: ValueListenableBuilder(
                              valueListenable: Premium.active,
                              builder: (context, premium, _) => OutlinedButton(
                                onPressed: _redraw,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (!premium) ...[
                                      const Icon(
                                        Icons.lock_outline_rounded,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Flexible(
                                      child: Text(
                                        _custom ? 'Redraw' : 'Draw your own',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _custom ? _reset : null,
                              child: const Text('Reset to V'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const _ForgotNote(),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ForgotNote extends StatelessWidget {
  const _ForgotNote();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: BoxDecoration(
      color: const Color(0xFF0F1420),
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, size: 18, color: BL.accentHi),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            'Forgot your shape? Press power or tap Unlock in the notification. '
            'Those always work.',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: Color(0xFFB4BBC9),
            ),
          ),
        ),
      ],
    ),
  );
}

enum _PadState { empty, drawing, ok, matched, problem }

/// Two steps: draw the new shape, then draw it again to confirm. Pops with the saved shape.
class DrawShapePage extends StatefulWidget {
  const DrawShapePage({super.key});

  @override
  State<DrawShapePage> createState() => _DrawShapePageState();
}

class _DrawShapePageState extends State<DrawShapePage> {
  List<double>? _first; // set once step 1 is done
  final List<Offset> _stroke = [];
  int _version = 0;
  _PadState _state = _PadState.empty;
  String? _problem;

  bool get _confirming => _first != null;

  static String _problemText(String code) => switch (code) {
    'too_small' => 'Too small. Draw it bigger.',
    'too_short' => 'Too short. Draw a longer shape.',
    'too_straight' => 'That is a straight line. Add a turn or a curve.',
    _ => 'That shape can\'t be used. Try another.',
  };

  void _start(DragStartDetails d) => setState(() {
    _stroke
      ..clear()
      ..add(d.localPosition);
    _version++;
    _state = _PadState.drawing;
    _problem = null;
  });

  void _move(DragUpdateDetails d) => setState(() {
    _stroke.add(d.localPosition);
    _version++;
  });

  Future<void> _end(DragEndDetails _) async {
    final points = _flatten(_stroke);
    final version = _version;
    final first = _first;
    if (first == null) {
      final result = await LockChannel.checkShape(points);
      if (!mounted || version != _version) return;
      setState(() {
        _state = result == 'ok' ? _PadState.ok : _PadState.problem;
        _problem = result == 'ok' ? null : _problemText(result);
      });
    } else {
      final same = await LockChannel.shapesMatch(first, points);
      if (!mounted || version != _version) return;
      setState(() {
        _state = same ? _PadState.matched : _PadState.problem;
        _problem = same ? null : 'Didn\'t match. Try again, or start over.';
      });
    }
  }

  void _clear() => setState(() {
    _stroke.clear();
    _version++;
    _state = _PadState.empty;
    _problem = null;
  });

  void _next() {
    _first = _flatten(_stroke);
    _clear();
  }

  void _startOver() {
    _first = null;
    _clear();
  }

  Future<void> _save() async {
    final saved = await LockChannel.saveUnlockShape(_first!);
    if (mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final border = switch (_state) {
      _PadState.matched => BL.good.withValues(alpha: 0.5),
      _PadState.problem => BL.amber.withValues(alpha: 0.5),
      _ => BL.hairline,
    };
    final help =
        _problem ??
        (_confirming
            ? 'Size and position don\'t matter, but the direction does.'
            : 'Make it a real shape. Taps, tiny scribbles and short straight lines '
                  'are too easy to trigger by accident.');
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: _pagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const BackTopBar(title: 'Unlock shape'),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 16),
                      _confirming
                          ? const _Heading(
                              step: 'STEP 2 OF 2',
                              title: 'Draw it again',
                              text: 'Same shape, same direction.',
                            )
                          : const _Heading(
                              step: 'STEP 1 OF 2',
                              title: 'Draw your unlock shape',
                              text:
                                  'One finger, one stroke. Draw it the way '
                                  'you\'ll draw it on the black screen.',
                            ),
                      const SizedBox(height: 20),
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          decoration: _padDecoration(border),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(23),
                            child: GestureDetector(
                              key: const Key('shape-pad'),
                              behavior: HitTestBehavior.opaque,
                              dragStartBehavior: DragStartBehavior.down,
                              onPanStart: _start,
                              onPanUpdate: _move,
                              onPanEnd: _end,
                              child: CustomPaint(
                                painter: _StrokePainter(_stroke, _version),
                                child: Stack(
                                  children: [
                                    if (_state == _PadState.empty)
                                      const Center(
                                        child: Text(
                                          'Draw here',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: BL.muted,
                                          ),
                                        ),
                                      ),
                                    if (_state == _PadState.matched)
                                      const Positioned(
                                        left: 16,
                                        top: 16,
                                        child: _MatchBadge(),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        help,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: _problem == null ? BL.muted : BL.amber,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _confirming
                              ? TextButton(
                                  onPressed: _startOver,
                                  child: const Text('Start over'),
                                )
                              : TextButton(
                                  onPressed: _stroke.isEmpty ? null : _clear,
                                  child: const Text('Clear'),
                                ),
                          _confirming
                              ? FilledButton(
                                  onPressed: _state == _PadState.matched
                                      ? _save
                                      : null,
                                  child: const Text('Save'),
                                )
                              : FilledButton(
                                  onPressed: _state == _PadState.ok
                                      ? _next
                                      : null,
                                  child: const Text('Next'),
                                ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MatchBadge extends StatelessWidget {
  const _MatchBadge();

  @override
  Widget build(BuildContext context) => Container(
    height: 30,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: BL.good.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(15),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_rounded, size: 16, color: BL.good),
        SizedBox(width: 6),
        Text(
          'Matches',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: BL.good,
          ),
        ),
      ],
    ),
  );
}
