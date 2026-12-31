import 'frac.dart';

/// Units people measure land and flats in, by square metres.
enum LandUnit {
  metre(1),

  /// Egypt: 1 feddan = 24 qirat = 576 sahm = 4200 5/6 m2.
  feddan(25205 / 6),
  qirat(25205 / 144),

  /// The metric dunam of the Levant and the Gulf; Iraq's is larger, so its owners enter square metres.
  dunam(1000);

  final double metres;
  const LandUnit(this.metres);

  bool get egyptian => this == feddan || this == qirat;
}

/// Whole qirats and the sahms left over (24 sahm to a qirat), rounded to a hundredth of a sahm.
typedef Qirats = ({int qirat, double sahm});

Qirats _split(double sahms) {
  final cents = (sahms * 100).round();
  final q = cents ~/ 2400;
  return (qirat: q, sahm: (cents - q * 2400) / 100);
}

/// [share] of any property counted as 24 qirats.
Qirats propertyQirats(Frac share) => _split(share.n * 576 / share.d);

/// What [share] of a piece of land comes to.
class LandShare {
  final double metres;

  /// Feddans, qirats and sahms, for land measured the Egyptian way.
  final ({int feddan, int qirat, double sahm})? egyptian;
  const LandShare(this.metres, this.egyptian);
}

LandShare landShare(Frac share, double area, LandUnit unit) {
  final metres = area * unit.metres * share.value;
  if (!unit.egyptian) return LandShare(metres, null);
  final sahms = area * (unit == LandUnit.feddan ? 576 : 24) * share.value;
  final q = _split(sahms);
  return LandShare(metres, (feddan: q.qirat ~/ 24, qirat: q.qirat % 24, sahm: q.sahm));
}
