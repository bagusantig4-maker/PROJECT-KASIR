package id.kasirku.kasir_app

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothSocket
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.OutputStream
import java.util.UUID

class MainActivity : FlutterActivity() {
    private val CHANNEL = "id.kasirku.kasir_app/bluetooth_printer"
    // Standar Serial Port Profile (SPP) UUID untuk seluruh printer thermal Bluetooth ESC/POS
    private val SPP_UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")

    private fun hasBluetoothPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            checkSelfPermission(android.Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun requestBluetoothPermissions() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            requestPermissions(
                arrayOf(
                    android.Manifest.permission.BLUETOOTH_CONNECT,
                    android.Manifest.permission.BLUETOOTH_SCAN
                ),
                1001
            )
        }
    }

    private fun createConnectedSocket(device: BluetoothDevice): BluetoothSocket {
        // Metode 1: Standar SPP UUID
        try {
            val socket = device.createRfcommSocketToServiceRecord(SPP_UUID)
            socket.connect()
            return socket
        } catch (_: Exception) {}

        // Metode 2: Fallback RFCOMM channel 1 via Refleksi (Standar Universal Printer Thermal ESC/POS murah/China)
        try {
            val method = device.javaClass.getMethod("createRfcommSocket", Int::class.javaPrimitiveType)
            val socket = method.invoke(device, 1) as BluetoothSocket
            socket.connect()
            return socket
        } catch (_: Exception) {}

        // Metode 3: Insecure RFCOMM SPP fallback
        try {
            val socket = device.createInsecureRfcommSocketToServiceRecord(SPP_UUID)
            socket.connect()
            return socket
        } catch (e: Exception) {
            throw e
        }
    }

    @SuppressLint("MissingPermission")
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> {
                    if (!hasBluetoothPermission()) {
                        requestBluetoothPermissions()
                        result.success(false)
                    } else {
                        result.success(true)
                    }
                }

                "isBluetoothEnabled" -> {
                    val adapter = BluetoothAdapter.getDefaultAdapter()
                    result.success(adapter != null && adapter.isEnabled)
                }

                "getBondedDevices" -> {
                    try {
                        if (!hasBluetoothPermission()) {
                            requestBluetoothPermissions()
                            result.success(emptyList<Map<String, String>>())
                            return@setMethodCallHandler
                        }

                        val adapter = BluetoothAdapter.getDefaultAdapter()
                        if (adapter == null) {
                            result.success(emptyList<Map<String, String>>())
                            return@setMethodCallHandler
                        }

                        val devices = adapter.bondedDevices ?: emptySet<BluetoothDevice>()
                        val list = devices.map { device ->
                            mapOf(
                                "name" to (device.name ?: "Thermal Printer"),
                                "address" to device.address
                            )
                        }
                        result.success(list)
                    } catch (e: Exception) {
                        result.error("BT_ERROR", e.message, null)
                    }
                }

                "printBytes" -> {
                    val address = call.argument<String>("address")
                    val bytes = call.argument<ByteArray>("bytes")

                    if (address == null || bytes == null) {
                        result.error("INVALID_ARGS", "Address atau bytes tidak boleh kosong", null)
                        return@setMethodCallHandler
                    }

                    if (!hasBluetoothPermission()) {
                        requestBluetoothPermissions()
                        result.error("PERMISSION_DENIED", "Izin Bluetooth belum diberikan di Android", null)
                        return@setMethodCallHandler
                    }

                    Thread {
                        var socket: BluetoothSocket? = null
                        try {
                            val adapter = BluetoothAdapter.getDefaultAdapter()
                            if (adapter == null) {
                                runOnUiThread { result.error("NO_ADAPTER", "Bluetooth tidak didukung pada HP ini", null) }
                                return@Thread
                            }

                            if (!adapter.isEnabled) {
                                runOnUiThread { result.error("BT_DISABLED", "Bluetooth HP sedang nonaktif. Silakan aktifkan Bluetooth.", null) }
                                return@Thread
                            }

                            val device = adapter.getRemoteDevice(address)
                            if (device == null) {
                                runOnUiThread { result.error("NOT_FOUND", "Printer ($address) tidak ditemukan di daftar Bluetooth", null) }
                                return@Thread
                            }

                            // Batalkan discovery agar koneksi socket stabil dan cepat
                            try { adapter.cancelDiscovery() } catch (_: Exception) {}

                            // Hubungkan dengan multi-fallback (SPP -> RFCOMM Port 1 -> Insecure SPP)
                            socket = createConnectedSocket(device)

                            val outputStream: OutputStream = socket.outputStream
                            outputStream.write(bytes)
                            outputStream.flush()

                            // Jeda 300ms memastikan printer selesai membaca seluruh buffer sebelum socket ditutup
                            Thread.sleep(300)

                            try { socket.close() } catch (_: Exception) {}
                            runOnUiThread { result.success(true) }
                        } catch (e: Exception) {
                            try { socket?.close() } catch (_: Exception) {}
                            runOnUiThread {
                                result.error("PRINT_FAILED", "Gagal cetak ke printer ($address): ${e.localizedMessage ?: "Koneksi terputus"}. Pastikan printer menyala & dekat.", null)
                            }
                        }
                    }.start()
                }

                "testConnection" -> {
                    val address = call.argument<String>("address")
                    if (address == null) {
                        result.error("INVALID_ARGS", "Address tidak boleh kosong", null)
                        return@setMethodCallHandler
                    }

                    if (!hasBluetoothPermission()) {
                        requestBluetoothPermissions()
                        result.success(false)
                        return@setMethodCallHandler
                    }

                    Thread {
                        var socket: BluetoothSocket? = null
                        try {
                            val adapter = BluetoothAdapter.getDefaultAdapter()
                            if (adapter == null || !adapter.isEnabled) {
                                runOnUiThread { result.success(false) }
                                return@Thread
                            }

                            val device = adapter.getRemoteDevice(address)
                            if (device == null) {
                                runOnUiThread { result.success(false) }
                                return@Thread
                            }
                            try { adapter.cancelDiscovery() } catch (_: Exception) {}

                            socket = createConnectedSocket(device)
                            try { socket.close() } catch (_: Exception) {}
                            runOnUiThread { result.success(true) }
                        } catch (_: Exception) {
                            try { socket?.close() } catch (_: Exception) {}
                            runOnUiThread { result.success(false) }
                        }
                    }.start()
                }

                else -> result.notImplemented()
            }
        }
    }
}
