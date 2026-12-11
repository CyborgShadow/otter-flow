// Every sound in Otter Flow is made from scratch in code (no audio files):
// notes are rendered to samples once, then played through the platform backend.
import 'dart:math' as math;
import 'dart:typed_data';

import '../engine.dart' show Rng;

const int sampleRate = 32000;
const double beat = 60 / 84;
double mf(num m) => 440 * math.pow(2, (m - 69) / 12).toDouble();

/// D major pentatonic, low to high.
const penta = [62, 64, 66, 69, 71, 74, 76, 78, 81, 83, 86];

/// RBJ biquad, the same filter shapes Web Audio uses.
class _Biquad {
  double b0 = 1, b1 = 0, b2 = 0, a1 = 0, a2 = 0, x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  _Biquad.lowpass(double f, [double q = 0.8]) {
    final w = 2 * math.pi * f / sampleRate, al = math.sin(w) / (2 * q), c = math.cos(w), a0 = 1 + al;
    b0 = (1 - c) / 2 / a0;
    b1 = (1 - c) / a0;
    b2 = b0;
    a1 = -2 * c / a0;
    a2 = (1 - al) / a0;
  }
  _Biquad.bandpass(double f, double q) {
    final w = 2 * math.pi * f / sampleRate, al = math.sin(w) / (2 * q), c = math.cos(w), a0 = 1 + al;
    b0 = al / a0;
    b1 = 0;
    b2 = -al / a0;
    a1 = -2 * c / a0;
    a2 = (1 - al) / a0;
  }
  double run(double x) {
    final y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
    x2 = x1;
    x1 = x;
    y2 = y1;
    y1 = y;
    return y;
  }
}

/// A mix being rendered: a dry bus, an echo send and a reverb send.
class Mix {
  final Float32List dry, echo, verb;
  Mix(double seconds)
      : dry = Float32List((seconds * sampleRate).ceil()),
        echo = Float32List((seconds * sampleRate).ceil()),
        verb = Float32List((seconds * sampleRate).ceil());
  int get length => dry.length;

  /// One note, mirroring the web game's tone(): exponential attack and decay,
  /// optional pitch glide, optional low or band pass filter.
  void tone(double f, double t, double d,
      {String type = 'sine',
      double? from,
      double glide = .06,
      double? to,
      double a = .008,
      double v = .3,
      double? lp,
      bool bp = false,
      double q = 1,
      bool echoSend = false,
      double verbSend = .25}) {
    final start = (t * sampleRate).round(), len = ((d + .05) * sampleRate).round();
    final filter = lp == null ? null : (bp ? _Biquad.bandpass(lp, q) : _Biquad.lowpass(lp));
    var phase = 0.0;
    for (var k = 0; k < len; k++) {
      final idx = start + k;
      if (idx >= length) break;
      final s = k / sampleRate;
      // pitch
      double fr;
      if (from != null && s < glide) {
        fr = from * math.pow(f / from, s / glide);
      } else if (to != null) {
        final t0 = from != null ? glide : 0.0, t1 = d * .8;
        fr = s >= t1 ? to : f * math.pow(to / f, (s - t0) / (t1 - t0));
      } else {
        fr = f;
      }
      phase += fr / sampleRate;
      phase -= phase.floorToDouble();
      double w;
      switch (type) {
        case 'triangle':
          w = 1 - 4 * (phase - .5).abs();
        case 'sawtooth':
          w = 2 * phase - 1;
        default:
          w = math.sin(2 * math.pi * phase);
      }
      // gain envelope: .0001 -> v over a, then -> .0001 at d
      double g;
      if (s < a) {
        g = .0001 * math.pow(v / .0001, s / a);
      } else if (s < d) {
        g = v * math.pow(.0001 / v, (s - a) / (d - a));
      } else {
        g = 0;
      }
      var y = w * g;
      if (filter != null) y = filter.run(y);
      dry[idx] += y;
      verb[idx] += y * verbSend;
      if (echoSend) echo[idx] += y;
    }
  }

  /// Short filtered noise click (paw taps).
  void tick(double freq, double v, double t, math.Random rnd) {
    final start = (t * sampleRate).round(), len = (.08 * sampleRate).round();
    final f = _Biquad.bandpass(freq, 4);
    for (var k = 0; k < len && start + k < length; k++) {
      final s = k / sampleRate;
      final g = s < .06 ? v * math.pow(.0001 / v, s / .06) : 0.0;
      final y = f.run((rnd.nextDouble() * 2 - 1) * g);
      dry[start + k] += y;
      verb[start + k] += y * .18;
    }
  }

  /// Echo (delay with filtered feedback) and reverb, then a gentle limiter.
  Float32List finish({double gain = 1, bool wrap = false, int loopLen = 0, double echoBeat = beat}) {
    final out = Float32List(length);
    // echo: delay 0.75 beat, feedback .35 through a 1800 Hz low pass
    final dl = (echoBeat * .75 * sampleRate).round();
    final buf = Float32List(dl);
    final lpf = _Biquad.lowpass(1800);
    var p = 0;
    for (var i = 0; i < length; i++) {
      final delayed = buf[p];
      final y = lpf.run(delayed);
      buf[p] = echo[i] + y * .35;
      p = (p + 1) % dl;
      out[i] = dry[i] + y;
      verb[i] += y * .5;
    }
    // reverb: Schroeder (4 combs, 2 allpasses), about a 2.5 s tail
    const combs = [1557, 1617, 1491, 1422];
    const fb = [.84, .83, .85, .82];
    final rev = Float32List(length);
    for (var c = 0; c < combs.length; c++) {
      final n = (combs[c] * sampleRate / 44100).round();
      final cb = Float32List(n);
      var lp = 0.0;
      var j = 0;
      for (var i = 0; i < length; i++) {
        final y = cb[j];
        lp = y * .7 + lp * .3;
        cb[j] = verb[i] + lp * fb[c];
        j = (j + 1) % n;
        rev[i] += y * .25;
      }
    }
    for (final ap in const [556, 225]) {
      final n = (ap * sampleRate / 44100).round();
      final ab = Float32List(n);
      var j = 0;
      for (var i = 0; i < length; i++) {
        final bo = ab[j];
        final x = rev[i];
        ab[j] = x + bo * .5;
        rev[i] = bo - x * .5;
        j = (j + 1) % n;
      }
    }
    for (var i = 0; i < length; i++) {
      out[i] += rev[i] * .6;
    }
    if (wrap && loopLen > 0) {
      for (var i = loopLen; i < length; i++) {
        out[i % loopLen] += out[i];
      }
    }
    final n = wrap && loopLen > 0 ? loopLen : length;
    final res = Float32List(n);
    for (var i = 0; i < n; i++) {
      final x = out[i] * gain;
      res[i] = x / (1 + x.abs() * .6); // soft limiter, like the compressor on the web
    }
    return res;
  }
}

/// All sound effects, rendered once. Lists hold variants (picked by pitch step or color).
Map<String, List<Float32List>> renderSfx() {
  final out = <String, List<Float32List>>{};
  Float32List one(double secs, void Function(Mix m) f) {
    final m = Mix(secs);
    f(m);
    return m.finish(gain: .7);
  }

  // A water drop: a quick upward "bloop", climbing the scale as a stream grows.
  out['drip'] = [
    for (var k = 0; k < penta.length; k++)
      one(.6, (m) {
        final f = mf(penta[k] + 12);
        m.tone(f, 0, .11, from: f * .55, glide: .045, v: .16, verbSend: .3);
      })
  ];
  // Two otters join paws: bubbly rising triad and a tiny squeak.
  out['join'] = [
    for (var k = 0; k < 4; k++)
      one(1.6, (m) {
        final root = 74 + [0, 2, 4, 7][k];
        for (var i = 0; i < 3; i++) {
          final n = root + [0, 4, 7][i];
          m.tone(mf(n), i * .06, .45, from: mf(n) * .8, glide: .03, v: .2, echoSend: true);
        }
        m.tone(mf(root + 24), .2, .09, type: 'sawtooth', from: mf(root + 19), glide: .06, v: .05, lp: 3200, bp: true, q: 4);
      })
  ];
  out['cut'] = [one(.5, (m) => m.tone(300, 0, .12, type: 'triangle', from: 520, glide: .08, v: .13))];
  out['undo'] = [one(.5, (m) => m.tone(mf(69), 0, .12, type: 'triangle', from: mf(76), glide: .07, v: .1))];
  out['click'] = [one(.4, (m) => m.tone(mf(86), 0, .06, type: 'triangle', v: .025))];
  out['hint'] = [
    one(1.8, (m) {
      final ns = [78, 81, 86, 90];
      for (var k = 0; k < ns.length; k++) {
        m.tone(mf(ns[k]), k * .07, .6, v: .1);
      }
    })
  ];
  out['dry'] = [
    one(1.2, (m) {
      m.tone(mf(69), 0, .22, type: 'triangle', v: .14);
      m.tone(mf(66), .18, .35, type: 'triangle', v: .12);
    })
  ];
  void squeak(Mix m, double t, double f) {
    m.tone(f, t, .1, type: 'sawtooth', from: f * .7, glide: .05, to: f * 1.15, v: .07, lp: 2600, bp: true, q: 3);
  }

  out['win'] = [
    one(5, (m) {
      final ns = [62, 66, 69, 74, 78, 81, 86];
      for (var k = 0; k < ns.length; k++) {
        m.tone(mf(ns[k]), k * .08, .9, v: .14, echoSend: true);
      }
      for (final n in [62, 66, 69, 74]) {
        m.tone(mf(n), .65, 2.2, type: 'triangle', a: .05, v: .07);
      }
      squeak(m, 1.2, 1500);
      squeak(m, 1.36, 1750);
      squeak(m, 1.52, 2000);
    })
  ];
  out['level'] = [
    one(2.2, (m) {
      final ns = [74, 78, 81, 86];
      for (var k = 0; k < ns.length; k++) {
        m.tone(mf(ns[k]), k * .12, .7, v: .12);
      }
    })
  ];
  return out;
}

/// The background loop: a lazy-river tune in D. Soft marimba chords
/// (Dmaj9, Bm7, Gmaj7, A6, then Em7, F#m7, Gmaj7, Asus4), a round bass
/// and the odd water drop up high. 16 bars, rendered so the end flows back
/// into the start.
Future<Float32List> renderMusic({Future<void> Function()? yieldFn}) async {
  const prog = [
    [[62, 66, 69, 76], [59, 62, 66, 69], [55, 59, 62, 66], [57, 61, 64, 66]],
    [[52, 55, 59, 62], [54, 57, 61, 64], [55, 59, 62, 66], [57, 62, 64, 69]],
  ];
  const bars = 16, steps = bars * 8;
  final loopSecs = steps * beat / 2;
  final m = Mix(loopSecs + 6);
  final r = Rng(84);
  var walk = 5;
  for (var s = 0; s < steps; s++) {
    final t = s * beat / 2, bar = s >> 3, e = s & 7;
    final ch = prog[(bar >> 2) & 1][bar % 4];
    // marimba: the chord rolled on beat one, two notes again on the "and" of three
    if (e == 0 || e == 5) {
      final notes = e == 0 ? ch : [ch[1], ch[3]];
      for (var k = 0; k < notes.length; k++) {
        final f = mf(notes[k]);
        m.tone(f, t + k * .025, .7, a: .004, v: .05, verbSend: .6);
        m.tone(f * 4, t + k * .025, .12, a: .002, v: .008, verbSend: .3);
      }
    }
    // soft pad underneath
    if (e == 0) {
      for (final n in ch) {
        m.tone(mf(n), t, beat * 4 + 1, type: 'triangle', a: .8, v: .018, lp: 800, verbSend: 1);
      }
    }
    // bass
    if (e == 0) m.tone(mf(ch[0] - 12), t, beat * 1.6, a: .03, v: .14, verbSend: .5);
    if (e == 3) m.tone(mf(ch[0] - 5), t, beat * 1.2, a: .03, v: .09, verbSend: .5);
    if (e == 6) m.tone(mf(ch[0] - 12), t, beat * .9, a: .03, v: .08, verbSend: .5);
    // water drops: a wandering pentatonic plink with an echo
    final quiet = bar % 4 == 3 && e > 3;
    if (!quiet && r.next() < (e.isOdd ? .14 : .3)) {
      walk = math.max(3, math.min(penta.length - 1, walk + r.ri(5) - 2));
      final f = mf(penta[walk] + 12);
      m.tone(f, t, .25, from: f * .7, glide: .03, v: .045, echoSend: true, verbSend: 1);
    }
    if (yieldFn != null && e == 7) await yieldFn();
  }
  return m.finish(gain: .7, wrap: true, loopLen: (loopSecs * sampleRate).round());
}

/// 16-bit mono WAV file bytes for native players.
Uint8List toWav(Float32List s) {
  final data = ByteData(44 + s.length * 2);
  void str(int o, String v) {
    for (var i = 0; i < v.length; i++) {
      data.setUint8(o + i, v.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  data.setUint32(4, 36 + s.length * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, sampleRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, s.length * 2, Endian.little);
  for (var i = 0; i < s.length; i++) {
    data.setInt16(44 + i * 2, (s[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}
