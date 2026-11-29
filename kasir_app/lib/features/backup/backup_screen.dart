import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/core/money.dart';
import 'package:kasirku/core/theme.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/backup/backup_service.dart';

/// Layar Cadangkan (Backup) & Pulihkan (Restore) Data Kasirku.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final BackupService _backupService = const BackupService();
  DateTime? _lastBackupDate;
  bool _isLoading = true;
  bool _isBackingUp = false;
  File? _lastCreatedBackupFile;

  @override
  void initState() {
    super.initState();
    _loadBackupStatus();
  }

  Future<void> _loadBackupStatus() async {
    final db = ref.read(dbProvider);
    final lastDate = await _backupService.getLastBackupDate(db);
    if (mounted) {
      setState(() {
        _lastBackupDate = lastDate;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleCreateBackup() async {
    setState(() => _isBackingUp = true);
    final db = ref.read(dbProvider);

    try {
      final zipFile = await _backupService.createBackupZip(db: db);
      setState(() {
        _lastCreatedBackupFile = zipFile;
        _lastBackupDate = DateTime.now();
        _isBackingUp = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Cadangan berhasil dibuat: ${zipFile.path.split('/').last}',
            ),
            backgroundColor: Colors.green,
            action: SnackBarAction(
              label: 'BAGIKAN',
              textColor: Colors.white,
              onPressed: () => _backupService.shareBackup(zipFile),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isBackingUp = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membuat cadangan: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _handleRestore() async {
    final pathController = TextEditingController();

    final targetPath = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange),
            SizedBox(width: 8),
            Text('Pulihkan Database?'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'PERINGATAN:\n'
              'Memulihkan data akan MENIMPA seluruh database aktif dengan data dari file cadangan ZIP.\n\n'
              'Masukkan path file ZIP cadangan pada perangkat:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pathController,
              decoration: const InputDecoration(
                labelText: 'Path File ZIP Cadangan',
                hintText: '/storage/emulated/0/.../backup.zip',
                prefixIcon: Icon(Icons.folder_zip_outlined),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.orange.shade800),
            onPressed: () => Navigator.pop(ctx, pathController.text.trim()),
            child: const Text('Pulihkan Data'),
          ),
        ],
      ),
    );

    if (targetPath != null && targetPath.isNotEmpty && mounted) {
      final file = File(targetPath);
      if (!file.existsSync()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File cadangan tidak ditemukan di path tersebut.')),
        );
        return;
      }

      try {
        final zipBytes = await file.readAsBytes();
        final db = ref.read(dbProvider);
        await _backupService.restoreBackupZip(zipBytes: zipBytes, db: db);

        if (mounted) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Pemulihan Selesai!'),
              content: const Text(
                'Data database berhasil dipulihkan dari arsip cadangan. '
                'Katalog produk, riwayat transaksi, dan laporan telah diperbarui.',
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal memulihkan: $e'),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final hasNeverBackedUp = _lastBackupDate == null;
    final isOldBackup = _lastBackupDate != null &&
        DateTime.now().difference(_lastBackupDate!).inDays >= 3;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Backup & Restore'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Status Cadangan Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: hasNeverBackedUp || isOldBackup
                  ? (isDark ? const Color(0x2EFF9500) : const Color(0xFFFFF3E0))
                  : (isDark ? const Color(0x2E34C759) : const Color(0xFFE8F5E9)),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: hasNeverBackedUp || isOldBackup
                    ? (isDark ? AppColors.warning : const Color(0xFFFFCC80))
                    : (isDark ? AppColors.success : const Color(0xFFA5D6A7)),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  hasNeverBackedUp || isOldBackup
                      ? Icons.warning_amber_rounded
                      : Icons.verified_user_outlined,
                  size: 32,
                  color: hasNeverBackedUp || isOldBackup
                      ? (isDark ? AppColors.warning : const Color(0xFFB25000))
                      : (isDark ? AppColors.success : const Color(0xFF1B5E20)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasNeverBackedUp
                            ? 'Belum Pernah Dicadangkan'
                            : 'Cadangan Terakhir:',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: hasNeverBackedUp || isOldBackup
                              ? (isDark ? AppColors.warning : const Color(0xFFB25000))
                              : (isDark ? AppColors.success : const Color(0xFF1B5E20)),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasNeverBackedUp
                            ? 'Sangat disarankan membuat cadangan agar data penjualan dan stok Anda aman.'
                            : '${formatTanggal(_lastBackupDate!)} ${_lastBackupDate!.hour.toString().padLeft(2, '0')}:${_lastBackupDate!.minute.toString().padLeft(2, '0')}',
                        style: TextStyle(
                          fontSize: 12,
                          color: hasNeverBackedUp || isOldBackup
                              ? (isDark ? AppColors.warning.withValues(alpha: 0.9) : const Color(0xFFB25000))
                              : (isDark ? AppColors.success.withValues(alpha: 0.9) : const Color(0xFF1B5E20)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 2. Card Cadangkan Data (Backup)
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.backup_outlined, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Cadangkan Data (Backup)',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Menyimpan seluruh katalog produk, mutasi stok, transaksi penjualan, '
                    'data pelanggan, sisa kasbon, dan catatan pengeluaran ke dalam 1 file ZIP mandiri. '
                    'Dapat disimpan di memori HP, flashdisk OTG, atau dibagikan ke Google Drive / WhatsApp.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: _isBackingUp
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.archive_outlined),
                    label: Text(
                      _isBackingUp
                          ? 'Mengompresi data...'
                          : 'Buat Cadangan Baru (ZIP)',
                    ),
                    onPressed: _isBackingUp ? null : _handleCreateBackup,
                  ),
                  if (_lastCreatedBackupFile != null) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Bagikan File Cadangan Terakhir'),
                      onPressed: () =>
                          _backupService.shareBackup(_lastCreatedBackupFile!),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 3. Card Pulihkan Data (Restore)
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.settings_backup_restore, color: Colors.orange.shade800),
                      const SizedBox(width: 8),
                      Text(
                        'Pulihkan Data (Restore)',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Mengembalikan database dari file ZIP cadangan sebelumnya. '
                    'Fitur ini berguna saat berpindah ke HP baru atau memulihkan data setelah reset perangkat.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? AppColors.warning : Colors.orange.shade900,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.restore_page_outlined),
                    label: const Text('Pilih File ZIP & Pulihkan'),
                    onPressed: _handleRestore,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 4. Info Kemandirian Data
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.lock_clock_outlined, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Kasirku 100% Offline-First. Seluruh data tersimpan lokal pada memori internal HP Anda tanpa ketergantungan server/cloud.',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
