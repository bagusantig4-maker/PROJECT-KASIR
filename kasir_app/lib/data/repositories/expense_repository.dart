import 'package:drift/drift.dart';
import 'package:kasirku/data/db/database.dart';

/// Data class yang menggabungkan entitas pengeluaran dengan kategori terkait.
class ExpenseWithCategory {
  final Expense expense;
  final ExpenseCategory? category;

  const ExpenseWithCategory({
    required this.expense,
    this.category,
  });

  String get id => expense.id;
  int get amount => expense.amount;
  DateTime get date => expense.date;
  String? get note => expense.note;
  String? get categoryId => expense.categoryId;
  String get categoryName => category?.name ?? 'Tanpa Kategori';
}

/// Repository untuk mencatat dan mengelola pengeluaran operasional toko.
class ExpenseRepository {
  final AppDatabase _db;

  ExpenseRepository(this._db);

  // ===========================================================================
  // 1. KATEGORI PENGELUARAN (CRUD)
  // ===========================================================================

  Future<ExpenseCategory> createCategory(String name) async {
    final now = DateTime.now();
    final row = ExpenseCategoriesCompanion.insert(
      id: Value(generateId()),
      name: name.trim(),
      createdAt: Value(now),
      updatedAt: Value(now),
    );
    return _db.into(_db.expenseCategories).insertReturning(row);
  }

  Future<void> updateCategory(String id, String name) async {
    await (_db.update(_db.expenseCategories)..where((t) => t.id.equals(id)))
        .write(
      ExpenseCategoriesCompanion(
        name: Value(name.trim()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteCategory(String id) async {
    await (_db.update(_db.expenseCategories)..where((t) => t.id.equals(id)))
        .write(
      ExpenseCategoriesCompanion(
        deletedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<List<ExpenseCategory>> getCategories() async {
    return (_db.select(_db.expenseCategories)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Stream<List<ExpenseCategory>> watchCategories() {
    return (_db.select(_db.expenseCategories)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  // ===========================================================================
  // 2. TRANSAKSI PENGELUARAN (CRUD)
  // ===========================================================================

  Future<Expense> createExpense({
    required int amount,
    required DateTime date,
    String? categoryId,
    String? note,
  }) async {
    final now = DateTime.now();
    final row = ExpensesCompanion.insert(
      id: Value(generateId()),
      amount: amount,
      date: date,
      categoryId: Value(categoryId),
      note: Value(note?.trim()),
      createdAt: Value(now),
      updatedAt: Value(now),
    );
    return _db.into(_db.expenses).insertReturning(row);
  }

  Future<void> updateExpense(
    String id, {
    int? amount,
    DateTime? date,
    String? categoryId,
    String? note,
  }) async {
    await (_db.update(_db.expenses)..where((t) => t.id.equals(id))).write(
      ExpensesCompanion(
        amount: amount != null ? Value(amount) : const Value.absent(),
        date: date != null ? Value(date) : const Value.absent(),
        categoryId: categoryId != null ? Value(categoryId) : const Value.absent(),
        note: note != null ? Value(note.trim()) : const Value.absent(),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> deleteExpense(String id) async {
    await (_db.update(_db.expenses)..where((t) => t.id.equals(id))).write(
      ExpensesCompanion(
        deletedAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<List<ExpenseWithCategory>> getExpenses({
    DateTime? startDate,
    DateTime? endDate,
    String? categoryId,
  }) async {
    final query = _db.select(_db.expenses).join([
      leftOuterJoin(
        _db.expenseCategories,
        _db.expenseCategories.id.equalsExp(_db.expenses.categoryId),
      ),
    ])
      ..where(_db.expenses.deletedAt.isNull());

    if (startDate != null) {
      query.where(_db.expenses.date.isBiggerOrEqualValue(startDate));
    }
    if (endDate != null) {
      query.where(_db.expenses.date.isSmallerOrEqualValue(endDate));
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      query.where(_db.expenses.categoryId.equals(categoryId));
    }

    query.orderBy([OrderingTerm.desc(_db.expenses.date)]);

    final rows = await query.get();
    return rows.map((row) {
      return ExpenseWithCategory(
        expense: row.readTable(_db.expenses),
        category: row.readTableOrNull(_db.expenseCategories),
      );
    }).toList();
  }

  Stream<List<ExpenseWithCategory>> watchExpenses({
    DateTime? startDate,
    DateTime? endDate,
    String? categoryId,
  }) {
    final query = _db.select(_db.expenses).join([
      leftOuterJoin(
        _db.expenseCategories,
        _db.expenseCategories.id.equalsExp(_db.expenses.categoryId),
      ),
    ])
      ..where(_db.expenses.deletedAt.isNull());

    if (startDate != null) {
      query.where(_db.expenses.date.isBiggerOrEqualValue(startDate));
    }
    if (endDate != null) {
      query.where(_db.expenses.date.isSmallerOrEqualValue(endDate));
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      query.where(_db.expenses.categoryId.equals(categoryId));
    }

    query.orderBy([OrderingTerm.desc(_db.expenses.date)]);

    return query.watch().map((rows) {
      return rows.map((row) {
        return ExpenseWithCategory(
          expense: row.readTable(_db.expenses),
          category: row.readTableOrNull(_db.expenseCategories),
        );
      }).toList();
    });
  }

  /// Menghitung total pengeluaran dalam rentang waktu tertentu.
  Future<int> getTotalExpenses({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final expenses = await getExpenses(
      startDate: startDate,
      endDate: endDate,
    );
    return expenses.fold<int>(0, (sum, e) => sum + e.amount);
  }
}
