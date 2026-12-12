# 03 — SERVER PUSAT & REST API (`backend/`)

> **Dokumen ini menjelaskan**: Apa peran server pusat **Laravel 13 + Sanctum + MySQL**, mengapa MySQL dipilih, bagaimana cara kerja otorisasi token, pemisahan hak Bos vs Kru, pengaman transaksi & anti-duplikat, hingga aturan unggah foto OCR dan CORS.

---

## Bagian A — Penjelasan Sederhana (Bahasa Sehari-hari / Orang Awam)

### 1. Apa Fungsi Server Pusat?
Jika aplikasi di HP adalah **buku catatan lapangan** di tiap mobil, maka server pusat di `backend/` adalah **Kantor Pusat & Brankas Besar CV Madi Jaya**. Server inilah yang:
- Memverifikasi kartu masuk Bos & Kru saat login dan membagikan daftar master terbaru (produk, gudang, toko, harga khusus).
- Menerima kiriman nota, retur BS, pindah barang, dan pelunasan dari HP setelah sinyal muncul kembali.
- Menyimpan arsip foto asli nota gudang saat Bos memakai OCR (`TC-25`) serta **foto kemasan produk** opsional agar tampil seragam di seluruh HP Kru & Bos.
- Menjadi "wasit tunggal" yang memastikan tidak ada transaksi dobel dan menjaga data keuangan rahasia tidak bocor ke HP Kru.

### 2. Mengapa Memilih MySQL (Bukan Database Lain)?
Untuk bisnis distribusi yang mengurus barang dan uang tunai seperti CV Madi Jaya:
- **Saling terikat rapi (*Relasional*)**: Sebuah nota belanja harus terhubung jelas ke satu toko, satu perjalanan, dan rincian barangnya. MySQL sangat kuat menjaga ikatan antar-catatan ini (*Foreign Key*) dibanding database tanpa struktur tabel (*NoSQL*) yang rawan menyimpan catatan "yatim".
- **Aman untuk uang & stok**: MySQL punya fitur "kunci loker sementara" selama transaksi dicatat — sehingga dua proses tidak bisa memotong sisa stok produk yang sama secara bersamaan hingga minus.
- **Praktis & siap pakai**: Sudah tersedia langsung di paket server lokal (**Laragon / MySQL 8.0**) dan sangat mudah dipasang di server hosting mana pun dengan biaya hemat dibanding opsi berat lain.

### 3. Cara Kerja Keamanan & Pengaman Transaksi di Server
1. **Kartu Akses Digital (`Sanctum`)**: Setelah login berhasil, server memberi "kartu akses digital" (token) ke HP tersebut. Tanpa kartu ini, permintaan data langsung ditolak.
2. **Penjaga Pintu Bos vs Kru (`RBAC`)**: Meskipun di layar HP menu Bos sudah disembunyikan dari Kru, di server tetap dijaga ketat. Jika ada permintaan ilegal untuk mengubah produk, melihat modal/HPP, menyetujui transfer, atau menutup trip dari akun Kru, server langsung memblokir (`403`) dan **menghapus** angka modal/laba dari jawaban API untuk Kru.
3. **Aturan "Serba-Tuntas atau Batal Total" (`DB::transaction`)**: Saat menyimpan nota toko yang memotong stok beberapa mobil sekaligus mengurangi deposit dan mencatat pembayaran, semuanya dibungkus satu paket. Jika satu langkah saja gagal (misal stok mobil habis), **semua perubahan dibatalkan utuh** agar tidak pernah ada stok kepotong tapi nota gagal terbit.
4. **Nomor Seri Anti-Dobel (`Idempotency-Key` / `client_uuid`)**: Jika sinyal putus di tengah pengiriman sehingga HP mengirim ulang nota yang sama 2 atau 3 kali, server memeriksa nomor seri uniknya (`client_uuid`). Server menjawab *"Sudah tercatat sebelumnya"* tanpa membuat nota atau memotong stok kedua kali (`TC-23`).
5. **Menjembatani Nomor HP Offline dengan Nomor Server**: Saat mencatat offline di HP, toko baru atau nota baru diberi nomor urut sementara di HP (`ID = 1, 2, 3`) yang bisa berbeda dengan nomor urut di server pusat. Karena itu server selalu mencari keterkaitan datanya memakai **nomor seri unik (`client_uuid`)** dan **kode master** agar anak transaksi tidak pernah salah sambung ke induk yang salah.
6. **Penjaga HP Utama Tunggal (`X-Device-Id`)**: Pada trip yang sedang aktif, server mencatat HP mana yang menjadi **HP Utama Pencatat**. Jika HP lain mengirim transaksi penjualan, server menolaknya (`409`) agar tidak terjadi penjualan ganda (`TC-24`), kecuali Bos sudah melakukan serah terima resmi.
7. **Arsip Foto Nota OCR (`TC-25`)**: Khusus finalisasi pembelian gudang pakai OCR, server mewajibkan foto asli nota sudah benar-benar terunggah dan tersimpan di server terlebih dahulu sebelum stok boleh masuk ke mobil.

---

## Bagian B — Penjelasan Profesional (Software Engineering)

### 1. Arsitektur Backend Laravel 13 (`backend/app/`)
Backend dibangun di atas **Laravel 13**, **Laravel Sanctum v4**, dan **MySQL 8.0.30** (`madi_jaya_ops`) menggunakan arsitektur berlapis (*Thin Controller + FormRequest + Service Layer + Role-Aware Resource*):
- **Controllers (`backend/app/Http/Controllers/Api/V1/`)**: `AuthController`, `MasterController`, `StoreController`, `TripController`, `WarehousePurchaseController`, `OcrController`, `PosController`, `FinanceController`, `SyncController` — bertugas murni menerima input tervalidasi, mendelegasikan ke Service, dan mengembalikan JSON envelope standar `{ "data": ..., "message": "..." }`.
- **FormRequests (`backend/app/Http/Requests/`)**: `LoginRequest`, `CreateTripRequest`, `StorePurchaseRequest`, `PosCheckoutRequest`, `ReviseInvoiceRequest`, `ValidateTransferRequest`, `RecordTransferRequest`, `SyncPushRequest` (semua pesan validasi dalam bahasa Indonesia).
- **Exception Handling (`backend/app/Exceptions/DomainRuleException.php`)**: Mengembalikan HTTP `422`/`403`/`404`/`409` dengan format konsisten `{ "message": "...", "errors": {...}, "code": "..." }`.
- **Services (`backend/app/Services/`)**:
  - `ClientUuidResolverService`
  - `MovingAverageCostService`
  - `StockLedgerService`
  - `WarehousePurchaseService`
  - `PosService`
  - `FinanceClosingService`
  - `SyncService`

### 2. Justifikasi Pemilihan MySQL 8.0
| Aspek Evaluasi | Pilihan: **MySQL 8.0 (InnoDB)** | Alternatif yang Ditinggalkan | Alasan Teknis |
| :--- | :--- | :--- | :--- |
| **Integritas Relasional** | `FOREIGN KEY` ketat, `UNIQUE(client_uuid)`, dan constraint enum | NoSQL (MongoDB / Firestore) | Ledger mutasi stok, alokasi kendaraan, serta relasi `invoices -> invoice_items -> allocations` membutuhkan *referential integrity* dan join agregasi yang presisi |
| **Konkurensi & ACID** | `DB::transaction()` + `lockForUpdate()` berbasis InnoDB row-level lock | SQLite sisi server / NoSQL eventual consistency | Mencegah *race condition* ketika mengaudit saldo mutasi stok dan penguncian trip (`trips.status = closed`) |
| **Presisi Keuangan** | Tipe `BIGINT` untuk seluruh nominal Rupiah | Tipe `FLOAT`/`DOUBLE` atau dynamic untyped JSON | Menghilangkan *floating-point rounding drift*; dikombinasikan dengan `PHP_ROUND_HALF_UP` di `MovingAverageCostService` |
| **Operasional Mitra** | Bawaan Laragon & ekosistem hosting lokal standar vs PostgreSQL | PostgreSQL | Ekosistem deployment & pemeliharaan lokal di lingkungan Windows/Laragon lebih siap pakai tanpa kompleksitas tambahan, dengan kapabilitas ACID penuh untuk skala distribusi konvoi |

### 3. Keamanan Autentikasi, RBAC & CORS
- **Sanctum Bearer Auth**: `POST /api/v1/auth/login` menerbitkan token Sanctum terikat `device_id`; seluruh endpoint bisnis berada dalam grup `middleware('auth:sanctum')`.
- **Middleware `EnsureRole` (`role:bos`)**: Terdaftar di `backend/bootstrap/app.php`. Mengembalikan `403 FORBIDDEN_ROLE` apabila user ber-peran `kru` mengakses route CRUD Master, `trips` lifecycle, `warehouse-purchases`, `ocr/*`, `stores/{store}/special-prices` write, `bank-transfers`, `audit-logs`, `close`, atau `handover-device`.
- **RBAC Serialization Stripping**:
  - `ProductResource` (`backend/app/Http/Resources/ProductResource.php`): menghapus field `default_modal_pak` bila `!$request->user()->isBos()`, sambil tetap menyertakan `image_url` publik untuk Bos dan Kru.
  - `InvoiceResource` (`backend/app/Http/Resources/InvoiceResource.php`): menghapus `allocations.unit_cost_pak` bila peran `kru`.
  - `FinanceController::tripSummary` & `StockLedgerService::getFleetStockSummary`: mengosongkan `default_modal_pak`, `hpp_pak`, `gross_revenue`, `total_hpp`, `gross_profit`, `bs_variance_total`, `crew_commission`, `net_profit`, dan `bs_recap` untuk Kru.
- **CORS untuk Chrome Web Preview (`backend/config/cors.php`)**: Mengizinkan origin preview Chrome lokal (`allowed_origins => ['*']`, `allowed_headers => ['*']`, `paths => ['api/*', 'sanctum/csrf-cookie']`).

### 4. Mekanisme Idempotency, `client_uuid` Resolution & Device Lock
1. **`EnsureIdempotency` (`idempotent` middleware)** & tabel `idempotency_keys`:
   - Membaca `Idempotency-Key` header atau `client_uuid` body. Jika kunci sudah pernah diproses (`response_code` `2xx`), mengembalikan snapshot respons tersimpan dengan tambahan `"idempotent_replay": true` (`200 OK`) tanpa mengeksekusi controller ulang (`TC-23`).
2. **Batch Sync & Resolusi Relasi Offline (`SyncService` + `ClientUuidResolverService`)**:
   - Endpoint `POST /api/v1/sync/push` menerima array `operations` hasil hidrasi dari `sync_queue` SQLite (`SyncPayloadHydrator`), termasuk sinkronisasi Data Master (`warehouses`, `products`, `bs_categories`, `vehicles` — dijaga khusus Bos) dan seluruh transaksi lapangan.
   - Karena primary key auto-increment lokal SQLite bisa berbeda dengan MySQL server, `ClientUuidResolverService` selalu mendahulukan pencarian `client_uuid` (`trip_client_uuid`, `store_client_uuid`, `invoice_client_uuid`, `visit_client_uuid`, `payment_client_uuid`) serta kode master unik (`warehouse_code`, `product_code`, `vehicle_code`, `bs_category_code`) sebelum ID numerik.
3. **`EnsurePrimaryWriter` (`primary.writer` middleware)**:
   - Memeriksa header `X-Device-Id` terhadap `trips.primary_device_id` pada trip berstatus `active`. Ketidaksesuaian memicu `409 Conflict` (`PRIMARY_WRITER_CONFLICT`), sementara endpoint `POST /api/v1/trips/{trip}/handover-device` (khusus Bos) sengaja bebas dari middleware ini agar serah terima HP Utama selalu bisa dijalankan (`TC-24`).
4. **Arsip Foto OCR & Foto Produk (`OcrController`, `MasterController`, `WarehousePurchaseService`)**:
   - `POST /api/v1/ocr/upload-photo` memvalidasi `mimes:jpg,jpeg,png,webp` (maks `5 MB`) dan menyimpan file ke `storage/app/public/ocr_receipts/YYYY/MM` (terhubung via symlink `public/storage`).
   - `POST /api/v1/products/upload-photo` (khusus Bos) memvalidasi ketat gambar `jpg,jpeg,png,webp` (maks `3 MB`), menyimpan file dengan nama acak aman ke `storage/app/public/products/`, dan memperbarui `products.image_path` sehingga `image_url` otomatis tersedia untuk Bos dan Kru di `/master/bootstrap`.
   - `POST /api/v1/ocr/finalize` menolak transaksi (`422 OCR_PHOTO_REQUIRED`) jika `photo_path` kosong (`TC-25`), lalu dalam satu `DB::transaction` mengeksekusi pembelian gudang, mutasi stok, pembaruan `product_aliases` terikat `warehouse_id`, `ocr_drafts.status = 'finalized'`, dan `audit_logs` (`action: 'ocr_verification'`).

### 5. Daftar Grup Endpoint `/api/v1` (59 Route Aktif di `backend/routes/api.php`)
- **Auth & Health**: `GET /health`, `POST /auth/login`, `GET /auth/me`, `POST /auth/logout`
- **Bootstrap & Master**: `GET /master/bootstrap`, `GET/POST/PUT /warehouses`, `/products`, `POST /products/upload-photo`, `/bs-categories`, `/vehicles` (`POST/PUT` & upload foto khusus Bos)
- **Toko**: `GET/POST /stores`, `PUT /stores/{store}`, `GET /stores/{store}/condition`, `GET/POST/PUT/DELETE /stores/{store}/special-prices`
- **Trip, Stok & Gudang**: `GET /trips/current`, `POST /trips`, `PUT /trips/{trip}/priorities`, `POST /trips/{trip}/activate`, `GET /trips/{trip}/stock`, `POST /stock/transfer`, `POST /stock/transit-damage`, `GET /warehouses/{warehouse}/obligations`, `GET/POST /warehouse-purchases`
- **OCR & Kamus Alias (Bos)**: `POST /ocr/upload-photo`, `POST /ocr/drafts`, `POST /ocr/finalize`, `GET/POST /ocr/aliases/{warehouse}`, `DELETE /ocr/aliases/{alias}`
- **POS & Piutang**: `POST /visits`, `POST /pos/checkout`, `POST /pos/bs-return-only`, `GET /invoices`, `POST /invoices/{invoice}/revise`, `POST /invoices/{invoice}/printed`, `GET /receivables`, `POST /payments/pay-receivable`
- **Keuangan, Transfer, Closing & Sync**: `GET/POST /expenses`, `GET /bank-transfers`, `POST /bank-transfers/{payment}/validate`, `GET /trips/{trip}/summary`, `POST /trips/{trip}/close`, `POST /trips/{trip}/handover-device`, `GET /audit-logs`, `POST /sync/push`
