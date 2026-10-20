---
trigger: glob
globs: "**/*.php"
description: Laravel REST API Clean Architecture, MySQL Ledger & Transaction Integrity, RBAC Security, and Idempotent Sync rules for CV Madi Jaya.
---

# LARAVEL BACKEND & MYSQL INTEGRITY STANDARDS

## 1. ARCHITECTURE & CLEAN CODE
- **Thin Controllers**: Controllers only receive validated `FormRequest` input, call a single `Action` or `Service` class, and return an `ApiResource` JSON response. **Zero business logic or complex queries in Controllers.**
- **Folder Structure (`backend/app/`)**:
  - `Http/Controllers/Api/V1/`
  - `Http/Requests/` (strict validation + Indonesian user-friendly messages)
  - `Http/Resources/` (role-aware response serialization)
  - `Services/` or `Actions/` (domain rules: `StockLedgerService`, `TripCashService`, `MovingAverageCostService`, `SyncService`, `TripClosingService`)
  - `Policies/` & `Middleware/` (strict `Bos` vs `Kru` enforcement)
- **API Versioning & Envelope**: Prefix all routes with `/api/v1`. Return consistent JSON responses:
  - Success: `{ "data": ..., "message": "..." }`
  - Error: `{ "message": "Pesan bahasa Indonesia yang jelas", "errors": {...}, "code": "ERROR_CODE" }`

---

## 2. STRICT RBAC SECURITY (ZERO DATA LEAKAGE)
- Use **Laravel Sanctum** token authentication on all protected endpoints.
- **Hard Server-Side Isolation**: Never rely on Flutter UI to hide sensitive fields.
  - Endpoints for warehouse purchases, OCR verification, vehicle stock priority, bank transfer validation, trip closing, profit/commission reports, and device handover MUST be blocked (`403 Forbidden`) for `Kru` via Middleware/Policies.
  - `ProductResource`, `TripSummaryResource`, and `InvoiceResource` MUST strictly strip `modal` / `moving_avg_cost`, `profit` / `laba`, and `commission` whenever `$request->user()->isKru()`.

---

## 3. MYSQL DATA TYPES & TRANSACTIONAL INTEGRITY
- **Monetary Precision**: Store all Rupiah values as `BIGINT` (integer Rupiah) or `DECIMAL(15,2)` — **NEVER `FLOAT` or `DOUBLE`**. Use **round half up** (`PHP_ROUND_HALF_UP`) for moving average cost calculations.
- **Atomic Transactions**: Wrap ALL multi-table mutations (warehouse purchase, vehicle allocation, POS invoice, invoice revision, inter-vehicle transfer, BS return, payment/validation, trip closing) inside `DB::transaction()`. Use `lockForUpdate()` when checking stock availability or trip lock status.
- **Append-Only Stock Ledger**:
  - Never mutate a raw `stock_qty` column directly. Every movement inserts an immutable row into `stock_mutations` (`product_id`, `vehicle_id`, `trip_id`, `type`, `qty_pak`, `unit_cost`, `reference_type`, `reference_id`).
  - Carry-over stock from a closed trip is seeded once into the new trip's preparation ledger and strictly separated from `bs_returns`.
  - Inter-vehicle transfers MUST assert `source_qty_out == destination_qty_in` and reject any transfer exceeding current source ledger balance.

---

## 4. OFFLINE-FIRST IDEMPOTENT SYNC & SINGLE PRIMARY WRITER
- **Idempotency (`client_uuid`)**:
  - Every offline-capable write endpoint MUST accept a unique `client_uuid` (in payload or `Idempotency-Key` header) enforced by a `UNIQUE` database index.
  - If a retried sync request arrives with an already-processed `client_uuid`, return the previously committed resource (`200 OK` with `"idempotent_replay": true`) WITHOUT creating duplicate invoices, payments, or stock mutations (`TC-23`).
- **Single Primary Writer Enforcement (`TC-24`)**:
  - Active `trips` store `primary_device_id`. Any trip write request from a different `X-Device-Id` MUST be rejected with `409 Conflict` (`"Perangkat ini bukan HP Utama Pencatat untuk perjalanan aktif."`).
  - Provide a Bos-only controlled device handover endpoint that logs the device switch in `audit_logs`.
- **OCR Photo Archive Gate (`TC-25`)**:
  - Finalizing an OCR warehouse purchase MUST validate that the receipt photo file is successfully uploaded and stored on server storage before committing stock mutations.

---

## 5. TRIP LOCKING, POST-CLOSING & PAYMENT COLLISION INTEGRITY
- **Trip Lock (`TC-20`)**: Once a trip transitions to `closed`, reject any new sales, stock mutations, revisions, or trip expenses linked to that `trip_id` (`422 Unprocessable Entity`).
- **Post-Closing Settlements (`TC-21`)**: Receivable payments or bank transfer validations occurring after a trip is closed MUST be recorded in their own settlement ledger and attributed to the receiving/current period without altering the closed trip's `kas_wajib_setor`.
- **Cash vs. Bank Collision (`TC-22`)**: If a store paid cash on the road and Bos later validates a bank transfer for the same invoice, NEVER delete or alter the recorded physical cash payment; resolve the overpayment via a reasoned `refund` or `store_deposit` ledger entry.
- **Audit Trail**: Persist immutable `audit_logs` (actor, timestamp, reason, before/after JSON snapshots) for invoice revisions, arrears overrides, in-transit vehicle damage, device handovers, and trip closings.