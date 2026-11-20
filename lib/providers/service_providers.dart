import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/account_deletion_service.dart';
import '../services/csv_export_service.dart';
import '../services/data_reset_service.dart';
import 'auth_providers.dart';
import 'budget_providers.dart';
import 'category_providers.dart';
import 'transaction_providers.dart';

/// Servicio de borrado de cuenta y de todos sus datos (Play Store).
final accountDeletionServiceProvider = Provider<AccountDeleter>((ref) {
  return AccountDeletionService(
    db: ref.watch(firestoreProvider),
    auth: ref.watch(authServiceProvider),
  );
});

/// Servicio de exportación a CSV (§7.7).
final csvExportServiceProvider = Provider<CsvExportService>((ref) {
  return CsvExportService(
    transactions: ref.watch(transactionRepositoryProvider),
    categories: ref.watch(categoryRepositoryProvider),
    budgets: ref.watch(budgetRepositoryProvider),
  );
});

/// Servicio de borrado de datos (§7.7).
final dataResetServiceProvider = Provider<DataResetService>((ref) {
  return DataResetService(
    transactions: ref.watch(transactionRepositoryProvider),
    budgets: ref.watch(budgetRepositoryProvider),
    categories: ref.watch(categoryRepositoryProvider),
  );
});
