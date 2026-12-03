# V5.2 Original Recipes — progress (batch 4 complete)

Updated: 2026-11-30, 13:00 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes-b4`, stacked on `V5.2-Original-Recipes-b3` @ `981b421`.
Batch 3 tip: `V5.2-Original-Recipes-b3` @ `981b421`. Batch 2 tip: `V5.2-Original-Recipes-b2` @ `3bae643`. Batch 1 tip: `V5.2-Original-Recipes` @ `7af9dde`. Base: `origin/V5.1-TestFlight` @ `b921872`. Never touch `V5.0`. Do not merge. Do not push this turn unless asked.

## Scope

Batch 4 is the next 60 old 4-step MealRoutine originals in catalog order, starting at `etli-taze-fasulye` and ending at `toyga-corbasi`. **This tip: 60/60. Batch 4 is complete.** After these 60, the first remaining old original is `arap-asi` (not started).

Split: 0 UniTools + 325 MealRoutine originals. `schemaVersion` stays 1.

## Texts rewritten this batch (60 / 60)

etli-taze-fasulye through toyga-corbasi. Latest chunk: mantar-corbasi, kabak-corbasi, kereviz-corbasi, balik-corbasi, hamsi-corbasi, karalahana-corbasi, misir-corbasi, eriste-corbasi, yuksuk-corbasi, toyga-corbasi.

Existing `trDogfoodScore` / `hardIngredientPenalty` kept (`kelle-paca` and `hamsi-corbasi` hard=1). Commons photos on yüksük and toyga were replaced with bundled AI photos.

## Photos this batch (60 / 60)

All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`. Commons or empty photos on rewritten rows were replaced with bundled AI photos.

## After batch 4

First remaining old original: **`arap-asi`**. Do not start it as part of this batch.

Helper: `/tmp/batch4/` (not in git). Bundle: `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes-b4.bundle` from `V5.2-Original-Recipes-b3..V5.2-Original-Recipes-b4`. Do not commit the bundle. Do not push. Do not merge.

## Checks

`python3 Tools/catalog_integrity_check.py` — ok after this chunk. Swift photo checks / XCTest / Xcode cannot run here (`swiftc` missing). Server vitest not run (`server/node_modules` missing).

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch4/` helpers, `V5.2-Original-Recipes.bundle`, `V5.2-Original-Recipes-b2.bundle`, `V5.2-Original-Recipes-b3.bundle`, `V5.2-Original-Recipes-b4.bundle`.
