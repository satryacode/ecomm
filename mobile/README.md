# kantin_pos — the Flutter half of the canteen POS

This is the cashier app. It draws the screens and talks to the Laravel
backend in `../backend`; it decides nothing about money or stock itself.

**Everything you need is in the root [`../README.md`](../README.md):**

- how to install Flutter and run the app (and the server it needs),
- the folder map of `lib/` and the three layering rules,
- the two request traces — the press of **Bayar** and the press of
  **Selesai** — where every box names a real file and method, so you can
  Ctrl+click your way from the button to the database and back,
- the API reference, and what the app does with each error the server sends.

Quick commands, from this directory:

```bash
flutter run -d chrome   # the app (start the backend first)
flutter test            # the test suite, no server needed
flutter analyze         # the style checker
```
