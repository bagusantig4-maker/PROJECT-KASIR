import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';

enum ExpenseDateFilter {
  today('Hari Ini'),
  sevenDays('7 Hari Terakhir'),
  thisMonth('Bulan Ini'),
  all('Semua');

  final String label;
  const ExpenseDateFilter(this.label);
}

/// Layar Manajemen Pengeluaran Operasional Toko Kasirku.
class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  ExpenseDateFilter _selectedFilter = ExpenseDateFilter.thisMonth;
  String? _selectedCategoryId;

  DateTime get _startDate {
    final now = DateTime.now();
    switch (_selectedFilter) {
      case ExpenseDateFilter.today:
        return DateTime(now.year, now.month, now.day);
      case ExpenseDateFilter.sevenDays:
        return DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 6));
      case ExpenseDateFilter.thisMonth:
        return DateTime(now.year, now.month, 1);
      case ExpenseDateFilter.all:
        return DateTime(2000, 1, 1);
    }
  }

  DateTime get _endDate {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, 23, 59, 59);
  }

  void _openExpenseForm({ExpenseWithCategory? item}) {
    showDialog(
      context: context,
      builder: (_) => _ExpenseFormDialog(expenseItem: item),
    );
  }

  void _openCategoryManager() {
    showDialog(
      context: context,
      builder: (_) => const _ExpenseCategoryManagerDialog(),
    );
  }

  Future<void> _confirmDeleteExpense(ExpenseWithCategory item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Pengeluaran?'),
        content: Text(
          'Hapus pengeluaran sebesar ${formatRupiah(item.amount)} '
          '(${item.categoryName})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final repo = ref.read(expenseRepositoryProvider);
      await repo.deleteExpense(item.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengeluaran berhasil dihapus')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final repo = ref.watch(expenseRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengeluaran Toko'),
        actions: [
          IconButton(
            icon: const Icon(Icons.category_outlined),
            tooltip: 'Kelola Kategori Biaya',
            onPressed: _openCategoryManager,
          ),
        ],
      ),
      body: StreamBuilder<List<ExpenseWithCategory>>(
        stream: repo.watchExpenses(
          startDate: _startDate,
          endDate: _endDate,
          categoryId: _selectedCategoryId,
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final list = snapshot.data ?? [];
          final totalAmount = list.fold(0, (sum, e) => sum + e.amount);

          return Column(
            children: [
              // 1. Filter Chip Rentang Waktu
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: ExpenseDateFilter.values.map((f) {
                    final isSelected = _selectedFilter == f;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(f.label),
                        selected: isSelected,
                        onSelected: (val) {
                          if (val) setState(() => _selectedFilter = f);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),

              // 2. Banner Total Pengeluaran
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.errorContainer,
                      theme.colorScheme.errorContainer.withValues(alpha: 0.7),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Pengeluaran (${_selectedFilter.label})',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onErrorContainer,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatRupiah(totalAmount),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onErrorContainer,
                          ),
                        ),
                      ],
                    ),
                    Icon(
                      Icons.money_off,
                      size: 36,
                      color: theme.colorScheme.onErrorContainer.withValues(alpha: 0.8),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // 3. Daftar Baris Pengeluaran
              Expanded(
                child: list.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.receipt_long_outlined,
                              size: 56,
                              color: theme.colorScheme.outline,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Belum ada catatan pengeluaran',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tekan tombol + untuk mencatat biaya operasional',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: list.length,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        itemBuilder: (context, index) {
                          final item = list[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor:
                                    theme.colorScheme.error.withValues(alpha: 0.1),
                                foregroundColor: theme.colorScheme.error,
                                child: const Icon(Icons.outbox, size: 20),
                              ),
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.categoryName,
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  Text(
                                    formatRupiah(item.amount),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: theme.colorScheme.error,
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (item.note != null && item.note!.isNotEmpty)
                                    Text(
                                      item.note!,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  Text(
                                    formatTanggal(item.date),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              trailing: PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert),
                                onSelected: (val) {
                                  if (val == 'edit') {
                                    _openExpenseForm(item: item);
                                  } else if (val == 'delete') {
                                    _confirmDeleteExpense(item);
                                  }
                                },
                                itemBuilder: (ctx) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit_outlined, size: 18),
                                        SizedBox(width: 8),
                                        Text('Edit'),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.delete_outline,
                                          size: 18,
                                          color: Theme.of(ctx).colorScheme.error,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Hapus',
                                          style: TextStyle(
                                            color: Theme.of(ctx).colorScheme.error,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Catat Biaya'),
        onPressed: () => _openExpenseForm(),
      ),
    );
  }
}

/// Dialog Form Tambah / Edit Pengeluaran.
class _ExpenseFormDialog extends ConsumerStatefulWidget {
  final ExpenseWithCategory? expenseItem;

  const _ExpenseFormDialog({this.expenseItem});

  @override
  ConsumerState<_ExpenseFormDialog> createState() => _ExpenseFormDialogState();
}

class _ExpenseFormDialogState extends ConsumerState<_ExpenseFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _amountController;
  late TextEditingController _noteController;
  DateTime _selectedDate = DateTime.now();
  String? _selectedCategoryId;
  bool _isSaving = false;

  bool get _isEdit => widget.expenseItem != null;

  @override
  void initState() {
    super.initState();
    final item = widget.expenseItem;
    _amountController = TextEditingController(
      text: item != null && item.amount > 0 ? formatRibuan(item.amount) : '',
    );
    _noteController = TextEditingController(text: item?.note ?? '');
    _selectedDate = item?.date ?? DateTime.now();
    _selectedCategoryId = item?.categoryId;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final amount = parseRupiah(_amountController.text);
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal biaya harus lebih dari 0')),
      );
      return;
    }

    setState(() => _isSaving = true);
    final repo = ref.read(expenseRepositoryProvider);

    if (_isEdit) {
      await repo.updateExpense(
        widget.expenseItem!.id,
        amount: amount,
        date: _selectedDate,
        categoryId: _selectedCategoryId,
        note: _noteController.text,
      );
    } else {
      await repo.createExpense(
        amount: amount,
        date: _selectedDate,
        categoryId: _selectedCategoryId,
        note: _noteController.text,
      );
    }

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEdit
                ? 'Pengeluaran berhasil diperbarui'
                : 'Pengeluaran baru berhasil dicatat',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(
      StreamProvider((ref) => ref.watch(expenseRepositoryProvider).watchCategories()),
    );

    return AlertDialog(
      title: Text(_isEdit ? 'Edit Pengeluaran' : 'Catat Pengeluaran Baru'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Nominal Pengeluaran
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsSeparatorInputFormatter()],
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Nominal Biaya (Rp) *',
                  hintText: '10.000',
                  prefixText: 'Rp ',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Nominal wajib diisi';
                  }
                  if (parseRupiah(val) <= 0) {
                    return 'Nominal harus lebih dari Rp 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Dropdown Kategori Pengeluaran
              categoriesAsync.when(
                data: (categories) {
                  return DropdownButtonFormField<String>(
                    value: _selectedCategoryId,
                    decoration: const InputDecoration(
                      labelText: 'Kategori Biaya',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Tanpa Kategori (Umum)'),
                      ),
                      ...categories.map((c) {
                        return DropdownMenuItem(value: c.id, child: Text(c.name));
                      }),
                    ],
                    onChanged: (val) => setState(() => _selectedCategoryId = val),
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (_, __) => const SizedBox.shrink(),
              ),
              const SizedBox(height: 12),

              // Tanggal Pengeluaran
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: const Text('Tanggal Pengeluaran'),
                subtitle: Text(formatTanggal(_selectedDate)),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: _pickDate,
              ),
              const SizedBox(height: 8),

              // Catatan / Keterangan
              TextFormField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: 'Catatan (Opsional)',
                  hintText: 'Cth: Token listrik 50rb, Sewa lapak Nov',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: primaryActionButtonStyle,
          onPressed: _isSaving ? null : _save,
          child: Text(_isSaving ? 'Menyimpan...' : 'Simpan'),
        ),
      ],
    );
  }
}

/// Dialog Kelola Kategori Pengeluaran Toko.
class _ExpenseCategoryManagerDialog extends ConsumerStatefulWidget {
  const _ExpenseCategoryManagerDialog();

  @override
  ConsumerState<_ExpenseCategoryManagerDialog> createState() =>
      _ExpenseCategoryManagerDialogState();
}

class _ExpenseCategoryManagerDialogState
    extends ConsumerState<_ExpenseCategoryManagerDialog> {
  final TextEditingController _categoryNameController = TextEditingController();

  Future<void> _addCategory() async {
    final name = _categoryNameController.text.trim();
    if (name.isEmpty) return;

    final repo = ref.read(expenseRepositoryProvider);
    await repo.createCategory(name);
    _categoryNameController.clear();
  }

  Future<void> _editCategory(ExpenseCategory category) async {
    final editController = TextEditingController(text: category.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Kategori'),
        content: TextField(
          controller: editController,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nama Kategori'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, editController.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (newName != null && newName.isNotEmpty && mounted) {
      final repo = ref.read(expenseRepositoryProvider);
      await repo.updateCategory(category.id, newName);
    }
  }

  Future<void> _deleteCategory(ExpenseCategory category) async {
    final repo = ref.read(expenseRepositoryProvider);
    await repo.deleteCategory(category.id);
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(
      StreamProvider((ref) => ref.watch(expenseRepositoryProvider).watchCategories()),
    );

    return AlertDialog(
      title: const Text('Kelola Kategori Pengeluaran'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _categoryNameController,
                    decoration: const InputDecoration(
                      labelText: 'Kategori Baru',
                      hintText: 'Cth: Listrik, Gaji',
                      isDense: true,
                    ),
                    onSubmitted: (_) => _addCategory(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _addCategory,
                  child: const Text('Tambah'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            Flexible(
              child: categoriesAsync.when(
                data: (categories) {
                  if (categories.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada kategori pengeluaran.'),
                    );
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: categories.length,
                    itemBuilder: (context, index) {
                      final c = categories[index];
                      return ListTile(
                        dense: true,
                        title: Text(c.name),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, size: 18),
                              onPressed: () => _editCategory(c),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () => _deleteCategory(c),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Selesai'),
        ),
      ],
    );
  }
}
