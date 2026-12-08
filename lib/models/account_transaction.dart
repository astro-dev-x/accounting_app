import 'category.dart';

/// A single sale or expense. Money is stored as integer cents to avoid
/// floating-point rounding errors.
class AccountTransaction {
  const AccountTransaction({
    this.id,
    required this.category,
    required this.amountCents,
    required this.date,
    this.notes,
    this.createdAt,
    this.updatedAt,
  }) : assert(amountCents > 0, 'amountCents must be positive');

  final int? id;
  final TxCategory category;
  final int amountCents;

  /// Calendar date of the transaction (time component is midnight local).
  final DateTime date;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  TransactionType get type => category.type;
  bool get isSale => type == TransactionType.sale;

  /// Signed effect on the balance: positive for sales, negative for expenses.
  int get signedCents => isSale ? amountCents : -amountCents;

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'type': type.dbValue,
    'category': category.dbValue,
    'amount_cents': amountCents,
    'date': dateOnly(date).millisecondsSinceEpoch,
    'notes': notes,
    'created_at': createdAt?.millisecondsSinceEpoch,
    'updated_at': updatedAt?.millisecondsSinceEpoch,
  };

  factory AccountTransaction.fromMap(Map<String, Object?> map) {
    return AccountTransaction(
      id: map['id'] as int,
      category: TxCategory.fromDb(map['category'] as String),
      amountCents: map['amount_cents'] as int,
      date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
      notes: map['notes'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
    );
  }

  AccountTransaction copyWith({
    int? id,
    TxCategory? category,
    int? amountCents,
    DateTime? date,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AccountTransaction(
      id: id ?? this.id,
      category: category ?? this.category,
      amountCents: amountCents ?? this.amountCents,
      date: date ?? this.date,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
