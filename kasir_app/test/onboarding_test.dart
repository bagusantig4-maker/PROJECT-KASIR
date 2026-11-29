import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/onboarding/onboarding_screen.dart';
import 'package:kasirku/features/onboarding/sample_data_service.dart';

void main() {
  late AppDatabase db;
  late ProductRepository productRepo;
  late CustomerRepository customerRepo;
  late SettingsRepository settingsRepo;

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    productRepo = ProductRepository(db);
    customerRepo = CustomerRepository(db);
    settingsRepo = SettingsRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Fase 8 - Onboarding & Poles Akhir Test Suite', () {
    test('1. SampleDataService mengisi 3 kategori, 10 produk populer, dan 1 pelanggan',
        () async {
      await SampleDataService.seedSampleData(
        productRepo: productRepo,
        customerRepo: customerRepo,
        settingsRepo: settingsRepo,
        storeName: 'Toko Kelontong Berkah',
        storeAddress: 'Jl. Merdeka No. 10',
        storePhone: '081234567890',
      );

      // Verifikasi Kategori
      final categories = await productRepo.getCategories();
      expect(categories.length, equals(3));
      expect(categories.any((c) => c.name == 'Makanan & Sembako'), isTrue);
      expect(categories.any((c) => c.name == 'Minuman Segar'), isTrue);
      expect(categories.any((c) => c.name == 'Kebutuhan Rumah'), isTrue);

      // Verifikasi 10 Produk Populer
      final products = await productRepo.watchProducts().first;
      expect(products.length, equals(10));
      expect(products.any((p) => p.name == 'Indomie Goreng Original'), isTrue);
      expect(products.any((p) => p.name == 'Beras Ramos Super 5kg'), isTrue);
      expect(products.any((p) => p.name == 'Minyak Goreng Bimoli 2L'), isTrue);
      expect(products.any((p) => p.name == 'Telur Ayam Negeri'), isTrue);
      expect(products.any((p) => p.name == 'Gula Pasir Gulaku 1kg'), isTrue);
      expect(products.any((p) => p.name == 'Kopi Kapal Api Special 165g'), isTrue);
      expect(products.any((p) => p.name == 'Teh Celup Sosro Isi 30'), isTrue);
      expect(products.any((p) => p.name == 'Susu UHT Ultra Milk 250ml'), isTrue);
      expect(products.any((p) => p.name == 'Sabun Mandi Lifebuoy 85g'), isTrue);
      expect(products.any((p) => p.name == 'Air Mineral Aqua 600ml'), isTrue);

      // Verifikasi seluruh produk memiliki stok awal positif
      for (final p in products) {
        expect(p.totalStock, greaterThan(0));
      }

      // Verifikasi Pelanggan Contoh
      final customers = await customerRepo.getCustomers();
      expect(customers.length, equals(1));
      expect(customers.first.name, contains('Pak Budi'));

      // Verifikasi Status Onboarding tersimpan
      final isOnboarded = await settingsRepo.getSetting('is_onboarded');
      expect(isOnboarded, equals('true'));
      final receiptSettings = await settingsRepo.getReceiptSettings();
      expect(receiptSettings.storeName, equals('Toko Kelontong Berkah'));
    });

    testWidgets('2. OnboardingScreen menampilkan form setup toko & opsi data contoh',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final container = ProviderContainer(
        overrides: [
          dbProvider.overrideWithValue(db),
          productRepositoryProvider.overrideWithValue(productRepo),
          customerRepositoryProvider.overrideWithValue(customerRepo),
          settingsRepositoryProvider.overrideWithValue(settingsRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: OnboardingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Selamat Datang di Kasirku'), findsOneWidget);
      expect(find.text('Informasi Toko / Warung'), findsOneWidget);
      expect(find.text('Isi Data Contoh Warung (10 Produk Populer)'), findsOneWidget);
      expect(find.text('Mulai Toko Kosong'), findsOneWidget);
      expect(find.text('MULAI BERJUALAN SEKARANG'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
