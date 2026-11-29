import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/qty.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/pos/barcode_scanner_dialog.dart';
import 'package:path_provider/path_provider.dart';
import 'category_management_dialog.dart';

/// Item form untuk varian saat mode banyak varian.
class VariantFormItem {
  final String? id;
  final TextEditingController nameController;
  final TextEditingController priceController;
  final TextEditingController costPriceController;
  final TextEditingController barcodeController;
  final TextEditingController skuController;
  final TextEditingController initialStockController;
  final TextEditingController lowStockThresholdController;
  bool trackStock;

  VariantFormItem({
    this.id,
    String name = '',
    String price = '',
    String costPrice = '',
    String barcode = '',
    String sku = '',
    String initialStock = '0',
    String lowStockThreshold = '',
    this.trackStock = true,
  })  : nameController = TextEditingController(text: name),
        priceController = TextEditingController(text: price),
        costPriceController = TextEditingController(text: costPrice),
        barcodeController = TextEditingController(text: barcode),
        skuController = TextEditingController(text: sku),
        initialStockController = TextEditingController(text: initialStock),
        lowStockThresholdController =
            TextEditingController(text: lowStockThreshold);

  void dispose() {
    nameController.dispose();
    priceController.dispose();
    costPriceController.dispose();
    barcodeController.dispose();
    skuController.dispose();
    initialStockController.dispose();
    lowStockThresholdController.dispose();
  }
}

/// Item form untuk baris harga grosir / bertingkat.
class PriceTierFormItem {
  final String? id;
  final TextEditingController minQtyController;
  final TextEditingController priceController;

  PriceTierFormItem({
    this.id,
    String minQty = '',
    String price = '',
  })  : minQtyController = TextEditingController(text: minQty),
        priceController = TextEditingController(text: price);

  void dispose() {
    minQtyController.dispose();
    priceController.dispose();
  }
}

/// Screen untuk Tambah & Edit Produk Kasirku.
class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({
    super.key,
    this.product,
    this.initialBarcode,
  });

  /// Jika null, layar beroperasi dalam mode "Tambah Produk".
  /// Jika tidak null, layar beroperasi dalam mode "Edit Produk".
  final ProductWithDetails? product;

  /// Nilai barcode awal saat membuka layar dari pemindai barcode.
  final String? initialBarcode;

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  String? _selectedCategoryId;
  late String _selectedUnit;
  String? _photoPath;
  bool _setPhotoNull = false;
  bool _isMultiVariant = false;
  bool _isSaving = false;

  // Form Varian Tunggal
  String? _singleVariantId;
  late TextEditingController _priceController;
  late TextEditingController _costPriceController;
  late TextEditingController _barcodeController;
  late TextEditingController _skuController;
  late TextEditingController _initialStockController;
  late TextEditingController _lowStockThresholdController;
  bool _trackStock = true;
  final List<PriceTierFormItem> _singlePriceTiers = [];

  // Form Banyak Varian
  final List<VariantFormItem> _variantItems = [];

  bool get _isEditMode => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;

    _nameController = TextEditingController(text: p?.name ?? '');
    _selectedCategoryId = p?.categoryId;
    _selectedUnit = p?.unit ?? 'pcs';
    _photoPath = p?.photoPath;

    if (p != null) {
      _isMultiVariant = p.hasMultipleVariants;

      if (_isMultiVariant) {
        for (final v in p.variants) {
          _variantItems.add(
            VariantFormItem(
              id: v.id,
              name: v.name,
              price: v.price > 0 ? formatRibuan(v.price) : '',
              costPrice: v.costPrice > 0 ? formatRibuan(v.costPrice) : '',
              barcode: v.barcode ?? '',
              sku: v.sku ?? '',
              lowStockThreshold: v.lowStockThreshold != null
                  ? formatQty(v.lowStockThreshold!)
                  : '',
              trackStock: v.trackStock,
            ),
          );
        }
        _priceController = TextEditingController();
        _costPriceController = TextEditingController();
        _barcodeController = TextEditingController();
        _skuController = TextEditingController();
        _initialStockController = TextEditingController(text: '0');
        _lowStockThresholdController = TextEditingController();
      } else {
        final v = p.variants.firstOrNull;
        _singleVariantId = v?.id;
        _priceController = TextEditingController(
          text: (v != null && v.price > 0) ? formatRibuan(v.price) : '',
        );
        _costPriceController = TextEditingController(
          text: (v != null && v.costPrice > 0) ? formatRibuan(v.costPrice) : '',
        );
        _barcodeController =
            TextEditingController(text: v?.barcode ?? '');
        _skuController = TextEditingController(text: v?.sku ?? '');
        _initialStockController = TextEditingController(text: '0');
        _lowStockThresholdController = TextEditingController(
          text: (v?.lowStockThreshold != null)
              ? formatQty(v!.lowStockThreshold!)
              : '',
        );
        _trackStock = v?.trackStock ?? true;

        if (v != null && v.priceTiers.isNotEmpty) {
          for (final tier in v.priceTiers) {
            _singlePriceTiers.add(
              PriceTierFormItem(
                id: tier.id,
                minQty: formatQty(tier.minQty),
                price: tier.price > 0 ? formatRibuan(tier.price) : '',
              ),
            );
          }
        }
      }
    } else {
      // Mode Tambah Produk Baru
      _priceController = TextEditingController();
      _costPriceController = TextEditingController();
      _barcodeController =
          TextEditingController(text: widget.initialBarcode ?? '');
      _skuController = TextEditingController();
      _initialStockController = TextEditingController(text: '0');
      _lowStockThresholdController = TextEditingController();
    }

    if (_variantItems.isEmpty) {
      _variantItems.add(VariantFormItem(name: 'Varian 1'));
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _costPriceController.dispose();
    _barcodeController.dispose();
    _skuController.dispose();
    _initialStockController.dispose();
    _lowStockThresholdController.dispose();
    for (final v in _variantItems) {
      v.dispose();
    }
    for (final t in _singlePriceTiers) {
      t.dispose();
    }
    super.dispose();
  }

  void _addVariantItem() {
    setState(() {
      _variantItems.add(
        VariantFormItem(
          name: 'Varian ${_variantItems.length + 1}',
        ),
      );
    });
  }

  void _removeVariantItem(int index) {
    if (_variantItems.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Minimal harus ada 1 varian untuk produk'),
        ),
      );
      return;
    }
    setState(() {
      final removed = _variantItems.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _scanBarcodeToController(TextEditingController controller) async {
    final result = await BarcodeScannerDialog.show(context);
    if (!mounted || result == null) return;
    if (result is BarcodeProductFound) {
      controller.text = result.variant.barcode ?? result.variant.sku ?? '';
    } else if (result is BarcodeNotFound) {
      controller.text = result.barcode;
    }
  }

  void _addPriceTier() {
    setState(() {
      _singlePriceTiers.add(PriceTierFormItem());
    });
  }

  void _removePriceTier(int index) {
    setState(() {
      final removed = _singlePriceTiers.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _openQuickCategoryDialog() async {
    final createdCategory = await QuickCreateCategoryDialog.show(context);
    if (createdCategory != null) {
      setState(() {
        _selectedCategoryId = createdCategory.id;
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked != null) {
        final docDir = await getApplicationDocumentsDirectory();
        final photosDir = Directory('${docDir.path}/photos');
        if (!photosDir.existsSync()) {
          photosDir.createSync(recursive: true);
        }
        final newFileName = 'prod_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final savedFile = await File(picked.path).copy('${photosDir.path}/$newFileName');
        setState(() {
          _photoPath = savedFile.path;
          _setPhotoNull = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memilih gambar: $e')),
        );
      }
    }
  }

  void _removePhoto() {
    setState(() {
      _photoPath = null;
      _setPhotoNull = true;
    });
  }

  void _showPhotoSourceSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: AppRadii.sheetTop),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Ambil Foto dari Kamera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Pilih dari Galeri'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
              if (_photoPath != null && _photoPath!.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text('Hapus Foto Saat Ini', style: TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _removePhoto();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoPickerSection(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasPhoto = _photoPath != null &&
        _photoPath!.isNotEmpty &&
        File(_photoPath!).existsSync();

    return Center(
      child: Column(
        children: [
          GestureDetector(
            onTap: () => _showPhotoSourceSheet(context),
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurfaceSecondary : AppColors.lightSurfaceSecondary,
                borderRadius: AppRadii.borderLg,
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1.5,
                ),
                boxShadow: isDark ? AppShadows.darkCard : AppShadows.card,
              ),
              child: ClipRRect(
                borderRadius: AppRadii.borderLg,
                child: hasPhoto
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.file(
                            File(_photoPath!),
                            fit: BoxFit.cover,
                          ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Container(
                              color: Colors.black54,
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.camera_alt, color: Colors.white, size: 14),
                                  SizedBox(width: 4),
                                  Text(
                                    'Ubah',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo_outlined,
                            size: 36,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tambah Foto',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          if (hasPhoto) ...[
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: _removePhoto,
              icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
              label: const Text('Hapus Foto', style: TextStyle(color: Colors.red, fontSize: 12)),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openAddUnitDialog() async {
    final controller = TextEditingController();
    final newUnit = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.straighten_outlined, color: AppColors.primary),
            SizedBox(width: 8),
            Text('Tambah Satuan Baru'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Masukkan nama satuan baru untuk produk (cth: cup, porsi, roll, karton, dll):',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.none,
              decoration: const InputDecoration(
                labelText: 'Nama Satuan *',
                hintText: 'cth: cup',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final val = controller.text.trim();
              if (val.isNotEmpty) {
                Navigator.pop(ctx, val);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (newUnit != null && newUnit.isNotEmpty && mounted) {
      await ref.read(unitsProvider.notifier).addUnit(newUnit);
      if (!mounted) return;
      setState(() {
        _selectedUnit = newUnit;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Satuan "$newUnit" berhasil ditambahkan.'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama produk wajib diisi')),
      );
      return;
    }

    setState(() => _isSaving = true);
    final repo = ref.read(productRepositoryProvider);

    try {
      if (!_isMultiVariant) {
        // Mode Varian Tunggal
        final price = parseRupiah(_priceController.text);
        final costPrice = parseRupiah(_costPriceController.text);
        final barcode = _barcodeController.text.trim().isEmpty
            ? null
            : _barcodeController.text.trim();
        final sku = _skuController.text.trim().isEmpty
            ? null
            : _skuController.text.trim();
        final initialStock =
            _isEditMode ? 0 : parseQty(_initialStockController.text);
        final lowStockThreshold =
            _lowStockThresholdController.text.trim().isEmpty
                ? null
                : parseQty(_lowStockThresholdController.text);

        final priceTiers = _singlePriceTiers
            .where((t) =>
                t.minQtyController.text.trim().isNotEmpty &&
                t.priceController.text.trim().isNotEmpty)
            .map((t) => CreatePriceTierParam(
                  id: t.id,
                  minQty: parseQty(t.minQtyController.text),
                  price: parseRupiah(t.priceController.text),
                ))
            .toList();

        if (_isEditMode) {
          await repo.updateProduct(
            id: widget.product!.id,
            name: name,
            categoryId: _selectedCategoryId,
            setCategoryNull: _selectedCategoryId == null,
            unit: _selectedUnit,
            photoPath: _photoPath,
            setPhotoNull: _setPhotoNull,
            variants: [
              UpdateProductVariantParam(
                id: _singleVariantId,
                name: 'Standar',
                price: price,
                costPrice: costPrice,
                sku: sku,
                barcode: barcode,
                trackStock: _trackStock,
                lowStockThreshold: lowStockThreshold,
                priceTiers: priceTiers,
              ),
            ],
          );
        } else {
          await repo.createProduct(
            name: name,
            categoryId: _selectedCategoryId,
            unit: _selectedUnit,
            photoPath: _photoPath,
            price: price,
            costPrice: costPrice,
            sku: sku,
            barcode: barcode,
            initialStock: initialStock,
            trackStock: _trackStock,
            lowStockThreshold: lowStockThreshold,
            priceTiers: priceTiers,
          );
        }
      } else {
        // Mode Banyak Varian
        if (_variantItems.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Minimal harus ada 1 varian')),
          );
          return;
        }

        for (int i = 0; i < _variantItems.length; i++) {
          final v = _variantItems[i];
          if (v.nameController.text.trim().isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Nama varian #${i + 1} tidak boleh kosong')),
            );
            return;
          }
          final price = parseRupiah(v.priceController.text);
          if (price < 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Harga varian #${i + 1} tidak boleh negatif')),
            );
            return;
          }
        }

        if (_isEditMode) {
          final updatedVariants = _variantItems.map((v) {
            return UpdateProductVariantParam(
              id: v.id,
              name: v.nameController.text.trim(),
              price: parseRupiah(v.priceController.text),
              costPrice: parseRupiah(v.costPriceController.text),
              sku: v.skuController.text.trim().isEmpty
                  ? null
                  : v.skuController.text.trim(),
              barcode: v.barcodeController.text.trim().isEmpty
                  ? null
                  : v.barcodeController.text.trim(),
              trackStock: v.trackStock,
              lowStockThreshold:
                  v.lowStockThresholdController.text.trim().isEmpty
                      ? null
                      : parseQty(v.lowStockThresholdController.text),
            );
          }).toList();

          await repo.updateProduct(
            id: widget.product!.id,
            name: name,
            categoryId: _selectedCategoryId,
            setCategoryNull: _selectedCategoryId == null,
            unit: _selectedUnit,
            photoPath: _photoPath,
            setPhotoNull: _setPhotoNull,
            variants: updatedVariants,
          );
        } else {
          final createdVariants = _variantItems.map((v) {
            return CreateProductVariantParam(
              name: v.nameController.text.trim(),
              price: parseRupiah(v.priceController.text),
              costPrice: parseRupiah(v.costPriceController.text),
              sku: v.skuController.text.trim().isEmpty
                  ? null
                  : v.skuController.text.trim(),
              barcode: v.barcodeController.text.trim().isEmpty
                  ? null
                  : v.barcodeController.text.trim(),
              initialStock: parseQty(v.initialStockController.text),
              trackStock: v.trackStock,
              lowStockThreshold:
                  v.lowStockThresholdController.text.trim().isEmpty
                      ? null
                      : parseQty(v.lowStockThresholdController.text),
            );
          }).toList();

          await repo.createProduct(
            name: name,
            categoryId: _selectedCategoryId,
            unit: _selectedUnit,
            photoPath: _photoPath,
            variants: createdVariants,
          );
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Produk berhasil disimpan')),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan produk: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final availableUnits = ref.watch(unitsProvider);
    final allUnits = <String>{
      ...availableUnits,
      _selectedUnit,
    }.toList();
    final title = _isEditMode ? 'Edit Produk' : 'Tambah Produk';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: TextButton.icon(
              onPressed: _isSaving ? null : _saveProduct,
              icon: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: const Text('Simpan'),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 0. FOTO PRODUK
              _buildPhotoPickerSection(context),
              const SizedBox(height: 20),

              // 1. INFORMASI UTAMA PRODUK
              Text(
                'Informasi Utama',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),

              // Input Nama Produk
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nama Produk *',
                  hintText: 'Contoh: Indomie Goreng Spesial',
                  prefixIcon: Icon(Icons.inventory_2_outlined),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Nama produk wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Kategori & Tombol Tambah Kategori Cepat
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: categoriesAsync.when(
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(12),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      error: (_, __) => const Text('Gagal memuat kategori'),
                      data: (categories) {
                        // Pastikan ID terpilih ada dalam opsi
                        final validSelectedId = categories.any(
                                (c) => c.id == _selectedCategoryId)
                            ? _selectedCategoryId
                            : null;

                        return DropdownButtonFormField<String?>(
                          value: validSelectedId,
                          decoration: const InputDecoration(
                            labelText: 'Kategori',
                            prefixIcon: Icon(Icons.category_outlined),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Tanpa Kategori'),
                            ),
                            ...categories.map(
                              (c) => DropdownMenuItem<String?>(
                                value: c.id,
                                child: Text(c.name),
                              ),
                            ),
                          ],
                          onChanged: (val) {
                            setState(() => _selectedCategoryId = val);
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.add),
                    tooltip: 'Tambah Kategori Cepat',
                    onPressed: _openQuickCategoryDialog,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Dropdown Satuan Dinamis (Kustom / Tidak Hardcode)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: allUnits.contains(_selectedUnit)
                          ? _selectedUnit
                          : allUnits.first,
                      decoration: const InputDecoration(
                        labelText: 'Satuan',
                        prefixIcon: Icon(Icons.straighten_outlined),
                        helperText: 'Pilih atau tambah satuan unit',
                      ),
                      items: [
                        ...allUnits.map(
                          (u) => DropdownMenuItem(value: u, child: Text(u)),
                        ),
                        const DropdownMenuItem(
                          value: '__add_custom_unit__',
                          child: Row(
                            children: [
                              Icon(Icons.add, size: 18, color: AppColors.primary),
                              SizedBox(width: 6),
                              Text(
                                '+ Tambah Satuan Baru...',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        if (val == '__add_custom_unit__') {
                          _openAddUnitDialog();
                        } else if (val != null) {
                          setState(() => _selectedUnit = val);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.add),
                    tooltip: 'Tambah Satuan Baru',
                    onPressed: _openAddUnitDialog,
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // 2. MODE VARIAN
              Text(
                'Jenis Varian',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    label: Text('Varian Tunggal'),
                    icon: Icon(Icons.looks_one_outlined),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text('Banyak Varian'),
                    icon: Icon(Icons.dashboard_customize_outlined),
                  ),
                ],
                selected: {_isMultiVariant},
                onSelectionChanged: (newSelection) {
                  setState(() => _isMultiVariant = newSelection.first);
                },
              ),
              const SizedBox(height: 20),

              // 3. FORM SESUAI MODE VARIAN
              if (!_isMultiVariant) ...[
                // --- MODE VARIAN TUNGGAL ---
                Text(
                  'Harga & Inventaris',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),

                // Harga Jual
                TextFormField(
                  controller: _priceController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [ThousandsSeparatorInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Harga Jual (Rp) *',
                    hintText: '10.000',
                    prefixText: 'Rp ',
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Harga jual wajib diisi';
                    }
                    final p = parseRupiah(val);
                    if (p < 0) return 'Harga jual tidak boleh negatif';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Harga Modal
                TextFormField(
                  controller: _costPriceController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [ThousandsSeparatorInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Harga Modal (Rp)',
                    hintText: '8.000',
                    prefixText: 'Rp ',
                    helperText: 'Opsional: untuk perhitungan laba/rugi',
                  ),
                ),
                const SizedBox(height: 16),

                // Barcode & SKU
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _barcodeController,
                        decoration: InputDecoration(
                          labelText: 'Barcode',
                          hintText: 'Scan / ketik barcode',
                          prefixIcon: const Icon(Icons.qr_code_scanner),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.camera_alt_outlined),
                            tooltip: 'Pindai Barcode Kamera',
                            onPressed: () =>
                                _scanBarcodeToController(_barcodeController),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _skuController,
                        decoration: const InputDecoration(
                          labelText: 'Kode SKU',
                          hintText: 'Cth: IDM-001',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Stok Awal (hanya ditampilkan saat tambah produk baru)
                if (!_isEditMode) ...[
                  TextFormField(
                    controller: _initialStockController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Stok Awal',
                      hintText: '0',
                      prefixIcon: const Icon(Icons.archive_outlined),
                      helperText: (_selectedUnit == 'kg' ||
                              _selectedUnit == 'meter')
                          ? 'Mendukung desimal (cth: 1.5 atau 2)'
                          : 'Jumlah persediaan awal saat ini',
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Switch Lacak Stok
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Lacak Stok'),
                  subtitle: const Text(
                    'Aktifkan untuk pemantauan peringatan stok menipis',
                  ),
                  value: _trackStock,
                  onChanged: (val) => setState(() => _trackStock = val),
                ),

                if (_trackStock) ...[
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _lowStockThresholdController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Batas Stok Menipis',
                      hintText: 'Contoh: 5',
                      prefixIcon: const Icon(Icons.warning_amber_rounded),
                      helperText:
                          'Akan ditandai Amber saat stok <= batas ambang ini',
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                // Seksi Harga Grosir
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Harga Grosir / Bertingkat',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            TextButton.icon(
                              onPressed: _addPriceTier,
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('Tambah Tingkat'),
                            ),
                          ],
                        ),
                        if (_singlePriceTiers.isEmpty)
                          Text(
                            'Belum ada harga grosir untuk produk ini.',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Theme.of(context).colorScheme.outline,
                                ),
                          )
                        else
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _singlePriceTiers.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, idx) {
                              final tier = _singlePriceTiers[idx];
                              return Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: TextFormField(
                                      controller: tier.minQtyController,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: 'Min Qty ($_selectedUnit)',
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 4,
                                    child: TextFormField(
                                      controller: tier.priceController,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        ThousandsSeparatorInputFormatter()
                                      ],
                                      decoration: const InputDecoration(
                                        labelText: 'Harga Satuan (Rp)',
                                        hintText: '9.000',
                                        isDense: true,
                                        prefixText: 'Rp ',
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color:
                                          Theme.of(context).colorScheme.error,
                                    ),
                                    tooltip: 'Hapus Tingkat',
                                    onPressed: () => _removePriceTier(idx),
                                  ),
                                ],
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ] else ...[
                // --- MODE BANYAK VARIAN ---
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Daftar Varian Produk',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _addVariantItem,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tambah Varian'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _variantItems.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final item = _variantItems[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Varian #${index + 1}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                if (_variantItems.length > 1)
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color:
                                          Theme.of(context).colorScheme.error,
                                    ),
                                    tooltip: 'Hapus Varian',
                                    onPressed: () => _removeVariantItem(index),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // Nama Varian
                            TextFormField(
                              controller: item.nameController,
                              decoration: const InputDecoration(
                                labelText: 'Nama Varian *',
                                hintText: 'Contoh: Ukuran L / Rasa Coklat',
                                isDense: true,
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Nama varian wajib diisi';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),

                            // Harga Jual & Modal
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: item.priceController,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      ThousandsSeparatorInputFormatter()
                                    ],
                                    decoration: const InputDecoration(
                                      labelText: 'Harga Jual *',
                                      hintText: '10.000',
                                      prefixText: 'Rp ',
                                      isDense: true,
                                    ),
                                    validator: (val) {
                                      if (val == null || val.trim().isEmpty) {
                                        return 'Wajib diisi';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    controller: item.costPriceController,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      ThousandsSeparatorInputFormatter()
                                    ],
                                    decoration: const InputDecoration(
                                      labelText: 'Harga Modal',
                                      hintText: '8.000',
                                      prefixText: 'Rp ',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Barcode & SKU
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: item.barcodeController,
                                    decoration: const InputDecoration(
                                      labelText: 'Barcode',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    controller: item.skuController,
                                    decoration: const InputDecoration(
                                      labelText: 'SKU',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Stok Awal (jika produk baru)
                            if (!_isEditMode) ...[
                              TextFormField(
                                controller: item.initialStockController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Stok Awal',
                                  hintText: '0',
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            // Lacak Stok & Ambang Menipis
                            Row(
                              children: [
                                Expanded(
                                  child: CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text('Lacak Stok'),
                                    value: item.trackStock,
                                    onChanged: (val) {
                                      setState(() {
                                        item.trackStock = val ?? true;
                                      });
                                    },
                                  ),
                                ),
                                if (item.trackStock)
                                  Expanded(
                                    child: TextFormField(
                                      controller:
                                          item.lowStockThresholdController,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: const InputDecoration(
                                        labelText: 'Batas Menipis',
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _addVariantItem,
                  icon: const Icon(Icons.add),
                  label: const Text('+ Tambah Varian Baru'),
                ),
              ],

              const SizedBox(height: 32),

              // 4. TOMBOL SIMPAN UTAMA (56dp, primaryActionButtonStyle)
              FilledButton(
                style: primaryActionButtonStyle,
                onPressed: _isSaving ? null : _saveProduct,
                child: _isSaving
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text(
                        'SIMPAN PRODUK',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
