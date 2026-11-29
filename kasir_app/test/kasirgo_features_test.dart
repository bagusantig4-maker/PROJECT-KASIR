import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/product_repository.dart';
import 'package:kasirku/data/repositories/report_repository.dart';
import 'package:kasirku/data/repositories/settings_repository.dart';
import 'package:kasirku/features/reports/report_service.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settingsRepo;
  late ProductRepository productRepo;

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    settingsRepo = SettingsRepository(db);
    productRepo = ProductRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('KasirGo Implemented Features Test Suite', () {
    test('1. Pengaturan Thermal Printer (Lebar Kertas, Feed, Auto-Print, Default Printer)', () async {
      final initial = await settingsRepo.getReceiptSettings();
      expect(initial.paperWidth, '58mm');
      expect(initial.is58mm, isTrue);
      expect(initial.is80mm, isFalse);
      expect(initial.feedLines, 2);
      expect(initial.autoPrint, isFalse);
      expect(initial.defaultPrinterName, isEmpty);

      final updated = initial.copyWith(
        paperWidth: '80mm',
        feedLines: 5,
        autoPrint: true,
        defaultPrinterName: 'RPP02N Bluetooth Printer',
        defaultPrinterUrl: '00:11:22:33:44:55',
      );
      await settingsRepo.saveReceiptSettings(updated);

      final reloaded = await settingsRepo.getReceiptSettings();
      expect(reloaded.paperWidth, '80mm');
      expect(reloaded.is80mm, isTrue);
      expect(reloaded.is58mm, isFalse);
      expect(reloaded.feedLines, 5);
      expect(reloaded.autoPrint, isTrue);
      expect(reloaded.defaultPrinterName, 'RPP02N Bluetooth Printer');
      expect(reloaded.defaultPrinterUrl, '00:11:22:33:44:55');
    });

    test('2. Kelola Template Diskon (CRUD & Persistensi JSON)', () async {
      final initialList = await settingsRepo.getDiscountTemplates();
      expect(initialList.length, 4); // Default templates (5%, 10%, 20%, Rp 5.000)

      final newTemplate = const DiscountTemplate(
        id: 'promo-ramadhan',
        name: 'Promo Berkah',
        value: 15.0,
        isPercent: true,
      );
      await settingsRepo.saveDiscountTemplate(newTemplate);

      var list = await settingsRepo.getDiscountTemplates();
      expect(list.any((t) => t.id == 'promo-ramadhan' && t.name == 'Promo Berkah'), isTrue);

      // Update template
      await settingsRepo.saveDiscountTemplate(
        newTemplate.copyWith(value: 25.0),
      );
      list = await settingsRepo.getDiscountTemplates();
      final updatedTpl = list.firstWhere((t) => t.id == 'promo-ramadhan');
      expect(updatedTpl.value, 25.0);

      // Hapus template
      await settingsRepo.deleteDiscountTemplate('promo-ramadhan');
      list = await settingsRepo.getDiscountTemplates();
      expect(list.any((t) => t.id == 'promo-ramadhan'), isFalse);
    });

    test('3. Kelola Kategori Produk (Tambah, Update, Hapus Kategori)', () async {
      final cat = await productRepo.createCategory(name: 'Minuman Segar');
      expect(cat.name, 'Minuman Segar');

      final categories = await productRepo.watchCategories().first;
      expect(categories.any((c) => c.id == cat.id && c.name == 'Minuman Segar'), isTrue);

      await productRepo.updateCategory(id: cat.id, name: 'Aneka Minuman');
      final updatedCats = await productRepo.watchCategories().first;
      expect(updatedCats.any((c) => c.id == cat.id && c.name == 'Aneka Minuman'), isTrue);

      await productRepo.deleteCategory(cat.id);
      final finalCats = await productRepo.watchCategories().first;
      expect(finalCats.any((c) => c.id == cat.id), isFalse);
    });

    test('4. ReportService Laporan KasirGo (Thermal PDF, CSV Export, Plain Text Summary)', () async {
      final now = DateTime.now();
      final fullData = FullReportData(
        startDate: DateTime(now.year, now.month, 1),
        endDate: now,
        periodLabel: 'Bulan Ini',
        summary: const SalesReportSummary(
          totalRevenue: 15000000,
          grossSales: 15500000,
          totalDiscounts: 500000,
          totalTax: 0,
          totalCost: 9000000,
          grossProfit: 6000000,
          totalExpenses: 1000000,
          netProfit: 5000000,
          completedTransactionCount: 42,
          voidTransactionCount: 1,
        ),
        topProducts: const [
          TopSellingProduct(
            variantId: 'v1',
            name: 'Kopi Susu Aren',
            unit: 'cup',
            totalQty: 120000,
            totalRevenue: 1800000,
          ),
        ],
        categories: const [
          SalesByCategory(
            categoryId: 'c1',
            categoryName: 'Minuman',
            totalRevenue: 5000000,
            totalQty: 200000,
            percentage: 33.3,
          ),
        ],
        payments: const [
          SalesByPaymentMethod(
            method: 'cash',
            totalAmount: 10000000,
            transactionCount: 30,
            percentage: 66.7,
          ),
          SalesByPaymentMethod(
            method: 'qris',
            totalAmount: 5000000,
            transactionCount: 12,
            percentage: 33.3,
          ),
        ],
        debt: const DebtSummary(
          totalUnpaidDebt: 450000,
          customersWithDebtCount: 2,
        ),
        stock: const StockValuation(
          totalItemsCount: 50,
          totalCostValue: 12000000,
          totalRetailValue: 18000000,
          potentialProfit: 6000000,
          lowStockCount: 3,
        ),
      );

      const service = ReportService();
      const settings = ReceiptSettings(storeName: 'Toko Berkah');

      // 1. Uji Margin Laba
      expect(fullData.profitMargin, closeTo(33.33, 0.05));

      // 2. Uji Plain Text Summary
      final textSummary = service.generatePlainTextSummary(data: fullData, settings: settings);
      expect(textSummary.contains('TOKO BERKAH'), isTrue);
      expect(textSummary.contains('REKAP LAPORAN PENJUALAN'), isTrue);
      expect(textSummary.contains('15.000.000'), isTrue);
      expect(textSummary.contains('Kopi Susu Aren'), isTrue);

      // 3. Uji CSV Export
      final csvReport = service.generateReportCsv(fullData);
      expect(csvReport.contains('LAPORAN PENJUALAN KASIRKU'), isTrue);
      expect(csvReport.contains('Penjualan Bersih (Omset);15000000'), isTrue);
      expect(csvReport.contains('Laba Bersih;5000000'), isTrue);
      expect(csvReport.contains('cash;30;10000000;66.7%'), isTrue);

      // 4. Uji Thermal PDF Generation
      final pdfBytes = await service.generateThermalReportPdf(data: fullData, settings: settings);
      expect(pdfBytes.isNotEmpty, isTrue);
    });
  });
}
