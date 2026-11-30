# V5.2 Original Recipes — progress (batch 2 in progress)

Updated: 2026-11-30, 11:10 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes-b2`, stacked on `V5.2-Original-Recipes` @ `7af9dde` (batch 1, left as its own PR).
Base of batch 1: `origin/V5.1-TestFlight` @ `b921872`. Never touch `V5.0`. Do not merge. Do not push this turn unless asked.

## Scope

Batch 2 is the next 60 catalog rows after `spas` (all remaining UniTools in this window): `adobo` through `frango-piri-piri`. Five UniTools remain after this batch: `ghapama`, `liboke-de-poisson`, `ndizi-nyama`, `rogan-josh`, `tave-kosi`.

## Texts rewritten (20 / 60)

adobo, attieke-poisson, barramundi-on-the-barbie, fattet-hummus, fish-and-chips, garudhiya, koshari, murgh-makhani, plokkfiskur, ratatouille, seekh-kebab, silpancho, milanesa-a-la-napolitana, pad-thai, crni-rizot, miso-soup, spaghetti-carbonara, koettbullar, misir-wat, molokhia.

Next text slug: **`stamppot`**.

Split so far on this branch: 45 UniTools + 280 MealRoutine originals.

Tag-tool ADD overrides also cover silpancho and milanesa-a-la-napolitana (`fry`), because the summaries avoid "breaded" and "fried". Pad thai uses canonical `ricenoodles`. Carbonara `pepper` (tsp) is `blackpepper`. Existing `trDogfoodScore` / `hardIngredientPenalty` kept (pad-thai 2, carbonara 4, miso-soup 2).

## Photos (20 / 60)

All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`.

Next photo slug: **`stamppot`**.

## Remaining texts (40)

stamppot, chilli-crab, kacamak, kibbeh-bil-sanieh, mchuzi-wa-samaki, schwaebischer-kartoffelsalat, shepherds-pie, shorshe-ilish, tacos-al-pastor, zuercher-geschnetzeltes, khinkali, machanka, poulet-dg, aji-de-gallina, musakhan, paella-valenciana, pierogi-ruskie, sabich, sri-lankan-fish-curry, stegt-flaesk, chorba-frik, encebollado, french-onion-soup, gundruk-soup, kavarma, kitfo, kulajda, lohikeitto, njeguski-steak, saltibarsciai, sate-ayam, selsko-meso, tempura, bhuna-khichuri, bibimbap, bobotie, casado, clam-chowder, dal-bhat, frango-piri-piri.

Helper: `/tmp/batch2/lib.py` and `/tmp/batch2-meta.json` (not in git). Do not paraphrase UniTools. Run `assign_tags`. Set `photo.bundle={slug}.jpg`. Then integrity, commit, continue.

## Checks

`python3 Tools/catalog_integrity_check.py` — ok after this chunk. Swift photo checks / XCTest / Xcode cannot run here (`swiftc` missing). Server vitest not run (`server/node_modules` missing).

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch2/` helpers, `V5.2-Original-Recipes.bundle`, `V5.2-Original-Recipes-b2.bundle`.
