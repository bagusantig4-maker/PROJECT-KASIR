import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/reports/reports_screen.dart';

void main() {
  late AppDatabase db;
  late ProductRepository productRepo;
  late TransactionRepository transactionRepo;
  late ExpenseRepository expenseRepo;
  late ReportRepository reportRepo;

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    productRepo = ProductRepository(db);
    transactionRepo = TransactionRepository(db);
    expenseRepo = ExpenseRepository(db);
    reportRepo = ReportRepository(db);

    // =========================================================================
    // DATASET UJI MANUAL TERKONTROL
    // =========================================================================
    // 1. Kategori Produk
    final catMinuman = await productRepo.createCategory(
      name: 'Minuman Segar',
      color: '#2196F3',
    );
    final catMakanan = await productRepo.createCategory(
      name: 'Makanan Ringan',
      color: '#4CAF50',
    );

    // 2. Produk A (Minuman): Jual 10.000, Modal (HPP) 6.000, Stok 50.000 (50 unit)
    final prodA = await productRepo.createProduct(
      name: 'Kopi Susu Dingin',
      categoryId: catMinuman.id,
      unit: 'cup',
      price: 10000,
      costPrice: 6000,
      initialStock: 50000,
    );

    // 3. Produk B (Makanan): Jual 20.000, Modal (HPP) 12.000, Stok 30.000 (30 unit)
    final prodB = await productRepo.createProduct(
      name: 'Sandwich Telur Keju',
      categoryId: catMakanan.id,
      unit: 'porsi',
      price: 20000,
      costPrice: 12000,
      initialStock: 30000,
    );

    // 4. Transaksi 1 (Selesai): 2x Produk A = 20.000 (HPP 12.000, Margin 8.000) - Bayar Tunai 20.000
    await transactionRepo.checkout(
      subtotal: 20000,
      total: 20000,
      discountTotal: 0,
      taxTotal: 0,
      items: [
        CheckoutItem(
          variantId: prodA.variants.first.id,
          nameSnapshot: prodA.name,
          unitSnapshot: prodA.unit,
          qty: 2000, // 2 unit
          unitPrice: 10000,
          costPrice: 6000,
          lineTotal: 20000,
        ),
      ],
      payments: [
        const CheckoutPayment(method: 'cash', amount: 20000),
      ],
    );

    // 5. Transaksi 2 (Selesai): 1x Produk B = 20.000, Diskon Nota 2.000 -> Total 18.000 (HPP 12.000, Margin 6.000) - Bayar QRIS 18.000
    await transactionRepo.checkout(
      subtotal: 20000,
      discountTotal: 2000,
      total: 18000,
      taxTotal: 0,
      items: [
        CheckoutItem(
          variantId: prodB.variants.first.id,
          nameSnapshot: prodB.name,
          unitSnapshot: prodB.unit,
          qty: 1000, // 1 unit
          unitPrice: 20000,
          costPrice: 12000,
          lineTotal: 20000,
        ),
      ],
      payments: [
        const CheckoutPayment(method: 'qris', amount: 18000),
      ],
    );

    // 6. Transaksi 3 (Voided): 5x Produk A = 50.000, lalu di-void (tidak boleh masuk omzet/laba)
    final voidTx = await transactionRepo.checkout(
      subtotal: 50000,
      total: 50000,
      items: [
        CheckoutItem(
          variantId: prodA.variants.first.id,
          nameSnapshot: prodA.name,
          unitSnapshot: prodA.unit,
          qty: 5000,
          unitPrice: 10000,
          costPrice: 6000,
          lineTotal: 50000,
        ),
      ],
      payments: [
        const CheckoutPayment(method: 'cash', amount: 50000),
      ],
    );
    await transactionRepo.voidTransaction(
      transactionId: voidTx.id,
      reason: 'Pelanggan salah pesan',
    );

    // 7. Pengeluaran Toko: 5.000
    final catExp = await expenseRepo.createCategory('Operasional');
    await expenseRepo.createExpense(
      amount: 5000,
      date: DateTime.now(),
      categoryId: catExp.id,
      note: 'Plastik pembungkus',
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Fase 6.2 - Agregasi Laporan & Kalkulasi Finansial Presisi', () {
    test('1. Hitungan Omzet, HPP, Laba Kotor, Pengeluaran, & Laba Bersih 100% cocok dengan hitungan manual',
        () async {
      final now = DateTime.now();
      final startDate = DateTime(now.year, now.month, now.day);
      final endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);

      final summary = await reportRepo.getSalesReportSummary(
        startDate: startDate,
        endDate: endDate,
      );

      // Verifikasi Hitungan Manual:
      // Penjualan Kotor (Gross Sales) = 20.000 + 20.000 = 40.000
      expect(summary.grossSales, equals(40000));

      // Diskon = 2.000
      expect(summary.totalDiscounts, equals(2000));

      // Omzet Bersih (Total Revenue) = 40.000 - 2.000 = 38.000
      expect(summary.totalRevenue, equals(38000));

      // HPP Snapshot Total = (2 * 6.000) + (1 * 12.000) = 12.000 + 12.000 = 24.000
      expect(summary.totalCost, equals(24000));

      // Laba Kotor = 38.000 - 24.000 = 14.000
      expect(summary.grossProfit, equals(14000));

      // Total Pengeluaran = 5.000
      expect(summary.totalExpenses, equals(5000));

      // Laba Bersih = 14.000 - 5.000 = 9.000
      expect(summary.netProfit, equals(9000));

      // Jumlah transaksi selesai = 2, void = 1
      expect(summary.completedTransactionCount, equals(2));
      expect(summary.voidTransactionCount, equals(1));
    });

    test('2. Analisis Produk Terlaris, Kategori, dan Metode Bayar', () async {
      final now = DateTime.now();
      final startDate = DateTime(now.year, now.month, now.day);
      final endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);

      // 2.1 Produk Terlaris
      final topProducts = await reportRepo.getTopSellingProducts(
        startDate: startDate,
        endDate: endDate,
      );
      expect(topProducts.length, equals(2));
      expect(topProducts.first.name, equals('Kopi Susu Dingin'));
      expect(topProducts.first.totalQty, equals(2000)); // 2 unit

      // 2.2 Penjualan per Kategori
      final categories = await reportRepo.getSalesByCategory(
        startDate: startDate,
        endDate: endDate,
      );
      expect(categories.length, equals(2));
      expect(categories.any((c) => c.categoryName == 'Minuman Segar'), isTrue);
      expect(categories.any((c) => c.categoryName == 'Makanan Ringan'), isTrue);

      // 2.3 Penjualan per Metode Bayar
      final payments = await reportRepo.getSalesByPaymentMethod(
        startDate: startDate,
        endDate: endDate,
      );
      expect(payments.length, equals(2));
      final cashPay = payments.firstWhere((p) => p.method == 'cash');
      final qrisPay = payments.firstWhere((p) => p.method == 'qris');
      expect(cashPay.totalAmount, equals(20000));
      expect(qrisPay.totalAmount, equals(18000));
    });

    testWidgets('3. ReportsScreen menampilkan 4 Kartu KPI dan Grafik fl_chart',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final container = ProviderContainer(
        overrides: [
          dbProvider.overrideWithValue(db),
          reportRepositoryProvider.overrideWithValue(reportRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: ReportsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Periksa keberadaan elemen KPI
      expect(find.text('Laporan & Analisis'), findsOneWidget);
      expect(find.text('Omzet Penjualan'), findsOneWidget);
      expect(find.text('Laba Kotor'), findsOneWidget);
      expect(find.text('Pengeluaran'), findsOneWidget);
      expect(find.text('Laba Bersih'), findsOneWidget);
      expect(find.text('Grafik Tren Penjualan'), findsOneWidget);
      expect(find.text('5 Produk Terlaris'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
