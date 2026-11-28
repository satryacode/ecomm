# Task 4 report: MenuItem.imageUrl and the MenuImage widget

Status: DONE
Commit: e1016e9 (feat/kantin-backend, not pushed)

## What changed

- `mobile/lib/models/menu_item.dart`: optional `String? imageUrl`; `fromJson` reads `image_url` (null or absent stays null).
- `mobile/lib/views/widgets/menu_image.dart` (new): `MenuImage(url, soldOut)`. Fills its parent. `Image.network` with `BoxFit.cover`; `frameBuilder` shows a neutral surface box until the first frame; `errorBuilder` and a null url both give the placeholder (tinted surface, muted `Icons.restaurant_menu`, key `menu-image-placeholder`). Sold out wraps the picture in `Opacity(0.4)`.
- Colours come from `Theme.of(context).colorScheme`; no hex values (Task 5 makes the theme file their only home).
- `mobile/test/models_test.dart`: 2 new tests. `mobile/test/menu_image_test.dart` (new): 6 tests.

## TDD evidence

Red, before implementation (`flutter test test/models_test.dart test/menu_image_test.dart`):

```
test/models_test.dart:31:17: Error: The getter 'imageUrl' isn't defined for the type 'MenuItem'.
test/menu_image_test.dart:2:8: Error: Error when reading 'lib/views/widgets/menu_image.dart': The system cannot find the file specified
00:00 +0 -2: Some tests failed.

Failing tests:
  D:/Projects/ecomm/mobile/test/menu_image_test.dart: loading D:/Projects/ecomm/mobile/test/menu_image_test.dart
  D:/Projects/ecomm/mobile/test/models_test.dart: loading D:/Projects/ecomm/mobile/test/models_test.dart
```

Green, same command:

```
00:00 +8: D:/Projects/ecomm/mobile/test/models_test.dart: CartLine computes a subtotal and serialises only what the API reads
00:05 +9: D:/Projects/ecomm/mobile/test/menu_image_test.dart: an item without a photo shows the placeholder
00:06 +10: D:/Projects/ecomm/mobile/test/menu_image_test.dart: a photo URL is loaded over the network, covering the area
00:06 +11: D:/Projects/ecomm/mobile/test/menu_image_test.dart: a photo that fails to load keeps its size and shows the placeholder
00:06 +12: D:/Projects/ecomm/mobile/test/menu_image_test.dart: an item in stock is not dimmed
00:06 +13: D:/Projects/ecomm/mobile/test/menu_image_test.dart: a sold-out item without a photo is dimmed
00:06 +14: D:/Projects/ecomm/mobile/test/menu_image_test.dart: a sold-out photo is dimmed
00:06 +15: All tests passed!
```

Full `flutter test` (72 baseline + 8 new):

```
00:13 +75: D:/Projects/ecomm/mobile/test/payment_view_test.dart: a 409 on Batal ends the sale and returns to the catalogue
00:13 +76: D:/Projects/ecomm/mobile/test/payment_view_test.dart: a completed sale whose reload fails says the stock is stale
00:14 +77: D:/Projects/ecomm/mobile/test/payment_view_test.dart: a non-409 failure on Batal keeps the payment screen
00:14 +78: D:/Projects/ecomm/mobile/test/payment_view_test.dart: a 401 on Selesai falls back to the login screen
00:14 +79: D:/Projects/ecomm/mobile/test/payment_view_test.dart: a 401 on Batal falls back to the login screen too
00:15 +80: All tests passed!
```

`flutter analyze`:

```
No issues found! (ran in 12.8s)
```

## Deviations

- Flutter run as `C:/src/flutter/bin/flutter` (environment override). No code deviation from the brief.
- Git had no author identity configured on this machine, so the first commit attempt failed. I passed the author and committer of the previous commit (the only author in the branch history) as `GIT_AUTHOR_*` / `GIT_COMMITTER_*` environment variables for that one command. No git config was written. Amend the commit if another identity is wanted.
- Tests beyond the brief: an in-stock item is not dimmed, and a sold-out network photo is dimmed.

## Notes

- The loading box has no test of its own; the brief lists none.
- The network photo is exercised only against flutter_test's HTTP client (400). A real load and CORS are checked in Task 12.
