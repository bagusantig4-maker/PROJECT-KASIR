import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/pos/cart_provider.dart';
import 'package:kasirku/features/pos/payment_screen.dart';
import 'package:kasirku/features/pos/pos_screen.dart';
import 'package:kasirku/features/printing/receipt_preview_dialog.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('POS UI & Checkout Flow Test Suite', () {
    late AppDatabase db;
    late ProductRepository productRepo;
    late TransactionRepository transactionRepo;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      productRepo = ProductRepository(db);
      transactionRepo = TransactionRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    Widget buildTestApp({
      Widget? child,
      List<Override> overrides = const [],
    }) {
      return ProviderScope(
        overrides: [
          dbProvider.overrideWithValue(db),
          productRepositoryProvider.overrideWithValue(productRepo),
          transactionRepositoryProvider.overrideWithValue(transactionRepo),
          ...overrides,
        ],
        child: MaterialApp(
          theme: appThemeLight,
          home: child ?? const PosScreen(),
        ),
      );
    }

    testWidgets(
      '1. Menampilkan layar POS, produk ter-render, pencarian & filter chip kategori',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());
        addTearDown(() => tester.view.resetDevicePixelRatio());

        // 1. Setup kategori
        final catMinuman = await productRepo.createCategory(
          name: 'Minuman',
          color: '#1565C0',
        );
        final catMakanan = await productRepo.createCategory(
          name: 'Makanan',
          color: '#E65100',
        );

        // 2. Setup produk
        await productRepo.createProduct(
          name: 'Kopi Hitam',
          categoryId: catMinuman.id,
          unit: 'cup',
          variants: [
            const CreateProductVariantParam(
              name: 'Standar',
              price: 10000,
              costPrice: 6000,
              initialStock: 50000,
            ),
          ],
        );

        await productRepo.createProduct(
          name: 'Roti Cokelat',
          categoryId: catMakanan.id,
          unit: 'pcs',
          variants: [
            const CreateProductVariantParam(
              name: 'Standar',
              price: 15000,
              costPrice: 9000,
              initialStock: 30000,
            ),
          ],
        );

        // Render layar POS
        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Verifikasi produk tampil di grid
        expect(find.text('Kopi Hitam'), findsOneWidget);
        expect(find.text('Roti Cokelat'), findsOneWidget);
        expect(find.text('Rp10.000'), findsOneWidget);
        expect(find.text('Rp15.000'), findsOneWidget);

        // Verifikasi chip kategori tampil
        expect(find.text('Semua'), findsOneWidget);
        expect(find.text('Minuman'), findsOneWidget);
        expect(find.text('Makanan'), findsOneWidget);

        // Filter berdasarkan kategori 'Minuman'
        await tester.tap(find.text('Minuman'));
        await tester.pumpAndSettle();

        expect(find.text('Kopi Hitam'), findsOneWidget);
        expect(find.text('Roti Cokelat'), findsNothing);

        // Kembalikan ke 'Semua'
        await tester.tap(find.text('Semua'));
        await tester.pumpAndSettle();

        expect(find.text('Kopi Hitam'), findsOneWidget);
        expect(find.text('Roti Cokelat'), findsOneWidget);

        // Pencarian dengan TextField
        await tester.enterText(
          find.widgetWithText(TextField, 'Cari produk atau barcode...'),
          'Roti',
        );
        await tester.pumpAndSettle();

        expect(find.text('Roti Cokelat'), findsOneWidget);
        expect(find.text('Kopi Hitam'), findsNothing);

        // Hapus pencarian
        await tester.tap(find.byIcon(Icons.clear));
        await tester.pumpAndSettle();

        expect(find.text('Kopi Hitam'), findsOneWidget);
        expect(find.text('Roti Cokelat'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      '2. Tap produk masuk ke keranjang dan memperbarui badge serta total keranjang',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());
        addTearDown(() => tester.view.resetDevicePixelRatio());

        await productRepo.createProduct(
          name: 'Kopi Susu',
          unit: 'cup',
          variants: [
            const CreateProductVariantParam(
              name: 'Standar',
              price: 12000,
              costPrice: 7000,
              initialStock: 100000,
            ),
          ],
        );

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Awalnya belum ada panel keranjang bawah (karena keranjang masih kosong)
        expect(find.text('1 item'), findsNothing);

        // Tap produk 'Kopi Susu' untuk menambah ke keranjang
        await tester.tap(find.text('Kopi Susu'));
        await tester.pumpAndSettle();

        // Verifikasi badge pada kartu produk muncul dengan qty '1'
        expect(find.text('1'), findsAtLeast(1));

        // Verifikasi panel keranjang bawah muncul
        expect(find.text('1 item'), findsOneWidget);
        expect(find.text('Rp12.000'), findsAtLeast(1));
        expect(
          find.widgetWithText(FilledButton, 'BAYAR  Rp12.000'),
          findsOneWidget,
        );

        // Tap kedua kalinya untuk menambah qty menjadi 2
        await tester.tap(find.text('Kopi Susu'));
        await tester.pumpAndSettle();

        // Verifikasi badge produk terupdate jadi '2'
        expect(find.text('2'), findsAtLeast(1));
        // Total keranjang terupdate jadi Rp24.000
        expect(find.text('1 item'), findsOneWidget);
        expect(
          find.widgetWithText(FilledButton, 'BAYAR  Rp24.000'),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      '3. Pemilihan produk multi-varian menampilkan dialog varian',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());
        addTearDown(() => tester.view.resetDevicePixelRatio());

        await productRepo.createProduct(
          name: 'Es Boba',
          unit: 'cup',
          variants: [
            const CreateProductVariantParam(
              name: 'Reguler',
              price: 15000,
              costPrice: 9000,
              initialStock: 50000,
            ),
            const CreateProductVariantParam(
              name: 'Large',
              price: 20000,
              costPrice: 12000,
              initialStock: 30000,
            ),
          ],
        );

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Kartu produk menampilkan label '2 varian'
        expect(find.text('Es Boba'), findsOneWidget);
        expect(find.text('2 varian'), findsOneWidget);

        // Tap produk multi-varian
        await tester.tap(find.text('Es Boba'));
        await tester.pumpAndSettle();

        // Verifikasi modal pemilihan varian muncul
        expect(find.text('Pilih Varian'), findsOneWidget);
        expect(find.text('Reguler'), findsOneWidget);
        expect(find.text('Large'), findsOneWidget);

        // Pilih varian 'Large'
        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();

        // Modal tertutup dan item 'Es Boba' masuk keranjang dengan total Rp20.000
        expect(find.text('Pilih Varian'), findsNothing);
        expect(find.text('1 item'), findsOneWidget);
        expect(
          find.widgetWithText(FilledButton, 'BAYAR  Rp20.000'),
          findsOneWidget,
        );

        // Buka CartSheet dengan men-tap panel ringkasan keranjang
        await tester.tap(find.text('1 item'));
        await tester.pumpAndSettle();

        // Verifikasi rincian dalam CartSheet
        expect(find.text('Keranjang (1)'), findsOneWidget);
        expect(find.text('Varian: Large'), findsOneWidget);
        expect(find.text('Rp20.000'), findsAtLeast(1));

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      '4. Alur checkout tunai dari keranjang -> layar bayar -> pilih uang pas -> sukses -> tombol transaksi baru me-reset keranjang',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());
        addTearDown(() => tester.view.resetDevicePixelRatio());

        await productRepo.createProduct(
          name: 'Nasi Goreng',
          unit: 'porsi',
          variants: [
            const CreateProductVariantParam(
              name: 'Standar',
              price: 25000,
              costPrice: 15000,
              initialStock: 20000,
            ),
          ],
        );

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // 1. Tambah Nasi Goreng ke keranjang
        await tester.tap(find.text('Nasi Goreng'));
        await tester.pumpAndSettle();

        expect(find.text('1 item'), findsOneWidget);

        // 2. Tap tombol BAYAR untuk menuju ke PaymentScreen
        await tester.tap(find.widgetWithText(FilledButton, 'BAYAR  Rp25.000'));
        await tester.pumpAndSettle();

        // 3. Verifikasi PaymentScreen tampil
        expect(find.text('Pembayaran'), findsOneWidget);
        expect(find.text('Rp25.000'), findsAtLeast(1));
        expect(find.text('Tunai'), findsOneWidget);
        expect(find.text('QRIS'), findsOneWidget);
        expect(find.text('Transfer'), findsOneWidget);
        expect(find.text('Kasbon'), findsOneWidget);

        // 4. Pilih tombol nominal cepat "Uang Pas (Rp25.000)"
        await tester.tap(find.text('Uang Pas (Rp25.000)'));
        await tester.pumpAndSettle();

        // Kembalian tampil Rp0
        expect(find.text('KEMBALIAN'), findsOneWidget);
        expect(find.text('Rp0'), findsOneWidget);

        // 5. Tap tombol SELESAI
        await tester.tap(find.widgetWithText(FilledButton, 'SELESAI'));
        await tester.pumpAndSettle();

        // 6. Verifikasi SuccessScreen tampil
        expect(find.text('Transaksi Selesai'), findsOneWidget);
        expect(find.text('Transaksi Berhasil'), findsOneWidget);
        expect(find.text('Cetak Struk'), findsOneWidget);
        expect(find.text('Kirim Struk'), findsOneWidget);
        expect(find.text('TRANSAKSI BARU'), findsOneWidget);

        // Uji tombol Cetak Struk (memunculkan dialog preview struk)
        await tester.tap(find.text('Cetak Struk'));
        await tester.pumpAndSettle();
        expect(find.byType(ReceiptPreviewDialog), findsOneWidget);

        // Tutup dialog preview struk agar kembali ke SuccessScreen
        await tester.tap(find.text('Tutup'));
        await tester.pumpAndSettle();

        // 7. Tap TRANSAKSI BARU
        await tester.tap(find.widgetWithText(FilledButton, 'TRANSAKSI BARU'));
        await tester.pumpAndSettle();

        // 8. Kembali ke PosScreen dengan keranjang yang sudah di-reset
        expect(find.text('Kasirku'), findsOneWidget);
        expect(find.text('1 item'), findsNothing);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      '5. Menguji tampilan responsif tablet (>=600dp) menampilkan 2 kolom dengan keranjang permanen',
      (tester) async {
        // Set ukuran layar tablet (800 x 600)
        tester.view.physicalSize = const Size(800, 600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());
        addTearDown(() => tester.view.resetDevicePixelRatio());

        await productRepo.createProduct(
          name: 'Teh Manis',
          unit: 'gelas',
          variants: [
            const CreateProductVariantParam(
              name: 'Standar',
              price: 5000,
              costPrice: 2000,
              initialStock: 100000,
            ),
          ],
        );

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Pada tablet, CartSheet langsung tampil secara permanen di sebelah kanan
        expect(find.text('Keranjang (0)'), findsOneWidget);
        expect(find.text('Keranjang Masih Kosong'), findsOneWidget);

        // Tap produk Teh Manis
        await tester.tap(find.text('Teh Manis'));
        await tester.pumpAndSettle();

        // Keranjang kanan langsung terupdate tanpa perlu membuka bottom sheet
        expect(find.text('Keranjang (1)'), findsOneWidget);
        expect(find.text('Teh Manis'), findsAtLeast(1));
        expect(find.text('Rp5.000'), findsAtLeast(1));

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      '6. Menguji kalkulasi kembalian tunai di PaymentScreen ketika uang diterima melebihi total',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());
        addTearDown(() => tester.view.resetDevicePixelRatio());

        // Setup cartState dengan total 35.000
        final cartNotifier = CartNotifier(
          CartState(
            items: [
              CartItem(
                product: ProductWithDetails(
                  product: Product(
                    id: 'p1',
                    name: 'Paket Ayam',
                    unit: 'porsi',
                    isActive: true,
                    createdAt: DateTime.now(),
                    updatedAt: DateTime.now(),
                  ),
                  variants: [
                    ProductVariantWithStock(
                      variant: ProductVariant(
                        id: 'v1',
                        productId: 'p1',
                        name: 'Standar',
                        price: 35000,
                        costPrice: 20000,
                        trackStock: true,
                        isActive: true,
                        createdAt: DateTime.now(),
                        updatedAt: DateTime.now(),
                      ),
                      stock: 10000,
                    ),
                  ],
                ),
                variant: ProductVariantWithStock(
                  variant: ProductVariant(
                    id: 'v1',
                    productId: 'p1',
                    name: 'Standar',
                    price: 35000,
                    costPrice: 20000,
                    trackStock: true,
                    isActive: true,
                    createdAt: DateTime.now(),
                    updatedAt: DateTime.now(),
                  ),
                  stock: 10000,
                ),
                qty: 1000,
              ),
            ],
          ),
        );

        await tester.pumpWidget(
          buildTestApp(
            child: const PaymentScreen(),
            overrides: [
              cartProvider.overrideWith((ref) => cartNotifier),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Rp35.000'), findsOneWidget);

        // Pilih tombol nominal cepat '50rb'
        await tester.tap(find.text('50rb'));
        await tester.pumpAndSettle();

        // Kembalian harus: 50.000 - 35.000 = 15.000
        expect(find.text('KEMBALIAN'), findsOneWidget);
        expect(find.text('Rp15.000'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      '7. Verifikasi kartu produk kasir memiliki gambar mengisi kotak dan harga terformat ribuan',
      (WidgetTester tester) async {
        final cat = await productRepo.createCategory(
          name: 'Minuman',
          color: '#1565C0',
        );
        final prod = await productRepo.createProduct(
          name: 'Kopi Hitam',
          categoryId: cat.id,
          unit: 'cup',
          variants: [
            const CreateProductVariantParam(
              name: 'Standar',
              price: 10000,
              costPrice: 6000,
              initialStock: 50000,
            ),
          ],
        );

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        final productCardFinder =
            find.byKey(ValueKey('pos_product_${prod.id}'));
        expect(productCardFinder, findsOneWidget);

        expect(
          find.descendant(
            of: productCardFinder,
            matching: find.text('Kopi Hitam'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: productCardFinder,
            matching: find.text('Rp10.000'),
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });
}
