import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/printing/esc_pos_builder.dart';
import 'package:kasirku/features/printing/receipt_preview_dialog.dart';
import 'package:kasirku/features/printing/receipt_service.dart';
import 'package:kasirku/features/settings/store_settings_screen.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settingsRepo;
  late TransactionWithDetails sampleTx;

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    settingsRepo = SettingsRepository(db);

    final now = DateTime(2026, 11, 18, 14, 30);
    sampleTx = TransactionWithDetails(
      transaction: Transaction(
        id: 'tx-001',
        number: 'KSR-20261118-0001',
        status: 'completed',
        subtotal: 25000,
        discountTotal: 2000,
        taxTotal: 0,
        total: 23000,
        createdAt: now,
        updatedAt: now,
      ),
      items: [
        TransactionItem(
          id: 'item-1',
          transactionId: 'tx-001',
          variantId: 'v-1',
          nameSnapshot: 'Kopi Susu Gula Aren',
          unitSnapshot: 'cup',
          qty: 1000,
          unitPrice: 15000,
          costPrice: 8000,
          discount: 0,
          lineTotal: 15000,
          createdAt: now,
          updatedAt: now,
        ),
        TransactionItem(
          id: 'item-2',
          transactionId: 'tx-001',
          variantId: 'v-2',
          nameSnapshot: 'Roti Bakar Cokelat',
          unitSnapshot: 'porsi',
          qty: 1000,
          unitPrice: 10000,
          costPrice: 5000,
          discount: 2000,
          lineTotal: 8000,
          createdAt: now,
          updatedAt: now,
        ),
      ],
      payments: [
        Payment(
          id: 'pay-1',
          transactionId: 'tx-001',
          method: 'cash',
          amount: 50000,
          paidAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      ],
      customer: Customer(
        id: 'cust-1',
        name: 'Budi Santoso',
        phone: '08123456789',
        createdAt: now,
        updatedAt: now,
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Fase 5 - Struk & Printer Thermal Test Suite', () {
    test('1. SettingsRepository membaca dan menyimpan konfigurasi struk toko', () async {
      // Default value saat kosong
      var settings = await settingsRepo.getReceiptSettings();
      expect(settings.storeName, equals('Kasirku Store'));
      expect(settings.paperWidth, equals('58mm'));
      expect(settings.charsPerLine, equals(32));

      // Simpan perubahan
      await settingsRepo.saveReceiptSettings(
        const ReceiptSettings(
          storeName: 'Warung Bu Siti',
          storeAddress: 'Jl. Merdeka No. 45',
          storePhone: '081999888777',
          footerNote: 'Matur Nuwun!\nBarang dicek sebelum pulang.',
          paperWidth: '80mm',
          showQr: true,
          defaultTaxPercent: 11,
        ),
      );

      settings = await settingsRepo.getReceiptSettings();
      expect(settings.storeName, equals('Warung Bu Siti'));
      expect(settings.storeAddress, equals('Jl. Merdeka No. 45'));
      expect(settings.storePhone, equals('081999888777'));
      expect(settings.paperWidth, equals('80mm'));
      expect(settings.charsPerLine, equals(48));
      expect(settings.defaultTaxPercent, equals(11));
    });

    test('2. EscPosBuilder menghasilkan teks struk 58mm & 80mm dan byte ESC/POS valid', () {
      const settings58 = ReceiptSettings(
        storeName: 'Toko Berkah',
        storeAddress: 'Pasar Baru Blok A',
        paperWidth: '58mm',
      );

      final builder = EscPosBuilder(
        transaction: sampleTx,
        settings: settings58,
      );

      final plainText = builder.buildPlainText();
      expect(plainText, contains('Toko Berkah'));
      expect(plainText, contains('KSR-20261118-0001'));
      expect(plainText, contains('Kopi Susu Gula Aren'));
      expect(plainText, contains('Roti Bakar Cokelat'));
      expect(plainText, contains('TOTAL'));
      expect(plainText, contains('Rp23.000'));
      expect(plainText, contains('Kembali'));
      expect(plainText, contains('Rp27.000'));

      final escBytes = builder.buildEscPosBytes();
      expect(escBytes, isNotEmpty);
      // ESC @ (Init)
      expect(escBytes[0], equals(0x1B));
      expect(escBytes[1], equals(0x40));
      // GS V (Cut command di akhir)
      expect(escBytes.contains(0x1D), isTrue);
    });

    test('3. ReceiptService menghasilkan dokumen PDF thermal roll tanpa error', () async {
      const service = ReceiptService();
      const settings = ReceiptSettings(
        storeName: 'Kedai Kopi Antigravity',
        paperWidth: '58mm',
        showQr: true,
      );

      final pdfBytes = await service.generatePdfReceipt(
        transaction: sampleTx,
        settings: settings,
      );

      expect(pdfBytes, isNotNull);
      expect(pdfBytes.length, greaterThan(100)); // Dokumen PDF valid memiliki header %PDF
      expect(String.fromCharCodes(pdfBytes.take(4)), equals('%PDF'));
    });

    testWidgets('4. ReceiptPreviewDialog merender pratinjau struk di layar',
        (WidgetTester tester) async {
      final container = ProviderContainer(
        overrides: [
          dbProvider.overrideWithValue(db),
          settingsRepositoryProvider.overrideWithValue(settingsRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: ReceiptPreviewDialog(transaction: sampleTx),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pratinjau Struk Kasir'), findsOneWidget);
      expect(find.text('KSR-20261118-0001'), findsOneWidget);
      expect(find.text('Kopi Susu Gula Aren'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('Cetak Kasir'), findsOneWidget);
      expect(find.text('Bagikan'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('5. StoreSettingsScreen memuat dan menyimpan pengaturan toko & struk',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final container = ProviderContainer(
        overrides: [
          dbProvider.overrideWithValue(db),
          settingsRepositoryProvider.overrideWithValue(settingsRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: StoreSettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pengaturan Toko & Struk'), findsOneWidget);
      expect(find.text('Identitas Toko'), findsOneWidget);

      // Ubah nama toko
      final nameField = find.widgetWithText(TextFormField, 'Nama Toko *');
      await tester.enterText(nameField, 'Minimarket Barokah');
      await tester.pumpAndSettle();

      // Tekan tombol simpan
      final saveBtn = find.widgetWithText(FilledButton, 'Simpan Pengaturan');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Verifikasi tersimpan di database
      final updated = await settingsRepo.getReceiptSettings();
      expect(updated.storeName, equals('Minimarket Barokah'));

      await tester.pumpWidget(const SizedBox());
    });

    test('6. EscPosBuilder & ReceiptService menghasilkan Struk Dapur valid tanpa harga', () async {
      const service = ReceiptService();
      const settings = ReceiptSettings(
        storeName: 'Warung Kopi Sejahtera',
        paperWidth: '58mm',
        showWatermark: true,
        watermarkText: 'Kasirku',
      );

      final builder = EscPosBuilder(
        transaction: sampleTx,
        settings: settings,
      );

      final kitchenText = builder.buildKitchenPlainText();
      expect(kitchenText, contains('STRUK DAPUR'));
      expect(kitchenText, contains('KSR-20261118-0001'));
      expect(kitchenText, contains('1x Kopi Susu Gula Aren'));
      // Struk dapur tidak boleh memuat harga rupiah
      expect(kitchenText, isNot(contains('Rp23.000')));
      expect(kitchenText, isNot(contains('TOTAL')));
      expect(kitchenText, contains('Kasirku'));

      final kitchenBytes = builder.buildKitchenEscPosBytes();
      expect(kitchenBytes, isNotEmpty);
      expect(kitchenBytes[0], equals(0x1B)); // ESC @

      final pdfBytes = await service.generateKitchenPdfReceipt(
        transaction: sampleTx,
        settings: settings,
      );
      expect(pdfBytes, isNotNull);
      expect(String.fromCharCodes(pdfBytes.take(4)), equals('%PDF'));
    });
  });
}
