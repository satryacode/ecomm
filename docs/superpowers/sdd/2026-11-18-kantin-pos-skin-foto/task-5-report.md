# Task 5 report: theme file and the new MenuCard

Status: DONE_WITH_CONCERNS (minor, listed below). Commit `cadfc41` on `feat/kantin-backend`; not pushed, not merged.

## Changes

- `mobile/lib/theme/app_theme.dart` (new): `AppColors` with the nine §7.3 values and `buildAppTheme()` (accent as primary, page as scaffold background, card radius 14, control radius 10, thin card shadow). It is the only file in `lib` with hex values.
- `mobile/lib/main.dart`: `theme: buildAppTheme()`.
- `mobile/lib/views/widgets/menu_card.dart`: rebuilt as a rounded white card with a 4:3 `MenuImage` on top, name (2 lines, ellipsis), bold price, stock line, and an accent count badge at the top right of the photo. `lowStockThreshold = 5` shows in the warning colour. Sold out shows a bold `Habis` in the danger colour, a dimmed photo, secondary-colour text and an inert tap. Constructor is unchanged.
- `mobile/lib/views/catalog_view.dart`: old grid `childAspectRatio` 0.95 -> 175/236 (ledger ruling).
- `mobile/test/app_theme_test.dart` (new), `mobile/test/menu_card_test.dart` (wrapper now 175x236, theme applied, new cases).
- `mobile/test/menu_image_test.dart`: closes the deferred Task 4 minor. The wrapper uses `Align` (loose constraints), size is asserted on the first pump, and the loading box is asserted on the first pump.

## TDD evidence

- RED: `app_theme_test.dart` and `menu_card_test.dart` failed to compile (`lib/theme/app_theme.dart` missing, `lowStockThreshold` undefined): `+0 -2: Some tests failed.`
- `menu_image_test.dart` passed against the existing widget (6 tests). Mutation check: with `SizedBox.expand` temporarily changed to `SizedBox`, two tests failed (`Expected: Size(175.0, 131.0) Actual: Size(0.0, 0.0)`), `+4 -2`. The widget was restored and is not in the commit.
- The theme's focused input border was added after the green run and has no test of its own; the full suite and analyze were re-run after adding it.

## Final output

`flutter test`:

```
00:16 +93: D:/Projects/ecomm/mobile/test/payment_view_test.dart: a 401 on Selesai falls back to the login screen
00:16 +94: D:/Projects/ecomm/mobile/test/payment_view_test.dart: a 401 on Batal falls back to the login screen too
00:17 +95: All tests passed!
```

`flutter analyze`:

```
No issues found! (ran in 10.3s)
```

## Deviations and why

1. The theme does more than the brief's interface lists. The lime accent as primary would otherwise draw text buttons, outlined buttons, spinners, tab labels, the floating input label and the focused input border in pale lime on white, which is hard to read (anti-goal §4.1). These use `AppColors.text`. The tab bar entry becomes unused once Task 7 removes the `TabBar`.
2. The photo is wrapped in `Flexible`: in a card too short for a 4:3 photo plus text, the photo loses height instead of the column overflowing. At 175x236 it is exactly 4:3.
3. Extra tests beyond the brief: photo placement and URL pass-through, failed photo stays tappable (Review Focus 1 at card level), badge position and colours, sold-out styling, short card.

## Concerns

- The `InkWell` splash and hover highlight are painted under the opaque photo, so tap feedback shows only on the text area (the count badge still updates on tap).
- At widths near 149 with a grid ratio derived from 175/236 (about 149x201), a two-line name makes the photo a little shorter than 4:3 (about 105 instead of 112 px). Task 7 tunes the new grid's ratio and can allow more height if exact 4:3 matters.
- Not checked visually in a browser; verification is by widget tests and analyze only.
- `login_view.dart`, `payment_view.dart` and `cart_bar.dart` still use `Colors.red` / `Colors.grey`; later tasks own those files.

## Fix report, review round 1

Status: DONE_WITH_CONCERNS. Commit `1366514` on top of `cadfc41`; not pushed, not merged.

### Findings and fixes

1. Pale lime cursor and selection on white. `app_theme.dart` now sets `textSelectionTheme`: cursor and handle `AppColors.text`, selection `AppColors.textSecondary` at 35% alpha.
2. Weaker sold-out marking.
   - `Habis` is now `titleSmall` (14 px) bold in `AppColors.danger`.
   - A sold-out card is filled with the new `AppColors.soldOutCard` (`#F7ECEB`, a pale shade of danger), defined in `app_theme.dart`. It is a tenth colour, not in the §7.3 table. Its contrast against a white card is above 1.15 (about the strength of the old grey.shade200 fill), and `Habis` on it stays above 4.5:1.

### Tests added

- `app_theme_test.dart`: the new colour value; cursor, handle and selection colours with contrast checks; a focused `TextField` really uses the cursor and selection colours; sold-out tint contrast.
- `menu_card_test.dart`: `Habis` font size at least 14; sold-out card painted with the tint; in-stock card stays white; narrow sold-out card with a long name (149x201) has no overflow, `Habis` inside the card, photo over 90 px.

### RED

With only the `soldOutCard` constant added (the first run failed to compile without it), `flutter test test/menu_card_test.dart test/app_theme_test.dart`:

```
00:02 +19 -4: Some tests failed.
```

Failures: cursor colour null; focused field cursor was the accent; `Habis` size 12.0 (expected >= 14); sold-out card white. The narrow sold-out and tint contrast tests are guards and passed in this run.

### GREEN

TEMP and TMP set to `D:\Projects\ecomm\.scratch\tmp`.

`flutter test test/menu_card_test.dart test/app_theme_test.dart test/menu_image_test.dart test/catalog_view_test.dart`:

```
00:07 +30: D:/Projects/ecomm/mobile/test/catalog_view_test.dart: the catalogue shows what the server returned
00:08 +31: All tests passed!
```

Full `flutter test`:

```
00:23 +100: D:/Projects/ecomm/mobile/test/payment_view_test.dart: a 401 on Batal falls back to the login screen too
00:23 +101: All tests passed!
```

`flutter analyze`:

```
No issues found! (ran in 6.1s)
```

### Concerns

- The taller `Habis` line takes 4 px from the photo in a short card: at 149x201 with a two-line name a sold-out photo is about 101 px high (4:3 would be about 112). At 175x236 it is still exactly 4:3.
- Name and price on a sold-out card stay in the secondary colour, which is somewhat lower in contrast on the tint than on white. `Habis` is unaffected.
- Still not checked visually in a browser.
