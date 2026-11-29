import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku/l10n/app_localizations.dart';

void main() {
  group('AppLocalizations Indonesian', () {
    testWidgets('loads all Indonesian localization strings properly',
        (tester) async {
      late AppLocalizations l10n;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('id'),
          home: Builder(
            builder: (context) {
              l10n = AppLocalizations.of(context)!;
              return const Placeholder();
            },
          ),
        ),
      );

      expect(l10n.appTitle, 'Kasirku');
      expect(l10n.navPos, 'Kasir');
      expect(l10n.navProducts, 'Produk');
      expect(l10n.navTransactions, 'Transaksi');
      expect(l10n.navReports, 'Laporan');
      expect(l10n.navMore, 'Lainnya');
      expect(l10n.btnPay, 'Bayar');
      expect(l10n.btnSave, 'Simpan');
      expect(l10n.btnCancel, 'Batal');
      expect(l10n.searchProduct, 'Cari produk...');
      expect(l10n.total, 'Total');
      expect(l10n.change, 'Kembalian');
      expect(l10n.cash, 'Tunai');
      expect(l10n.qris, 'QRIS');
      expect(l10n.transfer, 'Transfer');
      expect(l10n.kasbon, 'Kasbon');
    });
  });
}
