import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/motion/motion.dart';
import 'package:kasirku/core/qty.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/pos/barcode_scanner_dialog.dart';
import 'package:kasirku/features/pos/cart_provider.dart';
import 'package:kasirku/features/pos/cart_sheet.dart';
import 'package:kasirku/features/pos/draft_manager.dart';
import 'package:kasirku/features/pos/payment_screen.dart';
import 'package:kasirku/features/products/product_form_screen.dart';
import 'package:kasirku/features/products/products_screen.dart';

/// Layar Kasir (POS) Responsif Kasirku dengan desain Apple-inspired & fisika pegas.
/// Menyesuaikan tata letak secara adaptif:
/// - Smartphone (<600dp): 1 Kolom Grid Produk + Panel Keranjang Melayang di Bawah
/// - Tablet (>=600dp): 2 Kolom (Kiri: Grid Produk flex 6, Kanan: Keranjang Permanen flex 4)
class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String? _selectedCategoryId;
  String _searchQuery = '';
  bool _isGridView = true;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onProductTap(ProductWithDetails product) {
    if (product.id == 'product_custom_manual_item') {
      _showAddCustomItemDialog();
      return;
    }

    if (product.variants.isEmpty) return;

    if (product.variants.length == 1) {
      // 1 varian: langsung tambahkan ke keranjang (alur cepat)
      MotionTokens.selectionClick();
      ref.read(cartProvider.notifier).addItem(product, product.variants.first);
    } else {
      // Multi-varian: tampilkan Modal Bottom Sheet pemilihan varian
      MotionTokens.lightImpact();
      _showVariantPicker(context, product);
    }
  }

  Future<void> _openScanner() async {
    MotionTokens.lightImpact();
    final result = await BarcodeScannerDialog.show(context);
    if (!mounted || result == null) return;

    if (result is BarcodeProductFound) {
      MotionTokens.mediumImpact();
      ref.read(cartProvider.notifier).addItem(result.product, result.variant);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${result.product.name} (${result.variant.name}) ditambahkan ke keranjang',
            ),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } else if (result is BarcodeNotFound) {
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ProductFormScreen(initialBarcode: result.barcode),
          ),
        );
      }
    }
  }

  Future<void> _handleBarcodeOrSearchSubmit(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    final repo = ref.read(productRepositoryProvider);
    final product = await repo.getProductByBarcode(trimmed);
    if (!mounted) return;

    if (product != null) {
      final matchedVariant = product.variants.firstWhere(
        (v) =>
            v.barcode?.toLowerCase() == trimmed.toLowerCase() ||
            v.sku?.toLowerCase() == trimmed.toLowerCase(),
        orElse: () => product.variants.first,
      );
      MotionTokens.mediumImpact();
      ref.read(cartProvider.notifier).addItem(product, matchedVariant);
      _searchController.clear();
      setState(() => _searchQuery = '');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${product.name} (${matchedVariant.name}) ditambahkan ke keranjang',
            ),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    }
  }

  void _showVariantPicker(BuildContext context, ProductWithDetails product) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTop,
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pilih Varian',
                              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            Text(
                              product.name,
                              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(ctx).colorScheme.outline,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: product.variants.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (ctx, index) {
                      final variant = product.variants[index];
                      return ListTile(
                        title: Text(
                          variant.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          '${formatRupiah(variant.price)} • Stok: ${formatQty(variant.stock, product.unit)}',
                        ),
                        trailing: variant.isLowStock
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: semanticWarning.withValues(alpha: 0.15),
                                  borderRadius: AppRadii.borderSm,
                                ),
                                child: Text(
                                  'Stok menipis',
                                  style: TextStyle(
                                    color: Theme.of(ctx).brightness == Brightness.dark
                                        ? AppColors.warning
                                        : const Color(0xFFB25000),
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              )
                            : const Icon(Icons.add_shopping_cart),
                        onTap: () {
                          MotionTokens.selectionClick();
                          ref.read(cartProvider.notifier).addItem(product, variant);
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildProductCard(
    BuildContext context,
    ProductWithDetails product,
    CartState cart,
  ) {
    final theme = Theme.of(context);
    final inCartQty = cart.items
        .where((i) => i.product.id == product.id)
        .fold<int>(0, (sum, i) => sum + i.qty);

    final hasPhoto = product.photoPath != null &&
        product.photoPath!.isNotEmpty &&
        File(product.photoPath!).existsSync();

    final categoryColor = getProductColor(
      product.name,
      product.category?.color,
    );

    return BouncyCard(
      key: ValueKey('pos_product_${product.id}'),
      onTap: () => _onProductTap(product),
      borderRadius: AppRadii.borderLg,
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      border: inCartQty > 0
          ? Border.all(color: theme.colorScheme.primary, width: 2)
          : Border.all(
              color: theme.brightness == Brightness.dark
                  ? AppColors.darkBorder
                  : AppColors.lightBorderHairline,
              width: 1,
            ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Gambar Produk yang memenuhi kotak atas (Full width, fit cover)
              Expanded(
                child: hasPhoto
                    ? Image.file(
                        File(product.photoPath!),
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        width: double.infinity,
                        height: double.infinity,
                        decoration: BoxDecoration(
                          color: categoryColor.withValues(alpha: 0.15),
                        ),
                        child: Center(
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: categoryColor,
                              borderRadius: AppRadii.borderMd,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              getProductInitials(product.name),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                          ),
                        ),
                      ),
              ),

              // 2. Info Produk: Nama, Harga (Pemisah ribuan titik), dan Status
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Nama Produk: 2 baris proporsional & jelas
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Harga Jual (format Rp10.000 dengan titik ribuan)
                    if (product.hasMultipleVariants)
                      Text(
                        'Mulai ${formatRupiah(product.minPrice)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          fontFeatures: AppTypography.tabularFigures,
                        ),
                      )
                    else
                      Text(
                        formatRupiah(
                          product.variants.isNotEmpty
                              ? product.variants.first.price
                              : 0,
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                          fontFeatures: AppTypography.tabularFigures,
                        ),
                      ),

                    // Label Multi-varian jika ada
                    if (product.hasMultipleVariants)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '${product.variants.length} varian',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.outline,
                            fontSize: 10,
                          ),
                        ),
                      )
                    else if (product.isLowStock)
                      Container(
                        margin: const EdgeInsets.only(top: 2),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: semanticWarning.withValues(alpha: 0.15),
                          borderRadius: AppRadii.borderSm,
                        ),
                        child: Text(
                          'Stok menipis',
                          style: TextStyle(
                            color: theme.brightness == Brightness.dark
                               ? AppColors.warning
                                : const Color(0xFFB25000),
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),

          // Badge Jumlah Item di Keranjang (Pojok Kanan Atas)
          if (inCartQty > 0)
            Positioned(
              top: 8,
              right: 8,
              child: AnimatedBadgeCounter(
                count: inCartQty ~/ 1000,
                text: formatQty(inCartQty),
                backgroundColor: theme.colorScheme.primary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildProductListItem(
    BuildContext context,
    ProductWithDetails product,
    CartState cart,
  ) {
    final theme = Theme.of(context);
    final inCartQty = cart.items
        .where((i) => i.product.id == product.id)
        .fold<int>(0, (sum, i) => sum + i.qty);

    final hasPhoto = product.photoPath != null &&
        product.photoPath!.isNotEmpty &&
        File(product.photoPath!).existsSync();

    final categoryColor = getProductColor(
      product.name,
      product.category?.color,
    );

    return BouncyCard(
      key: ValueKey('pos_product_list_${product.id}'),
      onTap: () => _onProductTap(product),
      borderRadius: AppRadii.borderMd,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      border: inCartQty > 0
          ? Border.all(color: theme.colorScheme.primary, width: 1.5)
          : Border.all(
              color: theme.brightness == Brightness.dark
                  ? AppColors.darkBorder
                  : AppColors.lightBorderHairline,
              width: 1,
            ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: AppRadii.borderSm,
              color: categoryColor.withValues(alpha: 0.15),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasPhoto
                ? Image.file(
                    File(product.photoPath!),
                    fit: BoxFit.cover,
                  )
                : Center(
                    child: Text(
                      getProductInitials(product.name),
                      style: TextStyle(
                        color: categoryColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      product.hasMultipleVariants
                          ? 'Mulai ${formatRupiah(product.minPrice)}'
                          : formatRupiah(
                              product.variants.isNotEmpty
                                  ? product.variants.first.price
                                  : 0,
                            ),
                      style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                    if (product.hasMultipleVariants) ...[
                      const SizedBox(width: 6),
                      Text(
                        '• ${product.variants.length} varian',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    ] else if (product.isLowStock) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: semanticWarning.withValues(alpha: 0.15),
                          borderRadius: AppRadii.borderSm,
                        ),
                        child: Text(
                          'Stok menipis',
                          style: TextStyle(
                            color: theme.brightness == Brightness.dark
                                ? AppColors.warning
                                : const Color(0xFFB25000),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (inCartQty > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: AppRadii.borderPill,
              ),
              child: Text(
                formatQty(inCartQty),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              color: theme.colorScheme.primary,
              onPressed: () => _onProductTap(product),
            ),
        ],
      ),
    );
  }

  Future<void> _showAddCustomItemDialog() async {
    MotionTokens.lightImpact();
    final nameController = TextEditingController();
    final priceController = TextEditingController();
    final qtyController = TextEditingController(text: '1');

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Item Bebas'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Nama Item / Jasa',
                  hintText: 'Contoh: Kue Titipan, Ongkir, Jasa',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: priceController,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsSeparatorInputFormatter()],
                decoration: const InputDecoration(
                  labelText: 'Harga Satuan',
                  prefixText: 'Rp ',
                  hintText: '5.000',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Jumlah',
                  hintText: '1',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final price = parseRupiah(priceController.text);
              final qtyUnits = int.tryParse(qtyController.text.trim()) ?? 1;

              if (name.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Nama item tidak boleh kosong')),
                );
                return;
              }
              if (price <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Harga harus lebih dari Rp0')),
                );
                return;
              }

              Navigator.pop(ctx);
              MotionTokens.mediumImpact();

              final repo = ref.read(productRepositoryProvider);
              final customProduct = await repo.getOrCreateCustomItemProduct();
              ref.read(cartProvider.notifier).addItem(
                customProduct,
                customProduct.variants.first,
                qtyUnits * 1000,
                name,
                price,
              );

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$name ditambahkan ke keranjang')),
                );
              }
            },
            child: const Text('Tambahkan'),
          ),
        ],
      ),
    );
  }

  Widget _buildProductCatalog({
    required BuildContext context,
    required bool isTablet,
    required CartState cart,
  }) {
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final filter = ProductFilter(
      categoryId: _selectedCategoryId,
      searchQuery: _searchQuery.trim().isEmpty ? null : _searchQuery.trim(),
      activeOnly: true,
    );
    final productsAsync = ref.watch(productsStreamProvider(filter));
    final crossAxisCount = isTablet ? 3 : 2;

    return Column(
      children: [
        // 1. Search Bar Reaktif
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            decoration: InputDecoration(
              hintText: 'Cari produk atau barcode...',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_searchQuery.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    ),
                  IconButton(
                    icon: const Icon(Icons.qr_code_scanner),
                    tooltip: 'Pindai Barcode Kamera',
                    onPressed: _openScanner,
                  ),
                ],
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            onChanged: (val) {
              setState(() => _searchQuery = val);
            },
            onSubmitted: _handleBarcodeOrSearchSubmit,
          ),
        ),

        // 2. Chip Kategori Horizontal
        categoriesAsync.when(
          loading: () => const SizedBox(height: 44),
          error: (_, __) => const SizedBox.shrink(),
          data: (categories) {
            return SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: const Text('Semua'),
                      selected: _selectedCategoryId == null,
                      onSelected: (_) {
                        MotionTokens.selectionClick();
                        setState(() => _selectedCategoryId = null);
                      },
                    ),
                  ),
                  ...categories.map((cat) {
                    final isSelected = _selectedCategoryId == cat.id;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: ChoiceChip(
                        label: Text(cat.name),
                        selected: isSelected,
                        onSelected: (_) {
                          MotionTokens.selectionClick();
                          setState(() => _selectedCategoryId = cat.id);
                        },
                      ),
                    );
                  }),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 6),

        // 3. Grid Produk dengan Skeleton Shimmer saat memuat
        Expanded(
          child: productsAsync.when(
            loading: () => GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                childAspectRatio: 0.78,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: 6,
              itemBuilder: (context, index) {
                return ShimmerSkeleton.card(
                  borderRadius: AppRadii.borderLg,
                );
              },
            ),
            error: (err, _) => Center(child: Text('Terjadi kesalahan: $err')),
            data: (products) {
              if (products.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 56,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _searchQuery.isNotEmpty || _selectedCategoryId != null
                            ? 'Tidak ada produk yang cocok'
                            : 'Belum ada produk',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _searchQuery.isNotEmpty || _selectedCategoryId != null
                            ? 'Coba gunakan kata kunci atau kategori lain.'
                            : 'Tambahkan produk di menu Produk untuk mulai berjualan.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                      ),
                    ],
                  ),
                );
              }

              if (_isGridView) {
                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    childAspectRatio: 0.78,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    return AnimatedItem(
                      index: index,
                      child: _buildProductCard(context, products[index], cart),
                    );
                  },
                );
              } else {
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: products.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    return AnimatedItem(
                      index: index,
                      child: _buildProductListItem(context, products[index], cart),
                    );
                  },
                );
              }
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= 600;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Kasirku'),
            actions: [
              IconButton(
                icon: Icon(_isGridView ? Icons.view_list_outlined : Icons.grid_view_outlined),
                tooltip: _isGridView ? 'Tampilan Daftar' : 'Tampilan Grid',
                onPressed: () {
                  MotionTokens.selectionClick();
                  setState(() => _isGridView = !_isGridView);
                },
              ),
              IconButton(
                icon: const Icon(Icons.add_shopping_cart_outlined),
                tooltip: 'Tambah Item Bebas / Titipan',
                onPressed: _showAddCustomItemDialog,
              ),
              IconButton(
                icon: const Icon(Icons.drafts_outlined),
                tooltip: 'Draf Pesanan',
                onPressed: () => DraftManager.showDraftsDialog(context),
              ),
              if (!isTablet)
                IconButton(
                  icon: Badge.count(
                    count: cart.itemCount,
                    isLabelVisible: cart.isNotEmpty,
                    child: const Icon(Icons.shopping_cart_outlined),
                  ),
                  tooltip: 'Buka Keranjang',
                  onPressed: () {
                    MotionTokens.lightImpact();
                    CartSheet.show(context);
                  },
                ),
            ],
          ),
          body: isTablet
              // TATA LETAK TABLET (>=600dp): 2 Kolom
              ? Row(
                  children: [
                    // Kolom Kiri: Katalog Produk (flex: 6)
                    Expanded(
                      flex: 6,
                      child: _buildProductCatalog(
                        context: context,
                        isTablet: true,
                        cart: cart,
                      ),
                    ),
                    const VerticalDivider(width: 1, thickness: 1),
                    // Kolom Kanan: Keranjang Permanen (flex: 4)
                    const Expanded(
                      flex: 4,
                      child: CartSheet(isModal: false),
                    ),
                  ],
                )
              // TATA LETAK SMARTPHONE (<600dp): 1 Kolom + Panel Keranjang Bawah Melayang
              : Column(
                  children: [
                    Expanded(
                      child: _buildProductCatalog(
                        context: context,
                        isTablet: false,
                        cart: cart,
                      ),
                    ),
                    // Panel Keranjang Bawah Melayang dengan animasi masuk pegas
                    if (cart.isNotEmpty)
                      Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHigh,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, -3),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: SafeArea(
                          top: false,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: () {
                                  MotionTokens.lightImpact();
                                  CartSheet.show(context);
                                },
                                borderRadius: AppRadii.borderMd,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.shopping_cart_outlined),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          '${cart.itemCount} item',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: Text(
                                            formatRupiah(cart.total),
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .primary,
                                                  fontFeatures: AppTypography.tabularFigures,
                                                ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.keyboard_arrow_up),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              FilledButton(
                                style: primaryActionButtonStyle,
                                onPressed: () {
                                  MotionTokens.mediumImpact();
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const PaymentScreen(),
                                    ),
                                  );
                                },
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('BAYAR  ${formatRupiah(cart.total)}'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                          .animate()
                          .slideY(
                            begin: 0.3,
                            end: 0,
                            duration: MotionTokens.durationFast,
                            curve: MotionTokens.springBounce,
                          )
                          .fadeIn(duration: MotionTokens.durationFast),
                  ],
                ),
        );
      },
    );
  }
}
