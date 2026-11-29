import 'package:drift/drift.dart';
import 'common.dart';
// ignore: unused_import
import 'customers.dart';

/// Status transaksi Kasirku.
abstract class TransactionStatus {
  static const String draft = 'draft';
  static const String completed = 'completed';
  static const String voided = 'void';
}

/// Tabel transaksi penjualan toko.
@TableIndex(name: 'idx_transactions_created_at', columns: {#createdAt})
@TableIndex(name: 'idx_transactions_status', columns: {#status})
@TableIndex(name: 'idx_transactions_customer_id', columns: {#customerId})
class Transactions extends Table with TableWithAudit {
  TextColumn get number => text().unique()(); // contoh: KSR-YYYYMMDD-0001
  TextColumn get status => text()(); // 'draft', 'completed', 'void'
  TextColumn get customerId =>
      text().nullable().customConstraint('REFERENCES customers(id)')();
  IntColumn get subtotal => integer()(); // integer rupiah
  IntColumn get discountTotal =>
      integer().withDefault(const Constant(0))(); // integer rupiah
  IntColumn get taxTotal =>
      integer().withDefault(const Constant(0))(); // integer rupiah
  IntColumn get total => integer()(); // integer rupiah
  TextColumn get note => text().nullable()();
  DateTimeColumn get voidedAt => dateTime().nullable()();
  TextColumn get voidReason => text().nullable()();
}
