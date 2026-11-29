import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku/app.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/more/more_screen.dart';
import 'package:kasirku/features/pos/pos_screen.dart';
import 'package:kasirku/features/products/products_screen.dart';
import 'package:kasirku/features/reports/reports_screen.dart';
import 'package:kasirku/features/transactions/transactions_screen.dart';

void main() {
  testWidgets('Navigation Shell switches between 5 tabs correctly',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() => db.close());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dbProvider.overrideWithValue(db),
        ],
        child: const KasirkuApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Verify initial route is PosScreen
    expect(find.byType(PosScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);

    // Tap Produk tab
    await tester.tap(find.text('Produk'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductsScreen), findsOneWidget);

    // Tap Transaksi tab
    await tester.tap(find.text('Transaksi'));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionsScreen), findsOneWidget);

    // Tap Laporan tab
    await tester.tap(find.text('Laporan'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportsScreen), findsOneWidget);

    // Tap Lainnya tab
    await tester.tap(find.text('Lainnya'));
    await tester.pumpAndSettle();
    expect(find.byType(MoreScreen), findsOneWidget);

    // Tap Kasir tab to return
    await tester.tap(find.text('Kasir'));
    await tester.pumpAndSettle();
    expect(find.byType(PosScreen), findsOneWidget);

    // Unmount widget tree to dispose stream providers before db.close()
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
