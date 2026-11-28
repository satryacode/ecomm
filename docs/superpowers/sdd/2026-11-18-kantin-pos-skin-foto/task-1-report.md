# Task 1 report
Done. Added migration (nullable `image` after `stock`), `image` in fillable, `image_url` in MenuItemResource built from `$request->getSchemeAndHttpHost()`, `images/*` in cors paths. Tests added to MenuItemTest, SchemaTest, new CorsTest.
RED: `artisan test --filter="MenuItemTest|SchemaTest|CorsTest"` -> 5 failed, 7 passed (before implementation).
GREEN: full `artisan test` -> 72 passed (319 assertions).
CORS test worked as written against a 404 path; no adaptation needed.
Concern: none (CRLF warnings on test files only).
