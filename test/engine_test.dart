import 'package:flutter_test/flutter_test.dart';
import 'package:otter_flow/engine.dart';

void checkValid(Puzzle p) {
  final seen = List<int>.filled(p.cells, 0);
  for (var c = 0; c < p.pairs; c++) {
    final path = p.paths[c];
    expect(path.first, p.ends[c].$1);
    expect(path.last, p.ends[c].$2);
    expect(path.length, greaterThanOrEqualTo(3));
    for (var k = 0; k < path.length; k++) {
      seen[path[k]]++;
      if (k > 0) expect(adjacent(p.w, path[k - 1], path[k]), isTrue);
    }
  }
  expect(seen.every((v) => v == 1), isTrue, reason: 'every square covered exactly once');
}

void main() {
  test('every board size makes valid puzzles with exactly one answer', () {
    for (var s = 5; s <= 10; s++) {
      for (var d = 0; d < 3; d++) {
        for (var i = 0; i < 4; i++) {
          final p = freePuzzle(s, d, 77 + i * 1013 + s * 7 + d);
          checkValid(p);
          expect(p.pairs, lessThanOrEqualTo(maxStreams));
          // an independent, much longer search agrees there is only one answer
          final r = solve(s, s, p.ends, maxNodes: 3000000);
          expect(r.gaveUp, isFalse);
          expect(r.count, 1, reason: '$s×$s d$d #$i');
        }
      }
    }
  });

  test('same seed, same puzzle (levels and daily are shared by everyone)', () {
    for (final l in [1, 9, 20, 40, 60, 80]) {
      final a = levelPuzzle(l), b = levelPuzzle(l);
      expect(a.ends, b.ends);
      expect(a.paths, b.paths);
    }
    final day = DateTime(2026, 12, 11);
    expect(dailyPuzzle(day).ends, dailyPuzzle(day).ends);
  });

  test('solver finds both answers of an ambiguous board', () {
    // 2×... a 4×4 with two pairs in opposite corners has many fillings
    final r = solve(4, 4, [(0, 3), (12, 15)]);
    expect(r.count, 2);
  });

  test('solver counts agree with brute force on small random boards', () {
    final r = Rng(99);
    var checked = 0;
    for (var t = 0; t < 400; t++) {
      final w = 4 + r.ri(2), h = 4;
      final cells = List<int>.generate(w * h, (i) => i);
      r.shuffle(cells);
      final k = 2 + r.ri(3);
      final ends = [for (var c = 0; c < k; c++) (cells[2 * c], cells[2 * c + 1])];
      final brute = bruteCount(w, h, ends);
      final fast = solve(w, h, ends, limit: 1000000, maxNodes: 1 << 30).count;
      expect(fast, brute, reason: 'ends $ends on $w×$h');
      if (brute > 0) checked++;
    }
    expect(checked, greaterThan(10));
  });

  test('first 100 levels generate quickly', () {
    final sw = Stopwatch()..start();
    for (var l = 1; l <= 100; l++) {
      checkValid(levelPuzzle(l));
    }
    expect(sw.elapsedMilliseconds, lessThan(20000));
  });
}

/// Plain brute force: try every route for every stream, count full fillings.
int bruteCount(int w, int h, List<(int, int)> ends) {
  final n = w * h, grid = List<int>.filled(n, -1);
  for (var c = 0; c < ends.length; c++) {
    grid[ends[c].$1] = c;
    grid[ends[c].$2] = c;
  }
  var count = 0;
  void route(int c, int at) {
    if (c == ends.length) {
      if (!grid.contains(-1)) count++;
      return;
    }
    for (final q in neighbors(w, h, at)) {
      if (q == ends[c].$2) {
        route(c + 1, c + 1 < ends.length ? ends[c + 1].$1 : -1);
      } else if (grid[q] == -1) {
        grid[q] = c;
        route(c, q);
        grid[q] = -1;
      }
    }
  }

  route(0, ends[0].$1);
  return count;
}

