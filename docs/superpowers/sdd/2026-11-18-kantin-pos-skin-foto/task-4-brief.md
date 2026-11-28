### Task 4: `MenuItem.imageUrl` and the `MenuImage` widget

**Files:**
- Modify: `mobile/lib/models/menu_item.dart`
- Create: `mobile/lib/views/widgets/menu_image.dart`
- Test: `mobile/test/models_test.dart`, `mobile/test/menu_image_test.dart` (new)

**Interfaces:**
- Produces: `MenuItem({..., String? imageUrl})` (optional, so existing fixtures compile), `fromJson` reads `image_url` (null stays null). `class MenuImage extends StatelessWidget { const MenuImage({super.key, required String? url, required bool soldOut}); }` fills its parent, `BoxFit.cover`. A `ValueKey('menu-image-placeholder')` is on the no-photo / failed-load placeholder.

- [ ] **Step 1: Failing tests.** `models_test`: `fromJson` with `'image_url': 'http://h/images/menu/a.jpg'` → `imageUrl` equal; with `null` → `imageUrl` null. `menu_image_test`: (a) `url: null` → placeholder key found, no `Image`; (b) non-null url → an `Image` whose provider is a `NetworkImage` with that url; (c) inside a 175×131 `SizedBox`, an `Image.network` that errors (flutter_test's HTTP client answers 400) → after `pumpAndSettle` the placeholder key is found and `tester.getSize(find.byType(MenuImage))` is still 175×131 (Review Focus 1); (d) `soldOut: true` renders dimmed (a `ColorFiltered` or `Opacity` ancestor) and still renders with a null url.
- [ ] **Step 2: Run** `cd mobile && flutter test test/models_test.dart test/menu_image_test.dart` → FAIL.
- [ ] **Step 3: Implement.** `Image.network` with `fit: BoxFit.cover`, a `frameBuilder` showing a neutral surface box until the first frame, and an `errorBuilder` returning the placeholder. The placeholder is a tinted surface with a muted `Icons.restaurant_menu`, so it reads as "no photo", not as a broken image.
- [ ] **Step 4: Run** the two files → PASS; `flutter analyze` clean.
- [ ] **Step 5: Commit** `feat(mobile): read image_url and add MenuImage with a no-photo placeholder`.

---

