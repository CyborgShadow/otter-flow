// Otter art as SVG text: sixteen otters, each with its own stream color and a
// little accessory, so pairs are easy to tell apart even without color.
// Plain Dart (no Flutter) so tools can render it too.
import 'dart:math' as math;

class OtterInfo {
  final String name, color, fur, acc;
  const OtterInfo(this.name, this.color, this.fur, this.acc);
}

const otters = <OtterInfo>[
  OtterInfo('Pebble', '#FF4D4D', 'brown', 'flower'),
  OtterInfo('Sunny', '#FFB000', 'golden', 'star'),
  OtterInfo('Kelp', '#1FAE6A', 'dark', 'leaf'),
  OtterInfo('Splash', '#2E7BFF', 'brown', 'goggles'),
  OtterInfo('Juniper', '#8A4FFF', 'golden', 'crown'),
  OtterInfo('Bubbles', '#FF6FB5', 'light', 'bow'),
  OtterInfo('Tide', '#00B8C4', 'dark', 'shell'),
  OtterInfo('Pippin', '#FF8A1F', 'light', 'beanie'),
  OtterInfo('Clover', '#7CC93A', 'brown', 'sprout'),
  OtterInfo('Marlo', '#C3197A', 'dark', 'glasses'),
  OtterInfo('Nimbus', '#5D6B8A', 'light', 'headphones'),
  OtterInfo('Coco', '#A8662E', 'light', 'bandana'),
  OtterInfo('Ripple', '#3FC6FF', 'brown', 'cap'),
  OtterInfo('Rosie', '#E0218A', 'light', 'heart'),
  OtterInfo('Biscuit', '#C9A100', 'dark', 'party'),
  OtterInfo('Willow', '#9B7BFF', 'brown', 'scarf'),
];

const _fur = {
  // fur, cream face, inner ear
  'brown': ['#8B5A3C', '#F6DFC3', '#5E3A26'],
  'dark': ['#5A3A2A', '#EED3B5', '#3A2419'],
  'golden': ['#B9824F', '#FFF0DA', '#7E5330'],
  'light': ['#C79B74', '#FFF6EA', '#8E6545'],
};
const _dk = '#24160F';

String _f(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

String _otterSvg(OtterInfo o, {bool happy = false, bool ring = true}) {
  final f = _fur[o.fur]!;
  final fur = f[0], cream = f[1], ear = f[2];
  final s = StringBuffer('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">');
  if (ring) s.write('<circle cx="50" cy="50" r="48" fill="${o.color}"/><circle cx="50" cy="50" r="48" fill="none" stroke="#000" stroke-opacity=".18" stroke-width="3"/>');
  // accessories that sit behind the head
  if (o.acc == 'headphones') s.write('<path d="M20 50 Q20 14 50 14 Q80 14 80 50" stroke="#2A2F45" stroke-width="6" fill="none"/>');
  // ears
  s.write('<circle cx="23" cy="36" r="8.5" fill="$fur"/><circle cx="77" cy="36" r="8.5" fill="$fur"/>');
  s.write('<circle cx="23.5" cy="36.5" r="4" fill="$ear"/><circle cx="76.5" cy="36.5" r="4" fill="$ear"/>');
  // head
  s.write('<ellipse cx="50" cy="55" rx="33" ry="30" fill="$fur"/>');
  // pale face and whisker pads
  s.write('<path d="M24 62 Q26 44 40 46 Q50 50 60 46 Q74 44 76 62 Q72 82 50 83 Q28 82 24 62Z" fill="$cream"/>');
  s.write('<circle cx="42" cy="66" r="9.5" fill="$cream"/><circle cx="58" cy="66" r="9.5" fill="$cream"/>');
  for (final x in [36.5, 40.5, 59.5, 63.5]) {
    s.write('<circle cx="${_f(x)}" cy="${x < 50 ? 68 : 68}" r="1.1" fill="$ear" opacity=".7"/>');
  }
  s.write('<circle cx="38.5" cy="64" r="1.1" fill="$ear" opacity=".7"/><circle cx="61.5" cy="64" r="1.1" fill="$ear" opacity=".7"/>');
  // whiskers
  s.write('<path d="M33 66 L18 63 M33 69 L18 71 M67 66 L82 63 M67 69 L82 71" stroke="$ear" stroke-width="1.3" stroke-linecap="round" opacity=".55"/>');
  // blush
  s.write('<ellipse cx="29" cy="60" rx="5" ry="3" fill="#FF8FA3" opacity="${happy ? '.75' : '.45'}"/><ellipse cx="71" cy="60" rx="5" ry="3" fill="#FF8FA3" opacity="${happy ? '.75' : '.45'}"/>');
  // eyes
  if (o.acc == 'goggles') {
    s.write('<g stroke="#1E3A8A" stroke-width="3"><circle cx="37" cy="49" r="8.5" fill="#BFE6FF"/><circle cx="63" cy="49" r="8.5" fill="#BFE6FF"/></g><path d="M45.5 49 H54.5 M28.5 47 L18 44 M71.5 47 L82 44" stroke="#1E3A8A" stroke-width="3"/>');
  }
  if (happy) {
    s.write('<path d="M32 50 Q37 44 42 50 M58 50 Q63 44 68 50" stroke="$_dk" stroke-width="3" fill="none" stroke-linecap="round"/>');
  } else {
    s.write('<circle cx="37" cy="49" r="4.4" fill="$_dk"/><circle cx="63" cy="49" r="4.4" fill="$_dk"/>');
    s.write('<circle cx="38.6" cy="47.4" r="1.6" fill="#fff"/><circle cx="64.6" cy="47.4" r="1.6" fill="#fff"/>');
  }
  if (o.acc == 'glasses') {
    s.write('<g fill="none" stroke="#2A1442" stroke-width="2.6"><circle cx="37" cy="49" r="7.5"/><circle cx="63" cy="49" r="7.5"/><path d="M44.5 49 H55.5"/></g>');
  }
  // nose and mouth
  s.write('<path d="M43.5 57 Q50 53.5 56.5 57 Q55 63 50 63.5 Q45 63 43.5 57Z" fill="$_dk"/><ellipse cx="48" cy="56.8" rx="2.2" ry="1.1" fill="#fff" opacity=".55"/>');
  if (happy) {
    s.write('<path d="M43 67 Q50 77 57 67 Q50 70 43 67Z" fill="#7A2E2E"/><path d="M46.5 70.5 Q50 75 53.5 70.5 Q50 72 46.5 70.5Z" fill="#FF7A8E"/>');
  } else {
    s.write('<path d="M43.5 67 Q47 70.5 50 67 Q53 70.5 56.5 67" stroke="$_dk" stroke-width="2" fill="none" stroke-linecap="round"/>');
  }
  // accessories
  switch (o.acc) {
    case 'flower':
      s.write('<g transform="translate(27 26)">');
      for (var p = 0; p < 5; p++) {
        final t = p * 1.2566;
        s.write('<circle cx="${(5.5 * math.cos(t)).toStringAsFixed(1)}" cy="${(5.5 * math.sin(t)).toStringAsFixed(1)}" r="4.8" fill="#FFF3F8"/>');
      }
      s.write('<circle r="3.4" fill="#FFD23F"/></g>');
    case 'star':
      s.write('<path d="M70 14 L73.5 22 L82 22.5 L75.5 28 L77.5 36.5 L70 32 L62.5 36.5 L64.5 28 L58 22.5 L66.5 22Z" fill="#FFE45C" stroke="#D99A00" stroke-width="1.6" stroke-linejoin="round"/>');
    case 'leaf':
      s.write('<path d="M50 29 Q37 18 46 4 Q60 14 50 29Z" fill="#57CC99" stroke="#2D9C6A" stroke-width="1.6"/><path d="M49.5 27 Q47 17 46.5 8" stroke="#2D9C6A" stroke-width="1.4" fill="none"/>');
    case 'crown':
      s.write('<path d="M36 30 L37 13 L44 21 L50 9 L56 21 L63 13 L64 30Z" fill="#FFD23F" stroke="#D99A00" stroke-width="2" stroke-linejoin="round"/><circle cx="50" cy="24" r="2.6" fill="#FF3D7F"/><circle cx="42" cy="26" r="1.8" fill="#3AB0FF"/><circle cx="58" cy="26" r="1.8" fill="#3AB0FF"/>');
    case 'bow':
      s.write('<g transform="translate(73 24) rotate(18)"><path d="M0 0 L-11 -8 L-11 8Z M0 0 L11 -8 L11 8Z" fill="#FFFFFF" stroke="#D81B60" stroke-width="2" stroke-linejoin="round"/><circle r="3.2" fill="#D81B60"/></g>');
    case 'shell':
      s.write('<g transform="translate(50 81)"><path d="M-10 4 Q-12 -10 0 -12 Q12 -10 10 4Z" fill="#FFD6E0" stroke="#E07A95" stroke-width="1.6" stroke-linejoin="round"/><path d="M0 -11 V3 M-5 -9 L-3 3 M5 -9 L3 3" stroke="#E07A95" stroke-width="1.3"/></g>');
    case 'beanie':
      s.write('<path d="M27 33 Q28 12 50 11 Q72 12 73 33Z" fill="#2E7BFF"/><path d="M31 22 H69 M28.5 28 H71.5" stroke="#9BE7FF" stroke-width="3"/><rect x="25" y="29" width="50" height="8" rx="4" fill="#1E4FBF"/><circle cx="50" cy="9" r="5.5" fill="#FFD23F"/>');
    case 'sprout':
      s.write('<path d="M50 27 V15" stroke="#2D9C6A" stroke-width="2.4" stroke-linecap="round"/><path d="M50 17 Q40 16 38 8 Q47 7 50 17Z M50 15 Q58 10 64 13 Q59 20 50 15Z" fill="#7BD389" stroke="#2D9C6A" stroke-width="1.4" stroke-linejoin="round"/>');
    case 'headphones':
      s.write('<rect x="13" y="42" width="11" height="20" rx="5" fill="#FF6FB5" stroke="#2A2F45" stroke-width="2.5"/><rect x="76" y="42" width="11" height="20" rx="5" fill="#FF6FB5" stroke="#2A2F45" stroke-width="2.5"/>');
    case 'bandana':
      s.write('<path d="M24 79 Q50 92 76 79 L64 94 Q50 99 36 94Z" fill="#3A86FF"/><circle cx="44" cy="90" r="1.6" fill="#fff"/><circle cx="55" cy="91" r="1.6" fill="#fff"/><circle cx="50" cy="95" r="1.4" fill="#fff"/>');
    case 'cap':
      s.write('<path d="M28 32 Q30 13 52 13 Q70 14 72 32Z" fill="#FFD23F"/><path d="M28 31 Q14 31 12 37 Q24 36 40 33Z" fill="#F2B705"/><circle cx="52" cy="13" r="2.6" fill="#F2B705"/>');
    case 'heart':
      s.write('<path d="M72 33 s-9-5.8-9-12.4a5 5 0 0 1 9-3.1a5 5 0 0 1 9 3.1c0 6.6-9 12.4-9 12.4z" fill="#FF3D7F" stroke="#FFFFFF" stroke-width="1.8"/>');
    case 'party':
      s.write('<path d="M38 27 L50 1 L62 27Z" fill="#8A4FFF"/><path d="M42 18 L58 18 M45.5 10 L54.5 10" stroke="#FFD23F" stroke-width="3"/><circle cx="50" cy="2.5" r="4" fill="#FF6FB5"/>');
    case 'scarf':
      s.write('<path d="M23 77 Q50 90 77 77 L77 85 Q50 98 23 85Z" fill="#FF9F1C"/><path d="M64 86 L70 99 L78 97 L72 84Z" fill="#FF9F1C"/><path d="M30 82 L30 89 M40 86 L40 93 M60 86 L60 93" stroke="#fff" stroke-width="2" opacity=".6"/>');
  }
  s.write('</svg>');
  return s.toString();
}

String otterSvg(int i, {bool happy = false, bool ring = true}) => _otterSvg(otters[i], happy: happy, ring: ring);

final List<String> otterSvgs = [for (final o in otters) _otterSvg(o)];
final List<String> happySvgs = [for (final o in otters) _otterSvg(o, happy: true)];

