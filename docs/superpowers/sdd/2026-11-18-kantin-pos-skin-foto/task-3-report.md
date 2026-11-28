# Task 3 report: Seeder names the photos; one data migration for `ecomm`

## Summary

Implemented per `task-3-brief.md`:

1. `backend/database/seeders/MenuItemSeeder.php` — every tuple extended to `[name, category, price, stock, image|null]` using Task 2's verbatim map. The last row is seeded directly as `'Minuman Yogurt'` (image `minuman-yogurt.jpg`) — new clones never see the name "Yakult". `Susu Kotak` stays `image => null`.
2. `backend/database/migrations/2026_11_18_100001_fill_menu_item_images_and_rename_yakult.php` — new migration, anonymous `Migration` class, with its **own embedded** name→image map (does not call or reuse the seeder). `up()`: fills `image` by name for every mapped entry (skipping the `null` for `Susu Kotak`), **then** renames `Yakult` → `Minuman Yogurt` (the Yakult image fill happens before the rename, so the lookup still finds the row). `down()`: renames `Minuman Yogurt` back to `Yakult` first, then nulls `image` for every name in the map (which includes `Yakult`, already renamed back by that point).
3. Tests added:
   - `backend/tests/Feature/SeederTest.php`: `test_no_trademark_names_are_seeded`, `test_every_seeded_image_file_exists_and_is_small`, `test_every_photo_is_attributed`, `test_no_orphan_photo_files`.
   - `backend/tests/Feature/MenuImageMigrationTest.php` (new): `test_fills_images_and_renames_yakult`, `test_touches_no_transaction_rows`, `test_is_safe_on_an_empty_database`, `test_down_restores_the_old_name_and_clears_images`, `test_migration_map_matches_the_seeder`. All load the migration via `$m = require database_path('migrations/<file>'); $m->up();` as the brief specifies.

No real `ecomm` database command (`migrate`, `migrate:fresh`, `db:seed`) was run against it. Only `artisan test` was run, against `ecomm_test` (phpunit.xml pins `DB_DATABASE=ecomm_test`). I did have to start the local XAMPP `mysqld` process (`C:/xampp/mysql/bin/mysqld.exe --defaults-file=my.ini --standalone`, run in background) because it was not running at the start of this session — no data was touched on the `ecomm` schema, only `ecomm_test` was exercised by the test runs below.

## TDD evidence

### RED

Seeder tests, with the seeder still unmodified (git-stashed) and the migration file moved aside:

```
cd /d/Projects/ecomm/backend && C:/xampp/php/php.exe artisan test --filter=SeederTest
```
```
   FAIL  Tests\Feature\SeederTest
  ✓ seeds 22 menu items with 12 food and 10 drink
  ✓ seeds one cashier account
  ✓ seeds paid transactions dated today and earlier
  ✓ seeded menu prices match spec
  ⨯ no trademark names are seeded
  ⨯ every seeded image file exists and is small
  ⨯ every photo is attributed
  ⨯ no orphan photo files
  ...
  Tests:    4 failed, 4 passed (39 assertions)
```

Migration tests, with the migration file not present yet:

```
cd /d/Projects/ecomm/backend && C:/xampp/php/php.exe artisan test --filter=MenuImageMigrationTest
```
```
   FAILED  Tests\Feature\MenuImageMigrationTest > is safe on an empty database        ErrorException
  require(...2026_11_18_100001_fill_menu_item_images_and_rename_yakult.php): Failed to open stream: No such file or directory
  ... (same for the other 4 tests in the file)
  Tests:    5 failed (1 assertions)
```

### GREEN

After implementing the seeder change and the migration:

```
cd /d/Projects/ecomm/backend && C:/xampp/php/php.exe artisan test --filter=SeederTest
```
```
   PASS  Tests\Feature\SeederTest
  ✓ seeds 22 menu items with 12 food and 10 drink
  ✓ seeds one cashier account
  ✓ seeds paid transactions dated today and earlier
  ✓ seeded menu prices match spec
  ✓ no trademark names are seeded
  ✓ every seeded image file exists and is small
  ✓ every photo is attributed
  ✓ no orphan photo files
  Tests:    8 passed (168 assertions)
```

```
cd /d/Projects/ecomm/backend && C:/xampp/php/php.exe artisan test --filter=MenuImageMigrationTest
```
```
   PASS  Tests\Feature\MenuImageMigrationTest
  ✓ fills images and renames yakult
  ✓ touches no transaction rows
  ✓ is safe on an empty database
  ✓ down restores the old name and clears images
  ✓ migration map matches the seeder
  Tests:    5 passed (14 assertions)
```

Full backend suite:

```
cd /d/Projects/ecomm/backend && C:/xampp/php/php.exe artisan test
```
```
  Tests:    81 passed (467 assertions)
  Duration: 16.85s
```

## Files changed

- `backend/database/seeders/MenuItemSeeder.php` — tuples extended with `image`; last row renamed to `Minuman Yogurt` directly.
- `backend/database/migrations/2026_11_18_100001_fill_menu_item_images_and_rename_yakult.php` — new migration (own embedded map; fill-then-rename `up()`; rename-then-null `down()`).
- `backend/tests/Feature/SeederTest.php` — 4 new tests appended.
- `backend/tests/Feature/MenuImageMigrationTest.php` — new file, 5 tests.

Commit: `88385fb feat(backend): seed menu photos and migrate existing data without reseeding`

## Self-review

- Verified the migration's `up()` fills images before the rename by construction (the loop runs first, the rename statement comes after it in source order), and `test_fills_images_and_renames_yakult` exercises exactly this ordering trap (inserts a `Yakult` row with `image = null`, runs `up()`, asserts both the new name and a non-null image).
- `test_touches_no_transaction_rows` compares full `transactions` and `transaction_items` table snapshots (via `DB::table(...)->get()->toArray()`) before and after `up()` — confirmed unchanged, since the migration only ever touches `menu_items`.
- `test_migration_map_matches_the_seeder` is the drift guard: seeds via the real seeder, snapshots `name => image`, undoes it (`image = null` everywhere, name back to `Yakult`), reruns the migration's `up()`, and asserts the resulting map equals the snapshot — this would fail if the migration's embedded map and the seeder's array ever diverge.
- `test_is_safe_on_an_empty_database` runs both `up()` and `down()` against zero rows and asserts no exception and the count stays 0.
- Confirmed via `grep -rn "Yakult"` that the only remaining occurrences of the literal string "Yakult" in `backend/` are inside the migration file itself (which must reference the old name to find/restore it) and the new migration test (which seeds a `Yakult` row on purpose to exercise the migration) — the seeder and application code no longer mention it.
- `down()`'s `image = null` loop iterates `array_keys($this->map())`, which includes `'Yakult'` as a key (pointing at `minuman-yogurt.jpg`), so by the time that loop runs the row has already been renamed back to `Yakult` and gets its image nulled through the same iteration — no separate statement was needed for it.
- Photo/attribution tests (`test_every_seeded_image_file_exists_and_is_small`, `test_every_photo_is_attributed`, `test_no_orphan_photo_files`) all passed against the files and `FOTO-SUMBER.md` committed in Task 2, with no changes needed to either.

## Concerns

- None blocking. One environmental note: the local XAMPP MySQL service was not running at the start of this task; I started it (`mysqld.exe --defaults-file=my.ini --standalone` in the background) so `artisan test` could reach `ecomm_test`. I did not run any migration/seed command against the `ecomm` database itself — only `artisan test`, which is pinned to `ecomm_test` by `phpunit.xml`. The owner may want to confirm whether MySQL should be left running or stopped after this session; I left it running since other backend tests/dev work likely need it too.
