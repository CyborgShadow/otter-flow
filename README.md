# Otter Flow: Stream Puzzle

A cozy, ad-free path puzzle. Every otter has a twin somewhere in the pond:
drag a stream from each otter to its twin. Streams can't cross, and together
they have to fill every square. Each pond has exactly one answer.

Play it free on the web: https://cyborgshadow.github.io/otter-flow/

- No ads, no accounts, no tracking. Progress stays on your device.
- Puzzles are made on the fly by `lib/engine.dart`: a random path through every
  square is cut into streams, then an exact solver proves there is only one
  answer (and splits a stream where a second answer appears). Seeded, so every
  level and each day's daily puzzle are the same for everybody.
- Levels grow from 5×5 to 10×10; free play has Easy, Medium and Tricky.
- Sixteen original otters drawn in code, synthesized music and sounds (no audio
  files), vibration, dark mode, large-text friendly.

One Flutter codebase builds the web, Android, iOS, Windows, macOS and Linux versions.

```sh
flutter test                         # puzzles, layouts on 11 screens, sounds
SHOTS=1 flutter test test/layout_test.dart --update-goldens   # screenshots in test/goldens/
flutter run -d chrome
dart run tool/bench.dart             # puzzle generation speed
```

Made by [CyborgShadow](https://cyborgshadow.com/).
