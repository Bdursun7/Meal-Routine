# V5.2 Original Recipes — progress (batch 4 in progress)

Updated: 2026-11-30, 12:26 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes-b4`, stacked on `V5.2-Original-Recipes-b3` @ `981b421`.
Batch 3 tip: `V5.2-Original-Recipes-b3` @ `981b421`. Batch 2 tip: `V5.2-Original-Recipes-b2` @ `3bae643`. Batch 1 tip: `V5.2-Original-Recipes` @ `7af9dde`. Base: `origin/V5.1-TestFlight` @ `b921872`. Never touch `V5.0`. Do not merge. Do not push this turn unless asked.

## Scope

Batch 4 is the next 60 old 4-step MealRoutine originals in catalog order, starting at `etli-taze-fasulye` and ending at `toyga-corbasi`. After those 60, the first remaining old original will be `arap-asi`. **This tip: 20/60.**

Split: 0 UniTools + 325 MealRoutine originals. `schemaVersion` stays 1.

## Texts rewritten this batch (20 / 60)

etli-taze-fasulye through hamsili-pilav. Latest chunk: su-boregi, peynirli-gozleme, kiymali-gozleme, patatesli-gozleme, sigara-boregi, pacanga-boregi, kol-boregi, hamsi-tava, hamsi-bugulama, hamsili-pilav.

Next text slug: **`balik-bugulama`**. 40 of the planned 60 remain (`balik-bugulama` through `toyga-corbasi`).

Existing `trDogfoodScore` / `hardIngredientPenalty` kept (hamsi rows still hard=1). Hamsi tava EN name is no longer “Pan-fried”; fry comes from an assign_tags ADD. Sigara böreği and paçanga also get ADD fry plus REMOVE pie/bake, because filo would otherwise force pie+bake and wipe fry. Su böreği keeps baseServings 6.

## Photos this batch (20 / 60)

All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`. Commons or empty photos on rewritten rows were replaced with bundled AI photos.

## Remaining in batch 4 (40)

balik-bugulama, izgara-levrek, palamut-izgara, sucuklu-yumurta, pastirmali-yumurta, kiymali-yumurta, karides-guvec, mercimek-koftesi, kisir, nohutlu-pilav, domatesli-bulgur, ic-pilav, firin-makarna, kiymali-makarna, ev-eristesi, tantuni, ev-usulu-tavuk-doner, patlican-kebabi, icli-kofte, dalyan-kofte, hasanpasa-kofte, elbasan-tava, fasulye-piyazi, kabak-mucver, karnabahar-yemegi, kelle-paca, beyran, tutmac-corbasi, lebeniye-corbasi, ispanak-corbasi, mantar-corbasi, kabak-corbasi, kereviz-corbasi, balik-corbasi, hamsi-corbasi, karalahana-corbasi, misir-corbasi, eriste-corbasi, yuksuk-corbasi, toyga-corbasi.

Helper: `/tmp/batch4/` (not in git). After the final 60/60 commit, create `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes-b4.bundle` from `V5.2-Original-Recipes-b3..V5.2-Original-Recipes-b4`. Do not commit the bundle. Do not push. Do not merge.

## Checks

`python3 Tools/catalog_integrity_check.py` — ok after this chunk. Swift photo checks / XCTest / Xcode cannot run here (`swiftc` missing). Server vitest not run (`server/node_modules` missing).

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch4/` helpers, `V5.2-Original-Recipes.bundle`, `V5.2-Original-Recipes-b2.bundle`, `V5.2-Original-Recipes-b3.bundle`, `V5.2-Original-Recipes-b4.bundle`.
