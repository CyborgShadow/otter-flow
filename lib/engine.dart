// Otter Flow puzzle engine.
//
// The puzzle: a grid with pairs of matching otters. Join every pair with a
// stream that runs cell to cell (no diagonals), streams never cross, and
// together they fill every cell of the pond.
//
// Making a puzzle:
//  1. Draw one random path through every cell (a Hamiltonian path), shuffled
//     with "backbite" moves so it winds naturally.
//  2. Cut it into streams of at least three cells. The two ends of each piece
//     become an otter pair.
//  3. Solve the result with an exact solver that counts solutions. If there is
//     a second answer, split the stream where the two answers disagree (that
//     pins the stream down) and check again, until exactly one answer is left.
//
// Everything is driven by a seeded generator, so level 12 is the same puzzle on
// every phone, and the daily puzzle is the same for everybody that day.

import 'dart:math' as math;

const int _m32 = 0xffffffff;

int _imul(int a, int b) {
  a &= _m32;
  b &= _m32;
  final ah = (a >> 16) & 0xffff, al = a & 0xffff;
  final bh = (b >> 16) & 0xffff, bl = b & 0xffff;
  return ((al * bl) + ((((ah * bl) + (al * bh)) & 0xffff) << 16)) & _m32;
}

/// mulberry32: small seeded generator that gives identical numbers on native and web.
class Rng {
  int _a;
  Rng(int seed) : _a = seed & _m32;
  double next() {
    _a = (_a + 0x6D2B79F5) & _m32;
    var t = _imul(_a ^ (_a >> 15), 1 | _a);
    t = ((t + _imul(t ^ (t >> 7), 61 | t)) & _m32) ^ t;
    return ((t ^ (t >> 14)) & _m32) / 4294967296;
  }

  int ri(int k) => (next() * k).floor();
  void shuffle<T>(List<T> a) {
    for (var i = a.length - 1; i > 0; i--) {
      final j = ri(i + 1);
      final t = a[i];
      a[i] = a[j];
      a[j] = t;
    }
  }
}

/// A puzzle: grid size, the otter pairs and the one solution.
class Puzzle {
  final int w, h;

  /// ends[c] = (cell of first otter, cell of second otter) for pair c.
  final List<(int, int)> ends;

  /// paths[c] = every cell of stream c in order, from ends[c].$1 to ends[c].$2.
  final List<List<int>> paths;
  Puzzle(this.w, this.h, this.ends, this.paths);
  int get cells => w * h;
  int get pairs => ends.length;

  /// Which pair has an otter on this cell, or -1.
  late final List<int> endAt = () {
    final a = List<int>.filled(w * h, -1);
    for (var c = 0; c < ends.length; c++) {
      a[ends[c].$1] = c;
      a[ends[c].$2] = c;
    }
    return a;
  }();

  /// Which stream covers each cell in the solution.
  late final List<int> owner = () {
    final a = List<int>.filled(w * h, -1);
    for (var c = 0; c < paths.length; c++) {
      for (final i in paths[c]) {
        a[i] = c;
      }
    }
    return a;
  }();
}

List<int> neighbors(int w, int h, int i) {
  final r = i ~/ w, c = i % w;
  return [
    if (r > 0) i - w,
    if (c < w - 1) i + 1,
    if (r < h - 1) i + w,
    if (c > 0) i - 1,
  ];
}

bool adjacent(int w, int a, int b) {
  final d = (a - b).abs();
  return d == w || (d == 1 && a ~/ w == b ~/ w);
}

// ---------------------------------------------------------------------------
// 1. A random path through every cell.

List<int> hamiltonianPath(int w, int h, Rng r) {
  // Start from a zigzag, then reshape it with backbite moves.
  final p = <int>[];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      p.add(y * w + (y.isEven ? x : w - 1 - x));
    }
  }
  final pos = List<int>.filled(w * h, 0);
  for (var k = 0; k < p.length; k++) {
    pos[p[k]] = k;
  }
  void reverse(int a, int b) {
    while (a < b) {
      final t = p[a];
      p[a] = p[b];
      p[b] = t;
      pos[p[a]] = a;
      pos[p[b]] = b;
      a++;
      b--;
    }
  }

  final n = p.length, moves = n * n ~/ 2 + 400;
  for (var m = 0; m < moves; m++) {
    if (r.next() < .5) {
      // backbite at the front: the end jumps to a neighbor further along.
      final nb = neighbors(w, h, p[0]);
      final q = nb[r.ri(nb.length)];
      final k = pos[q];
      if (k == 1) continue;
      reverse(0, k - 1);
    } else {
      final nb = neighbors(w, h, p[n - 1]);
      final q = nb[r.ri(nb.length)];
      final k = pos[q];
      if (k == n - 2) continue;
      reverse(k + 1, n - 1);
    }
  }
  return p;
}

// ---------------------------------------------------------------------------
// 2. Cut into streams.

List<List<int>> cutPath(int w, List<int> p, int targetPairs, Rng r) {
  // Walk along the path and end a stream whenever going on would make it run
  // alongside itself. Streams that touch themselves are the usual reason a
  // puzzle has more than one answer, so this saves a lot of repair work.
  final n = p.length;
  final avg = n / targetPairs;
  final out = <List<int>>[];
  var cur = <int>[];
  for (var i = 0; i < n; i++) {
    final q = p[i];
    var touches = false;
    for (var j = 0; j < cur.length - 1; j++) {
      if (adjacent(w, cur[j], q)) {
        touches = true;
        break;
      }
    }
    final long = cur.length >= 3 && r.next() < (cur.length - avg * .8) / (avg * 2);
    if (cur.length >= 3 && (touches || long) && n - i >= 3) {
      out.add(cur);
      cur = <int>[];
    }
    cur.add(q);
  }
  if (cur.length < 3 && out.isNotEmpty) {
    out.last.addAll(cur);
  } else {
    out.add(cur);
  }
  return out;
}

// ---------------------------------------------------------------------------
// 3. Exact solver. Grows each stream from its first otter toward its partner,
// always working on the stream with the fewest choices, and prunes any state
// that leaves a cell, a stream or a patch of empty pond impossible to finish.

class SolveResult {
  final int count; // 0, 1 or 2 (2 means "at least two")
  final List<List<int>>? first, second;
  final int nodes;
  final bool gaveUp;
  SolveResult(this.count, this.first, this.second, this.nodes, this.gaveUp);
}

class Solver {
  final int w, h, n, k;
  final List<(int, int)> ends;
  final List<List<int>> nb;
  final List<int> grid; // color or -1
  final List<int> ha, hb; // the two growing ends of each stream
  final List<bool> done;
  final List<List<int>> ta, tb; // cells grown from each end
  int nodes = 0;
  final int maxNodes;
  final List<List<List<int>>> found = [];
  final int limit;
  final List<int> _comp;
  final List<int> _stack = [];
  final List<int> _mark;
  int _stamp = 0;

  Solver(this.w, this.h, this.ends, {this.limit = 2, this.maxNodes = 400000})
      : n = w * h,
        k = ends.length,
        nb = [for (var i = 0; i < w * h; i++) neighbors(w, h, i)],
        grid = List<int>.filled(w * h, -1),
        ha = [for (final e in ends) e.$1],
        hb = [for (final e in ends) e.$2],
        done = List<bool>.filled(ends.length, false),
        ta = [for (final e in ends) [e.$1]],
        tb = [for (final e in ends) [e.$2]],
        _comp = List<int>.filled(w * h, -1),
        _mark = List<int>.filled(w * h + 1, 0) {
    for (var c = 0; c < k; c++) {
      grid[ends[c].$1] = c;
      grid[ends[c].$2] = c;
    }
  }

  SolveResult run() {
    if (_ok()) _search();
    return SolveResult(found.length, found.isNotEmpty ? found[0] : null, found.length > 1 ? found[1] : null, nodes,
        nodes >= maxNodes);
  }

  bool _isHead(int q) {
    final g = grid[q];
    return g != -1 && !done[g] && (q == ha[g] || q == hb[g]);
  }

  bool _ok() {
    // Every empty cell needs two neighbors a stream can still come from.
    for (var i = 0; i < n; i++) {
      if (grid[i] != -1) continue;
      var free = 0;
      for (final q in nb[i]) {
        if (grid[q] == -1 || _isHead(q)) free++;
      }
      if (free < 2) return false;
    }
    // Label the empty patches of pond.
    for (var i = 0; i < n; i++) {
      _comp[i] = -1;
    }
    var nc = 0;
    for (var i = 0; i < n; i++) {
      if (grid[i] != -1 || _comp[i] != -1) continue;
      _comp[i] = nc;
      _stack.add(i);
      while (_stack.isNotEmpty) {
        final x = _stack.removeLast();
        for (final q in nb[x]) {
          if (grid[q] == -1 && _comp[q] == -1) {
            _comp[q] = nc;
            _stack.add(q);
          }
        }
      }
      nc++;
    }
    // Every unfinished stream must still be able to join up, and every patch
    // must be reachable by some stream that can pass through it.
    final served = List<bool>.filled(nc, false);
    for (var c = 0; c < k; c++) {
      if (done[c]) continue;
      final a = ha[c], b = hb[c];
      _stamp++;
      var reach = false;
      for (final q in nb[a]) {
        if (q == b) reach = true;
        if (grid[q] == -1) _mark[_comp[q]] = _stamp;
      }
      for (final q in nb[b]) {
        if (grid[q] == -1 && _mark[_comp[q]] == _stamp) {
          reach = true;
          served[_comp[q]] = true;
        }
      }
      if (!reach) return false;
    }
    for (var x = 0; x < nc; x++) {
      if (!served[x]) return false;
    }
    return true;
  }

  void _search() {
    if (found.length >= limit || nodes >= maxNodes) return;
    nodes++;
    // Work on the stream end with the fewest choices.
    var bc = -1, bs = 0, bcount = 99;
    for (var c = 0; c < k && bcount > 1; c++) {
      if (done[c]) continue;
      for (var side = 0; side < 2; side++) {
        final hd = side == 0 ? ha[c] : hb[c], other = side == 0 ? hb[c] : ha[c];
        var m = 0;
        for (final q in nb[hd]) {
          if (grid[q] == -1 || q == other) m++;
        }
        if (m == 0) return;
        if (m < bcount) {
          bcount = m;
          bc = c;
          bs = side;
        }
      }
    }
    if (bc == -1) {
      for (var i = 0; i < n; i++) {
        if (grid[i] == -1) return;
      }
      found.add([
        for (var c = 0; c < k; c++) [...ta[c], ...tb[c].reversed]
      ]);
      return;
    }
    final c = bc, hd = bs == 0 ? ha[c] : hb[c], other = bs == 0 ? hb[c] : ha[c];
    final tr = bs == 0 ? ta[c] : tb[c];
    for (final q in List<int>.of(nb[hd])) {
      if (q == other) {
        done[c] = true;
        if (_ok()) _search();
        done[c] = false;
      } else if (grid[q] == -1) {
        grid[q] = c;
        if (bs == 0) {
          ha[c] = q;
        } else {
          hb[c] = q;
        }
        tr.add(q);
        if (_ok()) _search();
        tr.removeLast();
        if (bs == 0) {
          ha[c] = hd;
        } else {
          hb[c] = hd;
        }
        grid[q] = -1;
      }
      if (found.length >= limit || nodes >= maxNodes) return;
    }
  }
}

SolveResult solve(int w, int h, List<(int, int)> ends, {int limit = 2, int maxNodes = 400000}) =>
    Solver(w, h, ends, limit: limit, maxNodes: maxNodes).run();

// ---------------------------------------------------------------------------
// Putting it together.

/// Pairs to aim for on a w×h board: roughly one per 8 to 10 cells.
int targetPairs(int w, int h, Rng r) {
  final n = w * h;
  final lo = (n / 10).round(), hi = (n / 8).round();
  return math.max(3, lo + r.ri(hi - lo + 1));
}


/// Make a puzzle with exactly one solution. Same seed, same puzzle.
/// Tries a few candidates and keeps the one with the fewest otter pairs
/// (fewer pairs means longer, twistier streams).
Puzzle generate(int w, int h, int seed, {int candidates = 3}) {
  final r = Rng(seed);
  final maxPairs = math.min(maxStreams, math.max(5, (w * h / 6).round() + 1));
  Puzzle? best;
  var got = 0;
  for (var attempt = 0; got < candidates && (best == null || attempt < 60); attempt++) {
    final hp = hamiltonianPath(w, h, r);
    var streams = cutPath(w, hp, targetPairs(w, h, r), r);
    if (streams.length > maxPairs) continue;
    for (var fix = 0; fix < 6; fix++) {
      final ends = [for (final s in streams) (s.first, s.last)];
      final res = solve(w, h, ends, maxNodes: 30000);
      if (res.gaveUp || res.count == 0) break;
      if (res.count == 1) {
        got++;
        if (best == null || ends.length < best.pairs) best = Puzzle(w, h, ends, res.first!);
        break;
      }
      if (streams.length >= maxPairs) break;
      // Split a stream where the other answer leaves it, which pins it down.
      final mine = streams;
      var alt = res.first!;
      if (_sameAll(alt, mine)) alt = res.second!;
      var split = false;
      final order = List<int>.generate(mine.length, (i) => i);
      r.shuffle(order);
      for (final c in order) {
        final a = mine[c], b = alt[c];
        if (_same(a, b) || a.length < 6) continue;
        var d = 0;
        while (d < a.length && d < b.length && a[d] == b[d]) {
          d++;
        }
        final cut = d.clamp(3, a.length - 3);
        streams = [...mine.sublist(0, c), a.sublist(0, cut), a.sublist(cut), ...mine.sublist(c + 1)];
        split = true;
        break;
      }
      if (!split) break;
    }
  }
  return best!;
}

/// There are sixteen otters, so never more than sixteen pairs.
const maxStreams = 16;

bool _sameAll(List<List<int>> a, List<List<int>> b) {
  for (var i = 0; i < a.length; i++) {
    if (!_same(a[i], b[i])) return false;
  }
  return true;
}

bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

// ---------------------------------------------------------------------------
// Levels.

/// Board size for a level number (1-based).
int levelSize(int level) {
  if (level <= 5) return 5;
  if (level <= 15) return 6;
  if (level <= 30) return 7;
  if (level <= 50) return 8;
  if (level <= 75) return 9;
  return 10;
}

const difficultyNames = ['Easy', 'Medium', 'Tricky'];

/// 0 easy, 1 medium, 2 tricky. Cycles so there is always a breather.
int levelDifficulty(int level) => const [0, 1, 0, 2, 1, 1, 2][level % 7];

/// How many unique candidates to compare. More candidates means we can pick
/// one with fewer, longer streams, which is harder.
int candidatesFor(int difficulty) => const [2, 8, 24][difficulty];

int levelSeed(int level) => 5003 + level * 7919;
int dailySeed(DateTime d) => (d.year * 10000 + d.month * 100 + d.day) * 31 + 17;

Puzzle levelPuzzle(int level) {
  final s = levelSize(level);
  return generate(s, s, levelSeed(level), candidates: candidatesFor(levelDifficulty(level)));
}

/// The daily puzzle: everyone gets the same 8×8 medium board each day.
Puzzle dailyPuzzle(DateTime d) => generate(8, 8, dailySeed(d), candidates: 8);

Puzzle freePuzzle(int size, int difficulty, int seed) =>
    generate(size, size, seed, candidates: candidatesFor(difficulty));
