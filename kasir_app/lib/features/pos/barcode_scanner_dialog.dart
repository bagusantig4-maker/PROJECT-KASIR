import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/data/repositories/providers.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Hasil dari pemindaian barcode.
sealed class BarcodeScanResult {
  const BarcodeScanResult();
}

/// Barcode ditemukan dan terikat pada produk & varian di database.
class BarcodeProductFound extends BarcodeScanResult {
  final ProductWithDetails product;
  final ProductVariantWithStock variant;

  const BarcodeProductFound({
    required this.product,
    required this.variant,
  });
}

/// Barcode belum terdaftar pada produk manapun.
class BarcodeNotFound extends BarcodeScanResult {
  final String barcode;

  const BarcodeNotFound({required this.barcode});
}

/// Dialog Pemindai Barcode (Kamera & Input Manual)
class BarcodeScannerDialog extends ConsumerStatefulWidget {
  const BarcodeScannerDialog({super.key});

  /// Helper untuk membuka dialog scanner dan mengembalikan [BarcodeScanResult].
  static Future<BarcodeScanResult?> show(BuildContext context) {
    return showDialog<BarcodeScanResult>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => const BarcodeScannerDialog(),
    );
  }

  @override
  ConsumerState<BarcodeScannerDialog> createState() =>
      _BarcodeScannerDialogState();
}

class _BarcodeScannerDialogState extends ConsumerState<BarcodeScannerDialog> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  final TextEditingController _manualInputController = TextEditingController();
  bool _isProcessing = false;
  bool _isTorchOn = false;

  @override
  void dispose() {
    _controller.dispose();
    _manualInputController.dispose();
    super.dispose();
  }

  Future<void> _processBarcode(String barcode) async {
    final cleaned = barcode.trim();
    if (cleaned.isEmpty || _isProcessing) return;

    setState(() => _isProcessing = true);

    final repo = ref.read(productRepositoryProvider);
    final product = await repo.getProductByBarcode(cleaned);

    if (!mounted) return;

    if (product != null) {
      // Cari varian yang cocok dengan barcode, atau varian pertama
      final matchedVariant = product.variants.firstWhere(
        (v) =>
            v.barcode?.toLowerCase() == cleaned.toLowerCase() ||
            v.sku?.toLowerCase() == cleaned.toLowerCase(),
        orElse: () => product.variants.first,
      );

      Navigator.of(context).pop(
        BarcodeProductFound(product: product, variant: matchedVariant),
      );
    } else {
      // Barcode tidak ditemukan
      final registerNew = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Barcode Belum Terdaftar'),
          content: Text(
            'Kode "$cleaned" tidak ditemukan di katalog produk.\n\n'
            'Apakah Anda ingin mendaftarkan produk baru dengan kode ini?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.add),
              onPressed: () => Navigator.of(ctx).pop(true),
              label: const Text('Daftarkan Produk'),
            ),
          ],
        ),
      );

      if (!mounted) return;

      if (registerNew == true) {
        Navigator.of(context).pop(BarcodeNotFound(barcode: cleaned));
      } else {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing) return;
    final barcode = capture.barcodes.firstOrNull?.rawValue;
    if (barcode != null && barcode.isNotEmpty) {
      _processBarcode(barcode);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog.fullscreen(
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black.withValues(alpha: 0.8),
          foregroundColor: Colors.white,
          title: const Text('Pindai Barcode'),
          actions: [
            IconButton(
              icon: Icon(_isTorchOn ? Icons.flash_on : Icons.flash_off),
              tooltip: 'Lampu Flash',
              onPressed: () async {
                await _controller.toggleTorch();
                setState(() => _isTorchOn = !_isTorchOn);
              },
            ),
            IconButton(
              icon: const Icon(Icons.flip_camera_android),
              tooltip: 'Ganti Kamera',
              onPressed: () => _controller.switchCamera(),
            ),
          ],
        ),
        body: Stack(
          children: [
            // 1. Mobile Scanner Viewfinder
            MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (context, error) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.videocam_off_outlined,
                          size: 64,
                          color: Colors.white70,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Kamera Tidak Tersedia',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pastikan izin kamera telah diberikan, atau gunakan input manual di bawah.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            // 2. Overlay Scanning Reticle
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    width: 280,
                    height: 160,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: theme.colorScheme.primary,
                        width: 2.5,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: theme.colorScheme.primary.withValues(alpha: 0.25),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.qr_code,
                          size: 40,
                          color: theme.colorScheme.primary.withValues(alpha: 0.7),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Arahkan ke barcode produk',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Indikator Loading saat mencari ke database
            if (_isProcessing)
              Positioned.fill(
                child: Container(
                  color: Colors.black54,
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: Colors.white),
                        SizedBox(height: 12),
                        Text(
                          'Mencari produk...',
                          style: TextStyle(color: Colors.white, fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // 3. Bottom Panel Input Manual
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _manualInputController,
                              keyboardType: TextInputType.text,
                              decoration: const InputDecoration(
                                labelText: 'Ketik Kode Barcode Manual',
                                hintText: 'Contoh: 8991234567890',
                                prefixIcon: Icon(Icons.keyboard_outlined),
                                isDense: true,
                              ),
                              onSubmitted: (val) => _processBarcode(val),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            icon: const Icon(Icons.search),
                            label: const Text('Cari'),
                            onPressed: () => _processBarcode(
                              _manualInputController.text,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
