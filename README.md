# Kantin POS

Teaching project: a school canteen point-of-sale. A Flutter app (`mobile/`) talks to a Laravel 12 JSON API (`backend/`) backed by MySQL.

## Backend setup (Windows + XAMPP, Git Bash)

**Use XAMPP's PHP, not the PHP on your PATH.** The `php` on your PATH may be a different version without the `openssl` extension, and Composer will fail on it. Every command below spells out the full XAMPP path on purpose: never replace it with bare `php`. The paths assume XAMPP is installed in its default location, `C:/xampp`; if you installed it elsewhere, adjust them.

1. Start **Apache** and **MySQL** in the XAMPP Control Panel.
2. Create two databases (`ecomm_test` is used only by the automated tests):
   ```bash
   "C:/xampp/mysql/bin/mysql.exe" -u root -e "CREATE DATABASE ecomm; CREATE DATABASE ecomm_test;"
   ```

Semua perintah dari langkah 3 ke bawah dijalankan dari dalam folder `backend/`. Kalau kamu buka terminal baru, `cd` ke sana dulu.

3. Download Composer into `backend/` and install dependencies. This runs Composer under XAMPP's PHP, so it needs no global install and cannot pick the wrong PHP. (If you already have a working `composer` on your PATH that runs on a PHP with openssl, you can use `composer install` instead.)
   ```bash
   cd backend
   curl -sS https://getcomposer.org/installer -o composer-setup.php
   "C:/xampp/php/php.exe" composer-setup.php
   rm composer-setup.php
   "C:/xampp/php/php.exe" composer.phar install
   ```
4. Configure the environment (defaults in `.env.example` match XAMPP: user root, no password, database `ecomm`):
   ```bash
   cp .env.example .env
   "C:/xampp/php/php.exe" artisan key:generate
   ```
5. Sanctum (API tokens) is already part of the project, so `artisan install:api` is **not** needed on a fresh clone.
6. Create the tables and sample data:
   ```bash
   "C:/xampp/php/php.exe" artisan migrate
   "C:/xampp/php/php.exe" artisan db:seed
   ```
7. Start the API (serves on http://127.0.0.1:8000):
   ```bash
   "C:/xampp/php/php.exe" artisan serve
   ```

## Tests

```bash
"C:/xampp/php/php.exe" artisan test
```

Tests run against the MySQL database `ecomm_test` (see `backend/phpunit.xml`), not SQLite, so column types and timezone behaviour match the real app.

The app timezone is `Asia/Jakarta` (`APP_TIMEZONE` in `.env`); daily sales totals depend on it.

## Akun kasir dan data contoh

`artisan db:seed` mengisi satu akun kasir, 22 menu (12 makanan, 10 minuman) dan beberapa transaksi contoh.

| Username | Password |
|---|---|
| `kasir` | `kasir123` |

This is a shared local teaching account. It is not for production.

The sample transactions are dated relative to the day you seed (today, yesterday, 2 and 3 days ago), so the history screen's default "today" view is never empty. They are all `paid` with `paid_at` set. They deliberately do **not** reduce menu stock: the stock numbers in the seeder are already the current stock, so this is not a bug.

To reset everything to this seeded state: `"C:/xampp/php/php.exe" artisan migrate:fresh --seed` (from `backend/`).
