# CV MADI JAYA — PROJECT PROGRESS TRACKER

**Current Active Module**: Module 1–5B + 5-Tab Navigation & Dedicated Tab Katalog + Product Food Descriptions & Quick Create + Full Verification Passed — Ready for Release APK Build & Field UAT
**Last Updated**: 2026-12-15

## Module Checklist
- [x] **Module 0 — Setup & Contracts**: ERD (SQLite + MySQL) & `/api/v1` Contract Approved [x], `mobile/` Flutter + `sqflite_common_ffi_web` + Design System + Responsive HP/Tablet AppShell Initialized [x], `backend/` Laravel 13 + Sanctum + MySQL (`madi_jaya_ops`) Initialized [x]
- [x] **Module 1 — Foundation & Master Data (Mobile Local SQLite + Laravel API)**:
  - [x] **Part A**: Login (Sanctum online + local demo fallback with `kDebugMode`) + Logout, Strict RBAC (`TC-01`), Initial Seed Data (`SeedService` & `DatabaseSeeder`), Bos-only CRUD Gudang (`warehouses`), Produk (`products` + live 1 Bal preview + below-cost warning), Kategori BS (`bs_categories` + `deduction_value >= 0` `TC-02`), Armada (`vehicles` + unique code/plate `TC-03`), `Mode Lihat` write lock, and uniform search/status filters
  - [x] **Part B**: `Daftar Toko` (search, debt/deposit filters, `+ Tambah Toko` with auto `client_uuid` & `qr_token`), `Detail Toko` (QR Card via `qr_flutter`, 2 summary cards, 4 history tabs), Bos-only CRUD `Harga Khusus` / read-only for Kru (`TC-04`), and 5 seeded Garut/Leles stores
  - [x] **Backend Sync (Module 5B)**: Sanctum API auth (`/api/v1/auth/login`, `/auth/logout`, `/auth/me`) & `/api/v1/master/bootstrap` sync into SQLite (`DatabaseService.applyBootstrapData`)
- [x] **Module 2 — Trip & Warehouse Manual (Mobile Local SQLite)**:
  - [x] **Trip Lifecycle (`FR-TR-01`, `TC-08`, `TC-09`)**: Create Trip (`prep`), vehicle selection + deduction priority `1..N`, optional `opening_cash`, automatic one-time `carry_over` normal stock (strictly separated from BS), interactive Prep Checklist, Activate (`prep -> active` locking `primary_device_id`), persisted TopStatusBar (`Persiapan • X Mobil` / `Trip Aktif • X Mobil`)
  - [x] **Manual Warehouse Purchase (`FR-WH-01`, `FR-WH-04`, `TC-05`, `TC-07`)**: Warehouse obligation check + settle/confirm gate, Bal/Dus/Pak conversion `Q = (B*r)+P`, per-vehicle allocation, optional BS redemption (`bs_origin_total`, `bs_credit_actual`, `bs_variance` without entering normal stock), round-half-up moving average HPP per `(product_id, vehicle_id)`
  - [x] **Real-Time Stock Ledger & Inter-Vehicle Transfer (`FR-TR-02`, `FR-TR-03`, `TC-10`)**: `SUM(in)-SUM(out)` aggregation per product/vehicle/trip, vehicle filter chips, Bos-only priority editor & HPP detail (stripped for Kru), balanced `transfer_out`/`transfer_in` carrying source HPP & rejecting transfers exceeding source balance
- [x] **Module 3 — Field POS & Operations (Mobile Local SQLite)**:
  - [x] **Part A**: Center `Scan` & `Layani Toko` entry, Step 1 Store Identification (QR simulator, manual code + mandatory reason, `+ Toko Baru`), Arrears Gate + Bos audit-logged override (`TC-11`), 3 Visit Modes (`Belanja Baru`, `Bayar Piutang`, `Retur BS Saja`), Step 2 Catalog with store special prices & stock cap (`TC-12`), Step 3 BS Return & excess-to-deposit (`TC-16`), Step 4 Payment (Tunai quick chips + change `TC-15`, Transfer pending, Piutang + due date), sequential cross-vehicle stock deduction (`TC-09`) + `invoice_item_allocations`, Receipt preview + Thermal Print/Failure simulation + WA Share fallback + idempotent reprint (`TC-13`), and live `Riwayat Nota`
  - [x] **Part B**: Reasoned Invoice Revision (`FR-POS-04`, `TC-14`) adjusting original vehicle allocations + protecting consumed deposits + `audit_logs`, Overdue-first `Tagihan` Collection Tab + `Bayar` flow (`T_lama`), `Buku Kas & Biaya Jalan` (`K = Uang Jalan + T_baru + T_lama - E`, `FR-FIN-01`, `TC-18`), `Rusak di Mobil` (`transit_damage` + `audit_logs`), and live SQLite data in `Detail Toko`, `Tab Stok -> Barang BS` (grouped by Warehouse & BS Category), and `Beranda` metrics
- [x] **Module 4 — OCR Assistance (`@ocr-module`, Mobile Local SQLite)**:
  - [x] Normalization & Matching (`OcrMatchingService`): Unicode NFKC (`unorm_dart`) + full casefold + whitespace collapse, per-warehouse `product_aliases` lookup (`100.00%`), Levenshtein distance on Unicode scalar characters (`Runes`) truncated to 2 decimals, Green (`>=80%`) / Yellow (`50–<80%`) / Red (`<50%`) bands
  - [x] Platform-safe `OcrScannerService`: on-device ML Kit v2 on Android + realistic Chrome Web Receipt Simulator (`3` presets + paste)
  - [x] Bos Verification UI (`OcrPurchaseScreen`): color-coded cards, alias learning per `warehouse_id` (`TC-06`), `ocr_drafts` offline preservation + online finalization gate (`TC-25`, toggleable `Online/Offline` simulation in `Lainnya`), and `Kamus Alias Gudang` + `Simulasi Evaluasi A/B/C` (frozen alias snapshot, `OcrAliasManagerScreen`)
- [x] **Module 5 — Finance, Closing & Resilience**:
  - [x] **Part A (Mobile Local SQLite)**:
    - [x] Bank Transfer Validation (`Tab Transaksi -> Transfer`) & Payment Collision Resolution (`TC-17`, `TC-22`: Deposit vs Refund with mandatory reason & audit log, never deleting real cash)
    - [x] Reconciliation, Profit, Commission & Trip Closing (`FR-FIN-02`, `FR-FIN-03`, `TC-19`, `TC-20`, `TC-21`): `Kas Wajib Setor`, Gross/HPP/Profit, `bs_variance`, Crew Commission outside trip cash, BS Recap per Destination Warehouse, immutable `trip_closings` snapshot, read-only closed history, & post-close settlement preserving old trip cash
    - [x] Idempotent Sync Queue (`sync_queue` + `sync_server_receipts` UUID deduplication `TC-23`) & Bos Controlled Primary Device Handover (`TC-24` + audit logs)
    - [x] JSON Backup & Pre-Write Validated Restore (`TC-26`, off-device warning, schema/FK integrity checks, restore summary)
  - [x] **Part B (Laravel 13 + Sanctum + MySQL Backend & Mobile Sync Integration)**:
    - [x] MySQL schema migrations (`madi_jaya_ops`, termasuk `products.image_path`), **27 Eloquent models**, & `DatabaseSeeder` (`bos`/`kru`, Garut warehouses, products, BS categories, vehicles, stores, aliases)
    - [x] Server middlewares (`EnsureRole`, `EnsureIdempotency`, `EnsurePrimaryWriter` `409` on wrong `X-Device-Id`) & Role-filtered Resources (`ProductResource`, `InvoiceResource`, `FinanceController` strip modal/HPP/profit/commission for Kru; `image_url` exposed cleanly to both roles)
    - [x] Domain Services (`ClientUuidResolverService` parent/child `client_uuid` & code lookup, `MovingAverageCostService`, `StockLedgerService`, `WarehousePurchaseService`, `PosService`, `FinanceClosingService`, `SyncService` batch `/sync/push`) & **59 `/api/v1` endpoints** (including Bos-only `POST /products/upload-photo`)
    - [x] Mobile Integration: Sanctum `/auth/login` + `/master/bootstrap` (with offline/demo fallback), SQLite v6 offline-first product photos (`image_local_path`/`image_url`, `ProductThumbnail`, Store Offer Preview Dialog on `StockScreen`, POS Step 2 thumbnail), `SyncPayloadHydrator` + live Dio `/sync/push` (`TC-23`), & multipart OCR photo archive upload (`/ocr/upload-photo` -> `/ocr/finalize`, `TC-25`)
    - [x] Final Verification: `php artisan test` (**6 tests, 67 assertions passed** dalam `3874 ms`), `flutter test` (**13 tests passed**), `flutter analyze --no-fatal-infos` (**0 error, 0 warning, 73 info**), `flutter build web --no-wasm-dry-run` (**passed**, `43.1s`) — lihat rincian di [HASIL-PENGUJIAN-OTOMATIS-FINAL.md](HASIL-PENGUJIAN-OTOMATIS-FINAL.md)
- [x] **Navigation Overhaul, Tab Katalog & Product Creation UX (SQLite v7)**:
  - [x] **Uniform 5-Tab Navigation (`AppShell` & `app_router.dart`)**: `Beranda` | `Stok` | `Katalog` (`/katalog`) | `Transaksi` | `Lainnya` on both HP (bottom bar + bottom-right blue `Scan QR` FAB on tabs `0..3`) & Tablet (left `NavigationRail` with top `Scan` button).
  - [x] **Product `description` + Photo Form (`ProductFormSheet`)**: Backend migration (`2026_12_15_000001_add_description_to_products_table`) + SQLite v7 `description`, explicit **Kamera**/**Galeri** photo picker + food description field, 1-col sheet (HP) & 2-col 680dp modal (Tablet).
  - [x] **Dedicated `Tab Katalog` + Compact `Tab Stok`**: `CatalogScreen` always open to Bos & Kru even when no trip is active (2/3/4-col gallery + filters `Semua | Dibawa di Mobil | Tidak Dibawa` + warehouse chips + `StoreOfferDialog` zoomable photo without modal/HPP); `StockScreen` cards stripped of thumbnails with `Detail` indicator opening full detail sheet (`Mode Penawaran`).
  - [x] **Searchable Product Picker & Quick `+ Tambah Produk Baru`**: Searchable bottom sheet (`SearchableProductPickerSheet`) + Bos-only quick `+ Produk Baru` in `OcrPurchaseScreen` & `WarehousePurchaseScreen` pre-filling name/warehouse/cost and learning warehouse OCR aliases automatically.

## Black-Box Test Case Status (`TC-01` – `TC-26`)
| Range | Focus Area | Status |
| :--- | :--- | :--- |
| TC-01 – TC-04 | RBAC & Master Data (Products, BS, Fleet, Stores/QR) | BELUM DIUJI |
| TC-05 – TC-07 | Warehouse Purchase, OCR/Alias, BS & Allocation | BELUM DIUJI |
| TC-08 – TC-10 | Trip Persistence, Sequential Stock Deduction, Inter-Vehicle Transfer | BELUM DIUJI |
| TC-11 – TC-14 | Arrears Gate, POS Conversion, Print/Share, Reasoned Revision | BELUM DIUJI |
| TC-15 – TC-20 | Cash/Change, BS Deposit, Bank Validation, Kas Setor, BS Grouping, Trip Lock | BELUM DIUJI |
| TC-21 – TC-26 | Post-Close Settlement, Payment Collision, Idempotent Sync, Single Writer, OCR Gate, Backup/Restore | BELUM DIUJI |