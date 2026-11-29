import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/motion/motion.dart';
import 'package:kasirku/core/qty.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/printing/receipt_service.dart';

/// Dialog Pratinjau Struk Kasirku (Mendukung Struk Kasir & Struk Dapur).
class ReceiptPreviewDialog extends ConsumerStatefulWidget {
  final TransactionWithDetails transaction;
  final bool initialIsKitchen;

  const ReceiptPreviewDialog({
    super.key,
    required this.transaction,
    this.initialIsKitchen = false,
  });

  static Future<void> show(
    BuildContext context,
    TransactionWithDetails transaction, {
    bool initialIsKitchen = false,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => ReceiptPreviewDialog(
        transaction: transaction,
        initialIsKitchen: initialIsKitchen,
      ),
    );
  }

  @override
  ConsumerState<ReceiptPreviewDialog> createState() => _ReceiptPreviewDialogState();
}

class _ReceiptPreviewDialogState extends ConsumerState<ReceiptPreviewDialog> {
  late bool _isKitchen;

  @override
  void initState() {
    super.initState();
    _isKitchen = widget.initialIsKitchen;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settingsAsync = ref.watch(receiptSettingsStreamProvider);
    const receiptService = ReceiptService();
    final settings = settingsAsync.value ?? const ReceiptSettings();
    final transaction = widget.transaction;

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      title: Row(
        children: [
          Icon(
            _isKitchen ? Icons.soup_kitchen_outlined : Icons.receipt_long,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_isKitchen ? 'Pratinjau Struk Dapur' : 'Pratinjau Struk Kasir'),
          ),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Segmented Button Pemilihan Format Struk
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment<bool>(
                    value: false,
                    label: Text('Struk Kasir'),
                    icon: Icon(Icons.receipt_outlined, size: 16),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    label: Text('Struk Dapur'),
                    icon: Icon(Icons.soup_kitchen_outlined, size: 16),
                  ),
                ],
                selected: {_isKitchen},
                onSelectionChanged: (set) {
                  MotionTokens.selectionClick();
                  setState(() => _isKitchen = set.first);
                },
              ),
              const SizedBox(height: 12),

              // Kertas Struk Simulasi
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: _isKitchen
                    ? _buildKitchenContent(theme, settings, transaction)
                    : _buildCustomerContent(theme, settings, transaction),
              ),
            ],
          ),
        ),
      ),
      actions: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
            Tooltip(
              message: 'Simpan / Bagikan Gambar (PNG)',
              child: OutlinedButton.icon(
                icon: const Icon(Icons.image_outlined, size: 18),
                label: const Text('Gambar'),
                onPressed: () async {
                  try {
                    if (_isKitchen) {
                      await receiptService.shareKitchenReceiptAsImage(
                        transaction: transaction,
                        settings: settings,
                      );
                    } else {
                      await receiptService.shareReceiptAsImage(
                        transaction: transaction,
                        settings: settings,
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Gagal membuat gambar struk: $e')),
                      );
                    }
                  }
                },
              ),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.share, size: 18),
              label: const Text('Bagikan'),
              onPressed: () async {
                try {
                  if (_isKitchen) {
                    await receiptService.shareKitchenTextReceipt(
                      transaction: transaction,
                      settings: settings,
                    );
                  } else {
                    await receiptService.shareTextReceipt(
                      transaction: transaction,
                      settings: settings,
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Gagal membagikan struk: $e')),
                    );
                  }
                }
              },
            ),
            FilledButton.icon(
              icon: const Icon(Icons.print, size: 18),
              label: Text(_isKitchen ? 'Cetak Dapur' : 'Cetak Kasir'),
              onPressed: () async {
                try {
                  if (settings.defaultPrinterUrl.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Printer Bluetooth belum dipilih. Silakan atur di Pengaturan > Kelola Printer.'),
                        backgroundColor: Colors.orange,
                      ),
                    );
                    return;
                  }
                  if (_isKitchen) {
                    await receiptService.printKitchenReceipt(
                      transaction: transaction,
                      settings: settings,
                    );
                  } else {
                    await receiptService.printReceipt(
                      transaction: transaction,
                      settings: settings,
                    );
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Struk berhasil dicetak ke ${settings.defaultPrinterName}!'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('$e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCustomerContent(
    ThemeData theme,
    ReceiptSettings settings,
    TransactionWithDetails transaction,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Header Toko
        Text(
          settings.storeName,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        if (settings.storeAddress.isNotEmpty)
          Text(
            settings.storeAddress,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
          ),
        if (settings.storePhone.isNotEmpty)
          Text(
            'Telp: ${settings.storePhone}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
          ),
        const SizedBox(height: 6),
        const Divider(thickness: 1, height: 8),

        // 2. Info Nota
        _buildRow('No Nota:', transaction.number, isBold: true),
        _buildRow(
          'Tanggal:',
          '${formatTanggal(transaction.createdAt)} ${transaction.createdAt.hour.toString().padLeft(2, '0')}:${transaction.createdAt.minute.toString().padLeft(2, '0')}',
        ),
        if (transaction.customer != null)
          _buildRow('Pelanggan:', transaction.customer!.name),
        if (settings.showNotesOnCustomerReceipt &&
            transaction.transaction.note != null &&
            transaction.transaction.note!.isNotEmpty)
          _buildRow('Catatan / Meja:', transaction.transaction.note!),
        if (transaction.isVoid)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              border: Border.all(color: Colors.red),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Center(
              child: Text(
                'TRANSAKSI DIBATALKAN (VOID)',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        const Divider(thickness: 1, height: 8),

        // 3. Daftar Item
        ...transaction.items.map((item) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.nameSnapshot,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${formatQty(item.qty)} x ${formatRupiah(item.unitPrice)}',
                        style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatRupiah(item.lineTotal),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ],
                ),
                if (item.discount > 0)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '  (Diskon Item)',
                          style: TextStyle(color: Colors.red.shade700, fontSize: 11),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '-${formatRupiah(item.discount)}',
                        style: TextStyle(color: Colors.red.shade700, fontSize: 11),
                      ),
                    ],
                  ),
              ],
            ),
          );
        }),
        const Divider(thickness: 1, height: 8),

        // 4. Kalkulasi Total
        _buildRow('Subtotal', formatRupiah(transaction.subtotal)),
        if (transaction.discountTotal > 0)
          _buildRow(
            'Diskon',
            '-${formatRupiah(transaction.discountTotal)}',
            textColor: Colors.red.shade700,
          ),
        if (transaction.taxTotal > 0)
          _buildRow('Pajak', formatRupiah(transaction.taxTotal)),
        const SizedBox(height: 4),
        _buildRow(
          'TOTAL',
          formatRupiah(transaction.total),
          isBold: true,
          fontSize: 15,
        ),
        const Divider(thickness: 1, height: 8),

        // 5. Pembayaran
        ...transaction.payments.map((p) {
          return _buildRow(
            'Bayar (${p.method.toUpperCase()})',
            formatRupiah(p.amount),
          );
        }),
        if (transaction.changeAmount > 0)
          _buildRow('Kembali', formatRupiah(transaction.changeAmount)),
        if (transaction.remainingDebt > 0)
          _buildRow(
            'SISA KASBON',
            formatRupiah(transaction.remainingDebt),
            textColor: Colors.red.shade700,
            isBold: true,
          ),
        const Divider(thickness: 1, height: 8),

        // 6. Footer Toko
        for (final line in settings.footerNote.split('\n'))
          if (line.trim().isNotEmpty)
            Text(
              line.trim(),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
                fontStyle: FontStyle.italic,
              ),
            ),
        if (settings.showWatermark && settings.watermarkText.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            settings.watermarkText,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey.shade500,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildKitchenContent(
    ThemeData theme,
    ReceiptSettings settings,
    TransactionWithDetails transaction,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header Khusus Dapur
        Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          alignment: Alignment.center,
          child: Text(
            'STRUK DAPUR',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
            ),
          ),
        ),
        const Divider(thickness: 1.5, height: 10),

        _buildRow('No Nota:', transaction.number, isBold: true),
        _buildRow(
          'Waktu:',
          '${formatTanggal(transaction.createdAt)} ${transaction.createdAt.hour.toString().padLeft(2, '0')}:${transaction.createdAt.minute.toString().padLeft(2, '0')}',
        ),
        if (transaction.customer != null)
          _buildRow('Pelanggan:', transaction.customer!.name),
        if (transaction.transaction.note != null && transaction.transaction.note!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.amber.shade100,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.amber.shade300),
            ),
            child: Text(
              'Meja / Catatan: ${transaction.transaction.note!}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Colors.brown.shade900,
              ),
            ),
          ),
        ],
        const SizedBox(height: 6),
        const Divider(thickness: 1.5, height: 10),
        const Center(
          child: Text(
            'DAFTAR PESANAN',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ),
        const Divider(thickness: 0.5, height: 8),

        // Daftar Pesanan
        ...transaction.items.map((item) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatQty(item.qty)}x ',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                Expanded(
                  child: Text(
                    item.nameSnapshot,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ],
            ),
          );
        }),
        const Divider(thickness: 1.5, height: 12),
        if (settings.showWatermark && settings.watermarkText.isNotEmpty)
          Text(
            settings.watermarkText,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey.shade500,
              fontStyle: FontStyle.italic,
            ),
          ),
      ],
    );
  }

  Widget _buildRow(
    String label,
    String value, {
    bool isBold = false,
    double fontSize = 12,
    Color? textColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: textColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
