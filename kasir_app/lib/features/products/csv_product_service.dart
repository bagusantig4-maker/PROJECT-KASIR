import 'dart:io';
import 'package:csv/csv.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/qty.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Hasil ringkasan proses impor CSV.
class CsvImportResult {
  final int totalRows;
  final int importedCount;
  final int updatedCount;
  final List<String> errors;

  const CsvImportResult({
    required this.totalRows,
    required this.importedCount,
    required this.updatedCount,
    required this.errors,
  });

  bool get hasErrors => errors.isNotEmpty;
  bool get isSuccess => importedCount > 0 || updatedCount > 0;
}

/// Layanan Ekspor dan Impor Katalog Produk menggunakan format CSV standar.
class CsvProductService {
  const CsvProductService();

  /// Standar Header Kolom CSV Produk Kasirku
  static const List<String> csvHeaders = [
    'Kategori',
    'Nama Produk',
    'Satuan',
    'Nama Varian',
    'Harga Jual',
    'Harga Modal',
    'Barcode',
    'Kode SKU',
    'Stok',
    'Batas Stok Menipis',
  ];

  /// Mengonversi daftar produk & seluruh variannya ke string CSV terformat.
  String exportProductsToCsv(List<ProductWithDetails> products) {
    final rows = <List<dynamic>>[];

    // 1. Tambahkan baris header
    rows.add(csvHeaders);

    // 2. Baris data produk
    for (final p in products) {
      final categoryName = p.category?.name ?? '';
      for (final v in p.variants) {
        final variantStock = formatQty(v.stock);
        final lowThreshold =
            v.lowStockThreshold != null ? formatQty(v.lowStockThreshold!) : '';

        rows.add([
          categoryName,
          p.name,
          p.unit,
          v.name,
          v.price,
          v.costPrice,
          v.barcode ?? '',
          v.sku ?? '',
          variantStock,
          lowThreshold,
        ]);
      }
    }

    return csv.encode(rows);
  }

  /// Mem-parsing isi file CSV dan menyimpannya secara atomik ke database.
  Future<CsvImportResult> importProductsFromCsv({
    required String csvString,
    required ProductRepository productRepo,
  }) async {
    final trimmed = csvString.trim();
    if (trimmed.isEmpty) {
      return const CsvImportResult(
        totalRows: 0,
        importedCount: 0,
        updatedCount: 0,
        errors: ['File CSV kosong'],
      );
    }

    final rawRows = csv.decode(trimmed);
    if (rawRows.length <= 1) {
      return const CsvImportResult(
        totalRows: 0,
        importedCount: 0,
        updatedCount: 0,
        errors: ['File CSV hanya berisi baris header tanpa data produk'],
      );
    }

    // Identifikasi indeks kolom berdasarkan baris pertama (header)
    final headerRow = rawRows.first.map((e) => e.toString().toLowerCase().trim()).toList();

    int idxCategory = headerRow.indexWhere((h) => h.contains('kategori'));
    int idxName = headerRow.indexWhere((h) => h.contains('nama') && !h.contains('varian'));
    if (idxName == -1) idxName = headerRow.indexWhere((h) => h.contains('produk'));
    int idxUnit = headerRow.indexWhere((h) => h.contains('satuan') || h.contains('unit'));
    int idxVariant = headerRow.indexWhere((h) => h.contains('varian'));
    int idxPrice = headerRow.indexWhere((h) => h.contains('jual') || h.contains('harga'));
    int idxCost = headerRow.indexWhere((h) => h.contains('modal') || h.contains('hpp'));
    int idxBarcode = headerRow.indexWhere((h) => h.contains('barcode'));
    int idxSku = headerRow.indexWhere((h) => h.contains('sku'));
    int idxStock = headerRow.indexWhere((h) => h.contains('stok') && !h.contains('batas') && !h.contains('menipis'));
    int idxThreshold = headerRow.indexWhere((h) => h.contains('batas') || h.contains('menipis') || h.contains('threshold'));

    if (idxName == -1) {
      return const CsvImportResult(
        totalRows: 0,
        importedCount: 0,
        updatedCount: 0,
        errors: ['Kolom "Nama Produk" wajib ada pada header CSV'],
      );
    }

    // Cache kategori yang sudah ada
    final existingCats = await productRepo.getCategories();
    final catMap = <String, String>{};
    for (final c in existingCats) {
      catMap[c.name.toLowerCase().trim()] = c.id;
    }

    int importedCount = 0;
    int updatedCount = 0;
    final errors = <String>[];

    // Iterasi baris data (mulai baris index 1)
    for (int i = 1; i < rawRows.length; i++) {
      final row = rawRows[i];
      if (row.isEmpty || row.every((c) => c.toString().trim().isEmpty)) {
        continue;
      }

      try {
        final productName = idxName < row.length ? row[idxName].toString().trim() : '';
        if (productName.isEmpty) {
          errors.add('Baris ${i + 1}: Nama produk kosong dilewati.');
          continue;
        }

        final categoryName = (idxCategory != -1 && idxCategory < row.length)
            ? row[idxCategory].toString().trim()
            : '';
        String? categoryId;
        if (categoryName.isNotEmpty) {
          final key = categoryName.toLowerCase();
          if (catMap.containsKey(key)) {
            categoryId = catMap[key];
          } else {
            final newCat = await productRepo.createCategory(name: categoryName);
            catMap[key] = newCat.id;
            categoryId = newCat.id;
          }
        }

        final unit = (idxUnit != -1 && idxUnit < row.length && row[idxUnit].toString().trim().isNotEmpty)
            ? row[idxUnit].toString().trim()
            : 'pcs';

        final variantName = (idxVariant != -1 && idxVariant < row.length && row[idxVariant].toString().trim().isNotEmpty)
            ? row[idxVariant].toString().trim()
            : 'Standar';

        final priceStr = idxPrice != -1 && idxPrice < row.length ? row[idxPrice].toString() : '0';
        final price = parseRupiah(priceStr);

        final costStr = idxCost != -1 && idxCost < row.length ? row[idxCost].toString() : '0';
        final costPrice = parseRupiah(costStr);

        final barcode = (idxBarcode != -1 && idxBarcode < row.length)
            ? row[idxBarcode].toString().trim()
            : null;

        final sku = (idxSku != -1 && idxSku < row.length)
            ? row[idxSku].toString().trim()
            : null;

        final stockStr = idxStock != -1 && idxStock < row.length ? row[idxStock].toString() : '0';
        final stockQty = parseQty(stockStr);

        final threshStr = idxThreshold != -1 && idxThreshold < row.length ? row[idxThreshold].toString() : '';
        final thresholdQty = threshStr.isNotEmpty ? parseQty(threshStr) : null;

        // Cari apakah produk sudah ada berdasarkan nama
        final existingProducts = await productRepo.watchProducts(searchQuery: productName).first;
        ProductWithDetails? existingProduct;
        for (final p in existingProducts) {
          if (p.name.toLowerCase() == productName.toLowerCase()) {
            existingProduct = p;
            break;
          }
        }

        if (existingProduct != null) {
          // Produk sudah ada: periksa apakah varian ini sudah ada
          ProductVariantWithStock? existingVariant;
          for (final v in existingProduct.variants) {
            if (v.name.toLowerCase() == variantName.toLowerCase()) {
              existingVariant = v;
              break;
            }
          }

          if (existingVariant != null) {
            // Update varian
            await productRepo.updateProduct(
              id: existingProduct.id,
              name: productName,
              categoryId: categoryId ?? existingProduct.categoryId,
              unit: unit,
              variants: [
                UpdateProductVariantParam(
                  id: existingVariant.id,
                  name: variantName,
                  price: price > 0 ? price : existingVariant.price,
                  costPrice: costPrice > 0 ? costPrice : existingVariant.costPrice,
                  barcode: barcode ?? existingVariant.barcode,
                  sku: sku ?? existingVariant.sku,
                  lowStockThreshold: thresholdQty ?? existingVariant.lowStockThreshold,
                ),
              ],
            );
            updatedCount++;
          } else {
            // Tambah varian baru ke produk yang ada
            await productRepo.updateProduct(
              id: existingProduct.id,
              name: productName,
              categoryId: categoryId ?? existingProduct.categoryId,
              unit: unit,
              variants: [
                ...existingProduct.variants.map((v) => UpdateProductVariantParam(
                      id: v.id,
                      name: v.name,
                      price: v.price,
                      costPrice: v.costPrice,
                      barcode: v.barcode,
                      sku: v.sku,
                      lowStockThreshold: v.lowStockThreshold,
                    )),
                UpdateProductVariantParam(
                  name: variantName,
                  price: price,
                  costPrice: costPrice,
                  barcode: barcode,
                  sku: sku,
                  lowStockThreshold: thresholdQty,
                ),
              ],
            );
            importedCount++;
          }
        } else {
          // Buat produk baru
          await productRepo.createProduct(
            name: productName,
            categoryId: categoryId,
            unit: unit,
            variants: [
              CreateProductVariantParam(
                name: variantName,
                price: price,
                costPrice: costPrice,
                barcode: barcode,
                sku: sku,
                initialStock: stockQty,
                lowStockThreshold: thresholdQty,
              ),
            ],
          );
          importedCount++;
        }
      } catch (e) {
        errors.add('Baris ${i + 1}: Gagal memproses baris ($e)');
      }
    }

    return CsvImportResult(
      totalRows: rawRows.length - 1,
      importedCount: importedCount,
      updatedCount: updatedCount,
      errors: errors,
    );
  }

  /// Membagikan file CSV produk via Share Sheet.
  Future<void> shareCsvFile({
    required String csvContent,
    String filename = 'produk_kasirku.csv',
  }) async {
    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/$filename');
    await file.writeAsString(csvContent, flush: true);

    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'Ekspor Produk Kasirku',
      subject: 'Ekspor Katalog Produk Kasirku',
    );
  }
}
