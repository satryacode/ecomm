### Task 3: Seeder names the photos; one data migration for `ecomm`

**Files:**
- Modify: `backend/database/seeders/MenuItemSeeder.php`
- Create: `backend/database/migrations/2026_11_18_100001_fill_menu_item_images_and_rename_yakult.php`
- Test: `backend/tests/Feature/SeederTest.php`, `backend/tests/Feature/MenuImageMigrationTest.php` (new)

**Interfaces:**
- Consumes: the Task 2 map; `menu_items.image` from Task 1.
- Produces: seeder rows carry `image`; `Yakult` is seeded as `Minuman Yogurt`; the migration is an anonymous `Migration` whose `up()` fills `image` by name (its own embedded map — a migration must not depend on the seeder) and only then renames `Yakult` → `Minuman Yogurt`; `down()` renames back and sets every `menu_items.image` to null.

- [ ] **Step 1: Write failing seeder tests** in `SeederTest`: `test_no_trademark_names_are_seeded` (no row named `Yakult`; one named `Minuman Yogurt` with price 4000, stock 30, category `drink`); `test_every_seeded_image_file_exists_and_is_small` (each non-null `image`: `public_path('images/menu/'.$image)` exists and ≤ 150 KB); `test_every_photo_is_attributed` (each non-null image's filename and item name appear in `FOTO-SUMBER.md`); `test_no_orphan_photo_files` (every file in the folder is referenced by a seeded row).
- [ ] **Step 2: Write failing migration tests** in `MenuImageMigrationTest` (load with `$m = require database_path('migrations/<file>'); $m->up();`): `test_fills_images_and_renames_yakult` (insert a `Yakult` row with null image, run `up()`, assert name `Minuman Yogurt` **and** image non-null — the ordering trap in §5.5); `test_touches_no_transaction_rows` (create a paid transaction + item for the Yakult row; after `up()`, `transactions` and `transaction_items` contents are identical, compared via `DB::table(..)->get()->toArray()` before/after); `test_is_safe_on_an_empty_database` (no rows: `up()` and `down()` do not throw, counts stay 0); `test_down_restores_the_old_name_and_clears_images`; `test_migration_map_matches_the_seeder` (seed, snapshot `name => image`, null all images and rename `Minuman Yogurt` back to `Yakult`, run `up()`, assert the `name => image` map equals the snapshot — the drift guard between the two mappings).
- [ ] **Step 3: Run** both test files → FAIL.
- [ ] **Step 4: Implement.** Seeder tuple grows to `[name, category, price, stock, image|null]` and passes `image` to `create()`. Migration `up()`: for every map entry `DB::table('menu_items')->where('name', $n)->update(['image' => $f])` (the Yakult entry keyed `Yakult`), and only then `where('name','Yakult')->update(['name'=>'Minuman Yogurt'])`. `down()` as in Interfaces.
- [ ] **Step 5: Run** the full backend suite → PASS.
- [ ] **Step 6: Commit** `feat(backend): seed menu photos and migrate existing data without reseeding`.

---

