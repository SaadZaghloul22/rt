import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/ear/match.dart';
import 'package:hifz/quran/quran.dart';
import 'package:hifz/state/memory.dart';

import 'fake_ear.dart';

void main() {
  final q = readQuran(), ikhlas = RangeText(q, const Range(112, 1, 4));
  List<Mark> marks([Map<int, Mark> x = const {}]) => [for (var i = 0; i < ikhlas.length; i++) x[i] ?? Mark.ok];

  test('a clean verse moves away, a slip comes back tomorrow', () {
    final m = Memory();
    m.take(ikhlas, marks({5: Mark.miss}), today: 100); // word 5 is in verse 2
    expect(ikhlas.spots[5].ayah, 2);
    expect(m.held(112, 1), isTrue);
    expect(m.held(112, 2), isFalse);
    expect(m.holds[112001]!.due, 103);
    expect(m.holds[112002]!.due, 101);
    expect(m.due(q, 101), [const Range(112, 2, 2)]);
    expect(m.due(q, 103), [const Range(112, 1, 4)]);
    expect(m.weak().single.index, ikhlas.spots[5].index);

    m.take(ikhlas, marks(), today: 103);
    expect(m.holds[112001]!.due, 110); // 3 days, then 7
    m.take(ikhlas, marks(), today: 104);
    expect(m.holds[112001]!.due, 111, reason: 'early review keeps the step');
    expect(m.weak(), isEmpty, reason: 'right on two different days');
    m.take(ikhlas, marks({0: Mark.near}), today: 105);
    expect(m.holds[112001]!.due, 106);
  });

  test('the same day counts once, a hint counts as a slip, half a verse is ignored', () {
    final m = Memory();
    m.take(ikhlas, marks(), today: 10);
    m.take(ikhlas, marks(), today: 10);
    expect(m.holds[112001]!.step, 1);
    m.take(ikhlas, marks(), helped: {0}, today: 11);
    expect(m.holds[112001]!.step, 0);
    final n = Memory();
    n.take(ikhlas, [for (var i = 0; i < ikhlas.length; i++) i < 5 ? Mark.ok : Mark.none], today: 10);
    expect(n.holds.keys, [112001]);
    expect(n.sessions.single.said, 5);
  });

  test('what was read from the screen changes nothing, unless it was wrong', () {
    final m = Memory();
    m.take(ikhlas, marks({5: Mark.miss}), today: 10); // verse 2 is weak
    m.take(ikhlas, marks(), seen: {5, 6, 10}, today: 11); // verses 2 and 4 were on the screen
    expect(m.holds[112002]!.step, 0);
    expect(m.slips.length, 1);
    expect(m.holds[112004]!.day, 10);
    expect(m.holds[112001]!.day, 11);
    final n = Memory();
    n.take(ikhlas, marks({0: Mark.bad}), seen: {for (var i = 0; i < ikhlas.length; i++) i}, today: 10);
    expect(n.holds.keys, [112001]);
    expect(n.held(112, 1), isFalse);
  });

  test('undo, saving and a damaged file', () async {
    final dir = await Directory.systemTemp.createTemp('hifz'), f = File('${dir.path}/memory.json');
    final m = await Memory.open(f);
    m.take(ikhlas, marks(), today: 10);
    final undo = m.take(ikhlas, marks({2: Mark.bad}), today: 11);
    expect(m.slips.length, 1);
    undo();
    expect(m.slips, isEmpty);
    expect(m.sessions.length, 1);
    await m.save();
    m.take(ikhlas, marks({2: Mark.bad}), today: 11);
    await m.save();
    expect((await Memory.open(f)).slips.length, 1);
    await f.writeAsString('{"h":');
    final old = await Memory.open(f);
    expect(old.holds.length, 4, reason: 'the copy before it');
    await dir.delete(recursive: true);
  });

  test('streak and dates', () {
    final m = Memory();
    for (final d in [5, 7, 8, 9]) {
      m.take(ikhlas, marks(), today: d);
    }
    expect(m.streak(9), 3);
    expect(m.streak(10), 3);
    expect(m.streak(11), 0);
    final t = DateTime(2026, 12, 30, 23, 50);
    expect(dateOf(dayOf(t)), DateTime(2026, 12, 30));
    expect(dayOf(DateTime(2027, 1, 1)) - dayOf(t), 2);
  });
}
