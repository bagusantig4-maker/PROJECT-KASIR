import 'package:kasirku/data/repositories/providers.dart';

/// Layanan untuk mengisi data awal / contoh warung & toko kelontong di Indonesia.
class SampleDataService {
  const SampleDataService();

  static Future<void> seedSampleData({
    required ProductRepository productRepo,
    required CustomerRepository customerRepo,
    required SettingsRepository settingsRepo,
    required String storeName,
    String storeAddress = '',
    String storePhone = '',
  }) async {
    // 1. Simpan Pengaturan Toko
    await settingsRepo.saveReceiptSettings(
      ReceiptSettings(
        storeName: storeName.trim().isNotEmpty ? storeName.trim() : 'Warung Berkah Kasirku',
        storeAddress: storeAddress.trim(),
        storePhone: storePhone.trim(),
        footerNote: 'Terima kasih telah berbelanja di warung kami!\nBarang yang sudah dibeli tidak dapat ditukar.',
        paperWidth: '58mm',
        showQr: true,
      ),
    );
    await settingsRepo.setSetting('is_onboarded', 'true');

    // 2. Buat 3 Kategori Pokok
    final catSembako = await productRepo.createCategory(
      name: 'Makanan & Sembako',
      color: '#4CAF50',
      sortOrder: 1,
    );
    final catMinuman = await productRepo.createCategory(
      name: 'Minuman Segar',
      color: '#2196F3',
      sortOrder: 2,
    );
    final catRumah = await productRepo.createCategory(
      name: 'Kebutuhan Rumah',
      color: '#FF9800',
      sortOrder: 3,
    );

    // 3. Tambahkan 10 Produk Populer Warung Indonesia
    // 3.1 Indomie Goreng
    await productRepo.createProduct(
      name: 'Indomie Goreng Original',
      categoryId: catSembako.id,
      unit: 'bungkus',
      price: 3500,
      costPrice: 2800,
      barcode: '8998866200111',
      sku: 'IDM-01',
      initialStock: 50000, // 50 bungkus
    );

    // 3.2 Beras Ramos 5kg
    await productRepo.createProduct(
      name: 'Beras Ramos Super 5kg',
      categoryId: catSembako.id,
      unit: 'karung',
      price: 72000,
      costPrice: 64000,
      barcode: '8998866200112',
      sku: 'BRS-05',
      initialStock: 20000, // 20 karung
    );

    // 3.3 Minyak Goreng Bimoli 2L
    await productRepo.createProduct(
      name: 'Minyak Goreng Bimoli 2L',
      categoryId: catSembako.id,
      unit: 'pouch',
      price: 36000,
      costPrice: 31000,
      barcode: '8998866200113',
      sku: 'MYK-02',
      initialStock: 15000,
    );

    // 3.4 Telur Ayam Negeri (kg)
    await productRepo.createProduct(
      name: 'Telur Ayam Negeri',
      categoryId: catSembako.id,
      unit: 'kg',
      price: 28000,
      costPrice: 24000,
      barcode: '8998866200114',
      sku: 'TLR-01',
      initialStock: 25000, // 25 kg
    );

    // 3.5 Gula Pasir Gulaku 1kg
    await productRepo.createProduct(
      name: 'Gula Pasir Gulaku 1kg',
      categoryId: catSembako.id,
      unit: 'bungkus',
      price: 17500,
      costPrice: 15000,
      barcode: '8998866200115',
      sku: 'GLA-01',
      initialStock: 30000,
    );

    // 3.6 Kopi Kapal Api Special 165g
    await productRepo.createProduct(
      name: 'Kopi Kapal Api Special 165g',
      categoryId: catMinuman.id,
      unit: 'bungkus',
      price: 14000,
      costPrice: 11500,
      barcode: '8998866200116',
      sku: 'KPI-01',
      initialStock: 40000,
    );

    // 3.7 Teh Celup Sosro Isi 30
    await productRepo.createProduct(
      name: 'Teh Celup Sosro Isi 30',
      categoryId: catMinuman.id,
      unit: 'kotak',
      price: 7500,
      costPrice: 5500,
      barcode: '8998866200117',
      sku: 'TEH-01',
      initialStock: 30000,
    );

    // 3.8 Susu UHT Ultra Milk 250ml
    await productRepo.createProduct(
      name: 'Susu UHT Ultra Milk 250ml',
      categoryId: catMinuman.id,
      unit: 'kotak',
      variants: [
        const CreateProductVariantParam(
          name: 'Cokelat',
          price: 6500,
          costPrice: 5000,
          barcode: '8998866200118',
          sku: 'SSU-CKL',
          initialStock: 20000,
        ),
        const CreateProductVariantParam(
          name: 'Full Cream',
          price: 6500,
          costPrice: 5000,
          barcode: '8998866200119',
          sku: 'SSU-FCR',
          initialStock: 20000,
        ),
      ],
    );

    // 3.9 Sabun Mandi Lifebuoy 85g
    await productRepo.createProduct(
      name: 'Sabun Mandi Lifebuoy 85g',
      categoryId: catRumah.id,
      unit: 'batang',
      price: 4000,
      costPrice: 3000,
      barcode: '8998866200120',
      sku: 'SBN-01',
      initialStock: 50000,
    );

    // 3.10 Air Mineral Aqua 600ml
    await productRepo.createProduct(
      name: 'Air Mineral Aqua 600ml',
      categoryId: catMinuman.id,
      unit: 'botol',
      price: 3500,
      costPrice: 2400,
      barcode: '8998866200121',
      sku: 'AQA-01',
      initialStock: 60000,
    );

    // 4. Tambahkan 1 Pelanggan Contoh
    await customerRepo.createCustomer(
      name: 'Pak Budi (Pelanggan Setia)',
      phone: '081234567890',
      note: 'Alamat: Jl. Melati No. 4 (Tetangga depan warung)',
    );
  }
}
