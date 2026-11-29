import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/expenses/expenses_screen.dart';

void main() {
  late AppDatabase db;
  late ExpenseRepository expenseRepo;

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    expenseRepo = ExpenseRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Fase 6.1 - Pengeluaran Toko Test Suite', () {
    test('1. CRUD Kategori Pengeluaran', () async {
      // 1.1 Buat kategori
      final cat = await expenseRepo.createCategory('Listrik & Air');
      expect(cat.name, equals('Listrik & Air'));

      var list = await expenseRepo.getCategories();
      expect(list.length, equals(1));

      // 1.2 Update kategori
      await expenseRepo.updateCategory(cat.id, 'Listrik & Token PLN');
      list = await expenseRepo.getCategories();
      expect(list.first.name, equals('Listrik & Token PLN'));

      // 1.3 Soft delete kategori
      await expenseRepo.deleteCategory(cat.id);
      list = await expenseRepo.getCategories();
      expect(list.isEmpty, isTrue);
    });

    test('2. CRUD Pengeluaran Operasional Toko', () async {
      final catSewa = await expenseRepo.createCategory('Sewa Tempat');
      final now = DateTime.now();

      // 2.1 Tambah pengeluaran
      final exp = await expenseRepo.createExpense(
        amount: 250000,
        date: now,
        categoryId: catSewa.id,
        note: 'Sewa lapak bulan November',
      );

      expect(exp.amount, equals(250000));
      expect(exp.note, equals('Sewa lapak bulan November'));

      var expenses = await expenseRepo.getExpenses();
      expect(expenses.length, equals(1));
      expect(expenses.first.categoryName, equals('Sewa Tempat'));

      // 2.2 Update pengeluaran
      await expenseRepo.updateExpense(
        exp.id,
        amount: 300000,
        note: 'Sewa lapak + uang kebersihan',
      );

      expenses = await expenseRepo.getExpenses();
      expect(expenses.first.amount, equals(300000));
      expect(expenses.first.note, equals('Sewa lapak + uang kebersihan'));

      // 2.3 Total pengeluaran dalam rentang
      final total = await expenseRepo.getTotalExpenses(
        startDate: now.subtract(const Duration(days: 1)),
        endDate: now.add(const Duration(days: 1)),
      );
      expect(total, equals(300000));

      // 2.4 Soft delete pengeluaran
      await expenseRepo.deleteExpense(exp.id);
      expenses = await expenseRepo.getExpenses();
      expect(expenses.isEmpty, isTrue);
    });

    testWidgets('3. ExpensesScreen menampilkan UI, ringkasan total, dan formulir catat biaya',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      // Seed 1 pengeluaran
      final cat = await expenseRepo.createCategory('Operasional');
      await expenseRepo.createExpense(
        amount: 50000,
        date: DateTime.now(),
        categoryId: cat.id,
        note: 'Beli kresek & lakban',
      );

      final container = ProviderContainer(
        overrides: [
          dbProvider.overrideWithValue(db),
          expenseRepositoryProvider.overrideWithValue(expenseRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: ExpensesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verifikasi layar dan banner total
      expect(find.text('Pengeluaran Toko'), findsOneWidget);
      expect(find.text('Beli kresek & lakban'), findsOneWidget);
      expect(find.text('Operasional'), findsOneWidget);
      expect(find.text('Catat Biaya'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });
}
