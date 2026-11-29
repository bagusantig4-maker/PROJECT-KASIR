import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:kasirku/data/db/database.dart';

/// Model template diskon / promo belanja toko.
class DiscountTemplate {
  final String id;
  final String name;
  final bool isPercent;
  final double value; // Persentase (mis. 10.0) atau nominal Rupiah (mis. 5000)

  const DiscountTemplate({
    required this.id,
    required this.name,
    required this.isPercent,
    required this.value,
  });

  DiscountTemplate copyWith({
    String? id,
    String? name,
    bool? isPercent,
    double? value,
  }) =>
      DiscountTemplate(
        id: id ?? this.id,
        name: name ?? this.name,
        isPercent: isPercent ?? this.isPercent,
        value: value ?? this.value,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isPercent': isPercent,
        'value': value,
      };

  factory DiscountTemplate.fromJson(Map<String, dynamic> json) => DiscountTemplate(
        id: json['id'] as String,
        name: json['name'] as String,
        isPercent: json['isPercent'] as bool? ?? false,
        value: (json['value'] as num?)?.toDouble() ?? 0.0,
      );
}

/// Data class untuk preferensi dan informasi struk toko serta konfigurasi printer thermal.
class ReceiptSettings {
  final String storeName;
  final String storeAddress;
  final String storePhone;
  final String footerNote;
  final String paperWidth; // '58mm' atau '80mm'
  final bool showQr;
  final int defaultTaxPercent;
  final String qrisImagePath;
  final String bankName;
  final String bankAccountNumber;
  final String bankAccountHolder;
  final String defaultPrinterName;
  final String defaultPrinterUrl;
  final int feedLines;
  final bool autoPrint;
  final bool showNotesOnCustomerReceipt; // Toggle catatan meja di struk kasir
  final bool showWatermark; // Toggle watermark Kasirku
  final String watermarkText;

  const ReceiptSettings({
    this.storeName = 'Kasirku Store',
    this.storeAddress = '',
    this.storePhone = '',
    this.footerNote = 'Terima kasih atas kunjungan Anda!\nBarang yang sudah dibeli tidak dapat ditukar.',
    this.paperWidth = '58mm',
    this.showQr = true,
    this.defaultTaxPercent = 0,
    this.qrisImagePath = '',
    this.bankName = '',
    this.bankAccountNumber = '',
    this.bankAccountHolder = '',
    this.defaultPrinterName = '',
    this.defaultPrinterUrl = '',
    this.feedLines = 2,
    this.autoPrint = false,
    this.showNotesOnCustomerReceipt = true,
    this.showWatermark = true,
    this.watermarkText = 'Powered by Kasirku',
  });

  bool get is58mm => paperWidth == '58mm';
  bool get is80mm => paperWidth == '80mm';
  int get charsPerLine => is58mm ? 32 : 48;

  ReceiptSettings copyWith({
    String? storeName,
    String? storeAddress,
    String? storePhone,
    String? footerNote,
    String? paperWidth,
    bool? showQr,
    int? defaultTaxPercent,
    String? qrisImagePath,
    String? bankName,
    String? bankAccountNumber,
    String? bankAccountHolder,
    String? defaultPrinterName,
    String? defaultPrinterUrl,
    int? feedLines,
    bool? autoPrint,
    bool? showNotesOnCustomerReceipt,
    bool? showWatermark,
    String? watermarkText,
  }) {
    return ReceiptSettings(
      storeName: storeName ?? this.storeName,
      storeAddress: storeAddress ?? this.storeAddress,
      storePhone: storePhone ?? this.storePhone,
      footerNote: footerNote ?? this.footerNote,
      paperWidth: paperWidth ?? this.paperWidth,
      showQr: showQr ?? this.showQr,
      defaultTaxPercent: defaultTaxPercent ?? this.defaultTaxPercent,
      qrisImagePath: qrisImagePath ?? this.qrisImagePath,
      bankName: bankName ?? this.bankName,
      bankAccountNumber: bankAccountNumber ?? this.bankAccountNumber,
      bankAccountHolder: bankAccountHolder ?? this.bankAccountHolder,
      defaultPrinterName: defaultPrinterName ?? this.defaultPrinterName,
      defaultPrinterUrl: defaultPrinterUrl ?? this.defaultPrinterUrl,
      feedLines: feedLines ?? this.feedLines,
      autoPrint: autoPrint ?? this.autoPrint,
      showNotesOnCustomerReceipt: showNotesOnCustomerReceipt ?? this.showNotesOnCustomerReceipt,
      showWatermark: showWatermark ?? this.showWatermark,
      watermarkText: watermarkText ?? this.watermarkText,
    );
  }
}

/// Repository untuk membaca dan memperbarui tabel Settings.
class SettingsRepository {
  final AppDatabase _db;

  SettingsRepository(this._db);

  /// Mengambil semua pengaturan sebagai key-value map.
  Future<Map<String, String>> getAllSettings() async {
    final rows = await _db.select(_db.settings).get();
    final map = <String, String>{};
    for (final row in rows) {
      map[row.key] = row.value;
    }
    return map;
  }

  /// Mengamati perubahan pengaturan secara reaktif.
  Stream<Map<String, String>> watchAllSettings() {
    return _db.select(_db.settings).watch().map((rows) {
      final map = <String, String>{};
      for (final row in rows) {
        map[row.key] = row.value;
      }
      return map;
    });
  }

  /// Mengambil nilai satu setting dengan default value.
  Future<String> getSetting(String key, {String defaultValue = ''}) async {
    final row = await (_db.select(_db.settings)
          ..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value ?? defaultValue;
  }

  /// Menyimpan satu nilai setting (upsert).
  Future<void> setSetting(String key, String value) async {
    await _db.into(_db.settings).insertOnConflictUpdate(
          SettingsCompanion(
            key: Value(key),
            value: Value(value),
            updatedAt: Value(DateTime.now()),
          ),
        );
  }

  /// Menyimpan sekumpulan pengaturan sekaligus.
  Future<void> setSettings(Map<String, String> entries) async {
    await _db.transaction(() async {
      for (final e in entries.entries) {
        await setSetting(e.key, e.value);
      }
    });
  }

  /// Mengambil konfigurasi struk lengkap.
  Future<ReceiptSettings> getReceiptSettings() async {
    final map = await getAllSettings();
    return ReceiptSettings(
      storeName: map['nama_toko']?.isNotEmpty == true
          ? map['nama_toko']!
          : 'Kasirku Store',
      storeAddress: map['alamat_toko'] ?? '',
      storePhone: map['no_hp_toko'] ?? '',
      footerNote: map['catatan_kaki']?.isNotEmpty == true
          ? map['catatan_kaki']!
          : 'Terima kasih atas kunjungan Anda!\nBarang yang sudah dibeli tidak dapat ditukar.',
      paperWidth: map['lebar_kertas'] == '80mm' ? '80mm' : '58mm',
      showQr: map['tampilkan_qr'] != 'false',
      defaultTaxPercent: int.tryParse(map['pajak_persen'] ?? '0') ?? 0,
      qrisImagePath: map['qris_image_path'] ?? '',
      bankName: map['nama_bank'] ?? '',
      bankAccountNumber: map['no_rekening'] ?? '',
      bankAccountHolder: map['nama_pemilik_rekening'] ?? '',
      defaultPrinterName: map['default_printer_name'] ?? '',
      defaultPrinterUrl: map['default_printer_url'] ?? '',
      feedLines: int.tryParse(map['printer_feed_lines'] ?? '2') ?? 2,
      autoPrint: map['auto_print_receipt'] == 'true',
      showNotesOnCustomerReceipt: map['tampilkan_catatan_struk'] != 'false',
      showWatermark: map['tampilkan_watermark'] != 'false',
      watermarkText: map['watermark_text'] ?? 'Powered by Kasirku',
    );
  }

  /// Mengamati konfigurasi struk secara reaktif.
  Stream<ReceiptSettings> watchReceiptSettings() {
    return watchAllSettings().map((map) {
      return ReceiptSettings(
        storeName: map['nama_toko']?.isNotEmpty == true
            ? map['nama_toko']!
            : 'Kasirku Store',
        storeAddress: map['alamat_toko'] ?? '',
        storePhone: map['no_hp_toko'] ?? '',
        footerNote: map['catatan_kaki']?.isNotEmpty == true
            ? map['catatan_kaki']!
            : 'Terima kasih atas kunjungan Anda!\nBarang yang sudah dibeli tidak dapat ditukar.',
        paperWidth: map['lebar_kertas'] == '80mm' ? '80mm' : '58mm',
        showQr: map['tampilkan_qr'] != 'false',
        defaultTaxPercent: int.tryParse(map['pajak_persen'] ?? '0') ?? 0,
        qrisImagePath: map['qris_image_path'] ?? '',
        bankName: map['nama_bank'] ?? '',
        bankAccountNumber: map['no_rekening'] ?? '',
        bankAccountHolder: map['nama_pemilik_rekening'] ?? '',
        defaultPrinterName: map['default_printer_name'] ?? '',
        defaultPrinterUrl: map['default_printer_url'] ?? '',
        feedLines: int.tryParse(map['printer_feed_lines'] ?? '2') ?? 2,
        autoPrint: map['auto_print_receipt'] == 'true',
        showNotesOnCustomerReceipt: map['tampilkan_catatan_struk'] != 'false',
        showWatermark: map['tampilkan_watermark'] != 'false',
        watermarkText: map['watermark_text'] ?? 'Powered by Kasirku',
      );
    });
  }

  /// Menyimpan konfigurasi struk ke database.
  Future<void> saveReceiptSettings(ReceiptSettings settings) async {
    await setSettings({
      'nama_toko': settings.storeName,
      'alamat_toko': settings.storeAddress,
      'no_hp_toko': settings.storePhone,
      'catatan_kaki': settings.footerNote,
      'lebar_kertas': settings.paperWidth,
      'tampilkan_qr': settings.showQr ? 'true' : 'false',
      'pajak_persen': settings.defaultTaxPercent.toString(),
      'qris_image_path': settings.qrisImagePath,
      'nama_bank': settings.bankName,
      'no_rekening': settings.bankAccountNumber,
      'nama_pemilik_rekening': settings.bankAccountHolder,
      'default_printer_name': settings.defaultPrinterName,
      'default_printer_url': settings.defaultPrinterUrl,
      'printer_feed_lines': settings.feedLines.toString(),
      'auto_print_receipt': settings.autoPrint ? 'true' : 'false',
      'tampilkan_catatan_struk': settings.showNotesOnCustomerReceipt ? 'true' : 'false',
      'tampilkan_watermark': settings.showWatermark ? 'true' : 'false',
      'watermark_text': settings.watermarkText,
    });
  }

  /// Template diskon bawaan jika belum ada yang disimpan
  static const List<DiscountTemplate> defaultDiscountTemplates = [
    DiscountTemplate(id: 'disc-member', name: 'Diskon Member 5%', isPercent: true, value: 5.0),
    DiscountTemplate(id: 'disc-promo-10', name: 'Promo Spesial 10%', isPercent: true, value: 10.0),
    DiscountTemplate(id: 'disc-pot-5k', name: 'Potongan Rp5.000', isPercent: false, value: 5000),
    DiscountTemplate(id: 'disc-pot-10k', name: 'Voucher Belanja Rp10.000', isPercent: false, value: 10000),
  ];

  /// Mengambil daftar template diskon yang tersimpan.
  Future<List<DiscountTemplate>> getDiscountTemplates() async {
    final raw = await getSetting('discount_templates');
    if (raw.trim().isEmpty) return defaultDiscountTemplates;
    try {
      final List decoded = jsonDecode(raw);
      return decoded.map((item) => DiscountTemplate.fromJson(item as Map<String, dynamic>)).toList();
    } catch (_) {
      return defaultDiscountTemplates;
    }
  }

  /// Mengamati daftar template diskon secara reaktif.
  Stream<List<DiscountTemplate>> watchDiscountTemplates() {
    return watchAllSettings().map((map) {
      final raw = map['discount_templates'];
      if (raw == null || raw.trim().isEmpty) return defaultDiscountTemplates;
      try {
        final List decoded = jsonDecode(raw);
        return decoded.map((item) => DiscountTemplate.fromJson(item as Map<String, dynamic>)).toList();
      } catch (_) {
        return defaultDiscountTemplates;
      }
    });
  }

  /// Menyimpan atau memperbarui satu template diskon.
  Future<void> saveDiscountTemplate(DiscountTemplate template) async {
    final current = await getDiscountTemplates();
    final updated = List<DiscountTemplate>.from(current);
    final idx = updated.indexWhere((t) => t.id == template.id);
    if (idx >= 0) {
      updated[idx] = template;
    } else {
      updated.add(template);
    }
    await setSetting('discount_templates', jsonEncode(updated.map((t) => t.toJson()).toList()));
  }

  /// Menghapus satu template diskon berdasarkan ID.
  Future<void> deleteDiscountTemplate(String id) async {
    final current = await getDiscountTemplates();
    final updated = current.where((t) => t.id != id).toList();
    await setSetting('discount_templates', jsonEncode(updated.map((t) => t.toJson()).toList()));
  }

  /// Satuan bawaan aplikasi
  static const List<String> defaultUnits = [
    'pcs',
    'kg',
    'gram',
    'liter',
    'meter',
    'bungkus',
    'dus',
    'porsi',
    'botol',
    'box',
  ];

  /// Mengambil daftar satuan kustom yang dibuat pengguna dari database settings.
  Future<List<String>> getCustomUnits() async {
    final raw = await getSetting('custom_units');
    if (raw.trim().isEmpty) return [];
    return raw
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// Mengamati daftar semua satuan yang tersedia (default + kustom + dari produk yang sudah ada).
  Future<List<String>> getAllAvailableUnits() async {
    final custom = await getCustomUnits();
    
    // Ambil juga satuan unik dari tabel produk yang mungkin diimpor via CSV
    final productRows = await _db.select(_db.products).get();
    final fromProducts = productRows
        .map((p) => p.unit.trim())
        .where((u) => u.isNotEmpty)
        .toSet();

    final setOfUnits = <String>{
      ...defaultUnits,
      ...custom,
      ...fromProducts,
    };
    return setOfUnits.toList();
  }

  /// Menambah satuan kustom baru ke database settings.
  Future<void> addCustomUnit(String unit) async {
    final trimmed = unit.trim();
    if (trimmed.isEmpty) return;

    final current = await getCustomUnits();
    if (!current.any((u) => u.toLowerCase() == trimmed.toLowerCase())) {
      current.add(trimmed);
      await setSetting('custom_units', current.join(','));
    }
  }

  /// Menghapus satuan kustom dari database settings.
  Future<void> deleteCustomUnit(String unit) async {
    final trimmed = unit.trim().toLowerCase();
    final current = await getCustomUnits();
    current.removeWhere((u) => u.toLowerCase() == trimmed);
    await setSetting('custom_units', current.join(','));
  }
}
