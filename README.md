# Kantin POS

Teaching project: a school canteen point-of-sale. A Flutter app (`mobile/`) talks to a Laravel 12 JSON API (`backend/`) backed by MySQL.

## Backend setup (Windows + XAMPP)

1. Start **Apache** and **MySQL** in the XAMPP Control Panel.
2. Create two databases (the second is used only by the automated tests):
   ```bash
   C:\xampp\mysql\bin\mysql.exe -u root -e "CREATE DATABASE ecomm; CREATE DATABASE ecomm_test;"
   ```
3. **Use XAMPP's PHP, not the PHP on your PATH.** The PATH `php` may be a different version without the `openssl` extension, and Composer will fail on it. Always call:
   ```bash
   C:\xampp\php\php.exe
   ```
   Examples below use `php` as shorthand for that full path. Composer is run the same way: `C:\xampp\php\php.exe <path-to>/composer.phar ...`
4. Install dependencies and configure:
   ```bash
   cd backend
   php <path-to>/composer.phar install
   copy .env.example .env      # defaults match XAMPP: root, no password, database "ecomm"
   php artisan key:generate
   ```
5. Sanctum (API tokens) is already part of the project, so `php artisan install:api` is **not** needed on a fresh clone. It was run once when the project was created.
6. Create the tables and sample data:
   ```bash
   php artisan migrate
   php artisan db:seed
   ```
7. Start the API: `php artisan serve` (serves on http://127.0.0.1:8000).

## Tests

```bash
php artisan test
```

Tests run against the MySQL database `ecomm_test` (see `backend/phpunit.xml`), not SQLite, so column types and timezone behaviour match the real app.

The app timezone is `Asia/Jakarta` (`APP_TIMEZONE` in `.env`); daily sales totals depend on it.
