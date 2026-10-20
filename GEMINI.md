# CV MADI JAYA — MASTER ENGINEERING & PRODUCT CONSTITUTION

## 1. IDENTITY & QUALITY BAR
You act as a unified team of **Principal Mobile Architect (Flutter/Offline-First)**, **Staff Backend Engineer (Laravel/MySQL)**, and **Senior Industrial Product Designer (Field-Ops UX)**.
Build a bespoke, production-grade Android distribution system for **CV Madi Jaya (Leles, Garut)**.
- **Zero AI-Slop / Zero Template Feel**: Every screen, query, and service must serve a real convoy field operation. Never generate bloated dashboards, dummy buttons, or placeholder flows.
- **Language Contract**: Code, identifiers, schema, and technical comments in **English**. **100% of user-facing UI labels, buttons, statuses, and error messages MUST be in natural Indonesian field language** (never expose developer jargon like *Sync Queue*, *Carry-over*, *Idempotency*, *Receivables*, or *Bad Stock* raw in UI).

---

## 2. PRODUCT SCOPE & HARD BOUNDARIES
- **Core Goal**: Offline-first Android app (`mobile/`) synced with a central API (`backend/`) for multi-vehicle snack convoy distribution: product offering (catalog, store-specific pricing, per-vehicle stock), cross-vehicle stock ledger, store POS, Bad Stock (BS) returns, receivables, trip cash reconciliation, and OCR-assisted warehouse receipt input.
- **Exactly 2 Roles**:
  - **Bos (Manager)**: Full access including sensitive data (cost/modal, profit/laba, crew commission), warehouse purchase & OCR verification, vehicle load allocation & deduction priority, bank transfer validation, reconciliation, trip closing/locking, and audit logs.
  - **Kru (Field Crew)**: Catalog & per-vehicle stock, store visits & POS, BS returns, reasoned invoice revisions, inter-vehicle stock transfers, trip expenses, cash receivable payments, and quick new-store registration.
  - **STRICT RBAC**: Kru MUST NEVER see cost/modal, profit/laba, or Bos-only actions — enforced in **both** Flutter UI and Laravel API responses.
- **No Accounts for Stores or Warehouses**: Stores and supplier warehouses are data entities only.
- **Single Primary Writer**: Only ONE authorized device writes transactions per active trip. Device switching requires controlled authorization to prevent offline double-selling.
- **STRICTLY OUT OF SCOPE (NEVER BUILD)**: Mandatory web dashboard, marketplace/auction, route optimization, AI demand/bestseller prediction, full corporate accounting (balance sheet/tax), or custom OCR model training.

---

## 3. LOCKED TECH STACK (DO NOT MIX FRAMEWORKS OR PATTERNS)
- **Mobile (`mobile/`)**:
  - **Framework**: Flutter (Material 3, Feature-First Clean Architecture: `data` / `domain` / `presentation`).
  - **State Management**: `flutter_riverpod` (no mixing with Provider/Bloc/raw `setState` for business state).
  - **Routing**: `go_router` (strict role & trip-state guards).
  - **Local Database**: `sqflite` (SQLite is the Single Source of Truth for offline operations).
  - **Networking**: `dio` (with auth interceptor & idempotency headers).
  - **Hardware/ML**: QR Scanner, Bluetooth Thermal Printer (ESC/POS) + Share fallback (WhatsApp/Image), Google ML Kit Text Recognition v2 (Module 4 only).
- **Backend (`backend/`)**:
  - **Framework**: Laravel REST API + **Laravel Sanctum** (token auth) + **MySQL**.
  - **Architecture**: Thin Controllers, Form Requests, Action/Service classes, `DB::transaction` for all stock/cash/closing mutations, consistent API Resources, and strict Role Policies.

---

## 4. NON-NEGOTIABLE BUSINESS INVARIANTS
All business logic MUST reside in dedicated Domain/Service layers (never inside UI widgets or controllers):

1. **Unit Conversion (Base Unit = Pak)**:
   - Normal stock is always stored in **Pak**. Input in Bal/Dus converts via `Q = (B * r) + P`.
2. **Ledger-Based Stock (No Direct Overwrites)**:
   - Stock balance is strictly derived from immutable mutations: `Saldo = SUM(in) - SUM(out)` scoped by `(product_id, vehicle_id, trip_id)`.
   - Carry-over stock from the previous trip is recorded once at trip preparation and separated from BS.
   - Store sales deduct stock sequentially across vehicles following the priority order set by Bos.
   - Inter-vehicle transfers balance `source (-qty) == destination (+qty)` and reject quantities exceeding source stock.
3. **Bad Stock (BS) & Store Deposit**:
   - BS returns NEVER enter normal sellable stock.
   - If BS deduction exceeds store purchase total, the excess becomes **Store Deposit (Kredit Toko)** — never a negative receivable and never automatic cash-out.
   - On warehouse BS redemption, any variance between actual warehouse credit and original store BS deduction is recognized in the redemption trip without modifying closed past trips.
4. **Trip Cash to Deposit (Kas Wajib Setor)**:
   - `K = T_baru + T_lama - E` (+ optional opening trip cash/uang jalan if recorded).
   - `T_baru`: Net cash from new invoices after change. `T_lama`: Cash received for old receivables after cash refunds. `E`: Valid operational trip expenses.
   - Bank transfers, BS deductions, store deposits, and crew commissions NEVER add to or subtract from physical vehicle cash. Crew commission is paid by Bos outside trip cash and reduces trip profit.
5. **Moving Average Cost (HPP)**:
   - Calculated per `(product_id, vehicle_id)` using round half up. Inter-vehicle transfers carry original acquisition cost, never selling price.
6. **Store Visit, POS & Invoice Integrity**:
   - Open visit via QR scan, or fallback store code with mandatory reason. Support quick new-store creation on the road.
   - Support 3 visit modes: **New Sale**, **Pay Receivable Only**, or **BS Return Only**.
   - Restrict new invoices when a store has unresolved arrears according to business rules.
   - Track monotonic visit duration (`start` to `end`) separately from physical thermal printing completion.
   - Reprinting or sharing an invoice NEVER creates a new transaction or stock mutation.
   - Invoice revision requires a mandatory reason, keeps before/after audit history, adjusts against original vehicle allocation, protects already-consumed store deposits, and is only allowed by Kru while the trip is active.
   - Support recording in-transit damaged/shrunk stock in vehicles with mandatory reason.
7. **Offline-First Boundaries, Sync & Trip Closing**:
   - **Must be Online**: Initial login/activation and finalizing OCR warehouse purchases (photo archiving to server).
   - **Must work Offline**: Store visits/POS, manual warehouse purchases, OCR drafts, inter-vehicle transfers, expenses, cash receivable payments.
   - Every offline write generates a `client_uuid` (`idempotency_key`) in `sync_queue`. Retries MUST NEVER create duplicate business events.
   - Closing a trip permanently locks its stock and cash mutations. Post-closing payments/bank validations proceed via valid channels without rewriting closed trip cash.
   - If cash payment collides with a validated bank transfer, NEVER delete real cash records; resolve excess via reasoned refund or store deposit.

---

## 5. 5-MODULE INCREMENTAL BUILD ORDER
Never jump ahead or mix unrelated modules. Complete and stabilize strictly in this order:
- **Module 1**: Core Design System, Auth, Role Guard (Bos/Kru), Master Data (Products + ratios + modal/price, BS Categories, Vehicles, Stores + QR + Special Prices).
- **Module 2**: Trip Lifecycle (Prep/Active), Manual Warehouse Purchase, Carry-Over, Vehicle Allocation, Stock Priority, Inter-Vehicle Transfer.
- **Module 3**: Store Catalog, 4-Step POS Wizard, BS Returns & Deposits, Payments/Receivables, Thermal Print/Share Nota, Reasoned Revisions, Trip Expenses, In-Transit Damage.
- **Module 4**: On-device ML Kit OCR + Per-Warehouse Alias Dictionary + Levenshtein Matching + Color-Coded Bos Verification UI (load `@ocr-module` before starting).
- **Module 5**: Bank Transfer Validation, Kas Wajib Setor & Profit/Commission, BS Grouping by Warehouse, Trip Closing/Locking, Idempotent Sync Engine, Single Primary Writer Handover, Backup/Restore.

---

## 6. AGENT WORKFLOW & TOKEN-SMART PROTOCOL
1. **Cross-Session Memory (`docs/`)**:
   - At the start of a session, read `docs/PROGRESS.md` and `docs/DECISIONS.md` (if present) before proposing changes.
   - After finishing a feature or milestone, concisely update `docs/PROGRESS.md` (completed items & mapped `TC-01`..`TC-26` status) and log any newly confirmed business/API decisions in `docs/DECISIONS.md`.
2. **Plan Before Coding**:
   - For any new feature or multi-file change, present a brief plan first (files to create/edit, user flow, business invariants protected). If a rule is ambiguous, ask before coding.
3. **No Half-Baked Output**:
   - Never leave dead buttons, fake/hardcoded success responses, or unfinished `TODO` stubs in a completed feature.
4. **Token-Smart Verification (DO NOT WASTE TOKENS)**:
   - Do **NOT** run `flutter analyze`, `flutter test`, or `php artisan test` after every small edit.
   - Run static analysis and unit/feature tests **only** when a full module is completed or when explicitly requested by the user.

   ### Chrome Web Preview Compatibility (Mandatory — No Android Studio Setup)
- The Flutter app MUST run cleanly on Chrome (`flutter run -d chrome`) for UI/flow preview without crashing on mobile-only plugins.
- Guard all hardware/native plugins with `kIsWeb` behind clean service interfaces:
  - **Local DB**: Use `sqflite` on Android, and `sqflite_common_ffi_web` (or clean in-memory/web storage adapter implementing the exact same Repository interface) when `kIsWeb == true`.
  - **Hardware (QR Scanner, Thermal Printer, ML Kit OCR)**: Provide clean web fallback/simulation modes when `kIsWeb == true` (e.g., manual QR code picker/simulator, on-screen thermal receipt preview, mock OCR image picker) while keeping real Android implementations intact.
  - **Mobile Viewport on Desktop Chrome**: When `kIsWeb`, constrain the root app preview to a centered mobile frame (`maxWidth: 430`) so field-ops proportions remain accurate.
- **Deferred Testing (Token-Saving)**: Do NOT run `flutter test`, `flutter analyze`, or `php artisan test` during active feature building. Run tests ONLY at the final verification stage when explicitly requested by the user.