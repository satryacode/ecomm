### Task 1: Image column, `image_url`, and CORS for `/images/*`

**Files:**
- Create: `backend/database/migrations/2026_11_18_100000_add_image_to_menu_items_table.php`
- Modify: `backend/app/Models/MenuItem.php`, `backend/app/Http/Resources/MenuItemResource.php`, `backend/config/cors.php`
- Test: `backend/tests/Feature/MenuItemTest.php`, `backend/tests/Feature/SchemaTest.php`, `backend/tests/Feature/CorsTest.php` (new)

**Interfaces:**
- Produces: `menu_items.image` (`string`, nullable); `MenuItem::$fillable` includes `image`; JSON field `image_url` = `"{scheme}://{host[:port]}/images/menu/{image}"` or `null`.

- [ ] **Step 1: Write failing tests.** `MenuItemTest::test_image_url_is_built_from_the_request_host` (create item with `image => 'nasi-goreng.jpg'`, call `$this->getJson('http://localhost:8000/api/menu-items')`, assert `data.0.image_url` is `http://localhost:8000/images/menu/nasi-goreng.jpg`); `test_image_url_is_null_when_item_has_no_photo`; `test_image_url_follows_a_different_host` (same item requested via `http://192.168.1.5:8000/...` → `http://192.168.1.5:8000/images/menu/...`). Update the existing structure assertion to include `image_url`; keep `assertJsonMissingPath('data.0.image')` (the raw column must not leak). `SchemaTest::test_menu_items_has_a_nullable_image_column`. New `CorsTest::test_images_path_carries_cors_headers`: `$this->get('/images/menu/x.jpg', ['Origin' => 'http://localhost:5173'])` → response header `Access-Control-Allow-Origin` equals `*` (a 404 body is fine; the header is what matters).
- [ ] **Step 2: Run** `cd backend && C:/xampp/php/php.exe artisan test --filter="MenuItemTest|SchemaTest|CorsTest"` → FAIL.
- [ ] **Step 3: Implement.** Migration adds `$table->string('image')->nullable()->after('stock')`, `down()` drops it. Add `'image'` to `$fillable`. In `MenuItemResource::toArray` add `'image_url' => $this->image ? $request->getSchemeAndHttpHost().'/images/menu/'.$this->image : null` — host comes from the request, never `asset()`/`APP_URL` (§5.4). Add `'images/*'` to `cors.php` `paths`.
- [ ] **Step 4: Run** the full backend suite `C:/xampp/php/php.exe artisan test` → all PASS.
- [ ] **Step 5: Commit** `feat(backend): serve menu photos as image_url and allow CORS on /images`.

---

