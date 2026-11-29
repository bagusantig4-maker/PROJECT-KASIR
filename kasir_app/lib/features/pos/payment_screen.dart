import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/motion/motion.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/db/tables/payments.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/pos/cart_provider.dart';
import 'package:kasirku/features/pos/success_screen.dart';

/// Layar Pembayaran POS Kasirku.
/// Mendukung pembayaran Tunai dengan tombol cepat nominal & kalkulasi kembalian,
/// QRIS statis toko, Transfer bank, Kasbon (piutang), serta Split Payment.
class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({super.key});

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  String _selectedMethod = PaymentMethod.cash;
  final TextEditingController _cashController = TextEditingController();
  final TextEditingController _dpController = TextEditingController();
  final FocusNode _cashFocusNode = FocusNode();

  final List<CheckoutPayment> _splitPayments = [];
  bool _isProcessing = false;
  bool _qrisConfirmed = true;
  bool _transferConfirmed = true;

  @override
  void dispose() {
    _cashController.dispose();
    _dpController.dispose();
    _cashFocusNode.dispose();
    super.dispose();
  }

  int _calculateRemaining(int total) {
    final paidSoFar = _splitPayments.fold<int>(0, (sum, p) => sum + p.amount);
    return max(0, total - paidSoFar);
  }

  List<int> _generateQuickAmounts(int remaining) {
    if (remaining <= 0) return [];
    final set = <int>{};
    for (final base in [10000, 20000, 50000, 100000]) {
      if (base > remaining) {
        set.add(base);
      }
    }
    final nextFive = ((remaining + 4999) ~/ 5000) * 5000;
    if (nextFive > remaining) set.add(nextFive);

    final nextTen = ((remaining + 9999) ~/ 10000) * 10000;
    if (nextTen > remaining) set.add(nextTen);

    final list = set.toList()..sort();
    return list.take(4).toList();
  }

  void _addSplitPayment(String method, int amount) {
    if (amount <= 0) return;
    setState(() {
      _splitPayments.add(
        CheckoutPayment(
          method: method,
          amount: amount,
          note: 'Split Payment (${method.toUpperCase()})',
        ),
      );
      _cashController.clear();
      _dpController.clear();
    });
  }

  void _removeSplitPayment(int index) {
    setState(() {
      _splitPayments.removeAt(index);
    });
  }

  Future<void> _handleComplete(int remaining) async {
    if (_isProcessing) return;

    if (_selectedMethod == 'kasbon') {
      final cartState = ref.read(cartProvider);
      if (cartState.customerId == null || cartState.customerId!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pilih pelanggan terlebih dahulu untuk transaksi kasbon.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }

    setState(() => _isProcessing = true);
    try {
      final cartState = ref.read(cartProvider);
      final payments = List<CheckoutPayment>.from(_splitPayments);
      int change = 0;

      if (_selectedMethod == PaymentMethod.cash) {
        final cashEntered = parseRupiah(_cashController.text);
        change = max(0, cashEntered - remaining);
        if (remaining > 0) {
          payments.add(
            CheckoutPayment(
              method: PaymentMethod.cash,
              amount: remaining,
              note: change > 0
                  ? 'Diterima: ${formatRupiah(cashEntered)}, Kembali: ${formatRupiah(change)}'
                  : 'Uang pas',
            ),
          );
        }
      } else if (_selectedMethod == PaymentMethod.qris) {
        if (remaining > 0) {
          payments.add(
            CheckoutPayment(
              method: PaymentMethod.qris,
              amount: remaining,
              note: 'QRIS Statis',
            ),
          );
        }
      } else if (_selectedMethod == PaymentMethod.transfer) {
        if (remaining > 0) {
          payments.add(
            CheckoutPayment(
              method: PaymentMethod.transfer,
              amount: remaining,
              note: 'Transfer Bank',
            ),
          );
        }
      } else if (_selectedMethod == 'kasbon') {
        final dp = parseRupiah(_dpController.text);
        if (dp > 0) {
          payments.add(
            CheckoutPayment(
              method: PaymentMethod.cash,
              amount: min(dp, remaining),
              note: 'DP Kasbon',
            ),
          );
        }
      }

      final repo = ref.read(transactionRepositoryProvider);
      final tx = await repo.checkoutFromCart(
        cart: cartState,
        payments: payments,
      );

      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => SuccessScreen(
              transaction: tx,
              change: change,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyelesaikan pembayaran: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final theme = Theme.of(context);
    final remaining = _calculateRemaining(cart.total);

    // Evaluasi validasi tombol selesai
    final cashEntered = parseRupiah(_cashController.text);
    final isCashValid = cashEntered >= remaining;
    final canComplete = cart.isNotEmpty &&
        !_isProcessing &&
        ((_selectedMethod == PaymentMethod.cash && (isCashValid || remaining == 0)) ||
            (_selectedMethod == PaymentMethod.qris && _qrisConfirmed) ||
            (_selectedMethod == PaymentMethod.transfer && _transferConfirmed) ||
            _selectedMethod == 'kasbon');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pembayaran'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Tampilan Total Belanja (displaySmall, tebal)
                    Center(
                      child: Column(
                        children: [
                          Text(
                            remaining < cart.total ? 'Sisa Tagihan' : 'Total Belanja',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            formatRupiah(remaining),
                            style: theme.textTheme.displaySmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          if (_splitPayments.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4.0),
                              child: Text(
                                'Total Nota: ${formatRupiah(cart.total)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.outline,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 2. SegmentedButton Metode Pembayaran [Tunai, QRIS, Transfer, Kasbon]
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: PaymentMethod.cash,
                          label: Text('Tunai', style: TextStyle(fontSize: 12)),
                          icon: Icon(Icons.money, size: 18),
                        ),
                        ButtonSegment(
                          value: PaymentMethod.qris,
                          label: Text('QRIS', style: TextStyle(fontSize: 12)),
                          icon: Icon(Icons.qr_code_2, size: 18),
                        ),
                        ButtonSegment(
                          value: PaymentMethod.transfer,
                          label: Text('Transfer', style: TextStyle(fontSize: 12)),
                          icon: Icon(Icons.account_balance, size: 18),
                        ),
                        ButtonSegment(
                          value: 'kasbon',
                          label: Text('Kasbon', style: TextStyle(fontSize: 12)),
                          icon: Icon(Icons.receipt_outlined, size: 18),
                        ),
                      ],
                      selected: {_selectedMethod},
                      onSelectionChanged: (val) {
                        MotionTokens.selectionClick();
                        setState(() {
                          _selectedMethod = val.first;
                          _cashController.clear();
                        });
                      },
                    ),
                    const SizedBox(height: 20),

                    // 3. Panel Konten Dinamis Berdasarkan Metode
                    if (_selectedMethod == PaymentMethod.cash) ...[
                      // Input Uang Diterima
                      TextField(
                        controller: _cashController,
                        focusNode: _cashFocusNode,
                        keyboardType: TextInputType.number,
                        inputFormatters: [ThousandsSeparatorInputFormatter()],
                        decoration: InputDecoration(
                          labelText: 'Uang Diterima',
                          prefixText: 'Rp ',
                          hintText: '10.000',
                          suffixIcon: _cashController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    _cashController.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),

                      // Tombol Cepat Nominal: [Uang Pas], [10rb], [20rb], [50rb], [100rb]
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.check, size: 16),
                            label: Text('Uang Pas (${formatRupiah(remaining)})'),
                            onPressed: () {
                              MotionTokens.selectionClick();
                              _cashController.text = formatRibuan(remaining);
                              setState(() {});
                            },
                          ),
                          ..._generateQuickAmounts(remaining).map((amt) {
                            final label = amt >= 1000 && amt % 1000 == 0
                                ? '${amt ~/ 1000}rb'
                                : formatRupiah(amt);
                            return ActionChip(
                              label: Text(label),
                              onPressed: () {
                                MotionTokens.selectionClick();
                                _cashController.text = formatRibuan(amt);
                                setState(() {});
                              },
                            );
                          }),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Tampilan Kembalian (Hijau semantik tebal besar)
                      if (cashEntered >= remaining && remaining > 0) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            color: semanticSuccess.withValues(alpha: 0.12),
                            borderRadius: AppRadii.borderMd,
                            border: Border.all(
                              color: semanticSuccess.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'KEMBALIAN',
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color: semanticSuccess,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    formatRupiah(cashEntered - remaining),
                                    style: theme.textTheme.headlineMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: semanticSuccess,
                                      fontFeatures: AppTypography.tabularFigures,
                                    ),
                                  ),
                                ],
                              ),
                              const Icon(
                                Icons.check_circle_outline,
                                color: semanticSuccess,
                                size: 36,
                              ),
                            ],
                          ),
                        )
                            .animate()
                            .fadeIn(duration: MotionTokens.durationFast)
                            .scale(
                              begin: const Offset(0.96, 0.96),
                              end: const Offset(1, 1),
                              curve: MotionTokens.springBounce,
                            ),
                      ] else if (cashEntered > 0 && cashEntered < remaining) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.errorContainer.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: theme.colorScheme.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Kekurangan: ${formatRupiah(remaining - cashEntered)}',
                                  style: TextStyle(
                                    color: theme.colorScheme.error,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              // Tombol Split Payment
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                ),
                                icon: const Icon(Icons.add, size: 16),
                                label: const Text('Split'),
                                onPressed: () {
                                  _addSplitPayment(PaymentMethod.cash, cashEntered);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ] else if (_selectedMethod == PaymentMethod.qris) ...[
                      // Tampilan QRIS Statis Toko
                      Consumer(
                        builder: (context, ref, _) {
                          final settingsAsync = ref.watch(receiptSettingsStreamProvider);
                          final qrisPath = settingsAsync.valueOrNull?.qrisImagePath ?? '';
                          return Card(
                            elevation: 0,
                            color: theme.colorScheme.surfaceContainerLow,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: theme.colorScheme.outlineVariant),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(20.0),
                              child: Column(
                                children: [
                                  if (qrisPath.isNotEmpty && File(qrisPath).existsSync())
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.file(
                                        File(qrisPath),
                                        width: 200,
                                        height: 200,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) => Icon(
                                          Icons.qr_code_2,
                                          size: 96,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    )
                                  else
                                    Icon(
                                      Icons.qr_code_2,
                                      size: 96,
                                      color: theme.colorScheme.primary,
                                    ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'QRIS STATIS TOKO',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Tunjukkan QRIS toko kepada pelanggan untuk nominal:',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.outline,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    formatRupiah(remaining),
                                    style: theme.textTheme.headlineSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                  if (qrisPath.isEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Atur gambar QRIS di Pengaturan Toko',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.colorScheme.outline,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 16),
                                  FilledButton.tonalIcon(
                                    icon: Icon(_qrisConfirmed
                                        ? Icons.check_circle
                                        : Icons.radio_button_unchecked),
                                    label: Text(_qrisConfirmed
                                        ? 'Sudah Diterima'
                                        : 'Konfirmasi Diterima'),
                                    onPressed: () {
                                      setState(() => _qrisConfirmed = !_qrisConfirmed);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ] else if (_selectedMethod == PaymentMethod.transfer) ...[
                      // Tampilan Transfer Bank
                      Card(
                        elevation: 0,
                        color: theme.colorScheme.surfaceContainerLow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: theme.colorScheme.outlineVariant),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: Column(
                            children: [
                              Icon(
                                Icons.account_balance,
                                size: 64,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Transfer Rekening Toko',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      'BCA: 123-456-7890',
                                      style: theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const Text('a/n TOKO KASIRKU'),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Nominal Transfer: ${formatRupiah(remaining)}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 16),
                              FilledButton.tonalIcon(
                                icon: Icon(_transferConfirmed
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked),
                                label: Text(_transferConfirmed
                                    ? 'Sudah Diterima'
                                    : 'Konfirmasi Diterima'),
                                onPressed: () {
                                  setState(
                                    () => _transferConfirmed = !_transferConfirmed,
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else if (_selectedMethod == 'kasbon') ...[
                      // Tampilan Kasbon
                      Card(
                        elevation: 0,
                        color: semanticWarning.withValues(alpha: 0.08),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: semanticWarning.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.receipt_long, color: semanticWarning),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Pencatatan Kasbon (Hutang)',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: semanticWarning,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              // Pemilih Pelanggan (Wajib untuk kasbon)
                              Consumer(
                                builder: (context, ref, _) {
                                  final customersAsync = ref.watch(customersStreamProvider(null));
                                  final currentCustomerId = ref.watch(cartProvider).customerId;

                                  return customersAsync.when(
                                    loading: () => const LinearProgressIndicator(),
                                    error: (err, _) => Text('Error pelanggan: $err'),
                                    data: (customers) {
                                      if (customers.isEmpty) {
                                        return Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Colors.red.shade50,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'Belum ada data pelanggan. Tambahkan pelanggan di menu Lainnya > Pelanggan terlebih dahulu.',
                                            style: TextStyle(color: Colors.red, fontSize: 13),
                                          ),
                                        );
                                      }

                                      return DropdownButtonFormField<String>(
                                        value: customers.any((c) => c.id == currentCustomerId)
                                            ? currentCustomerId
                                            : null,
                                        decoration: const InputDecoration(
                                          labelText: 'Pilih Pelanggan * (Wajib)',
                                          prefixIcon: Icon(Icons.person_rounded),
                                        ),
                                        hint: const Text('Pilih pelanggan penanggung kasbon'),
                                        items: customers.map((c) {
                                          return DropdownMenuItem<String>(
                                            value: c.id,
                                            child: Text('${c.name} (Hutang: ${formatRupiah(c.totalDebt)})'),
                                          );
                                        }).toList(),
                                        onChanged: (val) {
                                          ref.read(cartProvider.notifier).setCustomer(val);
                                        },
                                      );
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _dpController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  ThousandsSeparatorInputFormatter()
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Uang Muka / DP (Boleh 0)',
                                  prefixText: 'Rp ',
                                  hintText: '0',
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                              const SizedBox(height: 12),
                              Builder(builder: (_) {
                                final dp = parseRupiah(_dpController.text);
                                final sisaHutang = max(0, remaining - dp);
                                return Text(
                                  'Sisa piutang yang dicatat: ${formatRupiah(sisaHutang)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // 4. Daftar Split Payment Yang Sudah Ditambahkan
                    if (_splitPayments.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        'Pembayaran Terbagi (Split Payment)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ..._splitPayments.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final p = entry.value;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 6),
                          child: ListTile(
                            dense: true,
                            leading: Icon(
                              p.method == PaymentMethod.cash
                                  ? Icons.money
                                  : (p.method == PaymentMethod.qris
                                      ? Icons.qr_code_2
                                      : Icons.account_balance),
                            ),
                            title: Text(p.method.toUpperCase()),
                            subtitle: Text(formatRupiah(p.amount)),
                            trailing: IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => _removeSplitPayment(idx),
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),

            // 5. Tombol Aksi Utama SELESAI (Tinggi 56dp)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: FilledButton(
                style: primaryActionButtonStyle,
                onPressed: canComplete ? () => _handleComplete(remaining) : null,
                child: _isProcessing
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text('SELESAI'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
