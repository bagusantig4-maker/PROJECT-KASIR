import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/motion/motion.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/printing/bluetooth_printer_service.dart';
import 'package:kasirku/features/printing/receipt_service.dart';

/// Layar Kelola Printer Thermal Bluetooth & USB Kasirku.
/// Menyediakan pemindaian perangkat printer, pairing/koneksi printer default,
/// pemilihan ukuran kertas (58mm/80mm), feed lines, auto-print, dan uji cetak (test print).
class PrinterSettingsScreen extends ConsumerStatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  ConsumerState<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends ConsumerState<PrinterSettingsScreen> {
  List<BluetoothPrinterDevice> _discoveredPrinters = [];
  bool _isScanning = false;
  bool _isTesting = false;
  String? _scanError;

  @override
  void initState() {
    super.initState();
    _scanPrinters();
  }

  Future<void> _scanPrinters() async {
    setState(() {
      _isScanning = true;
      _scanError = null;
    });

    try {
      const btService = BluetoothPrinterService();
      final devices = await btService.getBondedDevices();

      if (mounted) {
        setState(() {
          _discoveredPrinters = devices;
          _isScanning = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _scanError = e.toString();
          _isScanning = false;
        });
      }
    }
  }

  Future<void> _showManualPrinterDialog(ReceiptSettings settings) async {
    MotionTokens.lightImpact();
    final nameController = TextEditingController(text: settings.defaultPrinterName);
    final addressController = TextEditingController(text: settings.defaultPrinterUrl);

    await showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Atur Printer Manual'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Masukkan nama dan MAC address printer Bluetooth (contoh: 00:11:22:33:44:55):',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Nama Printer',
                hintText: 'Cth: POS-58, MTP-II, RPP02N',
                prefixIcon: Icon(Icons.print_outlined),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: addressController,
              decoration: const InputDecoration(
                labelText: 'Bluetooth MAC Address',
                hintText: 'Cth: 66:32:B1:20:9A:14',
                prefixIcon: Icon(Icons.bluetooth_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final address = addressController.text.trim();
              final repo = ref.read(settingsRepositoryProvider);
              final updated = settings.copyWith(
                defaultPrinterName: name,
                defaultPrinterUrl: address,
              );
              await repo.saveReceiptSettings(updated);
              if (dialogCtx.mounted) Navigator.pop(dialogCtx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(name.isNotEmpty
                        ? 'Printer diatur ke: $name ($address)'
                        : 'Pengaturan printer dikosongkan'),
                  ),
                );
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _setDefaultPrinter(BluetoothPrinterDevice printer, ReceiptSettings settings) async {
    MotionTokens.mediumImpact();
    final repo = ref.read(settingsRepositoryProvider);
    final updated = settings.copyWith(
      defaultPrinterName: printer.name,
      defaultPrinterUrl: printer.address,
    );
    await repo.saveReceiptSettings(updated);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Printer default diatur ke: ${printer.name}'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _disconnectPrinter(ReceiptSettings settings) async {
    MotionTokens.lightImpact();
    final repo = ref.read(settingsRepositoryProvider);
    final updated = settings.copyWith(
      defaultPrinterName: '',
      defaultPrinterUrl: '',
    );
    await repo.saveReceiptSettings(updated);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Printer default diputuskan'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  TransactionWithDetails _createTestTransaction({bool isKitchen = false}) {
    final now = DateTime.now();
    return TransactionWithDetails(
      transaction: Transaction(
        id: 'test-print-tx',
        number: isKitchen ? 'DAPUR-001' : 'TEST-0001',
        status: 'completed',
        subtotal: 45000,
        discountTotal: 5000,
        taxTotal: 0,
        total: 40000,
        note: 'Meja 3 (Bungkus Terpisah)',
        createdAt: now,
        updatedAt: now,
      ),
      items: [
        TransactionItem(
          id: 'item-1',
          transactionId: 'test-print-tx',
          variantId: 'v1',
          nameSnapshot: 'Kopi Susu Gula Aren',
          unitSnapshot: 'cup',
          qty: 2000,
          unitPrice: 15000,
          costPrice: 8000,
          discount: 0,
          lineTotal: 30000,
          createdAt: now,
          updatedAt: now,
        ),
        TransactionItem(
          id: 'item-2',
          transactionId: 'test-print-tx',
          variantId: 'v2',
          nameSnapshot: 'Roti Bakar Cokelat Keju',
          unitSnapshot: 'porsi',
          qty: 1000,
          unitPrice: 15000,
          costPrice: 7000,
          discount: 0,
          lineTotal: 15000,
          createdAt: now,
          updatedAt: now,
        ),
      ],
      payments: [
        Payment(
          id: 'pay-1',
          transactionId: 'test-print-tx',
          method: 'cash',
          amount: 50000,
          paidAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );
  }

  Future<void> _runTestPrint(ReceiptSettings settings, {bool isKitchen = false}) async {
    setState(() => _isTesting = true);
    MotionTokens.lightImpact();

    try {
      const receiptService = ReceiptService();
      final testTx = _createTestTransaction(isKitchen: isKitchen);

      if (settings.defaultPrinterUrl.isNotEmpty) {
        final success = isKitchen
            ? await receiptService.directPrintKitchenReceipt(
                transaction: testTx,
                settings: settings,
              )
            : await receiptService.directPrintReceipt(
                transaction: testTx,
                settings: settings,
              );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                success
                    ? (isKitchen
                        ? 'Struk dapur berhasil dicetak ke ${settings.defaultPrinterName}!'
                        : 'Uji cetak berhasil ke ${settings.defaultPrinterName}!')
                    : 'Gagal mencetak. Pastikan printer menyala & terhubung.',
              ),
              backgroundColor: success ? Colors.green : Theme.of(context).colorScheme.error,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pilih salah satu printer Bluetooth di daftar di atas terlebih dahulu!'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Uji cetak gagal: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isTesting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final settingsAsync = ref.watch(receiptSettingsStreamProvider);
    final settings = settingsAsync.value ?? const ReceiptSettings();
    final hasDefaultPrinter = settings.defaultPrinterName.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Printer'),
        actions: [
          IconButton(
            icon: _isScanning
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            tooltip: 'Pindai Ulang Perangkat',
            onPressed: _isScanning ? null : _scanPrinters,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          // 1. Banner Status Printer Aktif
          Card(
            color: hasDefaultPrinter
                ? (isDark ? Colors.teal.withValues(alpha: 0.15) : Colors.teal.shade50)
                : (isDark ? Colors.amber.withValues(alpha: 0.15) : Colors.amber.shade50),
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.borderLg,
              side: BorderSide(
                color: hasDefaultPrinter
                    ? (isDark ? Colors.teal.shade700 : Colors.teal.shade300)
                    : (isDark ? Colors.amber.shade700 : Colors.amber.shade300),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: hasDefaultPrinter
                        ? (isDark ? Colors.teal.shade800 : Colors.teal.shade100)
                        : (isDark ? Colors.amber.shade800 : Colors.amber.shade100),
                    foregroundColor: hasDefaultPrinter
                        ? (isDark ? Colors.teal.shade200 : Colors.teal.shade800)
                        : (isDark ? Colors.amber.shade200 : Colors.amber.shade900),
                    child: Icon(hasDefaultPrinter ? Icons.print : Icons.print_disabled_outlined),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hasDefaultPrinter ? 'Printer Terhubung' : 'Belum Ada Printer',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: hasDefaultPrinter
                                ? (isDark ? Colors.teal.shade300 : Colors.teal.shade900)
                                : (isDark ? Colors.amber.shade400 : Colors.amber.shade900),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasDefaultPrinter ? settings.defaultPrinterName : 'Mode Dialog Sistem',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          hasDefaultPrinter
                              ? 'Kertas: ${settings.paperWidth} (${settings.charsPerLine} kolom)'
                              : 'Struk dicetak melalui dialog printer Android',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasDefaultPrinter)
                    IconButton(
                      icon: const Icon(Icons.link_off_rounded),
                      tooltip: 'Putuskan Printer Default',
                      onPressed: () => _disconnectPrinter(settings),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 2. Daftar Printer yang Ditemukan
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Perangkat Printer Terdeteksi',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.outline,
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.bluetooth_searching_rounded, size: 16),
                label: const Text('Cari Lagi'),
                onPressed: _isScanning ? null : _scanPrinters,
              ),
            ],
          ),
          const SizedBox(height: 6),

          if (_isScanning)
            Card(
              shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
              child: const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Sedang memindai printer Bluetooth & USB...'),
                    ],
                  ),
                ),
              ),
            )
          else if (_scanError != null)
            Card(
              color: theme.colorScheme.errorContainer.withValues(alpha: 0.3),
              shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: theme.colorScheme.error),
                    const SizedBox(width: 12),
                    Expanded(child: Text('Gagal memindai: $_scanError')),
                  ],
                ),
              ),
            )
          else if (_discoveredPrinters.isEmpty)
            Card(
              shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      Icons.bluetooth_searching,
                      size: 40,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Belum Ada Printer Bluetooth Terhubung',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pastikan printer thermal menyala dan sudah di-pairing di Pengaturan Bluetooth HP (PIN pairing biasanya: 0000 atau 1234). Setelah dipasangkan, tekan tombol Pindai Ulang di bawah.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Pindai Ulang'),
                          onPressed: _scanPrinters,
                        ),
                        const SizedBox(width: 10),
                        FilledButton.tonalIcon(
                          icon: const Icon(Icons.edit_note, size: 18),
                          label: const Text('Atur Manual'),
                          onPressed: () => _showManualPrinterDialog(settings),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              shape: RoundedRectangleBorder(borderRadius: AppRadii.borderLg),
              clipBehavior: Clip.antiAlias,
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _discoveredPrinters.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final printer = _discoveredPrinters[index];
                  final isCurrent = printer.name == settings.defaultPrinterName;

                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isCurrent ? theme.colorScheme.primary : Colors.grey.shade200,
                      foregroundColor: isCurrent ? Colors.white : Colors.grey.shade800,
                      child: const Icon(Icons.print_rounded),
                    ),
                    title: Text(
                      printer.name,
                      style: TextStyle(
                        fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      printer.address.isNotEmpty ? printer.address : 'Siap dihubungkan',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                    trailing: isCurrent
                        ? const Chip(
                            label: Text('Default', style: TextStyle(fontSize: 11)),
                            avatar: Icon(Icons.check, size: 14),
                          )
                        : FilledButton.tonal(
                            onPressed: () => _setDefaultPrinter(printer, settings),
                            child: const Text('Pilih'),
                          ),
                  );
                },
              ),
            ),
          const SizedBox(height: 20),

          // 3. Konfigurasi Kertas & Struk Thermal
          Text(
            'Konfigurasi Kertas & Format Struk',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            shape: RoundedRectangleBorder(borderRadius: AppRadii.borderLg),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Lebar Kertas
                  Text('Ukuran Lebar Kertas Thermal', style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: '58mm',
                        label: Text('58 mm (32 Kolom)'),
                        icon: Icon(Icons.receipt_outlined),
                      ),
                      ButtonSegment(
                        value: '80mm',
                        label: Text('80 mm (48 Kolom)'),
                        icon: Icon(Icons.receipt_long_outlined),
                      ),
                    ],
                    selected: {settings.paperWidth},
                    onSelectionChanged: (val) async {
                      MotionTokens.selectionClick();
                      final repo = ref.read(settingsRepositoryProvider);
                      await repo.saveReceiptSettings(settings.copyWith(paperWidth: val.first));
                    },
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 8),

                  // Feed lines (Jarak potong kertas)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Jarak Potong Kertas (Feed Lines)', style: TextStyle(fontWeight: FontWeight.w600)),
                          Text(
                            'Jumlah baris kosong ekstra sebelum dipotong',
                            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                          ),
                        ],
                      ),
                      DropdownButton<int>(
                        value: settings.feedLines,
                        items: const [
                          DropdownMenuItem(value: 1, child: Text('1 baris')),
                          DropdownMenuItem(value: 2, child: Text('2 baris')),
                          DropdownMenuItem(value: 3, child: Text('3 baris')),
                          DropdownMenuItem(value: 4, child: Text('4 baris')),
                          DropdownMenuItem(value: 5, child: Text('5 baris')),
                        ],
                        onChanged: (val) async {
                          if (val == null) return;
                          MotionTokens.selectionClick();
                          final repo = ref.read(settingsRepositoryProvider);
                          await repo.saveReceiptSettings(settings.copyWith(feedLines: val));
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Auto Print
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cetak Struk Otomatis'),
                    subtitle: const Text('Langsung kirim ke printer setelah transaksi checkout berhasil'),
                    value: settings.autoPrint,
                    onChanged: (val) async {
                      MotionTokens.selectionClick();
                      final repo = ref.read(settingsRepositoryProvider);
                      await repo.saveReceiptSettings(settings.copyWith(autoPrint: val));
                    },
                  ),

                  // QR Nota
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cetak QR Code Nota'),
                    subtitle: const Text('Tampilkan kode QR nomor transaksi di bagian bawah struk'),
                    value: settings.showQr,
                    onChanged: (val) async {
                      MotionTokens.selectionClick();
                      final repo = ref.read(settingsRepositoryProvider);
                      await repo.saveReceiptSettings(settings.copyWith(showQr: val));
                    },
                  ),

                  // Catatan di Struk Kasir
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Catatan & Meja di Struk Kasir'),
                    subtitle: const Text('Tampilkan catatan pesanan dan no meja di struk pelanggan (struk dapur selalu tampil)'),
                    value: settings.showNotesOnCustomerReceipt,
                    onChanged: (val) async {
                      MotionTokens.selectionClick();
                      final repo = ref.read(settingsRepositoryProvider);
                      await repo.saveReceiptSettings(settings.copyWith(showNotesOnCustomerReceipt: val));
                    },
                  ),

                  // Watermark
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Watermark Kasirku'),
                    subtitle: const Text('Tampilkan teks "Powered by Kasirku" di bagian paling bawah struk'),
                    value: settings.showWatermark,
                    onChanged: (val) async {
                      MotionTokens.selectionClick();
                      final repo = ref.read(settingsRepositoryProvider);
                      await repo.saveReceiptSettings(settings.copyWith(showWatermark: val));
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 4. Tombol Uji Cetak
          Text(
            'Uji Coba Cetak (Test Print)',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
                  ),
                  icon: _isTesting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.print_outlined),
                  label: const Text('Tes Struk Kasir'),
                  onPressed: _isTesting ? null : () => _runTestPrint(settings, isKitchen: false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
                  ),
                  icon: _isTesting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.soup_kitchen_outlined),
                  label: const Text('Tes Struk Dapur'),
                  onPressed: _isTesting ? null : () => _runTestPrint(settings, isKitchen: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
