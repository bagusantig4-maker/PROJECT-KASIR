import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/db/tables/transactions.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/pos/cart_provider.dart';

/// Helper and UI modal dialog for managing POS Draft Orders.
class DraftManager {
  /// Menyimpan keranjang belanja saat ini sebagai draft pesanan.
  static Future<bool> saveCurrentCartAsDraft(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Keranjang masih kosong, tidak ada draf yang disimpan.')),
      );
      return false;
    }

    final noteController = TextEditingController(text: cart.note ?? '');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Simpan Sebagai Draf?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pesanan akan disimpan sementara dan dapat dilanjutkan nanti. Keranjang saat ini akan dikosongkan.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Catatan Draf (Opsional)',
                hintText: 'Contoh: Meja 3 / Mas Agus',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan Draf'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final txRepo = ref.read(transactionRepositoryProvider);
      await txRepo.checkout(
        subtotal: cart.subtotal,
        discountTotal: cart.discountTotal,
        taxTotal: cart.taxTotal,
        total: cart.total,
        status: TransactionStatus.draft,
        customerId: cart.customerId,
        note: noteController.text.trim().isEmpty ? null : noteController.text.trim(),
        items: cart.toCheckoutItems(),
        payments: const [],
      );

      ref.read(cartProvider.notifier).clearCart();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Draf pesanan berhasil disimpan.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
      return true;
    }
    return false;
  }

  /// Menampilkan dialog daftar draft pesanan tersimpan.
  static void showDraftsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => const _DraftsDialog(),
    );
  }
}

class _DraftsDialog extends ConsumerWidget {
  const _DraftsDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txRepo = ref.watch(transactionRepositoryProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: AppRadii.borderLg),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      actionsPadding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0x2E0066EE) : AppColors.primaryMuted,
              borderRadius: AppRadii.borderSm,
            ),
            child: const Icon(Icons.drafts_outlined, color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Draf Pesanan Tersimpan',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: StreamBuilder<List<TransactionWithDetails>>(
          stream: txRepo.watchTransactions(status: TransactionStatus.draft),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final drafts = snapshot.data ?? [];
            if (drafts.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.drafts_outlined,
                        size: 48,
                        color: theme.colorScheme.outline,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Tidak ada draf pesanan aktif',
                        style: TextStyle(
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Simpan pesanan sebagai draf dari keranjang.',
                        style: TextStyle(
                          color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return ListView.separated(
              shrinkWrap: true,
              itemCount: drafts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final d = drafts[idx];
                final tx = d.transaction;
                final itemsCount = d.items.length;

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurfaceSecondary : AppColors.lightSurfaceSecondary,
                    borderRadius: AppRadii.borderMd,
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF21262D) : const Color(0xFFE5E7EB),
                              borderRadius: AppRadii.borderSm,
                            ),
                            child: Text(
                              'DRAF #${idx + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              tx.number,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                fontFeatures: AppTypography.tabularFigures,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                            tooltip: 'Hapus Draf',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () async {
                              final db = ref.read(dbProvider);
                              await (db.delete(db.transactions)..where((t) => t.id.equals(tx.id))).go();
                              await (db.delete(db.transactionItems)..where((t) => t.transactionId.equals(tx.id))).go();
                            },
                          ),
                        ],
                      ),
                      if (tx.note != null && tx.note!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkSurfaceTertiary : AppColors.lightSurfaceTertiary,
                            borderRadius: AppRadii.borderSm,
                          ),
                          child: Text(
                            'Catatan: ${tx.note!}',
                            style: TextStyle(
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$itemsCount item',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                ),
                              ),
                              Text(
                                formatRupiah(tx.total),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                  fontFeatures: AppTypography.tabularFigures,
                                ),
                              ),
                            ],
                          ),
                          FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            ),
                            icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                            label: const Text('Buka Draf'),
                            onPressed: () async {
                              await _resumeDraft(context, ref, d);
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
      ],
    );
  }

  Future<void> _resumeDraft(
    BuildContext context,
    WidgetRef ref,
    TransactionWithDetails draft,
  ) async {
    final cart = ref.read(cartProvider);
    if (cart.isNotEmpty) {
      final override = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ganti Keranjang?'),
          content: const Text(
            'Keranjang saat ini masih terisi. Membuka draf ini akan menimpa isi keranjang saat ini.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Lanjutkan'),
            ),
          ],
        ),
      );
      if (override != true) return;
    }

    // Rekonstruksi CartItem
    final prodRepo = ref.read(productRepositoryProvider);
    final cartItems = <CartItem>[];

    for (final item in draft.items) {
      final query = prodRepo.db.select(prodRepo.db.productVariants)
        ..where((t) => t.id.equals(item.variantId));
      final v = await query.getSingleOrNull();

      if (v != null) {
        final p = await prodRepo.getProductById(v.productId);
        if (p != null) {
          final matchedVar = p.variants.firstWhere(
            (varStock) => varStock.id == v.id,
            orElse: () => p.variants.first,
          );
          cartItems.add(
            CartItem(
              product: p,
              variant: matchedVar,
              qty: item.qty,
              manualUnitPrice: item.unitPrice,
              discount: item.discount,
            ),
          );
        }
      }
    }

    ref.read(cartProvider.notifier).loadItems(
      items: cartItems,
      orderDiscount: draft.transaction.discountTotal,
      taxRatePercent: draft.transaction.taxTotal > 0 ? 11 : 0,
      customerId: draft.transaction.customerId,
      note: draft.transaction.note,
    );

    // Hapus draft yang sudah dibuka agar tidak duplikat
    final db = ref.read(dbProvider);
    await (db.delete(db.transactions)..where((t) => t.id.equals(draft.transaction.id))).go();
    await (db.delete(db.transactionItems)..where((t) => t.transactionId.equals(draft.transaction.id))).go();

    if (context.mounted) {
      Navigator.pop(context); // Tutup dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Draf "${draft.transaction.number}" dimuat ke keranjang.'),
          backgroundColor: Colors.teal,
        ),
      );
    }
  }
}
