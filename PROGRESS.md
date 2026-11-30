# V5.2 Original Recipes — progress (batch 1 in progress)

Updated: 2026-11-30, 11:15 Europe/Istanbul (UTC+3).

Branch: `V5.2-Original-Recipes` (from `origin/V5.1-TestFlight` @ `b921872`).
Local commits: `7e7e9e9`, `69b96f0`, `2ee34e5`, plus this chunk.
Base: `V5.1-TestFlight`. Never touch `V5.0`. Do not merge.

## Push / PR status

cursor-github MCP has `create_branch` and `create_pull_request` only — **no** `push_files`, `create_or_update_file`, `create_blob`, `create_tree`, or `create_commit`. Local commits (including JPEGs) cannot be published through that connector. A PR cannot be opened until the branch exists on GitHub. Do not hunt for git credentials.

## Texts rewritten (31 / 60)
Previous 21, plus: kurutob, bryndzove-halusky, gazpacho, lok-lak, ceviche (raw fish; food-safety cues), ema-datshi, frikadeller, gong-bao-chicken, qingzheng-yu, horiatiki-salata.

Next text slug: **`joojeh-kabab`**.

Split: 94 UniTools + 231 MealRoutine originals.

## Photos (41 / 60)
Previous plus spanakopita, tabbouleh, tortilla-espanola, char-kway-teow, halloumi-grilled. Folder ~6.6 MB.

Next photo slug: **`lomo-saltado`**.

Remaining photos: lomo-saltado, bacalhau-a-bras, byrek-me-spinaq, chakhokhbili, fergese, gibanica, pad-krapow-moo, fondue-moitie-moitie, omani-mishkak, wiener-schnitzel, bucatini-all-amatriciana, gemista, jasha-maroo, kaesespaetzle, pizza-margherita, shopska-salata, yangzhou-fried-rice, caldo-verde, spas.

Remaining texts: joojeh-kabab through spas (29). Photos already on disk for joojeh-kabab through halloumi-grilled (and earlier).

## Checks
`python3 Tools/catalog_integrity_check.py` — ok after this chunk. Swift/Xcode/vitest not run on Linux.

## Do not commit
`NOTES.md`, `sample-menemen.*`, `Tools/__pycache__/`, `/tmp/batch1/` helpers.
