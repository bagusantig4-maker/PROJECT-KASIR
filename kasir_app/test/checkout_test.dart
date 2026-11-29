import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/product_repository.dart';
import 'package:kasirku/data/repositories/transaction_repository.dart';
import 'package:kasirku/features/pos/cart_provider.dart';

void main() {
  late AppDatabase db;
  late ProductRepository productRepo;
  late TransactionRepository transactionRepo;

  setUp(() {
    // Inisialisasi in-memory database dengan foreign key aktif
    db = AppDatabase.forTesting(NativeDatabase.memory());
    productRepo = ProductRepository(db);
    transactionRepo = TransactionRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Checkout & Cart Logic Test Suite - Kasirku', () {
    // =========================================================================
    // 1. Kalkulasi Harga Grosir Otomatis
    // =========================================================================
    test('1. Kalkulasi harga grosir otomatis saat qty melebihi minQty', () async {
      // Setup DTO Product & Variant dengan 2 tier harga grosir
      final dummyProduct = ProductWithDetails(
        product: Product(
          id: 'prod-1',
          name: 'Beras Premium',
          unit: 'kg',
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
        variants: [
          ProductVariantWithStock(
            variant: ProductVariant(
              id: 'var-1',
              productId: 'prod-1',
              name: 'Standar',
              price: 15000, // Harga eceran normal Rp 15.000
              costPrice: 12000,
              trackStock: true,
              isActive: true,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
            stock: 100000,
            priceTiers: [
              PriceTier(
                id: 'tier-1',
                variantId: 'var-1',
                minQty: 5000, // Mulai dari 5 kg (5000 seperseribu)
                price: 14000, // Harga grosir Rp 14.000/kg
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ),
              PriceTier(
                id: 'tier-2',
                variantId: 'var-1',
                minQty: 10000, // Mulai dari 10 kg (10000 seperseribu)
                price: 13000, // Harga grosir Rp 13.000/kg
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ),
            ],
          ),
        ],
      );

      final variant = dummyProduct.variants.first;

      // Kasus 1: Qty di bawah minQty tier pertama (misal 2 kg = 2000)
      final cartItemEcer = CartItem(
        product: dummyProduct,
        variant: variant,
        qty: 2000,
      );
      expect(cartItemEcer.effectiveUnitPrice, 15000);
      expect(cartItemEcer.subtotal, 30000); // 15.000 * 2 = 30.000
      expect(cartItemEcer.lineTotal, 30000);

      // Kasus 2: Qty tepat di batas minQty tier 1 (5 kg = 5000)
      final cartItemGrosir1 = cartItemEcer.copyWith(qty: 5000);
      expect(cartItemGrosir1.effectiveUnitPrice, 14000);
      expect(cartItemGrosir1.subtotal, 70000); // 14.000 * 5 = 70.000

      // Kasus 3: Qty di antara tier 1 dan tier 2 (7 kg = 7000)
      final cartItemAntara = cartItemEcer.copyWith(qty: 7000);
      expect(cartItemAntara.effectiveUnitPrice, 14000);
      expect(cartItemAntara.subtotal, 98000); // 14.000 * 7 = 98.000

      // Kasus 4: Qty mencapai tier 2 (10 kg = 10000)
      final cartItemGrosir2 = cartItemEcer.copyWith(qty: 10000);
      expect(cartItemGrosir2.effectiveUnitPrice, 13000);
      expect(cartItemGrosir2.subtotal, 130000); // 13.000 * 10 = 130.000

      // Kasus 5: Qty jauh di atas tier 2 (25 kg = 25000)
      final cartItemBesar = cartItemEcer.copyWith(qty: 25000);
      expect(cartItemBesar.effectiveUnitPrice, 13000);
      expect(cartItemBesar.subtotal, 325000); // 13.000 * 25 = 325.000

      // Kasus 6: Kasir menimpa harga dengan manualUnitPrice (misal Rp 12.500)
      final cartItemManual = cartItemBesar.copyWith(manualUnitPrice: 12500);
      expect(cartItemManual.effectiveUnitPrice, 12500);
      expect(cartItemManual.subtotal, 312500); // 12.500 * 25 = 312.500
    });

    // =========================================================================
    // 2. Kalkulasi Subtotal, Diskon Item, Diskon Nota, Pajak, dan Total Akhir
    // =========================================================================
    test('2. Kalkulasi subtotal, diskon item, diskon nota, pajak, dan total akhir', () {
      final productA = ProductWithDetails(
        product: Product(
          id: 'prod-a',
          name: 'Minyak Goreng 2L',
          unit: 'pouch',
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
        variants: [
          ProductVariantWithStock(
            variant: ProductVariant(
              id: 'var-a',
              productId: 'prod-a',
              name: 'Standar',
              price: 35000,
              costPrice: 30000,
              trackStock: true,
              isActive: true,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
            stock: 50000,
          ),
        ],
      );

      final productB = ProductWithDetails(
        product: Product(
          id: 'prod-b',
          name: 'Gula Pasir 1kg',
          unit: 'kg',
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
        variants: [
          ProductVariantWithStock(
            variant: ProductVariant(
              id: 'var-b',
              productId: 'prod-b',
              name: 'Standar',
              price: 18000,
              costPrice: 15000,
              trackStock: true,
              isActive: true,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
            stock: 50000,
          ),
        ],
      );

      // Item A: 2 pouch @ Rp 35.000 = Rp 70.000, ada diskon item Rp 5.000 -> lineTotal = Rp 65.000
      final itemA = CartItem(
        product: productA,
        variant: productA.variants.first,
        qty: 2000,
        discount: 5000,
      );
      expect(itemA.subtotal, 70000);
      expect(itemA.lineTotal, 65000);

      // Item B: 1.5 kg @ Rp 18.000 = Rp 27.000, diskon Rp 0 -> lineTotal = Rp 27.000
      final itemB = CartItem(
        product: productB,
        variant: productB.variants.first,
        qty: 1500,
        discount: 0,
      );
      expect(itemB.subtotal, 27000);
      expect(itemB.lineTotal, 27000);

      // Buat CartState dengan 2 item tersebut
      final cart = CartState(
        items: [itemA, itemB],
        orderDiscount: 10000, // Diskon nota Rp 10.000
        taxRatePercent: 10, // Pajak 10%
        customerId: 'cust-1',
        note: 'Pesanan Warung Bu Siti',
      );

      // Verifikasi Subtotal (sum of item.lineTotal): 65.000 + 27.000 = 92.000
      expect(cart.subtotal, 92000);

      // Verifikasi Raw Subtotal (sum of item.subtotal): 70.000 + 27.000 = 97.000
      expect(cart.rawSubtotal, 97000);

      // Verifikasi Diskon Item (5.000) dan Diskon Total (10.000 + 5.000 = 15.000)
      expect(cart.itemDiscountTotal, 5000);
      expect(cart.discountTotal, 15000);

      // Verifikasi Pajak 10% dari subtotal: (92.000 * 10 / 100) = 9.200
      expect(cart.taxTotal, 9200);

      // Verifikasi Total Akhir: max(0, subtotal - orderDiscount + taxTotal)
      // 92.000 - 10.000 + 9.200 = 91.200
      expect(cart.total, 91200);

      // Verifikasi kuantitas & item count
      expect(cart.itemCount, 2);
      expect(cart.totalQty, 3500); // 2000 + 1500 = 3500 (3.5 unit)

      // Verifikasi batas bawah total tidak boleh negatif (clamped to 0)
      final cartDiskonBesar = cart.copyWith(orderDiscount: 200000);
      expect(cartDiskonBesar.total, 0);
    });

    // =========================================================================
    // 3. Checkout Sukses Atomik: Transaksi, Items, Pembayaran, dan Mutasi Stok
    // =========================================================================
    test('3. Checkout sukses: Transaction, Items, Payments tersimpan, dan stok varian terpotong sejumlah -qty', () async {
      // 1. Buat produk dan varian dengan stok awal di database
      final createdProduct = await productRepo.createProduct(
        name: 'Kopi Susu Gula Aren',
        unit: 'cup',
        price: 18000,
        costPrice: 8000,
        initialStock: 50000, // Stok awal 50 cup (50.000 seperseribu)
        trackStock: true,
      );
      final variant = createdProduct.variants.first;

      // Verifikasi stok awal
      final initialStock = await db.getVariantStock(variant.id);
      expect(initialStock, 50000);

      // 2. Siapkan item checkout (3 cup = 3000 seperseribu)
      final checkoutItems = [
        CheckoutItem(
          variantId: variant.id,
          nameSnapshot: 'Kopi Susu Gula Aren - Standar',
          unitSnapshot: 'cup',
          qty: 3000,
          unitPrice: 18000,
          costPrice: 8000,
          discount: 4000, // Diskon Rp 4.000
          lineTotal: 50000, // (18.000 * 3) - 4.000 = 50.000
          trackStock: true,
        ),
      ];

      final checkoutPayments = [
        const CheckoutPayment(
          method: PaymentMethod.cash,
          amount: 50000,
          note: 'Uang pas',
        ),
      ];

      // 3. Jalankan checkout atomik
      final result = await transactionRepo.checkout(
        subtotal: 50000,
        discountTotal: 4000,
        taxTotal: 0,
        total: 50000,
        note: 'Meja 5',
        items: checkoutItems,
        payments: checkoutPayments,
      );

      // 4. Verifikasi kembalian DTO TransactionWithDetails
      expect(result.id, isNotEmpty);
      expect(result.number, startsWith('KSR-'));
      expect(result.status, TransactionStatus.completed);
      expect(result.subtotal, 50000);
      expect(result.discountTotal, 4000);
      expect(result.total, 50000);
      expect(result.items.length, 1);
      expect(result.payments.length, 1);
      expect(result.isPaidInFull, isTrue);

      // 5. Verifikasi di tabel Transactions
      final savedTx = await (db.select(db.transactions)
            ..where((tbl) => tbl.id.equals(result.id)))
          .getSingle();
      expect(savedTx.number, result.number);
      expect(savedTx.status, TransactionStatus.completed);
      expect(savedTx.total, 50000);
      expect(savedTx.note, 'Meja 5');

      // 6. Verifikasi di tabel TransactionItems
      final savedItems = await (db.select(db.transactionItems)
            ..where((tbl) => tbl.transactionId.equals(result.id)))
          .get();
      expect(savedItems.length, 1);
      expect(savedItems.first.variantId, variant.id);
      expect(savedItems.first.nameSnapshot, 'Kopi Susu Gula Aren - Standar');
      expect(savedItems.first.unitSnapshot, 'cup');
      expect(savedItems.first.qty, 3000);
      expect(savedItems.first.unitPrice, 18000);
      expect(savedItems.first.costPrice, 8000);
      expect(savedItems.first.discount, 4000);
      expect(savedItems.first.lineTotal, 50000);

      // 7. Verifikasi di tabel Payments
      final savedPayments = await (db.select(db.payments)
            ..where((tbl) => tbl.transactionId.equals(result.id)))
          .get();
      expect(savedPayments.length, 1);
      expect(savedPayments.first.method, PaymentMethod.cash);
      expect(savedPayments.first.amount, 50000);
      expect(savedPayments.first.note, 'Uang pas');

      // 8. Verifikasi di tabel StockMutations: mutasi bernilai -3000, tipe 'sale'
      final savedMutations = await (db.select(db.stockMutations)
            ..where((tbl) => tbl.refId.equals(result.id)))
          .get();
      expect(savedMutations.length, 1);
      expect(savedMutations.first.variantId, variant.id);
      expect(savedMutations.first.qty, -3000); // Negatif seperseribu untuk penjualan
      expect(savedMutations.first.type, StockMutationType.sale);
      expect(savedMutations.first.note, 'Penjualan #${result.number}');

      // 9. Verifikasi stok varian berkurang: 50.000 - 3.000 = 47.000
      final updatedStock = await db.getVariantStock(variant.id);
      expect(updatedStock, 47000);
    });

    // =========================================================================
    // 4. Format Nomor Transaksi Urut Per Hari
    // =========================================================================
    test('4. Format nomor transaksi urut per hari (KSR-YYYYMMDD-0001, KSR-YYYYMMDD-0002)', () async {
      final day1 = DateTime(2026, 11, 17, 10, 30);
      final day2 = DateTime(2026, 11, 18, 9, 15);

      // Nomor pertama di hari 1
      final no1 = await transactionRepo.generateTransactionNumber(day1);
      expect(no1, 'KSR-20261117-0001');

      // Simpan transaksi pertama di hari 1
      await transactionRepo.checkout(
        number: no1,
        subtotal: 10000,
        total: 10000,
        items: const [],
        createdAt: day1,
      );

      // Nomor kedua di hari 1
      final no2 = await transactionRepo.generateTransactionNumber(day1);
      expect(no2, 'KSR-20261117-0002');

      // Simpan transaksi kedua di hari 1
      await transactionRepo.checkout(
        number: no2,
        subtotal: 20000,
        total: 20000,
        items: const [],
        createdAt: day1,
      );

      // Nomor ketiga di hari 1
      final no3 = await transactionRepo.generateTransactionNumber(day1);
      expect(no3, 'KSR-20261117-0003');

      // Hari berganti ke hari 2: nomor urut harus reset ke 0001
      final noDay2_1 = await transactionRepo.generateTransactionNumber(day2);
      expect(noDay2_1, 'KSR-20261118-0001');

      // Simpan transaksi pertama di hari 2
      await transactionRepo.checkout(
        number: noDay2_1,
        subtotal: 15000,
        total: 15000,
        items: const [],
        createdAt: day2,
      );

      // Nomor kedua di hari 2
      final noDay2_2 = await transactionRepo.generateTransactionNumber(day2);
      expect(noDay2_2, 'KSR-20261118-0002');
    });

    // =========================================================================
    // 5. Split Payment: Kombinasi Tunai + QRIS dalam 1 Nota
    // =========================================================================
    test('5. Split payment: kombinasi Tunai + QRIS dalam 1 nota', () async {
      final createdProduct = await productRepo.createProduct(
        name: 'Paket Makan Siang',
        unit: 'porsi',
        price: 75000,
        initialStock: 20000,
      );
      final variant = createdProduct.variants.first;

      final items = [
        CheckoutItem(
          variantId: variant.id,
          nameSnapshot: 'Paket Makan Siang',
          unitSnapshot: 'porsi',
          qty: 1000,
          unitPrice: 75000,
          lineTotal: 75000,
        ),
      ];

      // Split Payment: Rp 50.000 Tunai + Rp 25.000 QRIS = Total Rp 75.000
      final splitPayments = [
        const CheckoutPayment(
          method: PaymentMethod.cash,
          amount: 50000,
          note: 'Bayar tunai Rp 50.000',
        ),
        const CheckoutPayment(
          method: PaymentMethod.qris,
          amount: 25000,
          note: 'Sisa QRIS Rp 25.000',
        ),
      ];

      final result = await transactionRepo.checkout(
        subtotal: 75000,
        total: 75000,
        items: items,
        payments: splitPayments,
      );

      // Verifikasi transaksi
      expect(result.total, 75000);
      expect(result.payments.length, 2);
      expect(result.totalPaid, 75000);
      expect(result.remainingAmount, 0);
      expect(result.isPaidInFull, isTrue);

      // Verifikasi di tabel Payments
      final dbPayments = await (db.select(db.payments)
            ..where((tbl) => tbl.transactionId.equals(result.id))
            ..orderBy([(tbl) => OrderingTerm(expression: tbl.createdAt)]))
          .get();

      expect(dbPayments.length, 2);
      expect(dbPayments[0].method, PaymentMethod.cash);
      expect(dbPayments[0].amount, 50000);
      expect(dbPayments[1].method, PaymentMethod.qris);
      expect(dbPayments[1].amount, 25000);
    });

    // =========================================================================
    // 6. Rollback Atomik: Jika Salah Satu Insert Gagal, Tidak Ada Data Tersimpan
    // =========================================================================
    test('6. Rollback atomik: jika salah satu insert gagal, tidak ada data parsial yang tersimpan', () async {
      // Siapkan item dengan variantId fiktif yang melanggar constraint SQLite foreign keys
      const invalidVariantId = 'non-existent-variant-id-999';

      final failingItems = [
        const CheckoutItem(
          variantId: invalidVariantId, // Ini akan memicu foreign key violation
          nameSnapshot: 'Barang Fiktif',
          unitSnapshot: 'pcs',
          qty: 1000,
          unitPrice: 50000,
          lineTotal: 50000,
          trackStock: true,
        ),
      ];

      final payments = [
        const CheckoutPayment(
          method: PaymentMethod.cash,
          amount: 50000,
        ),
      ];

      // Eksekusi checkout yang diharapkan gagal
      expect(
        () async => await transactionRepo.checkout(
          subtotal: 50000,
          total: 50000,
          items: failingItems,
          payments: payments,
        ),
        throwsA(anything),
      );

      // Verifikasi bahwa sama sekali tidak ada data parsial yang tersimpan di seluruh tabel
      final transactionsCount = await (db.select(db.transactions)).get();
      final itemsCount = await (db.select(db.transactionItems)).get();
      final paymentsCount = await (db.select(db.payments)).get();
      final mutationsCount = await (db.select(db.stockMutations)).get();

      expect(transactionsCount, isEmpty, reason: 'Tabel transactions harus tetap kosong karena rollback');
      expect(itemsCount, isEmpty, reason: 'Tabel transaction_items harus tetap kosong karena rollback');
      expect(paymentsCount, isEmpty, reason: 'Tabel payments harus tetap kosong karena rollback');
      expect(mutationsCount, isEmpty, reason: 'Tabel stock_mutations harus tetap kosong karena rollback');
    });

    // =========================================================================
    // 7. Pembatalan Transaksi (Void) & Pemulihan Stok
    // =========================================================================
    test('7. Pembatalan transaksi (void) memulihkan stok varian secara atomik', () async {
      // 1. Buat produk dengan stok awal 20 cup
      final product = await productRepo.createProduct(
        name: 'Es Jeruk Murni',
        unit: 'cup',
        price: 10000,
        initialStock: 20000, // 20 cup (20000 seperseribu)
        trackStock: true,
      );
      final variant = product.variants.first;

      // 2. Checkout penjualan 5 cup
      final tx = await transactionRepo.checkout(
        subtotal: 50000,
        total: 50000,
        items: [
          CheckoutItem(
            variantId: variant.id,
            nameSnapshot: 'Es Jeruk Murni',
            unitSnapshot: 'cup',
            qty: 5000,
            unitPrice: 10000,
            lineTotal: 50000,
            trackStock: true,
          ),
        ],
        payments: [
          const CheckoutPayment(
            method: PaymentMethod.cash,
            amount: 50000,
          ),
        ],
      );

      // Stok berkurang menjadi 15 cup (15.000 seperseribu)
      expect(await db.getVariantStock(variant.id), 15000);

      // 3. Batalkan transaksi (void)
      await transactionRepo.voidTransaction(
        transactionId: tx.id,
        reason: 'Pelanggan salah pesan dan minta batal',
      );

      // 4. Periksa status transaksi berubah jadi void
      final voidedTx = await transactionRepo.getTransactionById(tx.id);
      expect(voidedTx, isNotNull);
      expect(voidedTx!.status, TransactionStatus.voided);
      expect(voidedTx.isVoided, isTrue);
      expect(voidedTx.voidReason, 'Pelanggan salah pesan dan minta batal');
      expect(voidedTx.voidedAt, isNotNull);

      // 5. Periksa stok pulih kembali ke 20 cup (20000)
      expect(await db.getVariantStock(variant.id), 20000);

      // Verifikasi mutasi bertipe voidSale tercatat di database
      final voidMutations = await (db.select(db.stockMutations)
            ..where((tbl) => tbl.refId.equals(tx.id) & tbl.type.equals(StockMutationType.voidSale)))
          .get();
      expect(voidMutations.length, 1);
      expect(voidMutations.first.qty, 5000); // Positif 5000
    });

    // =========================================================================
    // 8. Kasbon (Piutang) & Pelunasan Bertahap
    // =========================================================================
    test('8. Kasbon (pembayaran sebagian) dan pelunasan bertahap via addPayment', () async {
      // 1. Buat customer
      final custId = generateId();
      await db.into(db.customers).insert(
            CustomersCompanion.insert(
              id: Value(custId),
              name: 'Pak Budi',
              phone: const Value('08123456789'),
            ),
          );

      // 2. Transaksi total Rp 100.000, bayar DP cash Rp 40.000
      final tx = await transactionRepo.checkout(
        customerId: custId,
        subtotal: 100000,
        total: 100000,
        items: const [],
        payments: [
          const CheckoutPayment(
            method: PaymentMethod.cash,
            amount: 40000,
            note: 'DP Kasbon',
          ),
        ],
      );

      expect(tx.totalPaid, 40000);
      expect(tx.remainingAmount, 60000);
      expect(tx.isPaidInFull, isFalse);

      // 3. Pelunasan cicilan pertama: Rp 30.000 via transfer
      await transactionRepo.addPayment(
        transactionId: tx.id,
        method: PaymentMethod.transfer,
        amount: 30000,
        note: 'Cicilan 1 transfer',
      );

      final updatedTx1 = await transactionRepo.getTransactionById(tx.id);
      expect(updatedTx1!.totalPaid, 70000);
      expect(updatedTx1.remainingAmount, 30000);
      expect(updatedTx1.isPaidInFull, isFalse);

      // 4. Pelunasan sisa hutang: Rp 30.000 tunai
      await transactionRepo.addPayment(
        transactionId: tx.id,
        method: PaymentMethod.cash,
        amount: 30000,
        note: 'Pelunasan lunas',
      );

      final updatedTx2 = await transactionRepo.getTransactionById(tx.id);
      expect(updatedTx2!.totalPaid, 100000);
      expect(updatedTx2.remainingAmount, 0);
      expect(updatedTx2.isPaidInFull, isTrue);
      expect(updatedTx2.customer?.name, 'Pak Budi');
    });

    // =========================================================================
    // 9. CartNotifier Manipulasi Keranjang Lengkap
    // =========================================================================
    test('9. CartNotifier aksi manipulasi keranjang (tambah, kurangi, hapus, reset)', () {
      final notifier = CartNotifier();

      final dummyProduct = ProductWithDetails(
        product: Product(
          id: 'p1',
          name: 'Teh Botol',
          unit: 'botol',
          isActive: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
        variants: [
          ProductVariantWithStock(
            variant: ProductVariant(
              id: 'v1',
              productId: 'p1',
              name: 'Standar',
              price: 5000,
              costPrice: 3500,
              trackStock: true,
              isActive: true,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
            stock: 30000,
          ),
        ],
      );

      final variant = dummyProduct.variants.first;

      // 1. Tambah 1 unit (1000)
      notifier.addItem(dummyProduct, variant, 1000);
      expect(notifier.state.items.length, 1);
      expect(notifier.state.items.first.qty, 1000);
      expect(notifier.state.subtotal, 5000);

      // 2. Tambah lagi 2 unit (2000) untuk varian yang sama -> harus diakumulasi jadi 3000
      notifier.addItem(dummyProduct, variant, 2000);
      expect(notifier.state.items.length, 1);
      expect(notifier.state.items.first.qty, 3000);
      expect(notifier.state.subtotal, 15000);

      // 3. Update kuantitas langsung jadi 4000
      notifier.updateQty(variant.id, 4000);
      expect(notifier.state.items.first.qty, 4000);
      expect(notifier.state.subtotal, 20000);

      // 4. Set diskon item Rp 2.000
      notifier.setItemDiscount(variant.id, 2000);
      expect(notifier.state.items.first.lineTotal, 18000);
      expect(notifier.state.subtotal, 18000);

      // 5. Set diskon nota persen 10%
      notifier.setOrderDiscountPercent(10.0);
      expect(notifier.state.orderDiscount, 1800); // 10% dari 18.000
      expect(notifier.state.total, 16200); // 18.000 - 1.800

      // 6. Set pajak 11%
      notifier.setTaxRate(11);
      expect(notifier.state.taxTotal, 1980); // (18.000 * 11 / 100).round() = 1980
      expect(notifier.state.total, 18000 - 1800 + 1980); // 18180

      // 7. Update qty menjadi 0 -> item otomatis terhapus
      notifier.updateQty(variant.id, 0);
      expect(notifier.state.items, isEmpty);
      expect(notifier.state.subtotal, 0);

      // 8. Tambah lagi lalu clearCart
      notifier.addItem(dummyProduct, variant, 1000);
      expect(notifier.state.items.length, 1);
      notifier.clearCart();
      expect(notifier.state.items, isEmpty);
      expect(notifier.state.orderDiscount, 0);
      expect(notifier.state.taxRatePercent, 0);
    });

    // =========================================================================
    // 8. Item Bebas / Custom Manual & Catatan Meja
    // =========================================================================
    test('8. Penambahan item manual bebas dan catatan transaksi berhasil dicheckout tanpa mutasi stok', () async {
      final customProduct = await productRepo.getOrCreateCustomItemProduct();
      final customVariant = customProduct.variants.first;

      final notifier = CartNotifier();
      // Tambah item manual: Kue Titipan Rp 3.500 x 2 pcs
      notifier.addItem(
        customProduct,
        customVariant,
        2000,
        'Kue Titipan Ibu Sari',
        3500,
      );
      notifier.setNote('Meja 5 - Bungkus');

      expect(notifier.state.items.length, 1);
      expect(notifier.state.items.first.customItemName, 'Kue Titipan Ibu Sari');
      expect(notifier.state.items.first.effectiveUnitPrice, 3500);
      expect(notifier.state.total, 7000);
      expect(notifier.state.note, 'Meja 5 - Bungkus');

      // Lakukan checkout
      final checkoutItems = notifier.state.items.map((i) => i.toCheckoutItem()).toList();
      expect(checkoutItems.first.nameSnapshot, 'Kue Titipan Ibu Sari');
      expect(checkoutItems.first.trackStock, false);

      final trx = await transactionRepo.checkout(
        items: checkoutItems,
        payments: [
          const CheckoutPayment(method: 'cash', amount: 10000),
        ],
        subtotal: notifier.state.subtotal,
        total: notifier.state.total,
        note: notifier.state.note,
      );

      expect(trx.transaction.note, 'Meja 5 - Bungkus');
      expect(trx.items.length, 1);
      expect(trx.items.first.nameSnapshot, 'Kue Titipan Ibu Sari');
      expect(trx.items.first.lineTotal, 7000);

      // Pastikan mutasi stok TIDAK terjadi untuk item manual non-tracked
      final stockMutations = await db.select(db.stockMutations).get();
      expect(stockMutations, isEmpty);

      // Pastikan item manual tidak bocor ke katalog produk aktif
      final catalog = await productRepo.getProducts();
      expect(catalog.any((p) => p.id == 'product_custom_manual_item'), isFalse);
    });
  });
}
