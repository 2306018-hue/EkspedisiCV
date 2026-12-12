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

### 5. Peta 5 Navigasi Utama di Aplikasi
Tampilan bawah HP dibuat sederhana dengan **4 Tab + 1 Tombol Bulat Scan di Tengah**, ditambah 1 baris status tipis di paling atas layar:
`[ Beranda ]   [ Stok ]   (( 📷 Scan ))   [ Transaksi ]   [ Lainnya ]`

- **Baris Status Paling Atas (*Top Status Bar*)**: Selalu terlihat di atas layar, berisi logo kecil **MJ**, status perjalanan saat ini (`Persiapan` / `Trip Aktif • X Mobil`), status koneksi (`Tersimpan` / `Menunggu Sinyal` / `Gagal`), dan status HP (`HP Utama • Bos/Kru` atau `Mode Lihat`), plus **tombol kecil untuk menyembunyikan menu bawah** jika Bos/Kru butuh layar yang lebih lega (muncul tombol kapsul `Tampilkan Menu` di pojok kanan bawah untuk memunculkannya lagi).
1. **Tab `Beranda` (Pusat Aksi Hari Ini)**:
   - Jika belum ada perjalanan (Bos): tombol **Buat Perjalanan Baru**.
   - Jika masih Persiapan (Bos): daftar ceklis persiapan (Stok Sisa Kemarin, Beli Gudang Manual/OCR, Cek Muatan & Prioritas Mobil) + tombol **Mulai Perjalanan**.
   - Jika Trip Aktif (Bos & Kru): kartu perjalanan aktif + 3 pintasan cepat jalan (**Pindah Mobil**, **Biaya Jalan**, **Rusak di Mobil**); khusus Bos ditambah tombol **Rekonsiliasi & Tutup Trip**.
   - Angka ringkasan di bawahnya otomatis menyesuaikan peran (Kru tidak melihat kolom laba/kas wajib setor rahasia Bos).
2. **Tab `Stok` (Muatan Armada)**:
   - `Stok Normal`: daftar barang, foto kemasan, harga jual, dan sisa stok masing-masing mobil (dalam Bal & Pak). **Ketuk foto produk** untuk membuka pratinjau besar (**Mode Penawaran Toko**) saat menunjukkan barang ke pemilik warung tanpa membuka info modal. Khusus Bos ada tombol atur **Urutan Potong Mobil** dan info modal barang.
   - `Barang BS`: daftar barang BS yang dibawa pulang, otomatis dikelompokkan per Gudang Pemasok dan Kategori BS agar mudah ditebus nanti.
   - `Pindah Mobil`: riwayat perpindahan barang antar-mobil + tombol `+ Pindah Barang`.
3. **Tombol Bulat Tengah `(( 📷 Scan ))`**:
   - Jika Trip sudah **Aktif**: langsung membuka alur 4 langkah melayani toko (Scan QR -> Keranjang -> Retur BS -> Bayar & Nota).
   - Jika Trip masih **Persiapan** (khusus Bos): langsung menawarkan pintasan **Pindai Nota Gudang (OCR)** atau **Input Manual**.
   - Jika **Belum Ada Trip**: memunculkan pengingat ramah untuk memulai perjalanan terlebih dahulu.
4. **Tab `Transaksi` (Urusan Pelanggan & Toko)**:
   - `Riwayat Nota`: daftar semua nota perjalanan aktif, cetak ulang, bagikan WhatsApp, ekspor PDF, atau revisi nota ber-alasan.
   - `Daftar Toko`: buku alamat semua toko/warung, pencarian cepat, cetak/lihat kartu QR toko ber-kop **CV MADI JAYA**, tombol cepat **Layani Toko Ini**, dan halaman **Detail Toko** lengkap (riwayat transaksi, hutang, BS/deposit jika ada, serta harga khusus).
   - `Tagihan`: daftar tagihan belum lunas urut dari yang paling dekat atau lewat jatuh tempo, siap terima bayar tunai/transfer.
   - `Transfer` *(Khusus Bos)*: daftar pembayaran transfer dari toko yang menunggu dicek mutasi rekening dan disetujui/ditolak Bos.
5. **Tab `Lainnya` (Keuangan, Pengaturan & Data Master)**:
   - Untuk **Bos & Kru**: `Buku Kas & Biaya Jalan`, `Status Kirim & HP Utama`, dan `Akun & Keluar`.
   - Khusus **Bos**: `Data Master` (Gudang, Produk + Foto Opsional, Kategori BS, Armada), `Pembelian Gudang & Kamus Alias`, `Rekonsiliasi & Tutup Trip`, dan `Cadangan & Pemulihan`.

### 6. Alur Lengkap 7 Fase Perjalanan Distribusi
1. **Fase 1 — Buat Perjalanan Baru (Bos)**: Bos memilih armada mobil yang berangkat hari ini, menentukan urutan mobil mana yang stoknya dipotong lebih dulu, dan mengisi uang jalan awal (jika ada). Sistem otomatis memindahkan sisa stok bagus dari trip kemarin sebagai modal muatan hari ini.
2. **Fase 2 — Muat Barang & Penebusan BS di Gudang (Bos)**: Bos membeli barang baru di gudang pemasok (ketik manual atau scan foto nota lewat OCR). Jika ada tagihan lama di gudang tersebut, sistem memperingatkan Bos lebih dulu. Bos juga bisa menebus barang BS trip kemarin ke gudang asal.
3. **Fase 3 — Mulai Perjalanan Aktif (Bos -> Lapangan)**: Bos menekan tombol **Mulai Perjalanan**. Perangkat tersebut terkunci menjadi **HP Utama Pencatat** agar pencatatan lapangan tunggal dan rapi.
4. **Fase 4 — Keliling Melayani Toko (`Scan` 4 Langkah)**: Kru/Bos memindai QR toko (atau ketik kode toko + alasan, atau daftarkan warung baru). Sistem memeriksa apakah toko punya hutang jatuh tempo yang memblokir nota baru. Selanjutnya pilih barang, catat retur BS (jika ada), lalu selesaikan pembayaran dan cetak nota termal / kirim WhatsApp / simpan PDF.
5. **Fase 5 — Kejadian Khusus di Jalan**: Jika butuh pindah muatan antar-mobil (`Pindah Mobil`), barang penyok/rusak di bak mobil (`Rusak di Mobil`), salah ketik jumlah di nota (`Revisi Nota` wajib alasan), bayar tol/bensin (`Biaya Jalan`), atau toko melunasi nota lama (`Tagihan`), semua tercatat otomatis tanpa merusak kas.
6. **Fase 6 — Validasi Transfer & Rekonsiliasi (Bos)**: Bos memeriksa transfer masuk dari toko. Jika ternyata toko sudah terlanjur bayar tunai di jalan (*bentrok bayar*), catatan uang tunai asli tidak dihapus, melainkan kelebihannya dijadikan **Deposit Toko** atau **Pengembalian Tunai** dengan alasan tercatat.
7. **Fase 7 — Tutup & Kunci Trip (Bos)**: Bos melihat **Kas Wajib Setor**, **Laba Kotor/Bersih**, memasukkan **Komisi Kru** (dibayar Bos dari luar uang kas mobil), lalu mengunci perjalanan agar data historis tidak bisa diubah lagi selamanya.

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
- **Shell Navigation**: Diimplementasikan lewat `StatefulShellRoute.indexedStack` (`mobile/lib/core/router/app_router.dart`) dengan 4 branch:
  - Branch `0`: `/beranda` (`HomeScreen`)
  - Branch `1`: `/stok` (`StockScreen`: tab `Stok Normal` + thumbnail/dialog *Mode Penawaran Toko* aman Kru, `Barang BS`, `Pindah Mobil`)
  - Center FAB (`FloatingActionButton` pada `AppShell` di `mobile/lib/features/shell/app_shell.dart`): mendorong `/pos/visit` (`PosWizardScreen`) saat `tripPhase == 'active'`, sheet pilihan OCR/Manual saat `tripPhase == 'prep' && isBos`, atau Bottom Sheet informasi saat tidak ada trip aktif / `!isPrimaryWriter`.
  - Branch `2`: `/transaksi` (`TransactionsScreen`: tab `Riwayat Nota`, `Daftar Toko`, `Tagihan`, + `Transfer` eksklusif Bos via `BankTransferTab`)
  - Branch `3`: `/lainnya` (`MoreScreen`: menu bersama & menu khusus Bos)
- **Adaptivitas HP & Tablet**:
  - Layar sempit (`width < 600dp`): Bottom Navigation Bar + Center FAB (`#0F4C81`), konten single-column (`MobileViewportFrame` `430px` pada Chrome Preview).
  - Layar lebar (`width >= 600dp` atau switcher `Tablet (840px)`): `NavigationRail` di kiri dengan tombol `Scan` menonjol, serta grid 2 kolom (`ResponsiveGrid`).
- **Collapsible Navigation**: `TopStatusBar` menyediakan kontrol toggle pada `bottomNavVisibleProvider` (`app_session_provider.dart`) yang menyembunyikan/menampilkan navigasi bawah atau rel kiri serta memunculkan kapsul floating `Tampilkan Menu`.
- **Route Guards**: `GoRouter.redirect` memeriksa `isAuthenticated`, `AppRoutes.bosOnlyPrefixes` (`/master-data`, `/trip-prep`, `/warehouse-purchase`, `/ocr-purchase`, `/ocr-aliases`, `/bank-validation`, `/trip-closing`, `/backup-restore`), dan `AppRoutes.activeTripPrefixes` (`/pos`, `/stock-transfer`).

### 4. Siklus State Machine Perjalanan (`trips.status`)
```text
[none] --(Bos: POST /api/v1/trips)--> [prep] --(Bos: POST /api/v1/trips/{trip}/activate)--> [active] --(Bos: POST /api/v1/trips/{trip}/close)--> [closed]
```
- **`prep`**: Menginisialisasi `trip_vehicles` (prioritas potong `1..N`), menarik `carry_over` normal sekali dari trip tertutup terakhir (`TC-09`), membolehkan pembelian gudang manual/OCR & edit armada (`VehiclePrioritySheet`), belum membuka POS toko.
- **`active`**: Mengunci `primary_device_id` (`X-Device-Id`), membuka penuh POS 4 langkah, retur BS, transfer antar-mobil (`TC-10`), barang rusak di jalan (`transit_damage`), biaya perjalanan, revisi nota ber-alasan (`TC-14`), dan pelunasan piutang.
- **`closed`**: Menciptakan snapshot permanen `trip_closings` (`TC-20`), menolak mutasi baru pada `trip_id` tersebut (`422 TRIP_CLOSED`), sambil tetap mengizinkan pelunasan piutang/validasi transfer pasca-penutupan pada periode berjalan (`TC-21`).
