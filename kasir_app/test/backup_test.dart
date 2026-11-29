import 'dart:io';
import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/data/db/database.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:kasirku/features/backup/backup_screen.dart';
import 'package:kasirku/features/backup/backup_service.dart';

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late File mockDbFile;

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('kasirku_backup_test_');

    // Buat file database SQLite tiruan dengan header valid SQLite format 3
    mockDbFile = File('${tempDir.path}/kasirku.sqlite');
    final validHeader = List<int>.from(sqliteMagicHeader);
    // Tambah 100 bytes data dummy
    validHeader.addAll(List.generate(100, (i) => i));
    await mockDbFile.writeAsBytes(validHeader);
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Fase 7.1 - Backup & Restore Test Suite', () {
    test('1. Validasi Header SQLite mendeteksi integritas file database', () {
      final validBytes = List<int>.from(sqliteMagicHeader)..addAll([1, 2, 3]);
      expect(BackupService.isValidSqliteHeader(validBytes), isTrue);

      final invalidBytes = [0x00, 0x01, 0x02, 0x03];
      expect(BackupService.isValidSqliteHeader(invalidBytes), isFalse);

      final fakeHeader = List.filled(16, 0);
      expect(BackupService.isValidSqliteHeader(fakeHeader), isFalse);
    });

    test('2. BackupService membuat file ZIP cadangan dan memulihkannya dengan identik',
        () async {
      const service = BackupService();

      // 2.1 Buat Backup ZIP
      final zipFile = await service.createBackupZip(
        db: db,
        customDbPath: mockDbFile.path,
        customOutputDir: tempDir,
      );

      expect(zipFile.existsSync(), isTrue);
      expect(zipFile.path.endsWith('.zip'), isTrue);

      // Verifikasi isi ZIP
      final zipBytes = await zipFile.readAsBytes();
      final archive = ZipDecoder().decodeBytes(zipBytes);
      expect(archive.findFile('kasirku.sqlite'), isNotNull);
      expect(archive.findFile('metadata.json'), isNotNull);

      // 2.2 Pulihkan Backup ke lokasi target baru
      final restoredFile = File('${tempDir.path}/restored.sqlite');
      await service.restoreBackupZip(
        zipBytes: zipBytes,
        db: db,
        targetDbPath: restoredFile.path,
      );

      expect(restoredFile.existsSync(), isTrue);
      final originalBytes = await mockDbFile.readAsBytes();
      final restoredBytes = await restoredFile.readAsBytes();
      expect(restoredBytes, equals(originalBytes));
    });

    test('3. Restore menolak file ZIP yang korup atau tidak berisi SQLite valid',
        () async {
      const service = BackupService();

      // 3.1 ZIP tanpa kasirku.sqlite
      final badArchive = Archive()
        ..addFile(ArchiveFile('random.txt', 4, [1, 2, 3, 4]));
      final badZipBytes = ZipEncoder().encode(badArchive);

      expect(
        () => service.restoreBackupZip(
          zipBytes: badZipBytes,
          db: db,
          targetDbPath: '${tempDir.path}/out.sqlite',
        ),
        throwsA(isA<FormatException>()),
      );

      // 3.2 ZIP dengan kasirku.sqlite yang rusak (bukan header SQLite)
      final corruptArchive = Archive()
        ..addFile(ArchiveFile('kasirku.sqlite', 5, [0, 1, 2, 3, 4]));
      final corruptZipBytes = ZipEncoder().encode(corruptArchive);

      expect(
        () => service.restoreBackupZip(
          zipBytes: corruptZipBytes,
          db: db,
          targetDbPath: '${tempDir.path}/out.sqlite',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    testWidgets('4. BackupScreen menampilkan UI Cadangan, Status, dan Tombol Aksi',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final container = ProviderContainer(
        overrides: [
          dbProvider.overrideWithValue(db),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: BackupScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Backup & Restore'), findsOneWidget);
      expect(find.text('Cadangkan Data (Backup)'), findsOneWidget);
      expect(find.text('Pulihkan Data (Restore)'), findsOneWidget);
      expect(find.text('Buat Cadangan Baru (ZIP)'), findsOneWidget);
      expect(find.text('Pilih File ZIP & Pulihkan'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
