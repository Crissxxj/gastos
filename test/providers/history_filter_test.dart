import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastos/core/constants.dart';
import 'package:gastos/data/repositories/transaction_repository.dart';
import 'package:gastos/providers/transaction_providers.dart';

void main() {
  test('el filtro del historial cambia tipo, categoría y nota', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final controller = container.read(historyFilterProvider.notifier);
    expect(container.read(historyFilterProvider), const TransactionFilter());

    controller.setType(TransactionType.expense);
    expect(container.read(historyFilterProvider).type, TransactionType.expense);

    controller.setCategoryId('7');
    expect(container.read(historyFilterProvider).categoryId, '7');

    controller.setNoteQuery('café');
    expect(container.read(historyFilterProvider).noteQuery, 'café');
  });

  test('quitar un filtro lo deja en null', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final controller = container.read(historyFilterProvider.notifier);
    controller.setType(TransactionType.income);
    controller.setCategoryId('3');
    controller.setNoteQuery('taxi');

    controller.setType(null);
    expect(container.read(historyFilterProvider).type, isNull);
    expect(container.read(historyFilterProvider).categoryId, '3');

    controller.setCategoryId(null);
    expect(container.read(historyFilterProvider).categoryId, isNull);
    expect(container.read(historyFilterProvider).noteQuery, 'taxi');

    controller.setNoteQuery('');
    expect(container.read(historyFilterProvider).noteQuery, isNull);
  });

  test('limpiar quita todos los filtros', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final controller = container.read(historyFilterProvider.notifier);
    controller.setType(TransactionType.expense);
    controller.setCategoryId('1');
    controller.setNoteQuery('x');

    controller.clear();

    expect(container.read(historyFilterProvider), const TransactionFilter());
  });

  test('el mes seleccionado avanza y retrocede', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final controller = container.read(selectedMonthProvider.notifier);
    final current = container.read(selectedMonthProvider);

    controller.previous();
    expect(
      container.read(selectedMonthProvider),
      DateTime(current.year, current.month - 1),
    );

    controller.next();
    controller.next();
    expect(
      container.read(selectedMonthProvider),
      DateTime(current.year, current.month + 1),
    );
  });
}
