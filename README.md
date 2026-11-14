# Kantin POS

Teaching project: a school canteen point-of-sale. A Flutter app (`mobile/`) talks to a Laravel 12 JSON API (`backend/`) backed by MySQL.

## Backend setup (Windows + XAMPP, Git Bash)

**Use XAMPP's PHP, not the PHP on your PATH.** The `php` on your PATH may be a different version without the `openssl` extension, and Composer will fail on it. Every command below spells out the full XAMPP path on purpose: never replace it with bare `php`.

1. Start **Apache** and **MySQL** in the XAMPP Control Panel.
2. Create two databases (`ecomm_test` is used only by the automated tests):
   ```bash
   "C:/xampp/mysql/bin/mysql.exe" -u root -e "CREATE DATABASE ecomm; CREATE DATABASE ecomm_test;"
   ```
3. Install dependencies and configure (defaults in `.env.example` match XAMPP: user root, no password, database `ecomm`):
   ```bash
   cd backend
   "C:/xampp/php/php.exe" "C:/Users/53205/bin/composer.phar" install
   cp .env.example .env
   "C:/xampp/php/php.exe" artisan key:generate
   ```
4. Sanctum (API tokens) is already part of the project, so `artisan install:api` is **not** needed on a fresh clone.
5. Create the tables and sample data:
   ```bash
   "C:/xampp/php/php.exe" artisan migrate
   "C:/xampp/php/php.exe" artisan db:seed
   ```
6. Start the API (serves on http://127.0.0.1:8000):
   ```bash
   "C:/xampp/php/php.exe" artisan serve
   ```

## Tests

```bash
"C:/xampp/php/php.exe" artisan test
```

Tests run against the MySQL database `ecomm_test` (see `backend/phpunit.xml`), not SQLite, so column types and timezone behaviour match the real app.

The app timezone is `Asia/Jakarta` (`APP_TIMEZONE` in `.env`); daily sales totals depend on it.
