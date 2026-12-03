# V5.2 Original Recipes — progress (batch 2 complete)

Updated: 2026-11-30, 11:37 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes-b2`, stacked on `V5.2-Original-Recipes` @ `7af9dde` (batch 1, left as its own PR).
Base of batch 1: `origin/V5.1-TestFlight` @ `b921872`. Never touch `V5.0`. Do not merge. Do not push this turn unless asked.

## Scope

Batch 2 is the next 60 catalog rows after `spas` (all remaining UniTools in this window): `adobo` through `frango-piri-piri`. **Batch 2 is 60/60, texts and photos.** Five UniTools remain after this batch (not started here): `ghapama`, `liboke-de-poisson`, `ndizi-nyama`, `rogan-josh`, `tave-kosi`.

Split at this tip: 5 UniTools + 320 MealRoutine originals.

## Texts rewritten (60 / 60)

adobo, attieke-poisson, barramundi-on-the-barbie, fattet-hummus, fish-and-chips, garudhiya, koshari, murgh-makhani, plokkfiskur, ratatouille, seekh-kebab, silpancho, milanesa-a-la-napolitana, pad-thai, crni-rizot, miso-soup, spaghetti-carbonara, koettbullar, misir-wat, molokhia, stamppot, chilli-crab, kacamak, kibbeh-bil-sanieh, mchuzi-wa-samaki, schwaebischer-kartoffelsalat, shepherds-pie, shorshe-ilish, tacos-al-pastor, zuercher-geschnetzeltes, khinkali, machanka, poulet-dg, aji-de-gallina, musakhan, paella-valenciana, pierogi-ruskie, sabich, sri-lankan-fish-curry, stegt-flaesk, chorba-frik, encebollado, french-onion-soup, gundruk-soup, kavarma, kitfo, kulajda, lohikeitto, njeguski-steak, saltibarsciai, sate-ayam, selsko-meso, tempura, bhuna-khichuri, bibimbap, bobotie, casado, clam-chowder, dal-bhat, frango-piri-piri.

Next text slug: **`ghapama`** (first of the five remaining UniTools; not part of batch 2).

Tag-tool ADD overrides also cover poulet-dg, stegt-flaesk, and njeguski-steak (`fry`); kavarma and selsko-meso (`stew`); and bobotie (`bake`), because the summaries avoid those trigger words. Tempura is tagged fry from its name. Bhuna-khichuri keeps the existing REMOVE fry / one-pan rule. Clam chowder and dal bhat English summaries avoid "steam/steamed" so they are not tagged steam. Kitfo is a raw-beef dish (food-safety language matches kibbeh-nayyeh). Existing `trDogfoodScore` / `hardIngredientPenalty` kept (including sate-ayam 1, tempura 4, bibimbap 2, paella-valenciana 1).

## Photos (60 / 60)

All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`.

## Remaining after batch 2 (5 UniTools)

ghapama, liboke-de-poisson, ndizi-nyama, rogan-josh, tave-kosi.

Helper: `/tmp/batch2/lib.py` and `/tmp/batch2-meta.json` (not in git). After the final commit, create `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes-b2.bundle` from `V5.2-Original-Recipes..V5.2-Original-Recipes-b2`. Do not commit the bundle. Do not push. Do not merge.

## Checks

`python3 Tools/catalog_integrity_check.py` — ok after this chunk. Swift photo checks / XCTest / Xcode cannot run here (`swiftc` missing). Server vitest not run (`server/node_modules` missing).

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch2/` helpers, `V5.2-Original-Recipes.bundle`, `V5.2-Original-Recipes-b2.bundle`.
