import 'package:drift/drift.dart';
import 'common.dart';

/// Tabel kategori pengeluaran operasional toko (contoh: Listrik, Gaji, Sewa, Plastik).
class ExpenseCategories extends Table with TableWithAudit {
  TextColumn get name => text().withLength(min: 1, max: 100)();
}
