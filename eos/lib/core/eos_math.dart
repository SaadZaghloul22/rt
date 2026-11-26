/// End-of-service gratuity rules (pure functions, no I/O).
///
/// Saudi Arabia — Labour Law, Articles 84, 85, 87 (unchanged by the amendments in force
/// since 19 Feb 2025): half a month's wage for each of the first five years and a full
/// month for each year after, on the last *actual* wage (basic + allowances). Fractions
/// of a year count pro rata. On resignation: nothing under 2 years, one third for 2–5
/// years, two thirds for 5–10 years, full from 10 years (Art. 85); full in the cases of
/// Art. 87. No award when the contract is terminated under Art. 80 or during probation.
///
/// UAE — Federal Decree-Law 33/2021, Article 51: after at least one year of continuous
/// service, 21 days of *basic* wage per year for the first five years and 30 days per year
/// after; fractions pro rata; daily wage = basic / 30; total capped at two years' wage;
/// days of unpaid absence are not counted. Resignation no longer reduces the gratuity.
library;

enum Country { sa, ae }

enum Reason {
  /// Contract ended / terminated by the employer / mutual agreement.
  employer,

  /// Employee resigned (Saudi Art. 85 reductions apply; none in the UAE).
  resignation,

  /// Saudi Art. 87: force majeure, or a female worker within 6 months of marriage
  /// or 3 months of childbirth — full award even on resignation.
  article87,

  /// Saudi Art. 80 dismissal (no award).
  article80,

  /// Termination during probation (no award).
  probation,
}

const daysPerYear = 365.0;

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

/// Days of service between two dates (end date inclusive), minus days not counted.
Service serviceBetween(DateTime start, DateTime end, {int excludedDays = 0}) {
  final s = DateTime.utc(start.year, start.month, start.day);
  final e = DateTime.utc(end.year, end.month, end.day);
  final days = e.difference(s).inDays + 1 - excludedDays;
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
    this.capped = false,
    this.notEligibleReason,
  });

  final Service service;

  /// Award before the resignation factor / cap.
  final double full;

  /// 0, 1/3, 2/3 or 1.
  final double factor;
  final double amount;

  /// Portion earned in the first five years and after them (before factor).
  final double firstPart;
  final double secondPart;
  final bool capped;

  /// Key of the explanation when the amount is zero.
  final String? notEligibleReason;
}

/// Saudi Art. 85 factor for a resignation after [years] of service: one third for
/// "not less than two and not more than five" years, two thirds for "more than five and
/// less than ten", full for ten or more.
double saudiResignationFactor(double years) {
  if (years < 2) return 0;
  if (years <= 5) return 1 / 3;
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
      factor = 1;
    case Reason.resignation:
      factor = saudiResignationFactor(y);
      if (factor == 0) why = 'sa_resign_under2';
    case Reason.article80:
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
  if (reason == Reason.probation) {
    return Gratuity(service: service, full: 0, factor: 0, amount: 0, firstPart: 0, secondPart: 0, notEligibleReason: 'probation');
  }
  if (y < 1) {
    return Gratuity(service: service, full: 0, factor: 0, amount: 0, firstPart: 0, secondPart: 0, notEligibleReason: 'ae_under1');
  }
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
    capped: capped,
  );
}

/// Payment for unused annual leave: daily wage × days (wage / 30).
double leavePay(double monthlyWage, double days) => days <= 0 ? 0 : monthlyWage / 30 * days;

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
  return country == Country.sa
      ? saudi(monthlyWage: wage, service: s, reason: reason)
      : uae(basicWage: wage, service: s, reason: reason);
}
