/// A credit entry (the shop gave goods or money on account) raises what the customer owes;
/// a payment lowers it.
enum EntryKind { credit, payment }

class Customer {
  final int id;
  final String name;
  final String phone;
  final String note;

  /// Thousandths of the currency. Positive: the customer owes the shop.
  /// Negative: the shop holds the customer's money (paid in advance).
  /// This is the balance in the shop's own currency; [others] has the rest.
  final int balance;

  /// Balances in other currencies, by currency code. Never added to [balance].
  final Map<String, int> others;
  final int created;
  final int lastAt;

  /// When the customer promised to pay (start of that day, ms), cleared when the balance is settled.
  final int? due;

  const Customer({
    required this.id,
    required this.name,
    this.phone = '',
    this.note = '',
    this.balance = 0,
    this.others = const {},
    required this.created,
    required this.lastAt,
    this.due,
  });

  /// Every balance by currency code, '' being the shop's own currency.
  Map<String, int> get balances => {'': balance, ...others};

  int balanceIn(String currency) => currency.isEmpty ? balance : (others[currency] ?? 0);

  /// The balances that are not zero, the shop's own currency first.
  List<(String, int)> get open => [
        for (final b in balances.entries)
          if (b.value != 0) (b.key, b.value),
      ];

  /// Owes in at least one currency.
  bool get owes => balance > 0 || others.values.any((v) => v > 0);
  bool get settled => open.isEmpty;

  /// The shop holds money of theirs and they owe nothing.
  bool get inCredit => !owes && !settled;

  bool overdue(DateTime now) => owes && due != null && due! < DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;

  DateTime? get dueDate => due == null ? null : DateTime.fromMillisecondsSinceEpoch(due!);

  factory Customer.fromRow(Map<String, Object?> r, [Map<String, int> others = const {}]) => Customer(
        id: r['id'] as int,
        name: r['name'] as String,
        phone: (r['phone'] as String?) ?? '',
        note: (r['note'] as String?) ?? '',
        balance: (r['balance'] as int?) ?? 0,
        others: others,
        created: r['created'] as int,
        lastAt: r['last_at'] as int,
        due: r['due'] as int?,
      );

  Map<String, Object?> toJson() =>
      {'id': id, 'name': name, 'phone': phone, 'note': note, 'created': created, 'last_at': lastAt, 'due': due};
}

class Entry {
  final int id;
  final int customerId;
  final EntryKind kind;
  final int amount;

  /// '' for the shop's own currency, otherwise a currency code.
  final String currency;
  final String note;
  final int at;
  final int created;

  const Entry({
    required this.id,
    required this.customerId,
    required this.kind,
    required this.amount,
    this.currency = '',
    this.note = '',
    required this.at,
    required this.created,
  });

  /// Effect on the customer's balance in [currency].
  int get signed => kind == EntryKind.credit ? amount : -amount;

  DateTime get date => DateTime.fromMillisecondsSinceEpoch(at);

  static EntryKind kindOf(int v) => v == 1 ? EntryKind.credit : EntryKind.payment;
  static int kindValue(EntryKind k) => k == EntryKind.credit ? 1 : 2;

  factory Entry.fromRow(Map<String, Object?> r) => Entry(
        id: r['id'] as int,
        customerId: r['customer_id'] as int,
        kind: kindOf(r['kind'] as int),
        amount: r['amount'] as int,
        currency: (r['currency'] as String?) ?? '',
        note: (r['note'] as String?) ?? '',
        at: r['at'] as int,
        created: r['created'] as int,
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'customer_id': customerId,
        'kind': kindValue(kind),
        'amount': amount,
        'currency': currency,
        'note': note,
        'at': at,
        'created': created,
      };

  Entry copyWith({EntryKind? kind, int? amount, String? currency, String? note, int? at}) => Entry(
        id: id,
        customerId: customerId,
        kind: kind ?? this.kind,
        amount: amount ?? this.amount,
        currency: currency ?? this.currency,
        note: note ?? this.note,
        at: at ?? this.at,
        created: created,
      );
}

/// An entry with the customer's balance (in that entry's currency) right after it, for the statement list.
class EntryLine {
  final Entry entry;
  final int balanceAfter;
  const EntryLine(this.entry, this.balanceAfter);
}

enum CustomerFilter { all, owing, overdue, settled }

enum CustomerSort { recent, highest, name }

/// Totals of one currency besides the shop's own.
class CurrencyTotals {
  final int owed;
  final int advance;
  final int monthCollected;
  const CurrencyTotals({this.owed = 0, this.advance = 0, this.monthCollected = 0});
}

class LedgerSummary {
  /// Money amounts here are in the shop's own currency; [others] has the rest by currency code.
  final int owed;
  final int advance;
  final int customers;
  final int owing;
  final int overdue;
  final int monthGiven;
  final int monthCollected;
  final Map<String, CurrencyTotals> others;
  const LedgerSummary({
    this.owed = 0,
    this.advance = 0,
    this.customers = 0,
    this.owing = 0,
    this.overdue = 0,
    this.monthGiven = 0,
    this.monthCollected = 0,
    this.others = const {},
  });
}

class MonthTotals {
  final int given;
  final int collected;
  final int entries;
  const MonthTotals([this.given = 0, this.collected = 0, this.entries = 0]);
  int get net => given - collected;
}
