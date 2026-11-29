import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'sample_data_service.dart';

/// Layar Onboarding & Setup Awal Toko Kasirku.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _storeNameController =
      TextEditingController(text: 'Warung Berkah Kasirku');
  final TextEditingController _storeAddressController =
      TextEditingController();
  final TextEditingController _storePhoneController =
      TextEditingController();

  bool _loadSampleData = true;
  bool _isSettingUp = false;

  @override
  void dispose() {
    _storeNameController.dispose();
    _storeAddressController.dispose();
    _storePhoneController.dispose();
    super.dispose();
  }

  Future<void> _startApp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSettingUp = true);

    final storeName = _storeNameController.text.trim();
    final address = _storeAddressController.text.trim();
    final phone = _storePhoneController.text.trim();

    final productRepo = ref.read(productRepositoryProvider);
    final customerRepo = ref.read(customerRepositoryProvider);
    final settingsRepo = ref.read(settingsRepositoryProvider);

    try {
      if (_loadSampleData) {
        // Muat 10 data contoh warung + 3 kategori + 1 pelanggan
        await SampleDataService.seedSampleData(
          productRepo: productRepo,
          customerRepo: customerRepo,
          settingsRepo: settingsRepo,
          storeName: storeName,
          storeAddress: address,
          storePhone: phone,
        );
      } else {
        // Simpan toko kosong
        await settingsRepo.saveReceiptSettings(
          ReceiptSettings(
            storeName: storeName,
            storeAddress: address,
            storePhone: phone,
            paperWidth: '58mm',
            showQr: true,
          ),
        );
        await settingsRepo.setSetting('is_onboarded', 'true');
      }

      if (mounted) {
        context.go('/pos');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSettingUp = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Terjadi kesalahan pengaturan: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Icon & Header Sambutan
                    Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.storefront_rounded,
                          size: 40,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Selamat Datang di Kasirku',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Aplikasi Kasir POS Offline-First untuk Toko Kelontong & UMKM.\n'
                      '100% berjalan mandiri tanpa internet, tanpa cloud, dan tanpa biaya langganan.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 28),

                    // 2. Formulir Identitas Toko
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Informasi Toko / Warung',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _storeNameController,
                              decoration: const InputDecoration(
                                labelText: 'Nama Toko *',
                                hintText: 'Cth: Toko Sembako Berkah',
                                prefixIcon: Icon(Icons.business_outlined),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Nama toko wajib diisi';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _storeAddressController,
                              decoration: const InputDecoration(
                                labelText: 'Alamat Toko (Opsional)',
                                hintText: 'Cth: Jl. Raya Mawar No. 8',
                                prefixIcon: Icon(Icons.location_on_outlined),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _storePhoneController,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'No. WhatsApp Toko (Opsional)',
                                hintText: 'Cth: 081234567890',
                                prefixIcon: Icon(Icons.phone_outlined),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 3. Pilihan Isi Data Contoh
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Data Awal Produk',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            RadioListTile<bool>(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Isi Data Contoh Warung (10 Produk Populer)',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                              ),
                              subtitle: const Text(
                                'Termasuk Indomie, Beras, Minyak, Kopi, Sabun, Telur, dan Kategori. '
                                'Bagus untuk langsung mencoba kasir.',
                                style: TextStyle(fontSize: 11.5),
                              ),
                              value: true,
                              groupValue: _loadSampleData,
                              onChanged: (val) {
                                setState(() => _loadSampleData = val ?? true);
                              },
                            ),
                            const Divider(height: 12),
                            RadioListTile<bool>(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Mulai Toko Kosong',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                              ),
                              subtitle: const Text(
                                'Tanpa data awal, Anda dapat menambahkan produk sendiri nanti.',
                                style: TextStyle(fontSize: 11.5),
                              ),
                              value: false,
                              groupValue: _loadSampleData,
                              onChanged: (val) {
                                setState(() => _loadSampleData = val ?? false);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // 4. Tombol Mulai Berjualan
                    FilledButton(
                      style: primaryActionButtonStyle,
                      onPressed: _isSettingUp ? null : _startApp,
                      child: _isSettingUp
                          ? const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Text('Menyiapkan Toko...'),
                              ],
                            )
                          : const Text('MULAI BERJUALAN SEKARANG'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
