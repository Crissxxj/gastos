import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/models.dart';
import 'package:gastos/data/repositories/budget_repository.dart';
import 'package:gastos/data/repositories/category_repository.dart';
import 'package:gastos/data/repositories/debt_repository.dart';
import 'package:gastos/data/repositories/transaction_repository.dart';
import 'package:gastos/providers/auth_providers.dart';
import 'package:gastos/providers/budget_providers.dart';
import 'package:gastos/providers/category_providers.dart';
import 'package:gastos/providers/debt_providers.dart';
import 'package:gastos/providers/service_providers.dart';
import 'package:gastos/providers/transaction_providers.dart';
import 'package:gastos/services/account_deletion_service.dart';
import 'package:gastos/services/auth_service.dart';
import 'package:gastos/services/notification_service.dart';

/// Estado compartido entre los tres repositorios en memoria: permite que el
/// borrado de una categoría reasigne movimientos y presupuestos, igual que
/// hace la implementación de Firestore.
class FakeStore {
  final Map<String, Category> categories = {};
  final Map<String, Transaction> transactions = {};
  final Map<String, Budget> budgets = {};
  final Map<String, Debt> debts = {};

  final Map<int, void Function()> _changeListeners = {};
  int _nextListenerId = 0;

  int addChangeListener(void Function() listener) {
    final id = _nextListenerId++;
    _changeListeners[id] = listener;
    return id;
  }

  void removeChangeListener(int id) => _changeListeners.remove(id);

  void notifyChanges() {
    for (final listener in Map.of(_changeListeners).values) {
      listener();
    }
  }
}

/// Repositorio de categorías en memoria, con las mismas reglas de negocio
/// que la implementación de Firestore (§6): nombres únicos por tipo, la
/// categoría "Otros" protegida y borrado con reasignación al "Otros".
class InMemoryCategoryRepository implements CategoryRepository {
  InMemoryCategoryRepository(this._store);

  final FakeStore _store;

  @override
  Stream<List<Category>> watchAll() => _watchAll(
        () => [
          for (final category in _store.categories.values) category,
        ]..sort(_compareAll),
      );

  @override
  Future<List<Category>> getAll() async => watchAll().first;

  @override
  Stream<List<Category>> watchByType(TransactionType type) => _watchAll(
        () => [
          for (final category in _store.categories.values)
            if (category.type == type.value) category,
        ]..sort(_compareByName),
      );

  @override
  Future<List<Category>> getByType(TransactionType type) async =>
      watchByType(type).first;

  @override
  Future<Category?> getById(String id) async => _store.categories[id];

  @override
  Future<Category?> findOther(TransactionType type) async {
    for (final category in _store.categories.values) {
      if (category.type == type.value &&
          category.name == CategoryVisuals.otherName) {
        return category;
      }
    }
    return null;
  }

  @override
  Future<String> create({
    required String name,
    required int iconCode,
    required int colorValue,
    required TransactionType type,
    bool isDefault = false,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw const InvalidCategoryNameException();
    await _ensureNameIsFree(trimmed, type);

    final id = _newId();
    _store.categories[id] = Category(
      id: id,
      name: trimmed,
      iconCode: iconCode,
      colorValue: colorValue,
      type: type.value,
      isDefault: isDefault,
    );
    _store.notifyChanges();
    return id;
  }

  @override
  Future<void> update({
    required String id,
    required String name,
    required int iconCode,
    required int colorValue,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw const InvalidCategoryNameException();

    final category = _store.categories[id];
    if (category == null) throw CategoryNotFoundException(id);

    final type = TransactionType.fromValue(category.type);
    await _ensureNameIsFree(trimmed, type, ignoreId: id);

    _store.categories[id] = category.copyWith(
      name: trimmed,
      iconCode: iconCode,
      colorValue: colorValue,
    );
    _store.notifyChanges();
  }

  @override
  Future<void> delete(String id) async {
    final category = _store.categories[id];
    if (category == null) throw CategoryNotFoundException(id);

    if (category.isDefault && category.name == CategoryVisuals.otherName) {
      throw const ProtectedCategoryException();
    }

    final type = TransactionType.fromValue(category.type);
    final other = await findOther(type);

    // Los movimientos pasan al "Otros" del mismo tipo.
    if (other != null && other.id != id) {
      for (final entry in _store.transactions.entries) {
        if (entry.value.categoryId == id) {
          _store.transactions[entry.key] =
              entry.value.copyWith(categoryId: other.id);
        }
      }
    }

    // Sus presupuestos se borran.
    _store.budgets.removeWhere((_, budget) => budget.categoryId == id);
    _store.categories.remove(id);
    _store.notifyChanges();
  }

  @override
  Future<void> restoreDefaults() async {
    for (final id in _store.categories.keys.toList()) {
      final category = _store.categories[id]!;
      if (!category.isDefault) {
        await delete(category.id);
      }
    }

    final existing = {
      for (final category in _store.categories.values)
        '${category.type}:${category.name}',
    };

    final defaults = CategoryVisuals.defaultCategories;
    for (var i = 0; i < defaults.length; i++) {
      final entry = defaults[i];
      final type = i < CategoryVisuals.defaultExpenseCount
          ? TransactionType.expense
          : TransactionType.income;

      if (existing.contains('${type.value}:${entry.name}')) continue;

      await create(
        name: entry.name,
        iconCode: entry.icon.codePoint,
        colorValue: CategoryVisuals.colorToValue(entry.color),
        type: type,
        isDefault: true,
      );
    }
  }

  @override
  Future<void> ensureDefaults() async {
    if (_store.categories.isNotEmpty) return;
    await restoreDefaults();
  }

  Future<void> _ensureNameIsFree(
    String name,
    TransactionType type, {
    String? ignoreId,
  }) async {
    final normalized = name.toLowerCase();
    final existing = _store.categories.values.any(
      (category) =>
          category.id != ignoreId &&
          category.type == type.value &&
          category.name.toLowerCase() == normalized,
    );
    if (existing) throw DuplicateCategoryException(name);
  }

  Stream<X> _watchAll<X>(X Function() compute) {
    late StreamController<X> controller;
    void emit() {
      if (!controller.isClosed) controller.add(compute());
    }

    controller = StreamController<X>(
      onListen: () {
        final listenerId = _store.addChangeListener(emit);
        controller.onCancel = () => _store.removeChangeListener(listenerId);
        // Estado inicial: como hacen las snapshots() de Firestore.
        emit();
      },
    );
    return controller.stream;
  }

  String _newId() => 'c${_store.categories.length + 1}'
      '_${DateTime.now().microsecondsSinceEpoch}';

  static int _compareAll(Category a, Category b) {
    final byType = a.type.compareTo(b.type);
    return byType != 0 ? byType : _compareByName(a, b);
  }

  static int _compareByName(Category a, Category b) =>
      a.name.toLowerCase().compareTo(b.name.toLowerCase());
}

/// Repositorio de movimientos en memoria, con las mismas reglas que la
/// implementación de Firestore: monto > 0, fechas normalizadas a medianoche,
/// filtros del historial en memoria y totales agregados en el cliente.
class InMemoryTransactionRepository implements TransactionRepository {
  InMemoryTransactionRepository(this._store);

  final FakeStore _store;

  List<Transaction> get _movements {
    final list = _store.transactions.values.toList();
    list.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });
    return list;
  }

  @override
  Stream<List<Transaction>> watchMonth(
    DateTime month, {
    TransactionFilter filter = const TransactionFilter(),
  }) =>
      _watch(
        () => _applyFilter(_inMonth(_movements, month), filter),
      );

  @override
  Stream<MonthTotals> watchMonthTotals(DateTime month) => _watch(
        () => totalsFrom(_inMonth(_movements, month)),
      );

  @override
  Future<MonthTotals> getMonthTotals(DateTime month) =>
      watchMonthTotals(month).first;

  @override
  Future<Map<String, int>> getSpendingByCategory(DateTime month) =>
      watchSpendingByCategory(month).first;

  @override
  Stream<Map<String, int>> watchSpendingByCategory(DateTime month) => _watch(
        () => spendingFrom(_inMonth(_movements, month)),
      );

  @override
  Future<List<MonthlyTotals>> getLastMonthsTotals(
    DateTime referenceMonth, {
    int count = AppConstants.statsMonths,
  }) =>
      watchLastMonthsTotals(referenceMonth, count: count).first;

  @override
  Stream<List<MonthlyTotals>> watchLastMonthsTotals(
    DateTime referenceMonth, {
    int count = AppConstants.statsMonths,
  }) =>
      _watch(() {
        final start = DateTime(
          referenceMonth.year,
          referenceMonth.month - (count - 1),
        );
        final end = DateTime(referenceMonth.year, referenceMonth.month + 1);
        final movements = _movements
            .where((m) =>
                !m.date.isBefore(start) && m.date.isBefore(end))
            .toList();

        final byPeriod = <String, MonthlyTotals>{
          for (var i = count - 1; i >= 0; i--)
            _periodKey(DateTime(
              referenceMonth.year,
              referenceMonth.month - i,
            )): MonthlyTotals(
              month: DateTime(referenceMonth.year, referenceMonth.month - i),
              incomeCents: 0,
              expenseCents: 0,
            ),
        };

        for (final movement in movements) {
          final key = _periodKey(movement.date);
          final current = byPeriod[key];
          if (current == null) continue;
          if (movement.type == TransactionType.income.value) {
            byPeriod[key] = MonthlyTotals(
              month: current.month,
              incomeCents: current.incomeCents + movement.amountCents,
              expenseCents: current.expenseCents,
            );
          } else {
            byPeriod[key] = MonthlyTotals(
              month: current.month,
              incomeCents: current.incomeCents,
              expenseCents: current.expenseCents + movement.amountCents,
            );
          }
        }
        return byPeriod.values.toList();
      });

  @override
  Future<int> getCategorySpending(String categoryId, DateTime month) async {
    var spent = 0;
    for (final movement in _inMonth(_movements, month)) {
      if (movement.type != TransactionType.expense.value) continue;
      if (movement.categoryId != categoryId) continue;
      spent += movement.amountCents;
    }
    return spent;
  }

  @override
  Future<List<Transaction>> getAll() async {
    final list = _store.transactions.values.toList()
      ..sort((a, b) {
        final byDate = a.date.compareTo(b.date);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });
    return list;
  }

  @override
  Future<Transaction?> getById(String id) async => _store.transactions[id];

  @override
  Future<String> create({
    required int amountCents,
    required TransactionType type,
    required String categoryId,
    required DateTime date,
    String? note,
  }) =>
      _insert(
        amountCents: amountCents,
        type: type,
        categoryId: categoryId,
        date: date,
        note: note,
      );

  @override
  Future<void> update({
    required String id,
    required int amountCents,
    required TransactionType type,
    required String categoryId,
    required DateTime date,
    String? note,
  }) async {
    if (amountCents <= 0) throw const InvalidAmountException();
    if (!_store.transactions.containsKey(id)) {
      throw TransactionNotFoundException(id);
    }
    _store.transactions[id] = Transaction(
      id: id,
      amountCents: amountCents,
      type: type.value,
      categoryId: categoryId,
      date: TransactionRepository.normalizeDate(date),
      note: _cleanNote(note),
    );
    _store.notifyChanges();
  }

  @override
  Future<void> delete(String id) async {
    if (!_store.transactions.containsKey(id)) {
      throw TransactionNotFoundException(id);
    }
    _store.transactions.remove(id);
    _store.notifyChanges();
  }

  @override
  Future<void> deleteAll() async {
    _store.transactions.clear();
    _store.notifyChanges();
  }

  @override
  Future<String> restore({
    required int amountCents,
    required TransactionType type,
    required String categoryId,
    required DateTime date,
    String? note,
  }) =>
      create(
        amountCents: amountCents,
        type: type,
        categoryId: categoryId,
        date: date,
        note: note,
      );

  Future<String> _insert({
    required int amountCents,
    required TransactionType type,
    required String categoryId,
    required DateTime date,
    String? note,
  }) async {
    if (amountCents <= 0) throw const InvalidAmountException();

    final id = 't${_store.transactions.length + 1}'
        '_${DateTime.now().microsecondsSinceEpoch}';
    _store.transactions[id] = Transaction(
      id: id,
      amountCents: amountCents,
      type: type.value,
      categoryId: categoryId,
      date: TransactionRepository.normalizeDate(date),
      note: _cleanNote(note),
    );
    _store.notifyChanges();
    return id;
  }

  List<Transaction> _inMonth(List<Transaction> movements, DateTime month) {
    final (start, end) = TransactionRepository.monthRange(month);
    return [
      for (final movement in movements)
        if (!movement.date.isBefore(start) && movement.date.isBefore(end))
          movement,
    ];
  }

  static List<Transaction> _applyFilter(
    List<Transaction> movements,
    TransactionFilter filter,
  ) {
    final note = filter.noteQuery?.trim().toLowerCase();
    return [
      for (final movement in movements)
        if (filter.type == null || movement.type == filter.type!.value)
          if (filter.categoryId == null ||
              movement.categoryId == filter.categoryId)
            if (note == null ||
                note.isEmpty ||
                (movement.note ?? '').toLowerCase().contains(note))
              movement,
    ];
  }

  /// Totales de una lista de movimientos (misma aritmética que Firestore).
  static MonthTotals totalsFrom(List<Transaction> movements) {
    var income = 0;
    var expense = 0;
    for (final movement in movements) {
      if (movement.type == TransactionType.income.value) {
        income += movement.amountCents;
      } else {
        expense += movement.amountCents;
      }
    }
    return MonthTotals(incomeCents: income, expenseCents: expense);
  }

  /// Gasto por categoría de una lista de movimientos.
  static Map<String, int> spendingFrom(List<Transaction> movements) {
    final spending = <String, int>{};
    for (final movement in movements) {
      if (movement.type != TransactionType.expense.value) continue;
      spending[movement.categoryId] =
          (spending[movement.categoryId] ?? 0) + movement.amountCents;
    }
    return spending;
  }

  static String? _cleanNote(String? note) {
    final trimmed = note?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed.length > AppConstants.maxNoteLength
        ? trimmed.substring(0, AppConstants.maxNoteLength)
        : trimmed;
  }

  static String _periodKey(DateTime month) =>
      '${month.year}-${month.month.toString().padLeft(2, '0')}';

  Stream<X> _watch<X>(X Function() compute) {
    late StreamController<X> controller;
    void emit() {
      if (!controller.isClosed) controller.add(compute());
    }

    controller = StreamController<X>(
      onListen: () {
        final listenerId = _store.addChangeListener(emit);
        controller.onCancel = () => _store.removeChangeListener(listenerId);
        // Estado inicial: como hacen las snapshots() de Firestore.
        emit();
      },
    );
    return controller.stream;
  }
}

/// Repositorio de presupuestos en memoria (ids deterministas por
/// categoría/mes, límite > 0 y banderas de alerta), igual que Firestore.
class InMemoryBudgetRepository implements BudgetRepository {
  InMemoryBudgetRepository(this._store);

  final FakeStore _store;

  @override
  Future<List<Budget>> getAll() async {
    final budgets = _store.budgets.values.toList()
      ..sort((a, b) {
        final byYear = a.year.compareTo(b.year);
        if (byYear != 0) return byYear;
        final byMonth = a.month.compareTo(b.month);
        if (byMonth != 0) return byMonth;
        return a.categoryId.compareTo(b.categoryId);
      });
    return budgets;
  }

  @override
  Stream<List<Budget>> watchMonth(DateTime month) => _watch(() {
        final budgets = [
          for (final budget in _store.budgets.values)
            if (budget.year == month.year && budget.month == month.month)
              budget,
        ]..sort((a, b) => a.categoryId.compareTo(b.categoryId));
        return budgets;
      });

  @override
  Future<Budget?> getForCategory(String categoryId, DateTime month) async =>
      _store.budgets[Budget.docId(categoryId, month.year, month.month)];

  @override
  Future<void> upsert({
    required String categoryId,
    required DateTime month,
    required int limitCents,
  }) async {
    if (limitCents <= 0) throw const InvalidBudgetLimitException();

    final id = Budget.docId(categoryId, month.year, month.month);
    final existing = _store.budgets[id];
    _store.budgets[id] = Budget(
      id: id,
      categoryId: categoryId,
      limitCents: limitCents,
      year: month.year,
      month: month.month,
      alerted80: existing?.alerted80 ?? false,
      alerted100: existing?.alerted100 ?? false,
    );
    _store.notifyChanges();
  }

  @override
  Future<void> deleteForCategory(String categoryId, DateTime month) async {
    _store.budgets.remove(Budget.docId(categoryId, month.year, month.month));
    _store.notifyChanges();
  }

  @override
  Future<void> deleteAll() async {
    _store.budgets.clear();
    _store.notifyChanges();
  }

  @override
  Future<void> setAlertFlags(
    String budgetId, {
    bool? alerted80,
    bool? alerted100,
  }) async {
    final budget = _store.budgets[budgetId];
    if (budget == null) return;
    _store.budgets[budgetId] = budget.copyWith(
      alerted80: alerted80,
      alerted100: alerted100,
    );
    _store.notifyChanges();
  }

  Stream<X> _watch<X>(X Function() compute) {
    late StreamController<X> controller;
    void emit() {
      if (!controller.isClosed) controller.add(compute());
    }

    controller = StreamController<X>(
      onListen: () {
        final listenerId = _store.addChangeListener(emit);
        controller.onCancel = () => _store.removeChangeListener(listenerId);
        // Estado inicial: como hacen las snapshots() de Firestore.
        emit();
      },
    );
    return controller.stream;
  }
}

/// Repositorio de deudas en memoria, con las mismas reglas que la
/// implementación de Firestore (Fase 10): nombre y monto validados,
/// fechas normalizadas y orden por pagada → prioridad → fecha de pago.
class InMemoryDebtRepository implements DebtRepository {
  InMemoryDebtRepository(this._store);

  final FakeStore _store;

  @override
  Stream<List<Debt>> watchAll() => _watch(
        () {
          final list = _store.debts.values.toList();
          list.sort((a, b) {
            if (a.paid != b.paid) return a.paid ? 1 : -1;
            final byPriority = b.priority.value.compareTo(a.priority.value);
            if (byPriority != 0) return byPriority;
            return a.dueDate.compareTo(b.dueDate);
          });
          return list;
        },
      );

  @override
  Future<Debt?> getById(String id) async => _store.debts[id];

  @override
  Future<String> create({
    required String name,
    required int totalCents,
    required DateTime dueDate,
    required DebtPriority priority,
    String? note,
  }) async {
    _validate(name, totalCents);

    final id = 'd${_store.debts.length + 1}'
        '_${DateTime.now().microsecondsSinceEpoch}';
    _store.debts[id] = Debt(
      id: id,
      name: name.trim(),
      totalCents: totalCents,
      dueDate: DebtRepository.normalizeDate(dueDate),
      priority: priority,
      paid: false,
      note: _cleanNote(note),
    );
    _store.notifyChanges();
    return id;
  }

  @override
  Future<void> update({
    required String id,
    required String name,
    required int totalCents,
    required DateTime dueDate,
    required DebtPriority priority,
    required bool paid,
    String? note,
  }) async {
    _validate(name, totalCents);
    if (!_store.debts.containsKey(id)) {
      throw StateError('No existe la deuda con id $id');
    }

    _store.debts[id] = Debt(
      id: id,
      name: name.trim(),
      totalCents: totalCents,
      dueDate: DebtRepository.normalizeDate(dueDate),
      priority: priority,
      paid: paid,
      note: _cleanNote(note),
    );
    _store.notifyChanges();
  }

  @override
  Future<void> setPaid(String id, bool paid) async {
    final debt = _store.debts[id];
    if (debt == null) return;
    _store.debts[id] = debt.copyWith(paid: paid);
    _store.notifyChanges();
  }

  @override
  Future<void> delete(String id) async {
    _store.debts.remove(id);
    _store.notifyChanges();
  }

  static void _validate(String name, int totalCents) {
    if (name.trim().isEmpty) throw const InvalidDebtNameException();
    if (totalCents <= 0) throw const InvalidDebtAmountException();
  }

  static String? _cleanNote(String? note) {
    final trimmed = note?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed.length > AppConstants.maxNoteLength
        ? trimmed.substring(0, AppConstants.maxNoteLength)
        : trimmed;
  }

  Stream<X> _watch<X>(X Function() compute) {
    late StreamController<X> controller;
    void emit() {
      if (!controller.isClosed) controller.add(compute());
    }

    controller = StreamController<X>(
      onListen: () {
        final listenerId = _store.addChangeListener(emit);
        controller.onCancel = () => _store.removeChangeListener(listenerId);
        // Estado inicial: como hacen las snapshots() de Firestore.
        emit();
      },
    );
    return controller.stream;
  }
}

/// Usuario falso: solo importa el `uid` (el resto lanza si se usa).
class FakeUser implements fb.User {
  FakeUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('FakeUser no soporta ${invocation.memberName}');
}

/// Servicio de autenticación falso: sesión fija, sin Firebase.
class FakeAuthService extends AuthService {
  FakeAuthService(this.user);

  final fb.User? user;

  @override
  fb.User? get currentUser => user;

  @override
  Stream<fb.User?> get authStateChanges =>
      Stream<fb.User?>.value(user).asBroadcastStream();

  @override
  Future<fb.User> signUp({
    required String email,
    required String password,
  }) =>
      Future.value(user!);

  @override
  Future<fb.User> signIn({
    required String email,
    required String password,
  }) =>
      Future.value(user!);

  @override
  Future<fb.User?> signInWithGoogle() => Future.value(user);

  @override
  Future<void> signOut() async {}
}

/// Borrado de cuenta falso: apunta las llamadas en vez de tocar Firebase.
class FakeAccountDeleter implements AccountDeleter {
  FakeAccountDeleter({this.needsPassword = true});

  @override
  bool needsPassword;

  /// Contraseñas recibidas (una por intento).
  final List<String?> passwords = [];

  /// Si no es `null`, `deleteAccount` lanza este error.
  Object? error;

  int calls = 0;

  @override
  Future<void> deleteAccount({String? password}) async {
    calls++;
    passwords.add(password);
    final failure = error;
    if (failure != null) throw failure;
  }
}

/// Bootstrap falso: no toca Firestore.
class FakeBootstrapService extends UserBootstrapper {
  @override
  Future<void> ensureReady(String uid) async {}
}

/// Servicio de notificaciones falso: guarda las alertas en vez de mostrarlas.
class FakeNotificationService extends NotificationService {
  final List<String> alerts = [];

  /// Veces que se pidió el permiso de notificaciones.
  int permissionRequests = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> areEnabled() async => true;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return true;
  }

  @override
  Future<void> showBudgetAlert({
    required int id,
    required String title,
    required String body,
  }) async {
    alerts.add('$title | $body');
  }
}

/// Arreglo completo para los tests: repos en memoria + sesión fija.
///
/// `container()` devuelve un `ProviderContainer` con todos los providers de
/// la app sustituidos por dobles, de forma que ninguna prueba toca Firebase
/// ni la red.
class TestHarness {
  TestHarness({this.uid = 'u1'}) {
    user = FakeUser(uid);
    categories = InMemoryCategoryRepository(store);
    transactions = InMemoryTransactionRepository(store);
    budgets = InMemoryBudgetRepository(store);
    debts = InMemoryDebtRepository(store);
  }

  final String uid;

  final FakeStore store = FakeStore();
  final FakeNotificationService notifications = FakeNotificationService();
  final FakeAccountDeleter accountDeletion = FakeAccountDeleter();

  late final FakeUser user;
  late final InMemoryCategoryRepository categories;
  late final InMemoryTransactionRepository transactions;
  late final InMemoryBudgetRepository budgets;
  late final InMemoryDebtRepository debts;

  /// Siembra las 12 categorías por defecto (§6).
  Future<void> seedCategories() => categories.ensureDefaults();

  ProviderContainer container() => ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(FakeAuthService(user)),
      transactionRepositoryProvider.overrideWithValue(transactions),
      categoryRepositoryProvider.overrideWithValue(categories),
      budgetRepositoryProvider.overrideWithValue(budgets),
      debtRepositoryProvider.overrideWithValue(debts),
      bootstrapServiceProvider.overrideWithValue(FakeBootstrapService()),
      notificationServiceProvider.overrideWithValue(notifications),
      accountDeletionServiceProvider.overrideWithValue(accountDeletion),
    ],
  );

  /// Id de la categoría con el nombre dado en el tipo dado.
  Future<String> categoryId(String name, [TransactionType? type]) async {
    final list = await categories.getByType(type ?? TransactionType.expense);
    return list.firstWhere((c) => c.name == name).id;
  }
}
