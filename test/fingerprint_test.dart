// The same seed must give the same puzzle on every platform, or the daily puzzle
// would differ between a phone and the web. CI runs this on the VM and in Chrome.
import 'package:flutter_test/flutter_test.dart';
import 'package:otter_flow/engine.dart';

String fingerprint() {
  final b = StringBuffer();
  for (final l in [1, 7, 16, 33, 52, 77]) {
    b.write(levelPuzzle(l).paths.map((x) => x.join('.')).join('|'));
    b.write('/');
  }
  b.write(dailyPuzzle(DateTime(2027, 1, 1)).ends.map((e) => '${e.$1}-${e.$2}').join(','));
  return b.toString();
}

/// Small hash that stays exact in JavaScript numbers too.
int fnv(String s) {
  var h = 7;
  for (final c in s.codeUnits) {
    h = (h * 31 + c) % 1000000007;
  }
  return h;
}

void main() {
  test('puzzles are identical on every platform', () {
    expect(fnv(fingerprint()), expectedFingerprint);
  });
}

const expectedFingerprint = 676529786;
