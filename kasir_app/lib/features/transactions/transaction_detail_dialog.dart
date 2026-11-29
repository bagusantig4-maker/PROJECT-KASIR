import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/qty.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/printing/receipt_preview_dialog.dart';

/// Modal dialog rincian lengkap transaksi dan aksi Void (Pembatalan Atomik).
class TransactionDetailDialog extends ConsumerStatefulWidget {
  final TransactionWithDetails transactionWithDetails;
  final VoidCallback? onTransactionUpdated;

  const TransactionDetailDialog({
    super.key,
    required this.transactionWithDetails,
    this.onTransactionUpdated,
  });

  static Future<void> show(
    BuildContext context,
    TransactionWithDetails transaction, {
    VoidCallback? onTransactionUpdated,
  }) {
    return showDialog(
      context: context,
      builder: (_) => TransactionDetailDialog(
        transactionWithDetails: transaction,
        onTransactionUpdated: onTransactionUpdated,
      ),
    );
  }

  @override
  ConsumerState<TransactionDetailDialog> createState() => _TransactionDetailDialogState();
}

class _TransactionDetailDialogState extends ConsumerState<TransactionDetailDialog> {
  late TransactionWithDetails _currentTx;
  bool _isVoiding = false;

  @override
  void initState() {
    super.initState();
    _currentTx = widget.transactionWithDetails;
  }

  Future<void> _handleVoid() async {
    final reasonController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Batalkan Transaksi (Void)?'),
          ],
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Perhatian: Seluruh stok barang pada nota "${_currentTx.transaction.number}" '
                'akan dikembalikan ke sistem secara otomatis. Aksi ini tidak dapat dibatalkan.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: reasonController,
                decoration: const InputDecoration(
                  labelText: 'Alasan Pembatalan *',
                  hintText: 'Contoh: Salah input pesanan / Kasir keliru',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Alasan pembatalan wajib diisi';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Ya, Void Transaksi'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _isVoiding = true);
      try {
        final txRepo = ref.read(transactionRepositoryProvider);
        await txRepo.voidTransaction(
          transactionId: _currentTx.transaction.id,
          reason: reasonController.text.trim(),
        );
        final updatedTx = await txRepo.getTransactionById(_currentTx.transaction.id);

        if (updatedTx != null) {
          setState(() {
            _currentTx = updatedTx;
          });
        }

        widget.onTransactionUpdated?.call();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Transaksi "${updatedTx?.transaction.number ?? _currentTx.transaction.number}" berhasil di-void dan stok telah dikembalikan.'),
              backgroundColor: Colors.red.shade800,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal melakukan void: $e'), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) setState(() => _isVoiding = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tx = _currentTx.transaction;
    final isVoid = _currentTx.isVoid;
    final isCompleted = _currentTx.isCompleted;
    final remainingDebt = _currentTx.remainingDebt;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tx.number, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                Text(
                  formatTanggal(tx.createdAt),
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline),
                ),
              ],
            ),
          ),
          _buildStatusChip(),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner jika Void
              if (isVoid) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0x2EFF3B30) : const Color(0xFFFFEBEE),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDark ? AppColors.error : const Color(0xFFEF9A9A),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.cancel_rounded,
                            color: isDark ? AppColors.error : const Color(0xFFB71C1C),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Transaksi Dibatalkan (VOID)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isDark ? AppColors.error : const Color(0xFFB71C1C),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Alasan: ${tx.voidReason ?? '-'}\n'
                        'Waktu Void: ${tx.voidedAt != null ? formatTanggal(tx.voidedAt!) : '-'}',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? AppColors.darkTextSecondary : const Color(0xFFC62828),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Informasi Pelanggan (jika ada)
              if (tx.customerId != null) ...[
                FutureBuilder<CustomerWithStats?>(
                  future: ref.read(customerRepositoryProvider).getCustomerById(tx.customerId!),
                  builder: (context, snapshot) {
                    final cust = snapshot.data?.customer;
                    if (cust == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          const Icon(Icons.person_outline, size: 18, color: Colors.grey),
                          const SizedBox(width: 6),
                          Text(
                            'Pelanggan: ${cust.name}',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],

              // Daftar Item yang dibeli
              const Text('Rincian Pembelian:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ..._currentTx.items.map((item) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.nameSnapshot,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${formatQty(item.qty, item.unitSnapshot)} × ${formatRupiah(item.unitPrice)}'
                              '${item.discount > 0 ? " (Diskon: -${formatRupiah(item.discount)})" : ""}',
                              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        formatRupiah(item.lineTotal),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                );
              }),

              const Divider(height: 20),

              // Rincian Subtotal, Diskon, Pajak, Total
              _buildSummaryRow('Subtotal', formatRupiah(tx.subtotal)),
              if (tx.discountTotal > 0)
                _buildSummaryRow('Total Diskon', '-${formatRupiah(tx.discountTotal)}', isGreen: true),
              if (tx.taxTotal > 0)
                _buildSummaryRow('Pajak', formatRupiah(tx.taxTotal)),
              const SizedBox(height: 6),
              _buildSummaryRow('TOTAL', formatRupiah(tx.total), isBold: true, fontSize: 16),

              const Divider(height: 20),

              // Rincian Pembayaran
              const Text('Metode & Riwayat Pembayaran:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              if (_currentTx.payments.isEmpty)
                const Text('Belum ada pembayaran.', style: TextStyle(color: Colors.grey, fontSize: 12))
              else
                ..._currentTx.payments.map((p) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${p.method.toUpperCase()} ${p.note != null ? "(${p.note})" : ""}',
                          style: const TextStyle(fontSize: 13),
                        ),
                        Text(
                          formatRupiah(p.amount),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ],
                    ),
                  );
                }),

              if (remainingDebt > 0) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0x2EFF9500) : const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isDark ? AppColors.warning : const Color(0xFFFFCC80),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Sisa Kasbon (Hutang):',
                        style: TextStyle(
                          color: isDark ? AppColors.warning : const Color(0xFFB25000),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        formatRupiah(remainingDebt),
                        style: TextStyle(
                          color: isDark ? AppColors.warning : const Color(0xFFB25000),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton.icon(
          icon: const Icon(Icons.print_outlined, size: 18),
          label: const Text('Cetak Struk'),
          onPressed: () => ReceiptPreviewDialog.show(context, _currentTx),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.soup_kitchen_outlined, size: 18),
          label: const Text('Struk Dapur'),
          onPressed: () => ReceiptPreviewDialog.show(
            context,
            _currentTx,
            initialIsKitchen: true,
          ),
        ),
        if (isCompleted && !isVoid)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            onPressed: _isVoiding ? null : _handleVoid,
            icon: const Icon(Icons.cancel_outlined, size: 18),
            label: const Text('Void'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
      ],
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isBold = false, bool isGreen = false, double fontSize = 13}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: isGreen ? Colors.green.shade700 : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_currentTx.isVoid) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0x2EFF3B30) : const Color(0xFFFFEBEE),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isDark ? AppColors.error : const Color(0xFFEF9A9A),
            width: 1,
          ),
        ),
        child: Text(
          'VOID',
          style: TextStyle(
            color: isDark ? AppColors.error : const Color(0xFFB71C1C),
            fontWeight: FontWeight.bold,
            fontSize: 11,
          ),
        ),
      );
    }
    if (_currentTx.isDraft) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF21262D) : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : const Color(0xFFD1D5DB),
            width: 1,
          ),
        ),
        child: Text(
          'DRAF',
          style: TextStyle(
            color: isDark ? AppColors.darkTextPrimary : const Color(0xFF374151),
            fontWeight: FontWeight.bold,
            fontSize: 11,
          ),
        ),
      );
    }
    if (_currentTx.remainingDebt > 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0x2EFF9500) : const Color(0xFFFFF3E0),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isDark ? AppColors.warning : const Color(0xFFFFCC80),
            width: 1,
          ),
        ),
        child: Text(
          'KASBON',
          style: TextStyle(
            color: isDark ? AppColors.warning : const Color(0xFFB25000),
            fontWeight: FontWeight.bold,
            fontSize: 11,
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0x2E34C759) : const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark ? AppColors.success : const Color(0xFFA5D6A7),
          width: 1,
        ),
      ),
      child: Text(
        'SELESAI',
        style: TextStyle(
          color: isDark ? AppColors.success : const Color(0xFF1B5E20),
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }
}
