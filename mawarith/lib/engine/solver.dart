import 'frac.dart';
import 'heirs.dart';

/// How an heir inherits.
enum Basis {
  /// A fixed share (فرض).
  fard,

  /// The residue (تعصيب بالنفس).
  asaba,

  /// A fixed share plus the residue (father or grandfather with daughters).
  fardAsaba,

  /// Residue shared with a male of the same rank, a male taking twice a female (تعصيب بالغير).
  asabaByOther,

  /// Sisters with daughters take the residue (تعصيب مع الغير).
  asabaWithOther,

  /// Grandfather sharing with siblings (مقاسمة).
  muqasama,

  /// Full siblings sharing the maternal siblings' third (المشتركة).
  shared,

  /// Excluded by a nearer heir (محجوب).
  blocked,

  /// Present but nothing was left (عصبة لم يبقَ لها شيء).
  nothingLeft,
}

class HeirShare {
  final Heir heir;
  final int count;
  Frac share;
  Basis basis;

  /// The fixed share before any ʿawl or radd.
  Frac? fard;
  Heir? blockedBy;

  HeirShare(this.heir, this.count, {this.share = Frac.zero, this.basis = Basis.fard, this.fard, this.blockedBy});

  Frac get perPerson => count == 0 ? Frac.zero : share.over(count);
  bool get inherits => !share.isZero;
}

/// Notes the result screen explains.
enum Note {
  umariyya,
  awl,
  radd,
  raddSpouse,
  baytAlMal,
  mushtaraka,
  grandfatherSixth,
  grandfatherShares,
  grandfatherBlocks,
  wasiyyaWajiba,
  paternalGrandmother,
}

class Solution {
  final List<HeirShare> heirs;
  final School school;

  /// The problem's base (أصل المسألة) and, with ʿawl, what it rose to.
  final int asl;
  final int? awlTo;

  /// Shares that make every heir's portion a whole number (تصحيح المسألة).
  final int base;
  final Frac unassigned;
  final Set<Note> notes;

  const Solution({
    required this.heirs,
    required this.school,
    required this.asl,
    required this.base,
    required this.unassigned,
    required this.notes,
    this.awlTo,
  });

  /// With no fixed shares at all, the base is the number of heads, already whole.
  int get statedAsl => asl == 1 ? base : asl;
  bool get corrected => base != (awlTo ?? statedAsl);

  HeirShare? of(Heir h) {
    for (final x in heirs) {
      if (x.heir == h) return x;
    }
    return null;
  }

  Frac share(Heir h) => of(h)?.share ?? Frac.zero;

  /// Sahm count of one person in [base].
  int sihamPerPerson(HeirShare h) => (h.perPerson.times(base)).n;
  int siham(HeirShare h) => (h.share.times(base)).n;

  Frac get distributed => heirs.fold(Frac.zero, (a, h) => a + h.share);
}

/// Solves an inheritance problem from heir counts.
class Solver {
  final Map<Heir, int> input;
  final School school;
  Solver(Map<Heir, int> counts, this.school) : input = {for (final e in counts.entries) if (e.value > 0) e.key: e.value};

  static Solution solve(Map<Heir, int> counts, School school) => Solver(counts, school)._run();

  int n(Heir h) => input[h] ?? 0;

  late final Map<Heir, Heir> blocked = _blocking();
  bool has(Heir h) => n(h) > 0 && !blocked.containsKey(h);

  bool get descM => n(Heir.son) > 0 || has(Heir.sonsSon);
  bool get descF => n(Heir.daughter) > 0 || has(Heir.sonsDaughter);
  bool get desc => descM || descF;

  /// Sisters who take the residue with daughters (no brothers of theirs).
  bool get fullSisterWithDaughters => has(Heir.fullSister) && !has(Heir.fullBrother) && descF;

  Map<Heir, Heir> _blocking() {
    final b = <Heir, Heir>{};
    void block(Heir h, Heir by) {
      if (n(h) > 0 && !b.containsKey(h)) b[h] = by;
    }

    bool on(Heir h) => n(h) > 0 && !b.containsKey(h);

    if (on(Heir.son)) {
      block(Heir.sonsSon, Heir.son);
      block(Heir.sonsDaughter, Heir.son);
    }
    if (n(Heir.daughter) >= 2 && !on(Heir.sonsSon)) block(Heir.sonsDaughter, Heir.daughter);
    if (on(Heir.father)) block(Heir.grandfather, Heir.father);
    if (on(Heir.mother)) {
      block(Heir.grandmotherM, Heir.mother);
      block(Heir.grandmotherF, Heir.mother);
    }
    // Saudi law (art. 214) keeps the father's mother with her son; Egyptian law excludes her.
    if (school == School.egypt && on(Heir.father)) block(Heir.grandmotherF, Heir.father);

    final dm = on(Heir.son) ? Heir.son : (on(Heir.sonsSon) ? Heir.sonsSon : null);
    final df = n(Heir.daughter) > 0 ? Heir.daughter : (on(Heir.sonsDaughter) ? Heir.sonsDaughter : null);
    final anyDesc = dm ?? df;
    for (final m in [Heir.matBrother, Heir.matSister]) {
      if (anyDesc != null) block(m, anyDesc);
      if (on(Heir.father)) block(m, Heir.father);
      if (on(Heir.grandfather)) block(m, Heir.grandfather);
    }
    // Saudi Personal Status Law art. 212: the grandfather inherits like the father and excludes siblings.
    final gfBlocks = school == School.saudi && on(Heir.grandfather);
    for (final s in [Heir.fullBrother, Heir.fullSister, Heir.patBrother, Heir.patSister]) {
      if (dm != null) block(s, dm);
      if (on(Heir.father)) block(s, Heir.father);
      if (gfBlocks) block(s, Heir.grandfather);
    }
    final fullSisterAsaba = on(Heir.fullSister) && !on(Heir.fullBrother) && df != null;
    for (final s in [Heir.patBrother, Heir.patSister]) {
      if (on(Heir.fullBrother)) block(s, Heir.fullBrother);
      if (fullSisterAsaba) block(s, Heir.fullSister);
    }
    if (n(Heir.fullSister) >= 2 && !on(Heir.patBrother)) block(Heir.patSister, Heir.fullSister);

    // Remote male residuaries: each is excluded by any nearer male residuary.
    final nearer = <Heir>[Heir.son, Heir.sonsSon, Heir.father, Heir.grandfather, Heir.fullBrother, Heir.patBrother];
    Heir? closest;
    for (final h in nearer) {
      if (on(h)) {
        closest = h;
        break;
      }
    }
    if (closest == null && fullSisterAsaba) closest = Heir.fullSister;
    if (closest == null && on(Heir.patSister) && !on(Heir.patBrother) && df != null) closest = Heir.patSister;
    for (final h in [Heir.fullNephew, Heir.patNephew, Heir.fullUncle, Heir.patUncle, Heir.fullCousin, Heir.patCousin]) {
      if (closest != null) {
        block(h, closest);
      } else if (on(h)) {
        closest = h;
      }
    }
    return b;
  }

  Solution _run() {
    final gfWithSiblings = school == School.egypt &&
        has(Heir.grandfather) &&
        !descM &&
        (has(Heir.fullBrother) || has(Heir.fullSister) || has(Heir.patBrother) || has(Heir.patSister));
    if (gfWithSiblings) return _grandfatherEgypt();
    if (school == School.saudi && has(Heir.grandfather) && siblingsCount > 0) _notes.add(Note.grandfatherBlocks);
    return _finish(_core());
  }

  int get siblingsCount =>
      n(Heir.fullBrother) + n(Heir.fullSister) + n(Heir.patBrother) + n(Heir.patSister) + n(Heir.matBrother) + n(Heir.matSister);

  // ---------------------------------------------------------------------------
  // Core: fixed shares, then the residue.

  /// [gfAs]: treat the grandfather as one more brother of this class ('full' / 'pat'),
  /// or as a fixed sixth ('sixth'). Null means the usual father-like grandfather.
  Map<Heir, HeirShare> _core({String? gfAs}) {
    final out = <Heir, HeirShare>{};
    for (final e in input.entries) {
      out[e.key] = HeirShare(e.key, e.value, basis: blocked.containsKey(e.key) ? Basis.blocked : Basis.fard, blockedBy: blocked[e.key]);
    }
    void fard(Heir h, Frac f, [Basis b = Basis.fard]) {
      out[h]!
        ..fard = f
        ..share = f
        ..basis = b;
    }

    // Spouses.
    if (has(Heir.husband)) fard(Heir.husband, desc ? Frac(1, 4) : Frac(1, 2));
    if (has(Heir.wife)) fard(Heir.wife, desc ? Frac(1, 8) : Frac(1, 4));
    final spouse = has(Heir.husband) ? Heir.husband : (has(Heir.wife) ? Heir.wife : null);

    // Mother: siblings reduce her even when they are themselves excluded.
    final siblings = siblingsCount;
    var umariyya = false;
    if (has(Heir.mother)) {
      if (desc || siblings >= 2) {
        fard(Heir.mother, Frac(1, 6));
      } else if (spouse != null && has(Heir.father)) {
        umariyya = true;
        fard(Heir.mother, (Frac.one - out[spouse]!.fard!).over(3));
      } else {
        fard(Heir.mother, Frac(1, 3));
      }
    }
    if (umariyya) _notes.add(Note.umariyya);

    // Grandmothers share one sixth.
    final gms = [Heir.grandmotherM, Heir.grandmotherF].where(has).toList();
    for (final g in gms) {
      fard(g, Frac(1, 6).over(gms.length));
    }
    if (n(Heir.grandmotherF) > 0 && n(Heir.father) > 0) _notes.add(Note.paternalGrandmother);

    // Father, or grandfather in his place.
    for (final p in [Heir.father, Heir.grandfather]) {
      if (!has(p)) continue;
      if (p == Heir.grandfather && gfAs != null) {
        if (gfAs == 'sixth') fard(p, Frac(1, 6));
        continue;
      }
      if (descM) {
        fard(p, Frac(1, 6));
      } else if (descF) {
        fard(p, Frac(1, 6), Basis.fardAsaba);
      } else {
        out[p]!.basis = Basis.asaba;
      }
    }

    // Daughters and son's daughters.
    if (n(Heir.daughter) > 0) {
      if (n(Heir.son) > 0) {
        out[Heir.daughter]!.basis = Basis.asabaByOther;
      } else {
        fard(Heir.daughter, n(Heir.daughter) == 1 ? Frac(1, 2) : Frac(2, 3));
      }
    }
    if (has(Heir.sonsDaughter)) {
      if (has(Heir.sonsSon)) {
        out[Heir.sonsDaughter]!.basis = Basis.asabaByOther;
      } else if (n(Heir.daughter) == 0) {
        fard(Heir.sonsDaughter, n(Heir.sonsDaughter) == 1 ? Frac(1, 2) : Frac(2, 3));
      } else {
        fard(Heir.sonsDaughter, Frac(1, 6));
      }
    }

    // Maternal siblings: equal shares, male or female.
    final mats = [Heir.matBrother, Heir.matSister].where(has).toList();
    final matCount = mats.fold(0, (a, h) => a + n(h));
    if (matCount > 0) {
      final total = matCount == 1 ? Frac(1, 6) : Frac(1, 3);
      for (final m in mats) {
        fard(m, total * Frac(n(m), matCount));
      }
    }

    // Sisters.
    final gfBrother = gfAs == 'full' || gfAs == 'pat';
    if (has(Heir.fullSister)) {
      if (has(Heir.fullBrother) || gfAs == 'full') {
        out[Heir.fullSister]!.basis = Basis.asabaByOther;
      } else if (descF) {
        out[Heir.fullSister]!.basis = Basis.asabaWithOther;
      } else {
        fard(Heir.fullSister, n(Heir.fullSister) == 1 ? Frac(1, 2) : Frac(2, 3));
      }
    }
    if (has(Heir.patSister)) {
      if (has(Heir.patBrother) || gfAs == 'pat') {
        out[Heir.patSister]!.basis = Basis.asabaByOther;
      } else if (descF && !has(Heir.fullSister)) {
        out[Heir.patSister]!.basis = Basis.asabaWithOther;
      } else if (has(Heir.fullSister)) {
        // Completes two thirds with one full sister (two full sisters exclude her above).
        fard(Heir.patSister, Frac(1, 6));
      } else {
        fard(Heir.patSister, n(Heir.patSister) == 1 ? Frac(1, 2) : Frac(2, 3));
      }
    }

    // Residue.
    final sum = out.values.fold(Frac.zero, (a, s) => a + (s.fard ?? Frac.zero));
    var residue = Frac.one - sum;

    List<(Heir, int)>? cls;
    if (n(Heir.son) > 0) {
      cls = [(Heir.son, 2), if (n(Heir.daughter) > 0) (Heir.daughter, 1)];
    } else if (has(Heir.sonsSon)) {
      cls = [(Heir.sonsSon, 2), if (has(Heir.sonsDaughter)) (Heir.sonsDaughter, 1)];
    } else if (has(Heir.father)) {
      cls = [(Heir.father, 1)];
    } else if (has(Heir.grandfather) && gfAs == null) {
      cls = [(Heir.grandfather, 1)];
    } else if (has(Heir.fullBrother) || gfAs == 'full') {
      cls = [
        if (has(Heir.fullBrother)) (Heir.fullBrother, 2),
        if (gfBrother && gfAs == 'full') (Heir.grandfather, 2),
        if (has(Heir.fullSister)) (Heir.fullSister, 1),
      ];
    } else if (has(Heir.fullSister) && descF) {
      cls = [(Heir.fullSister, 1)];
    } else if (has(Heir.patBrother) || gfAs == 'pat') {
      cls = [
        if (has(Heir.patBrother)) (Heir.patBrother, 2),
        if (gfAs == 'pat') (Heir.grandfather, 2),
        if (has(Heir.patSister)) (Heir.patSister, 1),
      ];
    } else if (has(Heir.patSister) && descF) {
      cls = [(Heir.patSister, 1)];
    } else {
      for (final h in [Heir.fullNephew, Heir.patNephew, Heir.fullUncle, Heir.patUncle, Heir.fullCousin, Heir.patCousin]) {
        if (has(h)) {
          cls = [(h, 1)];
          break;
        }
      }
    }

    if (cls != null) {
      // Units per member: the grandfather counts as one brother.
      int units(Heir h, int w) => h == Heir.grandfather ? w : w * n(h);
      final totalUnits = cls.fold(0, (a, c) => a + units(c.$1, c.$2));
      final left = residue.isNegative ? Frac.zero : residue;
      for (final (h, w) in cls) {
        final s = out[h]!;
        final part = left * Frac(units(h, w), totalUnits);
        s.share = (s.fard ?? Frac.zero) + part;
        if (s.basis == Basis.fard) s.basis = Basis.asaba;
        if (h == Heir.grandfather && gfBrother) s.basis = Basis.muqasama;
        if (left.isZero && s.fard == null) s.basis = Basis.nothingLeft;
      }
      if (!residue.isNegative) residue = Frac.zero;
    }

    // Egyptian law: full siblings share the maternal siblings' third when nothing is left for them.
    if (school == School.egypt &&
        cls != null &&
        cls.first.$1 == Heir.fullBrother &&
        residue.isZero &&
        out[Heir.fullBrother]!.share.isZero &&
        matCount >= 2) {
      final heads = matCount + n(Heir.fullBrother) + n(Heir.fullSister);
      final third = Frac(1, 3);
      for (final h in [...mats, Heir.fullBrother, if (has(Heir.fullSister)) Heir.fullSister]) {
        out[h]!
          ..share = third * Frac(n(h), heads)
          ..basis = Basis.shared;
      }
      _notes.add(Note.mushtaraka);
    }
    return out;
  }

  final Set<Note> _notes = {};

  /// ʿAwl, radd, the problem base and its correction.
  Solution _finish(Map<Heir, HeirShare> out) {
    final fards = out.values.where((s) => s.fard != null && s.basis != Basis.blocked).toList();
    var asl = 1;
    for (final s in fards) {
      asl = Frac.lcm(asl, s.fard!.d);
    }
    int? awlTo;
    var unassigned = Frac.zero;
    final total = out.values.fold(Frac.zero, (a, s) => a + s.share);

    if (total > Frac.one) {
      // ʿAwl: every share shrinks in proportion.
      awlTo = total.times(asl).n;
      for (final s in out.values) {
        s.share = s.share / total;
      }
      _notes.add(Note.awl);
    } else if (total < Frac.one) {
      final rest = Frac.one - total;
      final spouses = out.values.where((s) => (s.heir == Heir.husband || s.heir == Heir.wife) && s.inherits).toList();
      final others = out.values.where((s) => s.inherits && s.heir != Heir.husband && s.heir != Heir.wife).toList();
      if (others.isNotEmpty) {
        // Radd to the fixed-share heirs other than a spouse, in proportion to their shares.
        final pool = others.fold(Frac.zero, (a, s) => a + s.share);
        for (final s in others) {
          s.share = s.share + rest * (s.share / pool);
        }
        _notes.add(Note.radd);
      } else if (spouses.isNotEmpty) {
        // Both laws return the rest to the spouse when no other relative inherits.
        spouses.first.share = spouses.first.share + rest;
        _notes.add(Note.raddSpouse);
      } else {
        unassigned = rest;
        _notes.add(Note.baytAlMal);
      }
    }

    var base = 1;
    for (final s in out.values) {
      if (s.inherits) base = Frac.lcm(base, s.perPerson.d);
    }
    if (!unassigned.isZero) base = Frac.lcm(base, unassigned.d);

    if (school == School.egypt && n(Heir.sonsSon) + n(Heir.sonsDaughter) > 0) _notes.add(Note.wasiyyaWajiba);

    final ordered = [for (final h in Heir.values) if (out[h] != null) out[h]!];
    return Solution(
      heirs: ordered,
      school: school,
      asl: asl,
      awlTo: awlTo,
      base: base,
      unassigned: unassigned,
      notes: {..._notes},
    );
  }

  // ---------------------------------------------------------------------------
  // Grandfather with full or paternal siblings.

  /// Egyptian law, art. 22: he shares with them as a brother, or takes the residue
  /// after sisters' fixed shares; never less than a sixth. Excluded siblings are not counted.
  Solution _grandfatherEgypt() {
    _notes.add(Note.grandfatherShares);
    final brothers = has(Heir.fullBrother) || has(Heir.patBrother);
    final sistersWithDaughters = descF && (has(Heir.fullSister) || has(Heir.patSister));
    Map<Heir, HeirShare> out;
    if (brothers || sistersWithDaughters) {
      final cls = has(Heir.fullBrother) || (!brothers && has(Heir.fullSister)) ? 'full' : 'pat';
      out = _core(gfAs: cls);
    } else {
      out = _core();
    }
    if (out[Heir.grandfather]!.share < Frac(1, 6)) {
      _notes.add(Note.grandfatherSixth);
      _notes.remove(Note.umariyya);
      out = _core(gfAs: 'sixth');
    }
    return _finish(out);
  }
}
