import 'dart:convert';
import 'dart:typed_data';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/qty.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

/// Data komprehensif laporan untuk pencetakan dan ekspor.
class FullReportData {
  final DateTime startDate;
  final DateTime endDate;
  final String periodLabel;
  final SalesReportSummary summary;
  final List<TopSellingProduct> topProducts;
  final List<SalesByCategory> categories;
  final List<SalesByPaymentMethod> payments;
  final DebtSummary debt;
  final StockValuation stock;

  const FullReportData({
    required this.startDate,
    required this.endDate,
    required this.periodLabel,
    required this.summary,
    required this.topProducts,
    required this.categories,
    required this.payments,
    required this.debt,
    required this.stock,
  });

  double get profitMargin {
    if (summary.totalRevenue <= 0) return 0.0;
    return (summary.netProfit / summary.totalRevenue) * 100;
  }
}

/// Layanan Cetak Rekap Thermal, Ekspor PDF, dan Ekspor CSV Laporan POS Kasirku.
class ReportService {
  const ReportService();

  /// Menghasilkan format teks ringkasan laporan untuk dibagikan ke WhatsApp / SMS.
  String generatePlainTextSummary({
    required FullReportData data,
    required ReceiptSettings settings,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('================================');
    buffer.writeln('   ${settings.storeName.toUpperCase()}');
    buffer.writeln('   REKAP LAPORAN PENJUALAN');
    buffer.writeln('================================');
    buffer.writeln('Periode: ${data.periodLabel}');
    buffer.writeln('Rentang: ${formatTanggal(data.startDate)} - ${formatTanggal(data.endDate)}');
    buffer.writeln('Dicetak: ${formatTanggal(DateTime.now())} ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}');
    buffer.writeln('--------------------------------');
    buffer.writeln('RINGKASAN TRANSAKSI:');
    buffer.writeln('• Total Transaksi: ${data.summary.completedTransactionCount + data.summary.voidTransactionCount}');
    buffer.writeln('• Transaksi Sukses: ${data.summary.completedTransactionCount}');
    buffer.writeln('• Transaksi Void: ${data.summary.voidTransactionCount}');
    buffer.writeln('--------------------------------');
    buffer.writeln('RINGKASAN KEUANGAN:');
    buffer.writeln('• Penjualan Kotor: ${formatRupiah(data.summary.grossSales)}');
    buffer.writeln('• Total Diskon: -${formatRupiah(data.summary.totalDiscounts)}');
    if (data.summary.totalTax > 0) {
      buffer.writeln('• Total Pajak: +${formatRupiah(data.summary.totalTax)}');
    }
    buffer.writeln('• PENJUALAN BERSIH (OMSET): ${formatRupiah(data.summary.totalRevenue)}');
    buffer.writeln('• Total Modal (HPP): ${formatRupiah(data.summary.totalCost)}');
    buffer.writeln('• LABA KOTOR: ${formatRupiah(data.summary.grossProfit)}');
    buffer.writeln('• Pengeluaran Toko: ${formatRupiah(data.summary.totalExpenses)}');
    buffer.writeln('• LABA BERSIH: ${formatRupiah(data.summary.netProfit)}');
    buffer.writeln('• Margin Laba: ${data.profitMargin.toStringAsFixed(1)}%');
    buffer.writeln('--------------------------------');

    if (data.payments.isNotEmpty) {
      buffer.writeln('METODE PEMBAYARAN:');
      for (final p in data.payments) {
        buffer.writeln('• ${p.method.toUpperCase()} (${p.transactionCount}x): ${formatRupiah(p.totalAmount)} (${p.percentage.toStringAsFixed(0)}%)');
      }
      buffer.writeln('--------------------------------');
    }

    if (data.topProducts.isNotEmpty) {
      buffer.writeln('PRODUK TERLARIS:');
      for (int i = 0; i < data.topProducts.length; i++) {
        final tp = data.topProducts[i];
        buffer.writeln('${i + 1}. ${tp.name}: ${formatQty(tp.totalQty)} ${tp.unit} (${formatRupiah(tp.totalRevenue)})');
      }
      buffer.writeln('--------------------------------');
    }

    buffer.writeln('PIUTANG KASBON:');
    buffer.writeln('• Total Piutang Aktif: ${formatRupiah(data.debt.totalUnpaidDebt)}');
    buffer.writeln('• Pelanggan Belum Lunas: ${data.debt.customersWithDebtCount} orang');
    buffer.writeln('================================');
    buffer.writeln('Dibuat otomatis oleh Kasirku POS');
    return buffer.toString();
  }

  /// Menghasilkan PDF Struk Rekap Thermal roll 58mm atau 80mm.
  Future<Uint8List> generateThermalReportPdf({
    required FullReportData data,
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
              // Header
              pw.Center(
                child: pw.Text(
                  settings.storeName,
                  style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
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
              pw.SizedBox(height: 4),
              pw.Center(
                child: pw.Text(
                  'REKAP LAPORAN PENJUALAN',
                  style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                ),
              ),
              pw.Center(
                child: pw.Text(
                  'Periode: ${data.periodLabel}',
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ),
              pw.Center(
                child: pw.Text(
                  '${formatTanggal(data.startDate)} s/d ${formatTanggal(data.endDate)}',
                  style: const pw.TextStyle(fontSize: 7),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),

              // Rincian Keuangan
              _buildThermalRow('Total Transaksi:', '${data.summary.completedTransactionCount} nota'),
              _buildThermalRow('Penjualan Kotor:', formatRupiah(data.summary.grossSales)),
              _buildThermalRow('Total Diskon:', '-${formatRupiah(data.summary.totalDiscounts)}'),
              if (data.summary.totalTax > 0)
                _buildThermalRow('Total Pajak:', '+${formatRupiah(data.summary.totalTax)}'),
              pw.Divider(thickness: 0.8, borderStyle: pw.BorderStyle.dotted),
              _buildThermalRow('PENJUALAN BERSIH:', formatRupiah(data.summary.totalRevenue), isBold: true),
              _buildThermalRow('Total Modal (HPP):', formatRupiah(data.summary.totalCost)),
              _buildThermalRow('LABA KOTOR:', formatRupiah(data.summary.grossProfit), isBold: true),
              _buildThermalRow('Pengeluaran Toko:', formatRupiah(data.summary.totalExpenses)),
              pw.Divider(thickness: 0.8, borderStyle: pw.BorderStyle.dotted),
              _buildThermalRow('LABA BERSIH:', formatRupiah(data.summary.netProfit), isBold: true),
              _buildThermalRow('Margin Laba:', '${data.profitMargin.toStringAsFixed(1)}%'),
              pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),

              // Metode Pembayaran
              if (data.payments.isNotEmpty) ...[
                pw.Text('METODE PEMBAYARAN', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 2),
                ...data.payments.map((p) => _buildThermalRow(
                      '${p.method.toUpperCase()} (${p.transactionCount}x):',
                      formatRupiah(p.totalAmount),
                    )),
                pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),
              ],

              // Produk Terlaris
              if (data.topProducts.isNotEmpty) ...[
                pw.Text('PRODUK TERLARIS', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 2),
                ...data.topProducts.take(5).map((tp) => _buildThermalRow(
                      '${tp.name} (${formatQty(tp.totalQty)} ${tp.unit}):',
                      formatRupiah(tp.totalRevenue),
                    )),
                pw.Divider(thickness: 1, borderStyle: pw.BorderStyle.dashed),
              ],

              // Piutang
              _buildThermalRow('Piutang Kasbon:', formatRupiah(data.debt.totalUnpaidDebt)),
              _buildThermalRow('Pelanggan Hutang:', '${data.debt.customersWithDebtCount} org'),

              pw.SizedBox(height: 6),
              pw.Center(
                child: pw.Text(
                  'Waktu Cetak: ${formatTanggal(DateTime.now())} ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}',
                  style: const pw.TextStyle(fontSize: 7),
                ),
              ),
              pw.Center(
                child: pw.Text(
                  'Kasirku POS (100% Offline)',
                  style: const pw.TextStyle(fontSize: 7),
                ),
              ),
              pw.SizedBox(height: (settings.feedLines * 3.5).toDouble()),
            ],
          );
        },
      ),
    );

    return await doc.save();
  }

  pw.Widget _buildThermalRow(String label, String value, {bool isBold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(fontSize: 7.5, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 7.5, fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal),
          ),
        ],
      ),
    );
  }

  /// Mencetak rekap laporan langsung ke printer via Android Print Spooler.
  Future<void> printThermalReport({
    required FullReportData data,
    required ReceiptSettings settings,
  }) async {
    final pdfBytes = await generateThermalReportPdf(
      data: data,
      settings: settings,
    );
    await Printing.layoutPdf(
      onLayout: (format) async => pdfBytes,
      name: 'Rekap_Laporan_${data.periodLabel}',
    );
  }

  /// Mengekspor ringkasan laporan ke format file CSV (kompatibel Excel & Google Sheets).
  String generateReportCsv(FullReportData data) {
    final buffer = StringBuffer();
    buffer.writeln('LAPORAN PENJUALAN KASIRKU');
    buffer.writeln('Periode;${data.periodLabel}');
    buffer.writeln('Tanggal Mulai;${data.startDate.toIso8601String().substring(0, 10)}');
    buffer.writeln('Tanggal Akhir;${data.endDate.toIso8601String().substring(0, 10)}');
    buffer.writeln('');

    buffer.writeln('RINGKASAN KEUANGAN');
    buffer.writeln('Indikator;Nilai');
    buffer.writeln('Transaksi Sukses;${data.summary.completedTransactionCount}');
    buffer.writeln('Transaksi Batal (Void);${data.summary.voidTransactionCount}');
    buffer.writeln('Penjualan Kotor (Subtotal);${data.summary.grossSales}');
    buffer.writeln('Total Diskon;${data.summary.totalDiscounts}');
    buffer.writeln('Total Pajak;${data.summary.totalTax}');
    buffer.writeln('Penjualan Bersih (Omset);${data.summary.totalRevenue}');
    buffer.writeln('Total Modal (HPP);${data.summary.totalCost}');
    buffer.writeln('Laba Kotor;${data.summary.grossProfit}');
    buffer.writeln('Pengeluaran Toko;${data.summary.totalExpenses}');
    buffer.writeln('Laba Bersih;${data.summary.netProfit}');
    buffer.writeln('Margin Laba (%);${data.profitMargin.toStringAsFixed(2)}%');
    buffer.writeln('');

    if (data.payments.isNotEmpty) {
      buffer.writeln('BREAKDOWN METODE PEMBAYARAN');
      buffer.writeln('Metode;Jumlah Transaksi;Total Nominal;Persentase');
      for (final p in data.payments) {
        buffer.writeln('${p.method};${p.transactionCount};${p.totalAmount};${p.percentage.toStringAsFixed(1)}%');
      }
      buffer.writeln('');
    }

    if (data.categories.isNotEmpty) {
      buffer.writeln('PENJUALAN PER KATEGORI');
      buffer.writeln('Kategori;Qty Terjual;Total Omset;Persentase');
      for (final c in data.categories) {
        buffer.writeln('${c.categoryName};${formatQty(c.totalQty)};${c.totalRevenue};${c.percentage.toStringAsFixed(1)}%');
      }
      buffer.writeln('');
    }

    if (data.topProducts.isNotEmpty) {
      buffer.writeln('PRODUK TERLARIS');
      buffer.writeln('Nama Produk;Qty Terjual;Satuan;Total Omset');
      for (final tp in data.topProducts) {
        buffer.writeln('${tp.name};${formatQty(tp.totalQty)};${tp.unit};${tp.totalRevenue}');
      }
      buffer.writeln('');
    }

    buffer.writeln('PIUTANG KASBON TOKO');
    buffer.writeln('Total Piutang Belum Lunas;${data.debt.totalUnpaidDebt}');
    buffer.writeln('Pelanggan Memiliki Piutang;${data.debt.customersWithDebtCount}');

    return buffer.toString();
  }

  /// Membagikan berkas CSV laporan via Share dialog.
  Future<void> shareCsvReport(FullReportData data) async {
    final csvContent = generateReportCsv(data);
    final bytes = utf8.encode(csvContent);
    final fileName = 'Laporan_Kasirku_${data.startDate.toIso8601String().substring(0, 10)}_sd_${data.endDate.toIso8601String().substring(0, 10)}.csv';

    await Share.shareXFiles(
      [
        XFile.fromData(
          Uint8List.fromList(bytes),
          mimeType: 'text/csv',
          name: fileName,
        ),
      ],
      text: 'Laporan Penjualan Kasirku (${data.periodLabel})',
    );
  }

  /// Membagikan berkas PDF Rekap Thermal via Share dialog.
  Future<void> shareThermalPdfReport({
    required FullReportData data,
    required ReceiptSettings settings,
  }) async {
    final pdfBytes = await generateThermalReportPdf(data: data, settings: settings);
    final fileName = 'Rekap_Laporan_${data.startDate.toIso8601String().substring(0, 10)}.pdf';

    await Share.shareXFiles(
      [
        XFile.fromData(
          pdfBytes,
          mimeType: 'application/pdf',
          name: fileName,
        ),
      ],
      text: 'Rekap Laporan Penjualan - ${settings.storeName}',
    );
  }
}
