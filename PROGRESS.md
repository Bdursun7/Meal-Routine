# V5.2 Original Recipes — progress (batch 1 not complete)

Updated: 2026-11-30, Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes` (created from `origin/V5.1-TestFlight` @ `b921872`).
Base: `V5.1-TestFlight`. Never touch `V5.0`. Do not merge; user approves merges.

This note exists because batch 1 (first 60 catalog recipes, all originally UniTools) was not finished in one run. Photo-loading code, the approved `menemen` rewrite, and 21 of 60 hero photos are in place. Do not start batch 2 until batch 1 is complete (60 texts + 60 bundled photos + Linux checks + PR).

## Done

### Photo-loading code
- Catalog `photo.bundle` (e.g. `menemen.jpg`) seeds `Recipe.photoURL` as `bundle:{filename}`.
- Bundled credit is exactly `Görsel: MealRoutine`.
- Remote Commons / UniTools HTTPS and personal-import local paths still work.
- `MealRoutine/Recipes/Photos` is a folder reference in `project.pbxproj` and `project.yml`.
- Files: `RecipePhoto.swift`, `RecipeCatalogDTO.swift`, `RecipeSeedService.swift`, `RecipePhotoView.swift`, credit call sites (`RecipeDetailView`, `ThisWeekView`, `MealReplacementView`, `RecipeListView`, `RecommendationCard`), `PresentationRuleTests.swift`, `Tools/recipe_photo_checks.swift`, `Tools/catalog_integrity_check.py`, `Tools/compress_recipe_photo.py`.

### Catalog text rewritten (1 / 60)
- `menemen` — approved sample, independently authored, `provider=mealroutine`, license `MealRoutine original`, attribution `Tarif: MealRoutine (özgün metin)`, photo `{bundle: "menemen.jpg", author: "MealRoutine"}`, tags from `assign_tags`: `quick`, `spicy`, `one-pan`.

Current split: 124 UniTools + 201 MealRoutine originals.

### Bundled photos generated and compressed (21 / 60)
All 1280×720 JPEG, quality 78, in `MealRoutine/Recipes/Photos/{slug}.jpg`. Folder size ~3.4 MB (21 files). Only `menemen.jpg` is referenced by the catalog so far; the other 20 are ready for later text rewrites and are committed so they are not lost.

1. menemen
2. mercimek-corbasi
3. iskender-kebab
4. lahmacun
5. souvlaki
6. chapli-kebab
7. dal-tadka
8. palak-paneer
9. manti-turkish
10. ojja-merguez
11. beef-stroganoff
12. galayet-bandora
13. draniki
14. kottu-roti
15. risotto-alla-milanese
16. cevapi
17. moules-marinieres
18. nasi-goreng
19. ohridska-pastrmka
20. tarator
21. kibbeh-nayyeh (raw mezze plating, not cooked)

Style: 16:9, soft natural side window light, rustic wood/home table, homemade slightly messy plating, ~40° above, no text/watermark/logo/hands/brands. Menemen is stirred/home-style, not shakshuka.

## Next (do these before opening a “batch 1 complete” PR)

1. Generate and compress remaining photos, starting at slug **`kurutob`** (22 of 60), then: bryndzove-halusky, gazpacho, lok-lak, ceviche, ema-datshi, frikadeller, gong-bao-chicken, qingzheng-yu, horiatiki-salata, joojeh-kabab, sardinhas-assadas, chivito, fattoush, mapo-tofu, spanakopita, tabbouleh, tortilla-espanola, char-kway-teow, halloumi-grilled, lomo-saltado, bacalhau-a-bras, byrek-me-spinaq, chakhokhbili, fergese, gibanica, pad-krapow-moo, fondue-moitie-moitie, omani-mishkak, wiener-schnitzel, bucatini-all-amatriciana, gemista, jasha-maroo, kaesespaetzle, pizza-margherita, shopska-salata, yangzhou-fried-rice, caldo-verde, spas.
2. Independently author original bilingual recipes for slugs 2–60 (next text slug: **`mercimek-corbasi`**), following the 8 approved format rules. Do not paraphrase UniTools text. Canonical ingredient ids. Run `assign_tags`. `provider=mealroutine`. `photo.bundle = "{slug}.jpg"`, no remote url. Keep slugs and `unitoolsCategory`.
3. Patch all 60 rows into `recipes.v1.json` in one consistent pass (or incrementally; integrity/photo checks are data-driven).
4. Re-run Linux checks: `python3 Tools/catalog_integrity_check.py`, ingredient dictionary parity + catalog id resolution, and `Tools/run_recipe_photo_checks.sh` if `swiftc` is available.
5. Push and open the batch-1 PR into `V5.1-TestFlight` (draft or regular; do not merge).

If a usage/quota limit is hit: stop immediately, update this file (done slugs + next slug), commit a progress note, and report. Do not push a catalog that fails checks.

## Checks run on Linux (this stop)

- `python3 Tools/catalog_integrity_check.py` — ok (325 bilingual summaries/steps; providers 124 + 201).
- Ingredient dictionary: `MealRoutine/Recipes/ingredients.v1.json` bytes-equal to `server/db/ingredients.v1.json`; every catalog ingredient id resolves (canonical or sourceIds). Menemen uses canonical ids (`egg`, `tomato`, `oliveoil`, …).
- `Tools/run_recipe_photo_checks.sh` — not run (`swiftc` not available on this Linux box).
- `server` vitest (`migrations.test.ts`) — not run (`server/node_modules` missing). Python reimplementation of the two catalog/ingredient assertions passed.
- Swift/XCTest/Xcode build, on-device photo display, and IPA/app-size impact — not verified here.

## Do not commit

`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`. These are in `.git/info/exclude`.

## Sample images on the box (for review)

- `/workspace/mealroutine-recipes-audit/MealRoutine/Recipes/Photos/menemen.jpg`
- `/workspace/mealroutine-recipes-audit/MealRoutine/Recipes/Photos/mercimek-corbasi.jpg`
- `/workspace/mealroutine-recipes-audit/MealRoutine/Recipes/Photos/lahmacun.jpg`
