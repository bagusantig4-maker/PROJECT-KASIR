import 'package:drift/drift.dart';
import 'common.dart';

/// Tabel pelanggan toko/warung (untuk riwayat belanja dan kasbon).
class Customers extends Table with TableWithAudit {
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get phone => text().nullable()();
  TextColumn get note => text().nullable()();
}
