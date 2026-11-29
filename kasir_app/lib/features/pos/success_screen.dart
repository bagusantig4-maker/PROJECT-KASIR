import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/motion/motion.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/pos/cart_provider.dart';
import 'package:kasirku/features/printing/receipt_preview_dialog.dart';
import 'package:kasirku/features/printing/receipt_service.dart';

/// Layar Sukses Transaksi Penjualan POS Kasirku dengan animasi pegas & estetika Apple.
/// Menampilkan informasi nomor nota, total tagihan, kembalian (jika ada),
/// opsi cetak/kirim struk, auto-print struk ke thermal printer jika diaktifkan,
/// dan tombol untuk memulai transaksi baru.
class SuccessScreen extends ConsumerStatefulWidget {
  final TransactionWithDetails transaction;
  final int change;

  const SuccessScreen({
    super.key,
    required this.transaction,
    this.change = 0,
  });

  @override
  ConsumerState<SuccessScreen> createState() => _SuccessScreenState();
}

class _SuccessScreenState extends ConsumerState<SuccessScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleAutoPrint());
  }

  Future<void> _handleAutoPrint() async {
    try {
      final repo = ref.read(settingsRepositoryProvider);
      final settings = await repo.getReceiptSettings();
      if (settings.autoPrint && mounted) {
        await const ReceiptService().directPrintReceipt(
          transaction: widget.transaction,
          settings: settings,
        );
      }
    } catch (_) {
      // Abaikan jika printer tidak terhubung pada auto-print
    }
  }

  Future<void> _printReceipt(BuildContext context) async {
    MotionTokens.lightImpact();
    final repo = ref.read(settingsRepositoryProvider);
    final settings = await repo.getReceiptSettings();

    if (settings.defaultPrinterUrl.isEmpty) {
      if (context.mounted) {
        ReceiptPreviewDialog.show(context, widget.transaction);
      }
      return;
    }

    try {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Mencetak struk ke printer Bluetooth...'),
            duration: Duration(seconds: 1),
          ),
        );
      }
      await const ReceiptService().printReceipt(
        transaction: widget.transaction,
        settings: settings,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Struk berhasil dicetak ke ${settings.defaultPrinterName}!'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Lihat Struk',
              textColor: Colors.white,
              onPressed: () => ReceiptPreviewDialog.show(context, widget.transaction),
            ),
          ),
        );
      }
    }
  }

  Future<void> _printKitchenReceipt(BuildContext context) async {
    MotionTokens.lightImpact();
    final repo = ref.read(settingsRepositoryProvider);
    final settings = await repo.getReceiptSettings();

    if (settings.defaultPrinterUrl.isEmpty) {
      if (context.mounted) {
        ReceiptPreviewDialog.show(
          context,
          widget.transaction,
          initialIsKitchen: true,
        );
      }
      return;
    }

    try {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Mencetak struk dapur ke printer Bluetooth...'),
            duration: Duration(seconds: 1),
          ),
        );
      }
      await const ReceiptService().printKitchenReceipt(
        transaction: widget.transaction,
        settings: settings,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Struk dapur berhasil dicetak ke ${settings.defaultPrinterName}!'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  void _shareReceipt(BuildContext context) {
    MotionTokens.lightImpact();
    ReceiptPreviewDialog.show(context, widget.transaction);
  }

  void _startNewTransaction(BuildContext context) {
    MotionTokens.mediumImpact();
    ref.read(cartProvider.notifier).clearCart();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final transaction = widget.transaction;
    final change = widget.change;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _startNewTransaction(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Transaksi Selesai'),
          centerTitle: true,
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 24),

                        // 1. Ikon Centang Hijau Besar dengan Spring Bounce
                        Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            color: semanticSuccess.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_circle,
                            color: semanticSuccess,
                            size: 72,
                          ),
                        )
                            .animate()
                            .scale(
                              begin: const Offset(0.3, 0.3),
                              end: const Offset(1, 1),
                              duration: MotionTokens.durationMedium,
                              curve: MotionTokens.springBounce,
                            )
                            .fadeIn(duration: MotionTokens.durationFast),
                        const SizedBox(height: 20),

                        // 2. Teks "Transaksi Berhasil"
                        Text(
                          'Transaksi Berhasil',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        )
                            .animate(delay: const Duration(milliseconds: 100))
                            .fadeIn(duration: MotionTokens.durationFast)
                            .slideY(begin: 0.2, end: 0),
                        const SizedBox(height: 8),

                        // 3. Nomor Transaksi
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: AppRadii.borderPill,
                          ),
                          child: Text(
                            transaction.number,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurfaceVariant,
                              fontFeatures: AppTypography.tabularFigures,
                            ),
                          ),
                        )
                            .animate(delay: const Duration(milliseconds: 150))
                            .fadeIn(duration: MotionTokens.durationFast),
                        const SizedBox(height: 24),

                        // 4. Kartu Rincian Pembayaran & Kembalian
                        Card(
                          elevation: 0,
                          color: theme.colorScheme.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.borderLg,
                            side: BorderSide(
                              color: theme.colorScheme.outlineVariant,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Total Tagihan',
                                        style: theme.textTheme.bodyLarge?.copyWith(
                                          color: theme.colorScheme.outline,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      formatRupiah(transaction.total),
                                      style: theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: AppTypography.tabularFigures,
                                      ),
                                    ),
                                  ],
                                ),
                                if (change > 0) ...[
                                  const Divider(height: 28),
                                  Text(
                                    'Kembalian',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: semanticSuccess,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    formatRupiah(change),
                                    style: theme.textTheme.displaySmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: semanticSuccess,
                                      fontFeatures: AppTypography.tabularFigures,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        )
                            .animate(delay: const Duration(milliseconds: 200))
                            .fadeIn(duration: MotionTokens.durationFast)
                            .slideY(begin: 0.1, end: 0),
                        const SizedBox(height: 20),

                        // 5. Tombol Cetak Struk Kasir, Struk Dapur & Kirim Struk
                        Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    icon: const Icon(Icons.print_outlined),
                                    label: const Text('Cetak Struk'),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: AppRadii.borderMd,
                                      ),
                                    ),
                                    onPressed: () => _printReceipt(context),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    icon: const Icon(Icons.soup_kitchen_outlined),
                                    label: const Text('Struk Dapur'),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: AppRadii.borderMd,
                                      ),
                                    ),
                                    onPressed: () => _printKitchenReceipt(context),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.share_outlined),
                                label: const Text('Kirim Struk'),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppRadii.borderMd,
                                  ),
                                ),
                                onPressed: () => _shareReceipt(context),
                              ),
                            ),
                          ],
                        )
                            .animate(delay: const Duration(milliseconds: 250))
                            .fadeIn(duration: MotionTokens.durationFast),
                      ],
                    ),
                  ),
                ),

                // 6. Tombol Transaksi Baru (Pinned di Bawah)
                FilledButton(
                  style: primaryActionButtonStyle,
                  onPressed: () => _startNewTransaction(context),
                  child: const Text('TRANSAKSI BARU'),
                )
                    .animate(delay: const Duration(milliseconds: 300))
                    .fadeIn(duration: MotionTokens.durationFast),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
