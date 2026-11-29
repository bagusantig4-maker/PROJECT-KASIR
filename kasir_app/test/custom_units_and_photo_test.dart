import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/pos/draft_manager.dart';
import 'package:kasirku/features/products/product_form_screen.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('Custom Units & Photo Feature Test Suite', () {
    late AppDatabase db;
    late SettingsRepository settingsRepo;
    late ProductRepository productRepo;
    late TransactionRepository txRepo;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      settingsRepo = SettingsRepository(db);
      productRepo = ProductRepository(db);
      txRepo = TransactionRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('1. SettingsRepository menambah & menghapus satuan kustom (tidak hardcode)', () async {
      // Satuan awal (default)
      final initialUnits = await settingsRepo.getAllAvailableUnits();
      expect(initialUnits.contains('pcs'), isTrue);
      expect(initialUnits.contains('kg'), isTrue);
      expect(initialUnits.contains('cup'), isFalse);

      // Tambah satuan kustom 'cup' dan 'roll'
      await settingsRepo.addCustomUnit('cup');
      await settingsRepo.addCustomUnit('roll');

      final customUnits = await settingsRepo.getCustomUnits();
      expect(customUnits, containsAll(['cup', 'roll']));

      final allUnits = await settingsRepo.getAllAvailableUnits();
      expect(allUnits, containsAll(['pcs', 'cup', 'roll']));

      // Hapus satuan kustom 'roll'
      await settingsRepo.deleteCustomUnit('roll');
      final updatedCustom = await settingsRepo.getCustomUnits();
      expect(updatedCustom.contains('roll'), isFalse);
      expect(updatedCustom.contains('cup'), isTrue);
    });

    test('2. ProductRepository menyimpan dan memperbarui photoPath produk', () async {
      final product = await productRepo.createProduct(
        name: 'Kopi Kenangan',
        unit: 'cup',
        price: 18000,
        photoPath: '/mock/photos/prod_1.jpg',
      );

      expect(product.photoPath, equals('/mock/photos/prod_1.jpg'));
      expect(product.unit, equals('cup'));

      // Update produk dengan foto baru
      await productRepo.updateProduct(
        id: product.id,
        photoPath: '/mock/photos/prod_1_new.jpg',
      );
      final updated = await productRepo.getProductById(product.id);
      expect(updated?.photoPath, equals('/mock/photos/prod_1_new.jpg'));

      // Hapus foto produk (setPhotoNull = true)
      await productRepo.updateProduct(
        id: product.id,
        setPhotoNull: true,
      );
      final removedPhoto = await productRepo.getProductById(product.id);
      expect(removedPhoto?.photoPath, isNull);
    });

    testWidgets('3. ProductFormScreen menampilkan Photo Picker & Satuan Dinamis', (tester) async {
      Widget buildApp() {
        return ProviderScope(
          overrides: [
            dbProvider.overrideWithValue(db),
            settingsRepositoryProvider.overrideWithValue(settingsRepo),
            productRepositoryProvider.overrideWithValue(productRepo),
          ],
          child: MaterialApp(
            theme: appThemeLight,
            home: const ProductFormScreen(),
          ),
        );
      }

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      // Verifikasi section Foto Produk tampil
      expect(find.text('Tambah Foto'), findsOneWidget);
      expect(find.byIcon(Icons.add_a_photo_outlined), findsOneWidget);

      // Verifikasi Dropdown Satuan & Tombol Tambah Satuan Baru
      expect(find.widgetWithText(DropdownButtonFormField<String>, 'Satuan'), findsOneWidget);
      expect(find.byTooltip('Tambah Satuan Baru'), findsOneWidget);

      // Buka Dialog Tambah Satuan Baru
      await tester.tap(find.byTooltip('Tambah Satuan Baru'));
      await tester.pumpAndSettle();

      expect(find.text('Tambah Satuan Baru'), findsOneWidget);
      expect(find.text('Nama Satuan *'), findsOneWidget);

      // Masukkan satuan kustom 'karton'
      await tester.enterText(find.widgetWithText(TextField, 'Nama Satuan *'), 'karton');
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Simpan')));
      await tester.pumpAndSettle();

      // Verifikasi snackbar sukses dan dropdown menampilkan 'karton'
      expect(find.text('Satuan "karton" berhasil ditambahkan.'), findsOneWidget);
      expect(find.text('karton'), findsAtLeast(1));

      // Dismiss snackbar & unmount
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('4. Dialog Draf Pesanan Tersimpan tampil bersih tanpa overflow', (tester) async {
      // Buat 1 draft transaksi di DB
      final prod = await productRepo.createProduct(
        name: 'Roti Bakar',
        price: 15000,
      );

      await txRepo.checkout(
        subtotal: 15000,
        discountTotal: 0,
        taxTotal: 0,
        total: 15000,
        status: TransactionStatus.draft,
        note: 'Meja 5',
        items: [
          CheckoutItem(
            variantId: prod.variants.first.id,
            nameSnapshot: prod.name,
            unitSnapshot: prod.unit,
            qty: 1000,
            unitPrice: 15000,
            costPrice: 8000,
            lineTotal: 15000,
          ),
        ],
        payments: const [],
      );

      Widget buildApp() {
        return ProviderScope(
          overrides: [
            dbProvider.overrideWithValue(db),
            transactionRepositoryProvider.overrideWithValue(txRepo),
            productRepositoryProvider.overrideWithValue(productRepo),
          ],
          child: MaterialApp(
            theme: appThemeLight,
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => DraftManager.showDraftsDialog(ctx),
                    child: const Text('Buka Draf'),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Buka Draf'));
      await tester.pumpAndSettle();

      // Verifikasi judul dialog tidak meluap
      expect(find.text('Draf Pesanan Tersimpan'), findsOneWidget);
      expect(find.text('DRAF #1'), findsOneWidget);
      expect(find.text('Catatan: Meja 5'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(AlertDialog), matching: find.text('Buka Draf')),
        findsOneWidget,
      );
      expect(find.byTooltip('Hapus Draf'), findsOneWidget);

      // Tutup dialog
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });
}
