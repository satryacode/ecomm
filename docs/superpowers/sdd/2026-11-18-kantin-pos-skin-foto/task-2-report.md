# Task 2 report: menu photos and Commons attribution

**Status:** DONE_WITH_CONCERNS (concerns are minor, listed at the end)
**Commit:** `9162afd feat(backend): add menu photos with Commons attribution` on `feat/kantin-backend`
**Result:** 21 of 22 items have a photo. **Susu Kotak has none.**

## Method

- Searched with `api.php?action=query&generator=search&gsrnamespace=6&...&prop=imageinfo&iiprop=url|extmetadata`. Only JPEGs with CC0, public domain, CC BY or CC BY-SA licenses were considered.
- Every candidate was downloaded with curl through `Special:FilePath/<title>?width=400` into `.scratch/photos/<slug>__N.jpg`, checked with `file` (every one was a real JPEG), and **looked at with the Read tool** before I accepted or rejected it. I also cropped and zoomed into two background details to check them (the yogurt and iced-chocolate photos).
- **Deviation (width):** Commons now snaps thumbnails to fixed sizes, so `?width=400` redirects to the **500px** bucket (`.../500px-<name>.jpg`; confirmed with `curl -w %{url_effective}`). To meet the 400px requirement, I resized each chosen 500px FilePath download to exactly 400px wide with Pillow (Lanczos, JPEG q85). This also strips EXIF. Nothing else was changed. FOTO-SUMBER.md says so ("diperkecil ke lebar 400 piksel").
- I took author and license from the extmetadata of the chosen files, fetched again in one batch at the end. All 21 have an empty `Restrictions` field.
- I added `/.scratch/` to `.gitignore` because it was not ignored before. Rejected candidates and helper scripts are still in `.scratch/` and are not committed.

## Per item: candidates viewed, choice, reason

| Item | Candidates viewed (Commons title) | Chosen | Why / rejections |
|---|---|---|---|
| Nasi Goreng | Nasi goreng 2; **Nasi Goreng Kampung**; Nasi goreng indonesia; Nasi Goreng Telur Balado | Nasi Goreng Kampung (CC BY-SA 4.0) | Typical fried rice with egg, krupuk and cucumber. "Nasi goreng 2" is a dark kitchen shot. Did not use the pattaya top hit. |
| Nasi Ayam Geprek | Ayam Geprek Uyat; **Ayam geprek pedas**; Ayam geprek dan lalapan | Ayam geprek pedas (CC BY-SA 4.0) | Rice, smashed chicken and sambal on a plate. Uyat has a restaurant sign or logo in the corner, so rejected. |
| Mie Ayam | Mi ayam jamur; **Mie ayam (Dumai)**; Mie Ayam Ekstra Telur Bakso | Mie ayam (Dumai) (CC0) | Typical bowl of mie ayam. Empty chairs in the background, no people. |
| Bakso Kuah | **Bakso Indonesian Meatball Soup from Solo**; Bakso khas Solo; Bakso Sederhana | Bakso ... from Solo (CC0) | Clear bowl of bakso in broth, landscape. |
| Soto Ayam | **Soto ayam.JPG**; Soto Ayam Kudus; Soto Ayam - Rest Area KM 726B | Soto ayam.JPG (CC BY-SA 3.0) | Typical yellow soto with fried shallots and krupuk. |
| Batagor | **Batagor dan Bumbu Kacang**; Batagor Savoy Homann Bandung; Batagor Riri; Batagor Bandung; Batagor.jpg; Batagor 2025; Batagor-Jakarta; Batagor kecap saus; BatagorKuah; Batagor vendor 4 | Batagor dan Bumbu Kacang (CC BY-SA 4.0) | Crispy batagor with a peanut-sauce dip, clean. Rejected: Savoy Homann (hotel-branded napkins), Riri (shop signboard), Batagor Bandung (Aqua bottle and people), Batagor 2025 ("POCO X6 Pro" camera watermark), Batagor.jpg (looks like siomay), vendor 4 (street scene with people), BatagorKuah and kecap saus (messy, less clear). |
| Siomay | Siomay Bandung; Siomay Nikmat; Siomay.jpeg; Siomay ayam; **Stemmed Siomay**; Siomay with iced tea | Stemmed Siomay (CC0) | Siomay with peanut sauce on a plate, clear. Rejected: Siomay.jpeg (a hand holds the plate), Siomay ayam (raw tray), Siomay Nikmat (calculator in frame), Siomay with iced tea (takeaway box). |
| Risoles | Risole2; Risoles - CFD Jombang; Risol Jajanan Pasar 1; Risoles Tuna; Risol Sayur; Balai Paninggahan 181634; **Risol Jajanan Pasar 3** | Risol Jajanan Pasar 3 (CC BY 4.0) | One fried risol on a plate. Rejected: CFD Jombang and Risoles Tuna (brand stickers with a phone number), Risole2 (half-moon pastry, more like a pastel), Risol Sayur (unfried), Balai Paninggahan (unfried, person in the background). Never used the "Risol" top hit (people). |
| Lumpia | Loenpia Semarang; **Lumpia Lunpia Semarang**; Lumpia with ketchup | Lumpia Lunpia Semarang (CC BY 4.0) | Fried lumpia in a bamboo basket, very clear. |
| Roti Bakar | Roti Bakar.jpg; Roti Bakar Rasa Durian dan Coklat; Roti Bakar Srikaya; Chocolate toast bread; **Roti bakar rasa strawberry lan coklat** | Roti bakar rasa strawberry lan coklat (CC BY-SA 4.0) | Typical toast with chocolate and strawberry syrup. Rejected: Durian dan Coklat (printed "ROSE" text on the tablecloth), Chocolate toast bread (chocolate-coated buns, not roti bakar). |
| Pisang Goreng | Pisang goreng fried banana; **Sepiring Pisang Goreng**; Pisang goreng klasik | Sepiring Pisang Goreng (CC BY 4.0) | Two fritters on a plate, canteen style. Rejected: first one (plate print says "...DESIGNS"), klasik (buffet scene). |
| Tahu Isi | **Tahu isi goreng plus cabe rawit**; Tahu isi.jpg; Tahu isi goreng di pemandian patemon | Tahu isi goreng plus cabe rawit (CC BY-SA 3.0) | Fried stuffed tofu with chillies, clean plate. Others: wrapped in plastic, or frying in a wok. |
| Es Teh Manis | ES TEH MANIS; **Es teh manis.jpg**; Iced tea with ice cubes; Glass of iced tea - Evan Swigart | Es teh manis.jpg (CC BY 4.0) | Real Indonesian plastic cup of iced tea. |
| Es Jeruk | Glass of orange juice with ice; **Orange juice indonesia**; Ice tea and Cold orange juice | Orange juice indonesia (CC BY-SA 4.0) | Iced orange drink in a plastic cup with a straw. Rejected: first one (person's arm and backpack), third (person and a wristwatch). Did not use the "Es jeruk" search (whole oranges). |
| Teh Hangat | **Teh hangat.jpg**; Teh Hangat - Rest Area KM 726B; Teh Hangat di Pasar Legi; Lesehan Terang Bulan; Soto Ayam Kampung Pak Djayus - Teh Hangat; RM Indorasa 3 - Teh Hangat | Teh hangat.jpg (CC BY-SA 4.0) | Glass mug of tea, no brand. Rejected: Rest Area (Le Minerale bottles), Pasar Legi (Aquviva/Wings bottles and a soda bottle), the others (people in the background). |
| Es Susu Coklat | Chocolate milk.JPG; New chocolate milk; Chocolate Milk Bubbles; Classic Iced Chocolate - MOGUMOGU; **Iced Chocolate - T @ Hove 2023-09-07**; Iced chocolate with cream | Iced Chocolate - T @ Hove (CC0) | Iced chocolate in a glass with a straw (iced, which matches "Es"). The background is a blurred café with no readable sign (I checked a zoomed crop). Rejected: MOGUMOGU ("CASH GENERATOR" shop sign and people), with cream (people, text on the jar), Chocolate milk.JPG (fine but not iced; it was the runner-up). |
| Jus Alpukat | Jus alpukat Bandung; Jus Alpukat.jpg; **IndonesianFood JusAlpokat** | IndonesianFood JusAlpokat (CC BY-SA 3.0) | Classic avocado juice with chocolate streaks. Rejected: Jus Alpukat.jpg ("DRINK" logo on the cup lid and a "ROSE" tablecloth). |
| Jus Mangga | **Glass of Mango Juice**; Mango Juice 01; Mango juice at Agasi; Mango Juice 04; Mango juice a1 | Glass of Mango Juice (CC BY-SA 2.0) | Clean glass of mango juice on a plaid tablecloth. Rejected: Agasi (restaurant menus in the background), 04 (hands pouring, people), a1 (branded tin in the background), 01 (top-down, could be any juice). |
| Air Mineral | Bottle of Water; **Plastic Water Bottle**; Water bottle (13779); Glass-of-water; Glass of water ouside | Plastic Water Bottle (CC BY-SA 4.0) | Clear unlabelled bottle, no brand anywhere. Bottle of Water (CC0, also unlabelled, darker) was the runner-up. |
| Susu Kotak | Several Cartons; Tetra Classic of milk Tomoe; Drink carton.JPG; Dg milk containers; Melkpak 1207; 600sojudrinkbox; Milk container types; A carton of mik and cup; Tetra Pak FamilyPortfolio; Tetra Brik Aseptic bottom; Milk carton placed on a windowsill...; 1-liter Tetra Classic LMC milk pack | **none** | Every carton on Commons I found is branded (Darigold, Unilac, CBA, Jinro, Dendairy, Gossner, Imlek, LMC, Tomoe, Tetra Pak...). Searches for "susu kotak", "kotak susu", "milk carton" (band and mosque hits), "blank/plain/generic/unbranded carton", "juice box", "school milk carton" and "tetra pak milk" turned up no unbranded carton. Following §5.2, it gets no photo. |
| Kopi Susu | Kopi Susu Sakarek; Kopi susu.jpg; Kopi Susu khas Solo; **Kopi susu .jpg**; Es Kopi Susu Kekinian; Es kopi susu kekinian di Yogyakarta | `Kopi susu .jpg` (CC BY-SA 4.0) | Enamel mug of milk coffee, clean. Rejected: khas Solo ("PAMOR coffee & tea" logo cup), Yogyakarta (hand plus slogan on the cup), Kekinian (people in the background). Sakarek was the runner-up. Note the Commons title really has a space before `.jpg`. |
| Minuman Yogurt | Yogurt drink.jpg; **Plain Lassi in a glass**; Kefir in a glass; Ayran (large glass); Korean yogurt drink-01; Ayran1; Fresh ayran; Kefir glass london (cropped) | Plain Lassi in a glass (CC BY-SA 4.0) | Glass of plain white yogurt drink with ice and a straw, no brand (I zoomed into the top-left background item: a perforated holder, no text). Rejected: Yogurt drink.jpg ("Yoghurt" labels and people), Kefir (branded carton), Ayran large glass (printed "Ramazan" placemat), Korean (branded bottles), Ayran1 (copper cup, unclear), Fresh ayran (312 KB original, foamy), Kefir london (cropped too tight). |

## Final name -> filename map (verbatim for Task 3)

```
'Nasi Goreng'      => 'nasi-goreng.jpg',
'Nasi Ayam Geprek' => 'nasi-ayam-geprek.jpg',
'Mie Ayam'         => 'mie-ayam.jpg',
'Bakso Kuah'       => 'bakso-kuah.jpg',
'Soto Ayam'        => 'soto-ayam.jpg',
'Batagor'          => 'batagor.jpg',
'Siomay'           => 'siomay.jpg',
'Risoles'          => 'risoles.jpg',
'Lumpia'           => 'lumpia.jpg',
'Roti Bakar'       => 'roti-bakar.jpg',
'Pisang Goreng'    => 'pisang-goreng.jpg',
'Tahu Isi'         => 'tahu-isi.jpg',
'Es Teh Manis'     => 'es-teh-manis.jpg',
'Es Jeruk'         => 'es-jeruk.jpg',
'Teh Hangat'       => 'teh-hangat.jpg',
'Es Susu Coklat'   => 'es-susu-coklat.jpg',
'Jus Alpukat'      => 'jus-alpukat.jpg',
'Jus Mangga'       => 'jus-mangga.jpg',
'Air Mineral'      => 'air-mineral.jpg',
'Susu Kotak'       => null,
'Kopi Susu'        => 'kopi-susu.jpg',
'Minuman Yogurt'   => 'minuman-yogurt.jpg',   // renamed from Yakult in Task 3
```

## Verification (brief step 5), run after writing the files

```
$ ls backend/public/images/menu | wc -l
21
$ grep -c '^| [A-Z]' backend/database/seeders/FOTO-SUMBER.md   # 22 = header + 21 data rows
21 (data rows, header excluded)
$ du -sh backend/public/images/menu
884K	backend/public/images/menu
$ grep -ri "yakult\|aqua\|ultra\|indomilk" backend/database/seeders/FOTO-SUMBER.md
(no output, exit 1)
```

Extra checks: every file is 400px wide and in JPEG format (checked with Pillow). The largest file is `air-mineral.jpg` at 73,618 B, so all are under 120 KB. Every downloaded candidate was confirmed as JPEG with `file`. A contact sheet of the 21 final files (`.scratch/photos/crops/final-sheet.png`) shows each file has the right subject.

## Concerns

1. **Width method:** `?width=400` from FilePath returns 500px, because Commons now uses fixed thumbnail sizes. I resized locally to 400px instead of committing 500px files. If Task 3 or a later re-download expects byte-identical FilePath output, it will not get it. FOTO-SUMBER.md records the resize, which also covers the "indicate changes" requirement of CC BY 4.0.
2. **Susu Kotak has no photo.** Its card must use the no-photo form (§7.2). Task 3 must seed `image = null` for it.
3. **Judgement calls, for a reviewer to accept or reject:**
   - Batagor is the crispy wonton-style kind, not the tofu-and-fish slab style.
   - Minuman Yogurt is a lassi, which is a plain yogurt drink.
   - The Jus Mangga tablecloth is a generic tan plaid. It is not a logo, but it resembles a well-known check pattern.
   - The Es Susu Coklat Commons title names a café ("T @ Hove"), but nothing in the image is branded.
4. **The `Kopi susu .jpg` title has a space before the extension.** The page URL is `File:Kopi_susu_.jpg`, and it resolves.
5. **CC BY-SA attribution:** 13 of the photos are CC BY-SA. The files are shared unmodified apart from scaling, which is fine, but anyone who edits these images must release the edit under BY-SA.
6. `.gitignore` gained `/.scratch/`, as the task allowed. No seeders, migrations or code were touched.
