import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/motion/motion.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';

/// Layar Manajemen Pelanggan dan Kasbon Toko Kasirku.
class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(customersStreamProvider(_searchQuery));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pelanggan & Kasbon'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_alt_1_rounded),
            tooltip: 'Tambah Pelanggan',
            onPressed: () => _showCustomerDialog(context),
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SearchBar(
              controller: _searchController,
              hintText: 'Cari nama atau nomor HP...',
              leading: const Icon(Icons.search_rounded),
              trailing: [
                if (_searchQuery.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.clear_rounded),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  ),
              ],
              onChanged: (val) {
                setState(() => _searchQuery = val.trim());
              },
            ),
          ),

          // 2. Daftar Pelanggan
          Expanded(
            child: customersAsync.when(
              loading: () => ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                itemCount: 4,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) => ShimmerSkeleton.card(
                  height: 96,
                  borderRadius: AppRadii.borderLg,
                ),
              ),
              error: (err, _) => Center(child: Text('Error: $err')),
              data: (customers) {
                if (customers.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.people_outline_rounded,
                          size: 64,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _searchQuery.isEmpty
                              ? 'Belum ada data pelanggan.'
                              : 'Tidak ada pelanggan yang cocok.',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (_searchQuery.isEmpty)
                          FilledButton.icon(
                            onPressed: () => _showCustomerDialog(context),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Tambah Pelanggan Baru'),
                          ),
                      ],
                    ),
                  );
                }

                // Kalkulasi total kasbon toko
                final totalDebtToko = customers.fold<int>(
                  0,
                  (sum, c) => sum + c.totalDebt,
                );

                return ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: [
                    // Banner ringkasan kasbon jika ada
                    if (totalDebtToko > 0 && _searchQuery.isEmpty)
                      Card(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0x2EFF9500)
                            : const Color(0xFFFFF3E0),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: Theme.of(context).brightness == Brightness.dark
                                ? AppColors.warning
                                : const Color(0xFFFFCC80),
                          ),
                        ),
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? AppColors.warning
                                    : const Color(0xFFB25000),
                                size: 32,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Total Kasbon Belum Lunas',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Theme.of(context).brightness == Brightness.dark
                                            ? AppColors.warning
                                            : const Color(0xFFB25000),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      formatRupiah(totalDebtToko),
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context).brightness == Brightness.dark
                                            ? AppColors.warning
                                            : const Color(0xFFB25000),
                                        fontFeatures: AppTypography.tabularFigures,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // List Kartu Pelanggan
                    ...customers.map((c) => _CustomerCard(
                          customerWithStats: c,
                          onEdit: () => _showCustomerDialog(context, customer: c.customer),
                          onDelete: () => _confirmDeleteCustomer(context, c.customer),
                          onPayDebt: () => _showPayDebtDialog(context, c),
                        )),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCustomerDialog(context),
        tooltip: 'Tambah Pelanggan',
        child: const Icon(Icons.add_rounded),
      ),
    );
  }

  void _showCustomerDialog(BuildContext context, {Customer? customer}) {
    showDialog(
      context: context,
      builder: (_) => _CustomerFormDialog(customer: customer),
    );
  }

  Future<void> _confirmDeleteCustomer(BuildContext context, Customer customer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Pelanggan?'),
        content: Text(
          'Yakin ingin menghapus data "${customer.name}"? '
          'Riwayat transaksi pelanggan ini akan tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final repo = ref.read(customerRepositoryProvider);
      await repo.deleteCustomer(customer.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pelanggan "${customer.name}" berhasil dihapus.')),
        );
      }
    }
  }

  void _showPayDebtDialog(BuildContext context, CustomerWithStats customer) {
    showDialog(
      context: context,
      builder: (_) => _PayDebtDialog(customer: customer),
    );
  }
}

/// Kartu Informasi Pelanggan
class _CustomerCard extends StatelessWidget {
  final CustomerWithStats customerWithStats;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onPayDebt;

  const _CustomerCard({
    required this.customerWithStats,
    required this.onEdit,
    required this.onDelete,
    required this.onPayDebt,
  });

  @override
  Widget build(BuildContext context) {
    final c = customerWithStats.customer;
    final hasDebt = customerWithStats.hasDebt;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Inisial nama 2 huruf
    final initials = c.name.trim().isNotEmpty
        ? c.name.trim().split(' ').map((w) => w.isNotEmpty ? w[0] : '').take(2).join().toUpperCase()
        : '?';

    return BouncyCard(
      key: ValueKey('customer_card_${c.id}'),
      onTap: onEdit,
      borderRadius: AppRadii.borderLg,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: hasDebt ? Colors.amber.shade700 : Theme.of(context).colorScheme.primary,
                  borderRadius: AppRadii.borderMd,
                ),
                alignment: Alignment.center,
                child: Text(
                  initials,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.name,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      if (c.phone != null && c.phone!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          c.phone!,
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (val) {
                    if (val == 'edit') onEdit();
                    if (val == 'delete') onDelete();
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 20),
                          SizedBox(width: 8),
                          Text('Ubah Data'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, size: 20, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Hapus', style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Belanja',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      formatRupiah(customerWithStats.totalSpent),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Sisa Kasbon',
                      style: TextStyle(
                        fontSize: 12,
                        color: hasDebt
                            ? (isDark ? AppColors.error : const Color(0xFFC62828))
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: hasDebt ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    Text(
                      formatRupiah(customerWithStats.totalDebt),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: hasDebt
                            ? (isDark ? AppColors.error : const Color(0xFFC62828))
                            : (isDark ? AppColors.success : const Color(0xFF2E7D32)),
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (hasDebt) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.amber.shade100,
                    foregroundColor: Colors.amber.shade900,
                  ),
                  onPressed: onPayDebt,
                  icon: const Icon(Icons.payments_outlined, size: 18),
                  label: const Text('Bayar Kasbon'),
                ),
              ),
            ],
          ],
        ),
    );
  }
}

/// Dialog Form Tambah / Edit Pelanggan
class _CustomerFormDialog extends ConsumerStatefulWidget {
  final Customer? customer;

  const _CustomerFormDialog({this.customer});

  @override
  ConsumerState<_CustomerFormDialog> createState() => _CustomerFormDialogState();
}

class _CustomerFormDialogState extends ConsumerState<_CustomerFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _noteController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.customer?.name ?? '');
    _phoneController = TextEditingController(text: widget.customer?.phone ?? '');
    _noteController = TextEditingController(text: widget.customer?.note ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final repo = ref.read(customerRepositoryProvider);

    try {
      if (widget.customer == null) {
        await repo.createCustomer(
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
          note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
        );
      } else {
        await repo.updateCustomer(
          id: widget.customer!.id,
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
          note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.customer != null;

    return AlertDialog(
      title: Text(isEdit ? 'Ubah Data Pelanggan' : 'Tambah Pelanggan'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nama Pelanggan *',
                  hintText: 'Contoh: Bu Ani, Mas Budi',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Nama pelanggan wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Nomor WhatsApp / HP',
                  hintText: 'Contoh: 081234567890',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Catatan (Alamat / Info Tambahan)',
                  hintText: 'Contoh: Rumah blok C4',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _isLoading ? null : _save,
          child: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Simpan'),
        ),
      ],
    );
  }
}

/// Dialog Pelunasan Kasbon Pelanggan
class _PayDebtDialog extends ConsumerStatefulWidget {
  final CustomerWithStats customer;

  const _PayDebtDialog({required this.customer});

  @override
  ConsumerState<_PayDebtDialog> createState() => _PayDebtDialogState();
}

class _PayDebtDialogState extends ConsumerState<_PayDebtDialog> {
  final _amountController = TextEditingController();
  String _selectedMethod = 'cash';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _amountController.text = formatRibuan(widget.customer.totalDebt);
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = parseRupiah(_amountController.text);
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nomor pembayaran harus lebih dari Rp 0.')),
      );
      return;
    }

    if (amount > widget.customer.totalDebt) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Nominal pembayaran (${formatRupiah(amount)}) melebihi sisa hutang (${formatRupiah(widget.customer.totalDebt)}).',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    final repo = ref.read(customerRepositoryProvider);

    try {
      await repo.payCustomerDebt(
        customerId: widget.customer.id,
        amount: amount,
        method: _selectedMethod,
      );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Pembayaran kasbon ${formatRupiah(amount)} untuk ${widget.customer.name} berhasil dicatat.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mencatat pembayaran: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Bayar Kasbon: ${widget.customer.name}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Sisa Kasbon:'),
                  Text(
                    formatRupiah(widget.customer.totalDebt),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsSeparatorInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Nominal Bayar (Rp) *',
                hintText: '10.000',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 8),
            // Tombol bayar lunas penuh
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  _amountController.text = formatRibuan(widget.customer.totalDebt);
                },
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: const Text('Bayar Lunas'),
              ),
            ),
            const SizedBox(height: 8),
            const Text('Metode Pembayaran:', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'cash', label: Text('Tunai')),
                ButtonSegment(value: 'qris', label: Text('QRIS')),
                ButtonSegment(value: 'transfer', label: Text('Transfer')),
              ],
              selected: {_selectedMethod},
              onSelectionChanged: (val) {
                setState(() => _selectedMethod = val.first);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _isLoading ? null : _submit,
          child: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Simpan Pembayaran'),
        ),
      ],
    );
  }
}
