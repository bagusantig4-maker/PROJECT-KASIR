import 'package:drift/drift.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/features/pos/cart_provider.dart';

/// Parameter baris item untuk proses checkout.
class CheckoutItem {
  final String? id;
  final String variantId;
  final String nameSnapshot;
  final String unitSnapshot;
  final int qty; // dalam satuan seperseribu (1000 = 1 unit)
  final int unitPrice; // harga satuan rupiah yang disepakati
  final int costPrice; // harga modal satuan rupiah
  final int discount; // diskon baris item rupiah
  final int lineTotal; // total rupiah baris item
  final bool trackStock; // apakah varian ini melacak mutasi stok

  const CheckoutItem({
    this.id,
    required this.variantId,
    required this.nameSnapshot,
    required this.unitSnapshot,
    required this.qty,
    required this.unitPrice,
    this.costPrice = 0,
    this.discount = 0,
    required this.lineTotal,
    this.trackStock = true,
  });
}

/// Parameter pembayaran untuk proses checkout atau pelunasan kasbon.
class CheckoutPayment {
  final String? id;
  final String method; // 'cash' | 'qris' | 'transfer' | 'ewallet'
  final int amount; // nominal pembayaran rupiah
  final DateTime? paidAt;
  final String? note;

  const CheckoutPayment({
    this.id,
    required this.method,
    required this.amount,
    this.paidAt,
    this.note,
  });
}

/// Entitas lengkap transaksi penjualan beserta daftar item, pembayaran, dan informasi pelanggan.
class TransactionWithDetails {
  final Transaction transaction;
  final List<TransactionItem> items;
  final List<Payment> payments;
  final Customer? customer;

  const TransactionWithDetails({
    required this.transaction,
    required this.items,
    required this.payments,
    this.customer,
  });

  /// ID unik transaksi (UUIDv7)
  String get id => transaction.id;

  /// Nomor transaksi (contoh: KSR-20261117-0001)
  String get number => transaction.number;

  /// Status transaksi ('completed', 'draft', 'void')
  String get status => transaction.status;

  /// ID pelanggan (opsional)
  String? get customerId => transaction.customerId;

  /// Subtotal seluruh baris item (rupiah)
  int get subtotal => transaction.subtotal;

  /// Total potongan diskon (rupiah)
  int get discountTotal => transaction.discountTotal;

  /// Total pajak (rupiah)
  int get taxTotal => transaction.taxTotal;

  /// Total tagihan akhir transaksi (rupiah)
  int get total => transaction.total;

  /// Catatan transaksi
  String? get note => transaction.note;

  /// Waktu pembatalan / void (jika ada)
  DateTime? get voidedAt => transaction.voidedAt;

  /// Alasan pembatalan / void (jika ada)
  String? get voidReason => transaction.voidReason;

  /// Waktu transaksi dibuat
  DateTime get createdAt => transaction.createdAt;

  /// Waktu transaksi diperbarui
  DateTime get updatedAt => transaction.updatedAt;

  /// Total nominal yang sudah dibayarkan
  int get totalPaid => payments.fold(0, (sum, p) => sum + p.amount);

  /// Sisa kasbon / kekurangan pembayaran (total - totalPaid)
  int get remainingAmount => total - totalPaid;

  /// Menandakan apakah transaksi sudah lunas
  bool get isPaidInFull => totalPaid >= total;

  /// Menandakan apakah transaksi telah dibatalkan (void)
  bool get isVoided => transaction.status == TransactionStatus.voided;
  bool get isVoid => isVoided;

  /// Sisa kasbon / kekurangan pembayaran (total - totalPaid)
  int get remainingDebt => remainingAmount > 0 ? remainingAmount : 0;

  /// Kembalian uang pembayaran jika bayar lebih dari total (totalPaid - total)
  int get changeAmount => totalPaid > total ? totalPaid - total : 0;

  /// Menandakan status transaksi masih berupa draft
  bool get isDraft => transaction.status == TransactionStatus.draft;

  /// Menandakan transaksi sudah selesai diproses
  bool get isCompleted => transaction.status == TransactionStatus.completed;
}

/// Lapisan Repository & DAO untuk Transaksi Penjualan, Checkout Atomik, dan Riwayat Kasirku.
class TransactionRepository {
  final AppDatabase db;

  TransactionRepository(this.db);

  // ===========================================================================
  // 1. GENERATE NOMOR TRANSAKSI
  // ===========================================================================

  /// Menghasilkan nomor urut transaksi harian dengan format `KSR-YYYYMMDD-0001`.
  /// Reset nomor urut setiap hari berdasarkan jumlah transaksi pada hari yang sama.
  Future<String> generateTransactionNumber([DateTime? forDate]) async {
    final date = forDate ?? DateTime.now();
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final prefix = 'KSR-$y$m$d-';

    final query = db.select(db.transactions)
      ..where((tbl) => tbl.number.like('$prefix%'));
    final results = await query.get();

    int maxSeq = results.length;
    for (final row in results) {
      final parts = row.number.split('-');
      if (parts.length == 3) {
        final seq = int.tryParse(parts[2]);
        if (seq != null && seq > maxSeq) {
          maxSeq = seq;
        }
      }
    }

    final nextNumber = (maxSeq + 1).toString().padLeft(4, '0');
    return '$prefix$nextNumber';
  }

  // ===========================================================================
  // 2. PROSES CHECKOUT ATOMIK
  // ===========================================================================

  /// Menjalankan proses checkout secara atomik dalam satu `db.transaction`:
  /// 1. Insert ke tabel `Transactions`
  /// 2. Insert seluruh `TransactionItems` snapshot
  /// 3. Insert baris `Payments` (split payment didukung)
  /// 4. Insert `StockMutations` bertipe 'sale' sejumlah `-qty` jika `trackStock == true`
  /// 5. Mengembalikan entitas `TransactionWithDetails` lengkap.
  ///
  /// Jika terjadi kegagalan pada langkah manapun, seluruh data di-rollback otomatis.
  Future<TransactionWithDetails> checkout({
    String? id,
    String? number,
    String status = TransactionStatus.completed,
    String? customerId,
    required int subtotal,
    int discountTotal = 0,
    int taxTotal = 0,
    required int total,
    String? note,
    required List<CheckoutItem> items,
    List<CheckoutPayment> payments = const [],
    DateTime? createdAt,
  }) async {
    return await db.transaction(() async {
      final now = createdAt ?? DateTime.now();
      final txId = id ?? generateId();
      final txNumber = number ?? await generateTransactionNumber(now);

      // 1. Insert Transactions
      final txCompanion = TransactionsCompanion.insert(
        id: Value(txId),
        number: txNumber,
        status: status,
        customerId: Value(customerId),
        subtotal: subtotal,
        discountTotal: Value(discountTotal),
        taxTotal: Value(taxTotal),
        total: total,
        note: Value(note),
        createdAt: Value(now),
        updatedAt: Value(now),
      );
      await db.into(db.transactions).insert(txCompanion);

      // 2. Insert TransactionItems
      for (final item in items) {
        final itemId = item.id ?? generateId();
        final itemCompanion = TransactionItemsCompanion.insert(
          id: Value(itemId),
          transactionId: txId,
          variantId: item.variantId,
          nameSnapshot: item.nameSnapshot,
          unitSnapshot: item.unitSnapshot,
          qty: item.qty,
          unitPrice: item.unitPrice,
          costPrice: item.costPrice,
          discount: Value(item.discount),
          lineTotal: item.lineTotal,
          createdAt: Value(now),
          updatedAt: Value(now),
        );
        await db.into(db.transactionItems).insert(itemCompanion);
      }

      // 3. Insert Payments
      for (final payment in payments) {
        final paymentId = payment.id ?? generateId();
        final payCompanion = PaymentsCompanion.insert(
          id: Value(paymentId),
          transactionId: txId,
          method: payment.method,
          amount: payment.amount,
          paidAt: payment.paidAt ?? now,
          note: Value(payment.note),
          createdAt: Value(now),
          updatedAt: Value(now),
        );
        await db.into(db.payments).insert(payCompanion);
      }

      // 4. Mutasi Stok (dipotong hanya jika transaksi completed dan varian trackStock)
      if (status == TransactionStatus.completed) {
        for (final item in items) {
          if (item.trackStock) {
            final mutationId = generateId();
            final mutationCompanion = StockMutationsCompanion.insert(
              id: Value(mutationId),
              variantId: item.variantId,
              qty: -item.qty.abs(), // Negatif seperseribu untuk penjualan
              type: StockMutationType.sale,
              refId: Value(txId),
              note: Value('Penjualan #$txNumber'),
              createdAt: Value(now),
              updatedAt: Value(now),
            );
            await db.into(db.stockMutations).insert(mutationCompanion);
          }
        }
      }

      // 5. Muat dan kembalikan entitas transaksi lengkap
      final tx = await (db.select(db.transactions)
            ..where((tbl) => tbl.id.equals(txId)))
          .getSingle();

      final itemsList = await (db.select(db.transactionItems)
            ..where((tbl) => tbl.transactionId.equals(txId)))
          .get();

      final paymentsList = await (db.select(db.payments)
            ..where((tbl) => tbl.transactionId.equals(txId)))
          .get();

      Customer? customer;
      if (customerId != null) {
        customer = await (db.select(db.customers)
              ..where((tbl) => tbl.id.equals(customerId)))
            .getSingleOrNull();
      }

      return TransactionWithDetails(
        transaction: tx,
        items: itemsList,
        payments: paymentsList,
        customer: customer,
      );
    });
  }

  /// Menjalankan checkout langsung dari state keranjang [CartState].
  Future<TransactionWithDetails> checkoutFromCart({
    required CartState cart,
    required List<CheckoutPayment> payments,
    String? id,
    String? number,
    String status = TransactionStatus.completed,
    String? note,
    DateTime? createdAt,
  }) {
    return checkout(
      id: id,
      number: number,
      status: status,
      customerId: cart.customerId,
      subtotal: cart.subtotal,
      discountTotal: cart.discountTotal,
      taxTotal: cart.taxTotal,
      total: cart.total,
      note: note ?? cart.note,
      items: cart.toCheckoutItems(),
      payments: payments,
      createdAt: createdAt,
    );
  }

  // ===========================================================================
  // 3. PENGAMBILAN & PENGAMATAN TRANSAKSI (READ & WATCH)
  // ===========================================================================

  /// Mengambil transaksi lengkap berdasarkan ID transaksi.
  Future<TransactionWithDetails?> getTransactionById(String id) async {
    final tx = await (db.select(db.transactions)
          ..where((tbl) => tbl.id.equals(id) & tbl.deletedAt.isNull()))
        .getSingleOrNull();
    if (tx == null) return null;

    final items = await (db.select(db.transactionItems)
          ..where((tbl) => tbl.transactionId.equals(id)))
        .get();

    final payments = await (db.select(db.payments)
          ..where((tbl) => tbl.transactionId.equals(id)))
        .get();

    Customer? customer;
    if (tx.customerId != null) {
      customer = await (db.select(db.customers)
            ..where((tbl) => tbl.id.equals(tx.customerId!)))
          .getSingleOrNull();
    }

    return TransactionWithDetails(
      transaction: tx,
      items: items,
      payments: payments,
      customer: customer,
    );
  }

  /// Mengambil transaksi lengkap berdasarkan nomor transaksi unik.
  Future<TransactionWithDetails?> getTransactionByNumber(String number) async {
    final tx = await (db.select(db.transactions)
          ..where((tbl) => tbl.number.equals(number) & tbl.deletedAt.isNull()))
        .getSingleOrNull();
    if (tx == null) return null;

    return getTransactionById(tx.id);
  }

  /// Mengamati daftar riwayat transaksi secara reaktif (Stream) dengan filter opsional.
  Stream<List<TransactionWithDetails>> watchTransactions({
    String? status,
    String? customerId,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final query = db.select(db.transactions)
      ..where((tbl) {
        Expression<bool> predicate = tbl.deletedAt.isNull();
        if (status != null) {
          predicate = predicate & tbl.status.equals(status);
        }
        if (customerId != null) {
          predicate = predicate & tbl.customerId.equals(customerId);
        }
        if (startDate != null) {
          predicate = predicate & tbl.createdAt.isBiggerOrEqualValue(startDate);
        }
        if (endDate != null) {
          predicate = predicate & tbl.createdAt.isSmallerOrEqualValue(endDate);
        }
        return predicate;
      })
      ..orderBy([
        (tbl) => OrderingTerm(expression: tbl.createdAt, mode: OrderingMode.desc),
      ]);

    return query.watch().asyncMap((txList) => _batchLoadDetails(txList));
  }

  /// Mengambil daftar riwayat transaksi sekali baca (Future) dengan filter opsional.
  Future<List<TransactionWithDetails>> getTransactions({
    String? status,
    String? customerId,
    DateTime? startDate,
    DateTime? endDate,
    int? limit,
    int? offset,
  }) async {
    final query = db.select(db.transactions)
      ..where((tbl) {
        Expression<bool> predicate = tbl.deletedAt.isNull();
        if (status != null) {
          predicate = predicate & tbl.status.equals(status);
        }
        if (customerId != null) {
          predicate = predicate & tbl.customerId.equals(customerId);
        }
        if (startDate != null) {
          predicate = predicate & tbl.createdAt.isBiggerOrEqualValue(startDate);
        }
        if (endDate != null) {
          predicate = predicate & tbl.createdAt.isSmallerOrEqualValue(endDate);
        }
        return predicate;
      })
      ..orderBy([
        (tbl) => OrderingTerm(expression: tbl.createdAt, mode: OrderingMode.desc),
      ]);

    if (limit != null) {
      query.limit(limit, offset: offset);
    }

    final txList = await query.get();
    return _batchLoadDetails(txList);
  }

  // ===========================================================================
  // 4. PEMBATALAN (VOID) & PEMBAYARAN TAMBAHAN (KASBON SETTLEMENT)
  // ===========================================================================

  /// Membatalkan (void) transaksi secara penuh dalam satu `db.transaction`:
  /// - Status transaksi diubah menjadi 'void', dicatat waktu dan alasannya.
  /// - Jika sebelumnya berstatus 'completed', mutasi stok dikembalikan (+qty) dengan tipe 'void'.
  Future<void> voidTransaction({
    required String transactionId,
    required String reason,
    DateTime? voidedAt,
  }) async {
    await db.transaction(() async {
      final now = voidedAt ?? DateTime.now();

      final tx = await (db.select(db.transactions)
            ..where((tbl) => tbl.id.equals(transactionId)))
          .getSingleOrNull();

      if (tx == null) {
        throw ArgumentError('Transaksi dengan ID $transactionId tidak ditemukan.');
      }
      if (tx.status == TransactionStatus.voided) {
        throw StateError('Transaksi #${tx.number} sudah dibatalkan sebelumnya.');
      }

      // Update transaksi menjadi void
      await (db.update(db.transactions)..where((tbl) => tbl.id.equals(transactionId))).write(
        TransactionsCompanion(
          status: const Value(TransactionStatus.voided),
          voidedAt: Value(now),
          voidReason: Value(reason.trim()),
          updatedAt: Value(now),
        ),
      );

      // Jika sebelumnya berstatus completed, pulihkan stok varian
      if (tx.status == TransactionStatus.completed) {
        final items = await (db.select(db.transactionItems)
              ..where((tbl) => tbl.transactionId.equals(transactionId)))
            .get();

        for (final item in items) {
          final variant = await (db.select(db.productVariants)
                ..where((tbl) => tbl.id.equals(item.variantId)))
              .getSingleOrNull();

          if (variant != null && variant.trackStock) {
            final mutId = generateId();
            await db.into(db.stockMutations).insert(
              StockMutationsCompanion.insert(
                id: Value(mutId),
                variantId: item.variantId,
                qty: item.qty.abs(), // Positif untuk mengembalikan stok yang terjual
                type: StockMutationType.voidSale,
                refId: Value(transactionId),
                note: Value('Void #${tx.number}: ${reason.trim()}'),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
          }
        }
      }
    });
  }

  /// Menambahkan pembayaran baru ke transaksi yang ada (misalnya pelunasan kasbon / hutang).
  Future<Payment> addPayment({
    String? id,
    required String transactionId,
    required String method,
    required int amount,
    String? note,
    DateTime? paidAt,
  }) async {
    final now = DateTime.now();
    final paymentId = id ?? generateId();

    final companion = PaymentsCompanion.insert(
      id: Value(paymentId),
      transactionId: transactionId,
      method: method,
      amount: amount,
      paidAt: paidAt ?? now,
      note: Value(note),
      createdAt: Value(now),
      updatedAt: Value(now),
    );

    await db.into(db.payments).insert(companion);

    return (await (db.select(db.payments)..where((tbl) => tbl.id.equals(paymentId))).getSingle());
  }

  // ===========================================================================
  // 5. HELPER INTERNAL
  // ===========================================================================

  /// Memuat items, payments, dan customer secara batch untuk mencegah N+1 query.
  Future<List<TransactionWithDetails>> _batchLoadDetails(List<Transaction> txList) async {
    if (txList.isEmpty) return [];

    final txIds = txList.map((t) => t.id).toList();

    final items = await (db.select(db.transactionItems)
          ..where((tbl) => tbl.transactionId.isIn(txIds)))
        .get();

    final payments = await (db.select(db.payments)
          ..where((tbl) => tbl.transactionId.isIn(txIds)))
        .get();

    final custIds = txList.map((t) => t.customerId).whereType<String>().toSet().toList();
    final customers = custIds.isEmpty
        ? <Customer>[]
        : await (db.select(db.customers)..where((tbl) => tbl.id.isIn(custIds))).get();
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
