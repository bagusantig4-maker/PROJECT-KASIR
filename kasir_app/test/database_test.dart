import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku/core/qty.dart';
import 'package:kasirku/data/db/database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    // Inisialisasi in-memory database untuk setiap test
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('Database Schema Tests - Kasirku', () {
    test('1. Insert kategori, produk, varian, dan harga grosir', () async {
      // 1a. Insert Category
      final categoryId = generateId();
      await db.into(db.categories).insert(
            CategoriesCompanion.insert(
              id: Value(categoryId),
              name: 'Makanan Ringan',
              color: const Value('#FF5722'),
              sortOrder: const Value(1),
            ),
          );

      final category = await (db.select(db.categories)
            ..where((tbl) => tbl.id.equals(categoryId)))
          .getSingle();

      expect(category.name, 'Makanan Ringan');
      expect(category.color, '#FF5722');
      expect(category.sortOrder, 1);
      expect(category.createdAt, isNotNull);
      expect(category.updatedAt, isNotNull);
      expect(category.deletedAt, isNull);

      // 1b. Insert Product
      final productId = generateId();
      await db.into(db.products).insert(
            ProductsCompanion.insert(
              id: Value(productId),
              categoryId: Value(categoryId),
              name: 'Keripik Singkong Renyah',
              unit: const Value('pcs'),
              photoPath: const Value('/photos/keripik.jpg'),
            ),
          );

      final product = await (db.select(db.products)
            ..where((tbl) => tbl.id.equals(productId)))
          .getSingle();

      expect(product.name, 'Keripik Singkong Renyah');
      expect(product.unit, 'pcs');
      expect(product.categoryId, categoryId);
      expect(product.isActive, isTrue);

      // 1c. Insert Product Variant
      final variantId = generateId();
      await db.into(db.productVariants).insert(
            ProductVariantsCompanion.insert(
              id: Value(variantId),
              productId: productId,
              name: 'Pedas Manis 150g',
              barcode: const Value('8991234567890'),
              sku: const Value('KRP-PD-150'),
              price: 15000, // Rp 15.000
              costPrice: const Value(9000), // Modal Rp 9.000
              trackStock: const Value(true),
              lowStockThreshold: const Value(5000), // 5 pcs (5.000 seperseribu)
            ),
          );

      final variant = await (db.select(db.productVariants)
            ..where((tbl) => tbl.id.equals(variantId)))
          .getSingle();

      expect(variant.name, 'Pedas Manis 150g');
      expect(variant.barcode, '8991234567890');
      expect(variant.price, 15000);
      expect(variant.costPrice, 9000);
      expect(variant.lowStockThreshold, 5000);
      expect(variant.trackStock, isTrue);

      // 1d. Insert Price Tier (Harga Grosir)
      final tierId = generateId();
      await db.into(db.priceTiers).insert(
            PriceTiersCompanion.insert(
              id: Value(tierId),
              variantId: variantId,
              minQty: toInternalQty(10), // Beli min 10 pcs (10.000 seperseribu)
              price: 13500, // Harga grosir Rp 13.500
            ),
          );

      final tier = await (db.select(db.priceTiers)
            ..where((tbl) => tbl.id.equals(tierId)))
          .getSingle();

      expect(tier.variantId, variantId);
      expect(tier.minQty, 10000);
      expect(tier.price, 13500);
    });

    test('2. Mutasi stok (initial, sale, restock) dan hitung SUM(qty)', () async {
      // Setup data produk & varian terlebih dahulu
      final categoryId = generateId();
      await db.into(db.categories).insert(
            CategoriesCompanion.insert(
              id: Value(categoryId),
              name: 'Minuman',
            ),
          );

      final productId = generateId();
      await db.into(db.products).insert(
            ProductsCompanion.insert(
              id: Value(productId),
              categoryId: Value(categoryId),
              name: 'Kopi Susu Gula Aren',
            ),
          );

      final variantId = generateId();
      await db.into(db.productVariants).insert(
            ProductVariantsCompanion.insert(
              id: Value(variantId),
              productId: productId,
              name: 'Botol 1 Liter',
              price: 35000,
            ),
          );

      // Awal: Stok harus 0
      final initialStock = await db.getVariantStock(variantId);
      expect(initialStock, 0);

      // 2a. Mutasi stok awal (initial): +50 botol (50.000 seperseribu)
      await db.into(db.stockMutations).insert(
            StockMutationsCompanion.insert(
              variantId: variantId,
              qty: toInternalQty(50),
              type: StockMutationType.initial,
              note: const Value('Stok awal toko buka'),
            ),
          );

      final stockAfterInitial = await db.getVariantStock(variantId);
      expect(stockAfterInitial, 50000); // 50 botol

      // 2b. Mutasi stok penjualan (sale): -3 botol (-3.000 seperseribu)
      await db.into(db.stockMutations).insert(
            StockMutationsCompanion.insert(
              variantId: variantId,
              qty: -toInternalQty(3),
              type: StockMutationType.sale,
              refId: const Value('TRX-001'),
              note: const Value('Penjualan nota TRX-001'),
            ),
          );

      final stockAfterSale = await db.getVariantStock(variantId);
      expect(stockAfterSale, 47000); // 47 botol tersisa

      // 2c. Mutasi barang timbang/desimal (cth: jual 1.5 botol / -1500)
      await db.into(db.stockMutations).insert(
            StockMutationsCompanion.insert(
              variantId: variantId,
              qty: -1500, // 1.5 unit
              type: StockMutationType.sale,
            ),
          );

      final stockAfterDecimalSale = await db.getVariantStock(variantId);
      expect(stockAfterDecimalSale, 45500); // 45.5 unit

      // 2d. Mutasi restok: +20 botol (+20.000 seperseribu)
      await db.into(db.stockMutations).insert(
            StockMutationsCompanion.insert(
              variantId: variantId,
              qty: toInternalQty(20),
              type: StockMutationType.restock,
              note: const Value('Kulakan agen'),
            ),
          );

      final finalStock = await db.getVariantStock(variantId);
      expect(finalStock, 65500); // 45.5 + 20 = 65.5 botol
    });

    test('3. Soft delete (deleted_at != null)', () async {
      final categoryId = generateId();
      await db.into(db.categories).insert(
            CategoriesCompanion.insert(
              id: Value(categoryId),
              name: 'Kategori Uji Soft Delete',
            ),
          );

      // Pastikan kategori aktif muncul dalam filter deletedAt == null
      final activeCategoriesBefore = await (db.select(db.categories)
            ..where((tbl) => tbl.deletedAt.isNull()))
          .get();
      expect(activeCategoriesBefore.length, 1);

      // Lakukan soft delete dengan mengisi deletedAt
      final now = DateTime.now();
      await (db.update(db.categories)..where((tbl) => tbl.id.equals(categoryId)))
          .write(CategoriesCompanion(deletedAt: Value(now)));

      // Kategori aktif sekarang 0
      final activeCategoriesAfter = await (db.select(db.categories)
            ..where((tbl) => tbl.deletedAt.isNull()))
          .get();
      expect(activeCategoriesAfter.isEmpty, isTrue);

      // Data tetap ada di database untuk keperluan sinkronisasi / audit
      final allCategories = await db.select(db.categories).get();
      expect(allCategories.length, 1);
      expect(allCategories.first.deletedAt, isNotNull);
    });

    test('4. Foreign key constraint enforcement', () async {
      // 4a. Coba insert Product dengan categoryId yang tidak ada di tabel categories
      expect(
        () async {
          await db.into(db.products).insert(
                ProductsCompanion.insert(
                  categoryId: const Value('non-existent-category-id'),
                  name: 'Produk Tanpa Kategori Valid',
                ),
              );
        },
        throwsA(isA<SqliteException>()),
      );

      // 4b. Coba insert ProductVariant dengan productId yang tidak ada
      expect(
        () async {
          await db.into(db.productVariants).insert(
                ProductVariantsCompanion.insert(
                  productId: 'non-existent-product-id',
                  name: 'Varian Yatim',
                  price: 10000,
                ),
              );
        },
        throwsA(isA<SqliteException>()),
      );

      // 4c. Coba insert StockMutation dengan variantId yang tidak ada
      expect(
        () async {
          await db.into(db.stockMutations).insert(
                StockMutationsCompanion.insert(
                  variantId: 'non-existent-variant-id',
                  qty: 1000,
                  type: StockMutationType.initial,
                ),
              );
        },
        throwsA(isA<SqliteException>()),
      );

      // 4d. Coba insert TransactionItem dengan variantId yang tidak ada
      final customerId = generateId();
      await db.into(db.customers).insert(
            CustomersCompanion.insert(
              id: Value(customerId),
              name: 'Pak Budi',
            ),
          );

      final transactionId = generateId();
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              id: Value(transactionId),
              number: 'KSR-20261117-0001',
              status: TransactionStatus.completed,
              customerId: Value(customerId),
              subtotal: 50000,
              total: 50000,
            ),
          );

      expect(
        () async {
          await db.into(db.transactionItems).insert(
                TransactionItemsCompanion.insert(
                  transactionId: transactionId,
                  variantId: 'non-existent-variant',
                  nameSnapshot: 'Barang Fiktif',
                  unitSnapshot: 'pcs',
                  qty: 1000,
                  unitPrice: 50000,
                  costPrice: 40000,
                  lineTotal: 50000,
                ),
              );
        },
        throwsA(isA<SqliteException>()),
      );
    });

    test('5. Transaksi, Pembayaran, Pelanggan, dan Nomor Unik Transaksi', () async {
      // Pelanggan
      final customerId = generateId();
      await db.into(db.customers).insert(
            CustomersCompanion.insert(
              id: Value(customerId),
              name: 'Ibu Ani',
              phone: const Value('081234567890'),
            ),
          );

      // Transaksi
      const transNumber = 'KSR-20261117-0002';
      final transactionId = generateId();
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              id: Value(transactionId),
              number: transNumber,
              status: TransactionStatus.completed,
              customerId: Value(customerId),
              subtotal: 100000,
              discountTotal: const Value(5000),
              taxTotal: const Value(0),
              total: 95000,
            ),
          );

      // Pembayaran Split (Tunai Rp 50.000 + QRIS Rp 45.000)
      await db.into(db.payments).insert(
            PaymentsCompanion.insert(
              transactionId: transactionId,
              method: PaymentMethod.cash,
              amount: 50000,
              paidAt: DateTime.now(),
            ),
          );

      await db.into(db.payments).insert(
            PaymentsCompanion.insert(
              transactionId: transactionId,
              method: PaymentMethod.qris,
              amount: 45000,
              paidAt: DateTime.now(),
            ),
          );

      final payments = await (db.select(db.payments)
            ..where((tbl) => tbl.transactionId.equals(transactionId)))
          .get();
      expect(payments.length, 2);

      final totalPaid = payments.fold<int>(0, (sum, p) => sum + p.amount);
      expect(totalPaid, 95000);

      // Coba masukkan transaksi dengan nomor yang sama (UNIQUE constraint)
      expect(
        () async {
          await db.into(db.transactions).insert(
                TransactionsCompanion.insert(
                  id: Value(generateId()),
                  number: transNumber, // Duplikat!
                  status: TransactionStatus.completed,
                  subtotal: 50000,
                  total: 50000,
                ),
              );
        },
        throwsA(isA<SqliteException>()),
      );
    });

    test('6. Tabel Pengeluaran dan Kategori Pengeluaran', () async {
      final expCatId = generateId();
      await db.into(db.expenseCategories).insert(
            ExpenseCategoriesCompanion.insert(
              id: Value(expCatId),
              name: 'Operasional Toko',
            ),
          );

      final expenseId = generateId();
      final now = DateTime.now();
      await db.into(db.expenses).insert(
            ExpensesCompanion.insert(
              id: Value(expenseId),
              categoryId: Value(expCatId),
              amount: 150000, // Rp 150.000
              date: now,
              note: const Value('Bayar listrik bulanan'),
            ),
          );

      final expense = await (db.select(db.expenses)
            ..where((tbl) => tbl.id.equals(expenseId)))
          .getSingle();

      expect(expense.amount, 150000);
      expect(expense.categoryId, expCatId);
      expect(expense.note, 'Bayar listrik bulanan');
    });

    test('7. Tabel Pengaturan (Settings)', () async {
      await db.into(db.settings).insert(
            SettingsCompanion.insert(
              key: 'store_name',
              value: 'Toko Berkah Bersama',
            ),
          );

      await db.into(db.settings).insert(
            SettingsCompanion.insert(
              key: 'store_address',
              value: 'Jl. Merdeka No. 45, Jakarta',
            ),
          );

      final setting = await (db.select(db.settings)
            ..where((tbl) => tbl.key.equals('store_name')))
          .getSingle();

      expect(setting.key, 'store_name');
      expect(setting.value, 'Toko Berkah Bersama');
      expect(setting.createdAt, isNotNull);
      expect(setting.updatedAt, isNotNull);
    });
  });
}
