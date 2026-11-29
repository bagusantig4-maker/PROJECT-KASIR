# Task — Kasirku (POS Offline-First)

Dokumen pelacakan tugas pembangunan aplikasi Kasirku berdasarkan arsitektur dan spesifikasi di [plan.md](plan.md).
Pola eksekusi: **Orkestrasi bertahap & paralel via Sub-Agents** dengan peran Orkestrator & Reviewer.

Legenda: `[ ]` belum · `[x]` selesai · `[>]` sedang dikerjakan

---

## Prinsip & Standar Teknis (Global Constraints)
1. **Uang:** Selalu integer rupiah (`int`), tanpa pecahan desimal.
2. **Kuantitas:** Integer seperseribu (`1000` = 1 pcs, `1500` = 1.5 kg).
3. **ID:** UUIDv7 string di semua entitas.
4. **Audit Trail:** Semua tabel memiliki `created_at`, `updated_at`, `deleted_at` (soft delete).
5. **Stok:** Berbasis mutasi `SUM(stock_mutations.qty)`.
6. **Snapshot Transaksi:** Nama, harga jual, dan harga modal di-snapshot di `transaction_items`.
7. **Arsitektur:** UI (Widget/Screen) → State (Riverpod) → Business Logic (Repository) → DAO (Drift) → SQLite.
8. **Testing:** Unit test Repository & DAO dengan in-memory SQLite (`drift/native`).

---

## Fase 0 — Persiapan & Pondasi Sistem
- [x] 0.1 Inisialisasi Android project di `kasir_app/` (`org: id.kasirku`, `minSdk = 24`)
- [x] 0.2 Konfigurasi dependensi inti di `pubspec.yaml`:
  - Runtime: `drift`, `drift_flutter`, `flutter_riverpod`, `go_router`, `intl`, `uuid`, `path_provider`, `archive`, `share_plus`, `flutter_localizations`
  - Dev: `drift_dev`, `build_runner`, `flutter_lints`
- [x] 0.3 Setup utilitas inti (`lib/core/`):
  - `money.dart`: format `Rp12.500`, parse string rupiah ke integer
  - `qty.dart`: konversi integer seperseribu ↔ desimal/satuan
  - `ids.dart`: generator UUIDv7
  - `theme.dart`: Material 3 ColorScheme biru (`#1565C0`), tipografi, target sentuh ≥ 48dp, button 56dp
- [x] 0.4 Setup Internationalization (`l10n/` & `l10n.yaml`, template `app_id.arb` Bahasa Indonesia)
- [x] 0.5 Setup Shell Router (`go_router`) 5 tab navigasi: Kasir, Produk, Transaksi, Laporan, Lainnya
- [x] 0.6 Unit test core utils (`money_test.dart`, `qty_test.dart`, `ids_test.dart`, `theme_test.dart`, `l10n_test.dart`, `navigation_test.dart`) & verifikasi static analysis

✅ **Kriteria Selesai Fase 0:** App kosong 5 tab berjalan di ponsel/tablet, l10n aktif, router & core utils lulus test.

---

## Fase 1 — Database & Manajemen Produk
- [x] 1.1 Definisi tabel Drift (`lib/data/db/tables/`):
  - `settings`
  - `categories`
  - `products`
  - `product_variants`
  - `price_tiers`
  - `stock_mutations`
  - `customers`
  - `transactions`
  - `transaction_items`
  - `payments`
  - `expense_categories`
  - `expenses`
- [x] 1.2 Konfigurasi Database Class (`database.dart`), indeks performa, dan eksekusi `build_runner`
- [x] 1.3 Implementasi DAO & Repository Produk & Kategori:
  - CRUD Kategori
  - CRUD Produk & Varian (harga jual, harga modal, barcode, satuan, stok awal via mutasi `initial`)
  - CRUD Harga Grosir (`price_tiers`)
  - Kompresi & penyimpanan foto lokal (~400px)
- [x] 1.4 UI Manajemen Produk & Kategori:
  - Daftar produk (grid/list, filter kategori, badge stok menipis, inisial warna jika tanpa foto)
  - Form tambah/edit produk, varian, dan harga grosir
- [x] 1.5 Unit test Database & ProductRepository (in-memory SQLite): mutasi stok awal, soft delete, validasi harga

✅ **Kriteria Selesai Fase 1:** Bisa input produk varian + foto, hitung stok dari mutasi, data persisten, unit test lolos.

---

## Fase 2 — Kasir & Pembayaran
- [x] 2.1 State Keranjang Penjualan (Riverpod, auto-save persistensi lokal):
  - Tambah/kurangi qty, hapus item, diskon per item & per nota (nominal/persen)
  - Otomatisasi harga grosir berdasarkan qty
- [x] 2.2 Layar Kasir Responsif:
  - Mode ponsel (1 kolom + bottom sheet keranjang)
  - Mode tablet lanskap (2 panel: grid produk kiri + panel keranjang permanen kanan)
  - Pencarian cepat & chip kategori
- [x] 2.3 Layar & Dialog Pembayaran:
  - Tunai (input nominal + tombol cepat: uang pas, 10rb, 20rb, 50rb, 100rb, hitung kembalian)
  - QRIS statis toko (fullscreen gambar QRIS)
  - Transfer / E-wallet manual
  - Split payment (kombinasi beberapa metode dalam satu nota)
- [x] 2.4 Transaksi Checkout Atomik (`db.transaction`):
  - Generator nomor nota harian (`KSR-YYYYMMDD-XXXX`)
  - Simpan nota, snapshot item transaksi, entri payments, dan mutasi stok `sale`
- [x] 2.5 Layar Sukses Transaksi (kembalian besar, tombol cetak, struk baru)
- [x] 2.6 Unit test Checkout: kalkulasi subtotal, diskon, grosir, split payment, dan rollback atomik jika error

✅ **Kriteria Selesai Fase 2:** Transaksi kasir selesai ≤ 5 tap, stok terpotong benar, rollback aman jika gagal.

---

## Fase 3 — Pelanggan, Kasbon, Draft, & Riwayat
- [x] 3.1 Manajemen Pelanggan (CRUD, riwayat transaksi pelanggan, total belanja, sisa kasbon)
- [x] 3.2 Pembayaran Kasbon:
  - [x] Checkout dengan metode Kasbon (bayar sebagian atau Rp0)
  - [x] Pelunasan bertahap (tambah entri `payments` baru)
- [x] 3.3 Fitur Simpan Draft & Lanjutkan Pesanan
- [x] 3.4 Layar Riwayat Transaksi:
  - [x] Filter tanggal, metode bayar, status (selesai/void)
  - [x] Detail transaksi & cetak ulang
- [x] 3.5 Fitur Void Transaksi (Batal Penuh):
  - [x] Konfirmasi dialog & input alasan
  - [x] Rollback stok atomik via `stock_mutations` tipe `void`
- [x] 3.6 Unit test: sisa kasbon transaksi, pelunasan bertahap, dan pengembalian stok saat void

✅ **Kriteria Selesai Fase 3:** Kasbon dicicil hingga lunas dengan angka tepat, void mengembalikan stok secara atomik.

---

## Fase 4 — Barcode Scanner & Label
- [x] 4.1 Integrasi Scan Barcode Kamera (`mobile_scanner` offline bundled)
- [x] 4.2 Dukungan Scanner Fisik USB/Bluetooth (keyboard emulation mode via text field listener)
- [x] 4.3 Handler Barcode Tidak Dikenal ("Barcode belum terdaftar → Tambah Produk")
- [x] 4.4 Generator & Cetak Label Barcode produk (PDF / thermal)

✅ **Kriteria Selesai Fase 4:** Scan barcode cepat tanpa internet, scanner fisik mengetik instan ke keranjang.

---

## Fase 5 — Struk & Printer Thermal
- [x] 5.1 Pengaturan Struk Toko (nama toko, alamat, no HP, logo monokrom, footer custom, QR nota)
- [x] 5.2 Formatter & Generator ESC/POS (58mm 32-kolom & 80mm 48-kolom)
- [x] 5.3 Koneksi Printer Bluetooth & USB OTG (pencarian perangkat, pairing, simpan konfigurasi)
- [x] 5.4 Ekspor & Bagikan Struk Gambar / PDF (via `share_plus` / `printing`)
- [x] 5.5 Penanganan Error Printer (koneksi terputus tidak membatalkan transaksi)

✅ **Kriteria Selesai Fase 5:** Struk tercetak rapi, QR terbaca, fallback share gambar/PDF berfungsi andal.

---

## Fase 6 — Pengeluaran & Laporan Keuangan
- [x] 6.1 Manajemen Kategori & Pengeluaran Toko (`expenses` & `expense_categories`)
- [x] 6.2 Modul Laporan Penjualan (Harian, Mingguan, Bulanan, Rentang Kustom):
  - [x] Penjualan kotor, diskon, penjualan bersih
  - [x] Laba Kotor (Penjualan − HPP Snapshot)
  - [x] Laba Bersih (Laba Kotor − Pengeluaran)
- [x] 6.3 Analisis Produk Terlaris, Penjualan per Kategori, dan per Metode Bayar
- [x] 6.4 Laporan Piutang/Kasbon & Laporan Stok (stok menipis & estimasi nilai aset stok)
- [x] 6.5 Grafik Visual (`fl_chart`): Tren penjualan per jam / per hari
- [x] 6.6 Unit test agregasi laporan terhadap dataset contoh manual

✅ **Kriteria Selesai Fase 6:** Angka laba kotor, laba bersih, dan sisa kasbon 100% cocok dengan hitungan manual.

---

## Fase 7 — Backup & Restore, Import/Export
- [x] 7.1 Backup Lokal 1 File ZIP (SQLite DB + folder foto) ke penyimpanan perangkat & fitur Share
- [x] 7.2 Restore Data dari file ZIP (dialog peringatan penimpaan data & verifikasi integritas DB)
- [x] 7.3 Pengingat Backup Harian (notifikasi lokal / reminder banner)
- [x] 7.4 Import & Export Produk via CSV
- [x] 7.5 Integrasi Opsional Google Drive Backup (hanya jika ada internet)

✅ **Kriteria Selesai Fase 7:** Backup di perangkat A dapat di-restore di perangkat B dengan hasil identik.

---

## Fase 8 — Poles Akhir, Aksesibilitas, & Rilis
- [x] 8.1 Setup Wizard Onboarding (Input data toko pertama kali + opsi muat data contoh)
- [x] 8.2 Audit State Kosong (Empty states), State Error, & Loading Skeleton
- [x] 8.3 Audit Aksesibilitas (WCAG AA, kontras warna, Semantics, text scale 1.3x)
- [x] 8.4 Stress Test Dataset Lokal (1.000 produk & 10.000 transaksi di emulator/HP)
- [x] 8.5 Build Release APK (`flutter build apk --release --split-per-abi`)
- [x] 8.6 Dokumentasi README & Lisensi AGPL-3.0

✅ **Kriteria Selesai Fase 8:** APK arm64-v8a siap install (< 25MB), cold start < 2 detik, kasir lancar.
