import 'package:drift/drift.dart';
import 'common.dart';
// ignore: unused_import
import 'product_variants.dart';

/// Tabel harga bertingkat / harga grosir per varian berdasarkan jumlah minimum beli.
@TableIndex(name: 'idx_price_tiers_variant_id', columns: {#variantId})
class PriceTiers extends Table with TableWithAudit {
  TextColumn get variantId =>
      text().customConstraint('NOT NULL REFERENCES product_variants(id)')();
  IntColumn get minQty =>
      integer()(); // min_qty dalam satuan seperseribu (1000 = 1 pcs)
  IntColumn get price => integer()(); // harga per unit dalam integer rupiah
}
