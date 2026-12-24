import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Shared Highlands artwork: skies, flat-topped mountains, road, minibus,
/// people and the woven tibeb band. All drawings are pure painters.

/// Sky shown behind a page or trip.
enum DayTime {
  dawn,
  noon,
  dusk,
  night;

  /// Sky for an hour of the day (0..23) in Ethiopian local time.
  static DayTime fromHour(int hour) {
    if (hour >= 5 && hour < 10) return DayTime.dawn;
    if (hour >= 10 && hour < 16) return DayTime.noon;
    if (hour >= 16 && hour < 20) return DayTime.dusk;
    return DayTime.night;
  }

  /// Colour at the top of the sky; app bars use it so they join the scene.
  Color get topColor => _skies[this]!.sky.first;
}

class _Sky {
  final List<Color> sky;
  final Color far;
  final Color mid;
  final Color near;
  final Color ground;
  final Color sun;
  const _Sky(this.sky, this.far, this.mid, this.near, this.ground, this.sun);
}

const Map<DayTime, _Sky> _skies = <DayTime, _Sky>{
  DayTime.dawn: _Sky(
    [Color(0xFF0F5C53), Color(0xFF3F8F80), Color(0xFFF3C78C), Color(0xFFFBE3BD)],
    Color(0xFFD9A97C), Color(0xFF7D9A7F), Color(0xFF2F7567), Color(0xFF0F4A42), Color(0xFFFFF1CF),
  ),
  DayTime.noon: _Sky(
    [Color(0xFF20716C), Color(0xFF69B7B4), Color(0xFFA9D9D0), Color(0xFFE2F1E6)],
    Color(0xFFA9CFC4), Color(0xFF6FAE9F), Color(0xFF2F7F70), Color(0xFF125A4F), Color(0xFFFFF6D8),
  ),
  DayTime.dusk: _Sky(
    [Color(0xFF123C48), Color(0xFFA8503F), Color(0xFFEE8F45), Color(0xFFF8C56D)],
    Color(0xFFB4624A), Color(0xFF6F4A4A), Color(0xFF27504C), Color(0xFF0B3D37), Color(0xFFFFE3A3),
  ),
  DayTime.night: _Sky(
    [Color(0xFF061D22), Color(0xFF0C3A3C), Color(0xFF1C6358)],
    Color(0xFF1B5A51), Color(0xFF124840), Color(0xFF0C3832), Color(0xFF072A26), Color(0xFFF3EAD0),
  ),
};

/// In-between skies of the moving day, so that no blend turns grey or green.
const _Sky _goldenSky = _Sky(
  [Color(0xFF1F6A68), Color(0xFF7FB3A4), Color(0xFFF6CF8E), Color(0xFFFDE6BC)],
  Color(0xFFDDB083), Color(0xFF8A9A78), Color(0xFF2F7567), Color(0xFF0F4A42), Color(0xFFFFE9B8),
);
const _Sky _twilightSky = _Sky(
  [Color(0xFF0C2436), Color(0xFF443A5E), Color(0xFFA3566A), Color(0xFFE79A6B)],
  Color(0xFF6B4660), Color(0xFF3C3A55), Color(0xFF173C48), Color(0xFF08302E), Color(0xFFFFD9A0),
);

/// Builds a [Path] from absolute SVG commands (M L H V Q C Z).
Path _svg(String d) {
  final path = Path();
  var x = 0.0, y = 0.0;
  for (final m in RegExp(r'([MLHVQCZ])([^MLHVQCZ]*)').allMatches(d)) {
    final n = RegExp(r'-?\d*\.?\d+')
        .allMatches(m[2]!)
        .map((v) => double.parse(v[0]!))
        .toList();
    var i = 0;
    switch (m[1]) {
      case 'M':
        for (; i + 1 < n.length; i += 2) {
          x = n[i];
          y = n[i + 1];
          i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
        }
      case 'L':
        for (; i + 1 < n.length; i += 2) {
          path.lineTo(x = n[i], y = n[i + 1]);
        }
      case 'H':
        path.lineTo(x = n[0], y);
      case 'V':
        path.lineTo(x, y = n[0]);
      case 'Q':
        for (; i + 3 < n.length; i += 4) {
          path.quadraticBezierTo(n[i], n[i + 1], x = n[i + 2], y = n[i + 3]);
        }
      case 'C':
        for (; i + 5 < n.length; i += 6) {
          path.cubicTo(n[i], n[i + 1], n[i + 2], n[i + 3], x = n[i + 4], y = n[i + 5]);
        }
      case 'Z':
        path.close();
    }
  }
  return path;
}

Paint _fill(Color c) => Paint()..color = c;
Paint _stroke(Color c, double w, [StrokeCap cap = StrokeCap.round]) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = cap
  ..strokeJoin = StrokeJoin.round;

void _box(Canvas c, double x, double y, double w, double h, double r, Color f) =>
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      _fill(f),
    );

/// Dashed copy of [source], its dashes moved back by [shift].
Path highlandDashes(Path source, double dash, double gap, [double shift = 0]) {
  final out = Path();
  for (final m in source.computeMetrics()) {
    for (var d = -shift; d < m.length; d += dash + gap) {
      if (d + dash <= 0) continue;
      out.addPath(
        m.extractPath(math.max(0, d), math.min(d + dash, m.length)),
        Offset.zero,
      );
    }
  }
  return out;
}

void _paintAmba(Canvas canvas, double width, double base, double height,
    int seed, Color color, double floor) {
  var s = seed;
  double next() => (s = (s * 9301 + 49297) % 233280) / 233280;
  var x = -20.0;
  var y = base - height * next();
  final path = Path()
    ..moveTo(-20, floor)
    ..lineTo(-20, y);
  while (x < width + 20) {
    x += 26 + next() * 46;
    path.lineTo(x, y + next() * 3);
    final q = base - height * next();
    x += 8 + (q - y).abs() * 0.45;
    y = q;
    path.lineTo(x, y);
  }
  path
    ..lineTo(width + 60, floor)
    ..close();
  canvas
    ..drawPath(path, _fill(color))
    ..drawPath(path, _stroke(color, 5));
}

/// Paints sky, sun or moon, three rows of flat-topped mountains and ground
/// over the whole [size]. [horizon] is the y where the sky ends.
void paintHighlands(
  Canvas canvas,
  Size size, {
  required DayTime time,
  double? horizon,
  Offset? sun,
  double? sunRadius,
  int seed = 11,
}) {
  final hz = horizon ?? size.height * 0.62;
  final sky = _skies[time]!;
  _paintLandscape(
    canvas,
    size,
    sky: sky,
    hz: hz,
    stars: time == DayTime.night ? 1 : 0,
    seed: seed,
    lights: () {
      final at = sun ?? Offset(size.width * 0.68, hz * 0.66);
      final r = sunRadius ?? size.height * 0.075;
      canvas
        ..drawCircle(at, r * 1.6, _fill(sky.sun.withValues(alpha: 0.25)))
        ..drawCircle(at, r, _fill(sky.sun));
    },
  );
}

void _paintLandscape(
  Canvas canvas,
  Size size, {
  required _Sky sky,
  required double hz,
  required double stars,
  required int seed,
  required VoidCallback lights,
}) {
  final w = size.width;
  final h = size.height;
  final skyRect = Rect.fromLTWH(0, 0, w, hz + 20);
  canvas
    ..save()
    ..clipRect(Offset.zero & size)
    ..drawRect(
      skyRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sky.sky,
        ).createShader(skyRect),
    );
  if (stars > 0) {
    // Fixed random sky; more stars on wide windows.
    var s = 4711;
    double next() => (s = (s * 9301 + 49297) % 233280) / 233280;
    final count = (w / 13).clamp(26, 90).toInt();
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(
        Offset(next() * w, next() * hz * 0.7),
        0.6 + next() * 0.9,
        _fill(Colors.white.withValues(alpha: 0.7 * stars)),
      );
    }
  }
  lights();
  // Mountains keep their size on wide windows instead of stretching.
  _paintAmba(canvas, w, hz, h * 0.24, seed, sky.far, h);
  _paintAmba(canvas, w, hz + h * 0.07, h * 0.20, seed + 37, sky.mid, h);
  _paintAmba(canvas, w, hz + h * 0.14, h * 0.13, seed + 91, sky.near, h);
  canvas
    ..drawRect(Rect.fromLTRB(0, hz + h * 0.12, w, h), _fill(sky.ground))
    ..restore();
}

/// Share of the day cycle during which the sun is up; the moon has the rest.
const double _dayShare = 0.72;

/// Position of the sun (`moon: false`) or moon at [phase] (0..1) of one day,
/// or null while it is below the horizon. It rises on the left, is highest
/// in the middle of the sky and sets on the right.
///
/// [highest] is how high the sun climbs; by default a share of the horizon.
Offset? skyLightAt(Size size, double horizon, double phase,
    {bool moon = false, double? highest}) {
  final u = moon
      ? (phase - _dayShare - 0.02) / (1 - _dayShare - 0.04)
      : phase / _dayShare;
  if (u < 0 || u > 1) return null;
  final low = horizon + size.height * 0.05;
  final top = highest ?? horizon * (moon ? 0.36 : 0.42);
  return Offset(
    size.width * (0.06 + 0.88 * u),
    low - (low - top) * math.sin(math.pi * u),
  );
}

_Sky _skyAt(double phase) {
  final dawn = _skies[DayTime.dawn]!;
  final noon = _skies[DayTime.noon]!;
  final dusk = _skies[DayTime.dusk]!;
  final night = _skies[DayTime.night]!;
  final stops = <(double, _Sky)>[
    (0.00, dawn), (0.14, dawn), (0.30, noon), (0.42, noon),
    (0.52, _goldenSky), (0.61, dusk), (0.68, dusk), (0.74, _twilightSky),
    (0.81, night), (0.91, night), (0.96, _twilightSky), (1.00, dawn),
  ];
  var i = 0;
  while (i < stops.length - 2 && phase > stops[i + 1].$1) {
    i++;
  }
  final a = stops[i].$2;
  final b = stops[i + 1].$2;
  final t = Curves.easeInOut.transform(
    ((phase - stops[i].$1) / (stops[i + 1].$1 - stops[i].$1)).clamp(0.0, 1.0),
  );
  Color mix(Color x, Color y) => Color.lerp(x, y, t)!;
  return _Sky(
    [
      for (var k = 0; k < 4; k++)
        mix(a.sky[math.min(k, a.sky.length - 1)],
            b.sky[math.min(k, b.sky.length - 1)]),
    ],
    mix(a.far, b.far), mix(a.mid, b.mid), mix(a.near, b.near),
    mix(a.ground, b.ground), mix(a.sun, b.sun),
  );
}

/// The Highlands at [phase] (0..1) of a full day: the sun and then the moon
/// cross the sky while its colours change. Phases 0 and 1 look the same.
void paintHighlandsDay(
  Canvas canvas,
  Size size, {
  required double phase,
  required double horizon,
  required double sunRadius,
  double topShade = 0,
  double? highest,
  int seed = 11,
}) {
  final night = phase < 0.85
      ? ((phase - 0.70) / 0.08).clamp(0.0, 1.0)
      : ((1.0 - phase) / 0.08).clamp(0.0, 1.0);
  _paintLandscape(
    canvas,
    size,
    sky: _skyAt(phase),
    hz: horizon,
    stars: night,
    seed: seed,
    lights: () {
      if (topShade > 0) {
        // Behind the sun, so white text stays readable and the sun bright.
        final shade = Rect.fromLTWH(0, 0, size.width, topShade);
        canvas.drawRect(
          shade,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppTheme.heroDarkTeal.withValues(alpha: 0.55),
                AppTheme.heroDarkTeal.withValues(alpha: 0),
              ],
            ).createShader(shade),
        );
      }
      final sun = skyLightAt(size, horizon, phase, highest: highest);
      if (sun != null) {
        // Low sun: larger, orange, wide glow. High sun: small and nearly white.
        final high = math.sin(math.pi * phase / _dayShare);
        final r = sunRadius * (1.12 - 0.32 * high);
        final core = Color.lerp(
            const Color(0xFFFFC06A), const Color(0xFFFFFBEA), high)!;
        final glow = Color.lerp(
            const Color(0xFFFF9D45), const Color(0xFFFFF3C4), high)!;
        final halo = Rect.fromCircle(center: sun, radius: r * 3.6);
        canvas
          ..drawCircle(
            sun,
            r * 3.6,
            Paint()
              ..shader = RadialGradient(
                colors: [
                  glow.withValues(alpha: 0.75),
                  glow.withValues(alpha: 0.28),
                  glow.withValues(alpha: 0),
                ],
                stops: const [0.24, 0.5, 1],
              ).createShader(halo),
          )
          ..drawCircle(sun, r, _fill(core));
      }
      final moon = skyLightAt(size, horizon, phase, moon: true, highest: highest);
      if (moon != null) {
        final r = sunRadius * 0.5;
        const c = Color(0xFFF3EAD0);
        canvas
          ..drawCircle(moon, r * 1.7, _fill(c.withValues(alpha: 0.16)))
          ..drawCircle(moon, r, _fill(c))
          ..drawCircle(moon + Offset(-r * 0.3, -r * 0.2), r * 0.2,
              _fill(const Color(0x33786F55)))
          ..drawCircle(moon + Offset(r * 0.28, r * 0.3), r * 0.26,
              _fill(const Color(0x33786F55)));
      }
    },
  );
}

/// Length of one dash and gap on the road.
const double roadDashPeriod = 29;

/// Paints a gently curved road across [width], its top edge near [top].
void paintHighlandRoad(Canvas canvas, double width, double top,
    {double height = 46,
    Color color = const Color(0xFF0A2F2A),
    double travelled = 0}) {
  final road = Path()
    ..moveTo(0, top + 4)
    ..quadraticBezierTo(width / 2, top - 6, width, top + 4)
    ..lineTo(width, top + height + 4)
    ..quadraticBezierTo(width / 2, top + height - 6, 0, top + height + 4)
    ..close();
  final middle = Path()
    ..moveTo(0, top + height / 2 + 4)
    ..quadraticBezierTo(
        width / 2, top + height / 2 - 6, width, top + height / 2 + 4);
  canvas
    ..drawPath(road, _fill(color))
    ..drawPath(highlandDashes(middle, 16, 13, travelled % roadDashPeriod),
        _stroke(const Color(0xCCFFFFFF), 2.5, StrokeCap.butt));
}

final Path _acaciaTrunk = _svg(
    'M-2 0L-1 -22 -15 -38 -12 -40 0 -27 11 -41 14 -39 3 -22 4 0Z');
final Path _acaciaCrown = _svg(
    'M-34 -38Q-30 -50 -12 -50 -4 -58 8 -52 28 -54 34 -40 20 -36 0 -37 -20 -34 -34 -38Z');

/// Paints an acacia tree standing on [foot]; about 68 x 58 units at scale 1.
void paintAcacia(Canvas canvas, Offset foot, double scale,
    {Color color = AppTheme.heroDarkTeal}) {
  canvas
    ..save()
    ..translate(foot.dx, foot.dy)
    ..scale(scale)
    ..drawPath(_acaciaTrunk, _fill(color))
    ..drawPath(_acaciaCrown, _fill(color))
    ..restore();
}

/// Paints one row of [count] woven diamonds filling [width]; the row is
/// `width / count` high.
void paintTibeb(
  Canvas canvas,
  Offset origin,
  double width,
  int count, {
  Color outer = AppTheme.accentAmber,
  Color inner = AppTheme.coral,
  Color cross = Colors.white,
  Color? background,
}) {
  if (count <= 0) return;
  final u = width / count;
  final m = u / 2;
  if (background != null) {
    canvas.drawRect(
        Rect.fromLTWH(origin.dx, origin.dy, width, u), _fill(background));
  }
  Path diamond(double x, double y, double r) => Path()
    ..moveTo(x, y - r)
    ..lineTo(x + r, y)
    ..lineTo(x, y + r)
    ..lineTo(x - r, y)
    ..close();
  final crossPaint = _stroke(cross, m * 0.16, StrokeCap.butt);
  for (var i = 0; i < count; i++) {
    final x = origin.dx + i * u + m;
    final y = origin.dy + m;
    canvas
      ..drawPath(diamond(x, y, m * 0.92), _fill(outer))
      ..drawPath(diamond(x, y, m * 0.58), _fill(inner))
      ..drawLine(Offset(x - m * 0.26, y), Offset(x + m * 0.26, y), crossPaint)
      ..drawLine(Offset(x, y - m * 0.26), Offset(x, y + m * 0.26), crossPaint);
  }
}

final Path _busBody = _svg(
    'M8 84V28Q8 16 20 16H136Q150 16 158 26L174 48 188 53Q197 56 197 66V80Q197 84 193 84Z');
final Path _busSkirt = _svg('M8 62H196.5Q197 64 197 66V80Q197 84 193 84H8Z');
final Path _busWindows = _svg(
    'M17 25H41V47H17ZM45 25H69V47H45ZM73 25H97V47H73Z');
final Path _busFrontWindows =
    _svg('M103 25H128V47H103ZM133 25H138Q146 25 151 32L162 47H133Z');
final Path _busShine = _svg(
    'M19 27L30 27 21 45 19 45ZM106 27H116L108 45H105ZM136 27H141L138 45H135Z');

/// Size of the side-view minibus at scale 1, wheels on the bottom edge.
const Size minibusSideSize = Size(200, 98);

/// Paints the side-view minibus facing right with its top left at `(0, 0)`.
/// With [luggage] the roof rack reaches up to y = -9.
void paintMinibusSide(Canvas canvas, double scale,
    {bool luggage = true, double wheelTurn = 0}) {
  const teal = AppTheme.brandTeal;
  const dark = AppTheme.heroDarkTeal;
  canvas
    ..save()
    ..scale(scale)
    ..drawOval(const Rect.fromLTRB(4, 93, 200, 103),
        _fill(const Color(0x5904201C)));
  if (luggage) {
    final rack = _stroke(dark, 2.5, StrokeCap.butt);
    canvas.drawLine(const Offset(26, 12), const Offset(132, 12), rack);
    for (final x in const [36.0, 78.0, 122.0]) {
      canvas.drawLine(Offset(x, 12), Offset(x, 17), rack);
    }
    _box(canvas, 32, -4, 30, 16, 4, AppTheme.coral);
    _box(canvas, 64, -9, 24, 21, 4, AppTheme.accentAmber);
    _box(canvas, 90, -2, 30, 14, 5, const Color(0xFF7DBDAE));
    final strap = _stroke(const Color(0x33000000), 2, StrokeCap.butt);
    canvas
      ..drawLine(const Offset(40, -4), const Offset(40, 12), strap)
      ..drawLine(const Offset(55, -4), const Offset(55, 12), strap)
      ..drawLine(const Offset(76, -9), const Offset(76, 12), strap);
  }
  canvas
    ..drawPath(_busBody, _fill(Colors.white))
    ..drawPath(_busSkirt, _fill(teal));
  paintTibeb(canvas, const Offset(8, 52), 186, 20, background: Colors.white);
  canvas
    ..drawPath(_busWindows, _fill(const Color(0xFF12463F)))
    ..drawPath(_busFrontWindows, _fill(const Color(0xFF1D6A5E)))
    ..drawPath(_busShine, _fill(const Color(0x38FFFFFF)));
  final door = _stroke(const Color(0x550B3D37), 1.3, StrokeCap.butt);
  canvas
    ..drawLine(const Offset(100, 22), const Offset(100, 82), door)
    ..drawLine(const Offset(131, 22), const Offset(131, 82), door);
  _box(canvas, 106, 66, 8, 2.5, 1, Colors.white);
  _box(canvas, 186, 62, 10, 8, 4, const Color(0xFFFFE9B0));
  _box(canvas, 8, 64, 5, 10, 2, AppTheme.coral);
  _box(canvas, 176, 80, 23, 5, 2, dark);
  for (final x in const [46.0, 160.0]) {
    canvas
      ..drawCircle(Offset(x, 84), 16, _fill(teal))
      ..drawCircle(Offset(x, 85), 13, _fill(const Color(0xFF0A2320)))
      ..drawCircle(Offset(x, 85), 6, _fill(const Color(0xFFD9E6E1)))
      ..drawCircle(Offset(x, 85), 2.2, _fill(const Color(0xFF0A2320)));
    if (wheelTurn != 0) {
      for (var k = 0; k < 5; k++) {
        final a = wheelTurn + k * 2 * math.pi / 5;
        canvas.drawCircle(
          Offset(x + 9.4 * math.cos(a), 85 + 9.4 * math.sin(a)),
          1.3,
          _fill(const Color(0xFF9DB8B0)),
        );
      }
    }
  }
  canvas.restore();
}

const List<Color> _skins = [Color(0xFF8A5A3C), Color(0xFF6F452D), Color(0xFFA06A45)];
const List<Color> _clothes = [
  AppTheme.accentAmber,
  AppTheme.coral,
  Colors.white,
  Color(0xFF7DBDAE),
  Color(0xFFF6D9A3),
  Color(0xFF3F8F80),
];

/// Paints one waiting passenger standing on [foot], [height] tall. [index]
/// varies clothes, skin, shawl and bag.
void paintPassenger(Canvas canvas, Offset foot, double height, int index) {
  final h = height;
  final w = h * 0.34;
  final leg = _stroke(const Color(0xFF0A2723), w * 0.34);
  canvas
    ..save()
    ..translate(foot.dx, foot.dy)
    ..drawLine(Offset(-w * 0.32, 0), Offset(-w * 0.32, -h * 0.42), leg)
    ..drawLine(Offset(w * 0.3, 0), Offset(w * 0.3, -h * 0.42), leg)
    ..drawPath(
      Path()
        ..moveTo(-w * 0.62, -h * 0.32)
        ..quadraticBezierTo(-w * 0.75, -h * 0.8, 0, -h * 0.8)
        ..quadraticBezierTo(w * 0.75, -h * 0.8, w * 0.62, -h * 0.32)
        ..close(),
      _fill(_clothes[index % _clothes.length]),
    );
  if (index % 3 == 2) {
    canvas
      ..drawPath(
        Path()
          ..moveTo(-w * 0.5, -h * 0.76)
          ..lineTo(w * 0.5, -h * 0.44)
          ..lineTo(w * 0.56, -h * 0.34)
          ..lineTo(-w * 0.62, -h * 0.5)
          ..close(),
        _fill(AppTheme.coral),
      )
      ..drawPath(
        Path()
          ..moveTo(-w * 0.36, -h * 0.88)
          ..quadraticBezierTo(0, -h * 1.09, w * 0.36, -h * 0.88)
          ..lineTo(w * 0.4, -h * 0.72)
          ..lineTo(-w * 0.4, -h * 0.72)
          ..close(),
        _fill(Colors.white),
      );
  }
  canvas.drawCircle(
      Offset(0, -h * 0.89), h * 0.095, _fill(_skins[index % _skins.length]));
  if (index % 4 == 1) {
    _box(canvas, w * 0.55, -h * 0.22, w * 0.6, h * 0.2, 2, const Color(0xFF8A4A2C));
  }
  canvas.restore();
}

/// Highland landscape filling its box, with an optional [foreground] drawing
/// painted on top in the same coordinates.
class HighlandScene extends StatelessWidget {
  final DayTime time;
  final double? horizon;
  final Offset Function(Size size)? sun;
  final double? sunRadius;
  final int seed;

  /// Extra drawing over the landscape. [repaintKey] must change with its data.
  final void Function(Canvas canvas, Size size)? foreground;
  final Object? repaintKey;
  final String? semanticLabel;

  const HighlandScene({
    super.key,
    required this.time,
    this.horizon,
    this.sun,
    this.sunRadius,
    this.seed = 11,
    this.foreground,
    this.repaintKey,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final art = RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: _ScenePainter(this)),
    );
    if (semanticLabel == null) return ExcludeSemantics(child: art);
    return Semantics(
      container: true,
      image: true,
      label: semanticLabel,
      child: art,
    );
  }
}

class _ScenePainter extends CustomPainter {
  final HighlandScene s;
  const _ScenePainter(this.s);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    paintHighlands(canvas, size,
        time: s.time,
        horizon: s.horizon,
        sun: s.sun?.call(size),
        sunRadius: s.sunRadius,
        seed: s.seed);
    s.foreground?.call(canvas, size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScenePainter old) =>
      s.time != old.s.time ||
      s.horizon != old.s.horizon ||
      s.sunRadius != old.s.sunRadius ||
      s.seed != old.s.seed ||
      s.repaintKey != old.s.repaintKey;
}

/// Full-width woven band, [height] high, with as many diamonds as fit.
class TibebBand extends StatelessWidget {
  final double height;
  final Color background;
  final Color outer;
  final Color inner;

  const TibebBand({
    super.key,
    this.height = 14,
    this.background = AppTheme.brandTeal,
    this.outer = AppTheme.accentAmber,
    this.inner = AppTheme.coral,
  });

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: _TibebPainter(this)),
        ),
      );
}

class _TibebPainter extends CustomPainter {
  final TibebBand b;
  const _TibebPainter(this.b);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, _fill(b.background));
    final n = math.max(1, (size.width / size.height).round());
    final u = size.width / n;
    paintTibeb(canvas, Offset(0, (size.height - u) / 2), size.width, n,
        outer: b.outer, inner: b.inner);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TibebPainter old) =>
      b.background != old.b.background ||
      b.outer != old.b.outer ||
      b.inner != old.b.inner;
}

/// App bar in the sky colour of [time], so it joins the scene below it.
class HighlandAppBar extends StatelessWidget implements PreferredSizeWidget {
  final DayTime time;
  final Widget title;
  final List<Widget> actions;

  const HighlandAppBar({
    super.key,
    required this.time,
    required this.title,
    this.actions = const <Widget>[],
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
        backgroundColor: time.topColor,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontFamilyFallback: AppTheme.fontFamilyFallback,
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        elevation: 0,
        scrolledUnderElevation: 0,
        title: title,
        actions: actions,
      );
}

/// Scrolling page: a full-width landscape, then a rounded sheet with
/// [children] in a centred column of at most [maxContentWidth].
class HighlandPage extends StatelessWidget {
  final Widget scene;
  final double sceneHeight;

  /// Text or controls over the scene, in the same centred column.
  final Widget? overlay;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final double maxContentWidth;

  const HighlandPage({
    super.key,
    required this.scene,
    required this.sceneHeight,
    required this.children,
    this.overlay,
    this.onRefresh,
    this.maxContentWidth = 640,
  });

  Widget _column(Widget child) => Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxContentWidth),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      padding: const EdgeInsets.only(bottom: 28),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: sceneHeight,
          child: Stack(
            children: [
              Positioned.fill(child: scene),
              if (overlay != null) Positioned.fill(child: _column(overlay!)),
              const Positioned(
                left: 0,
                right: 0,
                bottom: -1,
                height: 28,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppTheme.canvasBg,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(28)),
                  ),
                ),
              ),
            ],
          ),
        ),
        for (final child in children) _column(child),
      ],
    );
    return ColoredBox(
      color: AppTheme.canvasBg,
      child: onRefresh == null
          ? list
          : RefreshIndicator(onRefresh: onRefresh!, child: list),
    );
  }
}
