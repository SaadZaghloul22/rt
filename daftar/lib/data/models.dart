/// A credit entry (the shop gave goods or money on account) raises what the customer owes;
/// a payment lowers it.
enum EntryKind { credit, payment }

/// Which half of the book an account is in. For a supplier everything is mirrored:
/// a credit is what the shop bought without paying, a payment is what the shop paid,
/// and a positive balance is what the shop owes them.
enum Side {
  customer,
  supplier;

  bool get isSupplier => this == supplier;
}

class Customer {
  final int id;
  final Side side;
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

  /// When a WhatsApp reminder was last opened for them (ms), so nobody is reminded twice in a day.
  final int? reminded;

  const Customer({
    required this.id,
    this.side = Side.customer,
    required this.name,
    this.phone = '',
    this.note = '',
    this.balance = 0,
    this.others = const {},
    required this.created,
    required this.lastAt,
    this.due,
    this.reminded,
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

  bool remindedOn(DateTime day) =>
      reminded != null && reminded! >= DateTime(day.year, day.month, day.day).millisecondsSinceEpoch;

  DateTime? get dueDate => due == null ? null : DateTime.fromMillisecondsSinceEpoch(due!);

  factory Customer.fromRow(Map<String, Object?> r, [Map<String, int> others = const {}]) => Customer(
        id: r['id'] as int,
        side: r['side'] == 1 ? Side.supplier : Side.customer,
        name: r['name'] as String,
        phone: (r['phone'] as String?) ?? '',
        note: (r['note'] as String?) ?? '',
        balance: (r['balance'] as int?) ?? 0,
        others: others,
        created: r['created'] as int,
        lastAt: r['last_at'] as int,
        due: r['due'] as int?,
        reminded: r['reminded'] as int?,
      );

  Map<String, Object?> toJson() =>
      {'id': id, if (side.isSupplier) 'side': 1, 'name': name, 'phone': phone, 'note': note, 'created': created, 'last_at': lastAt, 'due': due, 'reminded': ?reminded};
}

/// One line of an invoice. [qty] and [price] are thousandths, like every amount.
class Item {
  final String name;
  final int qty;
  final int price;
  const Item({required this.name, this.qty = 1000, required this.price});

  /// Quantity times price, rounded to what the currency can show.
  int total(int decimals) {
    final step = switch (decimals) { 0 => 1000, 1 => 100, 2 => 10, _ => 1 };
    return (qty * price / (1000 * step)).round() * step;
  }

  static int sum(List<Item> items, int decimals) => items.fold(0, (t, i) => t + i.total(decimals));

  factory Item.fromRow(Map<String, Object?> r) => Item(name: r['name'] as String, qty: r['qty'] as int, price: r['price'] as int);

  Map<String, Object?> toRow(int entryId, int pos) => {'entry_id': entryId, 'pos': pos, 'name': name, 'qty': qty, 'price': price};

  @override
  bool operator ==(Object other) => other is Item && other.name == name && other.qty == qty && other.price == price;

  @override
  int get hashCode => Object.hash(name, qty, price);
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

  /// What was bought, when the owner listed it; the amount is their total.
  final List<Item> items;

  const Entry({
    required this.id,
    required this.customerId,
    required this.kind,
    required this.amount,
    this.currency = '',
    this.note = '',
    required this.at,
    required this.created,
    this.items = const [],
  });

  /// Effect on the customer's balance in [currency].
  int get signed => kind == EntryKind.credit ? amount : -amount;

  DateTime get date => DateTime.fromMillisecondsSinceEpoch(at);

  static EntryKind kindOf(int v) => v == 1 ? EntryKind.credit : EntryKind.payment;
  static int kindValue(EntryKind k) => k == EntryKind.credit ? 1 : 2;

  factory Entry.fromRow(Map<String, Object?> r, [List<Item> items = const []]) => Entry(
        id: r['id'] as int,
        customerId: r['customer_id'] as int,
        kind: kindOf(r['kind'] as int),
        amount: r['amount'] as int,
        currency: (r['currency'] as String?) ?? '',
        note: (r['note'] as String?) ?? '',
        at: r['at'] as int,
        created: r['created'] as int,
        items: items,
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

  Entry copyWith({EntryKind? kind, int? amount, String? currency, String? note, int? at, List<Item>? items}) => Entry(
        id: id,
        customerId: customerId,
        kind: kind ?? this.kind,
        amount: amount ?? this.amount,
        currency: currency ?? this.currency,
        note: note ?? this.note,
        at: at ?? this.at,
        created: created,
        items: items ?? this.items,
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
