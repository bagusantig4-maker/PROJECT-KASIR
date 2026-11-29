import 'package:drift/drift.dart';
import 'common.dart';
// ignore: unused_import
import 'product_variants.dart';

/// Tipe mutasi stok di aplikasi Kasirku.
abstract class StockMutationType {
  static const String initial = 'initial';
  static const String sale = 'sale';
  static const String restock = 'restock';
  static const String opname = 'opname';
  static const String damage = 'damage';
  static const String voidSale = 'void';
}

/// Tabel log mutasi stok berbasis event sourcing.
/// Stok varian dihitung dari SUM(qty).
@TableIndex(name: 'idx_stock_mutations_variant_id', columns: {#variantId})
class StockMutations extends Table with TableWithAudit {
  TextColumn get variantId =>
      text().customConstraint('NOT NULL REFERENCES product_variants(id)')();
  IntColumn get qty => integer()(); // bisa positif/negatif dalam satuan seperseribu
  TextColumn get type => text()(); // 'sale', 'restock', 'opname', 'damage', 'void', 'initial'
  TextColumn get refId => text().nullable()();
  TextColumn get note => text().nullable()();
}
