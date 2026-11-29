import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/transactions/transactions_screen.dart';

void main() {
  late AppDatabase db;
  late TransactionRepository txRepo;
  late ProductRepository prodRepo;

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    txRepo = TransactionRepository(db);
    prodRepo = ProductRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Transactions History & Void Tests', () {
    test('1. Simpan transaksi dan Void atomik mengembalikan stok', () async {
      // 1. Buat produk dengan stok awal 10.000 (10 pcs)
      final prod = await prodRepo.createProduct(
        name: 'Kopi Kapal Api Special',
        unit: 'pcs',
        variants: [
          const CreateProductVariantParam(
            name: 'Standar',
            price: 5000,
            costPrice: 4000,
            initialStock: 10000,
          ),
        ],
      );
      final variant = prod.variants.first;

      // 2. Checkout 3 pcs (3000)
      final tx = await txRepo.checkout(
        subtotal: 15000,
        total: 15000,
        items: [
          CheckoutItem(
            variantId: variant.id,
            nameSnapshot: 'Kopi Kapal Api Special',
            unitSnapshot: 'pcs',
            qty: 3000,
            unitPrice: 5000,
            lineTotal: 15000,
          ),
        ],
        payments: [
          const CheckoutPayment(method: PaymentMethod.cash, amount: 15000),
        ],
      );

      // Cek stok setelah checkout: 10 - 3 = 7 pcs (7000)
      expect(await prodRepo.getVariantStock(variant.id), 7000);

      // 3. Eksekusi Void transaksi
      await txRepo.voidTransaction(
        transactionId: tx.transaction.id,
        reason: 'Salah input pesanan pelanggan',
      );
      final voidedTx = await txRepo.getTransactionById(tx.transaction.id);

      expect(voidedTx, isNotNull);
      expect(voidedTx!.isVoid, isTrue);
      expect(voidedTx.transaction.voidReason, 'Salah input pesanan pelanggan');
      expect(voidedTx.transaction.voidedAt, isNotNull);

      // 4. Verifikasi stok kembali utuh ke 10 pcs (10000)
      expect(await prodRepo.getVariantStock(variant.id), 10000);

      // Verifikasi mutasi stok void tercatat di DB
      final mutations = await (db.select(db.stockMutations)
            ..where((t) => t.variantId.equals(variant.id)))
          .get();
      expect(mutations.length, 3); // initial (10), sale (-3), void (+3)
      expect(mutations.last.type, 'void');
      expect(mutations.last.qty, 3000);
    });

    testWidgets('2. Layar Riwayat Transaksi menampilkan list dan filter', (tester) async {
      // Buat 1 transaksi completed
      await txRepo.checkout(
        subtotal: 20000,
        total: 20000,
        note: 'Pesanan Meja 1',
        items: [],
        payments: [
          const CheckoutPayment(method: PaymentMethod.cash, amount: 20000),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dbProvider.overrideWithValue(db),
          ],
          child: const MaterialApp(
            home: TransactionsScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Riwayat Transaksi'), findsOneWidget);
      expect(find.textContaining('KSR-'), findsOneWidget);
      expect(find.text('SELESAI'), findsOneWidget);
      expect(find.text('Catatan: Pesanan Meja 1'), findsOneWidget);

      // Unmount
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });
}
