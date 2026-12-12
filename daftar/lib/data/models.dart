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
  final int balance;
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
    required this.created,
    required this.lastAt,
    this.due,
  });

  bool get owes => balance > 0;
  bool get settled => balance == 0;

  bool overdue(DateTime now) => balance > 0 && due != null && due! < DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;

  DateTime? get dueDate => due == null ? null : DateTime.fromMillisecondsSinceEpoch(due!);

  factory Customer.fromRow(Map<String, Object?> r) => Customer(
        id: r['id'] as int,
        name: r['name'] as String,
        phone: (r['phone'] as String?) ?? '',
        note: (r['note'] as String?) ?? '',
        balance: (r['balance'] as int?) ?? 0,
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
  final String note;
  final int at;
  final int created;

  const Entry({
    required this.id,
    required this.customerId,
    required this.kind,
    required this.amount,
    this.note = '',
    required this.at,
    required this.created,
  });

  /// Effect on the customer's balance.
  int get signed => kind == EntryKind.credit ? amount : -amount;

  DateTime get date => DateTime.fromMillisecondsSinceEpoch(at);

  static EntryKind kindOf(int v) => v == 1 ? EntryKind.credit : EntryKind.payment;
  static int kindValue(EntryKind k) => k == EntryKind.credit ? 1 : 2;

  factory Entry.fromRow(Map<String, Object?> r) => Entry(
        id: r['id'] as int,
        customerId: r['customer_id'] as int,
        kind: kindOf(r['kind'] as int),
        amount: r['amount'] as int,
        note: (r['note'] as String?) ?? '',
        at: r['at'] as int,
        created: r['created'] as int,
      );

  Map<String, Object?> toRow() =>
      {'id': id, 'customer_id': customerId, 'kind': kindValue(kind), 'amount': amount, 'note': note, 'at': at, 'created': created};

  Entry copyWith({EntryKind? kind, int? amount, String? note, int? at}) => Entry(
        id: id,
        customerId: customerId,
        kind: kind ?? this.kind,
        amount: amount ?? this.amount,
        note: note ?? this.note,
        at: at ?? this.at,
        created: created,
      );
}

/// An entry with the customer's balance right after it, for the statement list.
class EntryLine {
  final Entry entry;
  final int balanceAfter;
  const EntryLine(this.entry, this.balanceAfter);
}

enum CustomerFilter { all, owing, overdue, settled }

enum CustomerSort { recent, highest, name }

class LedgerSummary {
  final int owed;
  final int advance;
  final int customers;
  final int owing;
  final int overdue;
  final int monthGiven;
  final int monthCollected;
  const LedgerSummary({
    this.owed = 0,
    this.advance = 0,
    this.customers = 0,
    this.owing = 0,
    this.overdue = 0,
    this.monthGiven = 0,
    this.monthCollected = 0,
  });
}

class MonthTotals {
  final int given;
  final int collected;
  final int entries;
  const MonthTotals(this.given, this.collected, this.entries);
  int get net => given - collected;
}
