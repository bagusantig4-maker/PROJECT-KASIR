import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

enum LabelFormat {
  thermal50x30('Thermal Label (50 x 30 mm)', 50.0, 30.0),
  thermal58('Thermal Roll (58 mm)', 58.0, 40.0),
  a4Sheet('Kertas Stiker A4 (Grid 3 x 8 = 24 Label)', 210.0, 297.0);

  final String label;
  final double widthMm;
  final double heightMm;

  const LabelFormat(this.label, this.widthMm, this.heightMm);
}

/// Dialog untuk konfigurasi dan pencetakan label barcode produk.
class BarcodeLabelDialog extends ConsumerStatefulWidget {
  final ProductWithDetails product;

  const BarcodeLabelDialog({super.key, required this.product});

  static Future<void> show(BuildContext context, ProductWithDetails product) {
    return showDialog(
      context: context,
      builder: (ctx) => BarcodeLabelDialog(product: product),
    );
  }

  @override
  ConsumerState<BarcodeLabelDialog> createState() => _BarcodeLabelDialogState();
}

class _BarcodeLabelDialogState extends ConsumerState<BarcodeLabelDialog> {
  late ProductVariantWithStock _selectedVariant;
  LabelFormat _selectedFormat = LabelFormat.thermal50x30;
  int _copies = 1;
  bool _showPrice = true;
  bool _showStoreName = true;
  String _storeName = 'Kasirku';

  @override
  void initState() {
    super.initState();
    _selectedVariant = widget.product.variants.first;
    _copies = (_selectedVariant.stock > 0) ? (_selectedVariant.stock ~/ 1000) : 1;
    if (_copies <= 0) _copies = 1;
    _loadStoreName();
  }

  Future<void> _loadStoreName() async {
    final db = ref.read(dbProvider);
    final setting = await (db.select(db.settings)
          ..where((t) => t.key.equals('nama_toko')))
        .getSingleOrNull();
    if (setting != null && setting.value.isNotEmpty) {
      if (mounted) {
        setState(() => _storeName = setting.value);
      }
    }
  }

  pw.Barcode _getBarcodeType(String code) {
    if (code.length == 13 && RegExp(r'^\d+$').hasMatch(code)) {
      return pw.Barcode.ean13();
    }
    return pw.Barcode.code128();
  }

  Future<Uint8List> _generatePdf(PdfPageFormat format) async {
    final doc = pw.Document();
    final barcodeData = _selectedVariant.barcode?.trim().isNotEmpty == true
        ? _selectedVariant.barcode!.trim()
        : (_selectedVariant.sku?.trim().isNotEmpty == true
            ? _selectedVariant.sku!.trim()
            : _selectedVariant.id.substring(0, 8).toUpperCase());

    final barcodeType = _getBarcodeType(barcodeData);
    final variantTitle = widget.product.hasMultipleVariants
        ? '${widget.product.name} - ${_selectedVariant.name}'
        : widget.product.name;

    if (_selectedFormat == LabelFormat.thermal50x30 ||
        _selectedFormat == LabelFormat.thermal58) {
      // Format Single Label Thermal
      final pageFormat = PdfPageFormat(
        _selectedFormat.widthMm * PdfPageFormat.mm,
        _selectedFormat.heightMm * PdfPageFormat.mm,
        marginAll: 2 * PdfPageFormat.mm,
      );

      for (int i = 0; i < _copies; i++) {
        doc.addPage(
          pw.Page(
            pageFormat: pageFormat,
            build: (pw.Context ctx) {
              return pw.Center(
                child: pw.Column(
                  mainAxisSize: pw.MainAxisSize.min,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    if (_showStoreName)
                      pw.Text(
                        _storeName,
                        style: pw.TextStyle(
                          fontSize: 7,
                          fontWeight: pw.FontWeight.bold,
                        ),
                        maxLines: 1,
                      ),
                    pw.Text(
                      variantTitle,
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                      maxLines: 1,
                    ),
                    if (_showPrice)
                      pw.Text(
                        formatRupiah(_selectedVariant.price),
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    pw.SizedBox(height: 2),
                    pw.Container(
                      height: 20,
                      child: pw.BarcodeWidget(
                        barcode: barcodeType,
                        data: barcodeData,
                        drawText: false,
                      ),
                    ),
                    pw.SizedBox(height: 1),
                    pw.Text(
                      barcodeData,
                      style: const pw.TextStyle(fontSize: 6),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      }
    } else {
      // Format Lembar Stiker A4 Grid
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(12),
          build: (pw.Context ctx) {
            return [
              pw.GridView(
                crossAxisCount: 3,
                childAspectRatio: 2.2,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                children: List.generate(_copies, (index) {
                  return pw.Container(
                    padding: const pw.EdgeInsets.all(4),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        color: PdfColors.grey400,
                        width: 0.5,
                      ),
                      borderRadius: const pw.BorderRadius.all(
                        pw.Radius.circular(4),
                      ),
                    ),
                    child: pw.Column(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        if (_showStoreName)
                          pw.Text(
                            _storeName,
                            style: pw.TextStyle(
                              fontSize: 6,
                              fontWeight: pw.FontWeight.bold,
                            ),
                            maxLines: 1,
                          ),
                        pw.Text(
                          variantTitle,
                          style: pw.TextStyle(
                            fontSize: 7.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                          maxLines: 1,
                        ),
                        if (_showPrice)
                          pw.Text(
                            formatRupiah(_selectedVariant.price),
                            style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        pw.SizedBox(height: 2),
                        pw.Expanded(
                          child: pw.BarcodeWidget(
                            barcode: barcodeType,
                            data: barcodeData,
                            drawText: false,
                          ),
                        ),
                        pw.SizedBox(height: 1),
                        pw.Text(
                          barcodeData,
                          style: const pw.TextStyle(fontSize: 6),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ];
          },
        ),
      );
    }

    return doc.save();
  }

  Future<void> _printOrPreview() async {
    final pdfBytes = await _generatePdf(PdfPageFormat.a4);
    await Printing.layoutPdf(
      onLayout: (format) async => pdfBytes,
      name: 'Label_${widget.product.name}',
    );
  }

  Future<void> _sharePdf() async {
    final pdfBytes = await _generatePdf(PdfPageFormat.a4);
    await Printing.sharePdf(
      bytes: pdfBytes,
      filename: 'Label_${widget.product.name}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentBarcode = _selectedVariant.barcode?.trim().isNotEmpty == true
        ? _selectedVariant.barcode!.trim()
        : (_selectedVariant.sku?.trim().isNotEmpty == true
            ? _selectedVariant.sku!.trim()
            : 'Belum Ada (Akan Digenerate Otomatis)');

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.label_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          const Expanded(child: Text('Cetak Label Barcode')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.product.name,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            // Pilih Varian jika multi-varian
            if (widget.product.hasMultipleVariants) ...[
              const Text(
                'Pilih Varian:',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              DropdownButtonFormField<ProductVariantWithStock>(
                value: _selectedVariant,
                decoration: const InputDecoration(isDense: true),
                items: widget.product.variants.map((v) {
                  return DropdownMenuItem(
                    value: v,
                    child: Text('${v.name} (${formatRupiah(v.price)})'),
                  );
                }).toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _selectedVariant = v;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
            ],

            // Info Barcode
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.qr_code, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Barcode: $currentBarcode',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Format Ukuran Label
            const Text(
              'Format Ukuran Label:',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            DropdownButtonFormField<LabelFormat>(
              value: _selectedFormat,
              decoration: const InputDecoration(isDense: true),
              items: LabelFormat.values.map((f) {
                return DropdownMenuItem(value: f, child: Text(f.label));
              }).toList(),
              onChanged: (f) {
                if (f != null) setState(() => _selectedFormat = f);
              },
            ),
            const SizedBox(height: 12),

            // Jumlah Cetak
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Jumlah Label:',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: _copies > 1
                      ? () => setState(() => _copies--)
                      : null,
                ),
                Text(
                  '$_copies',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: () => setState(() => _copies++),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Opsi Tampilan
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Tampilkan Harga Jual'),
              value: _showPrice,
              onChanged: (val) => setState(() => _showPrice = val ?? true),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Tampilkan Nama Toko'),
              value: _showStoreName,
              onChanged: (val) => setState(() => _showStoreName = val ?? true),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.share_outlined),
          label: const Text('Bagikan PDF'),
          onPressed: _sharePdf,
        ),
        FilledButton.icon(
          icon: const Icon(Icons.print),
          label: const Text('Cetak'),
          onPressed: _printOrPreview,
        ),
      ],
    );
  }
}
