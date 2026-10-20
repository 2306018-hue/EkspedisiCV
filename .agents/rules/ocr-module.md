---
trigger: manual
description: On-device ML Kit OCR, Per-Warehouse Alias Dictionary, Levenshtein Matching, Bos Verification UI, and CER/IMA Evaluation hooks (Module 4 only).
---

# MODULE 4 — OCR ASSISTANCE, ALIAS DICTIONARY & EVALUATION HOOKS

## 1. ARCHITECTURAL ROLE (PLUG-IN TO MODULE 2)
- OCR is strictly an **input assistant** that pre-fills the existing Manual Warehouse Purchase form built in Module 2.
- **NEVER** train or integrate custom cloud/AI OCR models. Use **Google ML Kit Text Recognition v2 (on-device)**.
- **Bos-Only Access**: OCR scanning, verification, and alias updates are strictly restricted to the `Bos` role.

## 2. TEXT NORMALIZATION & MATCHING PIPELINE
Execute strictly in this order for every non-empty parsed item line:
1. **Capture & Preserve Raw Text**: Store raw ML Kit output per line (required for CER evaluation).
2. **Normalize**: Apply Unicode **NFKC**, **full casefold** (lowercase), and collapse repeated whitespace.
3. **Step A — Per-Warehouse Alias Lookup**: Query `product_aliases` scoped strictly to `(warehouse_id, normalized_alias)`. Exact match scores **`100.00%`**.
4. **Step B — Levenshtein Fallback**: If no alias matches, compute edit distance `d(a, b)` using Unicode scalar characters (cost = 1 for insertion, deletion, substitution) against candidate product names:
   `Similarity(a, b) = (1 - (d(a, b) / max(|a|, |b|))) * 100%` (truncated to 2 decimal places).
5. **Visual Confidence Bands** (indicator of name matching only, NOT OCR truth):
   - **Green (`>= 80%`)**: High match — quick verify.
   - **Yellow (`50% to < 80%`)**: Medium match — highlight for Bos review.
   - **Red (`< 50%`)**: Unmatched/low — require manual product selection or line removal.

## 3. BOS VERIFICATION UX & OFFLINE GATE (`TC-06`, `TC-25`)
- **Card-Based Review UI**: Never dump raw OCR text blocks. Render each parsed line as a clean editable card with a left color-coded strip (Green/Yellow/Red), showing: detected text, suggested product (tap to change), quantity, unit (`Bal`/`Dus`/`Pak`), and purchase price.
- **Mandatory Human Verification**: Bos MUST explicitly review/confirm product, quantity, unit, and price before finalizing.
- **Alias Learning**: When Bos corrects or maps an unmatched line and approves, upsert `(warehouse_id, normalized_raw_text -> product_id)` into `product_aliases` (scoped per warehouse; never overwrite global aliases blindly).
- **Online Finalization Gate (`TC-25`)**:
  - Finalizing an OCR purchase REQUIRES internet connectivity to archive the receipt photo to the Laravel server.
  - If offline, block finalization with a clear Indonesian message, preserve the work as a **Draft** (`Draf Nota`), and remind the user that **Input Pembelian Manual** remains available offline.

## 4. BUILT-IN EVALUATION SUPPORT (PROPOSAL SECTION 3.4.2)
To make Capstone evaluation (CER & IMA) effortless and objective:
- Keep the matching engine cleanly testable across **3 isolated configurations** using identical raw OCR input and normalization:
  - **Config A**: OCR + Exact product name match only.
  - **Config B**: OCR + Levenshtein (no alias dictionary).
  - **Config C**: OCR + Frozen per-warehouse alias dictionary -> Levenshtein fallback.
- Support a **frozen alias snapshot** flag during evaluation runs so test corrections do not leak into subsequent test receipts on the same evaluation set.
- Log per-line raw OCR text, normalized text, pre-correction top candidate, and post-correction Bos decision.