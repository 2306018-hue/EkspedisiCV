# 04 — PETA DATABASE, RUMUS PERHITUNGAN & INVARIAN BISNIS

> **Dokumen ini menjelaskan**: Seluruh tabel yang tersimpan di HP (**SQLite**) maupun Server (**MySQL**), hubungan antar-tabel, serta rincian rumus pasti untuk konversi satuan, buku besar stok, HPP, Kas Wajib Setor, BS/Deposit, dan pencocokan OCR (beserta metrik evaluasi **CER** & **IMA**).

---

## Bagian A — Penjelasan Sederhana (Bahasa Sehari-hari / Orang Awam)

### 1. Isi Catatan di HP & Kantor (Ringkasan Tabel)
Bayangkan sistem ini punya beberapa buku catatan yang rapi agar angka tidak pernah berantakan:
1. **Buku Daftar Induk (Master)**: Menyimpan daftar pengguna (`Bos` & `Kru`), Gudang Pemasok, Produk (lengkap dengan isi berapa Pak dalam 1 Bal/Dus serta foto kemasan opsional yang tetap tampil saat offline maupun setelah sinkronisasi), Kategori BS (beserta nilai potongannya), Mobil Armada (`vehicle_type` seperti Box/L300), serta daftar **Toko/Warung** lengkap dengan Kode QR dan Harga Khusus masing-masing toko.
2. **Buku Perjalanan & Mutasi Stok**: Mencatat perjalanan mana yang aktif (`Persiapan` / `Aktif` / `Tutup`), mobil mana saja yang berangkat serta urutan mobil mana yang dipotong duluan, nota belanja dari gudang, dan **"Rekening Koran Barang"** (`stock_mutations`) — artinya jumlah sisa stok tidak pernah diketik langsung seenaknya, melainkan selalu dihitung dari catatan barang masuk dikurangi catatan barang keluar.
3. **Buku Jualan, Retur BS & Tagihan**: Mencatat kunjungan ke toko (kapan mulai sampai selesai), nota belanja beserta rincian barang dari mobil mana barang itu diambil, nota retur BS (dipisah total dari stok normal), catatan saldo **Deposit Toko**, pembayaran tunai maupun transfer bank, serta biaya operasional jalan (bensin, tol, makan).
4. **Buku Pengaman & Pengingat Cerdas**: Menyimpan catatan **Kamus Alias** per gudang (agar OCR makin pintar), draf OCR saat belum ada sinyal, snapshot laporan penutupan trip yang terkunci permanen, jejak audit alasan revisi/izin khusus (`audit_logs`), serta laci tunggu antrean kirim (`sync_queue`) dan buku anti-ganda server.

### 2. Penjelasan Sederhana Rumus Bisnis Utama
1. **Hitungan Kemasan ke Satuan Terkecil (`Pak`)**:
   - Semua hitungan stok di gudang & mobil selalu memakai satuan paling kecil, yaitu **Pak**. Jika ada `2 Bal` (isi `20 Pak` per Bal) + `5 Pak` eceran, sistem otomatis menghitung `2 × 20 + 5 = 45 Pak`.
2. **Sisa Stok di Mobil (*Saldo Ledger*)**:
   - Sisa stok mobil = *(Sisa Kemarin + Beli Gudang + Pindah Masuk + Retur Revisi)* **dikurangi** *(Penjualan ke Toko + Pindah Keluar + Rusak di Jalan)*. Tidak boleh ada perpindahan antar-mobil yang melebihi saldo mobil asal (`TC-10`).
3. **Modal Rata-Rata Barang (*Moving Average HPP*)**:
   - Jika di Mobil 1 masih ada `10 Pak` barang bermodal `Rp3.000/Pak`, lalu Bos beli lagi `10 Pak` dengan harga naik jadi `Rp3.400/Pak`, maka modal rata-rata di Mobil 1 otomatis dihitung ulang menjadi `Rp3.200/Pak`. Saat barang dipindah antar-mobil, barang membawa nilai modal aslinya, **bukan harga jual**.
4. **Uang Tunai yang Wajib Disetor ke Bos (`Kas Wajib Setor`)**:
   - Prinsip utamanya: **Hanya uang tunai fisik di mobil yang masuk hitungan!**
   - Rumus sederhananya: `Uang Jalan (jika ada)` **+** `Tunai Bersih Nota Hari Ini (setelah kembalian)` **+** `Pelunasan Tunai Hutang Lama (setelah refund tunai jika ada)` **dikurangi** `Total Biaya Jalan (Bensin/Tol/Makan)`.
   - **Transfer Bank**, **Potongan BS**, **Deposit Toko**, dan **Komisi Kru** TIDAK PERNAH menambah atau mengurangi uang tunai fisik di mobil! Komisi Kru dibayar Bos langsung dari keuntungan bersih di luar kas mobil.
5. **Barang Rusak (BS) & Deposit Toko**:
   - Retur BS masuk ke kelompok BS (per Gudang Pemasok), **tidak pernah** kembali menjadi stok bagus yang bisa dijual lagi.
   - Jika nilai potongan BS Rp30.000 sementara toko hari ini hanya belanja Rp20.000 (atau mode *Retur BS Saja*), tagihan jadi **Rp0** (tidak pernah minus) dan sisa **Rp10.000** otomatis menjadi **Deposit Toko** untuk memotong belanja berikutnya (`TC-16`). Di layar harian, fitur deposit disembunyikan jika saldo deposit toko `Rp0` agar tidak membingungkan.
   - Saat BS ditebus ke gudang pada trip berikutnya, jika gudang memberi potongan kredit aktual berbeda dari nilai awal di toko, selisihnya (*BS Variance*) diakui di perjalanan penebusan tersebut tanpa mengubah laporan trip lama yang sudah dikunci (`TC-19`).
6. **Pencocokan Nama Barang OCR**:
   - Teks dari foto nota dirapikan huruf kecil & spasinya -> dicocokkan dulu persis dengan Kamus Singkatan Gudang itu (`100%`) -> jika belum ada di kamus, dihitung kemiripannya huruf demi huruf (*Levenshtein*). Hasilnya diberi tanda warna: **Hijau (`>=80%`)**, **Kuning (`50%–<80%`)**, **Merah (`<50%`, tidak menebak acak)**.

---

## Bagian B — Penjelasan Profesional (Software Engineering)

### 1. Inventaris Lengkap Skema Tabel (SQLite v7 vs MySQL)
Pada sisi mobile (`mobile/lib/core/database/local_schema.dart`, versi `7`) terdapat **29 tabel** SQLite, dan pada sisi server (`backend/database/migrations/`) seluruh tabel operasional & sinkronisasi direplikasi ke **MySQL 8.0**:

| Kelompok | Nama Tabel (`mobile/` SQLite & `backend/` MySQL) | Kolom Kunci / Catatan Sinkronisasi |
| :--- | :--- | :--- |
| **Identitas & Master** | `users`, `warehouses`, `products`, `bs_categories`, `vehicles`, `stores`, `store_product_prices` | `warehouses.payable_balance`; `products.warehouse_id` FK -> `warehouses`, `description` (deskripsi makanan), & `image_path` (MySQL) / `image_local_path`, `image_url` (SQLite); `bs_categories.deduction_value`; `vehicles.vehicle_type`; `stores` (`client_uuid` UNIQUE, `qr_token` UNIQUE, `deposit_balance`) |
| **Trip & Stok** | `trips`, `trip_vehicles`, `warehouse_purchases`, `warehouse_purchase_items`, `stock_mutations`, `stock_transfers` | `trips.client_uuid` UNIQUE, `primary_device_id`; `warehouse_purchases` (`source_type`, `photo_path`, `payment_status`, `paid_amount`, `bs_origin_total`, `bs_credit_actual`, `bs_variance`); `stock_mutations` (`client_uuid` UNIQUE per baris mutasi) |
| **POS, BS & Kas** | `store_visits`, `invoices`, `invoice_items`, `invoice_item_allocations`, `bs_returns`, `bs_return_items`, `store_deposit_mutations`, `payments`, `trip_expenses` | `store_visits` (`started_at`, `ended_at` terpisah dari `invoices.printed_at`); `invoice_item_allocations` menyimpan `vehicle_id` & `unit_cost_pak` untuk revisi & HPP akurat; `payments` (`method`, `payment_scope`, `validation_status`) |
| **OCR, Tutup Trip & Audit** | `product_aliases`, `ocr_drafts`, `trip_closings`, `audit_logs` | `UNIQUE(warehouse_id, normalized_alias)` pada `product_aliases`; `trip_closings` (`UNIQUE(trip_id)`) menyimpan snapshot tutup trip; `audit_logs` (`before_json`, `after_json`, `reason`, `device_id`) |
| **Sinkronisasi & Sesi** | **MySQL**: `idempotency_keys`, `personal_access_tokens` *(Sanctum)* <br> **SQLite saja**: `sync_queue`, `sync_server_receipts`, `local_session` | `idempotency_keys` (PK `client_uuid`, cache `response_code` + `response_body_json` untuk `TC-23`); `sync_queue` lokal dihidrasi oleh `SyncPayloadHydrator`; `local_session` menyimpan token, `device_id`, `is_primary_writer`, dan `is_online_simulated` |

### 2. Diagram Relasi Entitas Inti (*Core Ledger ERD*)
```mermaid
erDiagram
    WAREHOUSES ||--o{ PRODUCTS : supplies
    WAREHOUSES ||--o{ PRODUCT_ALIASES : scopes
    WAREHOUSES ||--o{ WAREHOUSE_PURCHASES : bills
    TRIPS ||--|{ TRIP_VEHICLES : allocates
    VEHICLES ||--o{ TRIP_VEHICLES : joins
    TRIPS ||--o{ STOCK_MUTATIONS : scopes
    PRODUCTS ||--o{ STOCK_MUTATIONS : tracks
    VEHICLES ||--o{ STOCK_MUTATIONS : holds
    TRIPS ||--o| TRIP_CLOSINGS : locks_into
    STORES ||--o{ STORE_VISITS : receives
    STORES ||--o{ INVOICES : owes
    INVOICES ||--|{ INVOICE_ITEMS : contains
    INVOICE_ITEMS ||--|{ INVOICE_ITEM_ALLOCATIONS : deducts_from
    INVOICES ||--o{ PAYMENTS : settles
    STORES ||--o{ BS_RETURNS : returns
    STORES ||--o{ STORE_DEPOSIT_MUTATIONS : credits_or_debits
```

### 3. Rumus Matematis & Invarian Domain (Terverifikasi di Kode)

#### A. Konversi Satuan Kemasan ke Base Unit (`Pak`)
$$Q = (B \times r_{\text{bal}}) + (D \times r_{\text{dus}}) + P$$
- $B, D, P \ge 0$ (input negatif per komponen ditolak eksplisit).
- $r_{\text{bal}} = \text{products.pak\_per\_bal} \ge 1$; jika memilih satuan `Dus` namun $r_{\text{dus}} = \text{pak\_per\_dus}$ bernilai `NULL` atau $\le 0$, input ditolak (`LocalOcrRepository`, `LocalPurchaseRepository`).

#### B. Saldo Buku Besar Stok (*Append-Only Stock Ledger*)
$$\text{Saldo}(p, v, t) = \sum_{\substack{m \in \text{stock\_mutations} \\ \text{direction}=\text{'in'}}} m.\text{qty\_pak} - \sum_{\substack{m \in \text{stock\_mutations} \\ \text{direction}=\text{'out'}}} m.\text{qty\_pak}$$
- **Tipe Mutasi `in`**: `carry_over`, `purchase_in`, `transfer_in`, `revision_in`.
- **Tipe Mutasi `out`**: `sale_out`, `transfer_out`, `revision_out`, `transit_damage`.
- **Alokasi Penjualan Sekuensial (`PosService::submitCheckout` / `local_pos_repository.dart`)**: Memotong stok mobil satu per satu sesuai urutan `trip_vehicles.deduction_priority` (`1, 2, ..., N`), mencatat asal mobil di `invoice_item_allocations`, dan memblokir pesanan bila $Q_{\text{pesan}} > \sum_v \text{Saldo}(p, v, t)$ (`TC-12`).
- **Transfer Antar-Mobil**: `transfer_out` di mobil asal dan `transfer_in` di mobil tujuan selalu bernilai sama (`qty_pak`) dan ditolak bila `qty_pak > Saldo(p, v_asal, t)` (`TC-10`).

#### C. Harga Pokok Penjualan Rata-Rata Bergerak (*Moving Average HPP*)
Dihitung per pasangan `(product_id, vehicle_id)` dengan pembulatan **Round Half Up** bilangan bulat Rupiah (`computeMovingAverageCost` di `mobile/lib/core/utils/cost_math.dart` & `MovingAverageCostService::computeWeightedCost` di backend):
$$\text{HPP}_{\text{baru}} = \left\lfloor \frac{(Q_{\text{lama}} \times \text{HPP}_{\text{lama}}) + (Q_{\text{masuk}} \times C_{\text{masuk}}) + \frac{Q_{\text{lama}} + Q_{\text{masuk}}}{2}}{Q_{\text{lama}} + Q_{\text{masuk}}} \right\rfloor$$
Implementasi integer Dart menggunakan `(numerator * 2 + denominator) ~/ (2 * denominator)`, sedangkan PHP memakai `round($totalValue / $totalQty, 0, PHP_ROUND_HALF_UP)`. Rumus ini diterapkan pada `purchase_in`, `transfer_in` (membawa HPP asal ke mobil tujuan), serta `revision_in`.

#### D. Rekonsiliasi Kas Wajib Setor & Laba Perjalanan (`FinanceClosingService`)
$$K = \text{opening\_cash} + T_{\text{baru}} + T_{\text{lama}} - E$$
- $T_{\text{baru}} = \sum \text{payments.amount}$ untuk `method = 'cash'`, `payment_scope = 'new_invoice'`, `validation_status = 'confirmed'` (net setelah kembalian: `min(cash_received, net_payable)`).
- $T_{\text{lama}} = \sum \text{payments.amount}$ untuk `method = 'cash'`, `payment_scope = 'old_receivable'`, `validation_status = 'confirmed'` (termasuk baris negatif jika terjadi `cash_refund` akibat revisi turun atau bentrok bayar `TC-22`).
- $E = \sum \text{trip\_expenses.amount}$ dalam perjalanan tersebut.
- **Laba Bersih Perjalanan**:
  $$\text{Gross Profit} = \text{Gross Revenue} - \sum_{a \in \text{allocations}} (a.\text{qty\_pak} \times a.\text{unit\_cost\_pak})$$
  $$\text{Net Profit} = \text{Gross Profit} - E + \text{BS Variance Total} - \text{Komisi Kru}$$
  *Catatan*: Transfer bank (`pending`/`confirmed`), potongan BS, deposit toko, dan komisi kru **tidak** memengaruhi $K$ (`TC-17`, `TC-18`).

#### E. Retur BS, Deposit Toko & Selisih Penebusan Gudang (`TC-16`, `TC-19`)
$$\text{BS}_{\text{total}} = \sum (q_{\text{bs}} \times v_{\text{deduction}})$$
$$\text{deducted\_to\_invoice} = \min(\text{BS}_{\text{total}}, \text{Gross}_{\text{invoice}})$$
$$\text{excess\_to\_deposit} = \max(0, \text{BS}_{\text{total}} - \text{Gross}_{\text{invoice}})$$
$$\text{bs\_variance} = \text{bs\_credit\_actual} - \text{bs\_origin\_total}$$
- Kelebihan BS (`excess_to_deposit > 0`) ditambahkan ke `stores.deposit_balance` lewat mutasi `credit` pada `store_deposit_mutations`.
- Jika revisi nota atau bentrok pembayaran (`TC-22`) menghasilkan kelebihan pembayaran non-tunai/tunai yang diselesaikan ke deposit, aturan yang sama menjaga `net_payable` dan saldo deposit tetap non-negatif.

#### F. Pipeline Pencocokan OCR, Levenshtein & Evaluasi CER / IMA (`OcrMatchingService`)
1. **Normalisasi (`OcrMatchingService.normalize`)**:
   - Terapkan Unicode **NFKC** (`unorm.nfkc(raw)`), *full casefold* (`toLowerCase().replaceAll('ß', 'ss')`), dan ringkas spasi berlebih (`replaceAll(RegExp(r'\s+'), ' ').trim()`).
2. **Tahap A — Kamus Alias Gudang**:
   - Lookup ke `product_aliases` berdasarkan `(warehouse_id, normalized_alias)` -> bila cocok persis, skor **`100.00%`** (*Band Green*).
3. **Tahap B — Levenshtein berbasis Unicode Scalar (`Runes`)**:
   - Menghitung jarak edit $d(a, b)$ antar daftar `Runes` (biaya sisip = 1, hapus = 1, ganti = 1):
   $$\text{Similarity}(a, b) = \frac{\left\lfloor \left(1 - \frac{d(a, b)}{\max(|a|, |b|)}\right) \times 100 \times 100 \right\rfloor}{100}\%$$
   (dipotong/truncate hingga 2 desimal, bernilai `0.00%` jika salah satu string kosong).
4. **Pita Warna & Penolakan Skor Rendah**:
   - **Hijau** ($\ge 80.00\%$): kecocokan tinggi.
   - **Kuning** ($50.00\% \le s < 80.00\%$): perlu review khusus Bos.
   - **Merah** ($< 50.00\%$): `matchedProductId = null` (*Tidak Cocok / Wajib dipilih manual atau dihapus*).
5. **Dukungan Evaluasi Proposal (Konfigurasi A / B / C, `OcrAliasManagerScreen`)**:
   - Menggunakan kamus alias **beku (*frozen*)** untuk membandingkan **Konfigurasi A (Exact Match)**, **Konfigurasi B (Levenshtein tanpa Alias)**, dan **Konfigurasi C (Alias Gudang + Levenshtein)**.
   - Log evaluasi per baris (`raw_text`, `normalized_name`, `suggested_product_id`, `matched_product_id`, `was_corrected`) direkam ke `audit_logs` (`action: 'ocr_verification'`) untuk menghitung:
     - **CER (*Character Error Rate*)**: tingkat galat karakter pembacaan mentah OCR terhadap *ground truth* nota.
     - **IMA (*Item Mapping Accuracy*)**: persentase baris barang yang berhasil dipetakan ke produk yang benar sebelum intervensi koreksi manual Bos.
