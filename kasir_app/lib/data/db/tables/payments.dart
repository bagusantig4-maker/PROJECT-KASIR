import 'package:drift/drift.dart';
import 'common.dart';
// ignore: unused_import
import 'transactions.dart';

/// Metode pembayaran yang didukung.
abstract class PaymentMethod {
  static const String cash = 'cash';
  static const String qris = 'qris';
  static const String transfer = 'transfer';
  static const String ewallet = 'ewallet';
}

/// Tabel pembayaran transaksi.
/// Satu transaksi dapat memiliki lebih dari satu baris pembayaran (split payment atau cicilan kasbon).
@TableIndex(name: 'idx_payments_transaction_id', columns: {#transactionId})
class Payments extends Table with TableWithAudit {
  TextColumn get transactionId =>
      text().customConstraint('NOT NULL REFERENCES transactions(id)')();
  TextColumn get method => text()(); // 'cash', 'qris', 'transfer', 'ewallet'
  IntColumn get amount => integer()(); // integer rupiah
  DateTimeColumn get paidAt => dateTime()();
  TextColumn get note => text().nullable()();
}
