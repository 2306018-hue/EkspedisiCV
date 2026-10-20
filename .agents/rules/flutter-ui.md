---
trigger: glob
globs: "**/*.dart"
description: Flutter Clean Architecture, Field-Ops UI/UX Design System, 4-Tab Navigation, and Indonesian UX Writing rules for CV Madi Jaya.
---

# FLUTTER ARCHITECTURE & FIELD-OPS UI/UX STANDARDS

## 1. VISUAL IDENTITY & DESIGN TOKENS (ANTI-TEMPLATE / SUNLIGHT-READABLE)
Build a crisp, tactile, high-contrast **Light Mode** interface optimized for outdoor/sunlight visibility and one-handed operation by non-technical field users.
- **STRICT BAN (Anti-AI-Slop)**: No decorative gradients, no glassmorphism, no neon accents, no heavy drop shadows, no random decorative illustrations, no unnecessary charts on operational screens.
- **Locked Color Palette (Material 3 Tokens)**:
  - `primary`: `#0F4C81` (Deep Industrial Blue — trust, primary CTAs, active tabs)
  - `primaryContainer`: `#E6F0FA` (Subtle highlight for selected chips/cards)
  - `canvas` / `scaffoldBackground`: `#F8FAFC` (Clean off-white, reduces outdoor glare)
  - `surface`: `#FFFFFF` (Cards & sheets, paired with subtle `1px` border `#E2E8F0` instead of heavy elevation)
  - `textPrimary`: `#0F172A` (High-contrast slate black)
  - `textSecondary`: `#475569` (Supporting labels, metadata)
  - `success`: `#15803D` / bg `#DCFCE7` (Synced, Paid, OCR Green >=80%)
  - `warning`: `#B45309` / bg `#FEF3C7` (Pending Sync, Overdue Warning, OCR Yellow 50–<80%)
  - `danger`: `#B91C1C` / bg `#FEE2E2` (Arrears Block, Sync Failed, BS/Error, OCR Red <50%)
- **Typography**:
  - Font family: `Plus Jakarta Sans` (fallback system sans-serif).
  - **Tabular Figures Mandatory**: Apply `FontFeature.tabularFigures()` to ALL Rupiah prices, quantities, stock counts, and totals so numbers align cleanly.
  - Emphasize operational numbers: Prices & stock counts `16–20sp Bold`; secondary metadata `12–13sp Medium`; never use tiny `<12sp` text for important values.
- **Spacing, Ergonomics & Adaptive Phone/Tablet Layout**:
  - Strict `8dp` spacing grid (`8`, `12`, `16`, `24`). Card radius `12dp`, button/input radius `10dp`.
  - Minimum touch target: **`48dp–56dp`** for all buttons, steppers, and list actions (thumb-friendly while standing).
  - **Responsive Phone + Tablet**:
    - Compact phones (`width < 600`): 4 Bottom Tabs + Center Scan FAB (`68dp` bar), single-column cards.
    - Tablets / Large screens (`width >= 600`): Left `NavigationRail` with prominent `Scan` action at the top + 2-column card grids (`ResponsiveGrid`) + centered readable forms (`maxWidth: 720–840`) so cards never over-stretch awkwardly.
  - **Keyboard & Sticky CTA**: Every form/wizard uses scrollable body + `StickyBottomBar` (`54dp` primary button + optional running summary) so the soft keyboard never traps or hides primary CTAs.

---

## 2. LOCKED NAVIGATION ARCHITECTURE (4 TABS + 1 CENTER SCAN FAB + TOP STATUS BAR)
Never add a cluttered side navigation drawer. Use **4 Bottom Navigation Tabs + 1 Prominent Center FAB (`Scan`)** filtered automatically by role (**Bos** vs **Kru**):
`[ Beranda ]  [ Stok ]   (( 📷 Scan ))   [ Transaksi ]  [ Lainnya ]`

1. **Tab Beranda** (*Pusat Aksi Hari Ini*):
   - **Kartu Status Perjalanan**:
     - *Belum Ada Trip (Bos)*: tombol Buat Perjalanan Baru.
     - *Fase Persiapan (Bos)*: checklist persiapan (Stok Sisa Kemarin, Beli Gudang Manual/OCR, Alokasi & Prioritas Mobil) + tombol Mulai Perjalanan.
     - *Fase Aktif (Bos & Kru)*: info trip aktif + 3 pintasan cepat jalan (*Pindah Mobil*, *Biaya Jalan*, *Rusak di Mobil*); khusus **Bos** ditambah tombol *Rekonsiliasi & Tutup Trip*.
   - **Kartu Ringkasan Angka**:
     - *Kru*: Toko Dilayani, Total Sisa Stok Armada (Pak), Kas Jalan (tanpa modal/laba).
     - *Bos*: Semua milik Kru + Kas Wajib Setor, Transfer Perlu Validasi, Piutang Jatuh Tempo, dan Estimasi Laba Trip.
2. **Tab Stok** (*Penawaran Produk & Muatan Armada*):
   - Sub-tab `Stok Normal`: cari produk, filter per mobil (`Semua`, `Mobil 1`, ...), tampil harga jual & sisa stok per mobil (Pak/Bal). Khusus **Bos**: tombol atur *Urutan Potong Mobil* & info modal di detail.
   - Sub-tab `Barang BS`: daftar retur BS dikelompokkan per Gudang Tujuan & Kategori BS.
   - Sub-tab `Pindah Mobil`: riwayat perpindahan antar-mobil + tombol `+ Pindah Barang`.
3. **Tombol Tengah `📷 Scan` (Center FAB — `#0F4C81`)**:
   - Saat `Trip: Aktif` (**Bos & Kru**): langsung membuka alur 4 langkah layanan toko (*Scan QR & Info Toko / Kode + Alasan / + Toko Baru Cepat* -> *List Barang / Keranjang* -> *Perhitungan Retur BS* -> *Pembayaran & Cetak Nota*).
   - Saat Trip belum aktif: tampilkan Bottom Sheet pengingat mulai perjalanan (dan pintasan *Scan Nota Gudang OCR* khusus **Bos** saat fase Persiapan pada Modul 4).
4. **Tab Transaksi** (*Seluruh Urusan Pelanggan & Toko*):
   - Sub-tab **Kru**: `Riwayat Nota` | `Daftar Toko` | `Tagihan`
   - Sub-tab **Bos**: `Riwayat Nota` | `Daftar Toko` | `Tagihan` | `Transfer`
   - Sub-tab `Daftar Toko`: pencarian cepat (nama/pemilik/kode), filter (`Semua`, `Ada Hutang`, `Ada Deposit`), tombol `+ Tambah Toko`. Klik toko membuka **Detail Toko** (header info toko + tombol *Lihat/Cetak QR* + *Layani Toko Ini*, 2 kartu ringkasan *Total Hutang* & *Saldo Deposit*, serta 4 sub-tab: `Transaksi`, `Hutang`, `BS & Deposit`, dan `Harga Khusus` — Kru lihat saja, Bos bisa edit).
5. **Tab Lainnya** (*Keuangan, Data Master & Sistem*):
   - **Bos & Kru**: Buku Kas & Biaya Jalan, Status Kirim & HP Utama, Akun & Keluar. (Tanpa menu Data Toko karena sudah berada di Tab `Transaksi` -> `Daftar Toko`.)
   - **Tambahan Khusus Bos** (tersembunyi dari Kru): Data Master (Produk + Modal/Harga, Kategori BS, Armada, Gudang), Pembelian Gudang & Kamus Alias, Rekonsiliasi / Laba / Komisi / Tutup Trip, serta Cadangan/Pemulihan & Ganti HP Utama.

- **Persistent Top Status Bar (1 Compact Row)**: Thin, single-line top strip showing:
  - Active Trip Badge (e.g., `Trip Aktif • 3 Mobil`)
  - Sync/Network Pill (Green: *Tersimpan*, Amber: *X Menunggu Sinyal*, Red: *Gagal Kirim*)
  - Primary Device & Role Pill (*HP Utama • Bos* vs *Mode Lihat • Kru*)
- **Mode Lihat (Non-Primary Writer) Guard**: When `!isPrimaryWriter`, display a thin amber warning strip below `TopStatusBar` and disable/guard all offline transaction write actions (`Scan`, `Pindah Mobil`, `Biaya Jalan`) to prevent double-selling (`TC-24`).

---

## 3. FIELD-READY INTERACTION PATTERNS (LOW COGNITIVE LOAD)
- **One Screen = One Primary Goal**: Place **1 full-width Sticky Bottom CTA** (`52–56dp` height) at the bottom of every form or wizard step.
- **4-Step Linear POS Wizard**: Never put store checkout on one long scrolling page. Split clearly with a top step indicator:
  - `1. Toko` (QR Scan / Code + Reason / Quick New Store -> show arrears block & deposit -> choose *Penjualan Baru*, *Bayar Piutang*, or *Retur BS Saja*)
  - `2. Barang` (Catalog with store special prices + per-vehicle stock -> `+`/`-` steppers & `Bal`/`Pak` toggle)
  - `3. Retur BS` (Optional BS categories -> live deduction preview -> clear banner if excess becomes *Deposit Toko*)
  - `4. Bayar & Nota` (Payment mode + quick cash chips: *Uang Pas*, *Rp50.000*, *Rp100.000* -> live change calculation -> instant Nota screen with **Cetak Termal** & **Bagikan WA**)
- **Tap Over Type**: Prefer steppers (`+`/`-`), segmented toggles (`Bal` / `Pak`), and quick-reason chips for invoice revisions or manual store codes.
- **Safety Confirmation Bottom Sheets**: Critical actions (*Tutup & Kunci Trip*, *Revisi Nota*, *Validasi Transfer*, *Ganti HP Utama*) MUST show a clear summary Bottom Sheet with bold numbers before executing.
- **Indonesian Field UX Writing Dictionary**:
  - `Carry-over` -> **Stok Sisa Kemarin**
  - `Bad Stock` -> **Retur / BS**
  - `Receivables` -> **Tagihan Toko**
  - `Sync Queue` -> **Menunggu Sinyal**
  - `Single Primary Writer` -> **HP Utama Pencatat**
  - `Deposit / Store Credit` -> **Deposit Toko**
  - `Inter-vehicle Transfer` -> **Pindah Antar-Mobil**

---

## 4. FLUTTER CLEAN CODE & ARCHITECTURE RULES
- **Folder Structure (`mobile/lib/`)**:
  - `core/` (`design_system/`, `database/`, `network/`, `router/`, `utils/`)
  - `features/<feature_name>/` (`data/`, `domain/`, `presentation/`)
  - Build `core/design_system/` components (`AppButton`, `AppCard`, `StatusPill`, `MoneyText`, `QuantityStepper`, `ConfirmBottomSheet`, `EmptyStateView`) FIRST and reuse them consistently across all screens.
- **Strict Separation of Concerns**:
  - **Zero Business Logic in Widgets**: No SQL queries, no stock/cash math, no Dio calls inside `presentation/screens/` or `presentation/widgets/`.
  - Keep widgets small and composable (split any widget exceeding ~150 lines into focused private/shared widgets).
- **State & Resilience**:
  - Use `flutter_riverpod` (`AsyncNotifier` / `Notifier`) with immutable state classes.
  - Every screen MUST explicitly render `loading`, `empty`, `error` (with retry button), and `offline` states gracefully.
  - Use `go_router` redirect guards so Kru can never navigate to Bos-only routes and inactive trips cannot open active POS routes.