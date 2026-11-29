import 'package:drift/drift.dart';
import 'common.dart';
// ignore: unused_import
import 'expense_categories.dart';

/// Tabel pengeluaran biaya toko/warung.
@TableIndex(name: 'idx_expenses_date', columns: {#date})
@TableIndex(name: 'idx_expenses_category_id', columns: {#categoryId})
class Expenses extends Table with TableWithAudit {
  TextColumn get categoryId =>
      text().nullable().customConstraint('REFERENCES expense_categories(id)')();
  IntColumn get amount => integer()(); // integer rupiah
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().nullable()();
}
