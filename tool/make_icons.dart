// Writes the app icon as SVG (rendered to PNGs by tool/render_icons.js).
// dart run tool/make_icons.dart
import 'dart:io';

import 'package:otter_flow/otter_svg.dart';

String icon({required bool maskable, required bool round}) {
  final o = otterSvg(0, happy: true, ring: false).replaceFirst('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">', '').replaceFirst('</svg>', '');
  final inset = maskable ? 'translate(25 30) scale(.5)' : 'translate(17 22) scale(.66)';
  final bg = round ? '<rect width="100" height="100" rx="22" fill="#7FDDEB"/>' : '<rect width="100" height="100" fill="#7FDDEB"/>';
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">$bg'
      // two streams flowing behind the otter
      '<path d="M-5 78 Q25 66 50 78 T105 76" stroke="#1E6FD9" stroke-width="15" fill="none" stroke-linecap="round"/>'
      '<path d="M-5 78 Q25 66 50 78 T105 76" stroke="#3FC6FF" stroke-width="10" fill="none" stroke-linecap="round"/>'
      '<path d="M-5 78 Q25 66 50 78 T105 76" stroke="#fff" stroke-opacity=".45" stroke-width="3" fill="none" stroke-linecap="round"/>'
      '<circle cx="22" cy="72" r="2" fill="#fff" opacity=".8"/><circle cx="72" cy="80" r="1.6" fill="#fff" opacity=".8"/>'
      '<circle cx="80" cy="18" r="5" fill="none" stroke="#fff" stroke-width="2" opacity=".7"/><circle cx="88" cy="30" r="3" fill="none" stroke="#fff" stroke-width="1.6" opacity=".7"/>'
      '<g transform="$inset">$o</g></svg>';
}

void main() {
  Directory('build/icons').createSync(recursive: true);
  File('build/icons/icon.svg').writeAsStringSync(icon(maskable: false, round: false));
  File('build/icons/icon-round.svg').writeAsStringSync(icon(maskable: false, round: true));
  File('build/icons/maskable.svg').writeAsStringSync(icon(maskable: true, round: false));
  // Android adaptive icon foreground: just the otter, inside the safe zone.
  final o = otterSvg(0, happy: true, ring: false).replaceFirst('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">', '').replaceFirst('</svg>', '');
  File('build/icons/foreground.svg')
      .writeAsStringSync('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><g transform="translate(27 27) scale(.46)">$o</g></svg>');
}
