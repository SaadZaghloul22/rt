import 'package:flutter_test/flutter_test.dart';
import 'package:mawarith/engine/frac.dart';
import 'package:mawarith/engine/heirs.dart';
import 'package:mawarith/engine/solver.dart';

Solution solve(Map<Heir, int> m, [School s = School.saudi]) => Solver.solve(m, s);

void expectShares(Solution r, Map<Heir, Frac> want) {
  for (final e in want.entries) {
    expect(r.share(e.key), e.value, reason: '${e.key}');
  }
  expect(r.distributed + r.unassigned, Frac.one, reason: 'whole estate');
}

void main() {
  group('fractions', () {
    test('arithmetic reduces', () {
      expect(Frac(2, 4), Frac(1, 2));
      expect(Frac(1, 6) + Frac(1, 3), Frac(1, 2));
      expect(Frac(1, 2) / Frac(7, 6), Frac(3, 7));
      expect(Frac.lcm(4, 6), 12);
    });
  });

  for (final school in School.values) {
    group('common rules ($school)', () {
      test('husband, daughter, father', () {
        final r = solve({Heir.husband: 1, Heir.daughter: 1, Heir.father: 1}, school);
        expectShares(r, {Heir.husband: Frac(1, 4), Heir.daughter: Frac(1, 2), Heir.father: Frac(1, 4)});
        expect(r.of(Heir.father)!.basis, Basis.fardAsaba);
        expect(r.asl, 12);
        expect(r.base, 4);
      });

      test('al-ʿUmariyya: wife, mother, father', () {
        final r = solve({Heir.wife: 1, Heir.mother: 1, Heir.father: 1}, school);
        expectShares(r, {Heir.wife: Frac(1, 4), Heir.mother: Frac(1, 4), Heir.father: Frac(1, 2)});
        expect(r.notes, contains(Note.umariyya));
      });

      test('husband, mother, father', () {
        expectShares(solve({Heir.husband: 1, Heir.mother: 1, Heir.father: 1}, school),
            {Heir.husband: Frac(1, 2), Heir.mother: Frac(1, 6), Heir.father: Frac(1, 3)});
      });

      test('ʿawl: husband and two full sisters', () {
        final r = solve({Heir.husband: 1, Heir.fullSister: 2}, school);
        expectShares(r, {Heir.husband: Frac(3, 7), Heir.fullSister: Frac(4, 7)});
        expect(r.asl, 6);
        expect(r.awlTo, 7);
        expect(r.base, 7);
        expect(r.notes, contains(Note.awl));
      });

      test('ʿawl: husband, full sister, paternal sister', () {
        expectShares(solve({Heir.husband: 1, Heir.fullSister: 1, Heir.patSister: 1}, school),
            {Heir.husband: Frac(3, 7), Heir.fullSister: Frac(3, 7), Heir.patSister: Frac(1, 7)});
      });

      test('sister takes the residue with a daughter', () {
        final r = solve({Heir.wife: 1, Heir.daughter: 1, Heir.fullSister: 1}, school);
        expectShares(r, {Heir.wife: Frac(1, 8), Heir.daughter: Frac(1, 2), Heir.fullSister: Frac(3, 8)});
        expect(r.of(Heir.fullSister)!.basis, Basis.asabaWithOther);
      });

      test('radd: mother and daughter', () {
        final r = solve({Heir.mother: 1, Heir.daughter: 1}, school);
        expectShares(r, {Heir.mother: Frac(1, 4), Heir.daughter: Frac(3, 4)});
        expect(r.notes, contains(Note.radd));
      });

      test('radd keeps the spouse at the fixed share', () {
        expectShares(solve({Heir.husband: 1, Heir.daughter: 2}, school), {Heir.husband: Frac(1, 4), Heir.daughter: Frac(3, 4)});
      });

      test('wife alone receives the rest', () {
        final r = solve({Heir.wife: 1}, school);
        expectShares(r, {Heir.wife: Frac.one});
        expect(r.notes, contains(Note.raddSpouse));
      });

      test('son and daughter, two to one', () {
        final r = solve({Heir.son: 1, Heir.daughter: 1}, school);
        expectShares(r, {Heir.son: Frac(2, 3), Heir.daughter: Frac(1, 3)});
        expect(r.base, 3);
      });

      test('son\'s daughter completes two thirds', () {
        expectShares(solve({Heir.daughter: 1, Heir.sonsDaughter: 1, Heir.fullBrother: 1}, school),
            {Heir.daughter: Frac(1, 2), Heir.sonsDaughter: Frac(1, 6), Heir.fullBrother: Frac(1, 3)});
      });

      test('son\'s son lets his sister inherit after two daughters', () {
        expectShares(solve({Heir.daughter: 2, Heir.sonsDaughter: 1, Heir.sonsSon: 1}, school),
            {Heir.daughter: Frac(2, 3), Heir.sonsSon: Frac(2, 9), Heir.sonsDaughter: Frac(1, 9)});
      });

      test('two daughters exclude son\'s daughter', () {
        final r = solve({Heir.daughter: 2, Heir.sonsDaughter: 1, Heir.fullBrother: 1}, school);
        expectShares(r, {Heir.daughter: Frac(2, 3), Heir.fullBrother: Frac(1, 3), Heir.sonsDaughter: Frac.zero});
        expect(r.of(Heir.sonsDaughter)!.blockedBy, Heir.daughter);
      });

      test('two wives and a son', () {
        final r = solve({Heir.wife: 2, Heir.son: 1}, school);
        expectShares(r, {Heir.wife: Frac(1, 8), Heir.son: Frac(7, 8)});
        expect(r.of(Heir.wife)!.perPerson, Frac(1, 16));
        expect(r.base, 16);
      });

      test('siblings reduce the mother', () {
        expectShares(solve({Heir.mother: 1, Heir.fullBrother: 2}, school), {Heir.mother: Frac(1, 6), Heir.fullBrother: Frac(5, 6)});
      });

      test('maternal brother and uncle', () {
        expectShares(solve({Heir.mother: 1, Heir.matBrother: 1, Heir.fullUncle: 1}, school),
            {Heir.mother: Frac(1, 3), Heir.matBrother: Frac(1, 6), Heir.fullUncle: Frac(1, 2)});
      });

      test('maternal siblings share equally', () {
        expectShares(solve({Heir.husband: 1, Heir.matBrother: 1, Heir.matSister: 1, Heir.patUncle: 1}, school),
            {Heir.husband: Frac(1, 2), Heir.matBrother: Frac(1, 6), Heir.matSister: Frac(1, 6), Heir.patUncle: Frac(1, 6)});
      });

      test('father excludes brothers; son excludes uncles', () {
        final r = solve({Heir.father: 1, Heir.fullBrother: 3}, school);
        expect(r.of(Heir.fullBrother)!.blockedBy, Heir.father);
        final r2 = solve({Heir.son: 1, Heir.fullUncle: 1, Heir.fullNephew: 2}, school);
        expectShares(r2, {Heir.son: Frac.one});
      });

      test('nearer cousin wins', () {
        final r = solve({Heir.patUncle: 1, Heir.fullCousin: 4}, school);
        expectShares(r, {Heir.patUncle: Frac.one});
        expect(r.of(Heir.fullCousin)!.blockedBy, Heir.patUncle);
      });
    });
  }

  group('where the laws differ', () {
    final mushtaraka = {Heir.husband: 1, Heir.mother: 1, Heir.matBrother: 2, Heir.fullBrother: 1};

    test('al-Mushtaraka: Egypt shares the third', () {
      final r = solve(mushtaraka, School.egypt);
      expectShares(r, {Heir.husband: Frac(1, 2), Heir.mother: Frac(1, 6), Heir.matBrother: Frac(2, 9), Heir.fullBrother: Frac(1, 9)});
      expect(r.notes, contains(Note.mushtaraka));
    });

    test('al-Mushtaraka: Saudi leaves the full brother nothing', () {
      final r = solve(mushtaraka, School.saudi);
      expectShares(r, {Heir.husband: Frac(1, 2), Heir.mother: Frac(1, 6), Heir.matBrother: Frac(1, 3), Heir.fullBrother: Frac.zero});
      expect(r.of(Heir.fullBrother)!.basis, Basis.nothingLeft);
    });

    test('grandfather and brother: Saudi excludes the brother', () {
      final r = solve({Heir.grandfather: 1, Heir.fullBrother: 1}, School.saudi);
      expectShares(r, {Heir.grandfather: Frac.one});
      expect(r.of(Heir.fullBrother)!.blockedBy, Heir.grandfather);
      expect(r.notes, contains(Note.grandfatherBlocks));
    });

    test('grandfather and brother: Egypt shares as a brother', () {
      final r = solve({Heir.grandfather: 1, Heir.fullBrother: 1}, School.egypt);
      expectShares(r, {Heir.grandfather: Frac(1, 2), Heir.fullBrother: Frac(1, 2)});
      expect(r.of(Heir.grandfather)!.basis, Basis.muqasama);
    });

    test('Egypt: grandfather never below a sixth', () {
      final r = solve({Heir.husband: 1, Heir.mother: 1, Heir.grandfather: 1, Heir.fullBrother: 1}, School.egypt);
      expectShares(r, {Heir.husband: Frac(1, 2), Heir.mother: Frac(1, 3), Heir.grandfather: Frac(1, 6), Heir.fullBrother: Frac.zero});
      expect(r.notes, contains(Note.grandfatherSixth));
    });

    test('Egypt: grandfather takes the residue after a sister\'s half', () {
      expectShares(solve({Heir.grandfather: 1, Heir.fullSister: 1}, School.egypt), {Heir.fullSister: Frac(1, 2), Heir.grandfather: Frac(1, 2)});
    });

    test('Egypt: grandfather shares with a sister who is residuary with a daughter', () {
      expectShares(solve({Heir.grandfather: 1, Heir.daughter: 1, Heir.fullSister: 1}, School.egypt),
          {Heir.daughter: Frac(1, 2), Heir.grandfather: Frac(1, 3), Heir.fullSister: Frac(1, 6)});
    });

    test('Egypt: grandfather with brothers and many siblings gets a sixth with ʿawl when needed', () {
      final r = solve({Heir.husband: 1, Heir.daughter: 2, Heir.grandfather: 1, Heir.fullBrother: 1}, School.egypt);
      // 1/4 + 2/3 = 11/12; sharing 1/12 would give him less than a sixth → 1/6, ʿawl to 13.
      expectShares(r, {Heir.husband: Frac(3, 13), Heir.daughter: Frac(8, 13), Heir.grandfather: Frac(2, 13), Heir.fullBrother: Frac.zero});
      expect(r.awlTo, 13);
    });

    test('Saudi: grandfather with spouse and mother — mother takes a third of the whole', () {
      final r = solve({Heir.wife: 1, Heir.mother: 1, Heir.grandfather: 1}, School.saudi);
      expectShares(r, {Heir.wife: Frac(1, 4), Heir.mother: Frac(1, 3), Heir.grandfather: Frac(5, 12)});
      expect(r.notes, isNot(contains(Note.umariyya)));
    });

    test('father\'s mother with the father', () {
      expectShares(solve({Heir.father: 1, Heir.grandmotherF: 1}, School.saudi), {Heir.grandmotherF: Frac(1, 6), Heir.father: Frac(5, 6)});
      final eg = solve({Heir.father: 1, Heir.grandmotherF: 1}, School.egypt);
      expectShares(eg, {Heir.father: Frac.one});
      expect(eg.of(Heir.grandmotherF)!.blockedBy, Heir.father);
    });

    test('two grandmothers share a sixth', () {
      expectShares(solve({Heir.grandmotherM: 1, Heir.grandmotherF: 1, Heir.son: 1}, School.egypt),
          {Heir.grandmotherM: Frac(1, 12), Heir.grandmotherF: Frac(1, 12), Heir.son: Frac(5, 6)});
    });
  });

  test('every combination sums to one', () {
    // A broad sweep over small families.
    final opts = [Heir.husband, Heir.wife, Heir.son, Heir.daughter, Heir.sonsSon, Heir.sonsDaughter, Heir.father, Heir.mother, Heir.grandfather, Heir.grandmotherF, Heir.fullBrother, Heir.fullSister, Heir.patBrother, Heir.patSister, Heir.matBrother, Heir.fullUncle];
    var checked = 0;
    for (var mask = 1; mask < (1 << opts.length); mask += 37) {
      final m = <Heir, int>{};
      for (var i = 0; i < opts.length; i++) {
        if (mask & (1 << i) != 0) m[opts[i]] = opts[i].maxCount == 1 ? 1 : 1 + (mask >> i) % 3;
      }
      if (m.containsKey(Heir.husband) && m.containsKey(Heir.wife)) m.remove(Heir.wife);
      for (final s in School.values) {
        final r = Solver.solve(m, s);
        expect(r.distributed + r.unassigned, Frac.one, reason: '$m $s');
        for (final h in r.heirs) {
          expect(h.share.isNegative, isFalse, reason: '$m $s ${h.heir}');
          expect((h.perPerson.times(r.base)).d, 1, reason: 'base $m $s');
        }
        checked++;
      }
    }
    expect(checked, greaterThan(1000));
  });
}
