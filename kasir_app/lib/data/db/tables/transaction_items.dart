import 'package:drift/drift.dart';
import 'common.dart';
// ignore: unused_import
import 'product_variants.dart';
// ignore: unused_import
import 'transactions.dart';

/// Tabel baris item pada setiap transaksi.
/// Menyimpan snapshot data produk (nama, satuan, harga jual, harga modal)
/// agar perubahan produk di masa depan tidak merusak laporan transaksi masa lalu.
@TableIndex(name: 'idx_transaction_items_transaction_id', columns: {#transactionId})
@TableIndex(name: 'idx_transaction_items_variant_id', columns: {#variantId})
class TransactionItems extends Table with TableWithAudit {
  TextColumn get transactionId =>
      text().customConstraint('NOT NULL REFERENCES transactions(id)')();
  TextColumn get variantId =>
      text().customConstraint('NOT NULL REFERENCES product_variants(id)')();
  TextColumn get nameSnapshot => text()();
  TextColumn get unitSnapshot => text()();
  IntColumn get qty => integer()(); // seperseribu (1000 = 1 pcs/unit)
  IntColumn get unitPrice => integer()(); // harga jual per unit (integer rupiah)
  IntColumn get costPrice => integer()(); // harga modal per unit (integer rupiah)
  IntColumn get discount =>
      integer().withDefault(const Constant(0))(); // diskon baris item (integer rupiah)
  IntColumn get lineTotal => integer()(); // total baris item (integer rupiah)
}
