// Walks every screen on phones (including very large system text), tablets and
// desktops, and fails on any overflow or layout error. Run with --update-goldens
// to also write screenshots to test/goldens/ for a visual check.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:otter_flow/game.dart';
import 'package:otter_flow/main.dart';

const devices = <String, (Size, double, EdgeInsets)>{
  'small320': (Size(320, 568), 1.0, EdgeInsets.only(top: 20)),
  'phone360': (Size(360, 760), 1.0, EdgeInsets.only(top: 24, bottom: 16)),
  'phone360-bigtext': (Size(360, 760), 1.3, EdgeInsets.only(top: 24, bottom: 16)),
  'phone412-hugetext': (Size(412, 915), 1.6, EdgeInsets.only(top: 28, bottom: 16)),
  'phone412-maxtext': (Size(412, 915), 2.0, EdgeInsets.only(top: 28, bottom: 16)),
  'iphone390': (Size(390, 844), 1.0, EdgeInsets.only(top: 47, bottom: 34)),
  'phone-landscape': (Size(844, 390), 1.0, EdgeInsets.only(left: 47, right: 47, bottom: 21)),
  'tablet768': (Size(768, 1024), 1.0, EdgeInsets.only(top: 24)),
  'tablet1024': (Size(1024, 768), 1.0, EdgeInsets.only(top: 24)),
  'laptop1366': (Size(1366, 768), 1.0, EdgeInsets.zero),
  'desktop1920': (Size(1920, 1080), 1.0, EdgeInsets.zero),
};

Future<void> loadFonts() async {
  for (final f in ['Fredoka', 'Nunito']) {
    final l = FontLoader(f)..addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
    await l.load();
  }
}

void main() {
  final shots = Platform.environment['SHOTS'] == '1';
  setUpAll(loadFonts);

  for (final e in devices.entries) {
    for (final dark in [false, true]) {
      testWidgets('${e.key}${dark ? ' dark' : ''}', (tester) async {
        SharedPreferences.setMockInitialValues({});
        final (size, scale, pad) = e.value;
        tester.view.physicalSize = size * 2;
        tester.view.devicePixelRatio = 2;
        tester.view.padding = FakeViewPadding(top: pad.top * 2, bottom: pad.bottom * 2, left: pad.left * 2, right: pad.right * 2);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        tester.platformDispatcher.platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light;
        addTearDown(() {
          tester.view.reset();
          tester.platformDispatcher.clearAllTestValues();
        });

        late Game g;
        await tester.runAsync(() async {
          g = Game();
          await g.load();
        });
        g.startPuzzle('level', level: 9);
        g.sheet = Sheet.start;
        await tester.pumpWidget(OtterFlowApp(g));
        await tester.pump(const Duration(milliseconds: 400));

        Future<void> shot(String name) async {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull, reason: '${e.key} $name');
          if (shots && !dark || shots && e.key == 'phone412-hugetext') {
            await expectLater(find.byType(OtterFlowApp), matchesGoldenFile('goldens/${e.key}${dark ? '-dark' : ''}-$name.png'));
          }
        }

        await shot('1-start');
        g.sheet = Sheet.none;
        g.notifyListeners();
        await shot('2-game');

        // Draw half of the first stream with a real finger drag on the board.
        final st = g.s!;
        final board = tester.getRect(find.byKey(const ValueKey('pond')));
        final bp = board.width * .03, cs = (board.width - bp * 2) / st.size;
        Offset at(int i) => board.topLeft + Offset(bp + (i % st.size + .5) * cs, bp + (i ~/ st.size + .5) * cs);
        final route = st.sol[0];
        final gesture = await tester.startGesture(at(route.first));
        for (var k = 1; k <= route.length ~/ 2; k++) {
          await gesture.moveTo(at(route[k]));
        }
        await gesture.up();
        expect(g.s!.paths[0], route.sublist(0, route.length ~/ 2 + 1), reason: 'drag draws the stream');
        g.hint();
        await shot('3-moves');
        for (final s in [Sheet.drawer, Sheet.menu, Sheet.how, Sheet.stats]) {
          g.open(s);
          await shot('4-${s.name}');
        }
        // finish it with hints for the win screen
        g.close();
        for (var k = 0; k < 40 && !(g.s!.done); k++) {
          g.hint();
        }
        await tester.pump(const Duration(milliseconds: 1600));
        expect(g.sheet, Sheet.win);
        await shot('5-win');
        g.dispose();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 6));
      });
    }
  }
}
