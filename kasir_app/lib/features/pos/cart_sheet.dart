import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/motion/motion.dart';
import 'package:kasirku/core/qty.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/pos/cart_provider.dart';
import 'package:kasirku/features/pos/draft_manager.dart';
import 'package:kasirku/features/pos/payment_screen.dart';

/// Panel daftar keranjang belanja aktif POS Kasirku dengan fisika pegas & mikro-interaksi.
/// Dapat digunakan sebagai Modal Bottom Sheet pada layar HP (<600dp)
/// maupun sebagai panel permanen di sebelah kanan pada layar Tablet (>=600dp).
class CartSheet extends ConsumerWidget {
  final bool isModal;

  const CartSheet({
    super.key,
    this.isModal = false,
  });

  /// Menampilkan keranjang belanja sebagai Modal Bottom Sheet pada perangkat seluler.
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTop,
      ),
      builder: (ctx) => const FractionallySizedBox(
        heightFactor: 0.85,
        child: CartSheet(isModal: true),
      ),
    );
  }

  void _confirmClearCart(BuildContext context, WidgetRef ref) {
    MotionTokens.heavyImpact();
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Kosongkan Keranjang?'),
        content: const Text(
          'Semua barang di keranjang belanja akan dihapus dan transaksi dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogCtx).colorScheme.error,
            ),
            onPressed: () {
              MotionTokens.mediumImpact();
              ref.read(cartProvider.notifier).clearCart();
              Navigator.pop(dialogCtx);
              if (isModal) {
                Navigator.pop(context);
              }
            },
            child: const Text('Kosongkan'),
          ),
        ],
      ),
    );
  }

  void _showDiscountDialog(BuildContext context, WidgetRef ref, CartState cart) {
    MotionTokens.lightImpact();
    final isPercent = ValueNotifier<bool>(cart.orderDiscountPercent > 0);
    final controller = TextEditingController(
      text: cart.orderDiscountPercent > 0
          ? cart.orderDiscountPercent.toStringAsFixed(0)
          : (cart.orderDiscount > 0 ? cart.orderDiscount.toString() : ''),
    );

    showDialog(
      context: context,
      builder: (dialogCtx) => ValueListenableBuilder<bool>(
        valueListenable: isPercent,
        builder: (ctx, percentMode, _) {
          return AlertDialog(
            title: const Text('Diskon Nota'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Nominal (Rp)')),
                      ButtonSegment(value: true, label: Text('Persen (%)')),
                    ],
                    selected: {percentMode},
                    onSelectionChanged: (val) {
                      MotionTokens.selectionClick();
                      isPercent.value = val.first;
                      controller.clear();
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    inputFormatters: percentMode
                        ? []
                        : [ThousandsSeparatorInputFormatter()],
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: percentMode ? 'Persentase Diskon' : 'Nominal Diskon',
                      prefixText: percentMode ? null : 'Rp ',
                      suffixText: percentMode ? '%' : null,
                      hintText: percentMode ? '10' : '5.000',
                    ),
                  ),
                  // Preset Template Diskon 1-Tap Cepat
                  Consumer(
                    builder: (context, refConsumer, _) {
                      final templatesAsync = refConsumer.watch(discountTemplatesStreamProvider);
                      return templatesAsync.when(
                        data: (templates) {
                          if (templates.isEmpty) return const SizedBox.shrink();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 14),
                              Text(
                                'Pilihan Cepat Diskon:',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).colorScheme.outline,
                                    ),
                              ),
                              const SizedBox(height: 6),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: templates.map((tpl) {
                                    final label = tpl.isPercent
                                        ? '${tpl.name} (${tpl.value.toStringAsFixed(0)}%)'
                                        : '${tpl.name} (${formatRupiah(tpl.value.toInt())})';
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: ActionChip(
                                        label: Text(label, style: const TextStyle(fontSize: 12)),
                                        avatar: const Icon(Icons.local_offer_outlined, size: 14),
                                        onPressed: () {
                                          MotionTokens.selectionClick();
                                          isPercent.value = tpl.isPercent;
                                          controller.text = tpl.isPercent
                                              ? tpl.value.toStringAsFixed(0)
                                              : formatRupiah(tpl.value.toInt())
                                                  .replaceAll('Rp', '')
                                                  .trim();
                                        },
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                          );
                        },
                        loading: () => const SizedBox.shrink(),
                        error: (_, __) => const SizedBox.shrink(),
                      );
                    },
                  ),
                ],
              ),
            ),
            actions: [
              if (cart.orderDiscount > 0)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(dialogCtx).colorScheme.error,
                  ),
                  onPressed: () {
                    MotionTokens.selectionClick();
                    ref.read(cartProvider.notifier).setOrderDiscount(0);
                    Navigator.pop(dialogCtx);
                  },
                  child: const Text('Hapus Diskon'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () {
                  MotionTokens.mediumImpact();
                  final text = controller.text.trim();
                  if (percentMode) {
                    final percent = double.tryParse(text) ?? 0.0;
                    ref.read(cartProvider.notifier).setOrderDiscountPercent(percent);
                  } else {
                    final nominal = parseRupiah(text);
                    ref.read(cartProvider.notifier).setOrderDiscount(nominal);
                  }
                  Navigator.pop(dialogCtx);
                },
                child: const Text('Terapkan'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showNoteDialog(BuildContext context, WidgetRef ref, CartState cart) {
    MotionTokens.lightImpact();
    final controller = TextEditingController(text: cart.note ?? '');

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Catatan / No. Meja'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Catatan Pesanan',
            hintText: 'Contoh: Meja 4, Tanpa Sambal, Bungkus',
          ),
        ),
        actions: [
          if (cart.note != null && cart.note!.isNotEmpty)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(dialogCtx).colorScheme.error,
              ),
              onPressed: () {
                MotionTokens.selectionClick();
                ref.read(cartProvider.notifier).setNote(null);
                Navigator.pop(dialogCtx);
              },
              child: const Text('Hapus Catatan'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              MotionTokens.mediumImpact();
              final text = controller.text.trim();
              ref.read(cartProvider.notifier).setNote(text.isEmpty ? null : text);
              Navigator.pop(dialogCtx);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  void _navigateToPayment(BuildContext context) {
    MotionTokens.mediumImpact();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const PaymentScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final notifier = ref.read(cartProvider.notifier);
    final theme = Theme.of(context);

    return Column(
      children: [
        // 1. Drag Handle (jika bottom sheet)
        if (isModal)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

        // 2. Header Keranjang
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              const Icon(Icons.shopping_cart_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Keranjang (${cart.itemCount})',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (cart.isNotEmpty)
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: () => _confirmClearCart(context, ref),
                  child: const Text('Kosongkan'),
                ),
              if (isModal)
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Tutup',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => Navigator.of(context).pop(),
                ),
            ],
          ),
        ),
        const Divider(height: 1),

        // 3. Daftar Baris Item dengan Stable Keys
        Expanded(
          child: cart.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.shopping_cart_outlined,
                        size: 64,
                        color: theme.colorScheme.outline,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Keranjang Masih Kosong',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.outline,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pilih produk dari katalog untuk ditambahkan.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  itemCount: cart.items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = cart.items[index];
                    final isStandardVariant = item.variant.name.trim().isEmpty ||
                        item.variant.name == 'Standar' ||
                        item.variant.name == item.product.name;

                    return AnimatedItem(
                      key: ValueKey('cart_row_${item.variant.id}_${item.customItemName ?? ''}_$index'),
                      index: index,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Foto Thumbnail Produk jika ada
                            if (item.product.photoPath != null &&
                                item.product.photoPath!.isNotEmpty &&
                                File(item.product.photoPath!).existsSync()) ...[
                              ClipRRect(
                                borderRadius: AppRadii.borderSm,
                                child: Image.file(
                                  File(item.product.photoPath!),
                                  width: 40,
                                  height: 40,
                                  cacheWidth: 120,
                                  cacheHeight: 120,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],

                            // Info Produk & Varian
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.customItemName ?? item.product.name,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (!isStandardVariant && item.customItemName == null)
                                    Text(
                                      'Varian: ${item.variant.name}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.colorScheme.outline,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  const SizedBox(height: 2),
                                  Text(
                                    formatRupiah(item.effectiveUnitPrice),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: AppTypography.tabularFigures,
                                    ),
                                  ),
                                  if (item.discount > 0)
                                    Text(
                                      'Diskon: -${formatRupiah(item.discount)}',
                                      style: const TextStyle(
                                        color: semanticSuccess,
                                        fontSize: 12,
                                        fontFeatures: AppTypography.tabularFigures,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),

                            // Tombol Qty: [-] qty [+] dengan haptic feedback
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline),
                                  iconSize: 22,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  tooltip: 'Kurangi Qty',
                                  onPressed: () {
                                    MotionTokens.selectionClick();
                                    notifier.updateQtyByIndex(
                                      index,
                                      item.qty - 1000,
                                    );
                                  },
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                                  child: Text(
                                    formatQty(item.qty),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      fontFeatures: AppTypography.tabularFigures,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline),
                                  iconSize: 22,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  tooltip: 'Tambah Qty',
                                  onPressed: () {
                                    MotionTokens.selectionClick();
                                    notifier.updateQtyByIndex(
                                      index,
                                      item.qty + 1000,
                                    );
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(width: 6),

                            // Total Baris
                            Text(
                              formatRupiah(item.lineTotal),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                fontFeatures: AppTypography.tabularFigures,
                              ),
                            ),

                            // Tombol Hapus Item
                            IconButton(
                              icon: Icon(
                                Icons.delete_outline,
                                color: theme.colorScheme.error,
                                size: 20,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              tooltip: 'Hapus Item',
                              onPressed: () {
                                MotionTokens.lightImpact();
                                notifier.removeItemByIndex(index);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),

        // 4. Ringkasan Biaya & Tombol Bayar
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            border: Border(
              top: BorderSide(
                color: theme.colorScheme.outlineVariant,
                width: 1,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Subtotal
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text('Subtotal', style: theme.textTheme.bodyMedium),
                    ),
                    Text(
                      formatRupiah(cart.subtotal),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Diskon Nota
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _showDiscountDialog(context, ref, cart),
                        borderRadius: BorderRadius.circular(4),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  'Diskon Nota',
                                  style: theme.textTheme.bodyMedium,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.edit_note,
                                size: 18,
                                color: theme.colorScheme.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => _showDiscountDialog(context, ref, cart),
                      child: Text(
                        cart.orderDiscount > 0
                            ? '-${formatRupiah(cart.orderDiscount)}'
                            : '+ Diskon',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cart.orderDiscount > 0
                              ? semanticSuccess
                              : theme.colorScheme.primary,
                          fontWeight: cart.orderDiscount > 0
                              ? FontWeight.bold
                              : FontWeight.normal,
                          fontFeatures: AppTypography.tabularFigures,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Catatan / Nomor Meja
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _showNoteDialog(context, ref, cart),
                        borderRadius: BorderRadius.circular(4),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  'Catatan / Meja',
                                  style: theme.textTheme.bodyMedium,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.table_restaurant_outlined,
                                size: 16,
                                color: theme.colorScheme.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => _showNoteDialog(context, ref, cart),
                      child: Text(
                        cart.note != null && cart.note!.isNotEmpty
                            ? cart.note!
                            : '+ Catatan',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cart.note != null && cart.note!.isNotEmpty
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outline,
                          fontWeight: cart.note != null && cart.note!.isNotEmpty
                              ? FontWeight.w600
                              : FontWeight.normal,
                          fontStyle: cart.note != null && cart.note!.isNotEmpty
                              ? FontStyle.italic
                              : FontStyle.normal,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),

                // Pajak (jika diaktifkan)
                if (cart.taxRatePercent > 0) ...[
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Pajak (${cart.taxRatePercent}%)',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      Text(
                        formatRupiah(cart.taxTotal),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppTypography.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 8),
                const Divider(height: 1),
                const SizedBox(height: 8),

                // Total Akhir
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'TOTAL',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      formatRupiah(cart.total),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Tombol Simpan Draf & Tombol Aksi Utama BAYAR (Tinggi 56dp)
                Row(
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 56),
                        shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
                      ),
                      onPressed: cart.isEmpty
                          ? null
                          : () async {
                              MotionTokens.lightImpact();
                              final saved =
                                  await DraftManager.saveCurrentCartAsDraft(
                                context,
                                ref,
                              );
                              if (saved && context.mounted) {
                                Navigator.of(context).pop();
                              }
                            },
                      icon: const Icon(Icons.drafts_outlined, size: 20),
                      label: const Text('Draf'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        style: primaryActionButtonStyle,
                        onPressed: cart.isEmpty ? null : () => _navigateToPayment(context),
                        child: Text('BAYAR  ${formatRupiah(cart.total)}'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
