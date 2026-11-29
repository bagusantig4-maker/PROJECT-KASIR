import 'package:drift/drift.dart';
import 'package:kasirku/data/db/database.dart';

/// Ringkasan Finansial Penjualan & Laba/Rugi.
class SalesReportSummary {
  final int totalRevenue; // Penjualan Bersih (Total Transaksi Selesai)
  final int grossSales; // Subtotal Kotor sebelum diskon
  final int totalDiscounts; // Total Diskon (Item + Nota)
  final int totalTax; // Total Pajak
  final int totalCost; // Total HPP Snapshot
  final int grossProfit; // Laba Kotor = Penjualan Bersih - HPP Snapshot
  final int totalExpenses; // Total Pengeluaran Operasional
  final int netProfit; // Laba Bersih = Laba Kotor - Pengeluaran
  final int completedTransactionCount;
  final int voidTransactionCount;

  const SalesReportSummary({
    this.totalRevenue = 0,
    this.grossSales = 0,
    this.totalDiscounts = 0,
    this.totalTax = 0,
    this.totalCost = 0,
    this.grossProfit = 0,
    this.totalExpenses = 0,
    this.netProfit = 0,
    this.completedTransactionCount = 0,
    this.voidTransactionCount = 0,
  });
}

/// Item Produk Terlaris berdasarkan kuantitas & omzet.
class TopSellingProduct {
  final String variantId;
  final String name;
  final String unit;
  final int totalQty; // seperseribu
  final int totalRevenue;

  const TopSellingProduct({
    required this.variantId,
    required this.name,
    required this.unit,
    required this.totalQty,
    required this.totalRevenue,
  });
}

/// Breakdown Penjualan per Kategori Produk.
class SalesByCategory {
  final String categoryId;
  final String categoryName;
  final String? color;
  final int totalRevenue;
  final int totalQty;
  final double percentage;

  const SalesByCategory({
    required this.categoryId,
    required this.categoryName,
    this.color,
    required this.totalRevenue,
    required this.totalQty,
    required this.percentage,
  });
}

/// Breakdown Penjualan per Metode Pembayaran.
class SalesByPaymentMethod {
  final String method;
  final int totalAmount;
  final int transactionCount;
  final double percentage;

  const SalesByPaymentMethod({
    required this.method,
    required this.totalAmount,
    required this.transactionCount,
    required this.percentage,
  });
}

/// Ringkasan Piutang Kasbon Pelanggan Toko.
class DebtSummary {
  final int totalUnpaidDebt;
  final int customersWithDebtCount;

  const DebtSummary({
    this.totalUnpaidDebt = 0,
    this.customersWithDebtCount = 0,
  });
}

/// Estimasi Nilai Aset Stok Toko.
class StockValuation {
  final int totalItemsCount;
  final int totalCostValue; // Nilai Aset Modal HPP
  final int totalRetailValue; // Potensi Nilai Jual
  final int potentialProfit; // Potensi Margin Keuntungan
  final int lowStockCount; // Jumlah varian yang stoknya menipis

  const StockValuation({
    this.totalItemsCount = 0,
    this.totalCostValue = 0,
    this.totalRetailValue = 0,
    this.potentialProfit = 0,
    this.lowStockCount = 0,
  });
}

/// Poin Data Tren Penjualan untuk Grafik Visual (fl_chart).
class SalesTrendPoint {
  final DateTime date;
  final String label; // "14:00" atau "18 Nov"
  final int revenue;
  final int transactionCount;

  const SalesTrendPoint({
    required this.date,
    required this.label,
    required this.revenue,
    required this.transactionCount,
  });
}

/// Repository Agregasi Laporan Keuangan, Laba Rugi, dan Analisis POS Kasirku.
class ReportRepository {
  final AppDatabase _db;

  ReportRepository(this._db);

  // ===========================================================================
  // 1. RINGKASAN PENJUALAN & LABA/RUGI (SUMMARY)
  // ===========================================================================

  Future<SalesReportSummary> getSalesReportSummary({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    // 1. Transaksi selesai dalam rentang waktu
    final txQuery = _db.select(_db.transactions)
      ..where((t) => t.createdAt.isBiggerOrEqualValue(startDate))
      ..where((t) => t.createdAt.isSmallerOrEqualValue(endDate));

    final allTx = await txQuery.get();

    final completedTx = allTx.where((t) => t.status == TransactionStatus.completed).toList();
    final voidTx = allTx.where((t) => t.status == TransactionStatus.voided).toList();

    final totalRevenue = completedTx.fold(0, (sum, t) => sum + t.total);
    final grossSales = completedTx.fold(0, (sum, t) => sum + t.subtotal);
    final totalDiscounts = completedTx.fold(0, (sum, t) => sum + t.discountTotal);
    final totalTax = completedTx.fold(0, (sum, t) => sum + t.taxTotal);

    // 2. Total HPP Snapshot dari transaction_items transaksi selesai
    final completedTxIds = completedTx.map((t) => t.id).toList();
    int totalCost = 0;

    if (completedTxIds.isNotEmpty) {
      final items = await (_db.select(_db.transactionItems)
            ..where((i) => i.transactionId.isIn(completedTxIds)))
          .get();

      for (final item in items) {
        // HPP Snapshot = item.costPrice * (item.qty / 1000)
        final itemHpp = (item.costPrice * item.qty) ~/ 1000;
        totalCost += itemHpp;
      }
    }

    final grossProfit = totalRevenue - totalCost;

    // 3. Total Pengeluaran dalam rentang waktu
    final expenses = await (_db.select(_db.expenses)
          ..where((e) => e.deletedAt.isNull())
          ..where((e) => e.date.isBiggerOrEqualValue(startDate))
          ..where((e) => e.date.isSmallerOrEqualValue(endDate)))
        .get();

    final totalExpenses = expenses.fold(0, (sum, e) => sum + e.amount);
    final netProfit = grossProfit - totalExpenses;

    return SalesReportSummary(
      totalRevenue: totalRevenue,
      grossSales: grossSales,
      totalDiscounts: totalDiscounts,
      totalTax: totalTax,
      totalCost: totalCost,
      grossProfit: grossProfit,
      totalExpenses: totalExpenses,
      netProfit: netProfit,
      completedTransactionCount: completedTx.length,
      voidTransactionCount: voidTx.length,
    );
  }

  // ===========================================================================
  // 2. PRODUK TERLARIS (TOP SELLING)
  // ===========================================================================

  Future<List<TopSellingProduct>> getTopSellingProducts({
    required DateTime startDate,
    required DateTime endDate,
    int limit = 5,
  }) async {
    // Ambil semua transaksi selesai
    final completedTx = await (_db.select(_db.transactions)
          ..where((t) => t.status.equals(TransactionStatus.completed))
          ..where((t) => t.createdAt.isBiggerOrEqualValue(startDate))
          ..where((t) => t.createdAt.isSmallerOrEqualValue(endDate)))
        .get();

    if (completedTx.isEmpty) return [];

    final txIds = completedTx.map((t) => t.id).toList();
    final items = await (_db.select(_db.transactionItems)
          ..where((i) => i.transactionId.isIn(txIds)))
        .get();

    // Kelompokkan berdasarkan variantId
    final grouped = <String, List<TransactionItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.variantId, () => []).add(item);
    }

    final list = grouped.entries.map((entry) {
      final vItems = entry.value;
      final firstName = vItems.first.nameSnapshot;
      final unit = vItems.first.unitSnapshot;
      final totalQty = vItems.fold(0, (sum, i) => sum + i.qty);
      final totalRev = vItems.fold(0, (sum, i) => sum + i.lineTotal);

      return TopSellingProduct(
        variantId: entry.key,
        name: firstName,
        unit: unit,
        totalQty: totalQty,
        totalRevenue: totalRev,
      );
    }).toList();

    // Urutkan berdasarkan total kuantitas terbanyak
    list.sort((a, b) => b.totalQty.compareTo(a.totalQty));
    return list.take(limit).toList();
  }

  // ===========================================================================
  // 3. PENJUALAN PER KATEGORI (SALES BY CATEGORY)
  // ===========================================================================

  Future<List<SalesByCategory>> getSalesByCategory({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final completedTx = await (_db.select(_db.transactions)
          ..where((t) => t.status.equals(TransactionStatus.completed))
          ..where((t) => t.createdAt.isBiggerOrEqualValue(startDate))
          ..where((t) => t.createdAt.isSmallerOrEqualValue(endDate)))
        .get();

    if (completedTx.isEmpty) return [];

    final txIds = completedTx.map((t) => t.id).toList();

    // Join transaction_items -> product_variants -> products -> categories
    final query = _db.select(_db.transactionItems).join([
      innerJoin(
        _db.productVariants,
        _db.productVariants.id.equalsExp(_db.transactionItems.variantId),
      ),
      innerJoin(
        _db.products,
        _db.products.id.equalsExp(_db.productVariants.productId),
      ),
      leftOuterJoin(
        _db.categories,
        _db.categories.id.equalsExp(_db.products.categoryId),
      ),
    ])..where(_db.transactionItems.transactionId.isIn(txIds));

    final rows = await query.get();

    final categoryMap = <String, Map<String, dynamic>>{};
    int grandRevenue = 0;

    for (final row in rows) {
      final item = row.readTable(_db.transactionItems);
      final cat = row.readTableOrNull(_db.categories);

      final catId = cat?.id ?? 'uncategorized';
      final catName = cat?.name ?? 'Tanpa Kategori';
      final catColor = cat?.color;

      grandRevenue += item.lineTotal;

      if (!categoryMap.containsKey(catId)) {
        categoryMap[catId] = {
          'id': catId,
          'name': catName,
          'color': catColor,
          'revenue': 0,
          'qty': 0,
        };
      }

      categoryMap[catId]!['revenue'] =
          (categoryMap[catId]!['revenue'] as int) + item.lineTotal;
      categoryMap[catId]!['qty'] =
          (categoryMap[catId]!['qty'] as int) + item.qty;
    }

    final result = categoryMap.values.map((m) {
      final rev = m['revenue'] as int;
      final pct = grandRevenue > 0 ? (rev / grandRevenue) * 100 : 0.0;
      return SalesByCategory(
        categoryId: m['id'] as String,
        categoryName: m['name'] as String,
        color: m['color'] as String?,
        totalRevenue: rev,
        totalQty: m['qty'] as int,
        percentage: pct,
      );
    }).toList();

    result.sort((a, b) => b.totalRevenue.compareTo(a.totalRevenue));
    return result;
  }

  // ===========================================================================
  // 4. PENJUALAN PER METODE BAYAR (SALES BY PAYMENT METHOD)
  // ===========================================================================

  Future<List<SalesByPaymentMethod>> getSalesByPaymentMethod({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final completedTx = await (_db.select(_db.transactions)
          ..where((t) => t.status.equals(TransactionStatus.completed))
          ..where((t) => t.createdAt.isBiggerOrEqualValue(startDate))
          ..where((t) => t.createdAt.isSmallerOrEqualValue(endDate)))
        .get();

    if (completedTx.isEmpty) return [];

    final txIds = completedTx.map((t) => t.id).toList();

    final payments = await (_db.select(_db.payments)
          ..where((p) => p.transactionId.isIn(txIds)))
        .get();

    final grouped = <String, List<Payment>>{};
    int totalAll = 0;

    for (final p in payments) {
      totalAll += p.amount;
      grouped.putIfAbsent(p.method, () => []).add(p);
    }

    final result = grouped.entries.map((entry) {
      final methodTotal = entry.value.fold(0, (sum, p) => sum + p.amount);
      final count = entry.value.length;
      final pct = totalAll > 0 ? (methodTotal / totalAll) * 100 : 0.0;

      return SalesByPaymentMethod(
        method: entry.key,
        totalAmount: methodTotal,
        transactionCount: count,
        percentage: pct,
      );
    }).toList();

    result.sort((a, b) => b.totalAmount.compareTo(a.totalAmount));
    return result;
  }

  // ===========================================================================
  // 5. LAPORAN PIUTANG KASBON & VALUASI STOK
  // ===========================================================================

  Future<DebtSummary> getDebtSummary() async {
    // Ambil transaksi completed yang totalnya > total pembayaran
    final completedTx = await (_db.select(_db.transactions)
          ..where((t) => t.status.equals(TransactionStatus.completed))
          ..where((t) => t.customerId.isNotNull()))
        .get();

    if (completedTx.isEmpty) return const DebtSummary();

    final txIds = completedTx.map((t) => t.id).toList();
    final payments = await (_db.select(_db.payments)
          ..where((p) => p.transactionId.isIn(txIds)))
        .get();

    final payMap = <String, int>{};
    for (final p in payments) {
      payMap[p.transactionId] = (payMap[p.transactionId] ?? 0) + p.amount;
    }

    int totalDebt = 0;
    final indebtedCustomers = <String>{};

    for (final tx in completedTx) {
      final paid = payMap[tx.id] ?? 0;
      final diff = tx.total - paid;
      if (diff > 0) {
        totalDebt += diff;
        indebtedCustomers.add(tx.customerId!);
      }
    }

    return DebtSummary(
      totalUnpaidDebt: totalDebt,
      customersWithDebtCount: indebtedCustomers.length,
    );
  }

  Future<StockValuation> getStockValuation() async {
    // Ambil semua varian aktif produk yang tidak soft-deleted
    final query = _db.select(_db.productVariants).join([
      innerJoin(
        _db.products,
        _db.products.id.equalsExp(_db.productVariants.productId),
      ),
    ])..where(_db.products.deletedAt.isNull() & _db.productVariants.deletedAt.isNull());

    final rows = await query.get();

    int totalItems = 0;
    int totalCostValue = 0;
    int totalRetailValue = 0;
    int lowStockCount = 0;

    for (final row in rows) {
      final v = row.readTable(_db.productVariants);

      // Hitung stok dari mutasi stok
      final mutations = await (_db.select(_db.stockMutations)
            ..where((m) => m.variantId.equals(v.id)))
          .get();

      final stock = mutations.fold(0, (sum, m) => sum + m.qty);
      if (stock > 0) {
        totalItems++;
        totalCostValue += (v.costPrice * stock) ~/ 1000;
        totalRetailValue += (v.price * stock) ~/ 1000;
      }

      if (v.trackStock && v.lowStockThreshold != null) {
        if (stock <= v.lowStockThreshold!) {
          lowStockCount++;
        }
      }
    }

    return StockValuation(
      totalItemsCount: totalItems,
      totalCostValue: totalCostValue,
      totalRetailValue: totalRetailValue,
      potentialProfit: totalRetailValue - totalCostValue,
      lowStockCount: lowStockCount,
    );
  }

  // ===========================================================================
  // 6. TREN PENJUALAN HARIAN / PER JAM (UNTUK FL_CHART)
  // ===========================================================================

  Future<List<SalesTrendPoint>> getSalesTrend({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final completedTx = await (_db.select(_db.transactions)
          ..where((t) => t.status.equals(TransactionStatus.completed))
          ..where((t) => t.createdAt.isBiggerOrEqualValue(startDate))
          ..where((t) => t.createdAt.isSmallerOrEqualValue(endDate))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();

    final isSameDay = startDate.year == endDate.year &&
        startDate.month == endDate.month &&
        startDate.day == endDate.day;

    if (isSameDay) {
      // Kelompokkan per jam (0..23)
      final map = <int, List<Transaction>>{};
      for (final tx in completedTx) {
        final hour = tx.createdAt.hour;
        map.putIfAbsent(hour, () => []).add(tx);
      }

      final points = <SalesTrendPoint>[];
      for (int h = 8; h <= 21; h++) {
        final txList = map[h] ?? [];
        final rev = txList.fold(0, (sum, t) => sum + t.total);
        points.add(
          SalesTrendPoint(
            date: DateTime(startDate.year, startDate.month, startDate.day, h),
            label: '${h.toString().padLeft(2, '0')}:00',
            revenue: rev,
            transactionCount: txList.length,
          ),
        );
      }
      return points;
    } else {
      // Kelompokkan per hari
      final map = <String, List<Transaction>>{};
      for (final tx in completedTx) {
        final key = '${tx.createdAt.year}-${tx.createdAt.month.toString().padLeft(2, '0')}-${tx.createdAt.day.toString().padLeft(2, '0')}';
        map.putIfAbsent(key, () => []).add(tx);
      }

      final points = <SalesTrendPoint>[];
      var current = DateTime(startDate.year, startDate.month, startDate.day);
      final last = DateTime(endDate.year, endDate.month, endDate.day);

      while (!current.isAfter(last)) {
        final key = '${current.year}-${current.month.toString().padLeft(2, '0')}-${current.day.toString().padLeft(2, '0')}';
        final txList = map[key] ?? [];
        final rev = txList.fold(0, (sum, t) => sum + t.total);
        final label = '${current.day}/${current.month}';

        points.add(
          SalesTrendPoint(
            date: current,
            label: label,
            revenue: rev,
            transactionCount: txList.length,
          ),
        );
        current = current.add(const Duration(days: 1));
      }

      return points;
    }
  }
}
