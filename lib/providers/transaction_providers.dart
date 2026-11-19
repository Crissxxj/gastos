import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/cloud_async.dart';
import '../core/constants.dart';
import '../data/models.dart';
import '../data/repositories/transaction_repository.dart';
import 'auth_providers.dart';

/// Repositorio de movimientos (Firestore: `users/{uid}/transactions`).
///
/// Se reconstruye cuando cambia la sesión; los tests lo sustituyen por un
/// repositorio en memoria.
final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) throw StateError('Sin sesión iniciada');
  return FirestoreTransactionRepository(
    db: ref.watch(firestoreProvider),
    userId: userId,
  );
});

/// Mes seleccionado en Inicio, Historial y Estadísticas.
class SelectedMonthController extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  /// Mes anterior.
  void previous() => state = DateTime(state.year, state.month - 1);

  /// Mes siguiente.
  void next() => state = DateTime(state.year, state.month + 1);

  /// Salta a un mes concreto.
  void setMonth(DateTime month) => state = DateTime(month.year, month.month);
}

final selectedMonthProvider =
    NotifierProvider<SelectedMonthController, DateTime>(
      SelectedMonthController.new,
    );

/// Movimientos del mes seleccionado, sin filtros.
final monthTransactionsProvider = StreamProvider<List<Transaction>>((ref) {
  final month = ref.watch(selectedMonthProvider);
  return withInitialTimeout(
    ref.watch(transactionRepositoryProvider).watchMonth(month),
  );
});

/// Movimientos del mes seleccionado con los filtros del historial.
final filteredTransactionsProvider =
    StreamProvider.family<List<Transaction>, TransactionFilter>((ref, filter) {
      final month = ref.watch(selectedMonthProvider);
      return withInitialTimeout(
        ref.watch(transactionRepositoryProvider).watchMonth(
          month,
          filter: filter,
        ),
      );
    });

/// Totales de ingresos, gastos y balance del mes seleccionado.
final monthTotalsProvider = StreamProvider<MonthTotals>((ref) {
  final month = ref.watch(selectedMonthProvider);
  return withInitialTimeout(
    ref.watch(transactionRepositoryProvider).watchMonthTotals(month),
  );
});

/// Gasto por categoría del mes indicado (gráfico circular).
final spendingByCategoryProvider =
    StreamProvider.family<Map<String, int>, DateTime>((ref, month) {
      return withInitialTimeout(
        ref.watch(transactionRepositoryProvider).watchSpendingByCategory(month),
      );
    });

/// Totales de los últimos 6 meses (gráfico de barras).
final lastMonthsTotalsProvider =
    StreamProvider.family<List<MonthlyTotals>, DateTime>((ref, month) {
      return withInitialTimeout(
        ref.watch(transactionRepositoryProvider).watchLastMonthsTotals(month),
      );
    });

/// Gasto acumulado de una categoría en el mes seleccionado.
final categorySpendingProvider =
    FutureProvider.family<int, String>((ref, categoryId) {
  final month = ref.watch(selectedMonthProvider);
  return withTimeout(
    ref.watch(transactionRepositoryProvider).getCategorySpending(
      categoryId,
      month,
    ),
  );
});

/// Un movimiento concreto, para la pantalla de edición.
final transactionByIdProvider =
    FutureProvider.family<Transaction?, String>((ref, id) {
  return withTimeout(
    ref.watch(transactionRepositoryProvider).getById(id),
  );
});

/// Filtros del historial: tipo, categoría y búsqueda por nota (§7.3).
class HistoryFilterController extends Notifier<TransactionFilter> {
  @override
  TransactionFilter build() => const TransactionFilter();

  void setType(TransactionType? type) => state = state.copyWith(
    type: type,
    clearType: type == null,
  );

  void setCategoryId(String? categoryId) => state = state.copyWith(
    categoryId: categoryId,
    clearCategory: categoryId == null,
  );

  void setNoteQuery(String? noteQuery) => state = state.copyWith(
    noteQuery: noteQuery,
    clearNote: noteQuery == null || noteQuery.isEmpty,
  );

  /// Quita todos los filtros activos.
  void clear() => state = const TransactionFilter();
}

final historyFilterProvider =
    NotifierProvider<HistoryFilterController, TransactionFilter>(
      HistoryFilterController.new,
    );
