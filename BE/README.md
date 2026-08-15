# JEJAK AMAN - Backend

Backend API untuk sistem keselamatan pendaki. FE terdiri dari:
- User: Flutter mobile app
- Admin/operator: React PWA

## Stack

- Laravel 12
- PHP 8.2+
- MySQL
- Laravel Sanctum
- REST API
- SQLite hanya untuk testing bila diperlukan

## Prinsip arsitektur

1. Flutter tidak pernah mengakses MySQL langsung.
2. BLE bekerja antar-device secara lokal. Backend menerima hasil sinkronisasi ketika internet tersedia.
3. Semua API memakai envelope response:
   - success
   - message
   - data/errors
   - meta.timestamp
   - X-Request-ID
4. Request API dicatat melalui `ApiLogger`.
5. Role `admin` dipakai React PWA operator.
6. Role `user` dipakai Flutter.
7. Endpoint admin dipisahkan di `/api/v1/admin/*`.

## Instalasi

```bash
composer install
cp .env.example .env
php artisan key:generate
```

Buat database MySQL:

```sql
CREATE DATABASE jejak_aman;
```

Lalu:

```bash
php artisan migrate:fresh --seed
php artisan serve
```

Install Sanctum:

```bash
composer update
```

Jika paket belum terpasang:

```bash
php artisan vendor:publish --provider="Laravel\Sanctum\SanctumServiceProvider"
```

## Demo account

Admin:
- email: `admin@jejakaman.test`
- password: `password`

User:
- email: `user@jejakaman.test`
- password: `password`

Ganti kredensial demo sebelum deployment.

## Endpoint utama

### Public
- `POST /api/v1/auth/register`
- `POST /api/v1/auth/login`
- `GET /api/v1/mountains`

### User
- `GET /api/v1/auth/me`
- `POST /api/v1/auth/logout`
- `POST /api/v1/expeditions`
- `POST /api/v1/expeditions/{id}/start`
- `POST /api/v1/expeditions/checkout`
- `POST /api/v1/groups`
- `POST /api/v1/groups/join`
- `GET /api/v1/groups/{id}`
- `POST /api/v1/sync/locations`
- `POST /api/v1/sync/contacts`
- `POST /api/v1/alerts/missing`

### Admin
- `GET /api/v1/admin/dashboard`
- `GET /api/v1/admin/expeditions`
- `GET /api/v1/admin/checkouts`
- `GET /api/v1/admin/alerts`
- `PATCH /api/v1/admin/alerts/{id}/resolve`

## Response

Success:

```json
{
  "success": true,
  "message": "Login berhasil.",
  "data": {},
  "meta": {
    "timestamp": "2026-08-09T00:00:00.000000Z"
  }
}
```

Error:

```json
{
  "success": false,
  "message": "Validasi gagal.",
  "errors": {
    "email": ["The email field is required."]
  },
  "meta": {
    "timestamp": "2026-08-09T00:00:00.000000Z",
    "request_id": "..."
  }
}
```

## Ngrok

Jalankan:

```bash
php artisan serve --host=0.0.0.0 --port=8000
ngrok http 8000
```

Base URL Flutter/React menjadi:

```text
https://SUBDOMAIN.ngrok-free.app/api/v1
```

Jangan commit `.env`, token, password production, atau credential database.
