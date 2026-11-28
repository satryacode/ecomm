# Handoff prompt — lanjutkan skin/foto Kantin POS di laptop lain

Ini bukan dokumentasi proyek — ini **prompt siap-tempel** untuk sesi Claude
Code baru di laptop lain. Copy-paste seluruh isi di bawah garis sebagai
pesan pertama di sesi baru. Hapus file ini setelah pindah berhasil (atau
biarkan, tidak mengganggu apa pun).

---

Lanjutkan pekerjaan proyek `ecomm` (Kantin POS — bahan ajar Flutter MVVM +
Laravel) dari titik ini. Ini adalah laptop baru; sesi sebelumnya berjalan di
laptop lain dan sudah di-push ke git.

**Branch:** `feat/kantin-backend`. Pastikan sudah `git pull` dan `git checkout
feat/kantin-backend` sebelum membaca apa pun di bawah.

**Dokumen yang mengikat, baca sesuai urutan ini:**
1. Spek: `docs/superpowers/specs/2026-11-18-kantin-pos-skin-foto-design.md`
   (mengubah spek induk `docs/superpowers/specs/2026-11-14-kantin-pos-design.md`
   pada beberapa bagian — spek ini adalah otoritas pengikat).
2. Plan: `docs/superpowers/plans/2026-11-18-kantin-pos-skin-foto.md`
   (12 tugas, masing-masing dengan Global Constraints dan Review Focus).
3. Ledger: `docs/superpowers/sdd/2026-11-18-kantin-pos-skin-foto/progress.md`
   — **baca ini untuk tahu persis apa yang sudah selesai dan keputusan apa
   yang sudah diambil.** Jangan dispatch ulang tugas yang sudah bertanda
   `Task N: complete`.

**Status saat tulisan ini dibuat (2026-11-28):**
- Tugas 1, 2, 3 (backend: kolom `image_url`, CORS, 21 foto Commons +
  atribusi, migrasi `ecomm`) — **selesai, direview, commit sudah di-push**
  ke `origin/feat/kantin-backend` (`0d74c81`, `9162afd`, `88385fb`).
- Tugas 4 (mobile: `MenuItem.imageUrl` + widget `MenuImage`) — **belum
  dimulai.** Sebuah implementer sempat didispatch lalu dihentikan pemilik
  proyek sebelum ada commit; tidak ada sisa kerja, tidak ada file yang
  berubah. Brief Tugas 4 sudah ada:
  `docs/superpowers/sdd/2026-11-18-kantin-pos-skin-foto/task-4-brief.md`.
- `main` sudah di-fast-forward menyamai branch ini sampai `ca7f885` (titik
  sebelum Tugas 1–3); belum di-ff lagi setelahnya — itu keputusan yang bisa
  diambil ulang kapan saja (fast-forward murni, tidak ada konflik).

## Yang HARUS kamu lakukan secara berbeda dari biasanya

Workspace SDD untuk plan ini **sengaja dipindah** dari lokasi default skill
(`.superpowers/sdd/...`, digitignore) ke `docs/superpowers/sdd/...` (dilacak
git) supaya ikut terbawa lewat `git pull` tanpa perlu zip-copy manual. Ini
konsekuensinya:

- Gunakan **`superpowers:subagent-driven-development`** seperti biasa, tapi:
  - Jangan panggil `scripts/sdd-workspace` untuk resolve path workspace —
    itu akan menghitung path default di `.superpowers/sdd/` dan membuat
    workspace BARU yang kosong untuk plan yang sama, bukan workspace ini.
  - Saat memanggil `scripts/task-brief PLAN_FILE N` atau
    `scripts/review-package PLAN_FILE BASE HEAD`, **selalu beri argumen
    OUTFILE opsional terakhir**, arahkan ke dalam
    `docs/superpowers/sdd/2026-11-18-kantin-pos-skin-foto/`, misalnya:
    ```
    bash <skill_dir>/scripts/task-brief \
      docs/superpowers/plans/2026-11-18-kantin-pos-skin-foto.md 4 \
      docs/superpowers/sdd/2026-11-18-kantin-pos-skin-foto/task-4-brief.md
    ```
  - Tulis/append `progress.md` langsung di
    `docs/superpowers/sdd/2026-11-18-kantin-pos-skin-foto/progress.md`.
  - Setelah mengerjakan tugas berikutnya, **commit folder
    `docs/superpowers/sdd/2026-11-18-kantin-pos-skin-foto/`** bersama kode
    (jangan biarkan tertinggal di local saja) — itulah intinya dipindah ke
    `docs/`.
- Workspace plan LAIN (`docs/superpowers/sdd/2026-11-14-kantin-pos-backend`,
  `docs/superpowers/sdd/2026-11-14-kantin-pos-mobile` kalau ada di sana, atau
  masih di `.superpowers/sdd/`) bukan milikmu — jangan baca/tulis ke sana.

## Mulai dari

Dispatch implementer untuk **Tugas 4** (brief sudah ada, lihat path di
atas), lalu lanjutkan proses normal subagent-driven-development: review,
fix loop kalau perlu, lanjut ke Tugas 5, dst, sampai Tugas 12. Jangan tanya
konfirmasi di antara tugas — plan sudah disetujui pemilik proyek, jalankan
terus kecuali menemukan hal yang menurut skill memang harus berhenti
(operasi destruktif/ireversibel, keamanan, efek ke luar worktree seperti
push/merge, atau plan yang rusak total).

## Setup lingkungan laptop ini (kalau belum)

1. **Backend:** XAMPP (PHP 8.2 di `C:/xampp/php/php.exe` — bukan PHP di
   PATH), Composer di atas PHP XAMPP itu. `cd backend`, install dependency,
   `.env` berisi `DB_DATABASE=ecomm` untuk pakai biasa dan
   `backend/phpunit.xml` sudah memaksa `DB_DATABASE=ecomm_test` untuk test
   — jangan diubah. Buat kedua database itu di MySQL/MariaDB lokal.
   **Jangan `migrate:fresh` atau `db:seed` ke `ecomm`** kecuali itu database
   baru yang benar-benar kosong (lihat
   [[never-reseed-ecomm-without-asking]] kalau tersedia di memori) — foto
   dan migrasi data di Tugas 1–3 dirancang untuk `ecomm` yang sudah berisi
   data asli pemilik proyek, dijalankan lewat `php artisan migrate` biasa,
   bukan fresh.
2. **Mobile:** Flutter 3.50 / Dart 3.14. `cd mobile && flutter pub get`.
3. Jalankan `C:/xampp/php/php.exe artisan test` di `backend/` dulu untuk
   memastikan Tugas 1–3 benar-benar hijau di mesin ini sebelum lanjut Tugas
   4 — itu baseline yang harus tetap hijau sepanjang pengerjaan.
