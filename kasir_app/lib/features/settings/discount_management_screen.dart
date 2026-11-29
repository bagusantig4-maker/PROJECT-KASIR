import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/motion/motion.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/repositories/providers.dart';

/// Layar Kelola Template Diskon & Promo Belanja Toko Kasirku.
/// Pengguna dapat menambah, mengedit, dan menghapus preset diskon (nominal / persentase)
/// yang dapat langsung dipilih dengan 1-tap di keranjang kasir.
class DiscountManagementScreen extends ConsumerStatefulWidget {
  const DiscountManagementScreen({super.key});

  @override
  ConsumerState<DiscountManagementScreen> createState() =>
      _DiscountManagementScreenState();
}

class _DiscountManagementScreenState
    extends ConsumerState<DiscountManagementScreen> {
  Future<void> _showDiscountDialog([DiscountTemplate? template]) async {
    MotionTokens.lightImpact();
    final nameController = TextEditingController(text: template?.name ?? '');
    final valueController = TextEditingController(
      text: template != null
          ? (template.isPercent
              ? template.value.toStringAsFixed(0)
              : formatRupiah(template.value.toInt()).replaceAll('Rp', '').trim())
          : '',
    );
    final isPercentNotifier = ValueNotifier<bool>(template?.isPercent ?? true);

    await showDialog(
      context: context,
      builder: (dialogCtx) => ValueListenableBuilder<bool>(
        valueListenable: isPercentNotifier,
        builder: (ctx, isPercent, _) {
          return AlertDialog(
            title: Text(template == null ? 'Tambah Template Diskon' : 'Edit Diskon'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Persen (%)')),
                      ButtonSegment(value: false, label: Text('Nominal (Rp)')),
                    ],
                    selected: {isPercent},
                    onSelectionChanged: (val) {
                      MotionTokens.selectionClick();
                      isPercentNotifier.value = val.first;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Nama Diskon / Promo',
                      hintText: 'Contoh: Diskon Member, Promo Jumat',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: valueController,
                    keyboardType: TextInputType.number,
                    inputFormatters: isPercent
                        ? []
                        : [ThousandsSeparatorInputFormatter()],
                    decoration: InputDecoration(
                      labelText: isPercent ? 'Besar Persentase' : 'Nominal Potongan',
                      prefixText: isPercent ? null : 'Rp ',
                      suffixText: isPercent ? '%' : null,
                      hintText: isPercent ? '10' : '5.000',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () async {
                  final name = nameController.text.trim();
                  final valText = valueController.text.trim();

                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Nama diskon tidak boleh kosong')),
                    );
                    return;
                  }

                  double value = 0.0;
                  if (isPercent) {
                    value = double.tryParse(valText) ?? 0.0;
                  } else {
                    value = parseRupiah(valText).toDouble();
                  }

                  if (value <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Nilai diskon harus lebih dari 0')),
                    );
                    return;
                  }

                  final newTemplate = DiscountTemplate(
                    id: template?.id ?? 'disc-${DateTime.now().millisecondsSinceEpoch}',
                    name: name,
                    isPercent: isPercent,
                    value: value,
                  );

                  final repo = ref.read(settingsRepositoryProvider);
                  await repo.saveDiscountTemplate(newTemplate);

                  if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                  MotionTokens.mediumImpact();

                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Diskon "$name" berhasil disimpan')),
                    );
                  }
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _deleteDiscount(DiscountTemplate template) async {
    MotionTokens.heavyImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Hapus Template Diskon?'),
        content: Text('Apakah Anda yakin ingin menghapus "${template.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogCtx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final repo = ref.read(settingsRepositoryProvider);
      await repo.deleteDiscountTemplate(template.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Diskon "${template.name}" dihapus')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final discountsAsync = ref.watch(discountTemplatesStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Diskon & Promo'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showDiscountDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Diskon'),
      ),
      body: discountsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Terjadi kesalahan: $err')),
        data: (discounts) {
          if (discounts.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.local_offer_outlined, size: 56, color: theme.colorScheme.outline),
                  const SizedBox(height: 12),
                  Text(
                    'Belum Ada Template Diskon',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.outline,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tekan tombol Tambah Diskon untuk membuat preset promo toko.',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                  ),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
            itemCount: discounts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final d = discounts[index];
              final valueLabel = d.isPercent
                  ? '${d.value.toStringAsFixed(0)}%'
                  : formatRupiah(d.value.toInt());

              return Card(
                shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.amber.shade100,
                    foregroundColor: Colors.amber.shade900,
                    child: Icon(d.isPercent ? Icons.percent : Icons.attach_money),
                  ),
                  title: Text(
                    d.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Potongan: $valueLabel',
                    style: TextStyle(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Edit',
                        onPressed: () => _showDiscountDialog(d),
                      ),
                      IconButton(
                        icon: Icon(Icons.delete_outline, color: theme.colorScheme.error),
                        tooltip: 'Hapus',
                        onPressed: () => _deleteDiscount(d),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
