import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../data/catalog.dart';
import 'accessories.dart';
import 'pointer_tracker.dart';

/// Lets a parent poke the buddy, e.g. make it react when a drink is logged.
class BuddyController {
  _BuddyViewState? _state;

  void hop() => _state?._hop();
  void wiggle() => _state?._wiggle();
}

/// The animated water-drop character.
///
/// Everything is procedural, with no image or video assets:
///  * a jelly spring drives squash & stretch, so motion never looks stiff
///  * hops follow real projectile physics with crouch / launch / land
///  * eyes blink on a random schedule and follow the pointer
///  * the body grows, brightens and smiles as [mood] goes 0 (parched) → 1
class BuddyView extends StatefulWidget {
  const BuddyView({
    super.key,
    required this.spec,
    this.size = 160,
    this.mood = 0.7,
    this.accessory,
    this.controller,
    this.onTap,
    this.interactive = true,
    this.autoHop = false,
  });

  final BuddySpec spec;
  final double size;
  final double mood;
  final String? accessory;
  final BuddyController? controller;
  final VoidCallback? onTap;
  final bool interactive;
  final bool autoHop;

  @override
  State<BuddyView> createState() => _BuddyViewState();
}

class _Droplet {
  _Droplet(this.p, this.v, this.r);

  Offset p; // relative to the feet, in buddy sizes (y down)
  Offset v;
  final double r;
  double life = 1;
}

class _BuddyPose {
  double t = 0;
  double mood = 0.7;
  double blink = 0;
  double hop = 0;
  double squash = 0;
  double wobble = 0;
  double excite = 0;
  Offset look = Offset.zero;
  final List<_Droplet> droplets = [];
}

class _BuddyViewState extends State<BuddyView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _frame = ValueNotifier<int>(0);
  final _pose = _BuddyPose();
  final _rng = math.Random();
  ValueNotifier<Offset?>? _pointer;
  Duration _last = Duration.zero;

  // Hop physics (units: buddy sizes and seconds). y is height off the ground.
  int _phase = 0; // 0 grounded, 1 crouching, 2 airborne
  double _crouch = 0, _y = 0, _vy = 0;

  // Jelly springs: s = squash/stretch, w = side-to-side wobble.
  double _s = 0, _sv = 0, _w = 0, _wv = 0;

  double _nextBlink = 1.5, _blinkT = -1, _nextGlance = 2, _nextAutoHop = 0.6;
  Offset _glance = Offset.zero;

  @override
  void initState() {
    super.initState();
    _pose.mood = widget.mood;
    _pose.t = _rng.nextDouble() * 10; // so a crowd doesn't breathe in sync
    widget.controller?._state = this;
    _nextBlink = 0.8 + _rng.nextDouble() * 2.5;
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pointer = PointerTracker.maybeOf(context);
  }

  @override
  void didUpdateWidget(BuddyView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._state == this) {
        oldWidget.controller!._state = null;
      }
      widget.controller?._state = this;
    }
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller!._state = null;
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _hop() {
    if (_phase != 0) return;
    _phase = 1;
    _crouch = 0;
    _sv -= 5;
    _pose.excite = 1;
    HapticFeedback.lightImpact();
  }

  void _wiggle() {
    _wv += (_rng.nextBool() ? 1 : -1) * 5;
    _sv += 3.5;
    _pose.excite = math.max(_pose.excite, 0.8);
  }

  void _splash() {
    for (var i = 0; i < 7; i++) {
      final a = -math.pi / 2 + (_rng.nextDouble() - 0.5) * 2.4;
      final speed = 0.8 + _rng.nextDouble() * 0.8;
      _pose.droplets.add(
        _Droplet(
          Offset((_rng.nextDouble() - 0.5) * 0.3, 0),
          Offset(math.cos(a) * speed * 0.7, math.sin(a) * speed),
          0.012 + _rng.nextDouble() * 0.016,
        ),
      );
    }
  }

  Offset _lookTarget(double dt) {
    final pos = _pointer?.value;
    final box = context.findRenderObject();
    if (pos != null && box is RenderBox && box.hasSize && box.attached) {
      final center = box.localToGlobal(box.size.center(Offset.zero));
      final d = pos - center;
      final dist = d.distance;
      if (dist < 1) return Offset.zero;
      final reach = math.min(1.0, dist / (widget.size * 1.5));
      return d / dist * reach;
    }
    _nextGlance -= dt;
    if (_nextGlance <= 0) {
      _nextGlance = 1.5 + _rng.nextDouble() * 3;
      _glance = _rng.nextDouble() < 0.4
          ? Offset.zero
          : Offset(_rng.nextDouble() * 2 - 1, _rng.nextDouble() * 1.2 - 0.6);
    }
    return _glance;
  }

  void _tick(Duration elapsed) {
    var dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (dt <= 0) return;
    dt = math.min(dt, 1 / 30);
    final p = _pose;
    p.t += dt;
    p.mood += (widget.mood - p.mood) * (1 - math.exp(-dt * 2.5));

    // Hop: crouch → launch → fall → land with a splash.
    if (_phase == 1) {
      _crouch += dt;
      if (_crouch >= 0.1) {
        _phase = 2;
        _vy = 2.4;
        _sv += 10;
        _wv += (_rng.nextDouble() - 0.5) * 3;
      }
    } else if (_phase == 2) {
      _y += _vy * dt;
      _vy -= 10 * dt;
      if (_y <= 0) {
        _y = 0;
        _phase = 0;
        _sv -= 8;
        _splash();
      }
    }

    // Damped springs (semi-implicit Euler).
    _sv += (-200 * _s - 12 * _sv) * dt;
    _s += _sv * dt;
    _wv += (-110 * _w - 6 * _wv) * dt;
    _w += _wv * dt;

    // Blink, with the odd double-blink.
    if (_blinkT < 0) {
      _nextBlink -= dt;
      if (_nextBlink <= 0) _blinkT = 0;
    } else {
      _blinkT += dt;
      final b = _blinkT / 0.16;
      p.blink = b < 0.5 ? b * 2 : math.max(0, 2 - b * 2);
      if (_blinkT >= 0.16) {
        _blinkT = -1;
        p.blink = 0;
        _nextBlink = _rng.nextDouble() < 0.2
            ? 0.15
            : 1.5 + _rng.nextDouble() * 3.5;
      }
    }

    final target = _lookTarget(dt);
    p.look = Offset.lerp(p.look, target, 1 - math.exp(-dt * 10))!;

    for (final d in p.droplets) {
      d.p += d.v * dt;
      d.v += Offset(0, 4.5 * dt);
      d.life -= dt * 1.6;
    }
    p.droplets.removeWhere((d) => d.life <= 0);

    if (widget.autoHop) {
      _nextAutoHop -= dt;
      if (_nextAutoHop <= 0 && _phase == 0) {
        _hop();
        _nextAutoHop = 1.1 + _rng.nextDouble() * 0.8;
      }
    }

    p
      ..hop = _y
      ..squash = _s
      ..wobble = _w
      ..excite = math.max(0, p.excite - dt * 1.1);
    _frame.value++;
  }

  @override
  Widget build(BuildContext context) {
    Widget child = CustomPaint(
      size: Size.square(widget.size),
      painter: _BuddyPainter(
        pose: _pose,
        spec: widget.spec,
        accessory: widget.accessory,
        repaint: _frame,
      ),
    );
    if (widget.interactive) {
      child = MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            _hop();
            widget.onTap?.call();
          },
          child: child,
        ),
      );
    }
    return RepaintBoundary(child: child);
  }
}

class _BuddyPainter extends CustomPainter {
  _BuddyPainter({
    required this.pose,
    required this.spec,
    this.accessory,
    super.repaint,
  });

  final _BuddyPose pose;
  final BuddySpec spec;
  final String? accessory;

  static const _ink = Color(0xFF1B2433);

  static Color _dull(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withSaturation(hsl.saturation * 0.35)
        .withLightness(math.min(0.9, hsl.lightness + 0.06))
        .toColor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final p = pose;
    final mood = p.mood.clamp(0.0, 1.0);
    final grow = 0.8 + 0.2 * mood;
    final feet = Offset(size.width / 2, size.height * 0.94);
    final air = p.hop.clamp(0.0, 1.0);

    // Ground shadow shrinks and fades while airborne.
    final shadowW = s * 0.5 * grow * (1 - math.min(air * 2.2, 0.6));
    canvas.drawOval(
      Rect.fromCenter(center: feet, width: shadowW, height: shadowW * 0.18),
      Paint()
        ..color = const Color(0xFF0B3C7A)
            .withValues(alpha: 0.16 * (1 - math.min(air * 2, 0.7)))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.012),
    );

    for (final d in p.droplets) {
      canvas.drawCircle(
        feet + d.p * s,
        d.r * s * (0.5 + 0.5 * d.life),
        Paint()..color = spec.color.withValues(alpha: d.life.clamp(0.0, 1.0)),
      );
    }

    canvas.save();
    canvas.translate(feet.dx, feet.dy - p.hop * s);
    final breathe = math.sin(p.t * math.pi * 2 / 3.2) * 0.02;
    canvas.rotate(math.sin(p.t * math.pi * 2 / 5.3) * 0.03 + p.wobble * 0.14);
    canvas.scale(
      grow * (1 - p.squash * 0.5 - breathe * 0.5),
      grow * (1 + p.squash * 0.85 + breathe),
    );
    _paintBuddy(canvas, s, mood);
    canvas.restore();
  }

  void _paintBuddy(Canvas canvas, double s, double mood) {
    final p = pose;
    final w = s * 0.62, h = s * 0.7;
    final tipX = math.sin(p.t * 2.3) * w * 0.04 - p.wobble * w * 0.25;

    final body = Path()
      ..moveTo(tipX, -h)
      ..cubicTo(
        tipX + w * 0.1,
        -h * 0.84,
        w * 0.5,
        -h * 0.66,
        w * 0.5,
        -h * 0.38,
      )
      ..cubicTo(w * 0.5, -h * 0.1, w * 0.3, 0, 0, 0)
      ..cubicTo(-w * 0.3, 0, -w * 0.5, -h * 0.1, -w * 0.5, -h * 0.38)
      ..cubicTo(-w * 0.5, -h * 0.66, tipX - w * 0.1, -h * 0.84, tipX, -h)
      ..close();

    final vivid = Curves.easeOut.transform((mood / 0.5).clamp(0.0, 1.0));
    final base = Color.lerp(_dull(spec.color), spec.color, vivid)!;
    final deep = Color.lerp(_dull(spec.deep), spec.deep, vivid)!;
    final rect = Rect.fromLTRB(-w / 2, -h, w / 2, 0);

    // White "sticker" outline so the buddy pops against same-colour water.
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = s * 0.04
        ..color = Colors.white.withValues(alpha: 0.95),
    );

    if (spec.feature == BuddyFeature.sprout) _sprout(canvas, s, w, h, tipX);

    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(base, Colors.white, 0.4)!, base, deep],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(rect),
    );

    // Belly shade and glossy highlights, clipped to the body.
    canvas.save();
    canvas.clipPath(body);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, h * 0.02), width: w, height: h * 0.3),
      Paint()
        ..color = deep.withValues(alpha: 0.35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.04),
    );
    canvas.save();
    canvas.translate(-w * 0.22, -h * 0.56);
    canvas.rotate(0.45);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w * 0.13, height: h * 0.22),
      Paint()..color = Colors.white.withValues(alpha: 0.6),
    );
    canvas.restore();
    canvas.drawCircle(
      Offset(-w * 0.31, -h * 0.34),
      w * 0.03,
      Paint()..color = Colors.white.withValues(alpha: 0.55),
    );
    canvas.restore();

    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.01
        ..color = deep.withValues(alpha: 0.4),
    );

    _paintFace(canvas, s, w, h, mood, deep);

    if (spec.feature == BuddyFeature.curl) {
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(tipX + w * 0.06, -h * 1.0),
          radius: w * 0.055,
        ),
        math.pi * 0.9,
        math.pi * 1.5,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = s * 0.022
          ..color = deep,
      );
    }

    final sparkle = spec.feature == BuddyFeature.sparkle ? 1.0 : 0.0;
    final goalGlow = ((mood - 0.97) / 0.03).clamp(0.0, 1.0);
    final sparkleStrength = math.max(sparkle, goalGlow);
    if (sparkleStrength > 0) _sparkles(canvas, w, h, p.t, sparkleStrength);

    if (accessory != null) {
      paintAccessory(
        canvas,
        accessory!,
        AccessoryFrame(
          w: w,
          h: h,
          s: s,
          tipX: tipX,
          lookX: p.look.dx * w * 0.07,
          eyeY: -h * 0.41 + p.look.dy * h * 0.045,
          t: p.t,
        ),
      );
    }
  }

  void _paintFace(
    Canvas canvas,
    double s,
    double w,
    double h,
    double mood,
    Color deep,
  ) {
    final p = pose;
    final faceY = -h * 0.36;
    final lx = p.look.dx * w * 0.07;
    final ly = p.look.dy * h * 0.045;
    final tired = 1 - ((mood - 0.05) / 0.3).clamp(0.0, 1.0);
    final happyEyes = p.excite > 0.55;
    final eyeW = w * 0.1, eyeH = h * 0.135;
    final eyeY = faceY - h * 0.05 + ly;
    final ink = Paint()..color = _ink;
    Paint inkStroke([double alpha = 1]) => Paint()
      ..color = _ink.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * 0.02;

    // Cheeks blush more as the buddy gets happier.
    final cheek = Paint()
      ..color = const Color(0xFFFF8FA3).withValues(alpha: 0.25 + 0.45 * mood)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.008);
    for (final side in const [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(side * w * 0.29 + lx * 0.5, faceY + h * 0.05),
          width: w * 0.14,
          height: h * 0.06,
        ),
        cheek,
      );
      if (spec.feature == BuddyFeature.freckles) {
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(
            Offset(
              side * w * (0.24 + 0.045 * i) + lx * 0.5,
              faceY + h * (i == 1 ? 0.025 : 0.04),
            ),
            s * 0.0065,
            Paint()..color = deep.withValues(alpha: 0.7),
          );
        }
      }
    }

    if (accessory != 'shades') {
      for (final side in const [-1.0, 1.0]) {
        final c = Offset(side * w * 0.17 + lx, eyeY);
        if (happyEyes) {
          final arc = Path()
            ..moveTo(c.dx - eyeW * 0.6, c.dy + eyeH * 0.15)
            ..quadraticBezierTo(
              c.dx,
              c.dy - eyeH * 0.55,
              c.dx + eyeW * 0.6,
              c.dy + eyeH * 0.15,
            );
          canvas.drawPath(arc, inkStroke());
          continue;
        }
        final open = (1 - p.blink) * (1 - tired * 0.5);
        final eh = math.max(eyeH * open, s * 0.014);
        canvas.drawOval(
          Rect.fromCenter(center: c, width: eyeW, height: eh),
          ink,
        );
        if (open > 0.4) {
          canvas.drawCircle(
            c + Offset(-eyeW * 0.18 + p.look.dx * eyeW * 0.1, -eh * 0.2),
            eyeW * 0.2,
            Paint()..color = Colors.white,
          );
          canvas.drawCircle(
            c + Offset(eyeW * 0.18, eh * 0.22),
            eyeW * 0.08,
            Paint()..color = Colors.white.withValues(alpha: 0.9),
          );
        }
        if (tired > 0.05) {
          // Worried brows: inner end high, outer end low.
          final brow = Path()
            ..moveTo(c.dx - side * eyeW * 0.8, c.dy - eyeH * 0.95)
            ..quadraticBezierTo(
              c.dx,
              c.dy - eyeH * 0.85,
              c.dx + side * eyeW * 0.8,
              c.dy - eyeH * 0.55,
            );
          canvas.drawPath(brow, inkStroke(tired)..strokeWidth = s * 0.014);
        }
      }
    }

    // Mouth: frown → smile → big open grin.
    final mouthY = faceY + h * 0.085 + ly * 0.5;
    final mx = lx * 0.6;
    final open = math.max(((mood - 0.65) / 0.35).clamp(0.0, 1.0), p.excite);
    final mw = w * (0.08 + 0.05 * open);
    if (open > 0.15) {
      final mh = h * (0.04 + 0.07 * open);
      final mouth = Path()
        ..moveTo(mx - mw, mouthY)
        ..quadraticBezierTo(mx, mouthY - h * 0.012, mx + mw, mouthY)
        ..quadraticBezierTo(mx + mw * 0.9, mouthY + mh, mx, mouthY + mh)
        ..quadraticBezierTo(mx - mw * 0.9, mouthY + mh, mx - mw, mouthY)
        ..close();
      canvas.drawPath(mouth, Paint()..color = const Color(0xFF5B1F33));
      canvas.save();
      canvas.clipPath(mouth);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(mx, mouthY + mh * 0.95),
          width: mw * 1.2,
          height: mh * 0.9,
        ),
        Paint()..color = const Color(0xFFFF7E8E),
      );
      canvas.restore();
    } else {
      final curve = (mood - 0.25) * 1.6;
      final m = Path()
        ..moveTo(mx - mw, mouthY)
        ..quadraticBezierTo(mx, mouthY + curve * h * 0.06, mx + mw, mouthY);
      canvas.drawPath(m, inkStroke()..strokeWidth = s * 0.018);
    }

    // A nervous sweat drop when very thirsty.
    if (tired > 0.6) {
      final slide = (p.t * 0.6) % 1.0;
      final c = Offset(w * 0.44, -h * 0.66 + slide * h * 0.12);
      final r = w * 0.04;
      final drop = Path()
        ..moveTo(c.dx, c.dy - r * 1.7)
        ..quadraticBezierTo(c.dx + r, c.dy - r * 0.4, c.dx + r, c.dy)
        ..arcToPoint(Offset(c.dx - r, c.dy), radius: Radius.circular(r))
        ..quadraticBezierTo(c.dx - r, c.dy - r * 0.4, c.dx, c.dy - r * 1.7)
        ..close();
      canvas.drawPath(
        drop,
        Paint()
          ..color = const Color(0xFFBFE6FF)
              .withValues(alpha: (tired - 0.6) * 2.5 * (1 - slide)),
      );
    }
  }

  void _sprout(Canvas canvas, double s, double w, double h, double tipX) {
    final sway = math.sin(pose.t * 2.6) * w * 0.05;
    final top = Offset(tipX + sway, -h * 1.17);
    final stem = Path()
      ..moveTo(tipX, -h * 0.94)
      ..quadraticBezierTo(tipX - sway * 0.3, -h * 1.06, top.dx, top.dy);
    canvas.drawPath(
      stem,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * 0.022
        ..color = const Color(0xFF27A866),
    );
    final leaf = Paint()..color = const Color(0xFF3CCB7F);
    for (final side in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(top.dx, top.dy);
      canvas.rotate(side * 0.9 + sway / w);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, -w * 0.07),
          width: w * 0.1,
          height: w * 0.16,
        ),
        leaf,
      );
      canvas.restore();
    }
  }

  void _sparkles(Canvas canvas, double w, double h, double t, double strength) {
    for (var i = 0; i < 3; i++) {
      final a = t * 0.8 + i * math.pi * 2 / 3;
      final c = Offset(
        math.cos(a) * w * 0.8,
        -h * 0.5 + math.sin(a) * h * 0.55,
      );
      final twinkle = (math.sin(t * 4 + i * 2) + 1) / 2;
      final r = w * (0.05 + 0.04 * twinkle) * strength;
      final star = Path()
        ..moveTo(c.dx, c.dy - r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
        ..close();
      canvas.drawPath(
        star,
        Paint()
          ..color = const Color(0xFFFFCB2E)
              .withValues(alpha: (0.5 + 0.5 * twinkle) * strength),
      );
    }
  }

  @override
  bool shouldRepaint(_BuddyPainter oldDelegate) =>
      oldDelegate.spec != spec || oldDelegate.accessory != accessory;
}