import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Magic header bytes SQLite format 3 ("SQLite format 3\000")
const List<int> sqliteMagicHeader = [
  0x53, 0x51, 0x4C, 0x69, 0x74, 0x65, 0x20, 0x66,
  0x6F, 0x72, 0x6D, 0x61, 0x74, 0x20, 0x33, 0x00,
];

/// Layanan Backup & Restore Database SQLite dan Foto Produk Kasirku (Offline-First).
class BackupService {
  const BackupService();

  /// Memverifikasi apakah bytes merupakan file SQLite valid berdasarkan 16 bytes pertama.
  static bool isValidSqliteHeader(List<int> bytes) {
    if (bytes.length < 16) return false;
    for (int i = 0; i < 16; i++) {
      if (bytes[i] != sqliteMagicHeader[i]) return false;
    }
    return true;
  }

  /// Menemukan path file database SQLite 'kasirku.sqlite' pada perangkat.
  Future<File?> findDatabaseFile([String? customPath]) async {
    if (customPath != null) {
      final f = File(customPath);
      if (f.existsSync()) return f;
    }

    try {
      final docDir = await getApplicationDocumentsDirectory();
      final docDb = File('${docDir.path}/kasirku.sqlite');
      if (docDb.existsSync()) return docDb;

      final suppDir = await getApplicationSupportDirectory();
      final suppDb = File('${suppDir.path}/kasirku.sqlite');
      if (suppDb.existsSync()) return suppDb;

      // Fallback: periksa ekstensi .db
      final altDb = File('${docDir.path}/kasirku.db');
      if (altDb.existsSync()) return altDb;
    } catch (_) {}

    return null;
  }

  /// Membuat 1 file ZIP mandiri berisi `kasirku.sqlite`, `metadata.json`, dan foto produk.
  Future<File> createBackupZip({
    required AppDatabase db,
    String? customDbPath,
    Directory? customOutputDir,
  }) async {
    final dbFile = await findDatabaseFile(customDbPath);
    if (dbFile == null || !dbFile.existsSync()) {
      throw const FileSystemException(
        'Database Kasirku tidak ditemukan pada penyimpanan perangkat.',
      );
    }

    // Flush & Checkpoint SQLite Write-Ahead Log (WAL) ke file utama
    try {
      await db.customStatement('PRAGMA wal_checkpoint(TRUNCATE);');
    } catch (_) {}

    final dbBytes = await dbFile.readAsBytes();
    if (!isValidSqliteHeader(dbBytes)) {
      throw const FormatException(
        'Integritas database tidak valid (bukan header SQLite).',
      );
    }

    final archive = Archive();

    // 1. Tambahkan file database utama
    archive.addFile(
      ArchiveFile(
        'kasirku.sqlite',
        dbBytes.length,
        dbBytes,
      ),
    );

    // 2. Tambahkan metadata backup
    final now = DateTime.now();
    final metadata = {
      'app': 'Kasirku',
      'version': '1.0.0',
      'schema_version': 1,
      'created_at': now.toIso8601String(),
    };
    final metaBytes = utf8.encode(jsonEncode(metadata));
    archive.addFile(
      ArchiveFile('metadata.json', metaBytes.length, metaBytes),
    );

    // 3. Tambahkan folder foto produk jika ada
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final photosDir = Directory('${docDir.path}/photos');
      if (photosDir.existsSync()) {
        for (final entity in photosDir.listSync(recursive: true)) {
          if (entity is File) {
            final relPath = entity.path.substring(photosDir.path.length + 1);
            final pBytes = await entity.readAsBytes();
            archive.addFile(
              ArchiveFile('photos/$relPath', pBytes.length, pBytes),
            );
          }
        }
      }
    } catch (_) {}

    // 4. Kompresi ZIP menggunakan ZipEncoder
    final encoder = ZipEncoder();
    final zipData = encoder.encode(archive);

    // Simpan ke direktori cache / backups
    Directory backupDir;
    if (customOutputDir != null) {
      backupDir = customOutputDir;
    } else {
      final tempDir = await getTemporaryDirectory();
      backupDir = Directory('${tempDir.path}/backups');
    }
    if (!backupDir.existsSync()) {
      backupDir.createSync(recursive: true);
    }

    final timestampStr =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final zipFile = File('${backupDir.path}/backup_kasirku_$timestampStr.zip');
    await zipFile.writeAsBytes(zipData);

    // Update waktu backup terakhir di tabel settings
    try {
      await db.into(db.settings).insertOnConflictUpdate(
            SettingsCompanion.insert(
              key: 'last_backup_date',
              value: now.toIso8601String(),
            ),
          );
    } catch (_) {}

    return zipFile;
  }

  /// Memulihkan database dari byte array file ZIP cadangan.
  Future<void> restoreBackupZip({
    required List<int> zipBytes,
    required AppDatabase db,
    String? targetDbPath,
  }) async {
    final decoder = ZipDecoder();
    final archive = decoder.decodeBytes(zipBytes);

    ArchiveFile? sqliteFile;
    for (final file in archive.files) {
      if (file.name == 'kasirku.sqlite' || file.name.endsWith('/kasirku.sqlite')) {
        sqliteFile = file;
        break;
      }
    }

    if (sqliteFile == null) {
      throw const FormatException(
        'File cadangan tidak valid: tidak ditemukan file database "kasirku.sqlite" di dalam arsip ZIP.',
      );
    }

    final rawDbBytes = sqliteFile.content as List<int>;
    if (!isValidSqliteHeader(rawDbBytes)) {
      throw const FormatException(
        'Integritas cadangan rusak: header bukan database SQLite Kasirku yang sah.',
      );
    }

    // Tentukan lokasi target database
    File destination;
    if (targetDbPath != null) {
      destination = File(targetDbPath);
    } else {
      final existing = await findDatabaseFile();
      if (existing != null) {
        destination = existing;
      } else {
        final docDir = await getApplicationDocumentsDirectory();
        destination = File('${docDir.path}/kasirku.sqlite');
      }
    }

    // Tulis ulang file database dengan data dari cadangan
    await destination.writeAsBytes(rawDbBytes, flush: true);

    // Hapus file WAL & SHM lama agar tidak terjadi konflik transaksi SQLite
    try {
      final walFile = File('${destination.path}-wal');
      if (walFile.existsSync()) walFile.deleteSync();
      final shmFile = File('${destination.path}-shm');
      if (shmFile.existsSync()) shmFile.deleteSync();
    } catch (_) {}

    // Pulihkan foto produk jika ada
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final photosDir = Directory('${docDir.path}/photos');
      if (!photosDir.existsSync()) {
        photosDir.createSync(recursive: true);
      }

      for (final file in archive.files) {
        if (file.name.startsWith('photos/') && !file.isDirectory) {
          final relName = file.name.substring('photos/'.length);
          if (relName.isNotEmpty) {
            final targetPhoto = File('${photosDir.path}/$relName');
            targetPhoto.parent.createSync(recursive: true);
            await targetPhoto.writeAsBytes(file.content as List<int>, flush: true);
          }
        }
      }
    } catch (_) {}
  }

  /// Membuka share sheet Android bawaan untuk berbagi file ZIP backup
  /// (Dukungan ke Google Drive, WhatsApp, Telegram, Gmail, Bluetooth, Simpan ke File).
  Future<void> shareBackup(File backupFile) async {
    await Share.shareXFiles(
      [XFile(backupFile.path)],
      text: 'Backup Database Kasirku (${backupFile.path.split('/').last})',
      subject: 'Backup Database Kasirku',
    );
  }

  /// Mengambil tanggal backup terakhir yang tersimpan di database.
  Future<DateTime?> getLastBackupDate(AppDatabase db) async {
    try {
      final row = await (db.select(db.settings)
            ..where((t) => t.key.equals('last_backup_date')))
          .getSingleOrNull();
      if (row != null && row.value.isNotEmpty) {
        return DateTime.tryParse(row.value);
      }
    } catch (_) {}
    return null;
  }
}
