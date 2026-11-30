# V5.2 Original Recipes — progress (batch 1 in progress)

Updated: 2026-11-30, 10:50 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes` (from `origin/V5.1-TestFlight` @ `b921872`).
Local commits: `7e7e9e9`, `69b96f0`, plus the forthcoming chunk commit.
Base: `V5.1-TestFlight`. Never touch `V5.0`. Do not merge.

## Push / PR status

cursor-github MCP has `create_branch` and `create_pull_request` only — **no** `push_files`, `create_or_update_file`, `create_blob`, `create_tree`, or `create_commit`. Local commits (including JPEGs) cannot be published through that connector. A PR cannot be opened until the branch exists on GitHub. Do not hunt for git credentials.

## Texts rewritten (21 / 60)
menemen, mercimek-corbasi, iskender-kebab, lahmacun, souvlaki, chapli-kebab, dal-tadka, palak-paneer, manti-turkish, ojja-merguez, beef-stroganoff, galayet-bandora, draniki, kottu-roti, risotto-alla-milanese, cevapi, moules-marinieres, nasi-goreng, ohridska-pastrmka, tarator, kibbeh-nayyeh (raw; food-safety cues in steps).

Next text slug: **`kurutob`**.

Split: 104 UniTools + 221 MealRoutine originals.

## Photos (36 / 60)
Previous plus joojeh-kabab, sardinhas-assadas, chivito, fattoush, mapo-tofu (not all referenced yet). Folder ~5.8 MB. Next photo slug: **`spanakopita`**.

Remaining photos: spanakopita, tabbouleh, tortilla-espanola, char-kway-teow, halloumi-grilled, lomo-saltado, bacalhau-a-bras, byrek-me-spinaq, chakhokhbili, fergese, gibanica, pad-krapow-moo, fondue-moitie-moitie, omani-mishkak, wiener-schnitzel, bucatini-all-amatriciana, gemista, jasha-maroo, kaesespaetzle, pizza-margherita, shopska-salata, yangzhou-fried-rice, caldo-verde, spas.

## Checks
`python3 Tools/catalog_integrity_check.py` — ok after this chunk. Swift/Xcode/vitest not run on Linux.

## Do not commit
`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch1/` helpers.
