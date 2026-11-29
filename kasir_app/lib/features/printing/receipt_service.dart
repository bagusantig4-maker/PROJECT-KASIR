import 'dart:typed_data';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/qty.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/printing/bluetooth_printer_service.dart';
import 'package:kasirku/features/printing/esc_pos_builder.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

/// Layanan pencetakan dan pembagian struk transaksi Kasirku.
class ReceiptService {
  const ReceiptService();

  /// Menghasilkan dokumen PDF struk berukuran roll thermal 58mm atau 80mm.
  Future<Uint8List> generatePdfReceipt({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    final doc = pw.Document();

    final rollWidth = (settings.is58mm ? 58.0 : 80.0) * PdfPageFormat.mm;
    // Format roll tanpa batas tinggi tetap (menyesuaikan isi struk secara continuous)
    final pageFormat = PdfPageFormat(
      rollWidth,
      double.infinity,
      marginAll: 4 * PdfPageFormat.mm,
    );

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (pw.Context ctx) {
          return pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // 1. Header Toko
              pw.Center(
                child: pw.Text(
                  settings.storeName,
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              if (settings.storeAddress.isNotEmpty)
                pw.Center(
                  child: pw.Text(
                    settings.storeAddress,
                    style: const pw.TextStyle(fontSize: 8),
                    textAlign: pw.TextAlign.center,
                  ),
                ),
              if (settings.storePhone.isNotEmpty)
                pw.Center(
                  child: pw.Text(
                    'Telp: ${settings.storePhone}',
                    style: const pw.TextStyle(fontSize: 8),
                    textAlign: pw.TextAlign.center,
                  ),
                ),
              pw.SizedBox(height: 4),
              pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),

              // 2. Info Transaksi
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('No Nota:', style: const pw.TextStyle(fontSize: 8)),
                  pw.Text(
                    transaction.number,
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Waktu:', style: const pw.TextStyle(fontSize: 8)),
                  pw.Text(
                    '${formatTanggal(transaction.createdAt)} ${transaction.createdAt.hour.toString().padLeft(2, '0')}:${transaction.createdAt.minute.toString().padLeft(2, '0')}',
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                ],
              ),
              if (transaction.customer != null)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Pelanggan:', style: const pw.TextStyle(fontSize: 8)),
                    pw.Text(
                      transaction.customer!.name,
                      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
              if (settings.showNotesOnCustomerReceipt &&
                  transaction.transaction.note != null &&
                  transaction.transaction.note!.isNotEmpty)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Catatan / Meja:', style: const pw.TextStyle(fontSize: 8)),
                    pw.Expanded(
                      child: pw.Text(
                        transaction.transaction.note!,
                        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                  ],
                ),
              if (transaction.isVoid)
                pw.Container(
                  margin: const pw.EdgeInsets.symmetric(vertical: 4),
                  padding: const pw.EdgeInsets.all(3),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.red, width: 1),
                  ),
                  child: pw.Center(
                    child: pw.Text(
                      'TRANSAKSI BATAL (VOID)',
                      style: pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.red,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),

              // 3. Daftar Item
              ...transaction.items.map((item) {
                return pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        item.nameSnapshot,
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            '${formatQty(item.qty)} x ${formatRupiah(item.unitPrice)}',
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                          pw.Text(
                            formatRupiah(item.lineTotal),
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      if (item.discount > 0)
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('  (Diskon Item)', style: const pw.TextStyle(fontSize: 7.5)),
                            pw.Text('-${formatRupiah(item.discount)}', style: const pw.TextStyle(fontSize: 7.5)),
                          ],
                        ),
                    ],
                  ),
                );
              }),
              pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),

              // 4. Kalkulasi Total
              _buildRow('Subtotal', formatRupiah(transaction.subtotal)),
              if (transaction.discountTotal > 0)
                _buildRow('Diskon', '-${formatRupiah(transaction.discountTotal)}'),
              if (transaction.taxTotal > 0)
                _buildRow('Pajak', formatRupiah(transaction.taxTotal)),
              pw.SizedBox(height: 2),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('TOTAL', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  pw.Text(
                    formatRupiah(transaction.total),
                    style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
              pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),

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
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 2),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'SISA KASBON',
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.red700,
                        ),
                      ),
                      pw.Text(
                        formatRupiah(transaction.remainingDebt),
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.red700,
                        ),
                      ),
                    ],
                  ),
                ),
              pw.SizedBox(height: 4),

              // 6. QR Code Bukti Transaksi (opsional)
              if (settings.showQr) ...[
                pw.Center(
                  child: pw.Container(
                    width: 45,
                    height: 45,
                    margin: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: transaction.number,
                    ),
                  ),
                ),
                pw.Center(
                  child: pw.Text(
                    transaction.number,
                    style: const pw.TextStyle(fontSize: 6.5),
                  ),
                ),
                pw.SizedBox(height: 4),
              ],

              // 7. Footer
              pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),
              ...settings.footerNote.split('\n').where((l) => l.trim().isNotEmpty).map((line) {
                return pw.Center(
                  child: pw.Text(
                    line.trim(),
                    style: const pw.TextStyle(fontSize: 7.5),
                    textAlign: pw.TextAlign.center,
                  ),
                );
              }),
              if (settings.showWatermark && settings.watermarkText.isNotEmpty) ...[
                pw.SizedBox(height: 3),
                pw.Center(
                  child: pw.Text(
                    settings.watermarkText,
                    style: pw.TextStyle(
                      fontSize: 6.5,
                      fontStyle: pw.FontStyle.italic,
                      color: PdfColors.grey600,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  /// Menghasilkan dokumen PDF struk pesanan dapur (Kitchen Ticket).
  /// Berisi nomor nota, waktu, nomor meja/catatan khusus, kuantitas item, tanpa komponen harga.
  Future<Uint8List> generateKitchenPdfReceipt({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    final doc = pw.Document();
    final rollWidth = (settings.is58mm ? 58.0 : 80.0) * PdfPageFormat.mm;
    final pageFormat = PdfPageFormat(
      rollWidth,
      double.infinity,
      marginAll: 4 * PdfPageFormat.mm,
    );

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (pw.Context ctx) {
          return pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Center(
                child: pw.Text(
                  'STRUK DAPUR',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),

              // Info Pesanan
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('No Nota:', style: const pw.TextStyle(fontSize: 8)),
                  pw.Text(
                    transaction.number,
                    style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Waktu:', style: const pw.TextStyle(fontSize: 8)),
                  pw.Text(
                    '${formatTanggal(transaction.createdAt)} ${transaction.createdAt.hour.toString().padLeft(2, '0')}:${transaction.createdAt.minute.toString().padLeft(2, '0')}',
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                ],
              ),
              if (transaction.customer != null)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Pelanggan:', style: const pw.TextStyle(fontSize: 8)),
                    pw.Text(
                      transaction.customer!.name,
                      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
              if (transaction.transaction.note != null &&
                  transaction.transaction.note!.isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Container(
                  padding: const pw.EdgeInsets.all(3),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey200,
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                  ),
                  child: pw.Text(
                    'Meja / Catatan: ${transaction.transaction.note!}',
                    style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                  ),
                ),
              ],
              pw.SizedBox(height: 4),
              pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),
              pw.Center(
                child: pw.Text(
                  'DAFTAR PESANAN',
                  style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                ),
              ),
              pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),

              // Daftar Pesanan Item
              ...transaction.items.map((item) {
                return pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        '${formatQty(item.qty)}x ',
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Text(
                          item.nameSnapshot,
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),

              pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),
              if (settings.showWatermark && settings.watermarkText.isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Center(
                  child: pw.Text(
                    settings.watermarkText,
                    style: pw.TextStyle(
                      fontSize: 6.5,
                      fontStyle: pw.FontStyle.italic,
                      color: PdfColors.grey600,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
          pw.Text(value, style: const pw.TextStyle(fontSize: 8)),
        ],
      ),
    );
  }

  /// Mencetak struk belanja kasir.
  /// Jika printer Bluetooth default sudah dikonfigurasi, kirim langsung via Bluetooth ESC/POS (tanpa dialog OS).
  /// Jika belum, buka Print Spooler sistem OS sebagai cadangan.
  /// Mencetak struk belanja kasir via printer thermal Bluetooth ESC/POS.
  Future<void> printReceipt({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    if (settings.defaultPrinterUrl.isEmpty) {
      throw Exception('Printer Bluetooth belum dipilih. Silakan buka Pengaturan > Kelola Printer.');
    }

    final bytes = EscPosBuilder(
      transaction: transaction,
      settings: settings,
    ).buildEscPosBytes();

    await const BluetoothPrinterService().printBytes(
      address: settings.defaultPrinterUrl,
      bytes: bytes,
    );
  }

  /// Mencetak langsung ke printer default (Bluetooth ESC/POS tanpa dialog OS).
  Future<bool> directPrintReceipt({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    if (settings.defaultPrinterUrl.isEmpty) {
      return false;
    }

    try {
      final bytes = EscPosBuilder(
        transaction: transaction,
        settings: settings,
      ).buildEscPosBytes();
      return await const BluetoothPrinterService().printBytes(
        address: settings.defaultPrinterUrl,
        bytes: bytes,
      );
    } catch (_) {
      return false;
    }
  }

  /// Membagikan file PDF struk melalui share dialog Android (WhatsApp, Telegram, dll).
  Future<void> sharePdfReceipt({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    final pdfBytes = await generatePdfReceipt(
      transaction: transaction,
      settings: settings,
    );
    await Printing.sharePdf(
      bytes: pdfBytes,
      filename: 'Struk_${transaction.number}.pdf',
    );
  }

  /// Membagikan ringkasan struk dalam bentuk teks biasa (WhatsApp, SMS, dll).
  Future<void> shareTextReceipt({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    final text = EscPosBuilder(
      transaction: transaction,
      settings: settings,
    ).buildPlainText();

    await Share.share(
      text,
      subject: 'Struk Belanja ${transaction.number}',
    );
  }

  /// Merender struk belanja menjadi berkas gambar PNG (untuk diunduh atau dibagikan).
  Future<Uint8List> generateReceiptPngImage({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    final pdfBytes = await generatePdfReceipt(
      transaction: transaction,
      settings: settings,
    );

    final pages = Printing.raster(pdfBytes, pages: [0], dpi: 150);
    await for (final page in pages) {
      return await page.toPng();
    }
    throw StateError('Gagal merender gambar struk');
  }

  /// Membagikan berkas gambar PNG struk belanja langsung ke galeri atau aplikasi pesan.
  Future<void> shareReceiptAsImage({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    final pngBytes = await generateReceiptPngImage(
      transaction: transaction,
      settings: settings,
    );

    final fileName = 'Struk_${transaction.number}.png';
    await Share.shareXFiles(
      [
        XFile.fromData(
          pngBytes,
          mimeType: 'image/png',
          name: fileName,
        ),
      ],
      text: 'Struk Belanja #${transaction.number} - ${settings.storeName}',
    );
  }

  /// Mencetak Struk Dapur ke printer thermal via Bluetooth ESC/POS.
  Future<void> printKitchenReceipt({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    if (settings.defaultPrinterUrl.isEmpty) {
      throw Exception('Printer Bluetooth belum dipilih. Silakan buka Pengaturan > Kelola Printer.');
    }

    final bytes = EscPosBuilder(
      transaction: transaction,
      settings: settings,
    ).buildKitchenEscPosBytes();

    await const BluetoothPrinterService().printBytes(
      address: settings.defaultPrinterUrl,
      bytes: bytes,
    );
  }

  /// Mencetak langsung Struk Dapur ke printer default via Bluetooth ESC/POS.
  Future<bool> directPrintKitchenReceipt({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    if (settings.defaultPrinterUrl.isEmpty) {
      return false;
    }

    try {
      final bytes = EscPosBuilder(
        transaction: transaction,
        settings: settings,
      ).buildKitchenEscPosBytes();
      return await const BluetoothPrinterService().printBytes(
        address: settings.defaultPrinterUrl,
        bytes: bytes,
      );
    } catch (_) {
      return false;
    }
  }

  /// Membagikan file PDF Struk Dapur via share dialog.
  Future<void> shareKitchenPdfReceipt({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    final pdfBytes = await generateKitchenPdfReceipt(
      transaction: transaction,
      settings: settings,
    );
    await Printing.sharePdf(
      bytes: pdfBytes,
      filename: 'Struk_Dapur_${transaction.number}.pdf',
    );
  }

  /// Membagikan ringkasan pesanan dapur dalam format teks WhatsApp / pesan.
  Future<void> shareKitchenTextReceipt({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    final text = EscPosBuilder(
      transaction: transaction,
      settings: settings,
    ).buildKitchenPlainText();

    await Share.share(
      text,
      subject: 'Pesanan Dapur #${transaction.number}',
    );
  }

  /// Merender struk dapur menjadi gambar PNG.
  Future<Uint8List> generateKitchenReceiptPngImage({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    final pdfBytes = await generateKitchenPdfReceipt(
      transaction: transaction,
      settings: settings,
    );

    final pages = Printing.raster(pdfBytes, pages: [0], dpi: 150);
    await for (final page in pages) {
      return await page.toPng();
    }
    throw StateError('Gagal merender gambar struk dapur');
  }

  /// Membagikan gambar PNG struk dapur ke WhatsApp atau galeri.
  Future<void> shareKitchenReceiptAsImage({
    required TransactionWithDetails transaction,
    required ReceiptSettings settings,
  }) async {
    final pngBytes = await generateKitchenReceiptPngImage(
      transaction: transaction,
      settings: settings,
    );

    final fileName = 'Struk_Dapur_${transaction.number}.png';
    await Share.shareXFiles(
      [
        XFile.fromData(
          pngBytes,
          mimeType: 'image/png',
          name: fileName,
        ),
      ],
      text: 'Pesanan Dapur #${transaction.number}',
    );
  }
}
