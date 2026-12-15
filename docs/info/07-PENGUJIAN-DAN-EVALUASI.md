# 07 — STRATEGI PENGUJIAN & EVALUASI SISTEM (ISTQB, OTOMATIS & CAPSTONE)

> **Dokumen ini menjelaskan**: Bagaimana seluruh sistem CV Madi Jaya diuji kebenarannya — mulai dari cara penjelasan sederhana bagi mitra, pemetaan penuh 26 kasus uji **Black-Box ISTQB (`TC-01`–`TC-26`)**, pengujian **White-Box (`flutter test` & `php artisan test`)**, pengujian ketahanan & perangkat keras, hingga protokol evaluasi **CER/IMA**, **durasi pelayanan**, **SUS**, dan **UAT**.

---

## Bagian A — Penjelasan Sederhana (Untuk Orang Awam & Mitra)

### 1. Mengapa Sistem Harus Diuji dengan Banyak Cara?
Aplikasi bisnis yang memegang uang setoran dan muatan barang tidak cukup hanya "tampilannya bagus dan tombol bisa diklik". Kita perlu memastikan 4 hal secara terpisah:
1. **Uji Tombol & Alur (Black-Box)**: Mencoba semua tombol dari mata pengguna — misalnya sengaja memasukkan angka minus di Kategori BS, sengaja menjual melebihi stok mobil, atau masuk pakai akun Kru lalu mengecek apakah harga modal masih tersembunyi.
2. **Uji Rumus Internal (White-Box / Otomatis)**: Komputer menjalankan ratusan cek hitungan kecil dalam hitungan detik untuk memastikan rumus `1 Bal = 20 Pak`, `HPP rata-rata`, `Kas Wajib Setor`, dan kunci pengaman server tidak pernah meleset satu rupiah pun.
3. **Uji Ketahanan & Alat Asli (Non-Fungsional & Hardware)**: Menguji apakah data aman saat HP dimatikan/sinyal putus lalu dikirim ulang berkali-kali, menguji pemulihan file cadangan (*Restore*), serta menguji kamera QR, kamera OCR nota gudang, dan printer Bluetooth di HP Android sungguhan.
4. **Uji Kecepatan & Kepuasan Pemakai (Evaluasi Mitra)**: Mengukur apakah nota gudang cepat terbaca OCR dengan benar, apakah waktu melayani satu warung benar-benar di bawah **20 menit**, serta meminta pendapat langsung Bos dan Kru memakai kuesioner standar agar aplikasi memang nyaman dipakai kerja harian.

---

## Bagian B — Strategi & Protokol Pengujian Profesional

### 1. Pengujian Black-Box Berbasis Standar ISTQB (`TC-01` – `TC-26`)

Seluruh **26 Test Case** proyek dipetakan ke 4 teknik desain uji *Black-Box* ISTQB yang spesifik:

#### A. *Equivalence Partitioning* (Kelas Input Sah vs Tidak Sah)
| ID | Modul / Fitur | Kelas Sah (*Valid Partition*) | Kelas Tidak Sah (*Invalid Partition*) |
| :--- | :--- | :--- | :--- |
| **TC-02** | Master Kategori BS | `deduction_value >= 0` & nama/kode terisi -> tersimpan | `deduction_value < 0` atau kosong -> ditolak (`422` / validasi form) |
| **TC-03** | Master Armada Mobil | `code` & `plate_number` unik + `vehicle_type` -> tersimpan | `code` atau `plate_number` ganda -> ditolak (`unique`) |
| **TC-04** | Toko, QR & Harga Khusus | Scan QR valid / kode toko + `manual_code_reason` terisi | Kode manual tanpa alasan ditolak; Kru mencoba edit `Harga Khusus` ditolak/read-only |
| **TC-05** | Pembelian Gudang & Kewajiban | Gudang bebas tunggakan / ada konfirmasi + alasan override -> tersimpan | Gudang punya `payable_balance > 0` tanpa alasan konfirmasi -> diblokir |
| **TC-06** | Kamus Alias Gudang | Koreksi Bos pada Gudang A disimpan ke `product_aliases(warehouse_id=A)` | Koreksi Gudang A tidak bocor/menimpa pemetaan di Gudang B |
| **TC-07** | Penebusan BS & Muatan | Item pembelian masuk ke `stock_mutations(purchase_in)`; BS dicatat terpisah | Item retur BS ditolak masuk ke saldo stok normal |
| **TC-14** | Revisi Nota Beralasan | `trip.status == active`, `reason` terisi, deposit toko tidak jadi negatif -> tersimpan + `audit_logs` | Alasan kosong, trip sudah `closed`, atau revisi memakan deposit yang sudah terpakai -> ditolak |
| **TC-15** | Pembayaran Tunai & Kembalian | `cash_received >= 0`; `paid_amount = min(cash_received, net_payable)`; kembalian akurat | Kas perjalanan tidak boleh bertambah melebihi `net_payable` |
| **TC-18** | Buku Kas & Biaya Jalan | Biaya `amount > 0` + kategori valid -> masuk `E` | Pengeluaran `<= 0` ditolak; Transfer/BS/Deposit/Komisi tidak mengubah `K` |
| **TC-19** | Pemisahan & Selisih Penebusan BS | BS dikelompokkan per gudang asal; `bs_variance = bs_credit_actual - bs_origin_total` diakui di trip aktif | Angka trip tertutup sebelumnya tidak berubah akibat penebusan BS hari ini |
| **TC-26** | Cadangan & Pemulihan JSON | JSON cadangan terstruktur valid lengkap semua tabel inti -> pulih bersih | JSON rusak/tabel wajib hilang -> validasi gagal sebelum menimpa database |

#### B. *Boundary Value Analysis* (Nilai Batas & Ambang)
| ID | Fitur | Titik Batas Uji (*Boundary Points*) | Hasil yang Diharapkan |
| :--- | :--- | :--- | :--- |
| **TC-10** | Pindah Barang Antar-Mobil | `qty_pak = Saldo(asal)` (batas atas sah) vs `qty_pak = Saldo(asal) + 1` (melebihi 1 Pak) vs `0` | Batas `Saldo(asal)` sukses & saldo asal jadi `0`; `Saldo(asal) + 1` dan `<= 0` ditolak |
| **TC-12** | POS Kuantitas & Stok Konvoi | `qty = 0`, `qty = TotalStokKonvoi`, dan `qty = TotalStokKonvoi + 1` | `0` & `TotalStokKonvoi + 1` ditolak; `TotalStokKonvoi` sukses memotong seluruh mobil hingga `0` |
| **TC-16** | BS vs Nilai Belanja Toko | `BS = Gross - 1`, `BS = Gross`, dan `BS = Gross + 1` (serta mode *Retur BS Saja*) | Saat `BS > Gross`, `net_payable = 0` (tidak negatif) dan selisih `+1` masuk ke `deposit_balance` |
| **OCR Band** | Ambang Skor `OcrMatchingService` | Skor `49.99%` (Merah), `50.00%` (Kuning), `79.99%` (Kuning), `80.00%` (Hijau), `100.00%` (Alias) | `< 50.00%` mengembalikan `matchedProductId = null`; `50.00–79.99%` Kuning; `>= 80.00%` Hijau |

#### C. *Decision Table Testing* (Kombinasi Kondisi & Aksi)
1. **TC-01 — Matriks RBAC (`Bos` vs `Kru`)**:
   - Kondisi: Peran (`bos` | `kru`) × Target (`UI Route / Menu`, `API Modal/HPP`, `Aksi Bos seperti Tutup Trip/Transfer/Master`).
   - Hasil: Pada `kru`, route `/master-data`, `/ocr-*`, `/trip-closing`, `/backup-restore` di-redirect ke `/beranda` oleh `go_router`, endpoint API mengembalikan `403 FORBIDDEN_ROLE`, dan `ProductResource`/`InvoiceResource`/`FinanceController` menghapus seluruh field modal, HPP, laba, dan komisi.
2. **TC-11 — Gerbang Tunggakan Toko**:
   - Kondisi: `(Tagihan Jatuh Tempo <= hari ini?)` × `(Peran == Bos & Override Reason terisi?)`.
   - Hasil: Tunggakan belum jatuh tempo -> Peringatan kuning, boleh lanjut; Tunggakan jatuh tempo + Kru -> Blokir merah *Belanja Baru*; Tunggakan jatuh tempo + Bos + alasan wajib -> Diizinkan & tercatat di `audit_logs`.
3. **TC-22 — Bentrok Pembayaran Tunai vs Transfer Bank**:
   - Kondisi: `Confirmed Cash + Transfer Baru > net_payable` × `Pilihan Bos (deposit | refund)` × `Alasan terisi?`.
   - Hasil: Catatan tunai asli **tidak pernah dihapus**; sistem memblokir persetujuan sampai Bos memilih `deposit` atau `refund` tunai disertai alasan tercatat ke `audit_logs`.
4. **TC-25 — Gerbang Online Finalisasi OCR**:
   - Kondisi: `Koneksi (Online | Offline)` × `Arsip Foto Terunggah? (Ya | Tidak)` × `Aksi (Finalisasi | Simpan Draf | Manual)`.
   - Hasil: Hanya `Online && Foto Terunggah` yang boleh `Finalisasi`; jika Offline atau tanpa arsip foto, `/ocr/finalize` menolak (`422`) sementara **Simpan Draf OCR** dan **Input Manual** tetap berjalan.

#### D. *State Transition Testing* (Perubahan Status & Persistensi)
| ID | Subjek State | Transisi yang Diuji | Verifikasi |
| :--- | :--- | :--- | :--- |
| **TC-08** | Siklus Hidup Trip & Persistensi | `none -> prep -> active` + restart aplikasi / reload browser | `TopStatusBar`, armada, dan stok `carry_over` (`TC-09`) tetap utuh saat dibuka ulang |
| **TC-09** | Deduksi Sekuensial Lintas Mobil | `Trip: active`, `Mobil P1 (5 Pak) -> Mobil P2 (10 Pak)` terjual `8 Pak` | Terpotong `5 Pak` dari P1 dan `3 Pak` dari P2 sesuai `deduction_priority` |
| **TC-20** | Tutup & Kunci Trip | `active -> closed` -> coba jual/revisi/pindah/biaya di trip yang sama | Semua mutasi lanjutan pada trip tertutup ditolak (`422 TRIP_CLOSED`), masuk riwayat *read-only* |
| **TC-21** | Pelunasan Pasca-Penutupan | Nota milik `Trip A (closed)` dibayar saat `Trip B (active)` berjalan | Nota Trip A lunas & `T_lama` masuk ke Trip B; `trip_closings` Trip A tidak berubah |
| **TC-23** | Antrean Sync & Kirim Ulang | `pending/failed -> (Online) -> synced` -> kirim ulang `client_uuid` sama | Baris pertama sukses; kirim ulang mengembalikan `"idempotent_replay": true` (0 data ganda) |
| **TC-24** | Single Primary Writer Handover | `Device A (Primary)` vs `Device B (Mode Lihat)` -> `Bos Handover ke Device B` | Device B ditolak `409 PRIMARY_WRITER_CONFLICT` sebelum handover, aktif setelah handover & tercatat di `audit_logs` |

---

### 2. Pengujian White-Box / Otomatis (`flutter test` & `php artisan test`)
> **Status Terkini**: Seluruh suite uji otomatis **sudah dibuat dan LULUS** (`6 tests / 67 assertions` Laravel + `13 unit & widget tests` Flutter + `0 error / 0 warning` analyzer + `flutter build web` bersih) — rincian bukti eksekusi tersedia di [HASIL-PENGUJIAN-OTOMATIS-FINAL.md](../HASIL-PENGUJIAN-OTOMATIS-FINAL.md).

#### A. *Unit & Widget Test* Flutter (`mobile/test/` — **13 Tests Passed**)
- [domain_math_and_invariants_test.dart](../../mobile/test/domain_math_and_invariants_test.dart) (**5 tests**): konversi `Q = B*r_bal + D*r_dus + P`, *Moving Average HPP* (*round half up* `.5`), RBAC `ProductEntity.fromMap` untuk Kru (`TC-01`), deduksi sekuensial lintas mobil (`TC-09`), dan `Kas Wajib Setor` + kelebihan BS -> Deposit (`TC-16`, `TC-18`).
- [ocr_matching_service_test.dart](../../mobile/test/ocr_matching_service_test.dart) (**6 tests**): normalisasi Unicode NFKC + full casefold + collapse whitespace, jarak `levenshteinRunes` & truncate 2 desimal, ambang pita warna `80.0%`/`50.0%`, evaluasi Konfigurasi A/B/C, skor `< 50%` -> `matchedProductId = null`, dan parsing nota multi-baris.
- [responsive_and_rbac_widget_test.dart](../../mobile/test/responsive_and_rbac_widget_test.dart) (**2 widget tests**): verifikasi tata letak responsif 5 tab (`Beranda`, `Stok`, `Katalog`, `Transaksi`, `Lainnya`) pada HP (`390x844` + `Scan QR` FAB kanan bawah) & Tablet (`1024x768` + `NavigationRail`), akses `Tab Katalog` tanpa trip aktif, dan isolasi RBAC `kru` (`0%` modal/HPP/tombol `+ Produk`) pada `CatalogScreen`, `StoreOfferDialog`, serta `StockScreen`.
- **Perintah Eksekusi**:
  ```powershell
  Set-Location d:\.MyProject\ngampasv2\mobile
  flutter pub get
  flutter analyze --no-fatal-infos   # 0 error, 0 warning, 73 info
  flutter test                       # 13 passed, 0 failed
  flutter build web --no-wasm-dry-run
  ```

#### B. *Feature/API Test* Laravel (`backend/tests/Feature/` — **6 Tests / 67 Assertions Passed**, `3874 ms`)
- Diuji langsung terhadap database MySQL uji `madi_jaya_ops_test` (`backend/phpunit.xml`), meliputi **4 test workflow** di [ApiWorkflowTest.php](../../backend/tests/Feature/ApiWorkflowTest.php) serta `ExampleTest` (`Feature` & `Unit`), memverifikasi **59 endpoint `/api/v1`** dan **27 model Eloquent**:
  - **RBAC Security & Foto Produk**: memastikan user `kru` selalu mendapat `403` pada endpoint Bos, sync Master (`vehicles`), maupun `/api/v1/products/upload-photo`; `default_modal_pak` / `unit_cost_pak` / `net_profit` tidak pernah muncul di JSON `kru` (`TC-01`), sedangkan `image_url` foto produk yang diunggah Bos tetap tampil untuk Kru di `/master/bootstrap`.
  - **Transaction Atomicity & Ledger**: memastikan `PosService` me-rollback seluruh mutasi bila stok armada tidak cukup (`TC-12`) serta deduksi berurutan lintas mobil (`TC-09`).
  - **Idempotency & Client-UUID Sync**: memastikan `Idempotency-Key` mengembalikan `"idempotent_replay": true` (`TC-23`) dan `/api/v1/sync/push` menyelesaikan relasi via `client_uuid` serta sinkronisasi Data Master.
  - **Primary Writer, Trip Lock & OCR Photo Gate**: menguji `X-Device-Id` berbeda -> `409 Conflict` (`TC-24`), `/ocr/finalize` tanpa foto -> `422` (`TC-25`), kunci trip tertutup -> `422 TRIP_CLOSED` (`TC-20`), dan pelunasan pasca-tutup (`TC-21`).
- **Perintah Eksekusi**:
  ```powershell
  Set-Location d:\.MyProject\ngampasv2\backend
  php artisan test
  ```

---

### 3. Pengujian Non-Fungsional, Ketahanan & Hardware Android
1. **Uji Ketahanan Putus-Sambung Jaringan (`TC-23`)**:
   - Alihkan toggle koneksi ke **Offline** (atau matikan Wi-Fi/Data pada HP), catat transaksi POS, pindah mobil, dan biaya jalan -> pastikan tersimpan di `sync_queue` berstatus `Menunggu Sinyal`. Nyalakan internet kembali, jalankan **Kirim Sekarang**, lalu klik **Uji Kirim Ulang Anti-Ganda** untuk memastikan tabel `invoices`/`stock_mutations` di MySQL tetap berjumlah 1 transaksi.
2. **Uji Cadangan & Pemulihan JSON (`TC-26`)**:
   - Ekspor cadangan JSON di Tab `Lainnya -> Cadangkan & Pulihkan Data`, uji coba impor JSON rusak (harus gagal pra-penulisan tanpa merusak data aktif), lalu uji impor JSON sah pada perangkat kosong hingga seluruh tabel terpulihkan beserta ringkasan jumlah barisnya.
3. **Uji Perangkat Fisik Android**:
   - **Kamera QR**: Pindai stiker QR fisik toko (`QrScannerService`) vs jalur input kode toko manual + alasan.
   - **Kamera OCR**: Foto nota kertas asli gudang pemasok via `MlKitOcrScannerService` (pencahayaan cukup vs redup) dan verifikasi file tersimpan di `backend/storage/app/public/ocr_receipts/`.
   - **Printer Termal Bluetooth (58mm/80mm) & Simulasi Gagal (`TC-13`)**: Cetak struk fisik dari `PosReceiptScreen`; saat printer dimatikan (*Simulasi Printer Gagal*), pastikan tombol cadangan **Bagikan Nota (WA / Salin Teks)** dan **Unduh PDF** berfungsi tanpa menggandakan transaksi.

---

### 4. Protokol Evaluasi Akademik & Penerimaan Mitra (Bab III Proposal)

#### A. Evaluasi OCR: CER & IMA (`Target IMA >= 80%`)
Gunakan tab **`Simulasi Evaluasi A/B/C`** di menu `Kamus Alias & Evaluasi OCR` (`OcrAliasManagerScreen`) memakai sampel foto/teks nota gudang nyata dan **kamus alias beku (*frozen*)**:
1. **Konfigurasi A (*Baseline Exact*)**: OCR + pencocokan nama produk persis setelah normalisasi.
2. **Konfigurasi B (*Levenshtein Only*)**: OCR + *Levenshtein* tanpa kamus alias gudang.
3. **Konfigurasi C (*Hybrid Alias + Levenshtein*)**: OCR + kamus alias gudang (beku) terlebih dahulu (`100.00%`), lalu fallback ke *Levenshtein*.
- **Rumus Metrik**:
  $$\text{CER} = \frac{S + D + I}{N_{\text{ground\_truth}}} \times 100\%$$
  $$\text{IMA} = \frac{\text{Jumlah Baris Barang Tepat Sebelum Koreksi Bos}}{\text{Total Baris Barang Nota}} \times 100\%$$
- Gunakan tombol **`Salin Laporan A/B/C`** di aplikasi serta jejak `audit_logs` (`action: 'ocr_verification'`) untuk mendokumentasikan `raw_text`, `suggested_product_id`, `matched_product_id`, dan `was_corrected`.

#### B. Pengukuran Durasi Pelayanan Toko (`Target < 20 Menit`)
- Setiap kunjungan mencatat timestamp monotonik **`started_at`** (`store_visits.started_at`, saat toko dipilih di Langkah 1 POS) hingga **`ended_at`** (`store_visits.ended_at`, saat nota terbit di `LocalPosRepository` / `PosService::submitCheckout`), yang **sengaja dipisahkan** dari **`printed_at`** (`invoices.printed_at`) agar kendala kertas/printer Bluetooth di jalan tidak mengaburkan metrik kecepatan input sistem.

#### C. Uji Kegunaan SUS (*Target Skor >= 70*) & UAT Mitra CV Madi Jaya
1. **UAT (*User Acceptance Testing*)**: Jalankan skenario nyata konvoi bersama pemilik (**Bos**) dan petugas lapangan (**Kru**) CV Madi Jaya menggunakan daftar centang `TC-01`–`TC-26` hingga seluruh skenario disetujui mitra (`Status: LULUS`).
2. **Kuesioner SUS (*System Usability Scale*)**: Berikan 10 butir pernyataan standar SUS skala 1–5 setelah sesi UAT kepada Bos dan Kru:
   $$\text{Skor SUS} = 2.5 \times \left( \sum_{\text{ganjil}} (x_i - 1) + \sum_{\text{genap}} (5 - x_i) \right)$$
   Rata-rata skor **$\ge 70$** menandakan sistem memiliki tingkat *usability* baik (*Good / Acceptable*) untuk operasional konvoi harian.
