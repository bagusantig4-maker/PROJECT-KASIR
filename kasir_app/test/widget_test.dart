import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku/app.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';

void main() {
  testWidgets('app terbuka', (tester) async {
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
    expect(find.text('Kasir'), findsAtLeast(1));

    // Unmount widget tree to dispose stream providers cleanly
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
