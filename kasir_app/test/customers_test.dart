import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/customer_repository.dart';
import 'package:kasirku/data/repositories/product_repository.dart';
import 'package:kasirku/data/repositories/transaction_repository.dart';

void main() {
  late AppDatabase db;
  late CustomerRepository customerRepo;
  late ProductRepository productRepo;
  late TransactionRepository transactionRepo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    customerRepo = CustomerRepository(db);
    productRepo = ProductRepository(db);
    transactionRepo = TransactionRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Customer & Kasbon Test Suite', () {
    test('1. CRUD Pelanggan (Create, Read, Update, Soft Delete)', () async {
      // Create
      final c1 = await customerRepo.createCustomer(
        name: 'Pak RT Bambang',
        phone: '081234567890',
        note: 'Rumah no 12',
      );
      expect(c1.name, 'Pak RT Bambang');
      expect(c1.phone, '081234567890');

      // Read
      final list = await customerRepo.getCustomers();
      expect(list.length, 1);
      expect(list.first.name, 'Pak RT Bambang');
      expect(list.first.totalSpent, 0);
      expect(list.first.totalDebt, 0);

      // Update
      await customerRepo.updateCustomer(
        id: c1.id,
        name: 'Bambang Sudarsono',
        phone: '081299999999',
      );
      final updated = await customerRepo.getCustomerById(c1.id);
      expect(updated?.name, 'Bambang Sudarsono');
      expect(updated?.phone, '081299999999');

      // Soft Delete
      await customerRepo.deleteCustomer(c1.id);
      final afterDelete = await customerRepo.getCustomers();
      expect(afterDelete, isEmpty);

      // Pastikan tetap ada di DB dengan deletedAt terisi
      final raw = await (db.select(db.customers)..where((t) => t.id.equals(c1.id))).getSingle();
      expect(raw.deletedAt, isNotNull);
    });

    test('2. Transaksi Kasbon mencatat piutang dan sisa hutang dengan akurat', () async {
      // 1. Buat customer
      final customer = await customerRepo.createCustomer(name: 'Ibu Siti');

      // 2. Buat produk
      final prod = await productRepo.createProduct(
        name: 'Beras Pandan Wangi 5kg',
        unit: 'karung',
        variants: [
          const CreateProductVariantParam(
            name: 'Standar',
            price: 75000,
            costPrice: 65000,
            initialStock: 20000,
          ),
        ],
      );
      final variant = prod.variants.first;

      // 3. Checkout dengan metode Kasbon: Total Rp 75.000, Bayar DP Rp 25.000 (sisa kasbon Rp 50.000)
      await transactionRepo.checkout(
        subtotal: 75000,
        total: 75000,
        customerId: customer.id,
        items: [
          CheckoutItem(
            variantId: variant.id,
            nameSnapshot: 'Beras Pandan Wangi 5kg',
            unitSnapshot: 'karung',
            qty: 1000,
            unitPrice: 75000,
            lineTotal: 75000,
          ),
        ],
        payments: [
          const CheckoutPayment(
            method: PaymentMethod.cash,
            amount: 25000,
            note: 'DP Kasbon',
          ),
        ],
      );

      // 4. Verifikasi saldo customer
      final stats = await customerRepo.getCustomerById(customer.id);
      expect(stats, isNotNull);
      expect(stats!.totalSpent, 75000);
      expect(stats.totalDebt, 50000);
      expect(stats.transactionCount, 1);
      expect(stats.hasDebt, isTrue);

      // 5. Pelunasan bertahap: Bayar Rp 30.000
      await customerRepo.payCustomerDebt(
        customerId: customer.id,
        amount: 30000,
        method: PaymentMethod.cash,
      );

      final statsAfterPartial = await customerRepo.getCustomerById(customer.id);
      expect(statsAfterPartial!.totalDebt, 20000);

      // 6. Pelunasan sisa Rp 20.000 (Lunas penuh)
      await customerRepo.payCustomerDebt(
        customerId: customer.id,
        amount: 20000,
        method: PaymentMethod.qris,
      );

      final statsAfterFull = await customerRepo.getCustomerById(customer.id);
      expect(statsAfterFull!.totalDebt, 0);
      expect(statsAfterFull.hasDebt, isFalse);
    });
  });
}
