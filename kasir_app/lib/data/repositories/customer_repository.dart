import 'dart:math';
import 'package:drift/drift.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/transaction_repository.dart';

/// DTO representasi pelanggan toko beserta ringkasan statistik belanja dan kasbon aktif.
class CustomerWithStats {
  final Customer customer;

  /// Total nominal belanja dari seluruh transaksi yang tidak dibatalkan (non-void).
  final int totalSpent;

  /// Total sisa kasbon yang belum lunas (total transaksi - total pembayaran).
  final int totalDebt;

  /// Jumlah transaksi non-void yang pernah dilakukan pelanggan.
  final int transactionCount;

  const CustomerWithStats({
    required this.customer,
    required this.totalSpent,
    required this.totalDebt,
    required this.transactionCount,
  });

  /// ID unik pelanggan (UUIDv7)
  String get id => customer.id;

  /// Nama pelanggan
  String get name => customer.name;

  /// Nomor telepon / WhatsApp pelanggan (opsional)
  String? get phone => customer.phone;

  /// Catatan khusus mengenai pelanggan (opsional)
  String? get note => customer.note;

  /// Waktu data pelanggan dibuat
  DateTime get createdAt => customer.createdAt;

  /// Waktu data pelanggan terakhir diperbarui
  DateTime get updatedAt => customer.updatedAt;

  /// Waktu soft delete (null jika masih aktif)
  DateTime? get deletedAt => customer.deletedAt;

  /// Menandakan apakah pelanggan memiliki sisa hutang kasbon
  bool get hasDebt => totalDebt > 0;
}

/// Repository dan DAO untuk Manajemen Pelanggan serta Alur Pembayaran Kasbon (FIFO).
class CustomerRepository {
  final AppDatabase db;

  CustomerRepository(this.db);

  // ===========================================================================
  // 1. PENGAMBILAN & PENGAMATAN PELANGGAN (READ & WATCH)
  // ===========================================================================

  /// Mengamati daftar pelanggan secara reaktif (Stream) dengan filter pencarian opsional.
  /// Reaktif terhadap perubahan pada tabel pelanggan, transaksi, dan pembayaran.
  Stream<List<CustomerWithStats>> watchCustomers({String? searchQuery}) async* {
    final updates = db.tableUpdates(
      TableUpdateQuery.onAllTables([
        db.customers,
        db.transactions,
        db.payments,
      ]),
    );

    yield await getCustomers(searchQuery: searchQuery);

    await for (final _ in updates) {
      yield await getCustomers(searchQuery: searchQuery);
    }
  }

  /// Mengambil daftar pelanggan sekali baca (Future) dengan filter pencarian nama / telepon.
  Future<List<CustomerWithStats>> getCustomers({String? searchQuery}) async {
    final query = db.select(db.customers)
      ..where((tbl) => tbl.deletedAt.isNull());

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = '%${searchQuery.trim().toLowerCase()}%';
      query.where((tbl) => tbl.name.lower().like(q) | tbl.phone.like(q));
    }

    query.orderBy([
      (tbl) => OrderingTerm(
            expression: tbl.name.collate(Collate.noCase),
            mode: OrderingMode.asc,
          ),
    ]);

    final customers = await query.get();
    return _loadCustomerStats(customers);
  }

  /// Mengambil satu pelanggan beserta statistik belanja & kasbon berdasarkan ID pelanggan.
  Future<CustomerWithStats?> getCustomerById(String id) async {
    final customer = await (db.select(db.customers)
          ..where((tbl) => tbl.id.equals(id) & tbl.deletedAt.isNull()))
        .getSingleOrNull();

    if (customer == null) return null;

    final statsList = await _loadCustomerStats([customer]);
    return statsList.isNotEmpty ? statsList.first : null;
  }

  // ===========================================================================
  // 2. OPERASI CRUD PELANGGAN
  // ===========================================================================

  /// Membuat pelanggan baru.
  Future<Customer> createCustomer({
    required String name,
    String? phone,
    String? note,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Nama pelanggan tidak boleh kosong.');
    }

    final now = DateTime.now();
    final customerId = generateId();

    final companion = CustomersCompanion.insert(
      id: Value(customerId),
      name: trimmedName,
      phone: Value(phone?.trim().isEmpty == true ? null : phone?.trim()),
      note: Value(note?.trim().isEmpty == true ? null : note?.trim()),
      createdAt: Value(now),
      updatedAt: Value(now),
    );

    await db.into(db.customers).insert(companion);

    return (await (db.select(db.customers)
          ..where((tbl) => tbl.id.equals(customerId)))
        .getSingle());
  }

  /// Memperbarui informasi data pelanggan.
  Future<void> updateCustomer({
    required String id,
    required String name,
    String? phone,
    String? note,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Nama pelanggan tidak boleh kosong.');
    }

    final now = DateTime.now();
    final rowsAffected = await (db.update(db.customers)
          ..where((tbl) => tbl.id.equals(id) & tbl.deletedAt.isNull()))
        .write(
      CustomersCompanion(
        name: Value(trimmedName),
        phone: Value(phone?.trim().isEmpty == true ? null : phone?.trim()),
        note: Value(note?.trim().isEmpty == true ? null : note?.trim()),
        updatedAt: Value(now),
      ),
    );

    if (rowsAffected == 0) {
      throw ArgumentError('Pelanggan dengan ID $id tidak ditemukan.');
    }
  }

  /// Menghapus pelanggan secara soft delete (menetapkan deletedAt).
  Future<void> deleteCustomer(String id) async {
    final now = DateTime.now();
    final rowsAffected = await (db.update(db.customers)
          ..where((tbl) => tbl.id.equals(id) & tbl.deletedAt.isNull()))
        .write(
      CustomersCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
      ),
    );

    if (rowsAffected == 0) {
      throw ArgumentError('Pelanggan dengan ID $id tidak ditemukan.');
    }
  }

  // ===========================================================================
  // 3. KASBON & RIWAYAT TRANSAKSI PELANGGAN
  // ===========================================================================

  /// Mengambil daftar transaksi kasbon pelanggan yang belum lunas (FIFO order: terlama duluan).
  Future<List<TransactionWithDetails>> getCustomerUnpaidTransactions(
    String customerId,
  ) async {
    final txList = await (db.select(db.transactions)
          ..where((tbl) =>
              tbl.customerId.equals(customerId) &
              tbl.deletedAt.isNull() &
              tbl.status.equals(TransactionStatus.voided).not())
          ..orderBy([
            (tbl) => OrderingTerm(
                  expression: tbl.createdAt,
                  mode: OrderingMode.asc,
                ),
          ]))
        .get();

    if (txList.isEmpty) return [];

    final details = await _loadTransactionsDetails(txList);
    return details.where((d) => d.remainingAmount > 0).toList();
  }

  /// Mengambil seluruh riwayat transaksi pelanggan (terbaru duluan).
  Future<List<TransactionWithDetails>> getCustomerTransactions(
    String customerId,
  ) async {
    final txList = await (db.select(db.transactions)
          ..where((tbl) =>
              tbl.customerId.equals(customerId) &
              tbl.deletedAt.isNull())
          ..orderBy([
            (tbl) => OrderingTerm(
                  expression: tbl.createdAt,
                  mode: OrderingMode.desc,
                ),
          ]))
        .get();

    return _loadTransactionsDetails(txList);
  }

  /// Membayar hutang kasbon pelanggan dengan mengalokasikan pembayaran ke transaksi-transaksi
  /// kasbon yang belum lunas secara berurutan dari transaksi tertua (FIFO - First In First Out).
  Future<void> payCustomerDebt({
    required String customerId,
    required int amount,
    required String method,
    String? note,
    DateTime? paidAt,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Nominal pembayaran hutang harus lebih dari 0.');
    }

    await db.transaction(() async {
      final unpaidTransactions =
          await getCustomerUnpaidTransactions(customerId);
      if (unpaidTransactions.isEmpty) return;

      int remainingToPay = amount;
      final now = paidAt ?? DateTime.now();

      for (final tx in unpaidTransactions) {
        final debt = tx.remainingAmount;
        if (debt <= 0) continue;

        final payAmt = min(debt, remainingToPay);
        if (payAmt > 0) {
          final paymentCompanion = PaymentsCompanion.insert(
            id: Value(generateId()),
            transactionId: tx.id,
            method: method,
            amount: payAmt,
            paidAt: now,
            note: Value(note ?? 'Pelunasan Kasbon'),
            createdAt: Value(now),
            updatedAt: Value(now),
          );
          await db.into(db.payments).insert(paymentCompanion);
          remainingToPay -= payAmt;
        }

        if (remainingToPay <= 0) break;
      }
    });
  }

  // ===========================================================================
  // 4. HELPER INTERNAL
  // ===========================================================================

  /// Memuat statistik belanja, kasbon, dan jumlah transaksi secara batch untuk sekumpulan pelanggan.
  Future<List<CustomerWithStats>> _loadCustomerStats(
    List<Customer> customers,
  ) async {
    if (customers.isEmpty) return [];

    final custIds = customers.map((c) => c.id).toList();

    // Query seluruh transaksi aktif dan non-void untuk pelanggan-pelanggan ini
    final txList = await (db.select(db.transactions)
          ..where((tbl) =>
              tbl.customerId.isIn(custIds) &
              tbl.deletedAt.isNull() &
              tbl.status.equals(TransactionStatus.voided).not()))
        .get();

    final txIds = txList.map((t) => t.id).toList();

    // Query pembayaran untuk transaksi-transaksi tersebut
    final payments = txIds.isEmpty
        ? <Payment>[]
        : await (db.select(db.payments)
              ..where((tbl) => tbl.transactionId.isIn(txIds)))
            .get();

    // Akumulasi pembayaran per transaksi
    final txPaidMap = <String, int>{};
    for (final p in payments) {
      txPaidMap[p.transactionId] =
          (txPaidMap[p.transactionId] ?? 0) + p.amount;
    }

    // Akumulasi statistik per pelanggan
    final spentMap = <String, int>{};
    final debtMap = <String, int>{};
    final countMap = <String, int>{};

    for (final tx in txList) {
      final cId = tx.customerId;
      if (cId == null) continue;

      spentMap[cId] = (spentMap[cId] ?? 0) + tx.total;
      countMap[cId] = (countMap[cId] ?? 0) + 1;

      final paid = txPaidMap[tx.id] ?? 0;
      final remaining = max(0, tx.total - paid);
      debtMap[cId] = (debtMap[cId] ?? 0) + remaining;
    }

    return customers.map((c) {
      return CustomerWithStats(
        customer: c,
        totalSpent: spentMap[c.id] ?? 0,
        totalDebt: debtMap[c.id] ?? 0,
        transactionCount: countMap[c.id] ?? 0,
      );
    }).toList();
  }

  /// Memuat items, payments, dan customer secara batch untuk daftar transaksi.
  Future<List<TransactionWithDetails>> _loadTransactionsDetails(
    List<Transaction> txList,
  ) async {
    if (txList.isEmpty) return [];

    final txIds = txList.map((t) => t.id).toList();

    final items = await (db.select(db.transactionItems)
          ..where((tbl) => tbl.transactionId.isIn(txIds)))
        .get();

    final payments = await (db.select(db.payments)
          ..where((tbl) => tbl.transactionId.isIn(txIds)))
        .get();

    final custIds = txList
        .map((t) => t.customerId)
        .whereType<String>()
        .toSet()
        .toList();

    final customers = custIds.isEmpty
        ? <Customer>[]
        : await (db.select(db.customers)..where((tbl) => tbl.id.isIn(custIds)))
            .get();
    final customerMap = {for (final c in customers) c.id: c};

    final itemsMap = <String, List<TransactionItem>>{};
    for (final item in items) {
      itemsMap.putIfAbsent(item.transactionId, () => []).add(item);
    }

    final paymentsMap = <String, List<Payment>>{};
    for (final pay in payments) {
      paymentsMap.putIfAbsent(pay.transactionId, () => []).add(pay);
    }

    return txList.map((tx) {
      return TransactionWithDetails(
        transaction: tx,
        items: itemsMap[tx.id] ?? [],
        payments: paymentsMap[tx.id] ?? [],
        customer: tx.customerId != null ? customerMap[tx.customerId] : null,
      );
    }).toList();
  }
}
