# JEJAK AMAN

**Teman Aman di Setiap Jejak** — Aplikasi keselamatan pendakian (offline-first).

Repository ini terdiri dari **3 aplikasi**:

| Folder | Aplikasi | Stack |
|--------|----------|-------|
| `BE` | Backend API | Laravel 12, PHP 8.2+, MySQL, Sanctum |
| `FE_MOBILE` | Aplikasi Mobile (pendaki) | Flutter, BLE, GPS, SQLite |
| `FE` | Web Admin / Operator | React 19 + Vite |

---

## 1. FITUR UTAMA

- **Solo Mode** — pendakian sendiri dengan rencana checkpoint (pos/puncak), prediksi waktu tiba, countdown, progress, update prediksi.
- **Group Mode** — pendakian berkelompok dengan:
  - lokasi antar-member di map (via BLE + backend),
  - status keselamatan member (AMAN / PERLU PERHATIAN / TIDAK AMAN / Menunggu Koneksi),
  - SOS grup (dikirim ke backend, semua member menerima),
  - member keluar grup / host menyelesaikan pendakian.
- **SOS** — tombol darurat: simpan lokal + kirim ke grup/kontak darurat.
- **Offline-first** — data disimpan di SQLite, sinkronisasi ke backend saat online (sync queue).
- **Peta Offline** — (dalam pengembangan).
- **Kontak Darurat** — dikelola lokal, sinkron ke server.

---

## 2. PERSYARATAN SISTEM (REQUIREMENTS)

### 2.1 Backend (BE)

| Requirement | Versi |
|-------------|-------|
| PHP | **8.2 atau lebih baru** |
| Composer | 2.x |
| MySQL | 5.7+ / 8.x |
| Laravel | 12 (di-resolve otomatis oleh composer) |
| Ekstensi PHP | `pdo_mysql`, `mbstring`, `openssl`, `tokenizer`, `xml`, `ctype`, `json` |

### 2.2 Mobile (FE_MOBILE)

| Requirement | Versi |
|-------------|-------|
| Flutter SDK | **3.44+** (Dart 3.12.2) |
| Android SDK | API 21+ (Android 5.0+) |
| Java | 17 (untuk Gradle Android) |
| Perangkat | Android dengan Bluetooth & GPS |

Dependency Flutter utama: `dio`, `provider`, `go_router`, `flutter_blue_plus`, `geolocator`, `sqflite`, `flutter_map`, `shared_preferences`, `flutter_secure_storage`, `video_player`.

### 2.3 Web Admin (FE)

| Requirement | Versi |
|-------------|-------|
| Node.js | 18+ |
| npm | 9+ |
| Vite | 8 (di-resolve otomatis) |

---

## 3. CARA MENJALANKAN

### 3.1 Backend (Laravel)

```bash
# masuk folder backend
cd BE

# install dependency
composer install

# buat file env & generate key
cp .env.example .env
php artisan key:generate

# buat database di MySQL (sekali)
# mysql -u root -p -e "CREATE DATABASE jejak_aman;"

# sesuaikan kredensial DB di .env
#   DB_DATABASE=jejak_aman
#   DB_USERNAME=root
#   DB_PASSWORD=

# jalankan migrasi + seed
php artisan migrate --seed

# jalankan server (dapat diakses perangkat lain di jaringan)
php artisan serve --host=0.0.0.0 --port=8000
```

Server berjalan di `http://localhost:8000` (atau `http://<IP_LAN>:8000`).

#### Tunnel ke perangkat (opsional, jika tidak satu jaringan)

```bash
ngrok http 8000
# catat URL https, contoh: https://xxxx.ngrok-free.app
```

> Backend harus berjalan **sebelum** menjalankan mobile.

### 3.2 Mobile (Flutter)

```bash
cd FE_MOBILE

# install dependency
flutter pub get

# cek perangkat terhubung
flutter devices
# contoh output:
#   3330801710000EV      device    <- HP A
#   863d005830483132385113f9366a8c device <- HP B
```

#### Konfigurasi URL API

URL API diambil dari file **`assets/config.json`** (bisa diedit tanpa mengubah kode Dart):

```json
{
  "api_base_url": "https://tumble-distrust-recognize.ngrok-free.dev/api/v1"
}
```

- Gunakan URL **ngrok / LAN IP / emulator**.
- Untuk emulator Android gunakan `http://10.0.2.2:8000/api/v1`.
- Prioritas URL: **`assets/config.json`** dipakai lebih dulu; bila file tidak ada/rusak → fallback `--dart-define=API_BASE_URL` → default build-time di `app_config.dart`.

#### Menjalankan

```bash
# satu HP (pakai URL dari assets/config.json)
flutter run -d <DEVICE_ID>

# atau override URL langsung
flutter run -d <DEVICE_ID> \
  --dart-define=API_BASE_URL=https://<TUNNEL>/api/v1
```

Contoh 2 HP untuk Group Mode:

```bash
flutter run -d 3330801710000EV
# terminal lain:
flutter run -d 863d005830483132385113f9366a8c
```

#### Build APK (tanpa run interaktif)

```bash
cd FE_MOBILE
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

#### Verifikasi kode

```bash
cd FE_MOBILE
dart format .
flutter analyze
flutter test
```

### 3.3 Web Admin (FE) — opsional

```bash
cd FE
npm install
npm run dev
# buka http://localhost:5173
```

Untuk production:

```bash
npm run build
npm run preview
```

---

## 4. AKUN DEMO

| Role | Email | Password |
|------|-------|----------|
| Admin | `admin@jejakaman.test` | `password` |
| User | `user@jejakaman.test` | `password` |

> Ganti kredensial demo sebelum deployment.

---

## 5. ARSITEKTUR SINGKAT

### 5.1 Mobile (Flutter) — struktur

```
lib/
├─ core/            # config, network (dio+interceptor), routing, services (ble, storage, secure token)
├─ data/
│  ├─ models/       # safety_models, solo_checkpoint, ...
│  ├─ local/        # sqflite (jejak_aman_database), LocalSafetyRepository
│  └─ dummy/        # data dummy (mock)
├─ features/
│  ├─ auth/         # splash, login, register, onboarding
│  ├─ solo_hiking/  # setup, dashboard, safety check
│  ├─ group_hiking/ # group mode, dashboard, member detail, alerts
│  ├─ home/         # home & mode selection
│  ├─ history/      # riwayat pendakian
│  ├─ emergency/    # SOS, kontak darurat
│  ├─ map/          # offline map (dalam pengembangan)
│  └─ profile/      # settings, ble diagnostic
├─ services/
│  ├─ safety/       # SafetyMonitorService (solo+group lifecycle)
│  ├─ group/        # BLE coordinator, proximity, mapper, message codec
│  ├─ ble/          # proximity abstraction
│  ├─ gps/          # GpsService
│  └─ sync/         # sync queue ke backend
└─ shared/          # komponen UI bersama
```

### 5.2 Backend (Laravel) — endpoint utama

**Public**
- `POST /api/v1/auth/register`
- `POST /api/v1/auth/login`
- `GET /api/v1/mountains`

**Authenticated (user)**
- `GET /api/v1/auth/me`
- `POST /api/v1/auth/logout`
- `POST /api/v1/expeditions`
- `POST /api/v1/expeditions/{id}/start`
- `POST /api/v1/expeditions/checkout`
- `POST /api/v1/groups`
- `POST /api/v1/groups/join`
- `GET /api/v1/groups/{id}`
- `POST /api/v1/groups/{id}/session/start`
- `POST /api/v1/groups/{id}/session/finish`
- `POST /api/v1/groups/{id}/locations`
- `DELETE /api/v1/groups/{id}/leave`
- `POST /api/v1/groups/{id}/sos`
- `GET /api/v1/groups/{id}/sos`
- `POST /api/v1/sync`
- `POST /api/v1/sync/locations`
- `POST /api/v1/sync/contacts`
- `POST /api/v1/alerts/missing`
- `apiResource /api/v1/emergency-contacts`
- `GET/POST /api/v1/hiking-sessions`

**Admin**
- `GET /api/v1/admin/dashboard`
- `GET /api/v1/admin/expeditions`
- `GET /api/v1/admin/checkouts`
- `GET /api/v1/admin/alerts`
- `PATCH /api/v1/admin/alerts/{id}/resolve`

### 5.3 Format response

Semua endpoint memakai envelope konsisten:

```json
// sukses
{ "success": true, "message": "...", "data": {}, "meta": { "timestamp": "..." } }

// error
{ "success": false, "message": "...", "errors": {}, "meta": { "timestamp": "...", "request_id": "..." } }
```

Autentikasi: **Laravel Sanctum** (Bearer token). Log request: `BE/storage/logs/laravel.log`.

---

## 6. BASIS DATA LOKAL (Mobile)

SQLite `jejakaman.db` menyimpan:

- `hiking_sessions` — sesi solo & group (status active/completed)
- `solo_checkpoints` — rencana pos/puncak + target waktu
- `solo_checkpoint_history` — riwayat perubahan prediksi
- `gps_points` — track GPS
- `safety_events` — event SOS / check-in
- `sync_queue` — outbox sinkronisasi
- `emergency_contacts` — kontak darurat lokal
- `groups_cache` / `group_members_cache` — cache grup

---

## 7. RESET ENVIRONMENT TESTING

Tersedia script batch di root (untuk **testing saja**, jangan di production):

```cmd
reset_testing_multi.bat   // reset backend + clear data semua HP
clear_mobile.bat          // clear data app di semua HP
reset_backend.bat         // reset backend saja
```

Setelah reset, login ulang dengan akun demo (lihat bagian 4).

---

## 8. TROUBLESHOOTING UMUM

| Masalah | Solusi |
|---------|--------|
| App error "server tidak dapat terhubung" | Pastikan backend jalan + ngrok/LAN aktif; cek `assets/config.json` URL |
| Status member "Menunggu Koneksi" terus | Pastikan Bluetooth & Lokasi ON, host sudah "Mulai Pendakian", kedua HP dekat |
| SOS tidak tampil di member lain | Backend harus online (SOS grup via backend); cek `adb logcat | grep SOS` |
| Token login lama setelah reset backend | `clear_mobile.bat` atau logout lalu login ulang |
| Port 8000 sudah dipakai | Ganti port & sesuaikan URL config |

---

## 9. LISENSI & KETERANGAN

- Project internal untuk demonstrasi **JejakAman**.
- Jangan commit file sensitif: `.env`, token, password production.
- Log tidak boleh berisi header Authorization / token.
