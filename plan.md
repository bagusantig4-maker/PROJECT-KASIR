# Kasirku — Rencana Pembangunan

Aplikasi kasir (POS) **offline-first** untuk warung/toko kecil. Open-source (AGPL-3.0), dibangun dengan **Flutter + drift**, dipakai pribadi dan didistribusikan sebagai APK siap install.

> Referensi ide: hasil RE KasirGo (pola offline-first + SQLite) dan POST. (kelengkapan fitur).
> **Clean-room:** jangan salin kode, aset, ikon, atau teks dari APK mana pun. Ambil hanya ide fitur dan pola arsitektur.

---

## 1. Keputusan yang sudah dikunci

| Topik | Keputusan |
|---|---|
| Nama | Kasirku (`id.kasirku.app`) |
| Target | Retail: warung/toko kecil, ratusan produk, pemilik sering juga jadi kasir |
| Pengguna | Campuran: pemilik awam teknologi + karyawan muda |
| Platform | Android HP + tablet (minSdk 24) |
| Stack | Flutter, drift (SQLite), Riverpod, go_router |
| Offline | Semua fitur inti jalan tanpa internet. Tanpa login, tanpa server |
| Sync multi-device | Ditunda. Skema sudah siap (UUID, `updated_at`, `deleted_at`) |
| Lisensi | AGPL-3.0 |
| Bahasa | Indonesia, semua teks lewat file l10n (`.arb`) supaya bisa diterjemahkan |
| Keamanan | Tanpa PIN. Aksi berbahaya cukup dialog konfirmasi + tercatat |
| Pajak | Opsional, default mati |
| Distribusi | APK release (`--split-per-abi`), tanpa Play Store |
| Level developer | Pemula: plan berisi langkah rinci |

---

## 2. Aturan offline-first

1. Data utama hanya di SQLite lokal. App dibuka langsung bisa jualan.
2. Fitur inti tanpa internet: kasir, stok, laporan, struk printer, kasbon, backup lokal.
3. Fitur yang butuh internet hanya tambahan (backup Google Drive). Gagal = tidak mengganggu kasir, dicoba lagi nanti.
4. Barcode memakai model yang ikut di dalam APK (`mobile_scanner`, model bundled), bukan unduhan Play Services.
5. QRIS = gambar QRIS statis milik toko, tersimpan lokal.
6. Font, ikon, ilustrasi di-bundle. Tidak ada CDN.
7. ID dibuat di device (UUIDv7). Waktu dari jam HP.

---

## 3. Fitur MVP

### Kasir
- Cari produk (nama/SKU), scan barcode kamera, scanner USB/Bluetooth (mode keyboard)
- Keranjang: tambah/kurangi qty, ubah harga per item, diskon per item & per nota (nominal/persen)
- Harga grosir/bertingkat otomatis berdasarkan qty
- Pilih pelanggan (opsional, wajib untuk kasbon)
- Simpan sebagai **draft**, lanjutkan nanti
- Pajak opsional (persen, harga termasuk/belum termasuk pajak)

### Pembayaran
| Metode | Cara kerja offline |
|---|---|
| Tunai | Input uang diterima, tombol cepat (Uang pas, 10rb, 20rb, 50rb, 100rb), kembalian otomatis |
| QRIS statis | Tampilkan gambar QRIS toko layar penuh, kasir tap "Sudah diterima" |
| Transfer / e-wallet | Tampilkan rekening/nomor e-wallet toko, kasir cek HP sendiri lalu tap "Sudah diterima". Verifikasi otomatis tidak ada di MVP (butuh payment gateway + internet) |
| Kasbon | Bayar sebagian atau nol; sisa jadi hutang pelanggan, dilunasi bertahap |
| Split | Satu nota boleh dibayar beberapa metode |

### Struk
- Printer Bluetooth 58mm & 80mm, USB OTG (ESC/POS)
- Share struk sebagai gambar/PDF (WhatsApp, dll)
- Isi: logo toko (hitam-putih), nama/alamat/no HP, catatan kaki custom, QR nomor transaksi
- Cetak ulang dari riwayat transaksi

### Produk & stok
- Produk → varian (ukuran/warna/kemasan), masing-masing punya harga jual, harga modal, barcode, stok
- Kategori, satuan (pcs, kg, liter, dll.), qty desimal untuk barang timbang
- Foto opsional (dikompres ~400px, simpan lokal). Tanpa foto → kotak inisial berwarna
- Stok berbasis **log mutasi**: jual, restok, opname, rusak/hilang, void
- Peringatan stok menipis (batas per varian)
- Cetak label barcode (untuk barang tanpa barcode pabrik)
- Import/export CSV

### Pelanggan
- Nama, no HP, catatan
- Riwayat belanja, total belanja, sisa kasbon

### Pengeluaran
- Catat biaya toko (listrik, sewa, belanja operasional) per kategori

### Transaksi
- Riwayat, cari, filter tanggal/metode/status
- Void (batal penuh) dengan konfirmasi: stok dikembalikan, tercatat siapa/kapan/alasan

### Laporan
- Penjualan harian/mingguan/bulanan/rentang custom
- **Laba kotor** = penjualan − HPP (harga modal saat terjual)
- **Laba bersih** = laba kotor − pengeluaran
- Produk terlaris, per kategori, per metode bayar
- Kasbon belum lunas
- Stok menipis, nilai stok

### Data
- Backup lokal: 1 file `.zip` (database + foto) ke folder pilihan, bisa di-share
- Backup Google Drive (opsional, butuh internet + login Google)
- Restore dari file
- Pengingat backup harian

### Ditunda (v2+)
Shift & kas awal/akhir · multi-user + role · supplier & pembelian · refund sebagian · sync multi-device · multi-outlet · verifikasi pembayaran otomatis

---

## 4. Desain data (drift)

### Prinsip
- **Uang = integer rupiah** (`int`). Tidak pernah `double`.
- **Qty = integer seperseribu** (`1000` = 1 pcs, `1500` = 1,5 kg). Hindari error pembulatan.
- **ID = UUIDv7 string**, dibuat di device.
- Semua tabel punya `created_at`, `updated_at`, `deleted_at` (soft delete) → siap sync nanti tanpa migrasi besar.
- **Snapshot di transaksi:** nama produk, harga jual, harga modal disalin ke `transaction_items`. Ubah harga besok tidak mengubah laporan kemarin.
- **Stok = SUM(stock_mutations.qty)** per varian. Tidak ada kolom stok yang ditimpa.
- Transaksi selesai **tidak diedit**; hanya bisa di-void.

### Tabel

```
settings            key TEXT PK, value TEXT            -- nama toko, alamat, pajak, footer struk, printer, dll

categories          id, name, sort_order, color
products            id, category_id?, name, unit, photo_path?, is_active
product_variants    id, product_id, name, sku?, barcode?, price, cost_price,
                    track_stock BOOL, low_stock_threshold?, is_active
price_tiers         id, variant_id, min_qty, price           -- harga grosir

stock_mutations     id, variant_id, qty (±), type, ref_id?, note?
                    type: sale | restock | opname | damage | void | initial

customers           id, name, phone?, note?

transactions        id, number, status, customer_id?,
                    subtotal, discount_total, tax_total, total,
                    note?, voided_at?, void_reason?
                    status: draft | completed | void
                    number: KSR-YYYYMMDD-0001 (urut per hari)
transaction_items   id, transaction_id, variant_id,
                    name_snapshot, unit_snapshot,
                    qty, unit_price, cost_price, discount, line_total
payments            id, transaction_id, method, amount, paid_at, note?
                    method: cash | qris | transfer | ewallet
                    -- kasbon = transaksi yang SUM(payments) < total;
                    -- pelunasan = baris payments baru di kemudian hari

expense_categories  id, name
expenses            id, category_id?, amount, date, note?
```

Semua tabel di atas juga punya: `created_at`, `updated_at`, `deleted_at`.

### Rumus kunci
- Sisa kasbon transaksi = `total − SUM(payments.amount)`
- HPP item = `cost_price × qty / 1000`
- Laba kotor periode = `SUM(line_total) − SUM(HPP)` dari transaksi `completed`
- Laba bersih = laba kotor − `SUM(expenses.amount)` periode yang sama

### Index
`product_variants(barcode)`, `product_variants(product_id)`, `stock_mutations(variant_id)`, `transactions(created_at)`, `transactions(status)`, `transactions(customer_id)`, `payments(transaction_id)`, `expenses(date)`.

---

## 5. Arsitektur aplikasi

```
lib/
  main.dart
  app.dart                      # MaterialApp.router, tema, l10n
  core/
    theme/                      # ColorScheme, typography, spacing token
    router.dart                 # go_router
    money.dart                  # format Rp, parse input
    qty.dart                    # konversi qty seperseribu
    ids.dart                    # uuid v7
  data/
    db/
      database.dart             # @DriftDatabase, migrasi
      tables/*.dart             # satu file per tabel
      daos/*.dart               # query per fitur
    repositories/               # logika bisnis di atas DAO (checkout, void, kasbon)
  features/
    onboarding/
    pos/                        # layar kasir, keranjang, bayar, sukses
    products/
    stock/
    customers/
    transactions/
    expenses/
    reports/
    settings/
    printing/                   # ESC/POS, PDF, gambar struk
    backup/
  l10n/
    app_id.arb
test/
```

- **Alur data:** Widget → Riverpod provider → Repository → DAO (drift) → SQLite.
- Daftar/laporan memakai `watch()` drift (Stream) → UI otomatis update saat data berubah.
- Logika uang/stok/kasbon hanya di `repositories/`, bukan di widget. Ini yang dites.
- Checkout dijalankan dalam **satu transaksi database** (`db.transaction`): simpan nota, item, payment, mutasi stok. Gagal di tengah = semua batal.

### Paket (kandidat, versi dikunci saat setup)
| Kebutuhan | Paket |
|---|---|
| Database | `drift`, `drift_flutter`, dev: `drift_dev`, `build_runner` |
| State | `flutter_riverpod` (tanpa codegen, lebih mudah untuk pemula) |
| Navigasi | `go_router` |
| ID | `uuid` (v7) |
| Format | `intl`, `flutter_localizations` |
| Barcode scan | `mobile_scanner` |
| Barcode/QR gambar | `barcode_widget`, `qr_flutter` |
| Foto | `image_picker`, `flutter_image_compress` |
| Printer ESC/POS | `esc_pos_utils_plus` + plugin Bluetooth classic (mis. `print_bluetooth_thermal`) + plugin USB — **diuji di printer asli sebelum dikunci** |
| PDF/gambar struk | `pdf`, `printing`, `share_plus` |
| File | `path_provider`, `file_picker`, `archive` (zip backup) |
| CSV | `csv` |
| Grafik | `fl_chart` |
| Google Drive | `google_sign_in`, `googleapis` |

---

## 6. Desain UI/UX

### 6.1 Prinsip
1. **Satu tangan, satu pandangan.** Aksi utama selalu di bawah, gampang dijangkau jempol.
2. **Angka besar.** Total & kembalian adalah info paling penting, tampil paling besar.
3. **Bahasa warung.** "Bayar", "Hutang/Kasbon", "Untung", bukan "Checkout", "Receivable", "Profit margin".
4. **Cepat untuk yang mahir, jelas untuk yang awam.** Ada jalan pintas (scan, tombol nominal cepat), tapi semua tombol berlabel teks, bukan ikon saja.
5. **Salah bisa diperbaiki.** Hapus item → snackbar "Urungkan". Aksi permanen (void, hapus produk, restore) → dialog konfirmasi berisi akibatnya.
6. **Tidak pernah kehilangan keranjang.** Keranjang aktif disimpan otomatis; app ditutup paksa → keranjang kembali.

### 6.2 Design token

**Warna** — Material 3, `ColorScheme.fromSeed(seedColor: Color(0xFF1565C0))` (biru), terang + gelap ikut sistem.

| Peran | Pemakaian |
|---|---|
| `primary` (biru) | Tombol utama (Bayar, Simpan), item aktif nav |
| `tertiary` / hijau semantik | Lunas, sukses, laba positif |
| Amber semantik | Kasbon, stok menipis, peringatan |
| `error` | Void, hapus, rugi |
| `surfaceContainer*` | Kartu produk, panel keranjang |

Warna status selalu didampingi teks/ikon (jangan hanya warna) agar terbaca oleh buta warna.

**Tipografi** (skala M3, font default Roboto bundled)
| Pemakaian | Gaya |
|---|---|
| Total di layar bayar | `displaySmall` (36), tebal |
| Total di panel keranjang | `headlineSmall` (24) |
| Nama produk | `titleMedium` (16) |
| Harga | `bodyLarge` (16), tabular figures |
| Label kecil | `labelLarge` (14), minimal 12 |

Dukung text scale sistem sampai 1.3× tanpa layout pecah.

**Ukuran**
- Target sentuh minimal 48dp; tombol aksi utama tinggi 56dp, lebar penuh di HP.
- Spacing kelipatan 4: 4 / 8 / 12 / 16 / 24 / 32.
- Radius: kartu 12, tombol 12 (stadium untuk FAB).

**Format angka**
- Uang: `Rp12.500` (titik ribuan, tanpa desimal).
- Qty: `2`, `1,5 kg`.
- Tanggal: `17 Nov 2026, 14.05`.

### 6.3 Responsif
| Lebar | Layout | Navigasi |
|---|---|---|
| < 600dp (HP) | 1 kolom | Bottom `NavigationBar` |
| 600–840dp (tablet potret) | 2 kolom di kasir | `NavigationRail` |
| > 840dp (tablet lanskap) | Grid produk kiri + keranjang kanan permanen | `NavigationRail` diperluas |

### 6.4 Navigasi utama
5 tab: **Kasir · Produk · Transaksi · Laporan · Lainnya**

"Lainnya" berisi: Pelanggan, Pengeluaran, Stok, Draft, Pengaturan (toko, struk, printer, pajak, metode bayar), Backup & Restore, Tentang/Lisensi.

### 6.5 Alur utama

**Onboarding (sekali, < 1 menit)**
1. Selamat datang → "Mulai"
2. Nama toko (wajib), alamat & no HP (opsional)
3. Pilih: Tambah produk sekarang / Import CSV / Coba dengan data contoh / Lewati
4. Langsung ke layar Kasir

**Jualan (alur tersering, target ≤ 5 tap untuk 1 barang tunai)**
1. Kasir → tap produk atau scan → masuk keranjang
2. Tap **Bayar**
3. Pilih metode (default Tunai) → tap nominal cepat
4. **Selesai** → layar sukses: kembalian besar, tombol Cetak / Kirim / Transaksi baru

**Kasbon**
Bayar → pilih Kasbon → pilih/buat pelanggan → isi uang muka (boleh 0) → selesai. Pelunasan: Pelanggan → detail → "Bayar Kasbon".

### 6.6 Wireframe

**Kasir — HP**
```
┌──────────────────────────────┐
│ Kasirku            [⌕] [▦]   │  cari · scan
│ [Semua][Minuman][Snack][Rokok]│  chip kategori, geser
├──────────────────────────────┤
│ ┌─────┐ ┌─────┐ ┌─────┐      │
│ │ IA  │ │ foto│ │ KO  │      │  grid kartu produk
│ │Indom│ │Teh  │ │Kopi │      │  nama 2 baris
│ │3.500│ │5.000│ │2.000│      │  harga
│ └─────┘ └─────┘ └──②──┘      │  badge qty di keranjang
│ ┌─────┐ ┌─────┐ ┌─────┐      │
│ │ ... │ │ ... │ │stok!│      │  amber jika menipis
├──────────────────────────────┤
│ ▲ 3 item        Rp12.500     │  panel keranjang (tarik ke atas)
│ [        BAYAR Rp12.500     ]│  56dp, primary
├──────────────────────────────┤
│ Kasir Produk Trans Lapor Lain│
└──────────────────────────────┘
```

**Kasir — tablet lanskap**
```
┌────┬─────────────────────────────┬──────────────────┐
│ ▣  │ [⌕ Cari produk...]   [▦]    │ Keranjang   [⋮]  │
│Kasir│ [Semua][Minuman][Snack]    │ Pelanggan: Umum ▾│
│ ▢  │ ┌────┐┌────┐┌────┐┌────┐   │──────────────────│
│Prod│ │    ││    ││    ││    │   │ Indomie   2×3.500│
│ ▢  │ └────┘└────┘└────┘└────┘   │   [-] 2 [+] 7.000│
│Trx │ ┌────┐┌────┐┌────┐┌────┐   │ Teh       1×5.000│
│ ▢  │ │    ││    ││    ││    │   │──────────────────│
│Lap │ └────┘└────┘└────┘└────┘   │ Subtotal  12.000 │
│ ▢  │                             │ Diskon      -500 │
│Lain│                             │ TOTAL  Rp11.500  │
│    │                             │ [Simpan] [BAYAR] │
└────┴─────────────────────────────┴──────────────────┘
```

**Bayar**
```
┌──────────────────────────────┐
│ ← Pembayaran                 │
│        Total                 │
│      Rp11.500                │  displaySmall
├──────────────────────────────┤
│ [Tunai][QRIS][Transfer][Kasbon]│  segmented
│ Uang diterima                │
│ ┌──────────────────────────┐ │
│ │ Rp20.000                 │ │
│ └──────────────────────────┘ │
│ [Uang pas][15rb][20rb][50rb] │  nominal cepat
│ [100rb]                      │
│ Kembalian       Rp8.500      │  hijau, besar
│                              │
│ + Tambah metode (split)      │
│ [         SELESAI          ] │
└──────────────────────────────┘
```

**Sukses**
```
┌──────────────────────────────┐
│            ✓                 │
│     Transaksi berhasil       │
│       KSR-20261117-0012      │
│   Kembalian  Rp8.500         │  besar
│                              │
│ [🖨 Cetak]  [↗ Kirim struk]  │
│ [     TRANSAKSI BARU       ] │
└──────────────────────────────┘
```

**Laporan**
```
┌──────────────────────────────┐
│ Laporan    [Hari ini ▾]      │  hari/minggu/bulan/custom
│ ┌────────────┐┌────────────┐ │
│ │Penjualan   ││Untung kotor│ │
│ │Rp1.250.000 ││Rp310.000   │ │
│ └────────────┘└────────────┘ │
│ ┌────────────┐┌────────────┐ │
│ │Pengeluaran ││Untung bersih│ │
│ │Rp50.000    ││Rp260.000   │ │
│ └────────────┘└────────────┘ │
│ Grafik penjualan per jam/hari│
│ Terlaris        ▸            │
│ Per metode bayar ▸           │
│ Kasbon belum lunas Rp120.000 ▸│
│ Stok menipis (4)  ▸          │
└──────────────────────────────┘
```

**Form produk**
```
┌──────────────────────────────┐
│ ← Produk baru        [Simpan]│
│ [ foto / + ]                 │
│ Nama*        [            ]  │
│ Kategori     [Minuman ▾]     │
│ Satuan       [pcs ▾]         │
│ ── Harga & stok ──           │
│ Harga jual*  [Rp          ]  │
│ Harga modal  [Rp          ]  │
│ Barcode      [        ] [▦]  │
│ Stok awal    [   ]  ☑ Lacak  │
│ Batas menipis[   ]           │
│ + Tambah varian              │
│ + Harga grosir               │
└──────────────────────────────┘
```

### 6.7 State kosong, error, loading
- **Kosong:** ilustrasi kecil + 1 kalimat + 1 tombol aksi ("Belum ada produk. [Tambah produk]").
- **Barcode tidak dikenal:** "Barcode 8991234 belum terdaftar. [Tambah sebagai produk baru]".
- **Printer gagal:** pesan jelas + [Coba lagi] [Pilih printer lain] [Kirim sebagai gambar]. Transaksi tetap tersimpan.
- **Stok habis:** tetap boleh dijual (warung sering telat input), tampil peringatan amber; bisa dimatikan di pengaturan.
- **Loading:** hampir tidak ada karena data lokal; skeleton hanya untuk laporan rentang panjang.

### 6.8 Aksesibilitas
- Kontras minimal WCAG AA (4.5:1 teks normal) di dua tema.
- Semua ikon tombol punya `tooltip`/`Semantics` label.
- Tidak mengandalkan warna saja untuk status.
- Urutan fokus logis untuk keyboard/scanner fisik; field cari otomatis fokus agar scanner USB/BT langsung mengetik.

---

## 7. Fase pengerjaan

Setiap fase selesai = app bisa di-build dan dipakai. Centang kriteria sebelum lanjut.

### Fase 0 — Persiapan (1–2 hari)
- Install Flutter stable, Android Studio/SDK, `flutter doctor` bersih.
- `flutter create --org id.kasirku --project-name kasirku --platforms android kasirku`
- Tambah paket inti (drift, riverpod, go_router, intl, uuid).
- Tema M3 biru terang/gelap, l10n `app_id.arb`, router 5 tab kosong.
- Buat keystore release dan **simpan cadangannya di 2 tempat**.
- ✅ App kosong dengan 5 tab jalan di HP dan tablet.

### Fase 1 — Database & produk (3–5 hari)
- Semua tabel drift + `build_runner`. Migrasi versi 1.
- CRUD kategori, produk, varian, harga grosir, foto.
- Stok awal via `stock_mutations` (type `initial`).
- Tes: hitung stok dari mutasi, soft delete.
- ✅ Bisa tambah 20 produk dengan varian & foto, data tetap ada setelah app ditutup.

### Fase 2 — Kasir & pembayaran (5–7 hari)
- Layar kasir adaptif, cari, chip kategori, keranjang (auto-simpan).
- Harga grosir otomatis, diskon item/nota, pajak opsional.
- Bayar: tunai + nominal cepat, QRIS statis, transfer/e-wallet manual, split.
- Checkout dalam 1 transaksi DB, nomor nota harian.
- Tes: total, diskon, pajak, grosir, kembalian, stok berkurang.
- ✅ Jualan tunai 1 barang ≤ 5 tap; stok berkurang benar.

### Fase 3 — Pelanggan, kasbon, draft, riwayat (3–4 hari)
- Pelanggan + riwayat belanja.
- Kasbon: bayar sebagian, pelunasan bertahap.
- Draft pesanan.
- Riwayat transaksi + filter + void (stok kembali).
- Tes: sisa kasbon, void mengembalikan stok.
- ✅ Kasbon 3x cicil lunas, angka cocok.

### Fase 4 — Barcode (2–3 hari)
- Scan kamera (`mobile_scanner`), scanner fisik via field fokus.
- Barcode tak dikenal → tambah produk.
- Cetak label barcode (PDF/printer).
- ✅ Scan 10 barang beruntun tanpa macet, tanpa internet.

### Fase 5 — Struk & printer (4–6 hari, paling berisiko)
- Pengaturan struk: logo, header, footer, QR nomor transaksi, lebar 58/80mm.
- Bluetooth ESC/POS 58 & 80mm, USB OTG.
- Share struk gambar/PDF.
- **Uji di printer asli** (minimal 1 merek 58mm).
- ✅ Struk tercetak rapi, logo & QR terbaca, cetak ulang jalan.

### Fase 6 — Pengeluaran & laporan (3–4 hari)
- CRUD pengeluaran + kategori.
- Laporan: penjualan, laba kotor, laba bersih, terlaris, per kategori, per metode, kasbon, stok menipis, nilai stok.
- Tes: laba kotor/bersih dari data contoh yang dihitung manual.
- ✅ Angka laporan sama dengan hitungan manual.

### Fase 7 — Backup, import/export (3–4 hari)
- Backup lokal `.zip` (db + foto) + share; restore dengan konfirmasi.
- Pengingat backup harian.
- Import/export CSV produk.
- Google Drive (opsional, butuh project Google Cloud + OAuth client Android dengan SHA-1 keystore).
- ✅ Backup di HP A → restore di HP B → data identik.

### Fase 8 — Poles & rilis (2–3 hari)
- Onboarding + data contoh, state kosong, aksesibilitas, tema gelap.
- Uji di HP murah (RAM 2–3GB) dengan 1.000 produk & 10.000 transaksi.
- `flutter build apk --release --split-per-abi` → install `app-arm64-v8a-release.apk`.
- README + LICENSE (AGPL-3.0).
- ✅ APK < 25MB (arm64), buka < 2 detik, kasir lancar.

**Perkiraan total:** ±6–8 minggu kerja santai untuk pemula.

---

## 8. Pengujian
- **Unit test repository** dengan drift in-memory (`NativeDatabase.memory()`): checkout, diskon, pajak, grosir, kasbon, void, stok, laba. Ini wajib karena menyangkut uang.
- **Widget test** ringan untuk layar bayar (kembalian tampil benar).
- **Uji manual** printer & scanner di perangkat asli (tidak bisa diotomasi).

---

## 9. Risiko & mitigasi
| Risiko | Mitigasi |
|---|---|
| Printer Bluetooth beda merek beda perilaku (charset, lebar, logo) | Uji di printer asli sejak Fase 5; fallback share gambar/PDF selalu ada |
| Plugin USB OTG kurang terawat | Uji dulu; kalau bermasalah, tunda USB dan pakai Bluetooth + share |
| Data hilang (HP rusak, tanpa backup) | Pengingat backup harian, backup Drive opsional |
| Keystore hilang → APK baru tidak bisa update app terpasang (harus uninstall = data hilang) | Simpan keystore + password di 2 tempat aman sejak Fase 0 |
| Google Drive butuh setup OAuth | Taruh paling akhir; app tetap lengkap tanpa ini |
| Ukuran APK naik karena model barcode | Build `--split-per-abi`; pantau ukuran tiap fase |
| Jam HP salah → urutan/laporan kacau | Tampilkan peringatan jika tanggal mundur dari transaksi terakhir |
| Performa laporan di data besar | Index di §4; hitung agregat di SQL, bukan di Dart |

---

## 10. Keputusan tambahan
- **Printer uji:** belum ada. Fase 5 dikerjakan dulu lewat share gambar/PDF; ESC/POS diuji setelah ada printer Bluetooth 58mm (beli sebelum Fase 5).
- **Logo & ikon app:** ikon generik dulu (Material `point_of_sale` di latar biru), diganti nanti.
- **Satuan default:** pcs, kg, gram, liter, **meter**, bungkus, dus. Meter & kg memakai qty desimal.
- **Grafik laporan:** pakai `fl_chart` (penjualan per jam/hari, laba per hari).
