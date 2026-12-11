import 'package:flutter/widgets.dart';

/// Lagoon colors, in light and dark versions.
class Pal {
  final Color bg, ink, soft, surf, panel, line, wave, pond, pool, poolEdge;
  const Pal(this.bg, this.ink, this.soft, this.surf, this.panel, this.line, this.wave, this.pond, this.pool, this.poolEdge);
  static const light = Pal(
    Color(0xFF7FDDEB), // bg: bright lagoon
    Color(0xFF13294B), // ink: deep water navy
    Color(0xFF3E5677), // soft
    Color(0xFFFFFCF5), // surf
    Color(0xFFF2FCFF), // panel
    Color(0xFF13294B), // line
    Color(0x59FFFFFF), // wave
    Color(0xFF13294B), // pond frame
    Color(0xFFFFF8EA), // pool (empty cell)
    Color(0xFFE9DCC4), // pool edge
  );
  static const dark = Pal(
    Color(0xFF0B1A33),
    Color(0xFFE8F6FF),
    Color(0xFFA9C2DF),
    Color(0xFF16294A),
    Color(0xFF12223F),
    Color(0xFF5FD4E6),
    Color(0x0FE8F6FF),
    Color(0xFF5FD4E6),
    Color(0xFF1A2D50),
    Color(0xFF243B63),
  );
  static Pal of(BuildContext c) => MediaQuery.platformBrightnessOf(c) == Brightness.dark ? dark : light;
}

const accent = Color(0xFFFF6B4A); // coral
const navy = Color(0xFF13294B);

TextStyle fredoka(double size, Color color, {double weight = 600, double height = 1.15}) => TextStyle(
      fontFamily: 'Fredoka',
      fontSize: size,
      color: color,
      height: height,
      fontVariations: [FontVariation('wght', weight)],
    );

TextStyle nunito(double size, Color color, {double weight = 700, double height = 1.4}) => TextStyle(
      fontFamily: 'Nunito',
      fontSize: size,
      color: color,
      height: height,
      fontVariations: [FontVariation('wght', weight)],
    );
