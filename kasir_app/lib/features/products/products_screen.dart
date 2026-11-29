import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/motion/motion.dart';
import 'package:kasirku/core/qty.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'barcode_label_dialog.dart';
import 'category_management_dialog.dart';
import 'csv_product_service.dart';
import 'product_form_screen.dart';

/// Fungsi pembantu ekstraksi inisial 2 huruf untuk avatar produk.
String getProductInitials(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '?';
  final words =
      trimmed.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.length >= 2) {
    final first = words[0].characters.first;
    final second = words[1].characters.first;
    return (first + second).toUpperCase();
  }
  if (trimmed.characters.length >= 2) {
    return trimmed.substring(0, 2).toUpperCase();
  }
  return trimmed.toUpperCase();
}

/// Fungsi pembantu warna deterministik avatar berdasarkan kategori atau nama.
Color getProductColor(String name, [String? hexColor]) {
  if (hexColor != null && hexColor.isNotEmpty) {
    try {
      final hex = hexColor.replaceAll('#', '');
      if (hex.length == 6) {
        return Color(int.parse('FF$hex', radix: 16));
      } else if (hex.length == 8) {
        return Color(int.parse(hex, radix: 16));
      }
    } catch (_) {}
  }
  const colors = [
    Color(0xFF1565C0), // Blue
    Color(0xFF2E7D32), // Green
    Color(0xFFE65100), // Orange
    Color(0xFF6A1B9A), // Purple
    Color(0xFFC2185B), // Pink
    Color(0xFF00838F), // Cyan
    Color(0xFF4E342E), // Brown
    Color(0xFF00695C), // Teal
  ];
  final hash = name.codeUnits.fold(0, (sum, c) => sum + c);
  return colors[hash % colors.length];
}

/// Layar Utama Manajemen Produk dan Kategori.
class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  String? _selectedCategoryId;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _openCategoryManagement() {
    CategoryManagementDialog.show(context);
  }

  void _navigateToCreateProduct() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const ProductFormScreen(),
      ),
    );
  }

  void _navigateToEditProduct(ProductWithDetails product) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ProductFormScreen(product: product),
      ),
    );
  }

  void _printBarcodeLabel(ProductWithDetails product) {
    BarcodeLabelDialog.show(context, product);
  }

  Future<void> _exportCsv() async {
    final repo = ref.read(productRepositoryProvider);
    final products = await repo.watchProducts().first;
    const service = CsvProductService();
    final csvContent = service.exportProductsToCsv(products);
    await service.shareCsvFile(csvContent: csvContent);
  }

  Future<void> _openImportCsvDialog() async {
    final textController = TextEditingController();
    final repo = ref.read(productRepositoryProvider);

    final csvInput = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Impor Produk dari CSV'),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tempelkan teks data CSV produk di bawah ini:\n'
                'Format kolom: Kategori, Nama Produk, Satuan, Nama Varian, Harga Jual, Harga Modal, Barcode, SKU, Stok',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: textController,
                maxLines: 8,
                decoration: const InputDecoration(
                  hintText: 'Kategori,Nama Produk,Satuan,Nama Varian,Harga Jual,Harga Modal,Barcode,SKU,Stok\nMakanan,Kopi Susu,cup,Standar,15000,8000,89901,KPS-1,20',
                  border: OutlineInputBorder(),
                  isDense: true,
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
            onPressed: () => Navigator.pop(ctx, textController.text.trim()),
            child: const Text('Impor Sekarang'),
          ),
        ],
      ),
    );

    if (csvInput != null && csvInput.isNotEmpty && mounted) {
      const service = CsvProductService();
      final result = await service.importProductsFromCsv(
        csvString: csvInput,
        productRepo: repo,
      );

      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(result.isSuccess ? 'Impor Selesai' : 'Impor Gagal'),
            content: Text(
              '${result.importedCount} produk baru ditambahkan.\n'
              '${result.updatedCount} produk diperbarui.\n'
              '${result.errors.isNotEmpty ? "\nCatatan:\n${result.errors.join("\n")}" : ""}',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteProduct(ProductWithDetails product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Hapus Produk?'),
        content: Text(
          'Apakah Anda yakin ingin menghapus produk "${product.name}"?\n'
          'Data riwayat transaksi lama tidak akan terhapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogCtx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final repo = ref.read(productRepositoryProvider);
        await repo.deleteProduct(product.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Produk "${product.name}" berhasil dihapus'),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menghapus produk: $e'),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesStreamProvider);

    final filter = ProductFilter(
      categoryId: _selectedCategoryId,
      searchQuery: _searchQuery.trim().isEmpty ? null : _searchQuery.trim(),
      activeOnly: true,
    );
    final productsAsync = ref.watch(productsStreamProvider(filter));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Produk'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Cari Produk',
            onPressed: () {
              _searchFocusNode.requestFocus();
            },
          ),
          IconButton(
            icon: const Icon(Icons.category_outlined),
            tooltip: 'Kelola Kategori',
            onPressed: _openCategoryManagement,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'Opsi CSV & Lainnya',
            onSelected: (val) {
              if (val == 'export_csv') {
                _exportCsv();
              } else if (val == 'import_csv') {
                _openImportCsvDialog();
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'export_csv',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.download_outlined, size: 20),
                    SizedBox(width: 8),
                    Flexible(child: Text('Ekspor Produk (CSV)')),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'import_csv',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.upload_outlined, size: 20),
                    SizedBox(width: 8),
                    Flexible(child: Text('Impor Produk (CSV)')),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Search Bar Reaktif
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              decoration: InputDecoration(
                hintText: 'Cari nama produk atau barcode...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'Hapus Pencarian',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              onChanged: (val) {
                setState(() => _searchQuery = val);
              },
            ),
          ),

          // 2. Chip Kategori Horizontal
          categoriesAsync.when(
            loading: () => const SizedBox(height: 48),
            error: (_, __) => const SizedBox.shrink(),
            data: (categories) {
              return SizedBox(
                height: 48,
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

          const SizedBox(height: 4),

          // 3. Daftar Produk Reaktif
          Expanded(
            child: productsAsync.when(
              loading: () => ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                itemCount: 5,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  return ShimmerSkeleton.card(
                    height: 88,
                    borderRadius: AppRadii.borderLg,
                  );
                },
              ),
              error: (err, _) => Center(
                child: Text('Terjadi kesalahan memuat produk: $err'),
              ),
              data: (products) {
                if (products.isEmpty) {
                  return _buildEmptyState();
                }

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 600;
                    if (isWide) {
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 450,
                          mainAxisExtent: 144,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                        itemCount: products.length,
                        itemBuilder: (context, index) {
                          return AnimatedItem(
                            index: index,
                            child: _buildProductCard(products[index]),
                          );
                        },
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                      itemCount: products.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        return AnimatedItem(
                          index: index,
                          child: _buildProductCard(products[index]),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          MotionTokens.mediumImpact();
          _navigateToCreateProduct();
        },
        icon: const Icon(Icons.add),
        label: const Text('Tambah Produk'),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isSearching = _searchQuery.isNotEmpty;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSearching
                  ? Icons.search_off_outlined
                  : Icons.inventory_2_outlined,
              size: 72,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              isSearching
                  ? 'Tidak ada produk yang cocok'
                  : 'Belum ada produk',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              isSearching
                  ? 'Coba gunakan kata kunci atau nomor barcode lain.'
                  : 'Mulai kelola bisnis Anda dengan menambahkan produk pertama.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            const SizedBox(height: 20),
            if (!isSearching)
              FilledButton.icon(
                onPressed: _navigateToCreateProduct,
                icon: const Icon(Icons.add),
                label: const Text('Tambah Produk'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductCard(ProductWithDetails product) {
    final initials = getProductInitials(product.name);
    final avatarColor = getProductColor(
      product.name,
      product.category?.color,
    );

    // Format harga: jika banyak varian & rentang harga beda, tampilkan min - max
    final String priceText;
    if (product.hasMultipleVariants && product.minPrice != product.maxPrice) {
      priceText =
          '${formatRupiah(product.minPrice)} - ${formatRupiah(product.maxPrice)}';
    } else {
      priceText = formatRupiah(product.minPrice);
    }

    final isLow = product.isLowStock;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final stockText = formatQty(product.totalStock, product.unit);

    return BouncyCard(
      key: ValueKey('product_card_${product.id}'),
      onTap: () => _navigateToEditProduct(product),
      borderRadius: AppRadii.borderLg,
      padding: const EdgeInsets.all(12.0),
      child: Row(
        children: [
          // Foto Produk atau Avatar Inisial Berwarna (48x48dp)
          if (product.photoPath != null &&
              product.photoPath!.isNotEmpty &&
              File(product.photoPath!).existsSync())
            ClipRRect(
              borderRadius: AppRadii.borderMd,
              child: Image.file(
                File(product.photoPath!),
                width: 48,
                height: 48,
                cacheWidth: 160,
                cacheHeight: 160,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: avatarColor,
                    borderRadius: AppRadii.borderMd,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            )
          else
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: avatarColor,
                borderRadius: AppRadii.borderMd,
              ),
              alignment: Alignment.center,
              child: Text(
                initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          const SizedBox(width: 12),

          // Detail Produk: Nama, Kategori, Harga
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  product.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${product.category?.name ?? 'Tanpa Kategori'} • ${product.unit}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  priceText,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Kolom Kanan: Menu Titik Tiga (⋮) dan Badge Stok
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 36,
                width: 36,
                child: PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  tooltip: 'Opsi Produk',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 120),
                  onSelected: (val) {
                    if (val == 'edit') {
                      _navigateToEditProduct(product);
                    } else if (val == 'print_label') {
                      _printBarcodeLabel(product);
                    } else if (val == 'delete') {
                      _confirmDeleteProduct(product);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.edit_outlined, size: 20),
                          SizedBox(width: 8),
                          Text('Edit'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'print_label',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.qr_code, size: 20),
                          SizedBox(width: 8),
                          Flexible(child: Text('Cetak Label Barcode')),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Hapus',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Badge Stok (Amber semantik jika stok menipis dengan kontras tinggi)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: isLow
                      ? (isDark ? const Color(0x2EFF9500) : const Color(0xFFFFF3E0))
                      : (isDark ? AppColors.darkSurfaceSecondary : AppColors.lightSurfaceSecondary),
                  borderRadius: AppRadii.borderSm,
                  border: isLow
                      ? Border.all(color: isDark ? AppColors.warning : semanticWarning, width: 1)
                      : Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLow) ...[
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 13,
                        color: isDark ? AppColors.warning : const Color(0xFFB25000),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      'Stok: $stockText',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            isLow ? FontWeight.bold : FontWeight.w500,
                        color: isLow
                            ? (isDark ? AppColors.warning : const Color(0xFFB25000))
                            : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
