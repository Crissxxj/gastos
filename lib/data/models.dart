import '../../core/constants.dart';

/// Categoría de gasto o ingreso (§6).
///
/// Modelo plano: vive en Firestore (colección `users/{uid}/categories`),
/// no en una base local. El `id` es el id del documento de Firestore.
class Category {
  const Category({
    required this.id,
    required this.name,
    required this.iconCode,
    required this.colorValue,
    required this.type,
    this.isDefault = false,
  });

  /// Id del documento (`userId/categories/{id}`).
  final String id;

  /// Nombre visible (1 a [AppConstants.maxCategoryNameLength] caracteres).
  final String name;

  /// CodePoint del icono de Material.
  final int iconCode;

  /// Color en formato ARGB de 32 bits.
  final int colorValue;

  /// `expense` | `income`.
  final String type;

  /// Es una de las 12 categorías iniciales (las "Otros" no se pueden borrar).
  final bool isDefault;

  TransactionType get transactionType => TransactionType.fromValue(type);

  Category copyWith({
    String? id,
    String? name,
    int? iconCode,
    int? colorValue,
    String? type,
    bool? isDefault,
  }) => Category(
    id: id ?? this.id,
    name: name ?? this.name,
    iconCode: iconCode ?? this.iconCode,
    colorValue: colorValue ?? this.colorValue,
    type: type ?? this.type,
    isDefault: isDefault ?? this.isDefault,
  );

  /// Firestore ↔ Dart.
  Map<String, Object?> toMap() => {
    'name': name,
    'iconCode': iconCode,
    'colorValue': colorValue,
    'type': type,
    'isDefault': isDefault,
  };

  factory Category.fromMap(String id, Map<String, Object?> map) => Category(
    id: id,
    name: map['name'] as String? ?? '',
    iconCode: map['iconCode'] as int? ?? 0,
    colorValue: map['colorValue'] as int? ?? 0,
    type: map['type'] as String? ?? TransactionType.expense.value,
    isDefault: map['isDefault'] as bool? ?? false,
  );

  @override
  bool operator ==(Object other) =>
      other is Category && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// Movimiento de ingreso o gasto (§6).
///
/// Modelo plano: vive en Firestore (colección `users/{uid}/transactions`).
/// El monto es **absoluto y en centavos** (siempre positivo): el tipo decide
/// si es gasto o ingreso.
class Transaction {
  const Transaction({
    required this.id,
    required this.amountCents,
    required this.type,
    required this.categoryId,
    required this.date,
    this.note,
  });

  /// Id del documento (`userId/transactions/{id}`).
  final String id;

  /// Monto absoluto en centavos (siempre positivo).
  final int amountCents;

  /// `expense` | `income`.
  final String type;

  /// Id de la categoría ([Category.id]).
  final String categoryId;

  /// Día del movimiento, normalizado a medianoche local.
  final DateTime date;

  /// Nota opcional, recortada a [AppConstants.maxNoteLength].
  final String? note;

  TransactionType get transactionType => TransactionType.fromValue(type);

  Transaction copyWith({
    String? id,
    int? amountCents,
    String? type,
    String? categoryId,
    DateTime? date,
    String? note,
  }) => Transaction(
    id: id ?? this.id,
    amountCents: amountCents ?? this.amountCents,
    type: type ?? this.type,
    categoryId: categoryId ?? this.categoryId,
    date: date ?? this.date,
    note: note ?? this.note,
  );

  /// Firestore ↔ Dart. La fecha se guarda como milisegundos epoch (int) para
  /// que las consultas por rango de mes sean simples y sin sorpresas de zona
  /// horaria.
  Map<String, Object?> toMap() => {
    'amountCents': amountCents,
    'type': type,
    'categoryId': categoryId,
    'date': date.millisecondsSinceEpoch,
    'note': note,
  };

  factory Transaction.fromMap(String id, Map<String, Object?> map) =>
      Transaction(
        id: id,
        amountCents: map['amountCents'] as int? ?? 0,
        type: map['type'] as String? ?? TransactionType.expense.value,
        categoryId: map['categoryId'] as String? ?? '',
        date: DateTime.fromMillisecondsSinceEpoch(
          map['date'] as int? ?? 0,
        ),
        note: map['note'] as String?,
      );

  @override
  bool operator ==(Object other) => other is Transaction && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Límite mensual de gasto por categoría (§6).
///
/// Modelo plano: vive en Firestore (colección `users/{uid}/budgets`). El id
/// del documento es determinista (`{categoryId}_{year}_{month}`): así el
/// "crear o actualizar" es idempotente y el servidor no permite duplicados.
class Budget {
  const Budget({
    required this.id,
    required this.categoryId,
    required this.limitCents,
    required this.year,
    required this.month,
    this.alerted80 = false,
    this.alerted100 = false,
  });

  /// Id del documento (`{categoryId}_{year}_{month}`).
  final String id;

  /// Id de la categoría ([Category.id]).
  final String categoryId;

  /// Límite mensual en centavos.
  final int limitCents;

  final int year;

  /// Mes del presupuesto (1-12).
  final int month;

  /// Ya se notificó el aviso del 80 %.
  final bool alerted80;

  /// Ya se notificó el exceso del 100 %.
  final bool alerted100;

  /// Id determinista del documento para una categoría en un mes.
  static String docId(String categoryId, int year, int month) =>
      '${categoryId}_$year${month.toString().padLeft(2, '0')}';

  /// Id estable y acotado (int) para las notificaciones del sistema:
  /// dos avisos por presupuesto (`id * 2` y `id * 2 + 1`).
  int get notificationId => (id.hashCode & 0x3FFFFFFF);

  DateTime get monthDate => DateTime(year, month);

  Budget copyWith({
    String? id,
    String? categoryId,
    int? limitCents,
    int? year,
    int? month,
    bool? alerted80,
    bool? alerted100,
  }) => Budget(
    id: id ?? this.id,
    categoryId: categoryId ?? this.categoryId,
    limitCents: limitCents ?? this.limitCents,
    year: year ?? this.year,
    month: month ?? this.month,
    alerted80: alerted80 ?? this.alerted80,
    alerted100: alerted100 ?? this.alerted100,
  );

  /// Firestore ↔ Dart.
  Map<String, Object?> toMap() => {
    'categoryId': categoryId,
    'limitCents': limitCents,
    'year': year,
    'month': month,
    'alerted80': alerted80,
    'alerted100': alerted100,
  };

  factory Budget.fromMap(String id, Map<String, Object?> map) => Budget(
    id: id,
    categoryId: map['categoryId'] as String? ?? '',
    limitCents: map['limitCents'] as int? ?? 0,
    year: map['year'] as int? ?? 0,
    month: map['month'] as int? ?? 1,
    alerted80: map['alerted80'] as bool? ?? false,
    alerted100: map['alerted100'] as bool? ?? false,
  );

  @override
  bool operator ==(Object other) => other is Budget && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
