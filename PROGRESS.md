# V5.2 Original Recipes — progress (batch 1 in progress)

Updated: 2026-11-30, 10:30 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes` (from `origin/V5.1-TestFlight` @ `b921872`).
Local HEAD will be the next commit after this file is staged.
Base: `V5.1-TestFlight`. Never touch `V5.0`. Do not merge; user approves merges.

## Push / PR status

`git push` still cannot use credentials (do not hunt for tokens). cursor-github MCP tools were re-checked: the namespace has `create_branch` and `create_pull_request`, but **no** `push_files`, `create_or_update_file`, `create_blob`, `create_tree`, or `create_commit`. `create_branch` can only point a new branch at a SHA that already exists on GitHub, so it cannot upload local commits or JPEG binaries. A PR cannot be opened until the branch is on GitHub. Needed: a way to publish local commit `7e7e9e9` plus follow-up commits (including binaries) to `Bdursun7/Meal-Routine`.

## Done this session (chunk)

### Catalog text rewritten (11 / 60)
- menemen (previous commit, approved sample)
- mercimek-corbasi, iskender-kebab, lahmacun, souvlaki, chapli-kebab, dal-tadka, palak-paneer, manti-turkish, ojja-merguez, beef-stroganoff

Independently authored, not paraphrased from UniTools. Canonical ingredient ids (lahmacun/ojja `pepper` corrected to `peppers`; lahmacun tbsp `biber` corrected to `pepperpaste`). `assign_tags` applied. `photo.bundle={slug}.jpg`.

Next text slug: **`galayet-bandora`**.

Current split: 114 UniTools + 211 MealRoutine originals.

Integrity note: MealRoutine rows are no longer forced to `country=TR`. The Turkish evening pack stays TR; rewritten world recipes keep their authentic ISO country (needed for cuisine diversity). Documented in `Tools/catalog_integrity_check.py`.

### Bundled photos (31 / 60)
Previous 21, plus: kurutob, bryndzove-halusky, gazpacho, lok-lak, ceviche, ema-datshi, frikadeller, gong-bao-chicken, qingzheng-yu, horiatiki-salata.

All 1280×720 JPEG q78. Folder size ~4.9 MB. Next photo slug: **`joojeh-kabab`**.

## Remaining photos
joojeh-kabab, sardinhas-assadas, chivito, fattoush, mapo-tofu, spanakopita, tabbouleh, tortilla-espanola, char-kway-teow, halloumi-grilled, lomo-saltado, bacalhau-a-bras, byrek-me-spinaq, chakhokhbili, fergese, gibanica, pad-krapow-moo, fondue-moitie-moitie, omani-mishkak, wiener-schnitzel, bucatini-all-amatriciana, gemista, jasha-maroo, kaesespaetzle, pizza-margherita, shopska-salata, yangzhou-fried-rice, caldo-verde, spas.

## Remaining texts
galayet-bandora, draniki, kottu-roti, risotto-alla-milanese, cevapi, moules-marinieres, nasi-goreng, ohridska-pastrmka, tarator, kibbeh-nayyeh, then slugs 22–60 (photos for 22–31 already on disk).

## Checks
- `python3 Tools/catalog_integrity_check.py` — ok after this chunk.
- Swift photo checks / Xcode / vitest — still not run on this Linux box.

## Do not commit
`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch1/` helpers.
