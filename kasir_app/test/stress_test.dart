import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/product_repository.dart';
import 'package:kasirku/data/repositories/report_repository.dart';

void main() {
  group('Fase 8.4 - Stress Test Dataset Lokal (1.000 Produk & Transaksi Skala Besar)', () {
    late AppDatabase db;
    late ProductRepository productRepo;
    late ReportRepository reportRepo;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      productRepo = ProductRepository(db);
      reportRepo = ReportRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('1. Insert 1.000 produk & mutasi stok batch dalam waktu < 3.5 detik', () async {
      final stopwatch = Stopwatch()..start();

      // Buat Kategori Umum
      final catId = generateId();
      final now = DateTime.now();
      await db.into(db.categories).insert(
            CategoriesCompanion.insert(
              id: Value(catId),
              name: 'Kategori Uji Stress',
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );

      // Siapkan 1.000 produk, 1.000 varian, dan 1.000 mutasi stok awal
      final productEntries = <ProductsCompanion>[];
      final variantEntries = <ProductVariantsCompanion>[];
      final mutationEntries = <StockMutationsCompanion>[];

      for (int i = 1; i <= 1000; i++) {
        final pId = generateId();
        final vId = generateId();

        productEntries.add(
          ProductsCompanion.insert(
            id: Value(pId),
            categoryId: Value(catId),
            name: 'Produk Uji #$i',
            unit: const Value('pcs'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );

        variantEntries.add(
          ProductVariantsCompanion.insert(
            id: Value(vId),
            productId: pId,
            name: 'Standar',
            price: (10000 + (i * 100)),
            costPrice: Value(7000 + (i * 50)),
            barcode: Value('89900000${i.toString().padLeft(4, '0')}'),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );

        mutationEntries.add(
          StockMutationsCompanion.insert(
            id: Value(generateId()),
            variantId: vId,
            type: 'initial',
            qty: 100000, // 100 unit
            note: const Value('Stok Awal Stress Test'),
            createdAt: Value(now),
          ),
        );
      }

      // Batch insert ke SQLite
      await db.batch((batch) {
        batch.insertAll(db.products, productEntries);
        batch.insertAll(db.productVariants, variantEntries);
        batch.insertAll(db.stockMutations, mutationEntries);
      });

      stopwatch.stop();
      // Verifikasi durasi batch insert 1.000 produk (< 3.5 detik)
      expect(stopwatch.elapsedMilliseconds, lessThan(3500));

      // Verifikasi total produk di database
      final products = await productRepo.getProducts();
      expect(products.length, equals(1000));

      // Query pencarian produk harus instan (< 100ms)
      final searchWatch = Stopwatch()..start();
      final searchResult = await productRepo.getProducts(searchQuery: 'Produk Uji #99');
      searchWatch.stop();

      expect(searchResult.isNotEmpty, isTrue);
      expect(searchWatch.elapsedMilliseconds, lessThan(100));
    });

    test('2. Insert batch transaksi skala besar & kalkulasi laporan finansial instan (< 150ms)', () async {
      final now = DateTime.now();

      // Siapkan produk dasar untuk transaksi
      final p = await productRepo.createProduct(
        name: 'Barang Uji Transaksi',
        price: 20000,
        costPrice: 12000,
        initialStock: 10000000,
      );
      final variantId = p.variants.first.id;

      // Buat 1.000 transaksi realistis dengan drift batch
      final txEntries = <TransactionsCompanion>[];
      final itemEntries = <TransactionItemsCompanion>[];
      final paymentEntries = <PaymentsCompanion>[];

      for (int i = 1; i <= 1000; i++) {
        final txId = generateId();
        final txTime = now.subtract(Duration(minutes: i * 2));

        txEntries.add(
          TransactionsCompanion.insert(
            id: Value(txId),
            number: 'KSR-TEST-${i.toString().padLeft(4, '0')}',
            status: TransactionStatus.completed,
            subtotal: 20000,
            discountTotal: const Value(0),
            taxTotal: const Value(0),
            total: 20000,
            createdAt: Value(txTime),
            updatedAt: Value(txTime),
          ),
        );

        itemEntries.add(
          TransactionItemsCompanion.insert(
            id: Value(generateId()),
            transactionId: txId,
            variantId: variantId,
            nameSnapshot: 'Barang Uji Transaksi',
            unitSnapshot: 'pcs',
            qty: 1000,
            unitPrice: 20000,
            costPrice: 12000,
            discount: const Value(0),
            lineTotal: 20000,
            createdAt: Value(txTime),
            updatedAt: Value(txTime),
          ),
        );

        paymentEntries.add(
          PaymentsCompanion.insert(
            id: Value(generateId()),
            transactionId: txId,
            method: i % 2 == 0 ? 'cash' : 'qris',
            amount: 20000,
            paidAt: txTime,
            createdAt: Value(txTime),
            updatedAt: Value(txTime),
          ),
        );
      }

      await db.batch((batch) {
        batch.insertAll(db.transactions, txEntries);
        batch.insertAll(db.transactionItems, itemEntries);
        batch.insertAll(db.payments, paymentEntries);
      });

      // Uji waktu agregasi laporan penjualan untuk 1.000 transaksi
      final reportWatch = Stopwatch()..start();
      final summary = await reportRepo.getSalesReportSummary(
        startDate: now.subtract(const Duration(days: 30)),
        endDate: now.add(const Duration(days: 1)),
      );
      reportWatch.stop();

      // Verifikasi agregasi finansial
      expect(summary.completedTransactionCount, equals(1000));
      expect(summary.totalRevenue, equals(20000000)); // 1.000 * Rp20.000 = Rp20.000.000
      expect(summary.totalCost, equals(12000000)); // 1.000 * Rp12.000 = Rp12.000.000
      expect(summary.grossProfit, equals(8000000)); // Rp20.000.000 - Rp12.000.000 = Rp8.000.000
      expect(reportWatch.elapsedMilliseconds, lessThan(150));
    });
  });
}
