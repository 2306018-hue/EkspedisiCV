# 02 — APLIKASI MOBILE & WEB PREVIEW (`mobile/`)

> **Dokumen ini menjelaskan**: Bagaimana aplikasi Android di HP Bos & Kru bekerja walaupun tanpa sinyal, alur POS 4 langkah, cetak PDF ber-kop CV Madi Jaya, cara kerja OCR & Alokasi Cepat, serta struktur kode Clean Architecture di `mobile/`.

---

## Bagian A — Penjelasan Sederhana (Bahasa Sehari-hari / Orang Awam)

### 1. Mengapa Aplikasi Bisa Jalan Lancar Tanpa Internet (*Offline-First*)?
Di dalam HP masing-masing terpasang "buku catatan pribadi" yang sangat cepat (**SQLite**). Saat mobil masuk ke daerah susah sinyal, semua aktivitas — cek sisa stok, pindai QR toko, hitung potongan BS, cetak nota termal, hingga catat ongkos bensin — **langsung disimpan aman di buku catatan HP itu juga**.

Setiap transaksi diberi nomor seri unik sendiri, lalu ditumpuk rapi di laci **"Menunggu Sinyal"** (`Tab Lainnya -> Status Kirim & HP Utama`). Begitu HP mendapat sinyal dan terhubung ke server kantor, tumpukan tadi dikirim satu per satu secara otomatis tanpa takut ada nota yang tercatat dobel.

### 2. Pratinjau di Laptop (Google Chrome) Tanpa Merusak Aplikasi Android
Selain berjalan di HP Android sungguhan, aplikasi ini dirancang agar bisa dibuka langsung lewat **Google Chrome** di laptop untuk uji coba dan presentasi:
- Di layar laptop, tampilan dibungkus bingkai menyerupai HP (`430px`) atau bisa diganti dengan 1 klik ke mode **Tablet (`860px`)** untuk membuktikan aplikasi tetap enak dipakai di tablet besar.
- Fitur kamera QR, printer struk Bluetooth, dan kamera scan OCR punya **mode simulasi khusus Chrome** supaya semua alur bisa diuji mulus di laptop tanpa error.

### 3. Alur 4 Langkah Melayani Toko (Tombol Tengah `📷 Scan`)
Agar petugas di lapangan tidak pusing menghadapi formulir panjang sambil berdiri di warung, pelayanan toko dipecah menjadi 4 langkah rapi:
1. **Langkah 1 — Kenali Toko**: Scan stiker QR di toko, atau pilih langsung dari **Daftar Toko Cepat** di bawah kartu Identifikasi / ketik kode secara manual (wajib pilih/isi alasan), atau klik **`+ Toko Baru Cepat`** jika ketemu warung baru. Sistem langsung menampilkan riwayat, saldo deposit (jika punya), serta **blokir merah** jika toko punya hutang jatuh tempo (`TC-11` — hanya Bos yang bisa memberi izin lanjut dengan alasan tercatat). Di sini juga dipilih tujuan kunjungan: *Belanja Baru*, *Bayar Piutang Saja*, atau *Retur BS Saja*. (Pada Tablet lebar `>= 840dp`, info toko & pilihan mode kunjungan tampil 2 kolom berdampingan).
2. **Langkah 2 — Pilih Barang & Ketik Cepat**: Menampilkan daftar barang siap jual beserta sisa stok di mobil. Jika toko tersebut punya **Harga Khusus**, harganya otomatis tampil beserta lencana khusus. Kru tinggal pencet tombol `+`/`-`, ganti satuan `Bal`/`Pak`, atau **mengetuk langsung angka jumlahnya** untuk mengetik cepat pembelian partai besar. Tombol navigasi bawah konsisten `← Kembali` & `Lanjut ke Retur BS →`.
3. **Langkah 3 — Potongan Barang Rusak (Retur BS Isi Kemasan)**: Opsional (langsung tekan `Lanjut Bayar →` jika tidak ada retur BS). Memilih kategori BS berdasarkan isi kemasan per pak (**`BS Isi 1`** Rp2.000/Pak, **`BS Isi 6`** Rp2.500/Pak, **`BS Isi 10`** Rp3.000/Pak — 1 pak isi 1/6/10 biji tetap dihitung 1 pak), jumlah stepper (`- 1 +`), dan melihat langsung pratinjau `-Rp...`. Secara normal potongan BS langsung mengurangi tagihan belanja; namun bila nilai BS lebih besar dari belanja (atau mode *Retur BS Saja*), sistem otomatis menyimpannya sebagai **Deposit Toko** agar tagihan tidak menjadi minus (`TC-16`).
4. **Langkah 4 — Pembayaran, Struk Termal 58mm & PDF**: Menghitung total akhir bersih (tampil 2 kolom pada Tablet lebar `>= 840dp`). Bisa bayar **Tunai** dengan format ribuan otomatis + chip nominal dinamis menyesuaikan total tagihan + **Kembalian** langsung, **Transfer Bank**, atau **Piutang/Tempo**. Setelah disimpan, langsung tampil **Struk Termal 58mm realistis** (kertas putih tepi bawah bergerigi, monospace 32 karakter/baris) siap **Cetak Printer Termal**, **Unduh PDF** (format roll termal 58mm otomatis menyesuaikan tinggi isi tanpa karakter rusak), **Bagikan WA**, atau **Revisi Nota**.

### 4. Pindai Nota Gudang (OCR) & "Alokasi Cepat" Saat Waktu Mepet
Khusus untuk **Bos**, saat kulakan barang di gudang pemasok:
- Bos cukup memfoto nota gudang (atau memilih contoh nota di Simulator Chrome). Aplikasi membaca baris teks nota dan mencocokkannya dengan daftar produk:
  - **Garis Hijau**: Nama barang hampir pasti cocok.
  - **Garis Kuning**: Mirip, Bos perlu melirik/memastikan lagi.
  - **Garis Merah**: Tidak dikenal, Bos wajib memilih produk yang benar atau menghapus baris bukan barang (seperti tulisan "Ongkir" atau "Terima Kasih").
- Begitu Bos membetulkan nama singkatan nota dari gudang tersebut, aplikasi **mengingat singkatan itu khusus untuk gudang itu** (*Kamus Alias*), sehingga kunjungan berikutnya ke gudang yang sama langsung hijau.
- Untuk membagi muatan ke beberapa mobil saat waktu mepet di gudang, Bos punya tombol **Alokasi Cepat**: **Semua ke Mobil Prioritas 1** atau **Bagi Rata ke Semua Mobil Aktif**.

### 5. Foto Produk, Dokumen PDF Resmi & Identitas Khas CV Madi Jaya
- Aplikasi memakai aset logo resmi **Mas Madi Kue / CV Madi Jaya** (`mobile/assets/images/`: `app_icon.png`, `splash_logo.png`, dan logo monokrom `thermal_logo_mono.png` dengan monogram vektor **"MJ"** sebagai cadangan aman) berpadu warna **Biru Industri (`#0F4C81`)** dan aksen gerak konvoi **Oranye Hangat (`#D97706`)** — tampil konsisten di Ikon Aplikasi, Splash Screen, Layar Masuk, Baris Status Atas, Kartu QR Toko, Struk Termal Bluetooth/Chrome, dan Dokumen PDF.
- Bos dapat menambahkan **foto kemasan produk** (opsional) di Data Master Produk walaupun HP sedang tanpa sinyal; foto tampil di daftar Produk, Tab **Stok** (ketuk foto untuk **Mode Penawaran Toko** dengan tampilan gambar besar & harga jual saja), serta Langkah 2 POS untuk memudahkan Kru mengenali barang dan menawarkannya ke pemilik warung.
- Fitur PDF (`Pusat Ekspor PDF` di Tab Transaksi & Rekonsiliasi) dapat mencetak **Nota Penjualan (ukuran struk termal 58mm otomatis mengikuti isi)** serta **Nota Muat Gudang**, **Rekap Transaksi / Muat Barang**, dan **Laporan Akhir Trip (kertas A4)** ber-kop resmi **CV MADI JAYA - Leles, Garut** tanpa karakter simbol rusak.

---

## Bagian B — Penjelasan Profesional (Software Engineering)

### 1. Struktur Proyek (*Feature-First Clean Architecture*)
Seluruh kode Flutter berada di `mobile/lib/` dengan pemisahan ketat antara UI (`presentation`), kontrak & aturan bisnis murni (`domain`), dan akses SQLite/HTTP (`data`):

```text
mobile/lib/
├── main.dart
├── core/
│   ├── database/          # database_service.dart (SQLite v7 + bootstrap sync),
│   │                      # local_schema.dart, seed_service.dart, sync_queue_writer.dart
│   ├── design_system/     # app_tokens.dart, design_system.dart, widgets/
│   │                      # (madi_jaya_logo.dart, product_thumbnail.dart,
│   │                      #  mobile_viewport_frame.dart, responsive_layout.dart,
│   │                      #  sheet_header.dart, sticky_bottom_bar.dart, dll.)
│   ├── hardware/          # hardware_services.dart (QrScannerService, ReceiptPrinterService)
│   │                      # product_photo_helper.dart (_io.dart & _web.dart)
│   ├── network/           # dio_client.dart (Auth Bearer + X-Device-Id interceptor)
│   ├── pdf/               # pdf_export_service.dart, pdf_export_hub_sheet.dart
│   ├── router/            # app_router.dart (GoRouter + RBAC & Trip-phase guards)
│   └── utils/             # cost_math.dart (computeMovingAverageCost round-half-up)
└── features/
    ├── auth/              # login_screen.dart, local_auth_repository.dart (Sanctum + demo fallback)
    ├── cashbook/          # cashbook_screen.dart, local_cashbook_repository.dart
    ├── catalog/           # catalog_screen.dart (Tab Katalog), store_offer_dialog.dart
    ├── finance/           # bank_transfer_tab.dart, trip_closing_screen.dart,
    │                      # sync_device_screen.dart, backup_restore_screen.dart,
    │                      # local_finance_repository.dart, sync_payload_hydrator.dart
    ├── home/              # home_screen.dart
    ├── master_data/       # warehouses_screen.dart, products_screen.dart,
    │                      # product_form_sheet.dart, searchable_product_picker_sheet.dart,
    │                      # bs_categories_screen.dart, vehicles_screen.dart
    ├── more/              # more_screen.dart
    ├── ocr/               # ocr_purchase_screen.dart, ocr_alias_manager_screen.dart,
    │                      # ocr_matching_service.dart, ocr_scanner_*.dart, ocr_multipart_*.dart
    ├── pos/               # pos_wizard_screen.dart, pos_step1_store.dart .. pos_step4_payment.dart,
    │                      # pos_receipt_screen.dart, thermal_receipt_widget.dart,
    │                      # invoice_revision_sheet.dart, pos_receivable_sheet.dart
    ├── shell/             # app_shell.dart, top_status_bar.dart, app_session_provider.dart
    ├── stock/             # stock_screen.dart, stock_transfer_sheet.dart, transit_damage_sheet.dart
    ├── stores/            # store_list_tab.dart, store_detail_screen.dart, store_qr_sheet.dart
    ├── transactions/      # transactions_screen.dart
    ├── trips/             # create_trip_screen.dart, vehicle_priority_sheet.dart
    └── warehouse_purchase/# warehouse_purchase_screen.dart, local_purchase_repository.dart
```

### 2. Teknologi & Pola Rekayasa Utama di `mobile/`
| Lapisan / Paket | Implementasi Nyata | Tujuan Teknis |
| :--- | :--- | :--- |
| **State Management** | `flutter_riverpod` (`^3.5.0`) via `Notifier`, `AsyncNotifier`, dan `FutureProvider` | Memisahkan state bisnis dari widget UI dan memicu pembaruan reaktif lintas-layar lewat `ref.invalidate(...)` setelah mutasi SQLite/API |
| **Routing & RBAC Guard** | `go_router` (`^18.2.0`) di `app_router.dart` | Menerapkan *redirect guard* terpusat berdasarkan `isAuthenticated`, `AppRoutes.bosOnlyPrefixes` (proteksi Bos), dan `AppRoutes.activeTripPrefixes` |
| **Local Storage (SSoT)** | `sqflite` (`^2.4.6`) pada Android & `sqflite_common_ffi_web` (`^1.3.2`) pada Web | Menjamin operasi offline 100% stabil di SQLite v7 (`PRAGMA foreign_keys = ON`, transaksi atomik `db.transaction`, serta migrasi `v1` -> `v7` di `_onUpgrade`) |
| **HTTP Client & Sync** | `dio` (`^5.11.1`) di `dio_client.dart` + `sync_payload_hydrator.dart` | Menyisipkan otomatis header `Authorization: Bearer` dan `X-Device-Id`, serta menghidrasi payload relasional `sync_queue` (beserta `client_uuid` induk & kode master) sebelum `POST /api/v1/sync/push` |
| **OCR & Normalisasi** | `google_mlkit_text_recognition` (`^1.0.3`), `image_picker` (`^1.2.4`), `unorm_dart` (`^0.3.4`) | Pengenalan teks *on-device* di Android tanpa model custom, normalisasi Unicode NFKC, dan *conditional import* agar `dart:io` / ML Kit tidak merusak kompilasi Web |
| **Hardware QR & Termal** | `mobile_scanner` (`^7.5.1`), `print_bluetooth_thermal` (`^1.2.5`), `esc_pos_utils_plus` (`^2.0.4`) | Kamera QR & cetak Bluetooth ESC/POS 58mm/80mm nyata di Android dengan conditional fallback Web (`core/hardware/`) |
| **Dokumen & QR** | `pdf` (`^3.13.1`), `printing` (`^5.15.1`), `qr_flutter` (`^4.1.0`) | Merender PDF invoice/muatan/rekap di Web & Android serta menampilkan kartu QR toko ber-kop resmi |
| **Tipografi & Visual** | `google_fonts` (`Plus Jakarta Sans`) + `FontFeature.tabularFigures()` | Keterbacaan tinggi di bawah sinar matahari (*high-contrast Light Mode*), lebar angka kolom konsisten, target sentuh minimum `48–56dp`, dan pencegahan `RenderFlex overflow` |

### 3. Mekanisme Adapter Multi-Platform (`kIsWeb` & Conditional Import)
Agar kode bisnis tunggal di `domain/` dan `presentation/` tetap berjalan identik di **Android** maupun **Chrome Web Preview**:
1. **Database Web vs Native (`database_service.dart`)**: Saat `kIsWeb == true`, `DatabaseService._open()` mengganti factory ke `databaseFactoryFfiWeb` dengan nama database yang sama (`madi_jaya_ops.db`) sehingga skema `LocalSchema` v7 dan `SeedService` berjalan identik di IndexedDB/WASM browser.
2. **OCR Scanner (`ocr_scanner_service.dart`)**: Memakai `if (dart.library.io) 'ocr_scanner_mlkit.dart'` untuk memanggil `TextRecognizer` Google ML Kit v2 pada Android, dan `'ocr_scanner_web.dart'` (Simulator 3 preset nota + paste teks manual) pada Chrome.
3. **Upload Foto Multipart (`ocr_multipart_helper.dart`)**: Pada Android membaca file foto nyata dengan `MultipartFile.fromFile` (`ocr_multipart_io.dart`); pada Chrome Web mengirim byte gambar PNG valid `nota_ocr_web.png` (`ocr_multipart_web.dart`) agar proses unggah ke `POST /api/v1/ocr/upload-photo` tetap bisa diuji *end-to-end* dengan Laravel.
4. **Auth & Sync Dual-Mode (`local_auth_repository.dart`, `local_finance_repository.dart`, `local_master_repository.dart`)**: Ketika server Laravel (`127.0.0.1:8000` atau `API_BASE_URL`) aktif dan online, login memanggil Sanctum `POST /auth/login` + `GET /master/bootstrap`, dan seluruh mutasi (termasuk CRUD Data Master dari HP Bos) sinkron lewat `POST /sync/push`. Bila server sedang tidak dijalankan saat mode pratinjau offline Chrome, akun demo (`local-token-*`) memproses simulasi *idempotent* lewat `sync_server_receipts` secara transparan.
5. **QR & Printer Bluetooth (`hardware_services.dart`)**: Conditional import memisahkan `qr_scanner_android.dart` (`mobile_scanner` + senter) & `thermal_printer_android.dart` (`print_bluetooth_thermal` + `esc_pos_utils_plus` 58mm/80mm) untuk APK Android, serta `qr_scanner_web.dart` / `thermal_printer_web.dart` agar Chrome Web Preview tetap berjalan bebas error.
6. **Foto Produk Dinamis & Deskripsi Lintas-Platform (`product_photo_helper.dart`, `ProductFormSheet`, `StoreOfferDialog`)**: Foto kemasan produk opsional (`600x600`, kualitas `75`, pilihan eksplisit **Kamera** atau **Galeri**) disimpan lokal ke direktori aplikasi pada Android (`product_photo_io.dart`) atau data URI pada Chrome Web (`product_photo_web.dart`) agar tetap tampil saat offline, disertai kolom `Deskripsi Makanan` (`products.description`), lalu diunggah Bos ke `POST /products/upload-photo` saat online. Widget `ProductThumbnail` menampilkan foto lokal -> `image_url` -> ikon vektor standar di `ProductsScreen`, `CatalogScreen` (galeri 2–4 kolom -> dialog zoomable `StoreOfferDialog`), Detail `StockScreen`, dan `PosStep2Catalog`.
