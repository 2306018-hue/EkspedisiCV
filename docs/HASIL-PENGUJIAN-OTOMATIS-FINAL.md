# LAPORAN HASIL PENGUJIAN OTOMATIS FINAL — CV MADI JAYA

> **Dokumen ini menyajikan bukti eksekusi pengujian otomatis aktual** terhadap seluruh proyek (`backend/` Laravel + MySQL dan `mobile/` Flutter) setelah integrasi aset logo resmi, fitur foto produk dinamis, serta perapian kode dan dokumentasi. Seluruh angka, jumlah model, jumlah endpoint, keluaran test, dan durasi berasal langsung dari eksekusi perintah di lingkungan kerja.

---

## a. Informasi Lingkungan Pengujian
| Komponen | Versi / Spesifikasi Aktual |
| :--- | :--- |
| **Tanggal Eksekusi** | `2026-12-15` (WIB) |
| **Sistem Operasi Host** | Windows (`PowerShell` + Laragon) |
| **PHP** | `PHP 8.4.28 (cli) (ZTS Visual C++ 2022 x64)` |
| **Laravel & Paket Backend** | `Laravel Framework 13.46.0`, `laravel/sanctum v4.5.0`, `phpunit/phpunit 12.5.48` |
| **Database Server** | `MySQL 8.0.30` (`madi_jaya_ops` untuk migrasi/seeder lokal; `madi_jaya_ops_test` di `backend/phpunit.xml` untuk pengujian otomatis) |
| **Flutter SDK** | `Flutter 3.50.1` (`channel stable`, revision `ae9b586f34`) |
| **Dart SDK** | `Dart 3.14.0` (`DevTools 2.61.0`) |

### Pemeriksaan Pra-Syarat Aset & Konfigurasi Mobile (`mobile/`)
1. **Aset Logo di `mobile/assets/images/`**:
   - `app_icon.png` (`464.181 bytes`)
   - `app_icon_foreground.png` (`365.463 bytes`)
   - `splash_logo.png` (`224.718 bytes`)
   - `thermal_logo_mono.png` (`3.893 bytes`)
2. **Registrasi `mobile/pubspec.yaml`**: Terdaftar `assets: - assets/images/`, `flutter_launcher_icons: ^0.14.4`, dan `flutter_native_splash: ^2.4.8`.
3. **Konfigurasi Android**:
   - `mobile/android/app/src/main/AndroidManifest.xml`: `INTERNET`, `CAMERA`, `BLUETOOTH` (`maxSdkVersion="30"`), `BLUETOOTH_ADMIN` (`maxSdkVersion="30"`), `ACCESS_FINE_LOCATION` (`maxSdkVersion="30"`), `BLUETOOTH_SCAN` (`usesPermissionFlags="neverForLocation"`), `BLUETOOTH_CONNECT`, `<uses-feature android:name="android.hardware.camera" android:required="false" />`, dan `usesCleartextTraffic="true"`.
   - `mobile/android/app/build.gradle.kts`: `minSdk = maxOf(flutter.minSdkVersion, 23)`.

---

## b. Tabel Ringkasan Hasil Seluruh Perintah Verifikasi

| Area | Perintah Verifikasi | Hasil Aktual | Jumlah Test / Assertions | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Backend DB & Seeder** | `php artisan migrate:fresh --seed --no-interaction` | 9 migrasi berjalan bersih (termasuk `add_image_path` & `add_description_to_products_table`) + `DatabaseSeeder` selesai (`exit code 0`) | — | **LULUS** |
| **Backend Arsitektur & Route** | `php artisan route:list --path=api/v1` + cek `backend/app/Models/*.php` | Terdaftar **59 endpoint** `/api/v1` aktif dan **27 model Eloquent** (`exit code 0`) | — | **LULUS** |
| **Backend Feature/API Test** | `php artisan test` *(DB `madi_jaya_ops_test`)* | Seluruh pengujian fitur & unit PHPUnit selesai dalam `3874 ms` (`exit code 0`) | **6 tests (6 passed, 0 failed), 67 assertions** | **LULUS** |
| **Mobile Dependencies** | `flutter pub get` | `Got dependencies!` (`exit code 0`) | — | **LULUS** |
| **Mobile Static Analysis** | `flutter analyze --no-fatal-infos` | **0 error, 0 warning**; tercatat **73 `info`** (notice `deprecated_member_use` SDK `package:flutter/material.dart` & saran ringan `use_null_aware_elements`) dalam `3.5s` (`exit code 0`) | — | **LULUS** |
| **Mobile Unit & Widget Test** | `flutter test` | Seluruh test di `domain_math_and_invariants_test.dart` (`5`), `ocr_matching_service_test.dart` (`6`), dan `responsive_and_rbac_widget_test.dart` (`2`) lulus (`exit code 0`) | **13 tests (13 passed, 0 failed)** | **LULUS** |
| **Mobile Chrome Web Build** | `flutter build web --no-wasm-dry-run` | `√ Built build\web` dalam `43.1s` (`exit code 0`) | — | **LULUS** |

---

## c. Rincian Cakupan Pengujian Otomatis & Pemetaan `FR` / `TC`

### 1. Backend Laravel (`backend/tests/` — **6 Tests, 67 Assertions**)
- **Suite `Feature`: [ApiWorkflowTest.php](file:///d:/.MyProject/ngampasv2/backend/tests/Feature/ApiWorkflowTest.php) (`4` test workflow terpadu)**
  1. `test_rbac_kru_cannot_access_bos_endpoints_and_modal_is_stripped`
     - Menguji `POST /api/v1/auth/login`, header `X-RateLimit-Limit: 10`, stripping field `default_modal_pak` pada `GET /api/v1/master/bootstrap` sambil memverifikasi `description` makanan tersedia untuk peran `kru`, serta penolakan `403 FORBIDDEN_ROLE` saat `kru` mengakses route Bos (`/warehouses`, `/bank-transfers`).
     - **Pemetaan**: `FR-AUTH`, `FR-RBAC`, `TC-01`.
  2. `test_trip_sequential_deduction_idempotency_and_primary_writer_guard`
     - Menguji pembuatan trip + alokasi 2 armada (`5` Pak di Mobil 1, `10` Pak di Mobil 2), penolakan `409 PRIMARY_WRITER_CONFLICT` saat `X-Device-Id` tidak sah, rollback `DB::transaction` pada `INSUFFICIENT_FLEET_STOCK` (`422`), pemotongan berurutan lintas mobil (`8` Pak -> `5` dari Mobil 1 + `3` dari Mobil 2) dengan `unit_cost_pak` tersembunyi untuk `kru`, serta `Idempotency-Key` menghasilkan `"idempotent_replay": true` tanpa duplikasi `invoices`.
     - **Pemetaan**: `FR-TR-01`, `FR-TR-02`, `FR-POS-02`, `TC-01`, `TC-09`, `TC-12`, `TC-23`, `TC-24`.
  3. `test_ocr_photo_gate_trip_close_lock_and_post_closing_settlement`
     - Menguji penolakan aktivasi perjalanan kosong `0 Pak` (`422 EMPTY_TRIP_STOCK`), penolakan `/api/v1/ocr/finalize` (`422`) tanpa foto terunggah, unggah foto ke `POST /api/v1/ocr/upload-photo` diikuti finalisasi OCR sukses, nota piutang, penutupan trip (`POST /api/v1/trips/{trip}/close`), penolakan mutasi baru pada trip tertutup (`422 TRIP_NOT_ACTIVE`), pembukaan Trip 2 beserta `carry_over` otomatis, sinkronisasi batch `/api/v1/sync/push` memakai `trip_client_uuid` & `invoice_client_uuid` untuk pelunasan piutang Trip 1 tanpa mengubah angka `trip_closings.kas_wajib_setor` Trip 1, serta sync CRUD Data Master (`vehicles`) hanya boleh oleh `bos` dan ditolak untuk `kru`.
     - **Pemetaan**: `FR-WH-02`, `FR-TR-01`, `FR-AR-01`, `FR-FIN-02`, `FR-FIN-03`, `TC-09`, `TC-20`, `TC-21`, `TC-23`, `TC-25`.
  4. `test_bos_uploads_product_photo_visible_to_kru_and_kru_upload_forbidden`
     - Menguji unggah foto produk oleh `bos` ke `POST /api/v1/products/upload-photo` (penyimpanan ke disk `public`, pembaruan `products.image_path`), verifikasi `image_url` muncul di `GET /api/v1/master/bootstrap` untuk akun `kru` tanpa membocorkan `default_modal_pak`, serta penolakan `403 FORBIDDEN_ROLE` saat `kru` mencoba mengunggah foto produk.
     - **Pemetaan**: `FR-MD-01`, `FR-RBAC`, `TC-01`.
- **Suite `Feature` & `Unit` Bawaan Laravel (`2` test)**:
  - `Tests\Feature\ExampleTest::test_the_application_returns_a_successful_response` (`GET /` mengembalikan `200`).
  - `Tests\Unit\ExampleTest::test_that_true_is_true`.

### 2. Mobile Flutter (`mobile/test/` — **13 Unit & Widget Tests**)
1. **[domain_math_and_invariants_test.dart](file:///d:/.MyProject/ngampasv2/mobile/test/domain_math_and_invariants_test.dart) (`5` test)**
   - Konversi kemasan `Q = (B * r_bal) + (D * r_dus) + P` dan subtotal biaya (`FR-WH-01`).
   - Rumus *Moving Average HPP* (*round half up* pada `.5`, stok awal `0`, penambahan `0`, dan HPP bawaan transfer antar-mobil) (`FR-TR-03`, `TC-10`).
   - `ProductEntity.fromMap(..., includeModal: false/true)` memastikan `default_modal_pak` null untuk `kru` (`TC-01`).
   - Simulasi alokasi potong stok sekuensial lintas mobil sesuai urutan prioritas Bos (`TC-09`).
   - Rumus retur BS melebihi total belanja -> `netPayable = 0` dan kelebihan menjadi Deposit Toko (`TC-16`), serta `Kas Wajib Setor = openingCash + T_baru + T_lama - E` (`TC-18`).
2. **[ocr_matching_service_test.dart](file:///d:/.MyProject/ngampasv2/mobile/test/ocr_matching_service_test.dart) (`6` test)**
   - Normalisasi Unicode NFKC + *full casefold* (`ß -> ss`) + collapse whitespace (`FR-WH-02`).
   - Perhitungan jarak *Levenshtein* berbasis karakter scalar Unicode (`Runes`) dan pemotongan (*truncate*) 2 angka desimal.
   - Verifikasi ambang pita warna: Hijau (`>= 80.0%`), Kuning (`50.0% – < 80.0%`), Merah (`< 50.0%`).
   - Perbedaan output Konfigurasi A (*Exact*), Konfigurasi B (*Levenshtein* tanpa alias), dan Konfigurasi C (*Alias Gudang + Levenshtein*) (`100.0%` dengan `matchedByAlias: true`).
   - Skor `< 50%` mengembalikan `matchedProductId = null` (tidak menebak produk acak).
   - Parsing teks nota multi-baris menjadi daftar `OcrVerificationLine` lengkap (`qty`, `unit`, `unitCostPak`, `band`).
3. **[responsive_and_rbac_widget_test.dart](file:///d:/.MyProject/ngampasv2/mobile/test/responsive_and_rbac_widget_test.dart) (`2` widget test)**
   - Memverifikasi navigasi **5 tab seragam** (`Beranda`, `Stok`, `Katalog`, `Transaksi`, `Lainnya`) pada layar HP (`390x844` + `Scan QR` FAB kanan bawah tanpa `NavigationRail`) maupun Tablet (`1024x768` + `NavigationRail`), aksesibilitas `Tab Katalog` saat belum ada trip (`currentTrip == null`), dan 0 exception layout (`RenderFlex overflow` / `sliver_multi_box_adaptor`).
   - Memverifikasi isolasi RBAC peran `kru` pada `CatalogScreen`, `StoreOfferDialog` (`Mode Penawaran Toko`), dan `StockScreen` ringkas (tombol `+ Produk`, `Modal`, dan `HPP` tersembunyi 100%).

---

## d. Daftar Temuan & Perbaikan Selama Pengujian Ulang Final
- **Temuan compile-time cepat teratasi**: Pada integrasi `StoreOfferDialog`, import `stock_entities.dart` (`formatPakWithBal`) awalnya belum ditambahkan sehingga `flutter analyze` menangkap 1 error; langsung diperbaiki dan diuji ulang hingga **0 error, 0 warning** (`flutter analyze --no-fatal-infos`: `73 info` non-fatal SDK Flutter `v3.50.1`), `php artisan test`: `0 failed` (`3874 ms`), `flutter test`: `13 passed, 0 failed`, dan `flutter build web --no-wasm-dry-run`: `43.1s`.

---

## e. Batasan Kejujuran Pengujian (*Automated vs Manual / Lapangan*)

Agar laporan objektif dan dapat dipertanggungjawabkan secara akademik pada sidang Capstone, berikut pemisahan tegas cakupan pengujian:

### Sudah Tervalidasi Secara Otomatis (Oleh Mesin)
1. Integritas migrasi skema MySQL (`9` migrasi, termasuk `products.description`), `DatabaseSeeder`, **27 model Eloquent**, dan **59 endpoint `/api/v1`**.
2. Keamanan RBAC `Bos` vs `Kru` (`403 FORBIDDEN_ROLE`, stripping `default_modal_pak`/`unit_cost_pak`, dan visibilitas `image_url` foto produk ke `kru`), *rate limiting* login (`throttle:10,1`), rollback atomik `DB::transaction`, `Idempotency-Key` anti-duplikat (`TC-23`), kunci perangkat utama `X-Device-Id` (`409` `TC-24`), gerbang arsip foto OCR `TC-25`, kunci trip tertutup `422` (`TC-20`), pelunasan pasca-tutup (`TC-21`), dan sync Data Master via `/sync/push`.
3. Ketepatan matematis inti di Flutter: konversi `Pak`, *Moving Average HPP* (*round half up*), deduksi sekuensial lintas mobil (`TC-09`), rumus BS ke Deposit (`TC-16`), `Kas Wajib Setor` (`TC-18`), normalisasi NFKC + *Levenshtein* + pemisahan Konfigurasi A/B/C OCR, serta kompilasi bersih `flutter build web --no-wasm-dry-run`.

### Masih Wajib Diuji Manual / Pada Perangkat & Mitra Asli
1. **Perangkat Android Fisik (`hardware` nyata)**: Pemindaian stiker QR kamera (`mobile_scanner`), pemotretan & pengenalan teks **Google ML Kit OCR v2** pada kondisi pencahayaan lapangan, pengunggahan foto produk dari kamera/galeri HP ke server Wi-Fi PC lokal, dan koneksi/cetak **Printer Termal Bluetooth (58mm/80mm)** termasuk uji simulasi printer gagal (`TC-13`) + fallback WA/PDF.
2. **Evaluasi Akurasi OCR Mitra (`CER` & `IMA >= 80%`)**: Menghitung *Character Error Rate* dan *Item Mapping Accuracy* menggunakan sampel **nota kertas asli** milik pemasok CV Madi Jaya pada Konfigurasi A, B, dan C melalui fitur *Simulasi Evaluasi A/B/C* (`OcrAliasManagerScreen`).
3. **Metrik Operasional & Uji Kegunaan Lapangan**: Pengukuran durasi pelayanan toko nyata (`started_at` s.d. `ended_at`, target `< 20 menit` terpisah dari `printed_at`), uji lengkap **Black-Box `TC-01`–`TC-26`** pada UI Android/Chrome (termasuk *Backup/Restore* `TC-26`, bentrok transfer `TC-22`, revisi nota `TC-14`, dan blokir tunggakan `TC-11`), serta kuesioner **SUS (*System Usability Scale*, target `>= 70`)** dan **UAT** bersama **Bos** dan **Kru CV Madi Jaya**.
