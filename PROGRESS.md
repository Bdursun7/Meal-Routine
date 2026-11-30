# V5.2 Original Recipes — progress (batch 3 in progress)

Updated: 2026-11-30, 11:43 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes-b3`, stacked on `V5.2-Original-Recipes-b2` @ `3bae643` (batch 2, left as its own PR).
Batch 1 tip: `V5.2-Original-Recipes` @ `7af9dde`. Base: `origin/V5.1-TestFlight` @ `b921872`. Never touch `V5.0`. Do not merge. Do not push this turn unless asked.

## Scope

Batch 3 is (1) the last 5 UniTools rows, then (2) the first 55 of the 200 old 4-step MealRoutine originals, in catalog order, to make 60. After the 5 UniTools are gone, UniTools attribution is also removed. **This commit: 5/60** (the last UniTools + attribution cleanup). The 55 old originals have not started.

Split at this tip: 0 UniTools + 325 MealRoutine originals. `schemaVersion` stays 1.

## Texts rewritten this batch (5 / 60)

ghapama, liboke-de-poisson, ndizi-nyama, rogan-josh, tave-kosi.

Next text slug: **`ezogelin-corbasi`** (first of the 200 old 4-step MealRoutine originals; first of the 55 in this batch). After the planned 55 (`ezogelin-corbasi` through `patates-oturtma`), the first remaining old original will be `etli-taze-fasulye`.

Tag-tool ADD overrides also cover ghapama and tave-kosi (`bake`), because the summaries avoid “oven”/“bake”. Rogan-josh keeps the existing ADD `curry`. Liboke English summary uses steam (wanted). Ndizi mentions curry powder (wanted). Existing `trDogfoodScore` / `hardIngredientPenalty` kept.

## Photos this batch (5 / 60)

All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`: ghapama.jpg, liboke-de-poisson.jpg, ndizi-nyama.jpg, rogan-josh.jpg, tave-kosi.jpg.

## UniTools attribution removed

Zero UniTools rows remain, so the credit is gone from:

- `MealRoutine/Support/Attribution.swift` (empty/`unitools` provider now falls back to `Tarif: MealRoutine (özgün metin)`; About no longer has a UniTools line, landing URL, or CC BY-SA link)
- `MealRoutine/Features/Profile/ProfileView.swift` Hakkında section
- README verbatim “Recipe data: UniTools…” lines and the 124+201 catalog counts (now 325 MealRoutine originals)
- Envelope-level `source` in `recipes.v1.json` (provider MealRoutine, license MealRoutine original)
- `RecipeSeedService` defaults (`mealroutine` / `MealRoutine original` / `Tarif: MealRoutine (özgün metin)` instead of UniTools / CC BY-SA)
- `docs/ozgun-turkce-aksam-tarifleri.md`
- `Tools/catalog_integrity_check.py` (expects 0 UniTools, 325 MealRoutine, and an envelope that does not claim UniTools or CC BY-SA)

`unitoolsCategory` is unchanged (course field). `schemaVersion` stays 1.

## Remaining in batch 3 (55 old originals)

ezogelin-corbasi, yayla-corbasi, tarhana-corbasi, sehriye-corbasi, domates-corbasi, dugun-corbasi, tavuk-suyu-corbasi, yesil-mercimek-corbasi, sebze-corbasi, iskembe-corbasi, kuru-fasulye, nohut-yemegi, tas-kebabi, hunkar-begendi, karniyarik, patlican-musakka, patates-musakka, izmir-kofte, kadinbudu-kofte, sulu-kofte, terbiyeli-kofte, izgara-kofte, adana-kebap, urfa-kebap, ali-nazik, orman-kebabi, et-sote, sac-kavurma, papaz-yahnisi, kuzu-haslama, kuzu-guvec, arnavut-cigeri, etli-yaprak-sarma, lahana-sarmasi, etli-biber-dolmasi, etli-kabak-dolmasi, tavuk-sote, firin-tavuk, tavuk-guvec, cerkez-tavugu, tavuk-sis, mantarli-tavuk, tavuk-haslama, pilav-ustu-tavuk, imam-bayildi, zeytinyagli-yaprak-sarma, zeytinyagli-taze-fasulye, zeytinyagli-pirasa, barbunya-pilaki, zeytinyagli-enginar, kabak-kalye, zeytinyagli-bamya, saksuka, turlu, patates-oturtma.

Helper: `/tmp/batch3/lib.py` and `/tmp/batch3/r00_05.py` (not in git). After the final 60/60 commit, create `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes-b3.bundle` from `V5.2-Original-Recipes-b2..V5.2-Original-Recipes-b3`. Do not commit the bundle. Do not push. Do not merge.

## Checks

`python3 Tools/catalog_integrity_check.py` — ok after this chunk (0 UniTools, 325 MealRoutine). Swift photo checks / XCTest / Xcode cannot run here (`swiftc` missing). Server vitest not run (`server/node_modules` missing).

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch3/` helpers, `V5.2-Original-Recipes.bundle`, `V5.2-Original-Recipes-b2.bundle`, `V5.2-Original-Recipes-b3.bundle`.
