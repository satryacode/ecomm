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
Note: superpowers 7.0.2 became available during Task 5; following it from here. Workspace stays in docs/ (OUTFILE override per task.md). C: drive nearly full: flutter runs use TEMP=D:\Projects\ecomm\.scratch\tmp.
Task 5: review of cadfc41 CHANGES_NEEDED (Important: lime cursor/selection; weaker sold-out marking). Fix round 1 dispatched.
Task 5: minor (deferred): ink splash/hover hidden under opaque photo (menu_card.dart:37-65)
Task 5: minor (deferred, Task 7): photo drops below 4:3 in narrow cards; worst ~143px at window ~1151px; use childAspectRatio <= 0.70 or computed extent
Task 5: minor (deferred, Task 9): login_view.dart local border: OutlineInputBorder() makes corners change on focus; delete it
Task 5: minor (deferred, Task 8): ListTile(selected:true) draws text in accent; override selectedColor
Task 5: minor (deferred): card overflows at text scale 2.5x; input radius/focused border untested; short-card test does not assert full width; tabBarTheme dead after Task 7; Task 11 countdown bar must set accent explicitly
Task 5: fix round 1/5 (2 addressed, 0 open; commits cadfc41..1366514)
Ruling: tenth colour AppColors.soldOutCard accepted though not in spec §7.3 table — spec §7.2/§4.1 require sold-out to stay loud — if wrong, one constant to remove
Task 5: complete (commits a832687..1366514, review clean)
Task 5: minor (deferred): sold-out name/price contrast ~3.9:1 on tint; tint lightness nearly equals page background
Task 6: complete (commits 608bf51..aab81f4, review clean)
Task 6: minor (deferred): steppers enabled while isSubmitting (carried from CartView); selected section shown by colour only; stepper width shifts with digits; card/page colours used as sidebar text colours
Ruling (Task 7): category selection lives above AppShell, and SnackBars must not cover total/Bayar, with screen-level tests for both — Review Focus 5 and 3 — if wrong, small layout rework
Task 7: review of dbe7761: Needs fixes (Important: cart editable while Bayar in flight; change lost on Selesai). Ruling: guard addToCart/increase/decrease while isSubmitting — spec §6.1 order lock; brief did not ask — if wrong, three early returns to remove. Fix round 1 dispatched.
Task 7: minor (deferred): app_shell.dart Scaffold moved to content column (kept); Riwayat/Keluar tappable during Bayar (Task 8 to check content switch in flight); fixed aspect ratio 0.68 leaves blank space and squeezes photo at text scale > 1
Task 7: fix round 1/5 (1 addressed, 0 open; commits dbe7761..f59fdab)
Task 7: complete (commits b8b2fa4..f59fdab, review clean)
Task 7: minor (deferred): menu refresh completing during Bayar can still clamp cart lines (stock sync); cards/steppers look enabled while ignored
Task 8: review of ce3bab5: Needs fixes (Important: Back on Riwayat leaves the app instead of returning to Katalog). Fix round 1 dispatched.
Task 8: minor (deferred): catalogue scroll resets after visiting Riwayat; Riwayat looks enabled while ignored during Bayar; 401 on Riwayat does not end session (same as base)
Task 8: minor (Task 12 must cover): README.md:160,164 still list history_view.dart and transaction_detail_sheet.dart
Task 8: fix round 1/5 (1 addressed, 0 open; commits ce3bab5..274d607)
Task 8: complete (commits dc876d1..274d607, review clean)
Task 8: minor (deferred): Back on Katalog still leaves the app and drops token/cart (as at base); verify browser Back in Task 12
Task 9: complete (commits e780ac7..37ab72c, review clean)
Task 9: minor (deferred): order list capped at 176px with no scroll cue; square QR box letterboxes a portrait QRIS poster (README note); payment page stacks below 1024 instead of narrow message (accepted)
Ruling (Task 11): countdown state stays in the view model / above the LayoutBuilder so a resize cannot restart it — reviewer heads-up
Task 10: complete (commits b5031ea..4d60708, review clean)
Task 10: minor (deferred): clock counts callbacks not elapsed time (coalesced ticks after a stall/suspend let the QR outlive 60 s; timer.tick would fix); no view-model test calls cancel() inside onExpired (Task 11 widget tests cover the flow)
Task 11: complete (commits 628ba0c..08b8531, review clean)
Ruling: keep 409 -> _endSale on expiry retry — brief and spec §6.3 ("same as Ubah pesanan") mandate it, no money mis-recorded — if wrong, cashier re-enters an order after a lost cancel response; a fix needs a status/reason field from the server (owner decision, report to owner)
Ruling: AppColors.accentText #4F6B0A accepted — brief asks for a darker readable accent, §7.3 allows tidying — if wrong, one constant
Task 11: minor (deferred): failure SnackBar covers ~21px of Ubah pesanan/Batal at 1024x640; leaving-screen widget test does not exercise dispose
Ruling: Task 12 split — implementer does Steps 1-3 and 5; controller does Step 4 (backup, migrate ecomm, real browser run) — keeps the one real-database command in the controller's hands
Task 12 Step 4: backup .scratch/ecomm-before-photos.sql, then artisan migrate on ecomm (2 migrations) — transactions/transaction_items checksums identical before/after; 21/22 items have image; Yakult renamed
Task 12: implementer found real photos lack CORS under artisan serve (confirmed by controller with curl); CorsTest only requested a missing file
Ruling: fix with backend/server.php serving public/images with the CORS header — keeps spec §5.4 location and URL — if wrong, one file to delete; other web servers need their own header. Fix dispatched.
Task 12: review of 55745e9: Needs fixes (Important: README.md:75 wrong about re-running db:seed — it stops on duplicate kasir). Fix round 1 queued behind CORS fix.
Task 12: minor (include in fix round, one-line doc edits): parent spec :233-236 exits list and :206 409 scoping; :552/:463 stale text; README:134 narrow message scope; seeder trademark comment (CORS fix covers)
Task 12: minor (deferred, owner): new spec §6.3/§6.5/§3.7 differ from code (409 exception; in-flight window unreachable); sweep comment about failed photo not asserted
CORS fix: complete (commits 55745e9..dbd2346, review APPROVED)
CORS fix: minor (deferred): header only for lowercase forward-slash /images/ paths; no cache headers
Task 12: fix round 1/5 (5 addressed, 0 open; commits dbd2346..6206c69)
Task 12 Step 4: debug web server died out of memory; verifying with a release web build of a temp copy (.scratch/webrun, baseUrl port 8123) served by php -S on 5173, API on 8123 (port 8000 held by a server not started by this session)
Minor (deferred): payment_view.dart:16 and :268 doc comments stale about exits; parent spec :31 still says keranjang
Task 12 Step 4: done (Chrome pane, 1280x800, release build of temp copy). Seen: photos load, 4 columns, Susu Kotak placeholder, Minuman Yogurt, order panel updates, QRIS counts down, warning colour under 15 s, expiry returns with order kept + message not covering Bayar, expired sale #11 stored as failed, Riwayat detail panel, browser Back from Riwayat -> Katalog with order intact, no console errors. Not verifiable here: old Yakult sales in Riwayat (this local db has none paid). Selesai not pressed.
Task 12: complete (commits 958b285..6206c69, review clean)
Observation for final review: Riwayat list row amounts render very small and grey at 1280x800
Final review (ca7f885..6206c69, opus): ready with fixes. 0 Critical; Important: Riwayat amounts unreadable (history_pane.dart:151). Minor: stale exit comments (payment_view.dart:16,:267); Keluar live during Bayar; clock counts callbacks not elapsed time; root task.md stale. All rulings upheld; other deferred minors triaged "can wait".
Ruling: final fix wave covers the Riwayat amounts, stale comments, Keluar guard and timer.tick clock; root task.md is NOT deleted — it is the owner's handoff file and deleting it is their call — if wrong, one file removal before merge
Final fix wave: complete (commits 6206c69..73b8ff2, scoped re-review: all addressed)
Final verification at 73b8ff2: flutter analyze clean, flutter test 225 pass, backend artisan test 84 pass (504 assertions); Riwayat amounts re-checked in browser at 1280x800
Minor (deferred): home_view.dart:166-169 comment "Nothing else leaves a pending sale" stale; Keluar/section buttons look enabled while ignored during Bayar
Status: all 12 tasks complete. Branch not pushed, not merged. task.md kept.
Owner approved (2026-11-28): task.md removed, main fast-forwarded to this branch.
