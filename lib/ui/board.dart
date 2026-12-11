// The pond: square pools, streams of water between otter twins, and the otters.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../art.dart';
import '../game.dart';
import 'theme.dart';

class BoardView extends StatefulWidget {
  final Game g;
  const BoardView(this.g, {super.key});
  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> with SingleTickerProviderStateMixin {
  // Drives the bubbles that drift along finished streams.
  late final flow = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  int? _pointer;

  Game get g => widget.g;

  @override
  void dispose() {
    flow.dispose();
    super.dispose();
  }

  int? _cell(Offset local, double side) {
    final st = g.s!;
    final pad = side * .03;
    final cs = (side - pad * 2) / st.size;
    final x = ((local.dx - pad) / cs).floor(), y = ((local.dy - pad) / cs).floor();
    if (x < 0 || y < 0 || x >= st.size || y >= st.size) return null;
    return y * st.size + x;
  }

  @override
  Widget build(BuildContext context) {
    final st = g.s!;
    final p = Pal.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(builder: (context, box) {
      final side = math.min(box.maxWidth, box.maxHeight).floorToDouble();
      final pad = side * .03;
      final cs = (side - pad * 2) / st.size;
      final owner = st.owner();
      final joined = [for (var c = 0; c < st.pairs; c++) st.connected(c)];
      final otterSize = cs * .84;
      return Center(
        child: Semantics(
          label: 'Pond, ${st.size} by ${st.size}. ${st.joined} of ${st.pairs} otter pairs joined, '
              '${st.filled} of ${st.n} squares filled.',
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              if (_pointer != null) return;
              final c = _cell(e.localPosition, side);
              if (c == null) return;
              _pointer = e.pointer;
              g.dragStart(c);
            },
            onPointerMove: (e) {
              if (e.pointer != _pointer) return;
              final c = _cell(e.localPosition, side);
              if (c != null) g.dragTo(c);
            },
            onPointerUp: (e) {
              if (e.pointer != _pointer) return;
              _pointer = null;
              g.dragEnd();
            },
            onPointerCancel: (e) {
              if (e.pointer != _pointer) return;
              _pointer = null;
              g.dragEnd();
            },
            child: SizedBox(
              key: const ValueKey('pond'),
              width: side,
              height: side,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: flow,
                      builder: (_, _) => CustomPaint(
                        painter: _PondPainter(
                          size: st.size,
                          paths: st.paths,
                          owner: owner,
                          joined: joined,
                          pal: p,
                          phase: still ? 0 : flow.value,
                          active: g.drawing,
                          head: g.drawHead,
                          hint: [for (final f in g.fx) if (f.kind == 'hint') f.color],
                          won: st.done,
                        ),
                      ),
                    ),
                  ),
                ),
                for (var c = 0; c < st.pairs; c++)
                  for (final cell in [st.ends[c].$1, st.ends[c].$2])
                    Positioned(
                      left: pad + (cell % st.size) * cs + (cs - otterSize) / 2,
                      top: pad + (cell ~/ st.size) * cs + (cs - otterSize) / 2,
                      width: otterSize,
                      height: otterSize,
                      child: IgnorePointer(
                        child: _OtterToken(
                          index: c,
                          happy: joined[c],
                          lift: g.drawing == c,
                          pop: g.fx.where((f) => f.color == c).map((f) => f.id).fold(0, math.max),
                          won: st.done,
                          still: still,
                        ),
                      ),
                    ),
              ]),
            ),
          ),
        ),
      );
    });
  }
}

class _OtterToken extends StatefulWidget {
  final int index;
  final bool happy, lift, won, still;
  final int pop;
  const _OtterToken({required this.index, required this.happy, required this.lift, required this.pop, required this.won, required this.still});
  @override
  State<_OtterToken> createState() => _OtterTokenState();
}

class _OtterTokenState extends State<_OtterToken> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void didUpdateWidget(covariant _OtterToken old) {
    super.didUpdateWidget(old);
    if (widget.pop != old.pop && widget.pop != 0 && !widget.still) c.forward(from: 0);
    if (widget.won && !old.won && !widget.still) {
      Future.delayed(Duration(milliseconds: 60 * widget.index), () {
        if (mounted) c.forward(from: 0);
      });
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final otter = Otter(widget.index, happy: widget.happy);
    return AnimatedScale(
      scale: widget.lift ? 1.1 : 1,
      duration: const Duration(milliseconds: 140),
      child: AnimatedBuilder(
        animation: c,
        child: otter,
        builder: (_, child) {
          final t = c.value;
          final k = t == 0 ? 0.0 : math.sin(t * math.pi);
          return Transform.translate(
            offset: Offset(0, -6 * k),
            child: Transform.scale(scale: 1 + .18 * k, child: Transform.rotate(angle: .12 * math.sin(t * math.pi * 2), child: child)),
          );
        },
      ),
    );
  }
}

class _PondPainter extends CustomPainter {
  final int size;
  final List<List<int>> paths;
  final List<int> owner;
  final List<bool> joined;
  final Pal pal;
  final double phase;
  final int active;
  final int? head;
  final List<int> hint;
  final bool won;
  _PondPainter({
    required this.size,
    required this.paths,
    required this.owner,
    required this.joined,
    required this.pal,
    required this.phase,
    required this.active,
    required this.head,
    required this.hint,
    required this.won,
  });

  @override
  void paint(Canvas canvas, Size sz) {
    final side = sz.width;
    final pad = side * .03;
    final cs = (side - pad * 2) / size;
    final outer = RRect.fromRectAndRadius(Offset.zero & sz, Radius.circular(side * .045));
    // pond frame and water
    canvas.drawRRect(outer.shift(Offset(0, side * .012)), Paint()..color = pal.pond.withValues(alpha: .35));
    canvas.drawRRect(outer, Paint()..color = pal.pond);
    final inner = RRect.fromRectAndRadius(Rect.fromLTWH(pad * .45, pad * .45, side - pad * .9, side - pad * .9), Radius.circular(side * .03));
    canvas.drawRRect(inner, Paint()..color = pal.poolEdge);

    // pools
    final r = Radius.circular(cs * .2);
    for (var i = 0; i < size * size; i++) {
      final x = pad + (i % size) * cs, y = pad + (i ~/ size) * cs;
      final rect = Rect.fromLTWH(x + cs * .04, y + cs * .04, cs * .92, cs * .92);
      final o = owner[i];
      var col = pal.pool;
      if (o >= 0) col = Color.lerp(pal.pool, streamColors[o], joined[o] ? .34 : .2)!;
      canvas.drawRRect(RRect.fromRectAndRadius(rect, r), Paint()..color = col);
      // a soft highlight on the top of each pool, like a ripple of light
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + cs * .14, rect.top + cs * .1, cs * .34, cs * .07), Radius.circular(cs)),
          Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: (o >= 0 ? .28 : .16) * (pal.bg.computeLuminance() < .2 ? .3 : 1)));
    }

    Offset ctr(int i) => Offset(pad + (i % size + .5) * cs, pad + (i ~/ size + .5) * cs);

    // streams
    for (var c = 0; c < paths.length; c++) {
      final pts = paths[c];
      if (pts.length < 2) continue;
      final path = Path()..moveTo(ctr(pts[0]).dx, ctr(pts[0]).dy);
      for (var k = 1; k < pts.length; k++) {
        path.lineTo(ctr(pts[k]).dx, ctr(pts[k]).dy);
      }
      final col = streamColors[c];
      final glow = hint.contains(c) || won;
      Paint stroke(Color color, double w) => Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (glow) {
        canvas.drawPath(path, stroke(col.withValues(alpha: .45), cs * .62)..maskFilter = MaskFilter.blur(BlurStyle.normal, cs * .12));
      }
      // darker bank, the water, then a bright current down the middle
      canvas.drawPath(path, stroke(Color.lerp(col, const Color(0xFF000000), .28)!, cs * .42));
      canvas.drawPath(path, stroke(col, cs * .34));
      canvas.drawPath(path, stroke(const Color(0xFFFFFFFF).withValues(alpha: .3), cs * .09));
      // bubbles drift along joined streams
      if (joined[c]) {
        final bubble = Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: .75);
        for (final m in path.computeMetrics()) {
          final gap = cs * .9;
          final count = (m.length / gap).floor();
          for (var k = 0; k <= count; k++) {
            final d = (k + phase * 3) * gap % (m.length + .001);
            final tg = m.getTangentForOffset(d);
            if (tg == null) continue;
            final wob = math.sin((d / gap + phase * 6) * math.pi) * cs * .045;
            final pos = tg.position + Offset(-tg.vector.dy, tg.vector.dx) * wob;
            canvas.drawCircle(pos, cs * (.045 + .02 * ((k % 3) / 2)), bubble);
          }
        }
      }
    }
    // the end of a stream that is still growing gets a round droplet
    for (var c = 0; c < paths.length; c++) {
      final pts = paths[c];
      if (pts.length < 2 || joined[c]) continue;
      final at = ctr(pts.last);
      canvas.drawCircle(at, cs * .24, Paint()..color = Color.lerp(streamColors[c], const Color(0xFF000000), .28)!);
      canvas.drawCircle(at, cs * .2, Paint()..color = streamColors[c]);
      canvas.drawCircle(at + Offset(-cs * .06, -cs * .06), cs * .06, Paint()..color = const Color(0x99FFFFFF));
    }
    // finger marker while drawing
    if (head != null && active >= 0) {
      canvas.drawCircle(ctr(head!), cs * .5,
          Paint()..shader = ui.Gradient.radial(ctr(head!), cs * .5, [streamColors[active].withValues(alpha: .35), streamColors[active].withValues(alpha: 0)]));
    }
  }

  @override
  bool shouldRepaint(covariant _PondPainter o) => true;
}
