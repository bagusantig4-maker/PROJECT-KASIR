import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/data/db/database.dart';
import 'customer_repository.dart';
import 'expense_repository.dart';
import 'product_repository.dart';
import 'report_repository.dart';
import 'settings_repository.dart';
import 'transaction_repository.dart';

export 'customer_repository.dart';
export 'expense_repository.dart';
export 'product_repository.dart';
export 'report_repository.dart';
export 'settings_repository.dart';
export 'transaction_repository.dart';

/// Provider database singleton instance untuk aplikasi Kasirku.
final dbProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

/// Provider repository produk & kategori.
final productRepositoryProvider = Provider<ProductRepository>((ref) {
  final db = ref.watch(dbProvider);
  return ProductRepository(db);
});

/// Provider repository transaksi & checkout atomik.
final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  final db = ref.watch(dbProvider);
  return TransactionRepository(db);
});

/// Provider repository pelanggan & alur kasbon.
final customerRepositoryProvider = Provider<CustomerRepository>((ref) {
  final db = ref.watch(dbProvider);
  return CustomerRepository(db);
});

/// Provider repository pengaturan & preferensi struk toko.
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final db = ref.watch(dbProvider);
  return SettingsRepository(db);
});

/// Provider repository pengeluaran operasional toko.
final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  final db = ref.watch(dbProvider);
  return ExpenseRepository(db);
});

/// Provider repository agregasi laporan penjualan & laba rugi.
final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  final db = ref.watch(dbProvider);
  return ReportRepository(db);
});

/// StreamProvider untuk preferensi dan informasi struk toko secara reaktif.
final receiptSettingsStreamProvider = StreamProvider<ReceiptSettings>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.watchReceiptSettings();
});

/// StreamProvider untuk daftar template diskon/promo toko secara reaktif.
final discountTemplatesStreamProvider = StreamProvider<List<DiscountTemplate>>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.watchDiscountTemplates();
});

/// StreamProvider untuk daftar pelanggan beserta statistik belanja & kasbon.
final customersStreamProvider =
    StreamProvider.autoDispose.family<List<CustomerWithStats>, String?>(
  (ref, query) {
    final repo = ref.watch(customerRepositoryProvider);
    return repo.watchCustomers(searchQuery: query);
  },
);

/// StreamProvider untuk daftar kategori aktif (diurutkan berdasarkan sortOrder & nama).
final categoriesStreamProvider = StreamProvider<List<Category>>((ref) {
  final repo = ref.watch(productRepositoryProvider);
  return repo.watchCategories();
});

/// Filter pencarian dan kategori untuk [productsStreamProvider].
class ProductFilter {
  final String? categoryId;
  final String? searchQuery;
  final bool activeOnly;

  const ProductFilter({
    this.categoryId,
    this.searchQuery,
    this.activeOnly = true,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProductFilter &&
          runtimeType == other.runtimeType &&
          categoryId == other.categoryId &&
          searchQuery == other.searchQuery &&
          activeOnly == other.activeOnly;

  @override
  int get hashCode =>
      categoryId.hashCode ^ searchQuery.hashCode ^ activeOnly.hashCode;
}

/// StreamProvider untuk daftar produk lengkap (reaktif terhadap perubahan data dan filter).
final productsStreamProvider =
    StreamProvider.autoDispose.family<List<ProductWithDetails>, ProductFilter>(
  (ref, filter) {
    final repo = ref.watch(productRepositoryProvider);
    return repo.watchProducts(
      categoryId: filter.categoryId,
      searchQuery: filter.searchQuery,
      activeOnly: filter.activeOnly,
    );
  },
);

/// StateNotifier untuk mengelola daftar satuan produk (dinamis, tidak di-hardcode).
class UnitsNotifier extends StateNotifier<List<String>> {
  final SettingsRepository _settingsRepo;

  UnitsNotifier(this._settingsRepo) : super(SettingsRepository.defaultUnits) {
    loadUnits();
  }

  Future<void> loadUnits() async {
    final list = await _settingsRepo.getAllAvailableUnits();
    state = list;
  }

  Future<void> addUnit(String unit) async {
    await _settingsRepo.addCustomUnit(unit);
    await loadUnits();
  }
}

final unitsProvider = StateNotifierProvider<UnitsNotifier, List<String>>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return UnitsNotifier(repo);
});

