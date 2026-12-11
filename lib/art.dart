// All art is vector and drawn in code.
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'otter_svg.dart';

export 'otter_svg.dart';

Color hex(String h) => Color(int.parse('FF${h.substring(1)}', radix: 16));

/// Stream colors, one per otter.
final streamColors = [for (final o in otters) hex(o.color)];

class Otter extends StatelessWidget {
  final int index;
  final double? size;
  final bool happy;
  const Otter(this.index, {super.key, this.size, this.happy = false});
  @override
  Widget build(BuildContext context) => SvgPicture.string(happy ? happySvgs[index] : otterSvgs[index],
      width: size, height: size, excludeFromSemantics: true);
}

const lilySvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><path d="M50 50 L92 38 A44 44 0 1 1 78 16Z" fill="#000"/></svg>';
const heartSvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 21s-8-5.2-8-11a4.5 4.5 0 0 1 8-2.8A4.5 4.5 0 0 1 20 10c0 5.8-8 11-8 11z" fill="#ff3d7f" stroke="#13294B" stroke-width="1.6"/></svg>';

/// Line icons (24×24, drawn with the current color).
const icons = <String, String>{
  'undo': '<path d="M9 14 4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/>',
  'hint': '<path d="M9 18h6M10 22h4M12 2a7 7 0 0 0-4 12.7V16h8v-1.3A7 7 0 0 0 12 2z"/>',
  'menu': '<path d="M4 7h16M4 12h16M4 17h16"/>',
  'close': '<path d="M6 6l12 12M18 6 6 18"/>',
  'grid': '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
  'restart': '<path d="M3 12a9 9 0 1 0 3-6.7L3 8"/><path d="M3 3v5h5"/>',
  'help': '<circle cx="12" cy="12" r="10"/><path d="M9.1 9a3 3 0 0 1 5.8 1c0 2-3 3-3 3M12 17h.01"/>',
  'stats': '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
  'share': '<circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/><path d="m8.6 13.5 6.8 4M15.4 6.5l-6.8 4"/>',
  'soundOn': '<path d="M11 5 6 9H3v6h3l5 4z" fill="#000"/><path d="M15.5 8.5a5 5 0 0 1 0 7M18.5 5.5a9 9 0 0 1 0 13"/>',
  'soundOff': '<path d="M11 5 6 9H3v6h3l5 4z" fill="#000"/><path d="m16 9 6 6M22 9l-6 6"/>',
};

class HeartIcon extends StatelessWidget {
  final double size;
  const HeartIcon({super.key, this.size = 22});
  @override
  Widget build(BuildContext context) =>
      SvgPicture.string(heartSvg, width: size, height: size, excludeFromSemantics: true);
}

class LineIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color color;
  final double stroke;
  const LineIcon(this.name, {super.key, this.size = 22, required this.color, this.stroke = 2.4});
  @override
  Widget build(BuildContext context) => SvgPicture.string(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="$stroke" stroke-linecap="round" stroke-linejoin="round">${icons[name]}</svg>',
        width: size,
        height: size,
        excludeFromSemantics: true,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
}
