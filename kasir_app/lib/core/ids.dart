import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Menghasilkan UUIDv7 string berbasis timestamp.
/// Sesuai aturan Kasirku: UUIDv7 dibuat di device dan terurut secara kronologis,
/// memudahkan pengurutan dan integritas primary key SQLite offline-first.
String generateId() => _uuid.v7();

/// Memvalidasi format string UUID.
bool isValidId(String id) => Uuid.isValidUUID(fromString: id);
