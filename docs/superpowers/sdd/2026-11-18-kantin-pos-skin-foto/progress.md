# SDD ledger — plan: docs/superpowers/plans/2026-11-18-kantin-pos-skin-foto.md

Spec: docs/superpowers/specs/2026-11-18-kantin-pos-skin-foto-design.md (reachable). Branch feat/kantin-backend, main == branch at ca7f885 (ff-merged by owner's request). Workspace is permanent per owner memory: do NOT delete at Finish.

## Pre-flight scan

| Pair / task | Produces vs consumes | Finding |
|---|---|---|
| T1 -> T3 | `menu_items.image`, `$fillable` image | consistent |
| T2 -> T3 | name->filename map; FOTO-SUMBER.md columns (item name, filename) | T3 tests grep both in the file; consistent |
| T1,T3 share MenuItemTest/SchemaTest/SeederTest | different test files per task except none shared | ok |
| T4 -> T5 | MenuImage(url, soldOut), placeholder key | consistent |
| T5 -> T7 | MenuCard + old CatalogView grid (ratio 0.95, 220px) | CONFLICT: new taller card overflows in old grid, and T5 says old catalog_view_test must still pass |
| T5,T7 share main.dart | T5 theme, T7 home | sequential, ok |
| T6 -> T7,T8 | AppShell, OrderPanel, AppSection | consistent |
| T7,T9,T11 share payment_view_test.dart / payment_view.dart | sequential edits | ok |
| T7 -> T8 | T7 pushes old HistoryView, T8 deletes it | consistent |
| T8 test list | "replaces any old history view test" | none exists (only history_view_model_test); harmless |
| T10 -> T11 | startCountdown/secondsLeft/isExpired/stopCountdown | consistent |
| T12 | runs `migrate` on ecomm | spec 5.5 explicitly approves; backup first; not reseed |
| Each task self-consistency | T1 CORS test hits a 404 route; global HandleCors should still add header | verify in impl; adapt if the header is missing |

Ruling: Task 5 may minimally adjust the OLD CatalogView grid (childAspectRatio) so the new MenuCard does not overflow and old tests stay green — T7 deletes that grid anyway — plan T5 step 4 requires green suite — if wrong, a throwaway one-line change.
Ruling: Task 12 Step 4 migrate on `ecomm` proceeds after a mysqldump — spec 5.5 owner-approved; additive column plus name/image update — if wrong, restore from dump.
Backend phpunit.xml pins DB_DATABASE=ecomm_test (verified), so artisan test cannot touch ecomm.

## Progress
Task 1: complete (commits ca7f885..0d74c81, review clean)
Task 1: minor (deferred): null-image test also passes if image_url key absent (MenuItemTest ~179); no assertOk in different-host test (~187); filename not rawurlencoded in MenuItemResource:20 (slugs are safe)
Task 2: complete (commits 0d74c81..9162afd, review clean; implementer self-reported DONE_WITH_CONCERNS but no fix needed)
Task 2: minor (deferred): jus-mangga.jpg tablecloth pattern resembles a known commercial plaid (not a logo, borderline); Es Susu Coklat Commons title carries a cafe name into FOTO-SUMBER.md (cosmetic); width obtained via local resize not literal ?width=400 URL (disclosed, no impact)
Task 3: complete (commits 9162afd..88385fb, review clean)
Task 3: resolved myself - reviewer flagged (unverifiable) whether a real-DB command ran against ecomm; phpunit.xml pins DB_DATABASE=ecomm_test for all artisan test runs, so this is structurally safe regardless of shell history. No action needed.
Task 3: minor (deferred): down() runs an unconditional UPDATE for all 22 names incl. Susu Kotak (harmless no-op)
Task 4: stopped by owner before completion (handed off to another laptop) - no commits made, working tree clean. Resume by dispatching the Task 4 implementer fresh (task-4-brief.md already written) once work continues.
Env (this laptop, 2026-11-28): Laragon PHP C:/laragon/bin/php/php-8.3.37-Win32-vs16-x64/php.exe, mysqldump in C:/laragon/bin/mysql/mysql-8.4.3-winx64/bin, Flutter C:/src/flutter/bin/flutter. superpowers skill not installed: SDD run by hand. Baseline at d051070: backend 81 pass, flutter 72 pass, analyze clean. ecomm here is a fresh local db (migrate:fresh --seed run once at setup, before task.md was read).
Task 4: complete (commits d051070..e1016e9, review APPROVED)
Task 4: minor (deferred): menu_image_test cannot catch loss of SizedBox.expand (tight constraints in _wrap; add Align and assert first-pump size); loading frameBuilder box untested
