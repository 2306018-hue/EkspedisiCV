# 06 — PANDUAN INSTALASI & MENJALANKAN SISTEM (`mobile/` & `backend/`)

> **Dokumen ini menjelaskan**: Alat apa saja yang perlu disiapkan, langkah demi langkah menyalakan server kantor (`backend/`) dan aplikasi (`mobile/`) di **Google Chrome** maupun **HP Android fisik**, hingga cara mengatasi kendala instalasi yang nyata terjadi di Windows/Laragon.

---

## Bagian A — Panduan Cepat (Bahasa Sederhana untuk Pemula)

Jika Anda ingin mencoba aplikasi ini di komputer Windows dengan cara paling praktis:
1. **Siapkan Alat Utamanya**:
   - **Laragon** (paket all-in-one yang sudah berisi PHP dan database MySQL untuk menyalakan Server Kantor).
   - **Composer** (pengunduh komponen program Laravel).
   - **Flutter SDK** + **Google Chrome** (untuk menjalankan aplikasi mobile maupun melihat tampilannya langsung di layar laptop).
   - *(Opsional jika ingin pasang langsung di HP)*: **HP Android** + kabel USB / Wi-Fi yang sama dengan laptop.
2. **Nyalakan Server Kantor (`backend/`)**:
   - Buka **Laragon**, klik **Start All** agar database MySQL menyala.
   - Siapkan database bernama `madi_jaya_ops`, lalu jalankan perintah penyiapan tabel & data awal (`php artisan migrate --seed`).
   - Nyalakan server API (`php artisan serve --host=0.0.0.0 --port=8000`).
3. **Jalankan Aplikasi (`mobile/`)**:
   - Buka terminal di folder `mobile/`, unduh paket (`flutter pub get`), lalu ketik **`flutter run -d chrome`**.
   - Aplikasi akan terbuka di Chrome dalam bingkai HP. Masuk memakai akun demo:
     - **Bos**: username `bos`, sandi `bos123`
     - **Kru**: username `kru`, sandi `kru123`

---

## Bagian B — Panduan Teknis Lengkap (Developer & Penguji)

### 1. Prasyarat Lingkungan & Versi
| Komponen | Versi yang Digunakan / Direkomendasikan | Keterangan |
| :--- | :--- | :--- |
| **OS Host** | Windows 10 / 11 (64-bit) | Menggunakan Laragon & PowerShell / Terminal |
| **Laragon** | Laragon 6 Full | Berisi Apache/Nginx, PHP, dan MySQL |
| **PHP** | **PHP 8.3+ / PHP 8.4 Thread Safe (TS)** | Terverifikasi berjalan di `D:\.MyProject\laragon\bin\php\php-8.3\php.exe` (PHP `8.4.28`) |
| **Composer** | **Composer 2.11+** | Diperlukan Laravel 13 (`laravel/framework ^13.17`, `laravel/sanctum ^4.0`) |
| **MySQL** | **MySQL 8.0.30** | Database `madi_jaya_ops` (`utf8mb4_unicode_ci`) |
| **Flutter SDK** | **Flutter (Dart SDK `^3.14.0`)** | Pastikan Chrome terdeteksi oleh `flutter devices` |
| **Browser** | **Google Chrome** terbaru | Untuk Chrome Web Preview (`sqflite_common_ffi_web`) |
| **Android Tools** | **Android SDK Command-Line Tools** + HP Android fisik (Developer Options & USB Debugging aktif) | Dibutuhkan untuk `flutter build apk --release` atau `flutter run -d <device_id>` |

---

### 2. Instalasi & Menjalankan Server Pusat (`backend/`)

Masuk ke folder `backend/` dari terminal (PowerShell):

```powershell
Set-Location d:\.MyProject\ngampasv2\backend
```

1. **Pastikan MySQL di Laragon berjalan**, lalu buat database `madi_jaya_ops`:
   ```powershell
   mysql -u root -e "CREATE DATABASE IF NOT EXISTS madi_jaya_ops CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
   ```
2. **Pasang dependensi PHP Laravel**:
   ```powershell
   composer install
   ```
3. **Siapkan `.env` & App Key** *(salin dari `.env.example` jika `.env` belum ada)*:
   ```powershell
   Copy-Item .env.example .env -ErrorAction SilentlyContinue
   php artisan key:generate
   ```
   Pastikan baris database di `backend/.env` berisi:
   ```env
   APP_NAME="CV Madi Jaya Ops"
   DB_CONNECTION=mysql
   DB_HOST=127.0.0.1
   DB_PORT=3306
   DB_DATABASE=madi_jaya_ops
   DB_USERNAME=root
   DB_PASSWORD=
   ```
4. **Buat tautan penyimpanan foto nota OCR & foto produk (`public/storage` -> `storage/app/public`)**:
   ```powershell
   php artisan storage:link
   ```
   *(Symlink ini wajib ada agar arsip foto nota OCR di `ocr_receipts/` dan foto kemasan produk di `products/` dapat diakses via `image_url`.)*
5. **Jalankan seluruh migrasi MySQL dan seeder awal**:
   ```powershell
   php artisan migrate --seed
   ```
   *(Untuk mengulang database dari kondisi bersih: `php artisan migrate:fresh --seed`.)*
6. **Jalankan server API Laravel** (mengikat `0.0.0.0` agar bisa diakses oleh Chrome lokal `127.0.0.1` maupun HP Android dalam 1 jaringan Wi-Fi):
   ```powershell
   php artisan serve --host=0.0.0.0 --port=8000
   ```
   Cek kesehatan API melalui browser atau PowerShell ke `http://127.0.0.1:8000/api/v1/health`.

#### Akun Login Hasil Seeder (`DatabaseSeeder.php`)
| Peran | Username | Password | Hak Akses |
| :--- | :--- | :--- | :--- |
| **Bos (Manajer)** | `bos` | `bos123` | Akses penuh (Master, HPP/Modal, Laba, Komisi, OCR, Alias, Validasi Transfer, Tutup Trip, Handover, Backup/Restore) |
| **Kru (Lapangan)** | `kru` | `kru123` | Operasional lapangan (Stok tanpa modal, POS 4 langkah, BS, Tagihan, Revisi aktif, Pindah Mobil, Biaya Jalan, Rusak di Mobil) |

---

### 3. Instalasi & Menjalankan Aplikasi (`mobile/`)

Masuk ke folder `mobile/`:

```powershell
Set-Location d:\.MyProject\ngampasv2\mobile
flutter pub get
```

#### A. Menjalankan di Chrome Web Preview
`DioClient` (`mobile/lib/core/network/dio_client.dart`) secara bawaan mengarah ke `http://127.0.0.1:8000/api/v1`. Jalankan langsung:
```powershell
flutter run -d chrome
```
Atau tentukan URL API secara eksplisit:
```powershell
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```
- Aplikasi otomatis dibungkus `MobileViewportFrame` dengan switcher ukuran **`HP (430px)`** dan **`Tablet (860px)`**.
- Jika server Laravel belum dijalankan saat presentasi offline di Chrome, akun demo `bos`/`bos123` dan `kru`/`kru123` tetap bisa masuk via fallback lokal (`local-token-*`). Saat server Laravel berjalan di port `8000`, login otomatis memakai token **Sanctum** nyata dan menjalankan `/api/v1/master/bootstrap`, `/api/v1/sync/push`, serta `/api/v1/ocr/upload-photo`.

#### B. Menjalankan di HP Android Fisik (Jaringan Wi-Fi Lokal yang Sama)
> **Penting**: Di HP Android fisik, alamat `127.0.0.1` merujuk ke HP itu sendiri, **bukan** ke laptop server!
1. Cek IP Wi-Fi laptop Windows Anda dengan perintah:
   ```powershell
   ipconfig
   ```
   Contoh hasil *Wireless LAN adapter Wi-Fi IPv4 Address*: `192.168.1.25`.
2. Pastikan server Laravel dijalankan dengan `--host=0.0.0.0 --port=8000`.
3. Hubungkan HP Android via kabel USB (USB Debugging aktif), cek ID perangkat dengan `flutter devices`, lalu jalankan:
   ```powershell
   flutter run -d <ID_PERANGKAT_ANDROID> --dart-define=API_BASE_URL=http://192.168.1.25:8000/api/v1
   ```
   *(Jika memakai Emulator Android standar, gunakan `http://10.0.2.2:8000/api/v1`.)*

#### C. Build File Installer Android (`APK Release`) & Aset Logo
Aset logo resmi (`mobile/assets/images/`: `app_icon.png`, `app_icon_foreground.png`, `splash_logo.png`, `thermal_logo_mono.png`) sudah terintegrasi ke Android Launcher Icon (`flutter_launcher_icons`), Splash Screen Android 12+ & Web (`flutter_native_splash`), kop PDF, dan printer termal ESC/POS. Untuk menghasilkan file `.apk` siap pasang di HP konvoi CV Madi Jaya:
```powershell
flutter build apk --release --dart-define=API_BASE_URL=http://192.168.1.25:8000/api/v1
```
Hasil file berada di `mobile/build/app/outputs/flutter-apk/app-release.apk`. *(Untuk verifikasi kompilasi Chrome Web Preview secara statis, gunakan `flutter build web --no-wasm-dry-run`.)*

---

### 4. Panduan Troubleshooting Masalah Nyata

#### 1. Error `nghttp2.dll` / Apache Gagal Start di Laragon Saat Upgrade PHP 8.3/8.4
- **Gejala**: Saat mengganti versi PHP di Laragon ke PHP 8.3/8.4 Thread Safe, Apache Laragon memunculkan pesan gagal memuat `mod_php` atau missing `nghttp2.dll`.
- **Solusi**:
  1. Salin file `nghttp2.dll` dari folder `laragon\bin\php\php-8.x\` ke folder `laragon\bin\apache\httpd-2.4.x\bin\` (atau pastikan folder PHP yang dipakai berjenis **Thread Safe / TS** untuk Apache `mod_php`, bukan NTS).
  2. Jika hanya memakai `php artisan serve --port=8000` (seperti setup proyek ini) dan layanan **MySQL** Laragon sudah menyala, Apache tidak wajib dijalankan agar API Laravel tetap berjalan normal.

#### 2. Error Composer Jadul / Versi Paket Laravel 13 Tidak Cocok
- **Gejala**: `composer create-project` atau `composer install` gagal menyelesaikan dependensi Laravel 13 karena versi Composer lama atau `PATH` masih menunjuk PHP versi lama.
- **Solusi**:
  ```powershell
  composer self-update --2
  php -v
  composer clear-cache
  composer install
  ```
  Pastikan `php -v` di terminal aktif menunjukkan **PHP 8.3 atau 8.4** (di Laragon: klik kanan ikon Laragon -> *Tools -> Path -> Add Laragon to Path*, lalu buka terminal baru).

#### 3. Error Koneksi / CORS Saat Akses API dari Chrome Web Preview
- **Gejala**: Login atau sinkronisasi di Chrome Web Preview ditolak browser dengan error CORS / `XMLHttpRequest error`.
- **Solusi**:
  1. Pastikan server berjalan di `http://127.0.0.1:8000` (konsisten antara `--dart-define=API_BASE_URL` dan alamat browser; jangan mencampur `localhost` dengan `127.0.0.1` bila tidak perlu).
  2. Periksa `backend/config/cors.php` sudah memuat `'paths' => ['api/*', 'sanctum/csrf-cookie']`, `'allowed_origins' => ['*']`, dan `'allowed_headers' => ['*']`.
  3. Setelah mengubah `.env` atau config Laravel, jalankan:
     ```powershell
     php artisan config:clear
     ```

#### 4. HP Android Fisik Timeout Saat Menghubungi Server Laptop (`Connection timed out`)
- **Gejala**: HP dan laptop sudah satu Wi-Fi, tetapi login Sanctum jatuh ke mode offline/gagal tersambung.
- **Solusi**:
  1. Pastikan `php artisan serve` memakai `--host=0.0.0.0 --port=8000` (bukan default `127.0.0.1`).
  2. Izinkan port TCP `8000` pada **Windows Defender Firewall** untuk jaringan *Private*:
     ```powershell
     New-NetFirewallRule -DisplayName "Laravel Madi Jaya API 8000" -Direction Inbound -LocalPort 8000 -Protocol TCP -Action Allow
     ```
  3. Uji dari browser Chrome di HP Android dengan membuka `http://<IP_PC_WIFI>:8000/api/v1/health` — jika muncul JSON `{"data":{"status":"ok"...}}`, artinya koneksi HP ke PC sudah tembus.
