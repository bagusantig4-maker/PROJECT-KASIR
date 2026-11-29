import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/motion/motion.dart';
import 'package:kasirku/core/qty.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/customers/customers_screen.dart';
import 'package:share_plus/share_plus.dart';
import 'report_service.dart';

enum ReportPeriod {
  today('Hari Ini'),
  yesterday('Kemarin'),
  sevenDays('7 Hari'),
  thirtyDays('30 Hari'),
  thisMonth('Bulan Ini'),
  lastMonth('Bulan Lalu'),
  custom('Kustom');

  final String label;
  const ReportPeriod(this.label);
}

/// Layar Laporan Penjualan, Keuangan & Laba/Rugi Kasirku.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportPeriod _period = ReportPeriod.thisMonth;
  late DateTime _startDate;
  late DateTime _endDate;
  FullReportData? _cachedReportData;

  @override
  void initState() {
    super.initState();
    _updateDates();
  }

  void _updateDates() {
    final now = DateTime.now();
    switch (_period) {
      case ReportPeriod.today:
        _startDate = DateTime(now.year, now.month, now.day);
        _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
        break;
      case ReportPeriod.yesterday:
        final y = now.subtract(const Duration(days: 1));
        _startDate = DateTime(y.year, y.month, y.day);
        _endDate = DateTime(y.year, y.month, y.day, 23, 59, 59);
        break;
      case ReportPeriod.sevenDays:
        _startDate = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 6));
        _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
        break;
      case ReportPeriod.thirtyDays:
        _startDate = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 29));
        _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
        break;
      case ReportPeriod.thisMonth:
        _startDate = DateTime(now.year, now.month, 1);
        _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
        break;
      case ReportPeriod.lastMonth:
        final firstDayLastMonth = DateTime(now.year, now.month - 1, 1);
        final lastDayLastMonth = DateTime(now.year, now.month, 0, 23, 59, 59);
        _startDate = firstDayLastMonth;
        _endDate = lastDayLastMonth;
        break;
      case ReportPeriod.custom:
        // Tetap menggunakan rentang yang sudah dipilih
        break;
    }
  }

  Future<void> _selectCustomDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
    );

    if (picked != null) {
      setState(() {
        _period = ReportPeriod.custom;
        _startDate = DateTime(
          picked.start.year,
          picked.start.month,
          picked.start.day,
        );
        _endDate = DateTime(
          picked.end.year,
          picked.end.month,
          picked.end.day,
          23,
          59,
          59,
        );
      });
    }
  }

  Future<void> _printReportSummary() async {
    if (_cachedReportData == null) return;
    MotionTokens.lightImpact();
    final settings = await ref.read(settingsRepositoryProvider).getReceiptSettings();
    await const ReportService().printThermalReport(
      data: _cachedReportData!,
      settings: settings,
    );
  }

  void _showExportOptionsSheet() {
    if (_cachedReportData == null) return;
    MotionTokens.lightImpact();
    final data = _cachedReportData!;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: AppRadii.sheetTop),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Ekspor & Bagikan Laporan',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.white,
                  child: Icon(Icons.print_rounded),
                ),
                title: const Text('Cetak Struk Rekap Thermal'),
                subtitle: const Text('Cetak ringkasan ke printer thermal 58mm/80mm'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final settings = await ref.read(settingsRepositoryProvider).getReceiptSettings();
                  await const ReportService().printThermalReport(data: data, settings: settings);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                  child: Icon(Icons.picture_as_pdf_rounded),
                ),
                title: const Text('Bagikan Rekap PDF'),
                subtitle: const Text('Kirim berkas PDF struk rekap penjualan'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final settings = await ref.read(settingsRepositoryProvider).getReceiptSettings();
                  await const ReportService().shareThermalPdfReport(data: data, settings: settings);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  child: Icon(Icons.table_chart_rounded),
                ),
                title: const Text('Ekspor File CSV (Excel)'),
                subtitle: const Text('Unduh data tabular ringkasan laporan & transaksi'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await const ReportService().shareCsvReport(data);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                  child: Icon(Icons.chat_outlined),
                ),
                title: const Text('Kirim Ringkasan Teks (WhatsApp)'),
                subtitle: const Text('Salin atau bagikan pesan rekap omset & laba'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final settings = await ref.read(settingsRepositoryProvider).getReceiptSettings();
                  final text = const ReportService().generatePlainTextSummary(data: data, settings: settings);
                  await Share.share(text, subject: 'Rekap Laporan Penjualan');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reportRepo = ref.watch(reportRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan & Analisis'),
        actions: [
          IconButton(
            icon: const Icon(Icons.print_outlined),
            tooltip: 'Cetak Rekap Thermal',
            onPressed: _cachedReportData == null ? null : _printReportSummary,
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Ekspor / Bagikan Laporan',
            onPressed: _cachedReportData == null ? null : _showExportOptionsSheet,
          ),
        ],
      ),
      body: FutureBuilder(
        future: Future.wait([
          reportRepo.getSalesReportSummary(
            startDate: _startDate,
            endDate: _endDate,
          ),
          reportRepo.getTopSellingProducts(
            startDate: _startDate,
            endDate: _endDate,
            limit: 5,
          ),
          reportRepo.getSalesByCategory(
            startDate: _startDate,
            endDate: _endDate,
          ),
          reportRepo.getSalesByPaymentMethod(
            startDate: _startDate,
            endDate: _endDate,
          ),
          reportRepo.getDebtSummary(),
          reportRepo.getStockValuation(),
          reportRepo.getSalesTrend(
            startDate: _startDate,
            endDate: _endDate,
          ),
        ]),
        builder: (context, AsyncSnapshot<List<dynamic>> snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ShimmerSkeleton.line(width: 220, height: 36),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: ShimmerSkeleton.card(height: 96)),
                    const SizedBox(width: 12),
                    Expanded(child: ShimmerSkeleton.card(height: 96)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: ShimmerSkeleton.card(height: 96)),
                    const SizedBox(width: 12),
                    Expanded(child: ShimmerSkeleton.card(height: 96)),
                  ],
                ),
                const SizedBox(height: 20),
                ShimmerSkeleton.card(height: 220),
              ],
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Terjadi kesalahan memuat laporan: ${snapshot.error}'),
            );
          }

          final summary = snapshot.data![0] as SalesReportSummary;
          final topProducts = snapshot.data![1] as List<TopSellingProduct>;
          final categoryBreakdown = snapshot.data![2] as List<SalesByCategory>;
          final paymentBreakdown =
              snapshot.data![3] as List<SalesByPaymentMethod>;
          final debt = snapshot.data![4] as DebtSummary;
          final stock = snapshot.data![5] as StockValuation;
          final trendPoints = snapshot.data![6] as List<SalesTrendPoint>;

          _cachedReportData = FullReportData(
            startDate: _startDate,
            endDate: _endDate,
            periodLabel: _period.label,
            summary: summary,
            topProducts: topProducts,
            categories: categoryBreakdown,
            payments: paymentBreakdown,
            debt: debt,
            stock: stock,
          );

          return RefreshIndicator(
            onRefresh: () async {
              setState(() {});
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // 1. Filter Rentang Tanggal
                _buildPeriodFilterChips(),
                const SizedBox(height: 16),

                // 2. Kartu KPI Ringkasan Finansial Utama
                _buildKpiSummaryCards(theme, summary),
                const SizedBox(height: 20),

                // 3. Grafik Tren Penjualan Visual (fl_chart)
                _buildSalesTrendChart(theme, trendPoints),
                const SizedBox(height: 20),

                // 4. Analisis Produk Terlaris
                _buildTopProductsCard(theme, topProducts),
                const SizedBox(height: 20),

                // 5. Penjualan per Kategori & Metode Bayar
                _buildCategoryAndPaymentSection(
                  theme,
                  categoryBreakdown,
                  paymentBreakdown,
                ),
                const SizedBox(height: 20),

                // 6. Ringkasan Piutang Kasbon & Valuasi Nilai Stok
                _buildDebtAndStockSection(theme, debt, stock),
                const SizedBox(height: 32),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPeriodFilterChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ...ReportPeriod.values.map((p) {
            final isSelected = _period == p;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(p.label),
                selected: isSelected,
                onSelected: (val) {
                  if (p == ReportPeriod.custom) {
                    _selectCustomDateRange();
                  } else {
                    setState(() {
                      _period = p;
                      _updateDates();
                    });
                  }
                },
              ),
            );
          }),
          if (_period == ReportPeriod.custom)
            ActionChip(
              avatar: const Icon(Icons.date_range, size: 16),
              label: Text(
                '${_startDate.day}/${_startDate.month} - ${_endDate.day}/${_endDate.month}',
              ),
              onPressed: _selectCustomDateRange,
            ),
        ],
      ),
    );
  }

  Widget _buildKpiSummaryCards(ThemeData theme, SalesReportSummary summary) {
    final isDark = theme.brightness == Brightness.dark;
    final margin = summary.totalRevenue > 0
        ? (summary.netProfit / summary.totalRevenue) * 100
        : 0.0;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                isDark: isDark,
                title: 'Omzet Penjualan',
                amount: summary.totalRevenue,
                subtitle: '${summary.completedTransactionCount} transaksi sukses',
                color: isDark ? Colors.green.shade300 : Colors.green.shade700,
                bgColor: isDark ? Colors.green.withValues(alpha: 0.15) : Colors.green.shade50,
                icon: Icons.point_of_sale,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricCard(
                isDark: isDark,
                title: 'Laba Kotor',
                amount: summary.grossProfit,
                subtitle: 'Modal (HPP): ${formatRupiah(summary.totalCost)}',
                color: isDark ? Colors.teal.shade300 : Colors.teal.shade700,
                bgColor: isDark ? Colors.teal.withValues(alpha: 0.15) : Colors.teal.shade50,
                icon: Icons.trending_up,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                isDark: isDark,
                title: 'Pengeluaran',
                amount: summary.totalExpenses,
                subtitle: 'Biaya operasional kas',
                color: isDark ? Colors.orange.shade300 : Colors.orange.shade800,
                bgColor: isDark ? Colors.orange.withValues(alpha: 0.15) : Colors.orange.shade50,
                icon: Icons.money_off,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildMetricCard(
                isDark: isDark,
                title: 'Laba Bersih',
                amount: summary.netProfit,
                subtitle: 'Margin: ${margin.toStringAsFixed(1)}%',
                color: summary.netProfit >= 0
                    ? (isDark ? Colors.blue.shade300 : Colors.blue.shade800)
                    : (isDark ? Colors.red.shade300 : Colors.red.shade800),
                bgColor: summary.netProfit >= 0
                    ? (isDark ? Colors.blue.withValues(alpha: 0.15) : Colors.blue.shade50)
                    : (isDark ? Colors.red.withValues(alpha: 0.15) : Colors.red.shade50),
                icon: Icons.account_balance_wallet,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required bool isDark,
    required String title,
    required int amount,
    required String subtitle,
    required Color color,
    required Color bgColor,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadii.borderLg,
        border: Border.all(color: color.withValues(alpha: isDark ? 0.3 : 0.2)),
        boxShadow: isDark ? null : AppShadows.subtle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
              Icon(icon, size: 18, color: color),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            formatRupiah(amount),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: color,
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 10.5,
              color: color.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSalesTrendChart(
    ThemeData theme,
    List<SalesTrendPoint> points,
  ) {
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }

    final isDark = theme.brightness == Brightness.dark;
    final maxRevenue = points.fold(0, (maxVal, p) => max(maxVal, p.revenue));
    final maxY = maxRevenue > 0 ? (maxRevenue * 1.2).toDouble() : 100000.0;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.bar_chart, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Grafik Tren Penjualan',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: RepaintBoundary(
                child: BarChart(
                BarChartData(
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx >= 0 && idx < points.length) {
                            // Tampilkan label hanya tiap beberapa titik jika padat
                            final step = (points.length / 6).ceil();
                            if (idx % step == 0 || idx == points.length - 1) {
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  points[idx].label,
                                  style: const TextStyle(fontSize: 10),
                                ),
                              );
                            }
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: points.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final point = entry.value;
                    return BarChartGroupData(
                      x: idx,
                      barRods: [
                        BarChartRodData(
                          toY: point.revenue.toDouble(),
                          color: point.revenue > 0
                              ? theme.colorScheme.primary
                              : (isDark ? Colors.grey.shade700 : Colors.grey.shade300),
                          width: points.length > 15 ? 8 : 14,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final pt = points[group.x];
                        return BarTooltipItem(
                          '${pt.label}\n${formatRupiah(pt.revenue)}\n(${pt.transactionCount} nota)',
                          const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
      ),
    );
  }

  Widget _buildTopProductsCard(
    ThemeData theme,
    List<TopSellingProduct> products,
  ) {
    final isDark = theme.brightness == Brightness.dark;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.military_tech_outlined,
                  color: isDark ? AppColors.warning : Colors.amber.shade800,
                ),
                const SizedBox(width: 8),
                Text(
                  '5 Produk Terlaris',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (products.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text(
                    'Belum ada data penjualan pada periode ini',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    ),
                  ),
                ),
              )
            else
              ...products.asMap().entries.map((entry) {
                final rank = entry.key + 1;
                final p = entry.value;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: rank == 1
                              ? (isDark ? const Color(0x2EFF9500) : const Color(0xFFFFF3E0))
                              : (isDark ? AppColors.darkSurfaceSecondary : AppColors.lightSurfaceSecondary),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: rank == 1
                                ? (isDark ? AppColors.warning : const Color(0xFFFFCC80))
                                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          '$rank',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: rank == 1
                                ? (isDark ? AppColors.warning : const Color(0xFFB25000))
                                : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.name,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${formatQty(p.totalQty, p.unit)} terjual',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        formatRupiah(p.totalRevenue),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryAndPaymentSection(
    ThemeData theme,
    List<SalesByCategory> categories,
    List<SalesByPaymentMethod> payments,
  ) {
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      children: [
        // Penjualan per Kategori
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.pie_chart_outline, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(
                      'Penjualan per Kategori',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (categories.isEmpty)
                  Text(
                    'Belum ada data',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    ),
                  )
                else
                  ...categories.map((c) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                c.categoryName,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                '${formatRupiah(c.totalRevenue)} (${c.percentage.toStringAsFixed(1)}%)',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: c.percentage / 100,
                            borderRadius: BorderRadius.circular(4),
                            minHeight: 6,
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Penjualan per Metode Bayar
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.payment, color: isDark ? Colors.blue.shade300 : Colors.blue.shade700),
                    const SizedBox(width: 8),
                    Text(
                      'Metode Pembayaran',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (payments.isEmpty)
                  Text(
                    'Belum ada data',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    ),
                  )
                else
                  ...payments.map((p) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            p.method.toUpperCase(),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${formatRupiah(p.totalAmount)} (${p.percentage.toStringAsFixed(1)}%)',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDebtAndStockSection(
    ThemeData theme,
    DebtSummary debt,
    StockValuation stock,
  ) {
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      children: [
        // Piutang Kasbon
        Card(
          color: isDark ? Colors.amber.withValues(alpha: 0.12) : Colors.amber.shade50,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: isDark ? Colors.amber.shade700 : Colors.amber.shade300,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              MotionTokens.lightImpact();
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CustomersScreen()),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: isDark ? Colors.amber.withValues(alpha: 0.25) : Colors.amber.shade200,
                    foregroundColor: isDark ? Colors.amber.shade300 : Colors.amber.shade900,
                    child: const Icon(Icons.receipt),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Piutang Kasbon Belum Lunas',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.darkTextPrimary : null,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatRupiah(debt.totalUnpaidDebt),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.amber.shade300 : Colors.amber.shade900,
                          ),
                        ),
                        Text(
                          'Dari ${debt.customersWithDebtCount} pelanggan • Ketuk untuk kelola',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.amber.shade400 : Colors.amber.shade800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: isDark ? Colors.amber.shade400 : Colors.amber.shade800,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Valuasi Aset Stok
        Card(
          color: isDark ? Colors.indigo.withValues(alpha: 0.12) : Colors.indigo.shade50,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: isDark ? Colors.indigo.shade400 : Colors.indigo.shade200,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.inventory_2,
                      color: isDark ? Colors.indigo.shade300 : Colors.indigo.shade700,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Valuasi Nilai Aset Stok Toko',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.indigo.shade200 : Colors.indigo.shade900,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Nilai Modal Aset (HPP):', style: TextStyle(fontSize: 12)),
                    Text(
                      formatRupiah(stock.totalCostValue),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Potensi Nilai Jual:', style: TextStyle(fontSize: 12)),
                    Text(
                      formatRupiah(stock.totalRetailValue),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Potensi Keuntungan Bersih:', style: TextStyle(fontSize: 12)),
                    Text(
                      formatRupiah(stock.potentialProfit),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: isDark ? Colors.green.shade300 : Colors.green.shade700,
                      ),
                    ),
                  ],
                ),
                if (stock.lowStockCount > 0) ...[
                  const Divider(),
                  Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 16,
                        color: isDark ? AppColors.error : Colors.red,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${stock.lowStockCount} varian produk stoknya menipis',
                        style: TextStyle(
                          color: isDark ? AppColors.error : Colors.red,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
