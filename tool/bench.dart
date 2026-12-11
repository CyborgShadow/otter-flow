// ignore_for_file: avoid_print
// Generation speed and pair counts: dart run tool/bench.dart
import 'package:otter_flow/engine.dart';

void main() {
  for (var s = 5; s <= 10; s++) {
    for (var d = 0; d < 3; d++) {
      final sw = Stopwatch()..start();
      var worst = 0, pairs = 0;
      const n = 20;
      for (var i = 0; i < n; i++) {
        final t0 = sw.elapsedMilliseconds;
        pairs += freePuzzle(s, d, 1000 + i * 7919).pairs;
        worst = worst > sw.elapsedMilliseconds - t0 ? worst : sw.elapsedMilliseconds - t0;
      }
      print('${s}x$s ${difficultyNames[d]}: avg ${sw.elapsedMilliseconds / n}ms, worst ${worst}ms, ${pairs / n} pairs');
    }
  }
}
