import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/budget_progress.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/database.dart';
import 'package:gastos/data/repositories/budget_repository.dart';
import 'package:gastos/data/repositories/category_repository.dart';
import 'package:gastos/data/repositories/transaction_repository.dart';
import 'package:gastos/services/budget_alert_service.dart';
import 'package:gastos/services/notification_service.dart';

/// Servicio de notificaciones falso: guarda las alertas en vez de mostrarlas.
class FakeNotificationService extends NotificationService {
  final List<String> alerts = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> areEnabled() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> showBudgetAlert({
    required int id,
    required String title,
    required String body,
  }) async {
    alerts.add('$title | $body');
  }
}

void main() {
  late AppDatabase db;
  late CategoryRepository categories;
  late TransactionRepository transactions;
  late BudgetRepository budgets;
  late FakeNotificationService notifications;
  late BudgetAlertService service;

  final month = DateTime(2026, 11);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    categories = CategoryRepository(db);
    transactions = TransactionRepository(db);
    budgets = BudgetRepository(db);
    notifications = FakeNotificationService();
    service = BudgetAlertService(
      budgets: budgets,
      transactions: transactions,
      notifications: notifications,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> comidaId() async {
    final list = await categories.getByType(TransactionType.expense);
    return list.firstWhere((c) => c.name == 'Comida').id;
  }

  test('sin presupuesto no hay alerta ni notificación', () async {
    final comida = await comidaId();
    await transactions.create(
      amountCents: 100000,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime(2026, 11, 5),
    );

    final alert = await service.check(categoryId: comida, month: month);

    expect(alert.hasAlert, isFalse);
    expect(alert.level, BudgetAlertLevel.none);
    expect(notifications.alerts, isEmpty);
  });

  test('avisa al cruzar el 80 % del límite', () async {
    final comida = await comidaId();
    await budgets.upsert(
      categoryId: comida,
      month: month,
      limitCents: 10000,
    );
    await transactions.create(
      amountCents: 8500,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime(2026, 11, 5),
    );

    final alert = await service.check(
      categoryId: comida,
      month: month,
      categoryName: 'Comida',
    );

    expect(alert.level, BudgetAlertLevel.warning);
    expect(alert.spentCents, 8500);
    expect(alert.limitCents, 10000);

    // Una notificación de aviso.
    expect(notifications.alerts, hasLength(1));
    expect(notifications.alerts.single, contains('80 %'));
    expect(notifications.alerts.single, contains('Comida'));
  });

  test('avisa del exceso al llegar al 100 % del límite', () async {
    final comida = await comidaId();
    await budgets.upsert(
      categoryId: comida,
      month: month,
      limitCents: 10000,
    );
    await transactions.create(
      amountCents: 12000,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime(2026, 11, 5),
    );

    final alert = await service.check(categoryId: comida, month: month);

    expect(alert.level, BudgetAlertLevel.exceeded);
    expect(alert.progress.isExceeded, isTrue);

    // Aviso del 80 % y aviso del 100 %.
    expect(notifications.alerts, hasLength(2));
    expect(notifications.alerts.last, contains('Presupuesto superado'));
  });

  test('no repite la notificación mientras siga sobre el límite', () async {
    final comida = await comidaId();
    await budgets.upsert(
      categoryId: comida,
      month: month,
      limitCents: 10000,
    );
    await transactions.create(
      amountCents: 8500,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime(2026, 11, 5),
    );

    await service.check(categoryId: comida, month: month);
    expect(notifications.alerts, hasLength(1));

    // Otro gasto que sigue sobre el 80 %: ya se avisó.
    await transactions.create(
      amountCents: 500,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime(2026, 11, 6),
    );
    await service.check(categoryId: comida, month: month);

    expect(notifications.alerts, hasLength(1));
  });

  test('rearma el aviso si el gasto baja del 80 %', () async {
    final comida = await comidaId();
    await budgets.upsert(
      categoryId: comida,
      month: month,
      limitCents: 10000,
    );
    await transactions.create(
      amountCents: 8500,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime(2026, 11, 5),
    );
    await service.check(categoryId: comida, month: month);
    expect(notifications.alerts, hasLength(1));

    // Se borra el movimiento: el aviso queda armado de nuevo.
    final movements = await transactions.watchMonth(month).first;
    await transactions.delete(movements.single.id);
    await service.check(categoryId: comida, month: month);

    final budget = await budgets.getForCategory(comida, month);
    expect(budget?.alerted80, isFalse);

    // Y al volver a gastar, se avisa otra vez.
    await transactions.create(
      amountCents: 8500,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime(2026, 11, 7),
    );
    await service.check(categoryId: comida, month: month);

    expect(notifications.alerts, hasLength(2));
  });

  test('el presupuesto de otro mes no afecta al mes consultado', () async {
    final comida = await comidaId();
    await budgets.upsert(
      categoryId: comida,
      month: DateTime(2026, 10),
      limitCents: 10000,
    );
    await transactions.create(
      amountCents: 12000,
      type: TransactionType.expense,
      categoryId: comida,
      date: DateTime(2026, 11, 5),
    );

    final alert = await service.check(categoryId: comida, month: month);

    expect(alert.hasAlert, isFalse);
    expect(notifications.alerts, isEmpty);
  });
}
