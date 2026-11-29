import 'dart:convert';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/qty.dart';
import 'package:kasirku/data/repositories/providers.dart';

/// Generator teks struk dan byte ESC/POS untuk printer thermal kasir (58mm / 80mm).
class EscPosBuilder {
  final TransactionWithDetails transaction;
  final ReceiptSettings settings;

  EscPosBuilder({
    required this.transaction,
    required this.settings,
  });

  int get charsPerLine => settings.charsPerLine;

  String _divider() => '-' * charsPerLine;
  String _doubleDivider() => '=' * charsPerLine;

  String _center(String text) {
    if (text.length >= charsPerLine) return text;
    final leftPadding = (charsPerLine - text.length) ~/ 2;
    return ' ' * leftPadding + text;
  }

  String _twoColumns(String left, String right) {
    final available = charsPerLine - right.length;
    if (available <= 0) return '$left $right';
    if (left.length > available) {
      return '${left.substring(0, available - 1)} $right';
    }
    return left.padRight(available) + right;
  }

  /// Menghasilkan representasi teks terformat bersih untuk WhatsApp / Struk Teks.
  String buildPlainText() {
    final buffer = StringBuffer();

    // 1. Header Toko
    buffer.writeln(_center(settings.storeName));
    if (settings.storeAddress.isNotEmpty) {
      buffer.writeln(_center(settings.storeAddress));
    }
    if (settings.storePhone.isNotEmpty) {
      buffer.writeln(_center('Telp: ${settings.storePhone}'));
    }
    buffer.writeln(_doubleDivider());

    // 2. Metadata Transaksi
    buffer.writeln(_twoColumns('No: ${transaction.number}', ''));
    buffer.writeln(_twoColumns(
      'Tgl: ${formatTanggal(transaction.createdAt)}',
      '${transaction.createdAt.hour.toString().padLeft(2, '0')}:${transaction.createdAt.minute.toString().padLeft(2, '0')}',
    ));
    if (transaction.customer != null) {
      buffer.writeln(_twoColumns('Pelanggan: ${transaction.customer!.name}', ''));
    }
    if (settings.showNotesOnCustomerReceipt &&
        transaction.transaction.note != null &&
        transaction.transaction.note!.isNotEmpty) {
      buffer.writeln(_twoColumns('Meja/Catatan: ${transaction.transaction.note!}', ''));
    }
    if (transaction.isVoid) {
      buffer.writeln(_center('*** TRANSAKSI DIBATALKAN (VOID) ***'));
    }
    buffer.writeln(_divider());

    // 3. Daftar Item
    for (final item in transaction.items) {
      buffer.writeln(item.nameSnapshot);
      final qtyStr = formatQty(item.qty);
      final priceStr = formatRupiah(item.unitPrice);
      final totalStr = formatRupiah(item.lineTotal);
      final leftDetail = '  $qtyStr x $priceStr';
      buffer.writeln(_twoColumns(leftDetail, totalStr));
      if (item.discount > 0) {
        buffer.writeln(_twoColumns('    (Diskon Item)', '-${formatRupiah(item.discount)}'));
      }
    }
    buffer.writeln(_divider());

    // 4. Kalkulasi Finansial
    buffer.writeln(_twoColumns('Subtotal', formatRupiah(transaction.subtotal)));
    if (transaction.discountTotal > 0) {
      buffer.writeln(_twoColumns('Diskon', '-${formatRupiah(transaction.discountTotal)}'));
    }
    if (transaction.taxTotal > 0) {
      buffer.writeln(_twoColumns('Pajak', formatRupiah(transaction.taxTotal)));
    }
    buffer.writeln(_twoColumns('TOTAL', formatRupiah(transaction.total)));
    buffer.writeln(_divider());

    // 5. Pembayaran
    for (final p in transaction.payments) {
      final methodStr = p.method.toUpperCase();
      buffer.writeln(_twoColumns('Bayar ($methodStr)', formatRupiah(p.amount)));
    }

    if (transaction.changeAmount > 0) {
      buffer.writeln(_twoColumns('Kembali', formatRupiah(transaction.changeAmount)));
    }

    if (transaction.remainingDebt > 0) {
      buffer.writeln(_twoColumns('SISA KASBON', formatRupiah(transaction.remainingDebt)));
    }

    // 6. Footer Toko
    buffer.writeln(_doubleDivider());
    for (final line in settings.footerNote.split('\n')) {
      if (line.trim().isNotEmpty) {
        buffer.writeln(_center(line.trim()));
      }
    }
    if (settings.showWatermark && settings.watermarkText.isNotEmpty) {
      buffer.writeln(_center(settings.watermarkText));
    }

    return buffer.toString();
  }

  /// Menghasilkan representasi teks terformat bersih untuk Struk Dapur (Kitchen Ticket).
  String buildKitchenPlainText() {
    final buffer = StringBuffer();
    buffer.writeln(_doubleDivider());
    buffer.writeln(_center('*** STRUK DAPUR ***'));
    buffer.writeln(_doubleDivider());
    buffer.writeln(_twoColumns('No Nota:', transaction.number));
    buffer.writeln(_twoColumns(
      'Waktu:',
      '${formatTanggal(transaction.createdAt)} ${transaction.createdAt.hour.toString().padLeft(2, '0')}:${transaction.createdAt.minute.toString().padLeft(2, '0')}',
    ));
    if (transaction.customer != null) {
      buffer.writeln(_twoColumns('Pelanggan:', transaction.customer!.name));
    }
    if (transaction.transaction.note != null && transaction.transaction.note!.isNotEmpty) {
      buffer.writeln(_twoColumns('Meja/Catatan:', transaction.transaction.note!));
    }
    buffer.writeln(_divider());
    buffer.writeln(_center('DAFTAR PESANAN'));
    buffer.writeln(_divider());

    for (final item in transaction.items) {
      final qtyStr = '${formatQty(item.qty)}x';
      buffer.writeln('$qtyStr ${item.nameSnapshot}');
    }
    buffer.writeln(_doubleDivider());
    if (settings.showWatermark && settings.watermarkText.isNotEmpty) {
      buffer.writeln(_center(settings.watermarkText));
    }
    return buffer.toString();
  }

  /// Menghasilkan perintah ESC/POS Struk Dapur dalam bentuk byte array.
  List<int> buildKitchenEscPosBytes() {
    final bytes = <int>[];
    void init() => bytes.addAll([0x1B, 0x40]);
    void alignCenter() => bytes.addAll([0x1B, 0x61, 0x01]);
    void alignLeft() => bytes.addAll([0x1B, 0x61, 0x00]);
    void boldOn() => bytes.addAll([0x1B, 0x45, 0x01]);
    void boldOff() => bytes.addAll([0x1B, 0x45, 0x00]);
    void doubleSizeOn() => bytes.addAll([0x1D, 0x21, 0x11]);
    void doubleSizeOff() => bytes.addAll([0x1D, 0x21, 0x00]);
    void newLine([int count = 1]) {
      for (int i = 0; i < count; i++) {
        bytes.add(0x0A);
      }
    }
    void writeLine(String text) {
      bytes.addAll(latin1.encode(text));
      bytes.add(0x0A);
    }
    void cut() => bytes.addAll([0x1D, 0x56, 0x42, 0x00]);

    init();
    alignCenter();
    boldOn();
    doubleSizeOn();
    writeLine('STRUK DAPUR');
    doubleSizeOff();
    boldOff();
    writeLine(_doubleDivider());

    alignLeft();
    writeLine(_twoColumns('No Nota:', transaction.number));
    writeLine(_twoColumns(
      'Waktu:',
      '${formatTanggal(transaction.createdAt)} ${transaction.createdAt.hour.toString().padLeft(2, '0')}:${transaction.createdAt.minute.toString().padLeft(2, '0')}',
    ));
    if (transaction.customer != null) {
      writeLine(_twoColumns('Pelanggan:', transaction.customer!.name));
    }
    if (transaction.transaction.note != null && transaction.transaction.note!.isNotEmpty) {
      boldOn();
      writeLine('Meja/Catatan: ${transaction.transaction.note!}');
      boldOff();
    }
    writeLine(_divider());

    for (final item in transaction.items) {
      boldOn();
      final qtyStr = '${formatQty(item.qty)}x';
      writeLine('$qtyStr ${item.nameSnapshot}');
      boldOff();
    }
    writeLine(_doubleDivider());

    newLine(settings.feedLines.clamp(1, 5));
    cut();
    return bytes;
  }

  /// Menghasilkan perintah ESC/POS dalam bentuk byte array.
  List<int> buildEscPosBytes() {
    final bytes = <int>[];

    // Helper ESC/POS Commands
    void init() => bytes.addAll([0x1B, 0x40]); // ESC @
    void alignCenter() => bytes.addAll([0x1B, 0x61, 0x01]); // ESC a 1
    void alignLeft() => bytes.addAll([0x1B, 0x61, 0x00]); // ESC a 0
    void boldOn() => bytes.addAll([0x1B, 0x45, 0x01]); // ESC E 1
    void boldOff() => bytes.addAll([0x1B, 0x45, 0x00]); // ESC E 0
    void doubleHeightOn() => bytes.addAll([0x1D, 0x21, 0x01]); // GS ! 1
    void doubleHeightOff() => bytes.addAll([0x1D, 0x21, 0x00]); // GS ! 0
    void newLine([int count = 1]) {
      for (int i = 0; i < count; i++) {
        bytes.add(0x0A);
      }
    }
    void writeLine(String text) {
      bytes.addAll(latin1.encode(text));
      bytes.add(0x0A);
    }
    void cut() => bytes.addAll([0x1D, 0x56, 0x42, 0x00]); // GS V B 0

    // Mulai ESC/POS
    init();

    // 1. Header Toko
    alignCenter();
    boldOn();
    doubleHeightOn();
    writeLine(settings.storeName);
    doubleHeightOff();
    boldOff();

    if (settings.storeAddress.isNotEmpty) {
      writeLine(settings.storeAddress);
    }
    if (settings.storePhone.isNotEmpty) {
      writeLine('Telp: ${settings.storePhone}');
    }
    writeLine(_doubleDivider());

    // 2. Metadata Transaksi
    alignLeft();
    writeLine(_twoColumns('No: ${transaction.number}', ''));
    writeLine(_twoColumns(
      'Tgl: ${formatTanggal(transaction.createdAt)}',
      '${transaction.createdAt.hour.toString().padLeft(2, '0')}:${transaction.createdAt.minute.toString().padLeft(2, '0')}',
    ));
    if (transaction.customer != null) {
      writeLine(_twoColumns('Pelanggan: ${transaction.customer!.name}', ''));
    }
    if (settings.showNotesOnCustomerReceipt &&
        transaction.transaction.note != null &&
        transaction.transaction.note!.isNotEmpty) {
      writeLine(_twoColumns('Meja/Catatan: ${transaction.transaction.note!}', ''));
    }
    if (transaction.isVoid) {
      alignCenter();
      boldOn();
      writeLine('*** TRANSAKSI VOID (BATAL) ***');
      boldOff();
      alignLeft();
    }
    writeLine(_divider());

    // 3. Item-item
    for (final item in transaction.items) {
      boldOn();
      writeLine(item.nameSnapshot);
      boldOff();
      final qtyStr = formatQty(item.qty);
      final priceStr = formatRupiah(item.unitPrice);
      final totalStr = formatRupiah(item.lineTotal);
      writeLine(_twoColumns('  $qtyStr x $priceStr', totalStr));
      if (item.discount > 0) {
        writeLine(_twoColumns('    Diskon Item', '-${formatRupiah(item.discount)}'));
      }
    }
    writeLine(_divider());

    // 4. Finansial
    writeLine(_twoColumns('Subtotal', formatRupiah(transaction.subtotal)));
    if (transaction.discountTotal > 0) {
      writeLine(_twoColumns('Diskon', '-${formatRupiah(transaction.discountTotal)}'));
    }
    if (transaction.taxTotal > 0) {
      writeLine(_twoColumns('Pajak', formatRupiah(transaction.taxTotal)));
    }

    boldOn();
    writeLine(_twoColumns('TOTAL', formatRupiah(transaction.total)));
    boldOff();
    writeLine(_divider());

    // 5. Pembayaran
    for (final p in transaction.payments) {
      writeLine(_twoColumns('Bayar (${p.method.toUpperCase()})', formatRupiah(p.amount)));
    }
    if (transaction.changeAmount > 0) {
      writeLine(_twoColumns('Kembali', formatRupiah(transaction.changeAmount)));
    }
    if (transaction.remainingDebt > 0) {
      boldOn();
      writeLine(_twoColumns('SISA KASBON', formatRupiah(transaction.remainingDebt)));
      boldOff();
    }

    // 6. Footer
    writeLine(_doubleDivider());
    alignCenter();
    for (final line in settings.footerNote.split('\n')) {
      if (line.trim().isNotEmpty) {
        writeLine(line.trim());
      }
    }
    if (settings.showWatermark && settings.watermarkText.isNotEmpty) {
      writeLine(settings.watermarkText);
    }
    newLine(settings.feedLines.clamp(1, 5));
    cut();

    return bytes;
  }
}
