/// Pure conversion arithmetic. Rates are "units per 1 USD" (as in the rates feed).
library;

/// Converts [amount] from currency [from] to [to] using USD-based [rates].
double? convert(double amount, String from, String to, Map<String, double> rates) {
  if (from == to) return amount;
  final f = from == 'USD' ? 1.0 : rates[from];
  final t = to == 'USD' ? 1.0 : rates[to];
  if (f == null || t == null || f <= 0) return null;
  return amount / f * t;
}

/// Units of [to] for 1 unit of [from].
double? rate(String from, String to, Map<String, double> rates) => convert(1, from, to, rates);

/// A remittance quote: what leaves your pocket and what arrives.
class Remittance {
  const Remittance({
    required this.sent,
    required this.fee,
    required this.marginPercent,
    required this.marketRate,
    required this.appliedRate,
    required this.received,
  });

  /// Amount converted (excluding the fee), in the source currency.
  final double sent;
  final double fee;
  final double marginPercent;
  final double marketRate;
  final double appliedRate;
  final double received;

  double get totalCost => sent + fee;

  /// Received ÷ total paid — the real rate you get after fee and margin.
  double get effectiveRate => totalCost == 0 ? 0 : received / totalCost;

  /// Value lost to fee + margin, expressed in the source currency.
  double get costVsMarket => marketRate == 0 ? 0 : totalCost - received / marketRate;
}

/// "I send [amount]": the fee is paid on top, the provider applies [marginPercent] below market.
Remittance sendQuote({
  required double amount,
  required double marketRate,
  double fee = 0,
  double marginPercent = 0,
}) {
  final applied = marketRate * (1 - marginPercent / 100);
  return Remittance(
    sent: amount,
    fee: fee,
    marginPercent: marginPercent,
    marketRate: marketRate,
    appliedRate: applied,
    received: amount * applied,
  );
}

/// "They must receive [target]": how much to send.
Remittance receiveQuote({
  required double target,
  required double marketRate,
  double fee = 0,
  double marginPercent = 0,
}) {
  final applied = marketRate * (1 - marginPercent / 100);
  final sent = applied <= 0 ? 0.0 : target / applied;
  return Remittance(
    sent: sent,
    fee: fee,
    marginPercent: marginPercent,
    marketRate: marketRate,
    appliedRate: applied,
    received: target,
  );
}
