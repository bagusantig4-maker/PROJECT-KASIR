import 'package:drift/drift.dart';
import 'common.dart';
// ignore: unused_import
import 'products.dart';

/// Tabel varian produk (ukuran, rasa, kemasan, dll.) yang memiliki harga dan barcode sendiri.
@TableIndex(name: 'idx_product_variants_barcode', columns: {#barcode})
@TableIndex(name: 'idx_product_variants_product_id', columns: {#productId})
class ProductVariants extends Table with TableWithAudit {
  TextColumn get productId =>
      text().customConstraint('NOT NULL REFERENCES products(id)')();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get sku => text().nullable()();
  TextColumn get barcode => text().nullable()();
  IntColumn get price => integer()(); // harga jual dalam integer rupiah
  IntColumn get costPrice =>
      integer().withDefault(const Constant(0))(); // harga modal dalam integer rupiah
  BoolColumn get trackStock => boolean().withDefault(const Constant(true))();
  IntColumn get lowStockThreshold => integer().nullable()(); // ambang stok menipis (seperseribu)
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}
