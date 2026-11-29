import 'package:drift/drift.dart';
// ignore: unused_import
import 'categories.dart';
import 'common.dart';

/// Tabel produk umum yang memiliki satu atau lebih varian.
@TableIndex(name: 'idx_products_category_id', columns: {#categoryId})
class Products extends Table with TableWithAudit {
  TextColumn get categoryId =>
      text().nullable().customConstraint('REFERENCES categories(id)')();
  TextColumn get name => text().withLength(min: 1, max: 150)();
  TextColumn get unit => text().withDefault(const Constant('pcs'))();
  TextColumn get photoPath => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}
