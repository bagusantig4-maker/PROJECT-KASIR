import 'package:drift/drift.dart';
import 'package:kasirku/core/ids.dart';

/// Mixin untuk kolom standar seluruh tabel Kasirku (kecuali Settings):
/// - `id`: UUIDv7 string (primary key)
/// - `createdAt`: Waktu dibuat
/// - `updatedAt`: Waktu diupdate
/// - `deletedAt`: Waktu dihapus (soft delete)
mixin TableWithAudit on Table {
  TextColumn get id => text().clientDefault(() => generateId())();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
