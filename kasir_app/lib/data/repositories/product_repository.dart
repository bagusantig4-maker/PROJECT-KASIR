import 'package:drift/drift.dart';
import 'package:kasirku/data/db/database.dart';

/// DTO untuk varian produk yang memuat informasi stok terhitung dan harga grosir.
class ProductVariantWithStock {
  final ProductVariant variant;
  final int stock; // integer seperseribu (1000 = 1 unit), dihitung dari SUM(StockMutations.qty)
  final List<PriceTier> priceTiers;

  const ProductVariantWithStock({
    required this.variant,
    required this.stock,
    this.priceTiers = const [],
  });

  /// ID varian
  String get id => variant.id;

  /// Nama varian (contoh: "Standar", "Dingin", "1 Liter")
  String get name => variant.name;

  /// Harga jual dalam integer rupiah
  int get price => variant.price;

  /// Harga modal dalam integer rupiah
  int get costPrice => variant.costPrice;

  /// Kode SKU varian
  String? get sku => variant.sku;

  /// Barcode varian
  String? get barcode => variant.barcode;

  /// Apakah varian ini melacak stok
  bool get trackStock => variant.trackStock;

  /// Batas stok menipis (dalam satuan seperseribu)
  int? get lowStockThreshold => variant.lowStockThreshold;

  /// Status aktif varian
  bool get isActive => variant.isActive;

  /// Apakah stok varian berada pada atau di bawah batas ambang menipis
  bool get isLowStock {
    if (!variant.trackStock) return false;
    final threshold = variant.lowStockThreshold;
    if (threshold == null) return false;
    return stock <= threshold;
  }
}

/// DTO representasi lengkap produk beserta kategori, seluruh varian, stok, dan harga grosir.
class ProductWithDetails {
  final Product product;
  final Category? category;
  final List<ProductVariantWithStock> variants;

  const ProductWithDetails({
    required this.product,
    this.category,
    required this.variants,
  });

  /// ID produk
  String get id => product.id;

  /// Nama produk
  String get name => product.name;

  /// Satuan produk (pcs, kg, porsi, botol, dll.)
  String get unit => product.unit;

  /// Path foto lokal produk (jika ada)
  String? get photoPath => product.photoPath;

  /// Status aktif produk
  bool get isActive => product.isActive;

  /// ID kategori produk
  String? get categoryId => product.categoryId;

  /// Apakah produk memiliki lebih dari satu varian
  bool get hasMultipleVariants => variants.length > 1;

  /// Total stok dari semua varian produk (dalam satuan seperseribu)
  int get totalStock => variants.fold(0, (sum, v) => sum + v.stock);

  /// Harga jual terendah dari seluruh varian produk
  int get minPrice {
    if (variants.isEmpty) return 0;
    return variants.map((v) => v.variant.price).reduce((a, b) => a < b ? a : b);
  }

  /// Harga jual tertinggi dari seluruh varian produk
  int get maxPrice {
    if (variants.isEmpty) return 0;
    return variants.map((v) => v.variant.price).reduce((a, b) => a > b ? a : b);
  }

  /// Menandakan apakah ada varian dari produk ini yang stoknya menipis
  bool get isLowStock => variants.any((v) => v.isLowStock);

  ProductWithDetails copyWith({
    Product? product,
    Category? category,
    List<ProductVariantWithStock>? variants,
  }) {
    return ProductWithDetails(
      product: product ?? this.product,
      category: category ?? this.category,
      variants: variants ?? this.variants,
    );
  }
}

/// Parameter untuk pembuatan varian produk baru.
class CreateProductVariantParam {
  final String? id;
  final String name;
  final int price;
  final int costPrice;
  final String? sku;
  final String? barcode;
  final int initialStock; // dalam seperseribu (1000 = 1 unit)
  final bool trackStock;
  final int? lowStockThreshold;
  final bool isActive;
  final List<CreatePriceTierParam> priceTiers;

  const CreateProductVariantParam({
    this.id,
    this.name = 'Standar',
    required this.price,
    this.costPrice = 0,
    this.sku,
    this.barcode,
    this.initialStock = 0,
    this.trackStock = true,
    this.lowStockThreshold,
    this.isActive = true,
    this.priceTiers = const [],
  });
}

/// Parameter harga bertingkat / grosir.
class CreatePriceTierParam {
  final String? id;
  final int minQty; // dalam seperseribu (10000 = 10 pcs)
  final int price; // harga satuan rupiah saat qty >= minQty

  const CreatePriceTierParam({
    this.id,
    required this.minQty,
    required this.price,
  });
}

/// Parameter untuk memperbarui varian produk yang ada atau menambahkan varian baru.
class UpdateProductVariantParam {
  final String? id; // jika null, akan diinsert sebagai varian baru
  final String name;
  final int price;
  final int costPrice;
  final String? sku;
  final String? barcode;
  final bool trackStock;
  final int? lowStockThreshold;
  final bool isActive;
  final List<CreatePriceTierParam> priceTiers;

  const UpdateProductVariantParam({
    this.id,
    required this.name,
    required this.price,
    this.costPrice = 0,
    this.sku,
    this.barcode,
    this.trackStock = true,
    this.lowStockThreshold,
    this.isActive = true,
    this.priceTiers = const [],
  });
}

/// Lapisan Repository & DAO untuk Manajemen Produk, Varian, Kategori, dan Stok Kasirku.
class ProductRepository {
  final AppDatabase db;

  ProductRepository(this.db);

  // ===========================================================================
  // 1. MANAJEMEN KATEGORI (CATEGORY CRUD)
  // ===========================================================================

  /// Mengamati daftar kategori aktif (tidak dihapus), diurutkan berdasarkan sortOrder ASC, name ASC.
  Stream<List<Category>> watchCategories() {
    final query = db.select(db.categories)
      ..where((tbl) => tbl.deletedAt.isNull())
      ..orderBy([
        (tbl) => OrderingTerm(expression: tbl.sortOrder, mode: OrderingMode.asc),
        (tbl) => OrderingTerm(expression: tbl.name, mode: OrderingMode.asc),
      ]);
    return query.watch();
  }

  /// Mengambil seluruh kategori aktif secara sekali baca.
  Future<List<Category>> getCategories() async {
    final query = db.select(db.categories)
      ..where((tbl) => tbl.deletedAt.isNull())
      ..orderBy([
        (tbl) => OrderingTerm(expression: tbl.sortOrder, mode: OrderingMode.asc),
        (tbl) => OrderingTerm(expression: tbl.name, mode: OrderingMode.asc),
      ]);
    return query.get();
  }

  /// Mengambil kategori berdasarkan ID.
  Future<Category?> getCategoryById(String id) async {
    final query = db.select(db.categories)
      ..where((tbl) => tbl.id.equals(id) & tbl.deletedAt.isNull());
    return query.getSingleOrNull();
  }

  /// Membuat kategori baru.
  Future<Category> createCategory({
    String? id,
    required String name,
    int sortOrder = 0,
    String? color,
  }) async {
    final now = DateTime.now();
    final catId = id ?? generateId();
    final companion = CategoriesCompanion.insert(
      id: Value(catId),
      name: name.trim(),
      sortOrder: Value(sortOrder),
      color: Value(color),
      createdAt: Value(now),
      updatedAt: Value(now),
    );
    await db.into(db.categories).insert(companion);
    return (await (db.select(db.categories)..where((tbl) => tbl.id.equals(catId))).getSingle());
  }

  /// Memperbarui informasi kategori.
  Future<void> updateCategory({
    required String id,
    required String name,
    int? sortOrder,
    String? color,
  }) async {
    final now = DateTime.now();
    await (db.update(db.categories)..where((tbl) => tbl.id.equals(id))).write(
      CategoriesCompanion(
        name: Value(name.trim()),
        sortOrder: sortOrder != null ? Value(sortOrder) : const Value.absent(),
        color: Value(color),
        updatedAt: Value(now),
      ),
    );
  }

  /// Soft delete kategori (`deletedAt = DateTime.now()`).
  Future<void> deleteCategory(String id) async {
    final now = DateTime.now();
    await (db.update(db.categories)..where((tbl) => tbl.id.equals(id))).write(
      CategoriesCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  // ===========================================================================
  // 2. QUERY & PENCARIAN PRODUK
  // ===========================================================================

  /// Mengamati daftar produk lengkap secara reaktif via Stream Drift.
  /// Otomatis memicu pembaruan saat data produk, varian, kategori, harga grosir, atau mutasi stok berubah.
  Stream<List<ProductWithDetails>> watchProducts({
    String? categoryId,
    String? searchQuery,
    bool activeOnly = true,
  }) async* {
    final updates = db.tableUpdates(
      TableUpdateQuery.onAllTables([
        db.products,
        db.productVariants,
        db.priceTiers,
        db.stockMutations,
        db.categories,
      ]),
    );

    yield await getProducts(
      categoryId: categoryId,
      searchQuery: searchQuery,
      activeOnly: activeOnly,
    );

    await for (final _ in updates) {
      yield await getProducts(
        categoryId: categoryId,
        searchQuery: searchQuery,
        activeOnly: activeOnly,
      );
    }
  }

  /// Mengambil daftar produk lengkap berdasarkan kriteria filter.
  Future<List<ProductWithDetails>> getProducts({
    String? categoryId,
    String? searchQuery,
    bool activeOnly = true,
  }) async {
    final productQuery = db.select(db.products)
      ..where((tbl) =>
          tbl.deletedAt.isNull() &
          tbl.id.equals('product_custom_manual_item').not());

    if (activeOnly) {
      productQuery.where((tbl) => tbl.isActive.equals(true));
    }

    if (categoryId != null && categoryId.isNotEmpty) {
      productQuery.where((tbl) => tbl.categoryId.equals(categoryId));
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = '%${searchQuery.trim().toLowerCase()}%';
      final matchingVariantQuery = db.selectOnly(db.productVariants, distinct: true)
        ..addColumns([db.productVariants.productId])
        ..where(
          db.productVariants.deletedAt.isNull() &
              (db.productVariants.name.lower().like(q) |
                  db.productVariants.barcode.lower().like(q) |
                  db.productVariants.sku.lower().like(q)),
        );
      if (activeOnly) {
        matchingVariantQuery.where(db.productVariants.isActive.equals(true));
      }

      final variantProductIds = (await matchingVariantQuery.get())
          .map((row) => row.read(db.productVariants.productId))
          .whereType<String>()
          .toSet();

      productQuery.where((tbl) =>
          tbl.name.lower().like(q) | tbl.id.isIn(variantProductIds));
    }

    productQuery.orderBy([
      (tbl) => OrderingTerm(expression: tbl.name, mode: OrderingMode.asc),
    ]);

    final productList = await productQuery.get();
    if (productList.isEmpty) {
      return [];
    }

    final productIds = productList.map((p) => p.id).toList();

    // 1. Ambil relasi kategori
    final categoryIds = productList
        .map((p) => p.categoryId)
        .whereType<String>()
        .toSet();

    final categoryMap = <String, Category>{};
    if (categoryIds.isNotEmpty) {
      final cats = await (db.select(db.categories)
            ..where((tbl) => tbl.id.isIn(categoryIds) & tbl.deletedAt.isNull()))
          .get();
      for (final c in cats) {
        categoryMap[c.id] = c;
      }
    }

    // 2. Ambil seluruh varian produk
    final variantQuery = db.select(db.productVariants)
      ..where((tbl) => tbl.productId.isIn(productIds) & tbl.deletedAt.isNull());
    if (activeOnly) {
      variantQuery.where((tbl) => tbl.isActive.equals(true));
    }
    variantQuery.orderBy([
      (tbl) => OrderingTerm(expression: tbl.name, mode: OrderingMode.asc),
    ]);
    final variantList = await variantQuery.get();

    // 3. Ambil seluruh harga grosir (price tiers)
    final variantIds = variantList.map((v) => v.id).toList();
    final priceTiersMap = <String, List<PriceTier>>{};
    if (variantIds.isNotEmpty) {
      final tiers = await (db.select(db.priceTiers)
            ..where((tbl) => tbl.variantId.isIn(variantIds) & tbl.deletedAt.isNull())
            ..orderBy([
              (tbl) =>
                  OrderingTerm(expression: tbl.minQty, mode: OrderingMode.asc),
            ]))
          .get();
      for (final pt in tiers) {
        priceTiersMap.putIfAbsent(pt.variantId, () => []).add(pt);
      }
    }

    // 4. Hitung stok masing-masing varian dari SUM(stock_mutations.qty)
    final stockMap = <String, int>{};
    if (variantIds.isNotEmpty) {
      final sumQty = db.stockMutations.qty.sum();
      final stockQuery = db.selectOnly(db.stockMutations)
        ..addColumns([db.stockMutations.variantId, sumQty])
        ..where(db.stockMutations.variantId.isIn(variantIds) &
            db.stockMutations.deletedAt.isNull())
        ..groupBy([db.stockMutations.variantId]);

      final rows = await stockQuery.get();
      for (final row in rows) {
        final vId = row.read(db.stockMutations.variantId);
        final total = row.read(sumQty) ?? 0;
        if (vId != null) {
          stockMap[vId] = total;
        }
      }
    }

    // Kelompokkan varian ke masing-masing produk
    final variantsByProduct = <String, List<ProductVariantWithStock>>{};
    for (final v in variantList) {
      final stock = stockMap[v.id] ?? 0;
      final tiers = priceTiersMap[v.id] ?? const [];
      variantsByProduct.putIfAbsent(v.productId, () => []).add(
        ProductVariantWithStock(
          variant: v,
          stock: stock,
          priceTiers: tiers,
        ),
      );
    }

    // Bangun daftar ProductWithDetails
    return productList.map((product) {
      return ProductWithDetails(
        product: product,
        category: categoryMap[product.categoryId],
        variants: variantsByProduct[product.id] ?? const [],
      );
    }).toList();
  }

  /// Mengambil satu produk lengkap berdasarkan ID produk.
  Future<ProductWithDetails?> getProductById(String id) async {
    final product = await (db.select(db.products)
          ..where((tbl) => tbl.id.equals(id) & tbl.deletedAt.isNull()))
        .getSingleOrNull();

    if (product == null) return null;

    Category? category;
    if (product.categoryId != null) {
      category = await (db.select(db.categories)
            ..where((tbl) =>
                tbl.id.equals(product.categoryId!) & tbl.deletedAt.isNull()))
          .getSingleOrNull();
    }

    final variants = await (db.select(db.productVariants)
          ..where((tbl) => tbl.productId.equals(product.id) & tbl.deletedAt.isNull())
          ..orderBy([(tbl) => OrderingTerm(expression: tbl.name, mode: OrderingMode.asc)]))
        .get();

    final variantWithStocks = <ProductVariantWithStock>[];
    for (final v in variants) {
      final stock = await getVariantStock(v.id);
      final tiers = await (db.select(db.priceTiers)
            ..where((tbl) => tbl.variantId.equals(v.id) & tbl.deletedAt.isNull())
            ..orderBy([(tbl) => OrderingTerm(expression: tbl.minQty, mode: OrderingMode.asc)]))
          .get();

      variantWithStocks.add(ProductVariantWithStock(
        variant: v,
        stock: stock,
        priceTiers: tiers,
      ));
    }

    return ProductWithDetails(
      product: product,
      category: category,
      variants: variantWithStocks,
    );
  }

  /// Mengambil varian produk berdasarkan barcode scanner.
  Future<ProductVariantWithStock?> getVariantByBarcode(String barcode) async {
    final variant = await (db.select(db.productVariants)
          ..where((tbl) => tbl.barcode.equals(barcode) & tbl.deletedAt.isNull())
          ..limit(1))
        .getSingleOrNull();

    if (variant == null) return null;

    final stock = await getVariantStock(variant.id);
    final tiers = await (db.select(db.priceTiers)
          ..where((tbl) => tbl.variantId.equals(variant.id) & tbl.deletedAt.isNull())
          ..orderBy([(tbl) => OrderingTerm(expression: tbl.minQty, mode: OrderingMode.asc)]))
        .get();

    return ProductVariantWithStock(
      variant: variant,
      stock: stock,
      priceTiers: tiers,
    );
  }

  /// Mengambil produk lengkap berdasarkan barcode variannya.
  Future<ProductWithDetails?> getProductByBarcode(String barcode) async {
    final variant = await (db.select(db.productVariants)
          ..where((tbl) => tbl.barcode.equals(barcode) & tbl.deletedAt.isNull())
          ..limit(1))
        .getSingleOrNull();

    if (variant == null) return null;
    return getProductById(variant.productId);
  }

  // ===========================================================================
  // 3. PEMBUATAN, UPDATE, & SOFT DELETE PRODUK
  // ===========================================================================

  /// Membuat produk baru secara atomik dalam satu `db.transaction`:
  /// 1. Insert tabel `products`.
  /// 2. Insert tabel `product_variants` (jika produk tunggal tanpa custom varian, buat default 'Standar').
  /// 3. Untuk setiap varian: jika `initialStock > 0`, insert entitas `StockMutations` bertipe `'initial'`.
  /// 4. Insert `PriceTiers` bila ada harga grosir yang didefinisikan.
  /// 5. Mengembalikan `ProductWithDetails`.
  Future<ProductWithDetails> createProduct({
    String? id,
    required String name,
    String? categoryId,
    String unit = 'pcs',
    String? photoPath,
    bool isActive = true,
    List<CreateProductVariantParam>? variants,
    // Parameter bantuan untuk produk tunggal (varian standar):
    int? price,
    int costPrice = 0,
    String? sku,
    String? barcode,
    int initialStock = 0,
    bool trackStock = true,
    int? lowStockThreshold,
    List<CreatePriceTierParam>? priceTiers,
  }) async {
    return await db.transaction(() async {
      final now = DateTime.now();
      final prodId = id ?? generateId();

      // 1. Insert Produk
      await db.into(db.products).insert(
        ProductsCompanion.insert(
          id: Value(prodId),
          name: name.trim(),
          categoryId: Value(categoryId),
          unit: Value(unit),
          photoPath: Value(photoPath),
          isActive: Value(isActive),
          createdAt: Value(now),
          updatedAt: Value(now),
        ),
      );

      // 2. Siapkan daftar varian
      final variantParams = (variants != null && variants.isNotEmpty)
          ? variants
          : [
              CreateProductVariantParam(
                name: 'Standar',
                price: price ?? 0,
                costPrice: costPrice,
                sku: sku,
                barcode: barcode,
                initialStock: initialStock,
                trackStock: trackStock,
                lowStockThreshold: lowStockThreshold,
                priceTiers: priceTiers ?? const [],
              ),
            ];

      // 3. Insert setiap varian, mutasi stok awal, dan harga bertingkat
      for (final vp in variantParams) {
        final vId = vp.id ?? generateId();
        await db.into(db.productVariants).insert(
          ProductVariantsCompanion.insert(
            id: Value(vId),
            productId: prodId,
            name: vp.name.trim(),
            price: vp.price,
            costPrice: Value(vp.costPrice),
            sku: Value(vp.sku),
            barcode: Value(vp.barcode),
            trackStock: Value(vp.trackStock),
            lowStockThreshold: Value(vp.lowStockThreshold),
            isActive: Value(vp.isActive),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );

        // Jika initialStock > 0, catat mutasi stok event-sourcing bertipe 'initial'
        if (vp.initialStock > 0) {
          await db.into(db.stockMutations).insert(
            StockMutationsCompanion.insert(
              id: Value(generateId()),
              variantId: vId,
              qty: vp.initialStock,
              type: StockMutationType.initial,
              note: const Value('Stok awal saat pembuatan produk'),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
        }

        // Insert harga bertingkat / harga grosir jika ada
        for (final pt in vp.priceTiers) {
          await db.into(db.priceTiers).insert(
            PriceTiersCompanion.insert(
              id: Value(pt.id ?? generateId()),
              variantId: vId,
              minQty: pt.minQty,
              price: pt.price,
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
        }
      }

      // 4. Ambil dan kembalikan ProductWithDetails yang baru terbentuk
      final createdProduct = await getProductById(prodId);
      return createdProduct!;
    });
  }

  /// Memperbarui informasi produk, varian, dan harga bertingkat secara atomik dalam `db.transaction`.
  Future<void> updateProduct({
    required String id,
    String? name,
    String? categoryId,
    bool setCategoryNull = false,
    String? unit,
    String? photoPath,
    bool setPhotoNull = false,
    bool? isActive,
    List<UpdateProductVariantParam>? variants,
    // Parameter bantuan untuk update produk tunggal tanpa merinci varian manual:
    int? price,
    int? costPrice,
    String? sku,
    String? barcode,
    bool? trackStock,
    int? lowStockThreshold,
    List<CreatePriceTierParam>? priceTiers,
  }) async {
    await db.transaction(() async {
      final now = DateTime.now();

      // 1. Update atribut utama produk
      final productCompanion = ProductsCompanion(
        name: name != null ? Value(name.trim()) : const Value.absent(),
        categoryId: setCategoryNull
            ? const Value(null)
            : (categoryId != null ? Value(categoryId) : const Value.absent()),
        unit: unit != null ? Value(unit) : const Value.absent(),
        photoPath: setPhotoNull
            ? const Value(null)
            : (photoPath != null ? Value(photoPath) : const Value.absent()),
        isActive: isActive != null ? Value(isActive) : const Value.absent(),
        updatedAt: Value(now),
      );

      await (db.update(db.products)..where((tbl) => tbl.id.equals(id)))
          .write(productCompanion);

      // 2. Update varian
      if (variants != null) {
        // Ambil varian aktif yang sudah ada di database
        final existingVariants = await (db.select(db.productVariants)
              ..where((tbl) => tbl.productId.equals(id) & tbl.deletedAt.isNull()))
            .get();
        final existingVariantIds = existingVariants.map((v) => v.id).toSet();

        final updatedVariantIds = variants
            .map((v) => v.id)
            .whereType<String>()
            .toSet();

        // Soft delete varian lama yang tidak lagi ada pada payload pembaruan
        final toDeleteVariantIds = existingVariantIds.difference(updatedVariantIds);
        if (toDeleteVariantIds.isNotEmpty) {
          await (db.update(db.productVariants)
                ..where((tbl) => tbl.id.isIn(toDeleteVariantIds)))
              .write(ProductVariantsCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
          ));

          await (db.update(db.priceTiers)
                ..where((tbl) => tbl.variantId.isIn(toDeleteVariantIds)))
              .write(PriceTiersCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
          ));
        }

        // Proses setiap varian yang diperbarui/ditambahkan
        for (final v in variants) {
          final vId = v.id;
          if (vId != null && existingVariantIds.contains(vId)) {
            // Update varian yang sudah ada
            await (db.update(db.productVariants)..where((tbl) => tbl.id.equals(vId)))
                .write(ProductVariantsCompanion(
              name: Value(v.name.trim()),
              price: Value(v.price),
              costPrice: Value(v.costPrice),
              sku: Value(v.sku),
              barcode: Value(v.barcode),
              trackStock: Value(v.trackStock),
              lowStockThreshold: Value(v.lowStockThreshold),
              isActive: Value(v.isActive),
              updatedAt: Value(now),
            ));

            // Soft delete harga grosir lama dan masukkan harga grosir baru
            await (db.update(db.priceTiers)
                  ..where((tbl) =>
                      tbl.variantId.equals(vId) & tbl.deletedAt.isNull()))
                .write(PriceTiersCompanion(
              deletedAt: Value(now),
              updatedAt: Value(now),
            ));

            for (final pt in v.priceTiers) {
              await db.into(db.priceTiers).insert(
                PriceTiersCompanion.insert(
                  id: Value(pt.id ?? generateId()),
                  variantId: vId,
                  minQty: pt.minQty,
                  price: pt.price,
                  createdAt: Value(now),
                  updatedAt: Value(now),
                ),
              );
            }
          } else {
            // Tambah varian baru
            final newVId = vId ?? generateId();
            await db.into(db.productVariants).insert(
              ProductVariantsCompanion.insert(
                id: Value(newVId),
                productId: id,
                name: v.name.trim(),
                price: v.price,
                costPrice: Value(v.costPrice),
                sku: Value(v.sku),
                barcode: Value(v.barcode),
                trackStock: Value(v.trackStock),
                lowStockThreshold: Value(v.lowStockThreshold),
                isActive: Value(v.isActive),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );

            for (final pt in v.priceTiers) {
              await db.into(db.priceTiers).insert(
                PriceTiersCompanion.insert(
                  id: Value(pt.id ?? generateId()),
                  variantId: newVId,
                  minQty: pt.minQty,
                  price: pt.price,
                  createdAt: Value(now),
                  updatedAt: Value(now),
                ),
              );
            }
          }
        }
      } else if (price != null ||
          costPrice != null ||
          sku != null ||
          barcode != null ||
          trackStock != null ||
          lowStockThreshold != null ||
          priceTiers != null) {
        // Mode update cepat varian default/pertama dari produk tunggal
        final firstVariant = await (db.select(db.productVariants)
              ..where((tbl) => tbl.productId.equals(id) & tbl.deletedAt.isNull())
              ..limit(1))
            .getSingleOrNull();

        if (firstVariant != null) {
          await (db.update(db.productVariants)
                ..where((tbl) => tbl.id.equals(firstVariant.id)))
              .write(ProductVariantsCompanion(
            price: price != null ? Value(price) : const Value.absent(),
            costPrice: costPrice != null ? Value(costPrice) : const Value.absent(),
            sku: sku != null ? Value(sku) : const Value.absent(),
            barcode: barcode != null ? Value(barcode) : const Value.absent(),
            trackStock: trackStock != null ? Value(trackStock) : const Value.absent(),
            lowStockThreshold: lowStockThreshold != null
                ? Value(lowStockThreshold)
                : const Value.absent(),
            updatedAt: Value(now),
          ));

          if (priceTiers != null) {
            await (db.update(db.priceTiers)
                  ..where((tbl) =>
                      tbl.variantId.equals(firstVariant.id) &
                      tbl.deletedAt.isNull()))
                .write(PriceTiersCompanion(
              deletedAt: Value(now),
              updatedAt: Value(now),
            ));

            for (final pt in priceTiers) {
              await db.into(db.priceTiers).insert(
                PriceTiersCompanion.insert(
                  id: Value(pt.id ?? generateId()),
                  variantId: firstVariant.id,
                  minQty: pt.minQty,
                  price: pt.price,
                  createdAt: Value(now),
                  updatedAt: Value(now),
                ),
              );
            }
          }
        }
      }
    });
  }

  /// Soft delete produk dan seluruh varian serta harga bertingkatnya (`deletedAt = DateTime.now()`).
  Future<void> deleteProduct(String id) async {
    await db.transaction(() async {
      final now = DateTime.now();

      // 1. Soft delete produk
      await (db.update(db.products)..where((tbl) => tbl.id.equals(id))).write(
        ProductsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );

      // 2. Soft delete seluruh varian milik produk tersebut
      final variants = await (db.select(db.productVariants)
            ..where((tbl) => tbl.productId.equals(id) & tbl.deletedAt.isNull()))
          .get();
      final variantIds = variants.map((v) => v.id).toList();

      if (variantIds.isNotEmpty) {
        await (db.update(db.productVariants)
              ..where((tbl) => tbl.id.isIn(variantIds)))
            .write(ProductVariantsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ));

        // 3. Soft delete seluruh harga grosir varian
        await (db.update(db.priceTiers)
              ..where((tbl) =>
                  tbl.variantId.isIn(variantIds) & tbl.deletedAt.isNull()))
            .write(PriceTiersCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ));
      }
    });
  }

  // ===========================================================================
  // 4. MANAJEMEN STOK & MUTASI STOK
  // ===========================================================================

  /// Menghitung akumulasi total stok saat ini dari SUM(stock_mutations.qty) untuk suatu varian.
  Future<int> getVariantStock(String variantId) async {
    final sumQty = db.stockMutations.qty.sum();
    final query = db.selectOnly(db.stockMutations)
      ..addColumns([sumQty])
      ..where(
        db.stockMutations.variantId.equals(variantId) &
            db.stockMutations.deletedAt.isNull(),
      );
    final row = await query.getSingle();
    return row.read(sumQty) ?? 0;
  }

  /// Mengamati stok suatu varian secara reaktif.
  Stream<int> watchVariantStock(String variantId) {
    final sumQty = db.stockMutations.qty.sum();
    final query = db.selectOnly(db.stockMutations)
      ..addColumns([sumQty])
      ..where(
        db.stockMutations.variantId.equals(variantId) &
            db.stockMutations.deletedAt.isNull(),
      );
    return query.watchSingle().map((row) => row.read(sumQty) ?? 0);
  }

  /// Menyesuaikan stok varian dengan mencatat mutasi stok baru (event-sourcing).
  /// [qtyDelta] bisa positif (restock, opname plus) atau negatif (damage, opname minus).
  /// [type] menggunakan tipe mutasi seperti: 'restock', 'opname', 'damage', 'sale', 'void'.
  Future<StockMutation> adjustStock({
    required String variantId,
    required int qtyDelta,
    required String type,
    String? note,
    String? refId,
  }) async {
    final now = DateTime.now();
    final mutationId = generateId();
    final companion = StockMutationsCompanion.insert(
      id: Value(mutationId),
      variantId: variantId,
      qty: qtyDelta,
      type: type,
      refId: Value(refId),
      note: Value(note),
      createdAt: Value(now),
      updatedAt: Value(now),
    );
    await db.into(db.stockMutations).insert(companion);
    return (await (db.select(db.stockMutations)
          ..where((tbl) => tbl.id.equals(mutationId)))
        .getSingle());
  }

  /// Mengambil riwayat mutasi stok untuk suatu varian produk terurut kronologis terbaru.
  Future<List<StockMutation>> getStockHistory(String variantId) async {
    final query = db.select(db.stockMutations)
      ..where((tbl) =>
          tbl.variantId.equals(variantId) & tbl.deletedAt.isNull())
      ..orderBy([
        (tbl) =>
            OrderingTerm(expression: tbl.createdAt, mode: OrderingMode.desc),
        (tbl) =>
            OrderingTerm(expression: tbl.id, mode: OrderingMode.desc),
      ]);
    return query.get();
  }

  /// Mengambil atau membuat entitas produk/varian umum untuk 'Item Bebas / Custom'
  /// (misalnya barang titipan, ongkir, jasa custom) yang tidak melacak stok (trackStock = false).
  Future<ProductWithDetails> getOrCreateCustomItemProduct() async {
    const customSku = 'CUSTOM_MANUAL_ITEM';
    final existing = await getProductByBarcode(customSku);
    if (existing != null) {
      // Pastikan tetap berstatus non-aktif agar tidak bocor ke katalog POS
      await (db.update(db.products)..where((t) => t.id.equals(existing.id)))
          .write(const ProductsCompanion(isActive: Value(false)));
      return existing;
    }

    final now = DateTime.now();
    const productId = 'product_custom_manual_item';
    const variantId = 'variant_custom_manual_item';

    await db.transaction(() async {
      await db.into(db.products).insert(
        ProductsCompanion.insert(
          id: const Value(productId),
          name: 'Item Bebas',
          unit: const Value('pcs'),
          isActive: const Value(false),
          createdAt: Value(now),
          updatedAt: Value(now),
        ),
        mode: InsertMode.insertOrReplace,
      );

      await db.into(db.productVariants).insert(
        ProductVariantsCompanion.insert(
          id: const Value(variantId),
          productId: productId,
          name: 'Manual',
          sku: const Value(customSku),
          barcode: const Value(customSku),
          price: 0,
          costPrice: const Value(0),
          trackStock: const Value(false),
          isActive: const Value(false),
          createdAt: Value(now),
          updatedAt: Value(now),
        ),
        mode: InsertMode.insertOrReplace,
      );
    });

    final res = await getProductById(productId);
    return res!;
  }
}
