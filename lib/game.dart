// Game rules and saved state. Everything is kept on this device only
// (one JSON blob: {S: current puzzle, O: options, P: progress}).
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'art.dart' show otters;
import 'audio/sound.dart';
import 'engine.dart';
import 'platform/platform.dart';

String fmt(num secs) {
  final t = secs.floor();
  final h = t ~/ 3600, m = (t ~/ 60) % 60, s = (t % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
String dayLabel(DateTime d) => '${_days[d.weekday - 1]}, ${_months[d.month - 1]} ${d.day}';

List<int> _ints(dynamic v) => (v as List).map((e) => (e as num).toInt()).toList();
List<List<int>> _paths(dynamic v) => (v as List).map(_ints).toList();
List<List<int>> _copy(List<List<int>> p) => [for (final x in p) List<int>.of(x)];

class PlayState {
  String kind; // level, daily, free
  int size, d;
  int? level;
  String? day;
  final List<(int, int)> ends;
  final List<List<int>> sol;
  List<List<int>> paths; // what the player has drawn, per otter pair
  int time, moves, hints;
  bool done;
  List<List<List<int>>> undo;

  PlayState({
    required this.kind,
    required this.size,
    required this.d,
    required this.ends,
    required this.sol,
    List<List<int>>? paths,
    this.level,
    this.day,
    this.time = 0,
    this.moves = 0,
    this.hints = 0,
    this.done = false,
    List<List<List<int>>>? undo,
  })  : paths = paths ?? [for (var c = 0; c < ends.length; c++) <int>[]],
        undo = undo ?? [];

  int get n => size * size;
  int get pairs => ends.length;

  late final List<int> endAt = () {
    final a = List<int>.filled(n, -1);
    for (var c = 0; c < ends.length; c++) {
      a[ends[c].$1] = c;
      a[ends[c].$2] = c;
    }
    return a;
  }();

  List<int> owner() {
    final a = List<int>.filled(n, -1);
    for (var c = 0; c < paths.length; c++) {
      for (final i in paths[c]) {
        a[i] = c;
      }
    }
    for (var c = 0; c < ends.length; c++) {
      a[ends[c].$1] = c;
      a[ends[c].$2] = c;
    }
    return a;
  }

  bool connected(int c) {
    final p = paths[c];
    if (p.length < 2) return false;
    final (a, b) = ends[c];
    return (p.first == a && p.last == b) || (p.first == b && p.last == a);
  }

  int get joined => [for (var c = 0; c < pairs; c++) if (connected(c)) c].length;

  /// Squares covered by a stream (an otter on its own does not count).
  int get filled => {for (final x in paths) if (x.length > 1) ...x}.length;

  bool get perfect => hints == 0 && moves <= pairs;

  Map<String, dynamic> toJson() => {
        'kind': kind, 'size': size, 'd': d, 'time': time, 'moves': moves, 'hints': hints, 'done': done,
        'ends': [for (final e in ends) [e.$1, e.$2]],
        'sol': sol, 'paths': paths,
        'undo': undo.length > 60 ? undo.sublist(undo.length - 60) : undo,
        if (level != null) 'L': level,
        if (day != null) 'day': day,
      };

  static PlayState? fromJson(dynamic j) {
    try {
      if (j is! Map || j['ends'] == null) return null;
      final ends = [for (final e in j['ends'] as List) (((e as List)[0] as num).toInt(), (e[1] as num).toInt())];
      return PlayState(
        kind: j['kind'] as String? ?? 'free',
        size: (j['size'] as num).toInt(),
        d: (j['d'] as num? ?? 0).toInt(),
        ends: ends,
        sol: _paths(j['sol']),
        paths: _paths(j['paths']),
        time: (j['time'] as num? ?? 0).floor(),
        moves: (j['moves'] as num? ?? 0).toInt(),
        hints: (j['hints'] as num? ?? 0).toInt(),
        done: j['done'] == true,
        undo: ((j['undo'] as List?) ?? []).map(_paths).toList(),
        level: (j['L'] as num?)?.toInt(),
        day: j['day'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

class Options {
  bool music = true, sfx = true, buzz = true;
  Map<String, dynamic> toJson() => {'music': music, 'sfx': sfx, 'buzz': buzz};
  void read(dynamic j) {
    if (j is! Map) return;
    music = j['music'] as bool? ?? music;
    sfx = j['sfx'] as bool? ?? sfx;
    buzz = j['buzz'] as bool? ?? buzz;
  }
}

class Progress {
  int level = 1, wins = 0, streak = 0, perfects = 0;
  Map<String, int> daily = {}, best = {};
  List<int> friends = List.filled(otters.length, 0);
  Map<String, dynamic> toJson() => {
        'level': level, 'daily': daily, 'best': best, 'wins': wins, 'friends': friends, 'streak': streak,
        'perfects': perfects,
      };
  void read(dynamic j) {
    if (j is! Map) return;
    Map<String, int> m(dynamic v) =>
        v is Map ? v.map((k, x) => MapEntry(k.toString(), (x as num).floor())) : <String, int>{};
    level = (j['level'] as num? ?? 1).toInt();
    wins = (j['wins'] as num? ?? 0).toInt();
    streak = (j['streak'] as num? ?? 0).toInt();
    perfects = (j['perfects'] as num? ?? 0).toInt();
    daily = m(j['daily']);
    best = m(j['best']);
    final f = j['friends'];
    if (f is List) friends = [for (var k = 0; k < otters.length; k++) k < f.length ? (f[k] as num).toInt() : 0];
  }
}

enum Sheet { none, start, drawer, menu, how, win, stats }

/// Something the board should animate once.
class BoardFx {
  final String kind; // join, hint
  final int color;
  final int id;
  BoardFx(this.kind, this.color, this.id);
}

const _cheer = [
  'Paws held!',
  'Those two are floating together now.',
  'Splashy!',
  'Another pair reunited.',
  'Otterly lovely.',
  'Smooth stream.',
];

class Game extends ChangeNotifier {
  PlayState? s;
  final o = Options();
  var p = Progress();
  final sound = Sound();
  Sheet sheet = Sheet.start;
  String msg = 'Drag from an otter to its twin.';
  int mascot = 0;
  int mascotPulse = 0;
  bool mascotBad = false;
  int winPulse = 0, confettiPulse = 0;
  final fx = <BoardFx>[];
  int _fxId = 0;
  String unlock = '', winBest = '', nextLabel = '';
  bool winRecord = false, winPerfect = false;
  ({int n, int d}) pick = (n: 6, d: 0);
  bool appActive = true;
  Timer? _clock;
  final _rnd = math.Random();

  Future<void> load() async {
    dynamic d;
    try {
      final raw = await loadSave();
      if (raw != null) d = jsonDecode(raw);
    } catch (_) {}
    if (d is Map) {
      o.read(d['O']);
      p.read(d['P']);
    }
    sound.music = o.music;
    sound.sfx = o.sfx;
    final st = d is Map ? PlayState.fromJson(d['S']) : null;
    if (st != null) {
      s = st;
      msg = st.done ? 'Solved! Tap New puzzle for another.' : 'Welcome back. Your otters waited right here.';
    } else {
      _newPuzzle('level', level: p.level);
    }
    sheet = Sheet.start;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tickClock());
    notifyListeners();
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void save() {
    try {
      writeSave(jsonEncode({'S': s?.toJson(), 'O': o.toJson(), 'P': p.toJson()}));
    } catch (_) {}
  }

  void _tickClock() {
    final st = s;
    if (st == null || st.done || !appActive || sheet != Sheet.none) return;
    st.time++;
    if (st.time % 5 == 0) save();
    notifyListeners();
  }

  void lifecycle(bool active) {
    appActive = active;
    sound.suspend(!active);
    if (!active) save();
  }

  void say(String t) {
    msg = t;
    notifyListeners();
  }

  void react(int otter, {bool bad = false}) {
    mascot = otter;
    mascotBad = bad;
    mascotPulse++;
  }

  void play(String name, [int arg = 0]) => sound.play(name, arg);
  void vibrate(String kind) {
    if (o.buzz) buzz(kind);
  }

  void click() {
    play('click');
    vibrate('tap');
  }

  bool get soundOn => o.music || o.sfx;
  void toggleSound() {
    final on = !soundOn;
    o.music = on;
    o.sfx = on;
    sound.sfx = on;
    sound.start();
    sound.setMusic(on);
    if (on) play('click');
    save();
    notifyListeners();
  }

  void setOption(String k, bool v) {
    switch (k) {
      case 'music':
        o.music = v;
        sound.start();
        sound.setMusic(v);
      case 'sfx':
        o.sfx = v;
        sound.sfx = v;
      case 'buzz':
        o.buzz = v;
    }
    click();
    save();
    notifyListeners();
  }

  void playPressed() {
    sound.start();
    sound.setMusic(o.music);
    click();
    sheet = Sheet.none;
    if (p.wins == 0 && (s?.moves ?? 0) == 0) sheet = Sheet.how;
    notifyListeners();
  }

  /// Back to the start screen from the pond. The puzzle stays as it is (the clock
  /// pauses while a sheet is open) and Play picks it up again.
  void goHome() {
    click();
    save();
    sheet = Sheet.start;
    notifyListeners();
  }

  void open(Sheet sh) {
    sheet = sh;
    notifyListeners();
  }

  void close() {
    sheet = Sheet.none;
    notifyListeners();
  }

  // ---------------------------------------------------------------- puzzles

  void _newPuzzle(String kind, {int? level, int? n, int? d, int? seed}) {
    Puzzle pz;
    String? day;
    int size, diff;
    if (kind == 'level') {
      size = levelSize(level!);
      diff = levelDifficulty(level);
      pz = levelPuzzle(level);
    } else if (kind == 'daily') {
      final t = DateTime.now();
      size = 8;
      diff = 1;
      day = dayKey(t);
      pz = dailyPuzzle(t);
    } else {
      size = n!;
      diff = d!;
      pz = freePuzzle(size, diff, seed ?? _rnd.nextInt(1 << 30));
    }
    s = PlayState(kind: kind, size: size, d: diff, ends: pz.ends, sol: pz.paths, level: level, day: day);
    fx.clear();
    msg = 'Drag from an otter to its twin.';
  }

  void startPuzzle(String kind, {int? level, int? n, int? d}) {
    sheet = Sheet.none;
    _newPuzzle(kind, level: level, n: n, d: d);
    click();
    save();
    notifyListeners();
  }

  void startLevel() => startPuzzle('level', level: p.level);
  void startDaily() => startPuzzle('daily');
  void startFree() => startPuzzle('free', n: pick.n, d: pick.d);
  void setPick({int? n, int? d}) {
    pick = (n: n ?? pick.n, d: d ?? pick.d);
    click();
    notifyListeners();
  }

  void next() {
    final st = s!;
    st.kind == 'free' ? startPuzzle('free', n: st.size, d: st.d) : startLevel();
  }

  void restart() {
    final st = s;
    if (st == null) return;
    if (st.paths.any((x) => x.isNotEmpty)) _push();
    st.paths = [for (var c = 0; c < st.pairs; c++) <int>[]];
    st.done = false;
    st.moves = 0;
    st.hints = 0;
    st.time = 0;
    st.undo.clear();
    msg = 'Fresh water. Drag from an otter to its twin.';
    sheet = Sheet.none;
    click();
    save();
    notifyListeners();
  }

  bool get playable => s != null && !s!.done;

  void _push() {
    final st = s!;
    st.undo.add(_copy(st.paths));
    if (st.undo.length > 200) st.undo.removeAt(0);
  }

  void undo() {
    final st = s;
    if (st == null || st.done || st.undo.isEmpty) {
      if (st != null && !st.done) say('Nothing to undo yet.');
      return;
    }
    st.paths = st.undo.removeLast();
    play('undo');
    vibrate('tap');
    msg = 'Took that back.';
    save();
    notifyListeners();
  }

  void _fx(String kind, int c) {
    fx.add(BoardFx(kind, c, ++_fxId));
    final id = _fxId;
    Future.delayed(const Duration(milliseconds: 1100), () {
      fx.removeWhere((f) => f.id == id);
      notifyListeners();
    });
  }

  // ---------------------------------------------------------------- drawing

  int _active = -1;
  List<List<int>>? _snap;
  List<int> _draft = [];

  /// The pair currently being drawn, or -1.
  int get drawing => _active;

  /// Cells where the drag started a stream (for the board's highlight).
  int? get drawHead => _active == -1 || _draft.isEmpty ? null : _draft.last;

  void dragStart(int cell) {
    final st = s;
    if (st == null || st.done) return;
    final e = st.endAt[cell];
    final own = st.owner()[cell];
    if (e >= 0) {
      _active = e;
      _draft = [cell];
    } else if (own >= 0) {
      _active = own;
      final path = st.paths[own];
      _draft = path.sublist(0, path.indexOf(cell) + 1);
    } else {
      return;
    }
    _snap = _copy(st.paths);
    _apply();
    play('drip', _draft.length);
    vibrate('tap');
    notifyListeners();
  }

  bool _complete(List<int> d, int c) {
    if (d.length < 2) return false;
    final (a, b) = s!.ends[c];
    return (d.first == a && d.last == b) || (d.first == b && d.last == a);
  }

  /// Steps toward [cell] one square at a time (fast swipes skip squares).
  void dragTo(int cell) {
    final st = s;
    if (st == null || _active == -1 || _draft.isEmpty) return;
    final w = st.size;
    var changed = false;
    for (var guard = 0; guard < 40; guard++) {
      final head = _draft.last;
      if (head == cell) break;
      final hr = head ~/ w, hc = head % w, tr = cell ~/ w, tc = cell % w;
      final dr = tr - hr, dc = tc - hc;
      final q = dr.abs() >= dc.abs() ? head + w * dr.sign : head + dc.sign;
      final r = _step(q);
      if (r == 0) break;
      changed = true;
    }
    if (changed) {
      _apply();
      notifyListeners();
    }
  }

  /// 0 blocked, 1 moved.
  int _step(int q) {
    final st = s!, c = _active;
    final at = _draft.indexOf(q);
    if (at >= 0) {
      _draft = _draft.sublist(0, at + 1);
      play('drip', _draft.length);
      return 1;
    }
    if (_complete(_draft, c)) return 0;
    final e = st.endAt[q];
    if (e >= 0 && e != c) return 0;
    final before = _snap![c];
    _draft.add(q);
    if (e == c) {
      play('join', c);
      vibrate('place');
      final was = before.length > 1 && _complete(before, c);
      if (!was) {
        react(c);
        msg = _cheer[_rnd.nextInt(_cheer.length)];
      }
      _fx('join', c);
    } else {
      // crossing another stream cuts it
      final o = st.owner()[q];
      if (o >= 0 && o != c) {
        play('cut');
        vibrate('tap');
      } else {
        play('drip', _draft.length);
        vibrate('tick');
      }
    }
    return 1;
  }

  /// Rebuild every stream from the snapshot: the stream being drawn wins any
  /// square it covers, and other streams are cut back to just before it.
  /// Backing out of a square brings the cut stream back.
  void _apply() {
    final st = s!, c = _active, snap = _snap!;
    final taken = _draft.toSet();
    st.paths = [
      for (var k = 0; k < st.pairs; k++)
        if (k == c)
          List<int>.of(_draft)
        else
          () {
            final x = snap[k];
            final cut = x.indexWhere(taken.contains);
            return cut < 0 ? List<int>.of(x) : x.sublist(0, cut);
          }()
    ];
  }

  void dragEnd() {
    final st = s;
    if (st == null || _active == -1) return;
    final snap = _snap!;
    final c = _active;
    _active = -1;
    _snap = null;
    // A single square on its own is not a stream.
    if (st.paths[c].length == 1) st.paths[c] = [];
    var changed = false;
    for (var k = 0; k < st.pairs; k++) {
      if (st.paths[k].join(',') != snap[k].join(',')) changed = true;
    }
    if (changed) {
      st.undo.add(snap);
      if (st.undo.length > 200) st.undo.removeAt(0);
      st.moves++;
    }
    _check();
  }

  void _check() {
    final st = s!;
    final joined = st.joined, filled = st.filled;
    if (joined == st.pairs && filled == st.n) {
      _win();
    } else if (joined == st.pairs) {
      msg = 'Every otter is holding paws, but some pools are still dry. Fill every square.';
      play('dry');
      react(st.pairs > 1 ? 1 : 0, bad: true);
    }
    save();
    notifyListeners();
  }

  void _win() {
    final st = s!;
    st.done = true;
    final k = '${st.size}-${st.d}', t = st.time;
    p.wins++;
    winPerfect = st.perfect;
    if (winPerfect) p.perfects++;
    winRecord = p.best[k] == null || t < p.best[k]!;
    if (winRecord) p.best[k] = t;
    for (var c = 0; c < st.pairs; c++) {
      p.friends[c]++;
    }
    unlock = '';
    if (st.kind == 'level' && st.level! >= p.level) {
      p.level = st.level! + 1;
      final nx = levelSize(p.level);
      if (nx > st.size) unlock = 'New: $nx×$nx ponds unlocked!';
    }
    if (st.kind == 'daily' && p.daily[st.day] == null) {
      final y = DateTime.now().subtract(const Duration(days: 1));
      p.streak = p.daily[dayKey(y)] != null ? p.streak + 1 : 1;
      unlock = p.streak > 1 ? '${p.streak}-day streak!' : '';
    }
    if (st.kind == 'daily') p.daily[st.day!] = math.min(t, p.daily[st.day] ?? t);
    final name = '${st.size}×${st.size} ${difficultyNames[st.d]}';
    winBest = winRecord ? 'Best $name time so far!' : 'Best $name time is ${fmt(p.best[k]!)}.';
    nextLabel = st.kind == 'level' ? 'Level ${p.level}' : st.kind == 'daily' ? 'Back to Level ${p.level}' : 'Another one';
    msg = 'Solved! Every otter is floating with its twin.';
    react(0);
    play('win');
    vibrate('win');
    winPulse++;
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (s == st && st.done) {
        sheet = Sheet.win;
        confettiPulse++;
        if (unlock.isNotEmpty) play('level');
        notifyListeners();
      }
    });
  }

  String get modeLabel {
    final st = s;
    if (st == null) return '';
    return st.kind == 'level'
        ? 'Level ${st.level} · ${st.size}×${st.size}'
        : st.kind == 'daily'
            ? 'Daily · ${st.size}×${st.size}'
            : '${st.size}×${st.size} ${difficultyNames[st.d]}';
  }

  String get shareText {
    final st = s!;
    return 'I solved Otter Flow $modeLabel in ${fmt(st.time)}${st.perfect ? ', perfect!' : ''} 🦦';
  }

  // ---------------------------------------------------------------- hints

  void hint() {
    final st = s;
    if (st == null || st.done) return;
    // First fix a stream that has wandered off the answer, otherwise lay down
    // the next missing one. Shortest first: those are the easiest to see.
    bool matches(int c) {
      final a = st.paths[c], b = st.sol[c];
      if (a.length > b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i] && a[i] != b[b.length - 1 - i]) return false;
      }
      // must follow the answer from one end
      final fwd = [for (var i = 0; i < a.length; i++) b[i]].join(',') == a.join(',');
      final back = [for (var i = 0; i < a.length; i++) b[b.length - 1 - i]].join(',') == a.join(',');
      return fwd || back;
    }

    final order = List<int>.generate(st.pairs, (c) => c)..sort((x, y) => st.sol[x].length - st.sol[y].length);
    int? pick;
    for (final c in order) {
      if (!st.connected(c) && st.paths[c].isNotEmpty && !matches(c)) {
        pick = c;
        break;
      }
    }
    if (pick == null) {
      for (final c in order) {
        if (st.connected(c) && st.paths[c].join(',') != st.sol[c].join(',') &&
            st.paths[c].reversed.join(',') != st.sol[c].join(',')) {
          pick = c;
          break;
        }
      }
    }
    if (pick == null) {
      for (final c in order) {
        if (!st.connected(c)) {
          pick = c;
          break;
        }
      }
    }
    if (pick == null) {
      say('Every stream already matches the answer. Fill the last dry pools.');
      return;
    }
    _push();
    final c = pick, line = st.sol[c], taken = line.toSet();
    st.paths = [
      for (var k = 0; k < st.pairs; k++)
        if (k == c)
          List<int>.of(line)
        else
          () {
            final x = st.paths[k];
            final cut = x.indexWhere(taken.contains);
            return cut < 0 ? x : x.sublist(0, cut);
          }()
    ];
    st.hints++;
    msg = '${otters[c].name} found the way. Follow the ${otters[c].name} stream.';
    react(c);
    play('hint');
    vibrate('place');
    _fx('hint', c);
    _check();
  }

  void resetProgress() {
    p = Progress();
    _newPuzzle('level', level: 1);
    sheet = Sheet.none;
    save();
    notifyListeners();
  }
}
