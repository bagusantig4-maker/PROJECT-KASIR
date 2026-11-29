import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/printing/printer_settings_screen.dart';
import 'package:kasirku/features/printing/receipt_service.dart';

/// Layar Pengaturan Toko, Informasi Struk, dan Konfigurasi Printer Thermal Kasirku.
class StoreSettingsScreen extends ConsumerStatefulWidget {
  const StoreSettingsScreen({super.key});

  @override
  ConsumerState<StoreSettingsScreen> createState() =>
      _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends ConsumerState<StoreSettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _storeNameController;
  late TextEditingController _storeAddressController;
  late TextEditingController _storePhoneController;
  late TextEditingController _footerNoteController;
  late TextEditingController _taxPercentController;
  late TextEditingController _qrisImagePathController;
  late TextEditingController _bankNameController;
  late TextEditingController _bankAccountNumberController;
  late TextEditingController _bankAccountHolderController;

  String _paperWidth = '58mm';
  bool _showQr = true;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _storeNameController = TextEditingController();
    _storeAddressController = TextEditingController();
    _storePhoneController = TextEditingController();
    _footerNoteController = TextEditingController();
    _taxPercentController = TextEditingController(text: '0');
    _qrisImagePathController = TextEditingController();
    _bankNameController = TextEditingController();
    _bankAccountNumberController = TextEditingController();
    _bankAccountHolderController = TextEditingController();
    _loadSettings();
  }

  @override
  void dispose() {
    _storeNameController.dispose();
    _storeAddressController.dispose();
    _storePhoneController.dispose();
    _footerNoteController.dispose();
    _taxPercentController.dispose();
    _qrisImagePathController.dispose();
    _bankNameController.dispose();
    _bankAccountNumberController.dispose();
    _bankAccountHolderController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final repo = ref.read(settingsRepositoryProvider);
    final settings = await repo.getReceiptSettings();

    if (mounted) {
      setState(() {
        _storeNameController.text = settings.storeName;
        _storeAddressController.text = settings.storeAddress;
        _storePhoneController.text = settings.storePhone;
        _footerNoteController.text = settings.footerNote;
        _taxPercentController.text = settings.defaultTaxPercent.toString();
        _qrisImagePathController.text = settings.qrisImagePath;
        _bankNameController.text = settings.bankName;
        _bankAccountNumberController.text = settings.bankAccountNumber;
        _bankAccountHolderController.text = settings.bankAccountHolder;
        _paperWidth = settings.paperWidth;
        _showQr = settings.showQr;
        _isLoading = false;
      });
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final repo = ref.read(settingsRepositoryProvider);
    final current = await repo.getReceiptSettings();
    final newSettings = current.copyWith(
      storeName: _storeNameController.text.trim().isNotEmpty
          ? _storeNameController.text.trim()
          : 'Kasirku Store',
      storeAddress: _storeAddressController.text.trim(),
      storePhone: _storePhoneController.text.trim(),
      footerNote: _footerNoteController.text.trim(),
      paperWidth: _paperWidth,
      showQr: _showQr,
      defaultTaxPercent: int.tryParse(_taxPercentController.text.trim()) ?? 0,
      qrisImagePath: _qrisImagePathController.text.trim(),
      bankName: _bankNameController.text.trim(),
      bankAccountNumber: _bankAccountNumberController.text.trim(),
      bankAccountHolder: _bankAccountHolderController.text.trim(),
    );

    await repo.saveReceiptSettings(newSettings);

    if (mounted) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pengaturan toko & struk berhasil disimpan!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _printTestReceipt() async {
    final repo = ref.read(settingsRepositoryProvider);
    final current = await repo.getReceiptSettings();
    final settings = current.copyWith(
      storeName: _storeNameController.text.trim().isNotEmpty
          ? _storeNameController.text.trim()
          : 'Kasirku Store',
      storeAddress: _storeAddressController.text.trim(),
      storePhone: _storePhoneController.text.trim(),
      footerNote: _footerNoteController.text.trim(),
      paperWidth: _paperWidth,
      showQr: _showQr,
      defaultTaxPercent: int.tryParse(_taxPercentController.text.trim()) ?? 0,
      qrisImagePath: _qrisImagePathController.text.trim(),
      bankName: _bankNameController.text.trim(),
      bankAccountNumber: _bankAccountNumberController.text.trim(),
      bankAccountHolder: _bankAccountHolderController.text.trim(),
    );

    // Dummy Transaction untuk Test Print
    final now = DateTime.now();
    final testTx = TransactionWithDetails(
      transaction: Transaction(
        id: 'test-tx',
        number: 'TEST-0001',
        status: 'completed',
        subtotal: 35000,
        discountTotal: 5000,
        taxTotal: 0,
        total: 30000,
        createdAt: now,
        updatedAt: now,
      ),
      items: [
        TransactionItem(
          id: 'item-1',
          transactionId: 'test-tx',
          variantId: 'v1',
          nameSnapshot: 'Contoh Produk A',
          unitSnapshot: 'pcs',
          qty: 2000, // 2 pcs
          unitPrice: 15000,
          costPrice: 10000,
          discount: 0,
          lineTotal: 30000,
          createdAt: now,
          updatedAt: now,
        ),
        TransactionItem(
          id: 'item-2',
          transactionId: 'test-tx',
          variantId: 'v2',
          nameSnapshot: 'Contoh Produk B',
          unitSnapshot: 'pcs',
          qty: 1000,
          unitPrice: 5000,
          costPrice: 3000,
          discount: 0,
          lineTotal: 5000,
          createdAt: now,
          updatedAt: now,
        ),
      ],
      payments: [
        Payment(
          id: 'pay-1',
          transactionId: 'test-tx',
          method: 'cash',
          amount: 50000,
          paidAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    try {
      const receiptService = ReceiptService();
      await receiptService.printReceipt(
        transaction: testTx,
        settings: settings,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Uji cetak gagal: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Toko & Struk'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 1. Seksi Informasi Toko
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.storefront, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Identitas Toko',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _storeNameController,
                      decoration: const InputDecoration(
                        labelText: 'Nama Toko *',
                        hintText: 'Cth: Toko Berkah Jaya',
                        prefixIcon: Icon(Icons.business_outlined),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Nama toko wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _storeAddressController,
                      decoration: const InputDecoration(
                        labelText: 'Alamat Toko',
                        hintText: 'Cth: Jl. Raya Mawar No. 12',
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _storePhoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Nomor WhatsApp / Telepon Toko',
                        hintText: 'Cth: 081234567890',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 2. Seksi Konfigurasi Struk & Printer
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.print, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Konfigurasi Struk & Printer',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Pilihan Lebar Kertas Thermal
                    const Text(
                      'Lebar Kertas Printer Thermal:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: '58mm',
                          label: Text('58 mm (Portabel)'),
                          icon: Icon(Icons.receipt),
                        ),
                        ButtonSegment(
                          value: '80mm',
                          label: Text('80 mm (Desktop)'),
                          icon: Icon(Icons.receipt_long),
                        ),
                      ],
                      selected: {_paperWidth},
                      onSelectionChanged: (val) {
                        setState(() => _paperWidth = val.first);
                      },
                    ),
                    const SizedBox(height: 16),

                    // Catatan Kaki Struk
                    TextFormField(
                      controller: _footerNoteController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Pesan Footer Struk',
                        hintText: 'Cth: Terima kasih! Barang yang dibeli tidak dapat ditukar.',
                        prefixIcon: Icon(Icons.notes_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Switch Tampilkan QR Code di Struk
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Cetak QR Code di Struk'),
                      subtitle: const Text('Mencetak kode QR nota untuk verifikasi keaslian transaksi'),
                      value: _showQr,
                      onChanged: (val) => setState(() => _showQr = val),
                    ),
                    const SizedBox(height: 8),

                    // Pajak Default
                    TextFormField(
                      controller: _taxPercentController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Tarif Pajak Penjualan Default (%)',
                        hintText: '0',
                        suffixText: '%',
                        helperText: 'Isi 0 jika toko tidak memungut pajak',
                        prefixIcon: Icon(Icons.percent_outlined),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Tombol Pintas ke Layar Kelola Printer Thermal
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 46),
                      ),
                      icon: const Icon(Icons.settings_bluetooth_rounded),
                      label: const Text('Kelola Printer (Scan, Feed & Uji Cetak)'),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PrinterSettingsScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 3. Seksi Pengaturan Pembayaran
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.payment, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Pengaturan Pembayaran',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // QRIS Statis
                    Text(
                      'QRIS Statis',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Masukkan path gambar QRIS statis toko Anda',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _qrisImagePathController,
                      decoration: const InputDecoration(
                        labelText: 'Path Gambar QRIS',
                        hintText: '/storage/emulated/0/DCIM/qris.png',
                        prefixIcon: Icon(Icons.qr_code_2),
                      ),
                    ),
                    const SizedBox(height: 20),

                    const Divider(),
                    const SizedBox(height: 12),

                    // Transfer Bank
                    Text(
                      'Transfer Bank',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Informasi rekening toko untuk pembayaran via transfer',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _bankNameController,
                      decoration: const InputDecoration(
                        labelText: 'Nama Bank',
                        hintText: 'BCA, BRI, Mandiri, dll',
                        prefixIcon: Icon(Icons.account_balance_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _bankAccountNumberController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Nomor Rekening',
                        hintText: '1234567890',
                        prefixIcon: Icon(Icons.credit_card_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _bankAccountHolderController,
                      decoration: const InputDecoration(
                        labelText: 'Nama Pemilik Rekening',
                        hintText: 'a/n ...',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Tombol Uji Cetak & Simpan
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.print_outlined),
              label: const Text('Uji Coba Cetak Struk (Test Print)'),
              onPressed: _printTestReceipt,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.save),
              label: Text(_isSaving ? 'Menyimpan...' : 'Simpan Pengaturan'),
              onPressed: _isSaving ? null : _saveSettings,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
