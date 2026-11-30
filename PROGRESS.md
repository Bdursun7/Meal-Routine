# V5.2 Original Recipes — progress (batch 1 in progress)

Updated: 2026-11-30, 11:25 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes` (from `origin/V5.1-TestFlight` @ `b921872`).
Local commits: `7e7e9e9`, `69b96f0`, `2ee34e5`, `286bca5`, plus this photo-only chunk.
Base: `V5.1-TestFlight`. Never touch `V5.0`. Do not merge.

## Push / PR status

Inspected cursor-github MCP with GetDynamicTools (full namespace). Writable tools that exist: `create_branch`, `create_pull_request`, plus issue/review/comment helpers. **There is no** `push_files`, `create_or_update_file`, `create_blob`, `create_tree`, `create_commit`, or `update_ref`. `create_branch` can only point a new GitHub branch at a SHA that already exists on the remote (e.g. the tip of `V5.1-TestFlight`); it cannot upload local commits or binary JPEGs. `create_pull_request` cannot run until `V5.2-Original-Recipes` exists on GitHub with these commits.

Needed to finish the push/PR: a path that can publish the local commits (including JPEGs) to `Bdursun7/Meal-Routine`. Do not hunt for git credentials. After a successful push, open a PR into `V5.1-TestFlight` (do not merge).

## Texts rewritten (31 / 60)
menemen, mercimek-corbasi, iskender-kebab, lahmacun, souvlaki, chapli-kebab, dal-tadka, palak-paneer, manti-turkish, ojja-merguez, beef-stroganoff, galayet-bandora, draniki, kottu-roti, risotto-alla-milanese, cevapi, moules-marinieres, nasi-goreng, ohridska-pastrmka, tarator, kibbeh-nayyeh, kurutob, bryndzove-halusky, gazpacho, lok-lak, ceviche, ema-datshi, frikadeller, gong-bao-chicken, qingzheng-yu, horiatiki-salata.

Next text slug: **`joojeh-kabab`**.

Split: 94 UniTools + 231 MealRoutine originals.

Ingredient id fixes already applied in rewritten rows: lahmacun/ojja/gazpacho/horiatiki `pepper` (piece) → `peppers`; lahmacun tbsp `biber` → `pepperpaste`; several Mediterranean `oil` → `oliveoil`; ceviche fresh herb → `cilantro`.

Integrity: MealRoutine rows may keep an authentic ISO country (not forced to TR).

## Photos (46 / 60)
All 1280×720 JPEG q78 under `MealRoutine/Recipes/Photos/`. Folder ~7.4 MB expected after this chunk.

This chunk adds (not yet referenced in the catalog): lomo-saltado, bacalhau-a-bras, byrek-me-spinaq, chakhokhbili, fergese.

Next photo slug: **`gibanica`**.

Remaining photos: gibanica, pad-krapow-moo, fondue-moitie-moitie, omani-mishkak, wiener-schnitzel, bucatini-all-amatriciana, gemista, jasha-maroo, kaesespaetzle, pizza-margherita, shopska-salata, yangzhou-fried-rice, caldo-verde, spas.

Photos already on disk, waiting for text: joojeh-kabab, sardinhas-assadas, chivito, fattoush, mapo-tofu, spanakopita, tabbouleh, tortilla-espanola, char-kway-teow, halloumi-grilled, plus the five in this chunk.

## Remaining texts (29)
joojeh-kabab, sardinhas-assadas, chivito, fattoush, mapo-tofu, spanakopita, tabbouleh, tortilla-espanola, char-kway-teow, halloumi-grilled, lomo-saltado, bacalhau-a-bras, byrek-me-spinaq, chakhokhbili, fergese, gibanica, pad-krapow-moo, fondue-moitie-moitie, omani-mishkak, wiener-schnitzel, bucatini-all-amatriciana, gemista, jasha-maroo, kaesespaetzle, pizza-margherita, shopska-salata, yangzhou-fried-rice, caldo-verde, spas.

Helper for the next run: `/tmp/batch1/lib.py` (builder + `patch()`), plus `/tmp/batch1-meta.json`. Do not paraphrase UniTools text. Run `assign_tags`. Set `photo.bundle={slug}.jpg`. Then integrity check, commit, continue.

## Checks
`python3 Tools/catalog_integrity_check.py` — ok on the current catalog (31 rewritten rows). Swift photo checks / Xcode / vitest still not run on this Linux box.

## Do not commit
`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch1/` helpers.
