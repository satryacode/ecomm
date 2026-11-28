### Task 2: Source and commit the photos

**Files:**
- Create: `backend/public/images/menu/<slug>.jpg` (slug = lowercase hyphenated item name, e.g. `nasi-ayam-geprek.jpg`), `backend/database/seeders/FOTO-SUMBER.md`
- Scratch (not committed): `.scratch/photos/` for candidates

**Interfaces:**
- Produces: the final **name → filename** map (items without an acceptable photo have none), consumed verbatim by Task 3's migration and seeder. Put the map in the commit message body so Task 3 can copy it.

- [ ] **Step 1: Gather candidates** for all 22 items from Wikimedia Commons only, CC or public domain only (§5.1). Query `https://commons.wikimedia.org/w/api.php?action=query&generator=search&gsrnamespace=6&gsrsearch=<term>&prop=imageinfo&iiprop=url|extmetadata&format=json`. Use Indonesian/English dish names. Yakult's replacement is "Minuman Yogurt": a plain yogurt-drink bottle or glass; Air Mineral: unbranded bottle/glass; Susu Kotak: plain carton.
- [ ] **Step 2: Look at every candidate image with the Read tool before accepting it.** Reject wrong subject (the spec found "Risoles" → two people, "Nasi Goreng" → pattaya omelette-wrapped), reject any visible brand/logo (Aqua, Ultra Milk, Indomilk, Yakult), reject people-dominated shots. No acceptable photo → that item gets none (§5.2). Never trust the top search hit.
- [ ] **Step 3: Download at 400 px wide** via `https://commons.wikimedia.org/wiki/Special:FilePath/<File title>?width=400` into `backend/public/images/menu/`. Each file ≤ 120 KB.
- [ ] **Step 4: Write `FOTO-SUMBER.md`**: one row per photo with columns item name, filename, Commons file title, author, license, file-page URL.
- [ ] **Step 5: Verify** `ls backend/public/images/menu | wc -l` equals the row count in `FOTO-SUMBER.md`; `du -sh` of the folder is under ~2.5 MB; `grep -ri "yakult\|aqua\|ultra\|indomilk" backend/database/seeders/FOTO-SUMBER.md` prints nothing.
- [ ] **Step 6: Commit** `feat(backend): add menu photos with Commons attribution` (map in the body).

---

