import 'dart:convert';
import 'dart:math' as math;

/// One price band. [to] is the upper bound in kWh (null = no limit);
/// with [perDay] the bound is per day and is multiplied by the bill days.
class Slab {
  final double? to;
  final double rate;
  final bool perDay;
  const Slab({this.to, required this.rate, this.perDay = false});

  factory Slab.fromJson(Map<String, dynamic> j) => Slab(
        to: (j['to'] as num?)?.toDouble(),
        rate: (j['rate'] as num).toDouble(),
        perDay: j['per_day'] == true,
      );

  double limit(int days) => to == null ? double.infinity : (perDay ? to! * days : to!);
}

/// A set of slabs used while consumption stays within [max] (null = any).
/// Egypt bills a whole month by one group, so crossing 650 kWh re-prices everything.
class SlabGroup {
  final double? max;
  final List<Slab> slabs;
  const SlabGroup({this.max, required this.slabs});

  factory SlabGroup.fromJson(Map<String, dynamic> j) => SlabGroup(
        max: (j['max'] as num?)?.toDouble(),
        slabs: [for (final s in j['slabs'] as List) Slab.fromJson(s as Map<String, dynamic>)],
      );
}

class Profile {
  final String id, nameAr, nameEn;
  final List<SlabGroup> groups;

  /// Extra per-unit charges for this account type only (e.g. a sewerage fee for non-citizens).
  final List<Surcharge> surcharges;

  /// VAT for this account type when it differs from the region's.
  final double? vat;

  /// Multiplies the fixed charge (water + sewage pay 1.5 × the water fixed charge).
  final double fixedMult;

  const Profile({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.groups,
    this.surcharges = const [],
    this.vat,
    this.fixedMult = 1,
  });

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        nameAr: j['name_ar'] as String? ?? '',
        nameEn: j['name_en'] as String? ?? '',
        groups: [for (final g in j['groups'] as List) SlabGroup.fromJson(g as Map<String, dynamic>)],
        surcharges: [for (final x in (j['surcharges'] as List? ?? const [])) Surcharge.fromJson(x as Map<String, dynamic>)],
        vat: (j['vat'] as num?)?.toDouble(),
        fixedMult: (j['fixed_mult'] as num? ?? 1).toDouble(),
      );

  String name(String lang) => lang == 'en' && nameEn.isNotEmpty ? nameEn : nameAr;
}

class FixedOption {
  final String id, nameAr, nameEn;
  final double amount;
  const FixedOption({required this.id, required this.nameAr, required this.nameEn, required this.amount});

  factory FixedOption.fromJson(Map<String, dynamic> j) => FixedOption(
        id: j['id'] as String,
        nameAr: j['name_ar'] as String? ?? '',
        nameEn: j['name_en'] as String? ?? '',
        amount: (j['amount'] as num).toDouble(),
      );

  String name(String lang) => lang == 'en' && nameEn.isNotEmpty ? nameEn : nameAr;
}

class Surcharge {
  final String id, nameAr, nameEn;
  final double rate;
  final bool editable;
  const Surcharge({required this.id, required this.nameAr, required this.nameEn, required this.rate, this.editable = false});

  factory Surcharge.fromJson(Map<String, dynamic> j) => Surcharge(
        id: j['id'] as String,
        nameAr: j['name_ar'] as String? ?? '',
        nameEn: j['name_en'] as String? ?? '',
        rate: (j['rate'] as num).toDouble(),
        editable: j['editable'] == true,
      );

  String name(String lang) => lang == 'en' && nameEn.isNotEmpty ? nameEn : nameAr;
}

/// What a tariff prices.
enum Utility { power, water }

/// Billing units.
enum Unit { kwh, m3, gal, kgal }

class Tariff {
  final String id, labelAr, labelEn, source, noteAr, noteEn;
  final Utility utility;
  final Unit unit;
  final DateTime from;
  final DateTime? until;
  final List<Profile> profiles;
  final List<FixedOption> fixed;
  final String fixedLabelAr, fixedLabelEn;
  final bool fixedProrate, fixedCustom;
  final List<Surcharge> surcharges;

  const Tariff({
    required this.id,
    this.utility = Utility.power,
    this.unit = Unit.kwh,
    required this.labelAr,
    required this.labelEn,
    required this.source,
    required this.from,
    this.until,
    required this.profiles,
    this.fixed = const [],
    this.fixedLabelAr = '',
    this.fixedLabelEn = '',
    this.fixedProrate = false,
    this.fixedCustom = false,
    this.surcharges = const [],
    this.noteAr = '',
    this.noteEn = '',
  });

  factory Tariff.fromJson(Map<String, dynamic> j) => Tariff(
        id: j['id'] as String,
        utility: j['utility'] == 'water' ? Utility.water : Utility.power,
        unit: switch (j['unit']) {
          'm3' => Unit.m3,
          'gal' => Unit.gal,
          'kgal' => Unit.kgal,
          _ => Unit.kwh,
        },
        labelAr: j['label_ar'] as String? ?? '',
        labelEn: j['label_en'] as String? ?? '',
        source: j['source'] as String? ?? '',
        from: DateTime.parse(j['from'] as String),
        until: j['until'] == null ? null : DateTime.parse(j['until'] as String),
        profiles: [for (final p in j['profiles'] as List) Profile.fromJson(p as Map<String, dynamic>)],
        fixed: [for (final f in (j['fixed'] as List? ?? const [])) FixedOption.fromJson(f as Map<String, dynamic>)],
        fixedLabelAr: j['fixed_label_ar'] as String? ?? '',
        fixedLabelEn: j['fixed_label_en'] as String? ?? '',
        fixedProrate: j['fixed_prorate'] == true,
        fixedCustom: j['fixed_custom'] == true,
        surcharges: [for (final s in (j['surcharges'] as List? ?? const [])) Surcharge.fromJson(s as Map<String, dynamic>)],
        noteAr: j['note_ar'] as String? ?? '',
        noteEn: j['note_en'] as String? ?? '',
      );

  String label(String lang) => lang == 'en' && labelEn.isNotEmpty ? labelEn : labelAr;
  String note(String lang) => lang == 'en' && noteEn.isNotEmpty ? noteEn : noteAr;
  String fixedLabel(String lang) => lang == 'en' && fixedLabelEn.isNotEmpty ? fixedLabelEn : fixedLabelAr;
  bool get hasFixed => fixed.isNotEmpty || fixedCustom;

  /// Id of the "enter it from your bill" choice offered next to listed fixed charges.
  static const customFixedId = '_custom';

  bool activeOn(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return !day.isBefore(from) && (until == null || !day.isAfter(until!));
  }

  bool upcomingOn(DateTime d) => DateTime(d.year, d.month, d.day).isBefore(from);

  Profile profile(String? id) => profiles.firstWhere((p) => p.id == id, orElse: () => profiles.first);
}

class Region {
  final String id, flag, nameAr, nameEn, currencyAr, currencyEn, providerAr, providerEn;
  final double vat;

  /// VAT the user can switch on when it applies to some accounts only.
  final double optionalVat;
  final int decimals;
  final List<Tariff> tariffs;

  const Region({
    this.optionalVat = 0,
    this.decimals = 2,
    required this.id,
    required this.flag,
    required this.nameAr,
    required this.nameEn,
    required this.currencyAr,
    required this.currencyEn,
    required this.providerAr,
    required this.providerEn,
    required this.vat,
    required this.tariffs,
  });

  factory Region.fromJson(Map<String, dynamic> j) => Region(
        id: j['id'] as String,
        flag: j['flag'] as String? ?? '',
        nameAr: j['name_ar'] as String? ?? '',
        nameEn: j['name_en'] as String? ?? '',
        currencyAr: j['currency_ar'] as String? ?? '',
        currencyEn: j['currency_en'] as String? ?? '',
        providerAr: j['provider_ar'] as String? ?? '',
        providerEn: j['provider_en'] as String? ?? '',
        vat: (j['vat'] as num? ?? 0).toDouble(),
        optionalVat: (j['optional_vat'] as num? ?? 0).toDouble(),
        decimals: (j['decimals'] as num? ?? 2).toInt(),
        tariffs: [for (final t in j['tariffs'] as List) Tariff.fromJson(t as Map<String, dynamic>)],
      );

  String name(String lang) => lang == 'en' && nameEn.isNotEmpty ? nameEn : nameAr;
  String currency(String lang) => lang == 'en' && currencyEn.isNotEmpty ? currencyEn : currencyAr;
  String provider(String lang) => lang == 'en' && providerEn.isNotEmpty ? providerEn : providerAr;

  List<Tariff> of(Utility u) => [for (final t in tariffs) if (t.utility == u) t];
  bool has(Utility u) => tariffs.any((t) => t.utility == u);

  /// The [u] tariff in force on [d]; if none, the nearest one. Null when [u] is not priced here.
  Tariff? current(DateTime d, [Utility u = Utility.power]) {
    final list = of(u);
    if (list.isEmpty) return null;
    for (final t in list) {
      if (t.activeOn(d)) return t;
    }
    final sorted = [...list]..sort((a, b) => a.from.compareTo(b.from));
    final past = sorted.where((t) => !t.upcomingOn(d));
    return past.isNotEmpty ? past.last : sorted.first;
  }

  Tariff? tariff(String? id, DateTime d, [Utility u = Utility.power]) {
    for (final t in of(u)) {
      if (t.id == id) return t;
    }
    return current(d, u);
  }

  Tariff? byId(String id) {
    for (final t in tariffs) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// [u] tariffs ordered for display: in force first, then upcoming, then old.
  List<Tariff> ordered(DateTime d, [Utility? u]) {
    int rank(Tariff t) => t.activeOn(d) ? 0 : (t.upcomingOn(d) ? 1 : 2);
    return [for (final t in tariffs) if (u == null || t.utility == u) t]..sort((a, b) {
        final ua = a.utility.index.compareTo(b.utility.index);
        if (ua != 0) return ua;
        final r = rank(a).compareTo(rank(b));
        return r != 0 ? r : b.from.compareTo(a.from);
      });
  }
}

class TariffBook {
  final int version;
  final DateTime updated;
  final List<Region> regions;
  const TariffBook({required this.version, required this.updated, required this.regions});

  static TariffBook parse(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    final regions = [for (final r in j['regions'] as List) Region.fromJson(r as Map<String, dynamic>)];
    if (regions.isEmpty || regions.any((r) => !r.has(Utility.power) || r.tariffs.any((t) => t.profiles.isEmpty))) {
      throw const FormatException('empty tariff book');
    }
    return TariffBook(
      version: (j['version'] as num? ?? 1).toInt(),
      updated: DateTime.tryParse(j['updated'] as String? ?? '') ?? DateTime(2026),
      regions: regions,
    );
  }

  Region region(String? id) => regions.firstWhere((r) => r.id == id, orElse: () => regions.first);
}

/// One priced line of the bill.
class BillLine {
  final double from, to, units, rate;
  const BillLine({required this.from, required this.to, required this.units, required this.rate});
  double get amount => units * rate;
}

class BillInput {
  final double kwh;
  final int days;
  final String? profileId;
  final String? fixedId;
  final double? customFixed;
  final Map<String, double> surchargeRates;
  final double otherFees;
  final bool vat;

  /// Adds VAT where it applies only to some accounts (see [Region.optionalVat]).
  final bool optionalVat;

  const BillInput({
    this.optionalVat = false,
    required this.kwh,
    this.days = 30,
    this.profileId,
    this.fixedId,
    this.customFixed,
    this.surchargeRates = const {},
    this.otherFees = 0,
    this.vat = true,
  });
}

class SurchargeLine {
  final Surcharge surcharge;
  final double rate, amount;
  const SurchargeLine(this.surcharge, this.rate, this.amount);
}

class Bill {
  final double kwh;
  final int days;
  final List<BillLine> lines;
  final List<SurchargeLine> surcharges;
  final double energy, fixed, other, vatRate, vat, total;
  final FixedOption? fixedOption;

  /// Units left before the price changes, and what the bill would add for one more kWh there.
  final double? toNext;
  final double? nextRate;
  final bool nextRepricesAll;

  /// Energy cost added by the first kWh past the boundary (large when everything is re-priced).
  final double? jump;

  const Bill({
    required this.kwh,
    required this.days,
    required this.lines,
    required this.surcharges,
    required this.energy,
    required this.fixed,
    required this.other,
    required this.vatRate,
    required this.vat,
    required this.total,
    this.fixedOption,
    this.toNext,
    this.nextRate,
    this.nextRepricesAll = false,
    this.jump,
  });

  double get subtotal => total - vat;
  double get surchargeTotal => surcharges.fold(0, (a, s) => a + s.amount);
  double get averagePerKwh => kwh > 0 ? (energy + surchargeTotal) / kwh : 0;
  double get topRate => lines.isEmpty ? 0 : lines.last.rate;
}

class BillCalculator {
  BillCalculator._();

  static SlabGroup groupFor(Profile p, double kwh) {
    for (final g in p.groups) {
      if (g.max == null || kwh <= g.max!) return g;
    }
    return p.groups.last;
  }

  static List<BillLine> energyLines(Profile p, double kwh, int days) {
    final g = groupFor(p, kwh);
    final lines = <BillLine>[];
    var prev = 0.0;
    for (final s in g.slabs) {
      final top = s.limit(days);
      final units = math.max(0.0, math.min(kwh, top) - prev);
      if (units > 0 || (lines.isEmpty && kwh == 0)) {
        lines.add(BillLine(from: prev, to: top, units: units, rate: s.rate));
      }
      if (kwh <= top) break;
      prev = top;
    }
    return lines;
  }

  static double energyCost(Profile p, double kwh, int days) =>
      energyLines(p, kwh, days).fold(0.0, (a, l) => a + l.amount);

  static Bill compute(Region region, Tariff tariff, BillInput input) {
    final kwh = math.max(0.0, input.kwh);
    final days = input.days.clamp(1, 120);
    final profile = tariff.profile(input.profileId);
    final lines = energyLines(profile, kwh, days);
    final energy = lines.fold(0.0, (a, l) => a + l.amount);

    final surcharges = [
      for (final s in [...tariff.surcharges, ...profile.surcharges])
        () {
          final rate = input.surchargeRates[s.id] ?? s.rate;
          return SurchargeLine(s, rate, rate * kwh);
        }(),
    ];

    FixedOption? option;
    var fixed = 0.0;
    final useCustom = tariff.fixedCustom && (tariff.fixed.isEmpty || input.fixedId == Tariff.customFixedId);
    if (useCustom) {
      fixed = math.max(0, input.customFixed ?? 0);
    } else if (tariff.fixed.isNotEmpty) {
      option = tariff.fixed.firstWhere((f) => f.id == input.fixedId, orElse: () => tariff.fixed.first);
      fixed = option.amount * profile.fixedMult * (tariff.fixedProrate ? days / 30 : 1);
    }

    final other = math.max(0.0, input.otherFees);
    final base = energy + surcharges.fold(0.0, (a, s) => a + s.amount) + fixed + other;
    final vatRate = input.vat ? (profile.vat ?? (region.vat > 0 ? region.vat : (input.optionalVat ? region.optionalVat : 0))) : 0.0;
    final vat = base * vatRate / 100;

    // Next price step.
    final group = groupFor(profile, kwh);
    double? toNext, nextRate;
    var reprices = false;
    for (final s in group.slabs) {
      final top = s.limit(days);
      if (top.isInfinite) break;
      // At exactly the top of a slab the next unit is already in the next one: toNext is 0.
      if (kwh <= top) {
        toNext = top - kwh;
        final idx = group.slabs.indexOf(s);
        if (idx + 1 < group.slabs.length) nextRate = group.slabs[idx + 1].rate;
        break;
      }
    }
    if (group.max != null && (toNext == null || group.max! - kwh <= toNext)) {
      final nextGroup = groupFor(profile, group.max! + 1);
      if (!identical(nextGroup, group)) {
        final m = group.max!;
        toNext = m - kwh;
        nextRate = energyLines(profile, m + 1, days).last.rate;
        // Does moving to the next group change the price of the units already used?
        final sameUnitsNow = _cost(group, m, days);
        final sameUnitsNext = _cost(nextGroup, m, days);
        reprices = (sameUnitsNext - sameUnitsNow).abs() > 1e-6;
      }
    }
    double? jump;
    if (toNext != null) {
      final edge = kwh + toNext;
      jump = energyCost(profile, edge + 1, days) - energyCost(profile, edge, days);
    }

    return Bill(
      kwh: kwh,
      days: days,
      lines: lines,
      surcharges: surcharges,
      energy: energy,
      fixed: fixed,
      other: other,
      vatRate: vatRate,
      vat: vat,
      total: base + vat,
      fixedOption: option,
      toNext: toNext,
      nextRate: nextRate,
      nextRepricesAll: reprices,
      jump: jump,
    );
  }

  static double _cost(SlabGroup g, double kwh, int days) {
    var prev = 0.0, sum = 0.0;
    for (final s in g.slabs) {
      final top = s.limit(days);
      sum += math.max(0.0, math.min(kwh, top) - prev) * s.rate;
      if (kwh <= top) break;
      prev = top;
    }
    return sum;
  }

  /// Monthly kWh that fit a budget (total incl. fees and VAT), by bisection.
  static double kwhForBudget(Region region, Tariff tariff, BillInput base, double budget) {
    double total(double k) => compute(region, tariff, BillInput(
          kwh: k,
          days: base.days,
          profileId: base.profileId,
          fixedId: base.fixedId,
          customFixed: base.customFixed,
          surchargeRates: base.surchargeRates,
          otherFees: base.otherFees,
          vat: base.vat,
          optionalVat: base.optionalVat,
        )).total;
    if (total(0) > budget) return 0;
    var lo = 0.0, hi = 1000.0;
    while (total(hi) <= budget && hi < 1e7) {
      hi *= 2;
    }
    for (var i = 0; i < 60; i++) {
      final mid = (lo + hi) / 2;
      if (total(mid) <= budget) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return lo.floorToDouble();
  }
}
