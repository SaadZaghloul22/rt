/// End-of-service gratuity rules for the six Gulf states (pure functions, no I/O).
///
/// Saudi Arabia — Labour Law, Articles 84, 85, 87: half a month's wage for each of the
/// first five years and a full month for each year after, on the last *actual* wage
/// (basic + allowances); fractions pro rata. Resignation: nothing under 2 years, one
/// third for 2–5, two thirds for more than 5 and under 10, full from 10 (Art. 85); full
/// in the cases of Art. 87. Nothing under Art. 80 or during probation.
///
/// UAE — Federal Decree-Law 33/2021, Article 51: after one year, 21 days of *basic*
/// wage per year for the first five years and 30 days per year after; daily wage =
/// basic / 30; capped at two years' wage. Resignation does not reduce it.
///
/// Kuwait — Law 6/2010, Article 51(b) (monthly-paid): 15 days' wage for each of the
/// first five years and a month's wage for each year after, capped at a year and a half
/// of wage; fractions pro rata; daily wage = monthly / 26 working days (Art. 67 basis,
/// the usual practice). Resignation (Art. 53): nothing under 3 years, half for 3 to under
/// 5, two thirds for 5 to under 10, full from 10. Full award when the employer ends the
/// contract or a female worker resigns within a year of marriage (Art. 52). Nothing on
/// dismissal under Art. 41(a).
///
/// Qatar — Law 14/2004, Article 54: after one year, at least three weeks (21 days) of
/// the last *basic* wage per year, fractions pro rata; daily wage = basic / 30. No
/// reduction on resignation. Nothing on dismissal under Art. 61.
///
/// Bahrain — Law 36/2012, Article 116: half a month's wage for each of the first three
/// years and a month for each year after, fractions pro rata, on the last basic wage plus
/// any social allowance. No reduction on resignation; nothing on dismissal under Art. 107.
/// Since 1 March 2024 it is funded through the Social Insurance Organization (SIO) with
/// the same formula.
///
/// Oman — Labour Law (Royal Decree 53/2023, in force 31 July 2023), Art. 61: at least a
/// month's basic wage for each year of service, pro rata. Service before 31 July 2023 is
/// counted under the old law (35/2003): half a month for each of the first three years
/// and a month for each year after, on the last basic wage (Ministry of Labour
/// clarification). From 19 July 2027 the savings system of the Social Protection Law
/// (Royal Decree 52/2023, as amended by 60/2025) replaces the gratuity for later service.
library;

enum Country { sa, ae, kw, qa, bh, om }

enum Reason {
  /// Contract ended / terminated by the employer / mutual agreement.
  employer,

  /// Employee resigned.
  resignation,

  /// Saudi Art. 87: force majeure, or a female worker within 6 months of marriage
  /// or 3 months of childbirth — full award even on resignation.
  article87,

  /// Saudi Art. 80 dismissal (no award).
  article80,

  /// Termination during probation (no award; Saudi Arabia and the UAE).
  probation,

  /// Kuwait Art. 52: a female worker who resigns within a year of marriage (full award).
  marriage,

  /// Dismissal for gross misconduct without award: Kuwait Art. 41(a), Qatar Art. 61,
  /// Bahrain Art. 107.
  misconduct,
}

const daysPerYear = 365.0;

/// Oman: the 2023 Labour Law took effect on this day.
final omanNewLaw = DateTime.utc(2023, 7, 31);

/// Oman: the savings system replaces the gratuity for service from this day.
final omanSavings = DateTime.utc(2027, 7, 19);

/// Per-country facts used by the screens.
class CountryInfo {
  const CountryInfo(this.flag, this.currency, this.decimals);
  final String flag;

  /// Text key of the currency.
  final String currency;

  /// Decimal places for amounts (three for the dinar and the rial omani).
  final int decimals;
}

const countryInfo = <Country, CountryInfo>{
  Country.sa: CountryInfo('🇸🇦', 'sar', 2),
  Country.ae: CountryInfo('🇦🇪', 'aed', 2),
  Country.kw: CountryInfo('🇰🇼', 'kwd', 3),
  Country.qa: CountryInfo('🇶🇦', 'qar', 2),
  Country.bh: CountryInfo('🇧🇭', 'bhd', 3),
  Country.om: CountryInfo('🇴🇲', 'omr', 3),
};

/// The reasons offered for each country, in display order.
List<Reason> reasonsFor(Country c) => switch (c) {
      Country.sa => const [Reason.employer, Reason.resignation, Reason.article87, Reason.article80, Reason.probation],
      Country.ae => const [Reason.employer, Reason.resignation, Reason.probation],
      Country.kw => const [Reason.employer, Reason.resignation, Reason.marriage, Reason.misconduct],
      Country.qa => const [Reason.employer, Reason.resignation, Reason.misconduct],
      Country.bh => const [Reason.employer, Reason.resignation, Reason.misconduct],
      Country.om => const [Reason.employer, Reason.resignation],
    };

/// Text key of a reason's label for a country.
String reasonKey(Country c, Reason r) => r == Reason.misconduct ? 'r_misconduct_${c.name}' : 'r_${r.name}';

/// Daily wage used by a country's rules.
double dailyWage(Country c, double monthly) => c == Country.kw ? monthly / 26 : monthly / 30;

class Service {
  const Service(this.totalDays);
  final int totalDays;

  double get years => totalDays / daysPerYear;

  /// Whole years, months and days, for display.
  ({int years, int months, int days}) get parts {
    var d = totalDays;
    final y = d ~/ 365;
    d -= y * 365;
    final m = d ~/ 30;
    d -= m * 30;
    return (years: y, months: m, days: d);
  }
}

DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// Days from [a] to [b] inclusive (0 if b is before a).
int _daysIncl(DateTime a, DateTime b) {
  final n = _day(b).difference(_day(a)).inDays + 1;
  return n < 0 ? 0 : n;
}

/// Days of service between two dates (end date inclusive), minus days not counted.
Service serviceBetween(DateTime start, DateTime end, {int excludedDays = 0}) {
  final days = _daysIncl(start, end) - excludedDays;
  return Service(days < 0 ? 0 : days);
}

class Gratuity {
  const Gratuity({
    required this.service,
    required this.full,
    required this.factor,
    required this.amount,
    required this.firstPart,
    required this.secondPart,
    this.firstKey = 'first5',
    this.secondKey = 'after5',
    this.cap,
    this.capped = false,
    this.notEligibleReason,
    this.noteKey,
  });

  final Service service;

  /// Award before the resignation factor / cap.
  final double full;

  /// 0, 1/3, 1/2, 2/3 or 1.
  final double factor;
  final double amount;

  /// The two portions of the award (before factor) and the text keys naming them.
  final double firstPart;
  final double secondPart;
  final String firstKey;
  final String secondKey;

  /// Legal ceiling, where there is one.
  final double? cap;
  final bool capped;

  /// Key of the explanation when the amount is zero.
  final String? notEligibleReason;

  /// Key of an extra explanation shown with the result.
  final String? noteKey;
}

Gratuity _none(Service s, String why, {String firstKey = 'first5', String secondKey = 'after5'}) => Gratuity(
    service: s, full: 0, factor: 0, amount: 0, firstPart: 0, secondPart: 0, firstKey: firstKey, secondKey: secondKey, notEligibleReason: why);

/// Saudi Art. 85 factor for a resignation after [years] of service: one third for
/// "not less than two and not more than five" years, two thirds for "more than five and
/// less than ten", full for ten or more.
double saudiResignationFactor(double years) {
  if (years < 2) return 0;
  if (years <= 5) return 1 / 3;
  if (years < 10) return 2 / 3;
  return 1;
}

/// Kuwait Art. 53 factor for a resignation: nothing under 3 years, half for 3 to under
/// 5, two thirds for 5 to under 10, full from 10.
double kuwaitResignationFactor(double years) {
  if (years < 3) return 0;
  if (years < 5) return 1 / 2;
  if (years < 10) return 2 / 3;
  return 1;
}

Gratuity saudi({required double monthlyWage, required Service service, required Reason reason}) {
  final y = service.years;
  final first = monthlyWage * 0.5 * (y < 5 ? y : 5);
  final second = y > 5 ? monthlyWage * (y - 5) : 0.0;
  final full = first + second;
  double factor;
  String? why;
  switch (reason) {
    case Reason.employer:
    case Reason.article87:
    case Reason.marriage:
      factor = 1;
    case Reason.resignation:
      factor = saudiResignationFactor(y);
      if (factor == 0) why = 'sa_resign_under2';
    case Reason.article80:
    case Reason.misconduct:
      factor = 0;
      why = 'sa_art80';
    case Reason.probation:
      factor = 0;
      why = 'probation';
  }
  if (service.totalDays == 0) why ??= 'no_service';
  return Gratuity(
    service: service,
    full: full,
    factor: factor,
    amount: full * factor,
    firstPart: first,
    secondPart: second,
    notEligibleReason: why,
  );
}

Gratuity uae({required double basicWage, required Service service, required Reason reason}) {
  final y = service.years;
  final daily = basicWage / 30;
  if (reason == Reason.probation) return _none(service, 'probation');
  if (y < 1) return _none(service, 'ae_under1');
  final first = daily * 21 * (y < 5 ? y : 5);
  final second = y > 5 ? daily * 30 * (y - 5) : 0.0;
  final full = first + second;
  final cap = basicWage * 24;
  final capped = full > cap;
  return Gratuity(
    service: service,
    full: full,
    factor: 1,
    amount: capped ? cap : full,
    firstPart: first,
    secondPart: second,
    cap: cap,
    capped: capped,
  );
}

Gratuity kuwait({required double monthlyWage, required Service service, required Reason reason}) {
  final y = service.years;
  final daily = monthlyWage / 26;
  final first = daily * 15 * (y < 5 ? y : 5);
  final second = y > 5 ? monthlyWage * (y - 5) : 0.0;
  final full = first + second;
  final cap = monthlyWage * 18;
  final capped = full > cap;
  final base = capped ? cap : full;
  double factor;
  String? why;
  switch (reason) {
    case Reason.resignation:
      factor = kuwaitResignationFactor(y);
      if (factor == 0) why = 'kw_resign_under3';
    case Reason.misconduct:
    case Reason.article80:
      factor = 0;
      why = 'kw_art41';
    default:
      factor = 1;
  }
  if (service.totalDays == 0) why ??= 'no_service';
  return Gratuity(
    service: service,
    full: full,
    factor: factor,
    amount: base * factor,
    firstPart: first,
    secondPart: second,
    cap: cap,
    capped: capped,
    notEligibleReason: why,
  );
}

Gratuity qatar({required double basicWage, required Service service, required Reason reason}) {
  final y = service.years;
  if (reason == Reason.misconduct || reason == Reason.article80) return _none(service, 'qa_art61', firstKey: 'qa_part');
  if (y < 1) return _none(service, 'qa_under1', firstKey: 'qa_part');
  final full = basicWage / 30 * 21 * y;
  return Gratuity(service: service, full: full, factor: 1, amount: full, firstPart: full, secondPart: 0, firstKey: 'qa_part');
}

Gratuity bahrain({required double monthlyWage, required Service service, required Reason reason}) {
  final y = service.years;
  if (reason == Reason.misconduct || reason == Reason.article80) {
    return _none(service, 'bh_art107', firstKey: 'first3', secondKey: 'after3');
  }
  if (service.totalDays == 0) return _none(service, 'no_service', firstKey: 'first3', secondKey: 'after3');
  final first = monthlyWage * 0.5 * (y < 3 ? y : 3);
  final second = y > 3 ? monthlyWage * (y - 3) : 0.0;
  final full = first + second;
  return Gratuity(
    service: service,
    full: full,
    factor: 1,
    amount: full,
    firstPart: first,
    secondPart: second,
    firstKey: 'first3',
    secondKey: 'after3',
    noteKey: 'bh_sio',
  );
}

/// Oman: [start] and [end] give the split between the old and new law; [service] is the
/// counted service (after excluded days), which is taken off the later period first.
Gratuity oman({required double basicWage, required DateTime start, required DateTime end, required Service service, required Reason reason}) {
  final lastDay = _day(end).isBefore(omanSavings) ? _day(end) : omanSavings.subtract(const Duration(days: 1));
  final beforeEnd = omanNewLaw.subtract(const Duration(days: 1));
  var oldDays = _daysIncl(start, _day(lastDay).isBefore(beforeEnd) ? lastDay : beforeEnd);
  final fromNew = _day(start).isAfter(omanNewLaw) ? _day(start) : omanNewLaw;
  var newDays = _daysIncl(fromNew, lastDay);
  // Excluded days come off the later period first.
  var excess = _daysIncl(start, end) - service.totalDays;
  if (excess > 0) {
    final cut = excess < newDays ? excess : newDays;
    newDays -= cut;
    excess -= cut;
    oldDays = oldDays - excess < 0 ? 0 : oldDays - excess;
  }
  final oy = oldDays / daysPerYear;
  final ny = newDays / daysPerYear;
  final first = basicWage * (0.5 * (oy < 3 ? oy : 3) + (oy > 3 ? oy - 3 : 0));
  final second = basicWage * ny;
  final full = first + second;
  final note = _day(end).isBefore(omanSavings) ? null : 'om_savings';
  if (service.totalDays == 0) {
    return Gratuity(
        service: service, full: 0, factor: 0, amount: 0, firstPart: 0, secondPart: 0,
        firstKey: 'om_old', secondKey: 'om_new', notEligibleReason: 'no_service', noteKey: note);
  }
  return Gratuity(
    service: service,
    full: full,
    factor: 1,
    amount: full,
    firstPart: first,
    secondPart: second,
    firstKey: 'om_old',
    secondKey: 'om_new',
    noteKey: note,
  );
}

/// Payment for unused annual leave: the country's daily wage × days.
double leavePay(double monthlyWage, double days, {Country country = Country.sa}) =>
    days <= 0 ? 0 : dailyWage(country, monthlyWage) * days;

/// Full calculation for the chosen country.
Gratuity calculate({
  required Country country,
  required double wage,
  required DateTime start,
  required DateTime end,
  required Reason reason,
  int excludedDays = 0,
}) {
  final s = serviceBetween(start, end, excludedDays: excludedDays);
  final r = reasonsFor(country).contains(reason) ? reason : Reason.employer;
  return switch (country) {
    Country.sa => saudi(monthlyWage: wage, service: s, reason: r),
    Country.ae => uae(basicWage: wage, service: s, reason: r),
    Country.kw => kuwait(monthlyWage: wage, service: s, reason: r),
    Country.qa => qatar(basicWage: wage, service: s, reason: r),
    Country.bh => bahrain(monthlyWage: wage, service: s, reason: r),
    Country.om => oman(basicWage: wage, start: start, end: end, service: s, reason: r),
  };
}
