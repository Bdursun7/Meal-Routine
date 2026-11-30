# V5.2 Original Recipes — progress (batch 3 in progress)

Updated: 2026-11-30, 12:00 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes-b3` @ current tip, stacked on `V5.2-Original-Recipes-b2` @ `3bae643`.
First b3 commit: `968e8c0` (last 5 UniTools + UniTools attribution removed).
Batch 1 tip: `V5.2-Original-Recipes` @ `7af9dde`. Base: `origin/V5.1-TestFlight` @ `b921872`. Never touch `V5.0`. Do not merge. Do not push this turn unless asked.

## Scope

Batch 3 is (1) the last 5 UniTools rows, then (2) the first 55 of the 200 old 4-step MealRoutine originals, in catalog order, to make 60. After the 5 UniTools were rewritten, UniTools attribution was removed in the same first commit. **This tip: 15/60.**

Split: 0 UniTools + 325 MealRoutine originals. `schemaVersion` stays 1.

## Texts rewritten this batch (15 / 60)

UniTools (5): ghapama, liboke-de-poisson, ndizi-nyama, rogan-josh, tave-kosi.

Old originals (10): ezogelin-corbasi, yayla-corbasi, tarhana-corbasi, sehriye-corbasi, domates-corbasi, dugun-corbasi, tavuk-suyu-corbasi, yesil-mercimek-corbasi, sebze-corbasi, iskembe-corbasi.

Next text slug: **`kuru-fasulye`** (next of the 200 old 4-step originals; 45 of the planned 55 remain in this batch). After the planned 55 (`ezogelin-corbasi` through `patates-oturtma`), the first remaining old original will be `etli-taze-fasulye`.

Existing `trDogfoodScore` / `hardIngredientPenalty` kept (iskembe-corbasi hard=1). Tag-tool ADD overrides from earlier commits still cover ghapama and tave-kosi (`bake`). Sebze çorbası now also tags `potato` because potato is named in the English summary (accurate).

## Photos this batch (15 / 60)

All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`. Commons or empty photos on the 10 old soups were replaced with bundled AI photos.

## UniTools attribution removed

Done in `968e8c0`. Zero UniTools rows remain. Credit gone from Attribution.swift, ProfileView Hakkında, README, envelope `source`, RecipeSeedService defaults, docs/ozgun-turkce-aksam-tarifleri.md, and catalog_integrity_check.py. `unitoolsCategory` is unchanged (course field). `schemaVersion` stays 1.

## Remaining in batch 3 (45 old originals)

kuru-fasulye, nohut-yemegi, tas-kebabi, hunkar-begendi, karniyarik, patlican-musakka, patates-musakka, izmir-kofte, kadinbudu-kofte, sulu-kofte, terbiyeli-kofte, izgara-kofte, adana-kebap, urfa-kebap, ali-nazik, orman-kebabi, et-sote, sac-kavurma, papaz-yahnisi, kuzu-haslama, kuzu-guvec, arnavut-cigeri, etli-yaprak-sarma, lahana-sarmasi, etli-biber-dolmasi, etli-kabak-dolmasi, tavuk-sote, firin-tavuk, tavuk-guvec, cerkez-tavugu, tavuk-sis, mantarli-tavuk, tavuk-haslama, pilav-ustu-tavuk, imam-bayildi, zeytinyagli-yaprak-sarma, zeytinyagli-taze-fasulye, zeytinyagli-pirasa, barbunya-pilaki, zeytinyagli-enginar, kabak-kalye, zeytinyagli-bamya, saksuka, turlu, patates-oturtma.

Helper: `/tmp/batch3/` (not in git). After the final 60/60 commit, create `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes-b3.bundle` from `V5.2-Original-Recipes-b2..V5.2-Original-Recipes-b3`. Do not commit the bundle. Do not push. Do not merge.

## Checks

`python3 Tools/catalog_integrity_check.py` — ok after this chunk (0 UniTools, 325 MealRoutine). Swift photo checks / XCTest / Xcode cannot run here (`swiftc` missing). Server vitest not run (`server/node_modules` missing).

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch3/` helpers, `V5.2-Original-Recipes.bundle`, `V5.2-Original-Recipes-b2.bundle`, `V5.2-Original-Recipes-b3.bundle`.
