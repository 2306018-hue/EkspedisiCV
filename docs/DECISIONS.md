# CV MADI JAYA — ARCHITECTURE & BUSINESS DECISIONS LOG

## Locked Technical Decisions
1. **Mobile Stack**: Flutter (Material 3, Clean Architecture feature-first), `flutter_riverpod`, `go_router`, `sqflite`, `dio`.
2. **Backend Stack**: Laravel REST API (`/api/v1`), Laravel Sanctum, MySQL (`BIGINT` Rupiah, `DB::transaction`, `client_uuid` idempotency).
3. **Navigation**: 4 Bottom Tabs (`Beranda`, `Stok`, `Transaksi`, `Lainnya`) + 1 Center Scan FAB (`#0F4C81`) + 1 Persistent Top Status Bar (no side drawer). `Daftar Toko` & `Detail Toko` live inside Tab `Transaksi` (removed from `Lainnya` to avoid duplication).
4. **Verification Policy**: Run `flutter analyze` / `flutter test` / `php artisan test` only at module completion or when explicitly requested (token-saving).

## Pending Partner Confirmations (7 Edge Cases — Default Rules Until Confirmed)
> Update status to `[CONFIRMED]` after CV Madi Jaya interview (Lampiran A).

1. **Opening Trip Cash (Uang Jalan)**: `[DEFAULT]` Optional field in Trip Preparation (default `Rp0`), added to physical cash formula if > 0.
2. **Arrears Gate Rule (`TC-11`)**: `[DEFAULT]` Hard block new invoices if store has unpaid overdue arrears; Bos can override with mandatory reason logged in `audit_logs`.
3. **Store Visit Without Purchase**: `[LOCKED]` Supported via 3 explicit visit modes (*Penjualan Baru*, *Bayar Piutang Saja*, *Retur BS Saja*).
4. **In-Transit Vehicle Damage**: `[DEFAULT]` Supported as reasoned stock adjustment moving damaged items out of normal vehicle stock.
5. **Quick New Store on Road**: `[LOCKED]` Kru can register a new store directly from Step 1 Visit with auto-generated local code/QR.
6. **Crew Commission Calculation**: `[DEFAULT]` Flexible manual Rupiah input (or simple percentage) by Bos at Trip Closing, paid outside trip cash and deducted from profit.
7. **Invoice Revision Window**: `[DEFAULT]` Kru can only revise invoices while the trip is `active` and before bank validation/subsequent payments; Bos retains full reasoned audit control while trip is open.

## Module 0 Finalized Schema & API Contract Refinements (Approved 2026-12-11)
1. **BS Categories Deduction Value (`FR-MD-02` / `TC-02`)**: `bs_categories` includes `deduction_value` (`BIGINT` MySQL / `INTEGER` SQLite) for per-unit BS deduction pricing.
2. **Product Origin Warehouse (`FR-MD-01` / `FR-FIN-02`)**: `products` includes `warehouse_id` (FK -> `warehouses.id`) to link products to their origin supplier warehouse for BS grouping and redemption.
3. **Warehouse Obligations & BS Redemption Variance (`FR-WH-01` / `FR-WH-04` / `TC-19`)**:
   - `warehouses` tracks `payable_balance` (`BIGINT`/`INTEGER`, default `0`) and API provides `GET /api/v1/warehouses/{warehouse}/obligations` to check unpaid obligations before creating a new warehouse purchase.
   - `warehouse_purchases` includes `payment_status` (`'paid'` | `'partial'` | `'unpaid'`), `paid_amount`, `bs_origin_total`, `bs_credit_actual`, and `bs_variance` (`bs_credit_actual - bs_origin_total`) so redemption variance is recognized in the redemption trip without mutating closed past trips.
4. **Per-Row Mutation Idempotency (`stock_mutations`)**: Every row in `stock_mutations` has its own unique `client_uuid` (`UNIQUE`), rather than duplicating a parent `invoice.client_uuid` across multiple ledger rows; transaction-level idempotency remains enforced via `client_uuid` (`UNIQUE`) on parent transaction tables (`invoices`, `stock_transfers`, `warehouse_purchases`, `payments`, `bs_returns`, `trip_expenses`).
5. **Chrome Web Preview & SQLite Dual-Adapter**: `mobile/` uses `sqflite` on Android and `sqflite_common_ffi_web` (`sqlite3.wasm` + `sqflite_sw.js`) on web, wrapped in `MobileViewportFrame` (`maxWidth: 430`) so field-ops flows run cleanly via `flutter run -d chrome`.
6. **Backend Deferral Note**: PHP/Composer were not present in `PATH` during Module 0; `mobile/` foundation is initialized first, with `backend/` (Laravel + Sanctum + MySQL) ready to scaffold once PHP 8.2+/Composer/MySQL are available.

## Locked Navigation & RBAC Content Specification (Approved 2026-12-11)
- **Layout**: `[ Beranda ]  [ Stok ]   (( 📷 Scan ))   [ Transaksi ]  [ Lainnya ]` + Persistent Top Status Bar.
- **Tab Beranda**: Trip Status Card (Bos: Create Trip -> Prep Checklist -> Start Trip -> Reconcile & Close; Active Bos & Kru: quick road shortcuts *Pindah Mobil*, *Biaya Jalan*, *Rusak di Mobil*) + Role-filtered Summary Cards (Kru: Toko Dilayani, Total Sisa Stok Armada, Kas Jalan; Bos adds Kas Wajib Setor, Transfer Perlu Validasi, Piutang Jatuh Tempo, Estimasi Laba Trip).
- **Tab Stok**: `Stok Normal` (product search, vehicle filter, price & Pak/Bal stock; Bos adds deduction priority & cost info) | `Barang BS` (grouped by destination warehouse & BS category) | `Pindah Mobil` (transfer history + `+ Pindah Barang`).
- **Center FAB (`Scan`)**: Opens 4-step Store Service POS when `Trip: Aktif`; shows reminder Bottom Sheet when trip is inactive (plus Bos *Scan Nota Gudang OCR* shortcut during Prep in Module 4).
- **Tab Transaksi**: Sub-tabs `Riwayat Nota` | `Daftar Toko` | `Tagihan` (+ `Transfer` exclusively for Bos). `Daftar Toko` includes search, filters (`Semua`, `Ada Hutang`, `Ada Deposit`), `+ Tambah Toko`, and **Detail Toko** (`Transaksi`, `Hutang`, `BS & Deposit`, `Harga Khusus` read-only for Kru / editable for Bos).
- **Tab Lainnya**: Shared (`Buku Kas & Biaya Jalan`, `Status Kirim & HP Utama`, `Akun & Keluar`); Bos-only (`Data Master`, `Pembelian Gudang & Kamus Alias`, `Rekonsiliasi / Laba / Komisi / Tutup Trip`, `Cadangkan/Pulihkan & Ganti HP Utama`). No duplicate `Data Toko` menu here.
- **Adaptive Phone & Tablet Layout**: Phones (`width < 600`) use 4 Bottom Tabs + Center Scan FAB; Tablets (`width >= 600`) automatically adapt to a left `NavigationRail` + prominent `Scan` action, 2-column card grids, and centered forms (`maxWidth: 720–840`). Chrome web preview includes a `HP (430px)` / `Tablet (840px)` frame switcher while defaulting to `HP (430px)`.
- **Field Ergonomics Refinements**: Compact 1-row `TopStatusBar`, `Mode Lihat` write-lock banner/guard (`TC-24`), phase-aware `Scan` FAB (`prep` Bos OCR/manual shortcuts), clear `Daftar Toko` (directory) vs `Tagihan` (overdue-first collection queue) separation, and zero developer/module jargon in UI labels.

## Pre-Backend UX, Fleet, PDF & Brand Polish (Approved 2026-12-11)
1. **Simplified Zero-Deposit Visibility**: BS returns cut the invoice directly in daily POS flows; Store Deposit filters, summary cards, and badges stay hidden whenever a store's `deposit_balance == 0` while retaining automatic excess-to-deposit protection (`TC-16`).
2. **Collapsible Bottom Navigation (`AppShell`)**: `TopStatusBar` provides a compact hide/show toggle that collapses the Bottom Navigation Bar + Center Scan FAB (and tablet `NavigationRail`), revealing a floating `Tampilkan Menu` capsule in the bottom-right corner for unobstructed workspace area.
3. **Quick Fleet Allocation (`Alokasi Cepat`)**: `OcrPurchaseScreen` and `WarehousePurchaseScreen` allow one-tap `Semua ke P1` or proportional `Bagi Rata ke Semua Mobil` (with remainder assigned to Priority 1 vehicle) alongside per-line selection, strictly scoped to `trip.vehicles`.
4. **Prep Fleet Count & Editing + Vehicle Type (`Schema v4`)**: `vehicles` adds `vehicle_type` (editable in Master Data alongside Warehouse edit controls). `CreateTripScreen` displays `Membawa X Mobil` quick selectors and `VehiclePrioritySheet` supports adding/removing convoy vehicles while `status == 'prep'`.
5. **PDF Export (`pdf` + `printing` via `PdfExportService`)**: Supports official **CV MADI JAYA — Leles, Garut** letterhead PDF generation for single Store Invoices, Warehouse Purchase notes, and a **Pusat Ekspor PDF** (`All Store Invoices`, `Selected Store Invoices`, and Bos-only `Warehouse Loading Recap`).
6. **Overflow Audit (`<= 430px` down to `360px`)**: `StatusPill`, `StickyBottomBar`, `ConfirmBottomSheet`, list cards, and `TripClosingScreen` summary headers enforce `Flexible`/`Expanded` + `Wrap` + `SingleChildScrollView` against `RenderFlex` overflows.
7. **Bespoke Brand Identity (`MadiJayaLogo`)**: Custom geometric **MJ** vector monogram (`#0F4C81` navy + `#D97706` amber accent) integrated into `LoginScreen`, `TopStatusBar`, `StoreQrSheet`, `PosReceiptScreen`, and PDF documents.

## Pre-Backend Schema & Invariant Hardening (SQLite v5 -> MySQL Reference)
1. **Schema Synchronization for Laravel Backend (Module 5B)**:
   - `trips` adds `client_uuid` (`UNIQUE`, indexed) and enqueues lifecycle/fleet events (`trip_create`, `trip_activate`, `trip_priorities`, `trip_prep_vehicles`) into `sync_queue`.
   - `vehicles` includes `vehicle_type` (`NOT NULL DEFAULT 'Box'`) so MySQL migrations & `/master/bootstrap` match mobile Schema v5.
   - `trip_closings` stores immutable closing financial snapshots (`kas_wajib_setor`, `net_profit`, `crew_commission`, `bs_recap_json`) mirrored on Laravel trip-close endpoints so post-close collections (`TC-21`) never rewrite locked trip figures.
2. **Invoice Revision Cost & Transfer Protection**:
   - `revision_in` re-computes weighted `computeMovingAverageCost` rather than overwriting current vehicle HPP with older invoice cost, and `submitCheckout`/`reviseInvoice` fall back to `products.default_modal_pak` when no prior cost mutation exists.
   - Downward invoice revisions below already-confirmed `bank_transfer` totals credit the transfer excess to `store_deposit_mutations` rather than generating negative physical cash refunds.
3. **Atomic OCR Finalization**: Purchase creation, `product_aliases` learning + alias `sync_queue` enqueue, `ocr_verification` audit logging, and `ocr_drafts` status update execute inside a single atomic SQLite transaction (`LocalPurchaseRepository.createManualPurchaseInTxn`).

## Module 5B — Laravel 13 Backend & Client-UUID Sync Architecture (Implemented 2026-12-12)
1. **Relational Resolution via `client_uuid` & Master Codes**:
   - Mobile SQLite assigns local auto-increment IDs offline that differ from MySQL server PKs. `ClientUuidResolverService` resolves `Trip`, `Store`, `Invoice`, `Payment`, and `StoreVisit` primarily via `client_uuid` (`trip_client_uuid`, `store_client_uuid`, `invoice_client_uuid`, `visit_client_uuid`, `payment_client_uuid`) and resolves master entities (`Warehouse`, `Product`, `Vehicle`, `BsCategory`) via master `code` before falling back to numeric IDs.
   - `SyncPayloadHydrator` on mobile enriches queued `sync_queue` items directly from SQLite before `POST /api/v1/sync/push` so parent `client_uuid`s and full line items are always included regardless of when queue rows were written offline.
2. **Batch Idempotent Sync (`POST /api/v1/sync/push`) & Middleware Contracts**:
   - Individual mutation endpoints use `EnsureIdempotency` (`Idempotency-Key` header / `client_uuid`) backed by `idempotency_keys`, returning `"idempotent_replay": true` on retries (`TC-23`). Batch `/sync/push` checks/records `IdempotencyKey` per item so partial batch failures never block already-committed operations.
   - `EnsurePrimaryWriter` compares `X-Device-Id` against `trips.primary_device_id` on active trips and returns `409 PRIMARY_WRITER_CONFLICT` on unauthorized devices while keeping Bos `handover-device` (`TC-24`) unblocked.
3. **Dual-Mode Mobile Auth, Sync & OCR Upload (`TC-25`)**:
   - `LocalAuthRepository` authenticates against `POST /api/v1/auth/login` + syncs `/api/v1/master/bootstrap` when online and Laravel is reachable, and falls back gracefully to offline demo credentials (`bos`/`kru`) if Laravel is offline in standalone Chrome Web Preview (`local-token-*` prefix).
   - When authenticated with a real Sanctum token, `LocalOcrRepository.finalizeOcrPurchase()` uploads receipt image bytes (real file via `ocr_multipart_io.dart` on Android, minimal PNG simulation image via `ocr_multipart_web.dart` on Chrome) to `POST /api/v1/ocr/upload-photo` before calling `POST /api/v1/ocr/finalize`.

## Final Hardware, Master Sync & UI/UX Craftsmanship Pass (2026-12-12)
1. **Master Data CRUD Sync**: `LocalMasterRepository` enqueues `warehouses`, `products`, `bs_categories`, and `vehicles` mutations (`master_*`) into `sync_queue`, hydrated by `SyncPayloadHydrator` with unique master codes (`code`, `warehouse_code`) and processed Bos-only by `SyncService` in Laravel.
2. **Real Android Hardware Behind `kIsWeb` / Conditional Imports (`core/hardware/`)**:
   - **QR Scanner**: Android uses `mobile_scanner` (`qr_scanner_android.dart` with flashlight + picker fallback), while Chrome Web uses `PosQrSimulatorSheet` (`qr_scanner_web.dart`).
   - **Bluetooth Thermal Printer**: Android uses `print_bluetooth_thermal` + `esc_pos_utils_plus` (`thermal_printer_android.dart`, 58mm/80mm Bluetooth device picker & ESC/POS receipt builder), while Chrome Web uses simulation sheet (`thermal_printer_web.dart`), keeping WA share & PDF export available on both platforms.
   - **Android Manifest Permissions**: Added `INTERNET`, `CAMERA`, `BLUETOOTH`, `BLUETOOTH_ADMIN`, `BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT`, `ACCESS_FINE_LOCATION`, and `usesCleartextTraffic="true"` for local Wi-Fi API testing.
3. **UI/UX Craftsmanship Polish**: Added `AppColors.brandAmber`, floating `snackBarTheme`, 48dp `outlinedButtonTheme`, crisp `3dp` Center Scan FAB ring, 1-second `Kas Wajib Setor` & Bos-only `Estimasi Laba` KPI hero block on `HomeScreen`, interactive checkmarks on POS steps, selected cart badge highlights, `SingleChildScrollView` on POS quick-qty dialog, highlighted Net Payable / Change cards, OCR color-band count summary pills + `ConfirmBottomSheet`, and filter reset actions on `StockScreen`.
4. **Final Brand Logo Assets Integration (`mobile/assets/images/`)**:
   - Configured `flutter_launcher_icons` (`app_icon.png` + `#FFFFFF`/`app_icon_foreground.png` adaptive icon + Chrome web icons) and `flutter_native_splash` (`splash_logo.png` on `#FFFFFF`, Android 12 + Web).
   - Updated `MadiJayaLogo` to display `splash_logo.png` in full branding contexts (`LoginScreen`, `StoreQrSheet`, `PosReceiptScreen`, `PdfExportHubSheet`) and `app_icon_foreground.png` in compact `TopStatusBar` with vector painter fallback (`errorBuilder`).
   - Added `splash_logo.png` (`pw.MemoryImage`) to `PdfExportService` letterheads and `thermal_logo_mono.png` to ESC/POS `imageRaster` (`thermal_printer_android.dart` with text fallback) + Chrome print dialog (`thermal_printer_web.dart`).
5. **Dynamic Product Photos (Offline-First + Laravel Sync, SQLite Schema v6 — 2026-12-12)**:
   - Backend adds nullable `products.image_path` (in `Product::$fillable` and `SyncService::syncProduct`) and Bos-only `POST /api/v1/products/upload-photo` (MIME `jpg,jpeg,png,webp`, max `3 MB`, randomized filename in `storage/app/public/products/`), while `ProductResource` exposes `image_url` to both Bos and Kru without ever exposing `default_modal_pak`.
   - Mobile bumps `LocalSchema` to `v6` (`image_local_path`, `image_url`), uses conditional helper `product_photo_helper.dart` (compressed `600x600`, quality `75` local app directory copy on Android; base64 data URI on Chrome Web Preview), keeps product saves 100% non-blocking offline, uploads pending local photos automatically online in `LocalMasterRepository` and `LocalFinanceRepository`, and displays `ProductThumbnail` on `ProductsScreen`, `StockScreen` (with Store Offer Mode preview dialog hiding modal/HPP), and `PosStep2Catalog`.