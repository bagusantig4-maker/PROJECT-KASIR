import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/products/csv_product_service.dart';

void main() {
  late AppDatabase db;
  late ProductRepository productRepo;
  const csvService = CsvProductService();

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    productRepo = ProductRepository(db);

    // Seed kategori dan produk awal
    final catMinuman = await productRepo.createCategory(name: 'Minuman');
    await productRepo.createProduct(
      name: 'Teh Botol Sosro',
      categoryId: catMinuman.id,
      unit: 'botol',
      price: 4500,
      costPrice: 3200,
      barcode: '899123456001',
      sku: 'TBS-01',
      initialStock: 24000, // 24 botol
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Fase 7.2 - Ekspor & Impor CSV Test Suite', () {
    test('1. Ekspor Produk menghasilkan CSV dengan header dan baris data terformat',
        () async {
      final products = await productRepo.watchProducts().first;
      expect(products.length, equals(1));

      final csvString = csvService.exportProductsToCsv(products);
      expect(csvString, contains('Kategori'));
      expect(csvString, contains('Nama Produk'));
      expect(csvString, contains('Harga Jual'));
      expect(csvString, contains('Teh Botol Sosro'));
      expect(csvString, contains('Minuman'));
      expect(csvString, contains('4500'));
      expect(csvString, contains('899123456001'));
    });

    test('2. Impor CSV membuat kategori dan produk baru secara atomik', () async {
      const sampleCsv = '''
Kategori,Nama Produk,Satuan,Nama Varian,Harga Jual,Harga Modal,Barcode,Kode SKU,Stok,Batas Stok Menipis
Sembako,Beras Ramos 5kg,karung,Standar,72000,64000,89999001,BRS-01,15,3
Bumbu Dapur,Garam Beryodium,bungkus,Standar,3000,2000,89999002,GRM-01,50,10
''';

      final result = await csvService.importProductsFromCsv(
        csvString: sampleCsv,
        productRepo: productRepo,
      );

      expect(result.isSuccess, isTrue);
      expect(result.importedCount, equals(2));
      expect(result.errors.isEmpty, isTrue);

      // Verifikasi produk tersimpan di database
      final allProducts = await productRepo.watchProducts().first;
      expect(allProducts.length, equals(3)); // 1 awal + 2 impor

      final beras = allProducts.firstWhere((p) => p.name == 'Beras Ramos 5kg');
      expect(beras.category?.name, equals('Sembako'));
      expect(beras.unit, equals('karung'));
      expect(beras.variants.first.price, equals(72000));
      expect(beras.variants.first.costPrice, equals(64000));
      expect(beras.variants.first.stock, equals(15000)); // 15 unit = 15000

      final garam = allProducts.firstWhere((p) => p.name == 'Garam Beryodium');
      expect(garam.category?.name, equals('Bumbu Dapur'));
      expect(garam.variants.first.stock, equals(50000)); // 50 unit
    });

    test('3. Impor CSV memperbarui harga produk dan varian yang sudah ada',
        () async {
      // Perbarui Teh Botol Sosro dari harga 4.500 -> 5.000
      const updateCsv = '''
Kategori,Nama Produk,Satuan,Nama Varian,Harga Jual,Harga Modal,Barcode,Kode SKU,Stok,Batas Stok Menipis
Minuman,Teh Botol Sosro,botol,Standar,5000,3500,899123456001,TBS-01,24,5
''';

      final result = await csvService.importProductsFromCsv(
        csvString: updateCsv,
        productRepo: productRepo,
      );

      expect(result.updatedCount, equals(1));

      final products = await productRepo.watchProducts().first;
      final teh = products.firstWhere((p) => p.name == 'Teh Botol Sosro');
      expect(teh.variants.first.price, equals(5000));
      expect(teh.variants.first.costPrice, equals(3500));
    });

    test('4. Impor CSV menangani baris kosong atau tidak valid dengan anggun',
        () async {
      const invalidCsv = '''
Kategori,Nama Produk,Satuan,Nama Varian,Harga Jual,Harga Modal,Barcode,Kode SKU,Stok,Batas Stok Menipis
Snack,,bungkus,Standar,5000,3000,,,,
''';

      final result = await csvService.importProductsFromCsv(
        csvString: invalidCsv,
        productRepo: productRepo,
      );

      expect(result.importedCount, equals(0));
      expect(result.hasErrors, isTrue);
      expect(result.errors.first, contains('Nama produk kosong dilewati'));
    });
  });
}
