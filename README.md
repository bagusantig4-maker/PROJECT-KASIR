# Kasirku (id.kasirku.app)

**Aplikasi POS & Kasir Warung / UMKM 100% Offline-First Berbasis Flutter & SQLite.**

Kasirku adalah sistem Point of Sale (POS) modern, cepat, dan mandiri yang dirancang khusus untuk toko kelontong, warung sembako, kafe, dan UMKM di Indonesia. Berjalan sepenuhnya di perangkat tanpa ketergantungan server/cloud, tanpa login, dan tanpa biaya bulanan.

---

## 🌟 Fitur Utama

- **100% Offline-First:** Database SQLite lokal via Drift, transaksi instan tanpa koneksi internet.
- **Katalog Produk & Multi-Varian:**
  - Satuan desimal seperseribu (`pcs`, `kg`, `liter`, `meter`, `porsi`).
  - Multi-varian produk dan tingkatan harga grosir (wholesale tiers).
  - Peringatan stok menipis dan riwayat mutasi stok (FIFO audit trail).
- **Kasir Cepat & Fleksibel (POS):**
  - Antarmuka responsif untuk HP (layar tunggal + bottom sheet keranjang) dan Tablet (layar ganda side-by-side).
  - Scan barcode kamera (`mobile_scanner`) dan dukungan scanner fisik USB/Bluetooth (keyboard wedge mode).
  - Generator & cetak label barcode (thermal 50x30mm, roll 58mm, dan kertas stiker A4).
  - Split payment (kombinasi Tunai + QRIS / Transfer / Kasbon).
  - Simpan Sementara (Hold/Draft Orders) untuk antrean pelanggan bergantian.
- **Pencatatan Kasbon / Piutang:**
  - Tracking hutang pelanggan per nota.
  - Pembayaran cicilan kasbon bertahap dengan pelunasan otomatis FIFO.
- **Riwayat & Void Transaksi:**
  - Detail transaksi lengkap dan cetak ulang nota.
  - Void transaksi dengan pembatalan stok otomatis dan atomik.
- **Pencetakan Struk Termal & Berbagi:**
  - Printer Bluetooth & USB ESC/POS (58mm 32-kolom & 80mm 48-kolom).
  - Struk termal kontinu berbasis PDF via `Printing`.
  - Bagikan struk instan via WhatsApp / Media Sosial (`share_plus`).
- **Pengeluaran & Laporan Keuangan:**
  - Pencatatan biaya operasional toko (listrik, sewa, gaji, perlengkapan).
  - Laporan Penjualan Kotor, Diskon, Penjualan Bersih, HPP Snapshot, Laba Kotor, dan Laba Bersih.
  - Grafik tren penjualan harian/per jam dengan `fl_chart`.
  - Analisis produk terlaris, kontribusi kategori, dan metode pembayaran.
  - Laporan sisa kasbon & valuasi nilai aset stok.
- **Backup & Restore 1-File ZIP & Impor CSV:**
  - Backup terkompresi 1 file ZIP (SQLite database + foto produk) dengan verifikasi header SQLite.
  - Restore aman dengan deteksi file rusak & dialog konfirmasi penimpaan.
  - Ekspor & impor katalog produk massal via file CSV.
- **Setup Onboarding Wizard:**
  - Panduan awal nama toko dan opsi muat 10 produk warung populer Indonesia.
- **Aksesibilitas & Kerapian (WCAG AA):**
  - Target sentuh standar >=48dp, kontras warna tinggi, dan bebas layout overflow pada text scaling 1.3x.

---

## 🏗️ Arsitektur & Teknologi

- **Framework:** Flutter 3.50+ / Dart 3.14+
- **State Management:** Riverpod (`flutter_riverpod: ^2.6.1`)
- **Database:** SQLite via Drift (`drift: ^2.31.0`, `sqlite3_flutter_libs: ^0.5.41`)
- **Routing:** GoRouter (`go_router: ^17.2.0`)
- **Grafik:** FL Chart (`fl_chart: ^1.1.1`)
- **Pencetakan:** Printing (`printing: ^5.14.2`, `pdf: ^3.11.3`)
- **Barcode:** Mobile Scanner (`mobile_scanner: ^7.5.0`)
- **Format Keuangan:** Rupiah presisi bilangan bulat `int` (anti pembulatan desimal floating point).
- **Format Kuantitas:** Satuan integer seperseribu (`1000` = 1 unit, `1500` = 1.5 kg).
- **ID Transaksi & Entitas:** UUIDv7 berbasis waktu kronologis.

---

## 🚀 Cara Menjalankan & Membangun

### Persiapan
Pastikan Flutter SDK telah terpasang:
```bash
cd kasir_app
flutter pub get
```

### Menjalankan Unit & Widget Test
Proyek dilengkapi dengan 120+ unit, widget, dan stress tests yang mencakup 100% modul inti:
```bash
flutter test
```

### Static Analysis
```bash
flutter analyze
```

### Membangun Release APK
```bash
flutter build apk --release --split-per-abi
```
Output APK akan berada pada direktori:
`build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`

---

## 📄 Lisensi

Proyek ini dilisensikan di bawah lisensi terbuka **GNU Affero General Public License v3.0 (AGPL-3.0)**. Lihat berkas [LICENSE](LICENSE) untuk informasi lebih lanjut.
