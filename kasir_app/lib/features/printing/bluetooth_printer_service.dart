import 'package:flutter/services.dart';

/// Model perangkat printer Bluetooth yang telah dipasangkan (paired).
class BluetoothPrinterDevice {
  final String name;
  final String address;

  const BluetoothPrinterDevice({
    required this.name,
    required this.address,
  });

  /// Alias address untuk kompatibilitas ke belakang
  String get url => address;

  factory BluetoothPrinterDevice.fromMap(Map<dynamic, dynamic> map) {
    return BluetoothPrinterDevice(
      name: (map['name'] as String?)?.trim() ?? 'Thermal Printer',
      address: (map['address'] as String?)?.trim() ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BluetoothPrinterDevice &&
          runtimeType == other.runtimeType &&
          address == other.address;

  @override
  int get hashCode => address.hashCode;
}

/// Service komunikasi langsung Bluetooth ESC/POS ke printer thermal.
/// Menggunakan protokol RFCOMM/SPP standar tanpa perantara Android Print Spooler (PDF).
class BluetoothPrinterService {
  static const MethodChannel _channel =
      MethodChannel('id.kasirku.kasir_app/bluetooth_printer');

  const BluetoothPrinterService();

  /// Memeriksa atau meminta izin Bluetooth Android (Android 12+ BLUETOOTH_CONNECT).
  Future<bool> requestPermission() async {
    try {
      final res = await _channel.invokeMethod<bool>('requestPermission');
      return res ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Memeriksa apakah adaptor Bluetooth HP aktif.
  Future<bool> isBluetoothEnabled() async {
    try {
      final res = await _channel.invokeMethod<bool>('isBluetoothEnabled');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Mengambil daftar perangkat printer Bluetooth yang sudah dipairing di pengaturan HP.
  Future<List<BluetoothPrinterDevice>> getBondedDevices() async {
    try {
      final List<dynamic>? raw =
          await _channel.invokeMethod<List<dynamic>>('getBondedDevices');
      if (raw == null) return [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => BluetoothPrinterDevice.fromMap(m))
          .where((d) => d.address.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Mengirim byte perintah ESC/POS langsung ke printer Bluetooth.
  Future<bool> printBytes({
    required String address,
    required List<int> bytes,
  }) async {
    try {
      final cleanAddress = address.replaceAll('bt://', '').trim();
      final success = await _channel.invokeMethod<bool>('printBytes', {
        'address': cleanAddress,
        'bytes': Uint8List.fromList(bytes),
      });
      return success ?? false;
    } catch (e) {
      rethrow;
    }
  }

  /// Menguji konektivitas ke printer Bluetooth tertentu.
  Future<bool> testConnection(String address) async {
    try {
      final cleanAddress = address.replaceAll('bt://', '').trim();
      final success = await _channel.invokeMethod<bool>('testConnection', {
        'address': cleanAddress,
      });
      return success ?? false;
    } catch (_) {
      return false;
    }
  }
}
