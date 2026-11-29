import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:kasirku/core/ids.dart';

import 'tables/categories.dart';
import 'tables/customers.dart';
import 'tables/expense_categories.dart';
import 'tables/expenses.dart';
import 'tables/payments.dart';
import 'tables/price_tiers.dart';
import 'tables/product_variants.dart';
import 'tables/products.dart';
import 'tables/settings.dart';
import 'tables/stock_mutations.dart';
import 'tables/transaction_items.dart';
import 'tables/transactions.dart';

export 'package:kasirku/core/ids.dart';
export 'tables/categories.dart';
export 'tables/common.dart';
export 'tables/customers.dart';
export 'tables/expense_categories.dart';
export 'tables/expenses.dart';
export 'tables/payments.dart';
export 'tables/price_tiers.dart';
export 'tables/product_variants.dart';
export 'tables/products.dart';
export 'tables/settings.dart';
export 'tables/stock_mutations.dart';
export 'tables/transaction_items.dart';
export 'tables/transactions.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Categories,
    Products,
    ProductVariants,
    PriceTiers,
    StockMutations,
    Customers,
    Transactions,
    TransactionItems,
    Payments,
    ExpenseCategories,
    Expenses,
    Settings,
  ],
  daos: [],
)
class AppDatabase extends _$AppDatabase {
  /// Constructor utama aplikasi menggunakan koneksi lokal SQLite Kasirku.
  /// Menerima parameter opsional [QueryExecutor] untuk pengujian in-memory.
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  /// Constructor eksplisit untuk kebutuhan pengujian unit test.
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          // Aktifkan SQLite foreign keys untuk integritas relasi antar tabel.
          await customStatement('PRAGMA foreign_keys = ON;');
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'kasirku');
  }

  /// Menghitung total stok varian saat ini dari akumulasi SUM(stock_mutations.qty).
  /// Mengembalikan nilai dalam format integer seperseribu (1000 = 1 unit).
  Future<int> getVariantStock(String variantId) async {
    final sumQty = stockMutations.qty.sum();
    final query = selectOnly(stockMutations)
      ..addColumns([sumQty])
      ..where(stockMutations.variantId.equals(variantId));
    final row = await query.getSingle();
    return row.read(sumQty) ?? 0;
  }
}
