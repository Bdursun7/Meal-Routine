# V5.2 Original Recipes — progress (batch 1 complete)

Updated: 2026-11-30, 10:54 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes` (from `origin/V5.1-TestFlight` @ `b921872`).
Base: `V5.1-TestFlight`. Never touch `V5.0`. Do not merge.

## Push / PR status

Push is out of scope this turn (parent is solving the publish path separately). No PR yet: `V5.2-Original-Recipes` is still local only.

A git bundle of the branch is at `/workspace/mealroutine-recipes-audit/V5.2-Original-Recipes.bundle`, created with `git bundle create ... origin/V5.1-TestFlight..V5.2-Original-Recipes` after the final batch-1 commit. Do not commit the bundle file.

Needed to finish the push/PR: a path that can publish the local commits (including JPEGs) to `Bdursun7/Meal-Routine`. After a successful push, open a PR into `V5.1-TestFlight` (do not merge).

## Texts rewritten (60 / 60)

menemen, mercimek-corbasi, iskender-kebab, lahmacun, souvlaki, chapli-kebab, dal-tadka, palak-paneer, manti-turkish, ojja-merguez, beef-stroganoff, galayet-bandora, draniki, kottu-roti, risotto-alla-milanese, cevapi, moules-marinieres, nasi-goreng, ohridska-pastrmka, tarator, kibbeh-nayyeh, kurutob, bryndzove-halusky, gazpacho, lok-lak, ceviche, ema-datshi, frikadeller, gong-bao-chicken, qingzheng-yu, horiatiki-salata, joojeh-kabab, sardinhas-assadas, chivito, fattoush, mapo-tofu, spanakopita, tabbouleh, tortilla-espanola, char-kway-teow, halloumi-grilled, lomo-saltado, bacalhau-a-bras, byrek-me-spinaq, chakhokhbili, fergese, gibanica, pad-krapow-moo, fondue-moitie-moitie, omani-mishkak, wiener-schnitzel, bucatini-all-amatriciana, gemista, jasha-maroo, kaesespaetzle, pizza-margherita, shopska-salata, yangzhou-fried-rice, caldo-verde, spas.

Split: 65 UniTools + 260 MealRoutine originals.

This finishing chunk rewrote the last 29 texts (joojeh-kabab through spas), all independently authored, bilingual, `assign_tags`, `photo.bundle={slug}.jpg`, credit path already `Görsel: MealRoutine`.

Ingredient notes in this chunk: sardinhas and gemista `pepper` (piece) → `peppers` via ID_FIX; lomo fresh herb is `cilantro` not `coriander`; several Mediterranean/salad oils upgraded to `oliveoil` (bacalhau cooking oil, pizza, shopska); fryoil kept for bacalhau potatoes; halloumi EN name is “Halloumi with watermelon” (slug still yields a grill tag); yangzhou EN name is “Yangzhou rice” (slug already in STIR_FRY_SLUGS); joojeh and omani-mishkak keep `hardIngredientPenalty` 1; pad-krapow 1; yangzhou 2; bucatini 4; existing `trDogfoodScore` values kept.

Also tightened souvlaki’s English (and matching Turkish) summary to drop “skewers”, which had been tagging the row `grill`. Tags are now `['bread']`. Steps may still mention skewers.

## Photos (60 / 60)

All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`. 60 files, 10,011,141 bytes (~9.55 MB). Every batch-1 row has a matching `{id}.jpg` bundle, no remote photo URL, author `MealRoutine`.

This finishing chunk adds the last 14 photos: gibanica, pad-krapow-moo, fondue-moitie-moitie, omani-mishkak, wiener-schnitzel, bucatini-all-amatriciana, gemista, jasha-maroo, kaesespaetzle, pizza-margherita, shopska-salata, yangzhou-fried-rice, caldo-verde, spas.

## Next

Batch 1 is complete. Batch 2 may start after this report (next catalog slugs after `spas`, still UniTools). Helper for later runs: `/tmp/batch1/lib.py` and `/tmp/batch1-meta.json` (not in git).

## Checks

`python3 Tools/catalog_integrity_check.py` — ok (325 rows; 65 UniTools + 260 MealRoutine; bilingual summaries/steps/notes; tags match `assign_tags`).

App `MealRoutine/Recipes/ingredients.v1.json` is byte-identical to `server/db/ingredients.v1.json` (312 canonical ids). All 60 batch-1 ingredient ids are canonical (no raw aliases left in those rows).

Swift photo checks / XCTest / Xcode cannot run here (`swiftc` missing). Server vitest not run (`server/node_modules` missing).

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch1/` helpers, `V5.2-Original-Recipes.bundle`.
