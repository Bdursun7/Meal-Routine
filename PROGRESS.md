# V5.2 Original Recipes — progress (batch 3 in progress)

Updated: 2026-11-30, 12:15 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes-b3`, stacked on `V5.2-Original-Recipes-b2` @ `3bae643`.
Batch 1 tip: `V5.2-Original-Recipes` @ `7af9dde`. Base: `origin/V5.1-TestFlight` @ `b921872`. Never touch `V5.0`. Do not merge. Do not push this turn unless asked.

## Scope

Batch 3 is (1) the last 5 UniTools rows, then (2) the first 55 of the 200 old 4-step MealRoutine originals, in catalog order, to make 60. UniTools attribution was removed once the 5 were rewritten. **This tip: 25/60.**

Split: 0 UniTools + 325 MealRoutine originals. `schemaVersion` stays 1.

## Texts rewritten this batch (25 / 60)

UniTools (5): ghapama, liboke-de-poisson, ndizi-nyama, rogan-josh, tave-kosi.

Old originals (20): ezogelin-corbasi, yayla-corbasi, tarhana-corbasi, sehriye-corbasi, domates-corbasi, dugun-corbasi, tavuk-suyu-corbasi, yesil-mercimek-corbasi, sebze-corbasi, iskembe-corbasi, kuru-fasulye, nohut-yemegi, tas-kebabi, hunkar-begendi, karniyarik, patlican-musakka, patates-musakka, izmir-kofte, kadinbudu-kofte, sulu-kofte.

Next text slug: **`terbiyeli-kofte`**. 35 of the planned 55 old originals remain in this batch (`terbiyeli-kofte` through `patates-oturtma`). After those 55, the first remaining old original will be `etli-taze-fasulye`.

Existing `trDogfoodScore` / `hardIngredientPenalty` kept. EN names for kuru-fasulye and nohut-yemegi dropped the word “stew” (forbidden in the name/summary checker); stew comes from “braised” in the summary. Hünkar beğendi is tagged `stew` only (charred aubergine, not baked). Kadınbudu uses “patties” so it tags `fry` without saying “fried”.

## Photos this batch (25 / 60)

All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`. Commons or empty photos on rewritten rows were replaced with bundled AI photos.

## UniTools attribution removed

Done in `968e8c0`. `unitoolsCategory` is unchanged. `schemaVersion` stays 1.

## Remaining in batch 3 (35 old originals)

terbiyeli-kofte, izgara-kofte, adana-kebap, urfa-kebap, ali-nazik, orman-kebabi, et-sote, sac-kavurma, papaz-yahnisi, kuzu-haslama, kuzu-guvec, arnavut-cigeri, etli-yaprak-sarma, lahana-sarmasi, etli-biber-dolmasi, etli-kabak-dolmasi, tavuk-sote, firin-tavuk, tavuk-guvec, cerkez-tavugu, tavuk-sis, mantarli-tavuk, tavuk-haslama, pilav-ustu-tavuk, imam-bayildi, zeytinyagli-yaprak-sarma, zeytinyagli-taze-fasulye, zeytinyagli-pirasa, barbunya-pilaki, zeytinyagli-enginar, kabak-kalye, zeytinyagli-bamya, saksuka, turlu, patates-oturtma.

Helper: `/tmp/batch3/` (not in git). After the final 60/60 commit, create `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes-b3.bundle` from `V5.2-Original-Recipes-b2..V5.2-Original-Recipes-b3`. Do not commit the bundle. Do not push. Do not merge.

## Checks

`python3 Tools/catalog_integrity_check.py` — ok after this chunk. Swift photo checks / XCTest / Xcode cannot run here (`swiftc` missing). Server vitest not run (`server/node_modules` missing).

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch3/` helpers, `V5.2-Original-Recipes.bundle`, `V5.2-Original-Recipes-b2.bundle`, `V5.2-Original-Recipes-b3.bundle`.
