# V5.2 Original Recipes — progress (batch 3 complete, 60/60)

Updated: 2026-11-30, 12:14 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes-b3`, stacked on `V5.2-Original-Recipes-b2` @ `3bae643`.
Batch 1 tip: `V5.2-Original-Recipes` @ `7af9dde`. Base: `origin/V5.1-TestFlight` @ `b921872`. Never touch `V5.0`. Do not merge. Do not push this turn unless asked.

## Scope

Batch 3 is (1) the last 5 UniTools rows, then (2) the first 55 of the 200 old 4-step MealRoutine originals, in catalog order, to make 60. UniTools attribution was removed once the 5 were rewritten. **This tip: 60/60. Batch 3 is complete.**

Split: 0 UniTools + 325 MealRoutine originals. `schemaVersion` stays 1.

## Texts rewritten this batch (60 / 60)

UniTools (5): ghapama, liboke-de-poisson, ndizi-nyama, rogan-josh, tave-kosi.

Old originals (55): ezogelin-corbasi through patates-oturtma. Latest chunk: tavuk-sis, mantarli-tavuk, tavuk-haslama, pilav-ustu-tavuk, imam-bayildi, zeytinyagli-yaprak-sarma, zeytinyagli-taze-fasulye, zeytinyagli-pirasa, barbunya-pilaki, zeytinyagli-enginar, kabak-kalye, zeytinyagli-bamya, saksuka, turlu, patates-oturtma.

Existing `trDogfoodScore` / `hardIngredientPenalty` kept (zeytinyagli-enginar still hard=1, dog 76). Şakşuka EN summary no longer says “fried”; fry comes from an assign_tags ADD. Tavuk şiş uses “coals” (not “grilled”) for the grill tag. Kabak kalye stays quick only (no “braised”). Olive-oil vine leaves avoids “a cold” so it stays rice+stuffed.

## Photos this batch (60 / 60)

All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`. Commons or empty photos on rewritten rows were replaced with bundled AI photos.

## UniTools attribution removed

Done in `968e8c0`. `unitoolsCategory` is unchanged. `schemaVersion` stays 1.

## After batch 3

145 old 4-step originals remain. First remaining old original: **`etli-taze-fasulye`**. Do not start it in this batch.

Bundle (untracked): `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes-b3.bundle` from `V5.2-Original-Recipes-b2..V5.2-Original-Recipes-b3`. Do not commit the bundle. Do not push. Do not merge.

Helper: `/tmp/batch3/` (not in git).

## Checks

`python3 Tools/catalog_integrity_check.py` — ok after the final chunk. Swift photo checks / XCTest / Xcode cannot run here (`swiftc` missing). Server vitest not run (`server/node_modules` missing).

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch3/` helpers, `V5.2-Original-Recipes.bundle`, `V5.2-Original-Recipes-b2.bundle`, `V5.2-Original-Recipes-b3.bundle`.
