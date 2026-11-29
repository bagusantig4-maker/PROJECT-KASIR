import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/product_repository.dart';

void main() {
  late AppDatabase db;
  late ProductRepository repo;

  setUp(() {
    // Inisialisasi in-memory SQLite database khusus untuk unit testing
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = ProductRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  // ===========================================================================
  // 1. CRUD KATEGORI
  // ===========================================================================
  group('1. CRUD Kategori (Category)', () {
    test('1.1 Create, watch, dan urutan sortOrder kategori', () async {
      // Buat 3 kategori dengan urutan berbeda
      final catMinuman = await repo.createCategory(
        name: 'Minuman',
        sortOrder: 2,
        color: '#2196F3',
      );
      final catMakanan = await repo.createCategory(
        name: 'Makanan',
        sortOrder: 1,
        color: '#4CAF50',
      );
      final catSembako = await repo.createCategory(
        name: 'Sembako',
        sortOrder: 3,
        color: '#FF9800',
      );

      expect(catMinuman.name, 'Minuman');
      expect(catMinuman.sortOrder, 2);
      expect(catMinuman.color, '#2196F3');
      expect(catMinuman.deletedAt, isNull);

      // getCategories harus terurut sortOrder ASC: Makanan (1), Minuman (2), Sembako (3)
      final list = await repo.getCategories();
      expect(list.length, 3);
      expect(list[0].id, catMakanan.id);
      expect(list[0].name, 'Makanan');
      expect(list[1].id, catMinuman.id);
      expect(list[1].name, 'Minuman');
      expect(list[2].id, catSembako.id);
      expect(list[2].name, 'Sembako');

      // Verifikasi Stream watchCategories memancarkan daftar yang sama
      final streamCategories = await repo.watchCategories().first;
      expect(streamCategories.map((c) => c.name).toList(), [
        'Makanan',
        'Minuman',
        'Sembako',
      ]);
    });

    test('1.2 Update kategori', () async {
      final cat = await repo.createCategory(name: 'Snack', sortOrder: 5);

      await repo.updateCategory(
        id: cat.id,
        name: 'Snack & Makanan Ringan',
        sortOrder: 1,
        color: '#9C27B0',
      );

      final updated = await repo.getCategoryById(cat.id);
      expect(updated, isNotNull);
      expect(updated!.name, 'Snack & Makanan Ringan');
      expect(updated.sortOrder, 1);
      expect(updated.color, '#9C27B0');
    });

    test('1.3 Soft delete kategori', () async {
      final cat = await repo.createCategory(name: 'Elektronik');

      await repo.deleteCategory(cat.id);

      // Tidak muncul lagi di getCategories dan getCategoryById
      final activeList = await repo.getCategories();
      expect(activeList.any((c) => c.id == cat.id), isFalse);

      final deletedCat = await repo.getCategoryById(cat.id);
      expect(deletedCat, isNull);

      // Cek langsung di tabel database bahwa baris masih ada namun deletedAt terisi
      final rawRow = await (db.select(db.categories)
            ..where((tbl) => tbl.id.equals(cat.id)))
          .getSingle();
      expect(rawRow.deletedAt, isNotNull);
    });
  });

  // ===========================================================================
  // 2. PRODUK VARIAN TUNGGAL & STOK AWAL
  // ===========================================================================
  group('2. Produk Varian Tunggal & Mutasi Stok Awal', () {
    test('2.1 Buat produk varian standar dengan initialStock tercatat di mutasi', () async {
      final category = await repo.createCategory(name: 'Kopi');

      final product = await repo.createProduct(
        name: 'Kopi Susu Aren',
        categoryId: category.id,
        unit: 'cup',
        price: 18000,
        costPrice: 9000,
        barcode: '899000111',
        sku: 'KPS-01',
        initialStock: 25000, // 25 cup (25000 seperseribu)
        trackStock: true,
        lowStockThreshold: 5000, // 5 cup
      );

      expect(product.name, 'Kopi Susu Aren');
      expect(product.unit, 'cup');
      expect(product.category?.name, 'Kopi');
      expect(product.hasMultipleVariants, isFalse);
      expect(product.variants.length, 1);

      final variant = product.variants.first;
      expect(variant.name, 'Standar');
      expect(variant.price, 18000);
      expect(variant.costPrice, 9000);
      expect(variant.barcode, '899000111');
      expect(variant.sku, 'KPS-01');
      expect(variant.stock, 25000);
      expect(variant.trackStock, isTrue);
      expect(variant.lowStockThreshold, 5000);
      expect(variant.isLowStock, isFalse); // 25000 > 5000

      // Getters praktis pada ProductWithDetails
      expect(product.totalStock, 25000);
      expect(product.minPrice, 18000);
      expect(product.maxPrice, 18000);
      expect(product.isLowStock, isFalse);

      // Verifikasi entitas StockMutation tipe 'initial' tersimpan di SQLite
      final mutations = await repo.getStockHistory(variant.id);
      expect(mutations.length, 1);
      expect(mutations.first.type, StockMutationType.initial);
      expect(mutations.first.qty, 25000);
      expect(mutations.first.variantId, variant.id);
    });

    test('2.2 Buat produk tanpa initialStock (0) tidak membuat mutasi awal', () async {
      final product = await repo.createProduct(
        name: 'Es Teh Manis',
        price: 5000,
        costPrice: 2000,
        initialStock: 0,
      );

      expect(product.totalStock, 0);
      final mutations = await repo.getStockHistory(product.variants.first.id);
      expect(mutations.isEmpty, isTrue);
    });
  });

  // ===========================================================================
  // 3. PRODUK MULTI-VARIAN & HARGA GROSIR (PRICE TIER)
  // ===========================================================================
  group('3. Produk Multi-Varian & Harga Grosir', () {
    test('3.1 Produk multi-varian dengan tier harga grosir dan kalkulasi stok/harga', () async {
      final product = await repo.createProduct(
        name: 'Kaos Polos Katun',
        unit: 'pcs',
        variants: [
          const CreateProductVariantParam(
            name: 'Ukuran S',
            price: 50000,
            costPrice: 30000,
            sku: 'KOS-S',
            barcode: '8991001',
            initialStock: 10000, // 10 pcs
            lowStockThreshold: 3000,
          ),
          const CreateProductVariantParam(
            name: 'Ukuran M',
            price: 55000,
            costPrice: 32000,
            sku: 'KOS-M',
            barcode: '8991002',
            initialStock: 15000, // 15 pcs
            priceTiers: [
              CreatePriceTierParam(minQty: 6000, price: 50000), // Beli >= 6 pcs: Rp50.000
              CreatePriceTierParam(minQty: 12000, price: 45000), // Beli >= 12 pcs: Rp45.000
            ],
          ),
          const CreateProductVariantParam(
            name: 'Ukuran XL',
            price: 65000,
            costPrice: 38000,
            sku: 'KOS-XL',
            barcode: '8991003',
            initialStock: 2000, // 2 pcs
            lowStockThreshold: 5000, // ambang 5 pcs, stok 2 pcs -> isLowStock true
          ),
        ],
      );

      expect(product.hasMultipleVariants, isTrue);
      expect(product.variants.length, 3);

      // Verifikasi kalkulasi agregat
      expect(product.totalStock, 27000); // 10000 + 15000 + 2000
      expect(product.minPrice, 50000); // Min dari 50000, 55000, 65000
      expect(product.maxPrice, 65000); // Max dari 50000, 55000, 65000
      expect(product.isLowStock, isTrue); // Varian XL stoknya 2000 <= 5000

      // Verifikasi harga bertingkat pada varian M
      final variantM = product.variants.firstWhere((v) => v.name == 'Ukuran M');
      expect(variantM.priceTiers.length, 2);
      expect(variantM.priceTiers[0].minQty, 6000);
      expect(variantM.priceTiers[0].price, 50000);
      expect(variantM.priceTiers[1].minQty, 12000);
      expect(variantM.priceTiers[1].price, 45000);

      // Verifikasi varian XL isLowStock true sedangkan varian S isLowStock false
      final variantS = product.variants.firstWhere((v) => v.name == 'Ukuran S');
      expect(variantS.isLowStock, isFalse); // 10000 > 3000
      final variantXL = product.variants.firstWhere((v) => v.name == 'Ukuran XL');
      expect(variantXL.isLowStock, isTrue); // 2000 <= 5000
    });
  });

  // ===========================================================================
  // 4. PENCARIAN PRODUK BERDASARKAN BARCODE & NAMA (SEARCH & FILTER)
  // ===========================================================================
  group('4. Pencarian Produk & Filter', () {
    late String catMinumanId;
    late String catMakananId;

    setUp(() async {
      final c1 = await repo.createCategory(name: 'Minuman Segar');
      final c2 = await repo.createCategory(name: 'Makanan Ringan');
      catMinumanId = c1.id;
      catMakananId = c2.id;

      // Produk 1: Teh Botol Sosro
      await repo.createProduct(
        name: 'Teh Botol Sosro',
        categoryId: catMinumanId,
        price: 4000,
        barcode: '8999999111',
        sku: 'TBS-01',
        initialStock: 20000,
      );

      // Produk 2: Teh Kotak Ultra
      await repo.createProduct(
        name: 'Teh Kotak Ultra',
        categoryId: catMinumanId,
        price: 5000,
        barcode: '8999999222',
        sku: 'TKU-02',
        initialStock: 15000,
      );

      // Produk 3: Keripik Singkong Balado
      await repo.createProduct(
        name: 'Keripik Singkong Balado',
        categoryId: catMakananId,
        price: 12000,
        barcode: '8999999333',
        sku: 'KSB-03',
        initialStock: 10000,
      );
    });

    test('4.1 getVariantByBarcode menemukan varian dan stok dengan tepat', () async {
      final variantWithStock = await repo.getVariantByBarcode('8999999111');
      expect(variantWithStock, isNotNull);
      expect(variantWithStock!.barcode, '8999999111');
      expect(variantWithStock.price, 4000);
      expect(variantWithStock.stock, 20000);

      // Barcode tidak dikenal menghasilkan null
      final notFound = await repo.getVariantByBarcode('9999999999');
      expect(notFound, isNull);
    });

    test('4.2 getProductByBarcode menemukan produk lengkap berdasarkan barcode', () async {
      final product = await repo.getProductByBarcode('8999999222');
      expect(product, isNotNull);
      expect(product!.name, 'Teh Kotak Ultra');
      expect(product.category?.name, 'Minuman Segar');
    });

    test('4.3 Pencarian nama produk (case-insensitive & partial)', () async {
      final results = await repo.getProducts(searchQuery: 'teh');
      expect(results.length, 2);
      expect(results.map((p) => p.name).toSet(), {
        'Teh Botol Sosro',
        'Teh Kotak Ultra',
      });

      final singkong = await repo.getProducts(searchQuery: 'SINGKONG');
      expect(singkong.length, 1);
      expect(singkong.first.name, 'Keripik Singkong Balado');
    });

    test('4.4 Pencarian dengan barcode atau SKU dalam searchQuery', () async {
      final byBarcode = await repo.getProducts(searchQuery: '8999999333');
      expect(byBarcode.length, 1);
      expect(byBarcode.first.name, 'Keripik Singkong Balado');

      final bySku = await repo.getProducts(searchQuery: 'TBS-01');
      expect(bySku.length, 1);
      expect(bySku.first.name, 'Teh Botol Sosro');
    });

    test('4.5 Filter berdasarkan categoryId', () async {
      final drinks = await repo.getProducts(categoryId: catMinumanId);
      expect(drinks.length, 2);

      final snacks = await repo.getProducts(categoryId: catMakananId);
      expect(snacks.length, 1);
      expect(snacks.first.name, 'Keripik Singkong Balado');
    });
  });

  // ===========================================================================
  // 5. PENYESUAIAN STOK (ADJUST STOCK)
  // ===========================================================================
  group('5. Penyesuaian Stok (adjustStock) & Riwayat', () {
    test('5.1 Penyesuaian stok dengan restock dan damage memperbarui total stok', () async {
      final product = await repo.createProduct(
        name: 'Susu UHT Full Cream',
        price: 18000,
        initialStock: 10000, // 10 pcs
      );

      final variantId = product.variants.first.id;
      expect(await repo.getVariantStock(variantId), 10000);

      // 1. Restock +25 pcs (25000 seperseribu)
      final restockMutation = await repo.adjustStock(
        variantId: variantId,
        qtyDelta: 25000,
        type: StockMutationType.restock,
        note: 'Restock mingguan dari supplier',
      );
      expect(restockMutation.type, StockMutationType.restock);
      expect(restockMutation.qty, 25000);

      // Verifikasi stok bertambah jadi 35000
      expect(await repo.getVariantStock(variantId), 35000);

      // 2. Damage (pecah/rusak) -3 pcs (-3000 seperseribu)
      final damageMutation = await repo.adjustStock(
        variantId: variantId,
        qtyDelta: -3000,
        type: StockMutationType.damage,
        note: 'Pecah saat penurunan barang',
      );
      expect(damageMutation.type, StockMutationType.damage);
      expect(damageMutation.qty, -3000);

      // Verifikasi total stok terupdate jadi 32000
      expect(await repo.getVariantStock(variantId), 32000);

      // Verifikasi ProductWithDetails juga mencerminkan stok terbaru
      final updatedProduct = await repo.getProductById(product.id);
      expect(updatedProduct!.totalStock, 32000);

      // Verifikasi riwayat mutasi lengkap (initial, restock, damage)
      final history = await repo.getStockHistory(variantId);
      expect(history.length, 3);
      expect(history.map((m) => m.type).toList(), [
        StockMutationType.damage,
        StockMutationType.restock,
        StockMutationType.initial,
      ]);
    });

    test('5.2 Stream watchVariantStock memancarkan update stok saat mutasi terjadi', () async {
      final product = await repo.createProduct(
        name: 'Roti Tawar',
        price: 15000,
        initialStock: 5000,
      );
      final variantId = product.variants.first.id;

      final stockStream = repo.watchVariantStock(variantId);

      expect(
        stockStream,
        emitsInOrder([
          5000, // nilai awal
          15000, // setelah restock +10000
          12000, // setelah damage -3000
        ]),
      );

      // Beri sedikit jeda mikrotask agar stream listener aktif
      await Future<void>.delayed(Duration.zero);

      await repo.adjustStock(
        variantId: variantId,
        qtyDelta: 10000,
        type: StockMutationType.restock,
      );

      await repo.adjustStock(
        variantId: variantId,
        qtyDelta: -3000,
        type: StockMutationType.damage,
      );
    });
  });

  // ===========================================================================
  // 6. SOFT DELETE & UPDATE PRODUK
  // ===========================================================================
  group('6. Soft Delete & Update Produk', () {
    test('6.1 Soft delete produk menyembunyikan produk dan varian dari watch/get', () async {
      final product = await repo.createProduct(
        name: 'Biskuit Cokelat',
        price: 8000,
        barcode: '899777111',
        initialStock: 10000,
      );

      final variantId = product.variants.first.id;

      // Pastikan ada sebelum dihapus
      expect(await repo.getProductById(product.id), isNotNull);
      expect(await repo.getVariantByBarcode('899777111'), isNotNull);

      // Jalankan soft delete
      await repo.deleteProduct(product.id);

      // 1. getProductById mengembalikan null
      expect(await repo.getProductById(product.id), isNull);

      // 2. getProducts & watchProducts tidak menampilkan produk tersebut
      final products = await repo.getProducts();
      expect(products.any((p) => p.id == product.id), isFalse);

      final watchedProducts = await repo.watchProducts().first;
      expect(watchedProducts.any((p) => p.id == product.id), isFalse);

      // 3. getVariantByBarcode mengembalikan null
      expect(await repo.getVariantByBarcode('899777111'), isNull);

      // 4. Baris di SQLite tetap ada untuk audit / sync masa depan
      final rawProduct = await (db.select(db.products)
            ..where((tbl) => tbl.id.equals(product.id)))
          .getSingle();
      expect(rawProduct.deletedAt, isNotNull);

      final rawVariant = await (db.select(db.productVariants)
            ..where((tbl) => tbl.id.equals(variantId)))
          .getSingle();
      expect(rawVariant.deletedAt, isNotNull);
    });

    test('6.2 Update informasi produk dan varian secara atomik', () async {
      final product = await repo.createProduct(
        name: 'Kopi Hitam',
        price: 4000,
        costPrice: 2000,
        barcode: '899888111',
      );

      // Update harga jual dan nama produk
      await repo.updateProduct(
        id: product.id,
        name: 'Kopi Hitam Tubruk Mantap',
        price: 5000,
        costPrice: 2500,
        barcode: '899888999',
      );

      final updated = await repo.getProductById(product.id);
      expect(updated, isNotNull);
      expect(updated!.name, 'Kopi Hitam Tubruk Mantap');
      expect(updated.variants.first.price, 5000);
      expect(updated.variants.first.costPrice, 2500);
      expect(updated.variants.first.barcode, '899888999');
      expect(updated.minPrice, 5000);
    });

    test('6.3 Update multi-varian: update varian eksis, tambah varian baru, hapus varian lama', () async {
      final initialProduct = await repo.createProduct(
        name: 'Kemeja Batik',
        variants: [
          const CreateProductVariantParam(
            name: 'Ukuran M',
            price: 150000,
          ),
          const CreateProductVariantParam(
            name: 'Ukuran L',
            price: 160000,
          ),
        ],
      );

      final vM = initialProduct.variants.firstWhere((v) => v.name == 'Ukuran M');
      // final vL = initialProduct.variants.firstWhere((v) => v.name == 'Ukuran L');

      // Update: perbarui vM, hapus vL (tidak disertakan), dan tambahkan varian baru XL
      await repo.updateProduct(
        id: initialProduct.id,
        name: 'Kemeja Batik Premium',
        variants: [
          UpdateProductVariantParam(
            id: vM.id, // Update yang sudah ada
            name: 'Ukuran M (Slimfit)',
            price: 155000,
          ),
          const UpdateProductVariantParam(
            id: null, // Tambah varian baru
            name: 'Ukuran XL',
            price: 175000,
          ),
        ],
      );

      final updated = await repo.getProductById(initialProduct.id);
      expect(updated, isNotNull);
      expect(updated!.name, 'Kemeja Batik Premium');
      expect(updated.variants.length, 2);

      final updatedNames = updated.variants.map((v) => v.name).toList();
      expect(updatedNames, contains('Ukuran M (Slimfit)'));
      expect(updatedNames, contains('Ukuran XL'));
      expect(updatedNames.contains('Ukuran L'), isFalse);
    });
  });
}
