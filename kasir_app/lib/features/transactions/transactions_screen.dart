import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/motion/motion.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/db/tables/transactions.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/transactions/transaction_detail_dialog.dart';

/// Layar Riwayat Transaksi Penjualan Toko Kasirku dengan estetika Apple & animasi pegas.
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedStatus = 'all'; // all, completed, void, debt
  String _selectedDateRange = 'all'; // all, today, week, month

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final txRepo = ref.watch(transactionRepositoryProvider);

    // Filter tanggal
    DateTime? startDate;
    final now = DateTime.now();
    if (_selectedDateRange == 'today') {
      startDate = DateTime(now.year, now.month, now.day);
    } else if (_selectedDateRange == 'week') {
      startDate = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 7));
    } else if (_selectedDateRange == 'month') {
      startDate = DateTime(now.year, now.month, 1);
    }

    // Filter status
    String? statusParam;
    if (_selectedStatus == 'completed') statusParam = TransactionStatus.completed;
    if (_selectedStatus == 'void') statusParam = TransactionStatus.voided;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Transaksi'),
      ),
      body: Column(
        children: [
          // 1. Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SearchBar(
              controller: _searchController,
              hintText: 'Cari no nota atau catatan...',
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

          // 2. Filter Bar (Filter Rentang Waktu & Status)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                // Filter Waktu
                FilterChip(
                  label: const Text('Semua Waktu'),
                  selected: _selectedDateRange == 'all',
                  onSelected: (_) {
                    MotionTokens.selectionClick();
                    setState(() => _selectedDateRange = 'all');
                  },
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('Hari Ini'),
                  selected: _selectedDateRange == 'today',
                  onSelected: (_) {
                    MotionTokens.selectionClick();
                    setState(() => _selectedDateRange = 'today');
                  },
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('7 Hari Terakhir'),
                  selected: _selectedDateRange == 'week',
                  onSelected: (_) {
                    MotionTokens.selectionClick();
                    setState(() => _selectedDateRange = 'week');
                  },
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('Bulan Ini'),
                  selected: _selectedDateRange == 'month',
                  onSelected: (_) {
                    MotionTokens.selectionClick();
                    setState(() => _selectedDateRange = 'month');
                  },
                ),
                const SizedBox(width: 12),
                Container(width: 1, height: 24, color: Theme.of(context).dividerColor),
                const SizedBox(width: 12),

                // Filter Status
                FilterChip(
                  label: const Text('Semua Status'),
                  selected: _selectedStatus == 'all',
                  onSelected: (_) {
                    MotionTokens.selectionClick();
                    setState(() => _selectedStatus = 'all');
                  },
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('Selesai'),
                  selected: _selectedStatus == 'completed',
                  onSelected: (_) {
                    MotionTokens.selectionClick();
                    setState(() => _selectedStatus = 'completed');
                  },
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('Void / Batal'),
                  selected: _selectedStatus == 'void',
                  onSelected: (_) {
                    MotionTokens.selectionClick();
                    setState(() => _selectedStatus = 'void');
                  },
                ),
                const SizedBox(width: 6),
                FilterChip(
                  label: const Text('Kasbon Belum Lunas'),
                  selected: _selectedStatus == 'debt',
                  onSelected: (_) {
                    MotionTokens.selectionClick();
                    setState(() => _selectedStatus = 'debt');
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 12),

          // 3. Stream Daftar Transaksi dengan Shimmer Loading & BouncyCard
          Expanded(
            child: StreamBuilder<List<TransactionWithDetails>>(
              stream: txRepo.watchTransactions(
                status: statusParam,
                startDate: startDate,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: 4,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) => ShimmerSkeleton.card(
                      height: 110,
                      borderRadius: AppRadii.borderLg,
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Terjadi error: ${snapshot.error}'));
                }

                var list = snapshot.data ?? [];

                // Filter search query
                if (_searchQuery.isNotEmpty) {
                  final q = _searchQuery.toLowerCase();
                  list = list.where((t) {
                    final numMatch = t.transaction.number.toLowerCase().contains(q);
                    final noteMatch = t.transaction.note?.toLowerCase().contains(q) ?? false;
                    return numMatch || noteMatch;
                  }).toList();
                }

                // Filter kasbon belum lunas
                if (_selectedStatus == 'debt') {
                  list = list.where((t) => t.isCompleted && t.remainingDebt > 0).toList();
                }

                if (list.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 64,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Tidak ada transaksi yang cocok.',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final txWithDetails = list[index];
                    return AnimatedItem(
                      index: index,
                      child: _TransactionCard(
                        key: ValueKey('tx_${txWithDetails.transaction.id}'),
                        txWithDetails: txWithDetails,
                        onTap: () {
                          MotionTokens.lightImpact();
                          TransactionDetailDialog.show(context, txWithDetails);
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionCard extends StatelessWidget {
  final TransactionWithDetails txWithDetails;
  final VoidCallback onTap;

  const _TransactionCard({
    super.key,
    required this.txWithDetails,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tx = txWithDetails.transaction;
    final isVoid = txWithDetails.isVoid;
    final remainingDebt = txWithDetails.remainingDebt;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return BouncyCard(
      onTap: onTap,
      borderRadius: AppRadii.borderLg,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                tx.number,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
              _buildStatusBadge(theme),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            formatTanggal(tx.createdAt),
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.outline,
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
          if (tx.note != null && tx.note!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Catatan: ${tx.note}',
              style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),
          ],
          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${txWithDetails.items.length} Barang',
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatRupiah(tx.total),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      decoration: isVoid ? TextDecoration.lineThrough : null,
                      color: isVoid
                          ? (isDark ? AppColors.darkTextTertiary : Colors.grey.shade600)
                          : theme.colorScheme.primary,
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                  if (remainingDebt > 0)
                    Text(
                      'Sisa: ${formatRupiah(remainingDebt)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.warning : const Color(0xFFB25000),
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;

    if (txWithDetails.isVoid) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: isDark ? const Color(0x2EFF3B30) : const Color(0xFFFFEBEE),
          borderRadius: AppRadii.borderSm,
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
    if (txWithDetails.isDraft) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF21262D) : const Color(0xFFF3F4F6),
          borderRadius: AppRadii.borderSm,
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
    if (txWithDetails.remainingDebt > 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: isDark ? const Color(0x2EFF9500) : const Color(0xFFFFF3E0),
          borderRadius: AppRadii.borderSm,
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? const Color(0x2E34C759) : const Color(0xFFE8F5E9),
        borderRadius: AppRadii.borderSm,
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
