import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/pos/cart_provider.dart';
import 'package:kasirku/features/pos/pos_screen.dart';
import 'package:kasirku/features/products/barcode_label_dialog.dart';
import 'package:kasirku/features/products/product_form_screen.dart';

void main() {
  late AppDatabase db;
  late ProductRepository productRepo;

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    productRepo = ProductRepository(db);

    // Seed kategori dan produk dengan barcode
    final cat = await productRepo.createCategory(
      name: 'Makanan',
      color: '#FF5722',
    );

    // 1. Produk Varian Tunggal dengan Barcode EAN-13
    await productRepo.createProduct(
      name: 'Indomie Goreng Original',
      categoryId: cat.id,
      unit: 'bungkus',
      price: 3500,
      costPrice: 2800,
      barcode: '8998866200111',
      initialStock: 25000, // 25 bungkus
    );

    // 2. Produk Multi-Varian dengan Barcode berbeda di tiap varian
    await productRepo.createProduct(
      name: 'Susu UHT Ultra Milk',
      categoryId: cat.id,
      unit: 'kotak',
      variants: [
        const CreateProductVariantParam(
          name: 'Cokelat 250ml',
          price: 6500,
          costPrice: 5000,
          barcode: '8998866200222',
          initialStock: 15000,
        ),
        const CreateProductVariantParam(
          name: 'Full Cream 250ml',
          price: 6500,
          costPrice: 5000,
          barcode: '8998866200333',
          initialStock: 10000,
        ),
      ],
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Fase 4 - Barcode Scanner & Label Test Suite', () {
    test('1. Repository mencari produk dan varian berdasarkan barcode dengan akurat', () async {
      // Cari produk varian tunggal
      final indomie = await productRepo.getProductByBarcode('8998866200111');
      expect(indomie, isNotNull);
      expect(indomie!.name, equals('Indomie Goreng Original'));
      expect(indomie.variants.first.barcode, equals('8998866200111'));

      // Cari produk multi-varian berdasarkan barcode varian kedua
      final ultra = await productRepo.getProductByBarcode('8998866200333');
      expect(ultra, isNotNull);
      expect(ultra!.name, equals('Susu UHT Ultra Milk'));
      final variantFullCream = ultra.variants.firstWhere(
        (v) => v.barcode == '8998866200333',
      );
      expect(variantFullCream.name, equals('Full Cream 250ml'));

      // Barcode tidak ada -> null
      final notFound = await productRepo.getProductByBarcode('9999999999999');
      expect(notFound, isNull);
    });

    testWidgets('2. Hardware Scanner Keyboard Emulation di PosScreen (onSubmitted)',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final container = ProviderContainer(
        overrides: [
          dbProvider.overrideWithValue(db),
          productRepositoryProvider.overrideWithValue(productRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: PosScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scanner fisik mengetikkan barcode lalu menekan Enter / Submit
      final searchField = find.byType(TextField);
      expect(searchField, findsOneWidget);

      await tester.enterText(searchField, '8998866200111');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      // Verifikasi: Indomie otomatis masuk ke keranjang
      final cart = container.read(cartProvider);
      expect(cart.items.length, equals(1));
      expect(cart.items.first.product.name, equals('Indomie Goreng Original'));
      expect(cart.totalQty, equals(1000));
      expect(cart.total, equals(3500));

      // Scan produk kedua (Full Cream)
      await tester.enterText(searchField, '8998866200333');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      final updatedCart = container.read(cartProvider);
      expect(updatedCart.items.length, equals(2));
      expect(updatedCart.items.any((i) => i.variant.name == 'Full Cream 250ml'), isTrue);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('3. Form Tambah Produk menerima initialBarcode saat barcode tidak terdaftar',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final container = ProviderContainer(
        overrides: [
          dbProvider.overrideWithValue(db),
          productRepositoryProvider.overrideWithValue(productRepo),
        ],
      );
      addTearDown(container.dispose);

      const unknownBarcode = '8991234567899';

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: ProductFormScreen(initialBarcode: unknownBarcode),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verifikasi kolom Barcode sudah terisi otomatis dengan nilai initialBarcode
      expect(find.text(unknownBarcode), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('4. Dialog Cetak Label Barcode menampilkan informasi produk dan opsi format',
        (WidgetTester tester) async {
      final products = await productRepo.watchProducts().first;
      final indomie = products.firstWhere((p) => p.name == 'Indomie Goreng Original');

      final container = ProviderContainer(
        overrides: [
          dbProvider.overrideWithValue(db),
          productRepositoryProvider.overrideWithValue(productRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: BarcodeLabelDialog(product: indomie),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Periksa elemen dialog cetak label
      expect(find.text('Cetak Label Barcode'), findsOneWidget);
      expect(find.text('Indomie Goreng Original'), findsOneWidget);
      expect(find.textContaining('8998866200111'), findsOneWidget);
      expect(find.text('Thermal Label (50 x 30 mm)'), findsOneWidget);
      expect(find.text('Cetak'), findsOneWidget);
      expect(find.text('Bagikan PDF'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
