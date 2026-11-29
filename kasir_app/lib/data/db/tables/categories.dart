import 'package:drift/drift.dart';
import 'common.dart';

/// Tabel kategori produk (contoh: Makanan, Minuman, Sembako).
class Categories extends Table with TableWithAudit {
  TextColumn get name => text().withLength(min: 1, max: 100)();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  TextColumn get color => text().nullable()();
}
