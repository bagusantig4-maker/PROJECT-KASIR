import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/products/category_management_dialog.dart';
import 'package:kasirku/features/products/product_form_screen.dart';
import 'package:kasirku/features/products/products_screen.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('Products UI Test Suite', () {
    late AppDatabase db;
    late ProductRepository repo;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = ProductRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    /// Helper untuk merender widget di bawah MaterialApp & ProviderScope
    Widget buildTestApp(Widget child) {
      return ProviderScope(
        overrides: [
          dbProvider.overrideWithValue(db),
          productRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: appThemeLight,
          home: child,
        ),
      );
    }

    testWidgets('1. Menampilkan empty state saat belum ada produk',
        (tester) async {
      await tester.pumpWidget(buildTestApp(const ProductsScreen()));
      await tester.pumpAndSettle();

      // Verifikasi empty state tampil
      expect(find.text('Belum ada produk'), findsOneWidget);
      expect(
        find.text(
            'Mulai kelola bisnis Anda dengan menambahkan produk pertama.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.inventory_2_outlined), findsAtLeast(1));
      expect(find.text('Tambah Produk'), findsAtLeast(1));

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets(
        '2. Menampilkan kartu produk dengan inisial avatar, kategori, harga, dan badge stok',
        (tester) async {
      // Buat kategori
      final catMakanan = await repo.createCategory(name: 'Makanan');

      // Buat produk dengan stok normal
      await repo.createProduct(
        name: 'Indomie Goreng',
        categoryId: catMakanan.id,
        unit: 'pcs',
        price: 3500,
        costPrice: 2800,
        initialStock: 10000, // 10 pcs
        trackStock: true,
        lowStockThreshold: 3000,
      );

      // Buat produk dengan stok menipis (isLowStock == true)
      await repo.createProduct(
        name: 'Kopi Susu',
        categoryId: catMakanan.id,
        unit: 'cup',
        price: 8000,
        initialStock: 2000, // 2 cup
        trackStock: true,
        lowStockThreshold: 5000, // batas 5 cup, stok 2 cup -> low stock
      );

      await tester.pumpWidget(buildTestApp(const ProductsScreen()));
      await tester.pumpAndSettle();

      // Verifikasi nama produk tampil
      expect(find.text('Indomie Goreng'), findsOneWidget);
      expect(find.text('Kopi Susu'), findsOneWidget);

      // Verifikasi inisial 2 huruf pada avatar
      expect(find.text('IG'), findsOneWidget);
      expect(find.text('KS'), findsOneWidget);

      // Verifikasi harga terformat rupiah
      expect(find.text(formatRupiah(3500)), findsOneWidget);
      expect(find.text(formatRupiah(8000)), findsOneWidget);

      // Verifikasi kategori & unit
      expect(find.text('Makanan • pcs'), findsOneWidget);
      expect(find.text('Makanan • cup'), findsOneWidget);

      // Verifikasi badge stok
      expect(find.text('Stok: 10 pcs'), findsOneWidget);
      expect(find.text('Stok: 2 cup'), findsOneWidget);

      // Verifikasi ikon peringatan stok menipis pada Kopi Susu
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('3. Memverifikasi filter kategori dan pencarian reaktif di UI',
        (tester) async {
      final catMakanan = await repo.createCategory(name: 'Makanan');
      final catMinuman = await repo.createCategory(name: 'Minuman');

      await repo.createProduct(
        name: 'Indomie Ayam Bawang',
        categoryId: catMakanan.id,
        price: 3500,
      );
      await repo.createProduct(
        name: 'Es Teh Manis',
        categoryId: catMinuman.id,
        price: 5000,
      );

      await tester.pumpWidget(buildTestApp(const ProductsScreen()));
      await tester.pumpAndSettle();

      // Awalnya kedua produk muncul
      expect(find.text('Indomie Ayam Bawang'), findsOneWidget);
      expect(find.text('Es Teh Manis'), findsOneWidget);

      // 3.1 Filter berdasarkan Chip Kategori Minuman
      await tester.tap(find.text('Minuman'));
      await tester.pumpAndSettle();

      expect(find.text('Indomie Ayam Bawang'), findsNothing);
      expect(find.text('Es Teh Manis'), findsOneWidget);

      // 3.2 Kembalikan ke Chip Kategori "Semua"
      await tester.tap(find.text('Semua'));
      await tester.pumpAndSettle();

      expect(find.text('Indomie Ayam Bawang'), findsOneWidget);
      expect(find.text('Es Teh Manis'), findsOneWidget);

      // 3.3 Pencarian nama produk via Search Bar
      final searchField = find.byType(TextField);
      expect(searchField, findsOneWidget);

      await tester.enterText(searchField, 'Ayam');
      await tester.pumpAndSettle();

      expect(find.text('Indomie Ayam Bawang'), findsOneWidget);
      expect(find.text('Es Teh Manis'), findsNothing);

      // 3.4 Hapus pencarian melalui tombol clear (X)
      final clearButton = find.byIcon(Icons.clear);
      expect(clearButton, findsOneWidget);
      await tester.tap(clearButton);
      await tester.pumpAndSettle();

      expect(find.text('Indomie Ayam Bawang'), findsOneWidget);
      expect(find.text('Es Teh Manis'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('4. Form Tambah & Edit Produk berfungsi penuh',
        (tester) async {
      await tester.pumpWidget(buildTestApp(const ProductsScreen()));
      await tester.pumpAndSettle();

      // Klik FAB "Tambah Produk"
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      // Verifikasi layar ProductFormScreen terbuka
      expect(find.byType(ProductFormScreen), findsOneWidget);
      expect(find.text('Tambah Produk'), findsAtLeast(1));

      // Isi form: Nama produk, harga jual, stok awal
      final nameField = find.widgetWithText(TextFormField, 'Nama Produk *');
      await tester.enterText(nameField, 'Beras Ramos');

      final priceField =
          find.widgetWithText(TextFormField, 'Harga Jual (Rp) *');
      await tester.enterText(priceField, '15000');

      final stockField = find.widgetWithText(TextFormField, 'Stok Awal');
      await tester.enterText(stockField, '50');

      // Klik tombol SIMPAN PRODUK (primary action button)
      await tester.ensureVisible(find.text('SIMPAN PRODUK'));
      await tester.tap(find.text('SIMPAN PRODUK'));
      await tester.pumpAndSettle();

      // Layar kembali ke ProductsScreen dan produk baru muncul
      expect(find.byType(ProductFormScreen), findsNothing);
      expect(find.text('Beras Ramos'), findsOneWidget);
      expect(find.text(formatRupiah(15000)), findsOneWidget);

      // Buka menu titik tiga untuk Edit Produk (pilih icon menu pada kartu produk)
      await tester.tap(find.byTooltip('Opsi Produk'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      expect(find.byType(ProductFormScreen), findsOneWidget);
      expect(find.text('Edit Produk'), findsAtLeast(1));

      // Ubah harga jual menjadi 16000
      final editPriceField =
          find.widgetWithText(TextFormField, 'Harga Jual (Rp) *');
      await tester.enterText(editPriceField, '16000');

      await tester.ensureVisible(find.text('SIMPAN PRODUK'));
      await tester.tap(find.text('SIMPAN PRODUK'));
      await tester.pumpAndSettle();

      // Verifikasi harga terbarukan di layar utama
      expect(find.text(formatRupiah(16000)), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('5. Soft delete produk melalui menu dan dialog konfirmasi',
        (tester) async {
      await repo.createProduct(
        name: 'Kerupuk Putih',
        price: 1000,
      );

      await tester.pumpWidget(buildTestApp(const ProductsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Kerupuk Putih'), findsOneWidget);

      // Buka menu titik tiga pada kartu produk
      await tester.tap(find.byTooltip('Opsi Produk'));
      await tester.pumpAndSettle();

      // Pilih opsi Hapus
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      // Verifikasi dialog konfirmasi muncul
      expect(find.text('Hapus Produk?'), findsOneWidget);
      expect(
        find.text(
            'Apakah Anda yakin ingin menghapus produk "Kerupuk Putih"?\nData riwayat transaksi lama tidak akan terhapus.'),
        findsOneWidget,
      );

      // Konfirmasi Hapus
      final confirmDeleteBtn = find.widgetWithText(FilledButton, 'Hapus');
      await tester.tap(confirmDeleteBtn);
      await tester.pumpAndSettle();

      // Produk terhapus dan layar menampilkan empty state
      expect(find.text('Kerupuk Putih'), findsNothing);
      expect(find.text('Belum ada produk'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('6. Dialog Kelola Kategori (CategoryManagementDialog) CRUD',
        (tester) async {
      await tester.pumpWidget(buildTestApp(const ProductsScreen()));
      await tester.pumpAndSettle();

      // Klik ikon Kelola Kategori di AppBar
      await tester.tap(find.byIcon(Icons.category_outlined));
      await tester.pumpAndSettle();

      // Dialog kelola kategori terbuka
      expect(find.byType(CategoryManagementDialog), findsOneWidget);
      expect(find.text('Kelola Kategori'), findsOneWidget);
      expect(find.text('Belum ada kategori'), findsOneWidget);

      // 6.1 Tambah Kategori Baru: "Snack Ringan"
      final categoryInput =
          find.widgetWithText(TextFormField, 'Nama Kategori Baru');
      await tester.enterText(categoryInput, 'Snack Ringan');

      await tester.tap(find.widgetWithText(FilledButton, 'Tambah'));
      await tester.pumpAndSettle();

      // Kategori muncul di daftar dialog
      expect(
        find.descendant(
          of: find.byType(CategoryManagementDialog),
          matching: find.text('Snack Ringan'),
        ),
        findsOneWidget,
      );

      // 6.2 Edit Kategori
      final editBtn = find.byTooltip('Edit');
      expect(editBtn, findsOneWidget);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      expect(find.text('Edit Kategori'), findsOneWidget);
      final editNameInput = find.widgetWithText(TextFormField, 'Nama Kategori');
      await tester.enterText(editNameInput, 'Camilan & Snack');

      await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(CategoryManagementDialog),
          matching: find.text('Camilan & Snack'),
        ),
        findsOneWidget,
      );

      // 6.3 Hapus Kategori
      final deleteBtn = find.byTooltip('Hapus');
      expect(deleteBtn, findsOneWidget);
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      expect(find.text('Hapus Kategori?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();

      // Kategori kembali kosong di dialog
      expect(
        find.descendant(
          of: find.byType(CategoryManagementDialog),
          matching: find.text('Camilan & Snack'),
        ),
        findsNothing,
      );
      expect(find.text('Belum ada kategori'), findsOneWidget);

      // Tutup dialog
      await tester.tap(find.byTooltip('Tutup'));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryManagementDialog), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('7. Produk Banyak Varian dapat dibuat melalui form',
        (tester) async {
      await tester.pumpWidget(buildTestApp(const ProductFormScreen()));
      await tester.pumpAndSettle();

      // Isi Nama Produk
      final nameField = find.widgetWithText(TextFormField, 'Nama Produk *');
      await tester.enterText(nameField, 'Kemeja Batik');

      // Beralih ke Mode "Banyak Varian"
      await tester.tap(find.text('Banyak Varian'));
      await tester.pumpAndSettle();

      // Varian 1
      final v1Name = find.widgetWithText(TextFormField, 'Nama Varian *');
      await tester.enterText(v1Name, 'Ukuran M');

      final v1Price = find.widgetWithText(TextFormField, 'Harga Jual *');
      await tester.enterText(v1Price, '75000');

      // Tambah Varian 2
      await tester.ensureVisible(find.text('+ Tambah Varian Baru'));
      await tester.tap(find.text('+ Tambah Varian Baru'));
      await tester.pumpAndSettle();

      expect(find.text('Varian #2'), findsOneWidget);

      final allVariantNameFields =
          find.widgetWithText(TextFormField, 'Nama Varian *');
      await tester.enterText(allVariantNameFields.at(1), 'Ukuran XL');

      final allVariantPriceFields =
          find.widgetWithText(TextFormField, 'Harga Jual *');
      await tester.enterText(allVariantPriceFields.at(1), '85000');

      // Simpan
      await tester.ensureVisible(find.text('SIMPAN PRODUK'));
      await tester.tap(find.text('SIMPAN PRODUK'));
      await tester.pumpAndSettle();

      // Verifikasi di database
      final products = await repo.getProducts();
      expect(products.length, 1);
      final p = products.first;
      expect(p.name, 'Kemeja Batik');
      expect(p.hasMultipleVariants, isTrue);
      expect(p.variants.length, 2);
      expect(p.minPrice, 75000);
      expect(p.maxPrice, 85000);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });
}
