import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/motion/motion.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';

/// Layar "Lainnya" bergaya Apple iOS Grouped Table View dengan ikon squircle berwarna.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = l10n?.navMore ?? 'Lainnya';
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          // Grup 1: Master Data & Katalog
          _buildSectionHeader('Master Data & Katalog'),
          const SizedBox(height: 6),
          _buildGroupedCard(
            context,
            isDark: isDark,
            items: [
              _MoreMenuItem(
                icon: Icons.inventory_2_rounded,
                iconColor: Colors.blue,
                title: 'Katalog Produk',
                subtitle: 'Kelola inventaris, barcode, harga jual, dan stok barang',
                onTap: () {
                  MotionTokens.lightImpact();
                  context.go('/products');
                },
              ),
              _MoreMenuItem(
                icon: Icons.category_rounded,
                iconColor: Colors.amber.shade800,
                title: 'Kelola Kategori',
                subtitle: 'Kelompokkan produk (makanan, minuman, pulsa, dll)',
                onTap: () {
                  MotionTokens.lightImpact();
                  context.go('/more/categories');
                },
              ),
              _MoreMenuItem(
                icon: Icons.local_offer_rounded,
                iconColor: Colors.pinkAccent,
                title: 'Kelola Diskon & Promo',
                subtitle: 'Atur template diskon persen atau nominal untuk kasir',
                onTap: () {
                  MotionTokens.lightImpact();
                  context.go('/more/discounts');
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Grup 2: Perangkat & Hardware
          _buildSectionHeader('Perangkat & Hardware'),
          const SizedBox(height: 6),
          _buildGroupedCard(
            context,
            isDark: isDark,
            items: [
              _MoreMenuItem(
                icon: Icons.print_rounded,
                iconColor: Colors.cyan.shade700,
                title: 'Kelola Printer Thermal',
                subtitle: 'Scan Bluetooth & USB, ukuran 58/80mm, feed, auto-print, & uji cetak',
                onTap: () {
                  MotionTokens.lightImpact();
                  context.go('/more/printer');
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Grup 3: Toko & Operasional
          _buildSectionHeader('Toko & Operasional'),
          const SizedBox(height: 6),
          _buildGroupedCard(
            context,
            isDark: isDark,
            items: [
              _MoreMenuItem(
                icon: Icons.receipt_long_rounded,
                iconColor: Colors.indigo,
                title: 'Pengaturan Toko & Struk',
                subtitle: 'Nama toko, alamat, footer struk, kontak, dan info bank/QRIS',
                onTap: () {
                  MotionTokens.lightImpact();
                  context.go('/more/settings');
                },
              ),
              _MoreMenuItem(
                icon: Icons.people_alt_rounded,
                iconColor: Colors.deepPurple,
                title: 'Pelanggan & Kasbon',
                subtitle: 'Kelola data pelanggan dan riwayat piutang kasbon',
                onTap: () {
                  MotionTokens.lightImpact();
                  context.go('/more/customers');
                },
              ),
              _MoreMenuItem(
                icon: Icons.money_off_csred_rounded,
                iconColor: Colors.redAccent,
                title: 'Pengeluaran Toko',
                subtitle: 'Catat biaya operasional (listrik, sewa, belanja barang)',
                onTap: () {
                  MotionTokens.lightImpact();
                  context.go('/more/expenses');
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Grup 4: Data & Sistem
          _buildSectionHeader('Data & Sistem'),
          const SizedBox(height: 6),
          _buildGroupedCard(
            context,
            isDark: isDark,
            items: [
              _MoreMenuItem(
                icon: Icons.backup_rounded,
                iconColor: Colors.teal,
                title: 'Backup & Restore',
                subtitle: 'Cadangkan data ke file ZIP dan pulihkan database',
                onTap: () {
                  MotionTokens.lightImpact();
                  context.go('/more/backup');
                },
              ),
              _MoreMenuItem(
                icon: Icons.auto_awesome_rounded,
                iconColor: Colors.deepOrange,
                title: 'Wizard Setup & Data Contoh',
                subtitle: 'Isi data contoh warung atau mulai ulang panduan toko',
                onTap: () {
                  MotionTokens.lightImpact();
                  context.push('/onboarding');
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Grup 3: Informasi Aplikasi
          _buildSectionHeader('Informasi'),
          const SizedBox(height: 6),
          _buildGroupedCard(
            context,
            isDark: isDark,
            items: [
              _MoreMenuItem(
                icon: Icons.info_outline_rounded,
                iconColor: Colors.grey.shade700,
                title: 'Tentang Kasirku',
                subtitle: 'Aplikasi Kasir POS Offline-First (Lisensi AGPL-3.0)',
                onTap: () {
                  MotionTokens.lightImpact();
                  showAboutDialog(
                    context: context,
                    applicationName: 'Kasirku',
                    applicationVersion: 'v0.1.0 (MVP)',
                    applicationLegalese: 'Open-Source under AGPL-3.0 License\n100% Offline-First POS',
                    children: const [
                      SizedBox(height: 12),
                      Text('Didesain khusus untuk toko kelontong, warung, dan UMKM di Indonesia.'),
                    ],
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 2),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Colors.grey,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildGroupedCard(
    BuildContext context, {
    required bool isDark,
    required List<_MoreMenuItem> items,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: AppRadii.borderLg,
        boxShadow: isDark ? AppShadows.darkCard : AppShadows.card,
      ),
      child: Material(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.borderLg,
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorderHairline,
            width: 1,
          ),
        ),
        child: Column(
          children: [
            for (int i = 0; i < items.length; i++) ...[
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: items[i].iconColor,
                    borderRadius: AppRadii.borderSm,
                  ),
                  child: Icon(
                    items[i].icon,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                title: Text(
                  items[i].title,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                subtitle: Text(
                  items[i].subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.grey,
                  size: 22,
                ),
                onTap: items[i].onTap,
              ),
              if (i < items.length - 1)
                Divider(
                  height: 1,
                  indent: 68,
                  color: isDark ? AppColors.darkBorderHairline : AppColors.lightBorderHairline,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MoreMenuItem {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MoreMenuItem({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}
