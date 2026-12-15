# 01 — TUJUAN SISTEM, RUANG LINGKUP, PERAN & ALUR FITUR

> **Dokumen ini menjelaskan**: Apa masalah nyata di **CV Madi Jaya (Leles, Garut)**, apa yang dikerjakan sistem ini (dan apa yang sengaja tidak dibuat), hak akses **Bos vs Kru**, peta seluruh tombol/tab di layar aplikasi, hingga siklus lengkap perjalanan distribusi.

---

## Bagian A — Penjelasan Sederhana (Bahasa Sehari-hari / Orang Awam)

### 1. Masalah Lapangan yang Diselesaikan
CV Madi Jaya menjalankan distribusi makanan ringan secara **konvoi beberapa mobil sekaligus** (*ngampas*) ke warung dan toko grosir di Garut dan sekitarnya. Jika masih mengandalkan nota kertas dan ingatan, muncul 6 masalah klasik di jalan:
1. **Sinyal internet hilang di pedesaan**: Aplikasi biasa macet saat tidak ada sinyal, padahal mobil sedang bongkar barang di warung.
2. **Stok tercampur antar-mobil & barang rusak (BS)**: Susah tahu pasti berapa sisa barang layak jual di Mobil 1, Mobil 2, atau Mobil 3, serta barang rusak/kedaluwarsa (*Bad Stock*/BS) tidak sengaja tercampur dengan stok bagus.
3. **Salah hitung harga & potongan BS**: Setiap toko bisa punya harga khusus, ditambah potongan retur BS. Jika potongan BS lebih besar dari belanja hari itu, hitungannya sering bikin bingung antara "hutang minus" atau keluar uang tunai.
4. **Input nota pembelian gudang memakan waktu**: Nota dari pabrik/gudang pemasok sering panjang dengan singkatan aneh, sehingga mengetik satu per satu di HP terasa lambat.
5. **Uang setoran akhir trip tidak cocok**: Sulit memisahkan uang tunai penjualan hari ini, pelunasan hutang nota lama, uang belanja bensin/makan di jalan, dan pembayaran lewat transfer bank.
6. **Rawan catat ganda & kebocoran data modal**: Jika dua HP mencatat bersamaan saat offline, stok bisa terjual dua kali. Selain itu, angka modal dan keuntungan adalah rahasia perusahaan yang tidak boleh terlihat oleh Kru lapangan.

### 2. Tujuan Sistem CV Madi Jaya
Aplikasi ini hadir sebagai **buku saku digital konvoi** yang:
- Tetap bisa dipakai jualan, catat stok, dan cetak struk **walaupun sinyal HP hilang total** (*offline-first*), lalu otomatis mengirim data ke kantor begitu mendapat sinyal.
- Memisahkan dengan tegas antara **stok layak jual** dan **barang BS (rusak/retur)**.
- Mempercepat Bos memasukkan nota kulakan dari gudang menggunakan **kamera scan teks (OCR)** dengan bantuan kamus singkatan gudang dan alokasi barang cepat ke tiap mobil.
- Menghitung otomatis **Kas Wajib Setor** (uang tunai bersih yang harus diserahkan ke Bos saat pulang) dan **Laba Bersih Perjalanan**.

### 3. Batas Sistem (Apa yang Sengaja TIDAK Dibuat)
Agar aplikasi fokus cepat untuk pekerjaan lapangan konvoi dan tidak membengkak jadi aplikasi yang rumit, hal-hal berikut **tidak masuk** dalam sistem ini:
- Bukan portal web admin wajib atau toko *online* / marketplace lelang.
- Bukan aplikasi peta GPS pengatur rute jalan (*route optimization*).
- Bukan sistem AI peramal barang terlaris (*demand forecasting*).
- Bukan pembukuan akuntansi kantor lengkap (neraca laba-rugi tahunan atau perhitungan pajak).
- Tidak melatih model AI OCR dari nol (cukup menggunakan pembaca teks siap pakai di dalam HP Android).
- **Toko dan Gudang Pemasok tidak punya akun login** — keduanya hanya dicatat sebagai daftar data mitra di dalam aplikasi.

### 4. Pembagian 2 Peran Pengguna (Bos vs Kru)
Hanya ada **2 peran** di aplikasi ini:
- **Bos (Manajer Konvoi)**: Memegang kendali penuh. Hanya Bos yang bisa melihat **harga modal, HPP, estimasi laba, komisi kru**, mengelola Data Master (Gudang, Produk, Kategori BS, Armada, Harga Khusus Toko), membuat & menutup perjalanan, memindai nota gudang (OCR) + kamus alias, menyetujui transfer bank, memindahkan kendali HP Utama, dan mencadangkan data.
- **Kru (Petugas Lapangan)**: Fokus melayani toko di jalan. Bisa membuka katalog & sisa stok mobil, melayani scan QR toko & cetak nota, menerima retur BS, mencatat barang rusak di mobil, pindah barang antar-mobil, catat biaya jalan (bensin/tol/makan), mendaftarkan toko baru di jalan, serta menerima pelunasan tunai tagihan lama. **Semua informasi modal dan laba disembunyikan total dari layar Kru.**

### 5. Peta 5 Tab Navigasi Utama & Tombol Scan QR
Tampilan aplikasi kini memakai **5 Tab Seragam** (`Beranda`, `Stok`, `Katalog`, `Transaksi`, `Lainnya`), ditambah **Tombol Scan QR** (melayang di pojok kanan bawah pada HP, dan berada di bagian atas menu kiri pada Tablet) serta 1 baris status tipis di paling atas layar:
`[ Beranda ]   [ Stok ]   [ Katalog ]   [ Transaksi ]   [ Lainnya ]`  (+ Tombol `📷 Scan QR`)

- **Baris Status Paling Atas (*Top Status Bar*)**: Selalu terlihat di atas layar, berisi logo kecil **MJ**, status perjalanan saat ini (`Persiapan` / `Trip Aktif • X Mobil`), status koneksi (`Tersimpan` / `Menunggu Sinyal` / `Gagal`), dan status HP (`HP Utama • Bos/Kru` atau `Mode Lihat`). Sementara tombol **sembunyikan menu** terpasang langsung di sisi navigasi (ikon panah bawah `v` di pojok kanan menu bawah pada HP, atau tombol `Tutup` di menu kiri pada Tablet) — saat disembunyikan, muncul kapsul **`Tampilkan Menu`** di posisi sudut yang sesuai (`kanan bawah` untuk HP, `kiri bawah` untuk Tablet).
1. **Tab `Beranda` (Pusat Aksi Hari Ini)**:
   - Jika belum ada perjalanan (Bos): tombol **Mulai Perjalanan** (langsung ke pemilihan mobil & lanjut ke Scan OCR nota muat gudang).
   - Jika masih Persiapan (Bos): daftar ceklis persiapan (Stok Sisa Kemarin + ringkasan muatan per mobil, Scan OCR Nota Muat & Sortir Mobil / Input Manual, Cek Muatan & Prioritas Mobil) + tombol **Aktifkan & Berangkatkan Konvoi**.
   - Jika Trip Aktif (Bos & Kru): kartu perjalanan aktif + 3 pintasan cepat jalan (**Pindah Mobil**, **Biaya Jalan**, **Rusak di Mobil**); khusus Bos ditambah tombol **Rekonsiliasi & Tutup Trip**.
   - Angka ringkasan di bawahnya otomatis menyesuaikan peran (Kru tidak melihat kolom laba/kas wajib setor rahasia Bos).
2. **Tab `Stok` (Fokus Muatan & Logistik Armada)**:
   - `Stok Normal`: daftar logistik barang yang ringkas & cepat dipindai (kode, nama, total Pak/Bal, harga jual, dan sisa per mobil) + tombol **`Detail`**. Ketuk kartu/Detail untuk melihat foto kemasan, deskripsi produk, rincian per mobil (HPP khusus Bos), dan tombol **Mode Penawaran**. Khusus Bos ada tombol `+ Beli` dan **Prioritas Potong Mobil**.
   - `Barang BS`: daftar barang BS yang dibawa pulang, otomatis dikelompokkan per Gudang Pemasok dan Kategori BS agar mudah ditebus nanti.
   - `Pindah Mobil`: riwayat perpindahan barang antar-mobil + tombol `+ Pindah Barang`.
3. **Tab `Katalog` (Galeri Foto & Penawaran Toko)**:
   - Selalu terbuka untuk **Bos & Kru** kapan saja (bahkan sebelum trip dibuat) untuk menawarkan produk ke pemilik warung.
   - Menampilkan galeri foto snack 2–4 kolom, status **Dibawa di Mobil** / **Tidak Dibawa**, pencarian nama/rasa/kode, filter Gudang Pemasok, serta tombol `+ Produk` khusus Bos. Ketuk kartu produk untuk membuka **Mode Penawaran Toko** (foto dapat diperbesar, deskripsi makanan lengkap, harga Pak & Bal, dan 100% bebas modal/HPP).
4. **Tombol `📷 Scan QR` (FAB Kanan Bawah di HP / Paling Atas di Tablet)**:
   - Jika Trip sudah **Aktif**: langsung membuka alur 4 langkah melayani toko (Scan QR -> Keranjang -> Retur BS -> Bayar & Nota).
   - Jika Trip masih **Persiapan** (khusus Bos): langsung menawarkan pintasan **Pindai Nota Gudang (OCR)** atau **Input Manual**.
   - Jika **Belum Ada Trip**: memunculkan pengingat ramah untuk memulai perjalanan terlebih dahulu.
5. **Tab `Transaksi` (Urusan Pelanggan & Toko)**:
   - `Riwayat Nota`: daftar semua nota perjalanan aktif, cetak ulang, bagikan WhatsApp, ekspor PDF, atau revisi nota ber-alasan.
   - `Daftar Toko`: buku alamat semua toko/warung, pencarian cepat, cetak/lihat kartu QR toko ber-kop **CV MADI JAYA**, tombol cepat **Layani Toko Ini**, dan halaman **Detail Toko** lengkap (riwayat transaksi, hutang, BS/deposit jika ada, serta harga khusus).
   - `Tagihan`: daftar tagihan belum lunas urut dari yang paling dekat atau lewat jatuh tempo, siap terima bayar tunai/transfer.
   - `Transfer` *(Khusus Bos)*: daftar pembayaran transfer dari toko yang menunggu dicek mutasi rekening dan disetujui/ditolak Bos.
6. **Tab `Lainnya` (Keuangan, Pengaturan & Data Master)**:
   - Untuk **Bos & Kru**: `Buku Kas & Biaya Jalan`, `Status Kirim & HP Utama`, dan `Akun & Keluar`.
   - Khusus **Bos**: `Data Master` (Gudang, Produk + Foto Kamera/Galeri + Deskripsi Makanan, Kategori BS, Armada), `Pembelian Gudang & Kamus Alias` (mendukung cari produk & `+ Tambah Produk Baru` langsung), `Rekonsiliasi & Tutup Trip`, dan `Cadangan & Pemulihan`.

### 6. Alur Lengkap 7 Fase Perjalanan Distribusi
1. **Fase 1 & 2 — Mulai Perjalanan & Scan OCR Muat ke Mobil 1–3 (Bos)**: Bos menekan **Mulai Perjalanan**, memilih armada mobil yang berangkat hari ini, menyusun prioritas pemotongan stok, mengisi uang jalan awal (opsional), lalu langsung diarahkan ke **Scan OCR Nota Gudang** untuk memindai nota muat dan menyortir barang masuk ke Mobil 1–3. Setelah finalisasi, aplikasi otomatis kembali ke **Beranda** (sisa stok bagus dari trip kemarin otomatis ikut terbawa di mobil masing-masing tanpa mencampur BS).
2. **Fase 3 — Aktifkan & Berangkatkan Konvoi (Bos -> Lapangan)**: Dari Checklist Persiapan di Beranda, Bos memastikan muatan per mobil sudah sesuai lalu menekan **Aktifkan & Berangkatkan Konvoi**. Perangkat tersebut terkunci menjadi **HP Utama Pencatat** agar pencatatan lapangan tunggal dan rapi.
3. **Fase 4 — Keliling Melayani Toko (`Scan` 4 Langkah)**: Kru/Bos memindai QR toko (atau ketik kode toko + alasan, atau daftarkan warung baru). Sistem memeriksa apakah toko punya hutang jatuh tempo yang memblokir nota baru. Selanjutnya pilih barang, catat retur BS (jika ada), lalu selesaikan pembayaran dan cetak nota termal / kirim WhatsApp / simpan PDF.
4. **Fase 5 — Kejadian Khusus di Jalan**: Jika butuh pindah muatan antar-mobil (`Pindah Mobil`), barang penyok/rusak di bak mobil (`Rusak di Mobil`), salah ketik jumlah di nota (`Revisi Nota` wajib alasan), bayar tol/bensin (`Biaya Jalan`), atau toko melunasi nota lama (`Tagihan`), semua tercatat otomatis tanpa merusak kas.
5. **Fase 6 — Validasi Transfer & Rekonsiliasi (Bos)**: Bos memeriksa transfer masuk dari toko. Jika ternyata toko sudah terlanjur bayar tunai di jalan (*bentrok bayar*), catatan uang tunai asli tidak dihapus, melainkan kelebihannya dijadikan **Deposit Toko** atau **Pengembalian Tunai** dengan alasan tercatat.
6. **Fase 7 — Catatan Akhir & Tutup/Kunci Trip (Bos)**: Saat perjalanan selesai, Bos membuka **Rekonsiliasi & Tutup Trip** yang merangkum lengkap **Kas Wajib Setor & Transfer**, **Laba/Komisi**, **Total Barang BS** (urut isi kemasan dari terkecil seperti Isi 6/Bal, asal toko & gudang), **Hutang Tiap Toko**, dan **Sisa Barang yang Tidak Keluar** (siap ekspor **PDF Laporan Akhir Trip**), lalu mengunci perjalanan agar data historis tidak bisa diubah lagi selamanya.

---

## Bagian B — Penjelasan Profesional (Software Engineering)

### 1. Masalah Arsitektur & Tujuan Sistem
Sistem distribusi CV Madi Jaya memodelkan domain *multi-vehicle mobile convoy sales* dengan kondisi jaringan intermiten. Masalah teknis yang diselesaikan meliputi:
- **Split-brain & double-selling offline**: dicegah melalui pola **Single Primary Writer** berbasis `trips.primary_device_id` dan header HTTP `X-Device-Id` (`TC-24`).
- **Mutation Drift pada stok & kas**: dicegah dengan *append-only stock ledger* (`stock_mutations`) dan perhitungan moneter integer `BIGINT` Rupiah (tanpa *floating point*) + pembulatan setengah naik (`round half up`) untuk Moving Average Cost (HPP).
- **Kebocoran informasi finansial sensitif (RBAC)**: ditegakkan pada dua lapisan (*defense in depth*) — guard rute & widget di Flutter (`AppRoutes.bosOnlyPrefixes`) dan middleware + serializer API di Laravel (`EnsureRole`, `ProductResource`, `InvoiceResource`, `FinanceController::tripSummary`).

### 2. Ruang Lingkup & Batas Arsitektur
| Komponen | Dalam Ruang Lingkup | Di Luar Ruang Lingkup (*Strictly Excluded*) |
| :--- | :--- | :--- |
| **Platform** | Aplikasi Android Offline-First (`mobile/`) + Preview Chrome Web + REST API Pusat (`backend/`) | Portal Web Dashboard wajib, Marketplace / Lelang |
| **Operasional** | Konvoi multi-mobil, alokasi stok berurutan, POS 4 langkah, BS, piutang, revisi ber-audit, buku kas | GPS *route optimization*, AI *demand forecasting* |
| **Pembantu Input** | On-device Google ML Kit Text Recognition v2 + Kamus Alias + Levenshtein (`OcrMatchingService`) | Training/custom model OCR berbasis cloud |
| **Keuangan** | `Kas Wajib Setor`, HPP bergerak per `(product_id, vehicle_id)`, Laba/Komisi per trip, Rekonsiliasi BS gudang | Akuntansi perusahaan penuh (Neraca, Buku Besar Umum, Pajak) |
| **Aktor** | 2 peran terautentikasi (`bos`, `kru`); Toko & Gudang hanya sebagai entitas data | Akun login mandiri untuk Pemilik Toko / Admin Gudang |

### 3. Spesifikasi Navigasi & Tata Letak Adaptif (`AppShell` & `app_router.dart`)
- **Shell Navigation**: Diimplementasikan lewat `StatefulShellRoute.indexedStack` (`mobile/lib/core/router/app_router.dart`) dengan **5 branch seragam**:
  - Branch `0`: `/beranda` (`HomeScreen`)
  - Branch `1`: `/stok` (`StockScreen`: tab `Stok Normal` ringkas + sheet Detail & *Mode Penawaran*, `Barang BS`, `Pindah Mobil`)
  - Branch `2`: `/katalog` (`CatalogScreen`: galeri foto produk 2/3/4 kolom selalu aktif walau `currentTrip == null`, filter status bawa & gudang, dialog zoomable `StoreOfferDialog` bebas modal/HPP)
  - Branch `3`: `/transaksi` (`TransactionsScreen`: tab `Riwayat Nota`, `Daftar Toko`, `Tagihan`, + `Transfer` eksklusif Bos via `BankTransferTab`)
  - Branch `4`: `/lainnya` (`MoreScreen`: menu bersama & menu khusus Bos)
  - **Scan QR Action**: Pada HP (`width < 600dp`), `FloatingActionButton.extended` biru kanan bawah (`Scan QR`, tampil di branch operasional `0..3`); pada Tablet (`width >= 600dp`), tombol `Scan` paling atas di `_TabletNavigationRail` — mendorong `/pos/visit` (`PosWizardScreen`) saat `tripPhase == 'active'`, sheet OCR/Manual saat `tripPhase == 'prep' && isBos`, atau Bottom Sheet info saat trip nonaktif / `!isPrimaryWriter`.
- **Adaptivitas HP & Tablet**:
  - Layar sempit (`width < 600dp`): 5 Bottom Tabs simetris + Bottom-Right `Scan QR` FAB (`#0F4C81`), konten single-column (`MobileViewportFrame` `430px` pada Chrome Preview).
  - Layar lebar (`width >= 600dp` atau switcher `Tablet (860px)`): `NavigationRail` di kiri dengan tombol `Scan` di atas diikuti 5 menu yang sama, grid 2–3 kolom (`ResponsiveGrid` / `CatalogScreen` 3–4 kolom), serta dialog 2 kolom (`ProductFormSheet`).
- **Collapsible Navigation**: Kontrol sembunyikan menu terpasang langsung di dalam navigasi (`AppShell`: sisi kanan Bottom Navigation Bar pada HP dan bagian bawah `_TabletNavigationRail` pada Tablet) melalui `navHiddenProvider` (`app_session_provider.dart`), dan memunculkan kapsul floating `Tampilkan Menu` sejajar di pojok kanan bawah (HP) atau kiri bawah (Tablet).
- **Route Guards**: `GoRouter.redirect` memeriksa `isAuthenticated`, `AppRoutes.bosOnlyPrefixes` (`/master-data`, `/trip-prep`, `/warehouse-purchase`, `/ocr-purchase`, `/ocr-aliases`, `/bank-validation`, `/trip-closing`, `/backup-restore`), dan `AppRoutes.activeTripPrefixes` (`/pos`, `/stock-transfer`).

### 4. Siklus State Machine Perjalanan (`trips.status`)
```text
[none] --(Bos: POST /api/v1/trips)--> [prep] --(Bos: POST /api/v1/trips/{trip}/activate)--> [active] --(Bos: POST /api/v1/trips/{trip}/close)--> [closed]
```
- **`prep`**: Menginisialisasi `trip_vehicles` (prioritas potong `1..N`), menarik `carry_over` normal sekali dari trip tertutup terakhir (`TC-09`), membolehkan pembelian gudang manual/OCR & edit armada (`VehiclePrioritySheet`), belum membuka POS toko.
- **`active`**: Mengunci `primary_device_id` (`X-Device-Id`), membuka penuh POS 4 langkah, retur BS, transfer antar-mobil (`TC-10`), barang rusak di jalan (`transit_damage`), biaya perjalanan, revisi nota ber-alasan (`TC-14`), dan pelunasan piutang.
- **`closed`**: Menciptakan snapshot permanen `trip_closings` (`TC-20`), menolak mutasi baru pada `trip_id` tersebut (`422 TRIP_CLOSED`), sambil tetap mengizinkan pelunasan piutang/validasi transfer pasca-penutupan pada periode berjalan (`TC-21`).
