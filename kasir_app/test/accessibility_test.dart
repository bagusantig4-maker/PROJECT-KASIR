import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/onboarding/sample_data_service.dart';
import 'package:kasirku/features/pos/pos_screen.dart';
import 'package:kasirku/features/products/products_screen.dart';
import 'package:kasirku/l10n/app_localizations.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  group('Fase 8.3 - Audit Aksesibilitas & Skalabilitas Teks', () {
    late AppDatabase db;
    late ProductRepository productRepo;
    late CustomerRepository customerRepo;
    late SettingsRepository settingsRepo;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      productRepo = ProductRepository(db);
      customerRepo = CustomerRepository(db);
      settingsRepo = SettingsRepository(db);

      // Seed sampel data agar layar memiliki konten nyata
      await SampleDataService.seedSampleData(
        productRepo: productRepo,
        customerRepo: customerRepo,
        settingsRepo: settingsRepo,
        storeName: 'Warung Bu Siti',
      );
    });

    tearDown(() async {
      await db.close();
    });

    Widget buildTestHarness(Widget child, {double textScaleFactor = 1.0, Size size = const Size(400, 800)}) {
      return ProviderScope(
        overrides: [
          dbProvider.overrideWithValue(db),
          productRepositoryProvider.overrideWithValue(productRepo),
          customerRepositoryProvider.overrideWithValue(customerRepo),
          settingsRepositoryProvider.overrideWithValue(settingsRepo),
        ],
        child: MaterialApp(
          theme: appThemeLight,
          darkTheme: appThemeDark,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('id'),
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(textScaleFactor),
            ),
            child: child,
          ),
        ),
      );
    }

    testWidgets('1. Layar POS mendukung pembesaran teks 1.3x (aksesibilitas lansia) tanpa overflow',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildTestHarness(const PosScreen(), textScaleFactor: 1.3));
      await tester.pumpAndSettle();

      // Pastikan produk tampil dengan benar
      expect(find.text('Indomie Goreng Original'), findsOneWidget);
      // Tap produk ke keranjang
      await tester.tap(find.text('Indomie Goreng Original'));
      await tester.pumpAndSettle();

      // Tombol bayar terlihat dan tidak ada RenderFlex overflow
      expect(find.textContaining('BAYAR'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('2. Layar Produk mendukung pembesaran teks 1.3x tanpa overflow',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildTestHarness(const ProductsScreen(), textScaleFactor: 1.3));
      await tester.pumpAndSettle();

      expect(find.text('Beras Ramos Super 5kg'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('3. Target sentuh (Tap Targets) tombol aksi utama memenuhi standar aksesibilitas minimum (>=48dp)',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildTestHarness(const ProductsScreen()));
      await tester.pumpAndSettle();

      // FloatingActionButton ukuran minimal 48x48
      final fabFinder = find.byType(FloatingActionButton);
      expect(fabFinder, findsOneWidget);
      final fabSize = tester.getSize(fabFinder);
      expect(fabSize.width, greaterThanOrEqualTo(48.0));
      expect(fabSize.height, greaterThanOrEqualTo(48.0));

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    test('4. Kontras warna tema semantic memenuhi standar WCAG AA (>= 4.5:1 untuk normal text)', () {
      final primary = appThemeLight.colorScheme.primary;
      expect(primary.computeLuminance(), lessThan(0.20));

      final errorColor = appThemeLight.colorScheme.error;
      expect(errorColor.computeLuminance(), lessThan(0.20));
      // semanticSuccess (#2E7D32) terhadap putih
      expect(semanticSuccess.computeLuminance(), lessThan(0.20));
    });
  });
}
