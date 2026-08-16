# JEJAKAMAN — PROJECT STATUS CHECKLIST

**Diperbarui:** 17 Agustus 2026

Daftar pekerjaan yang sudah selesai dan yang belum, cara menjalankan, serta alur kerja untuk **Solo Mode** dan **Group Mode**.

---

## 1. RINGKASAN STATUS

| Area | Status | Catatan |
|------|--------|---------|
| **Group Mode — fitur inti** | ✅ Berjalan | map, BLE, GPS, SOS, member sync |
| **Group Mode — session lifecycle** | ✅ Fixed | leave, restore, session isolation |
| **Group Mode — BLE status (lastSeen)** | ✅ Fixed | timeout 60s, self-probe guard |
| **Group Mode — SOS satu arah** | ✅ Fixed | payload kini membawa userId |
| **Solo Mode S1–S3** | ✅ Selesai | setup+checkpoint, dashboard, countdown |
| **Solo Mode S4–S6** | ⏳ Sebagian | GPS shared OK; update prediksi UI OK; sisanya lihat bawah |
| **Physical device test** | ⏳ Perlu 2–3 HP | masing-masing fitur |

---

## 2. GROUP MODE — SUDAH DIKERJAKAN

### Fitur
- [x] Create group (backend-authoritative, kode 8 karakter dari server)
- [x] Join group via kode (case-insensitive, normalize)
- [x] Start / finish session (host only)
- [x] Member auto-exit saat session selesai (BLE SESSION_END + polling)
- [x] Member "Keluar dari Grup" (soft-delete `status=left`, host tidak bisa keluar)
- [x] Restore active group setelah restart (validasi `session_status`)
- [x] Marker lokasi antar-device (backend + BLE dual path)
- [x] Lokasi remote tampil di map (parse `last_latitude/longitude` string/number)

### BLE / Safety Status
- [x] Proximity: WAITING_CONNECTION → SAFE/WARNING → CRITICAL (elapsed ≥ 60s)
- [x] Timeout default 60 detik (configurable build-time)
- [x] Guard self-probe (deviceId == localDeviceId tidak pernah ditandai hilang)
- [x] Guard scanner liveness (`isScanningNow`)
- [x] `_applyPeerLocation` recovery-only (tidak menimpa WARNING)
- [x] "Saya Aman" → force SAFE (manual override, monitoring tetap jalan)
- [x] Tidak menyebarkan DISCONNECT pada proximity timeout (anti false-alarm menyebar)
- [x] Diagnostic log `[BLE][diag]` (lastBleSeenAt, elapsed, lastResultAge, rssi)

### SOS (Group)
- [x] SOS outbound: konfirmasi → `triggerSos()` → satu event (guard duplikat)
- [x] SOS inbound: detail member pengirim (sheet), bukan dashboard generik
- [x] SOS payload membawa `deviceId + userId + timestamp` (fix satu arah)
- [x] Fallback identitas via userId bila deviceId belum sinkron
- [x] Dedup key `deviceId|timestamp` (event sama tidak muncul dua kali)
- [x] Mesh relay SOS (device yang baru connect tetap dapat sinyal, window 2 menit)
- [x] SOS stale guard (usia > 2 menit diabaikan)
- [x] "SOS Telah Ditangani" → nettakan resolved

### BUG yang sudah di-fix (Group)
- [x] Marker antar-device tidak muncul (BUG A)
- [x] Route/back dashboard: `GoError: There is nothing to pop`
- [x] Session selesai → member tetap di dashboard
- [x] Completed group ter-restore sebagai ACTIVE
- [x] SOS masuk dashboard salah / duplikat / berulang
- [x] Member "tidak terdeteksi" padahal HP berdekatan (self-probe + stale timestamp)
- [x] Exception "deactivated widget" dari timer `_refreshGroup`
- [x] Backend/ngrok offline memperlambat polling (short timeout 8s)

---

## 3. GROUP MODE — BELUM / PERLU VERIFIKASI

- [ ] **Physical test 2–3 HP** untuk BLE status stabil (dekat ≥ 5 menit, tanpa false alert)
- [ ] **Physical test SOS dua arah**: A→B dan B→A
- [ ] **Physical test route back Home** tanpa mengakhiri session
- [ ] **Physical test restart** saat group session active → restore benar
- [ ] Leader tidak bisa keluar tanpa menunjuk pengganti (endpoint transfer leadership belum ada)
- [ ] `getGroupAlerts()` / `SosRepository` masih dead code (belum dipakai)
- [ ] Sync outbox untuk member yang leave (perlu GC/retry lebih lanjut)
- [ ] Map offline (raster/vector pre-download) baru berupa placeholder

---

## 4. SOLO MODE — SUDAH DIKERJAKAN (S1–S3 + sebagian S5/S6)

### Data & Session
- [x] Tabel `solo_checkpoints` (id UUID stabil, order eksplisit, target_time ISO8601)
- [x] Tabel `solo_checkpoint_history` (append-only: previous → new target)
- [x] `createSoloSession` dalam satu transaksi (session + checkpoints)
- [x] Restore active solo session (restart & kembali dari setup)
- [x] Guard: tidak bisa buat sesi solo kedua saat masih active
- [x] `finishSession` → status `completed`, endedAt, history tetap

### Setup & Dashboard
- [x] Setup: nama gunung + checkpoint dinamis (add/hapus, nama bebas)
- [x] **Puncak selalu di akhir & tidak bisa dihapus** (pin checkpooint terakhir)
- [x] Dashboard: checkpoint berikutnya + countdown (Timer 1s)
- [x] Progress list `✓ → ○`
- [x] "Tandai Selesai" (manual) → progress maju
- [x] Auto-prompt "Semua checkpoint selesai → selesaikan?" (lembut, tidak force)
- [x] Update Prediksi (pilih checkpoint → date/time picker → update + history)
- [x] Stat GPS (durasi/jarak/ketinggian/kecepatan) — shared GpsService
- [x] Back dari dashboard → Home (session tetap ACTIVE)

### SOS Solo
- [x] Tombol SOS di `SessionActionBar` → dialog konfirmasi → `triggerSos()` (satu event)
- [x] "Saya Aman" → `checkInSafe()` (event tersimpan)

### Test
- [x] Model & repository test (roundtrip, progress, complete, update, restore)
- [x] Codec SOS test (userId), dedup test

---

## 5. SOLO MODE — BELUM / PERLU DITAMBAH

- [ ] **Physical test** alur penuh di HP (setup → countdown → tandai → restrict)
- [ ] **Auto-complete checkpoint** via GPS/lokasi (saat ini manual)
- [ ] **Notifikasi terlambat** dari targetTime (label "Terlambat" sudah tampil, belum notif lokal)
- [ ] **Emergency/SOS SOLO-specific event** terpisah (masih pakai `sos_activated` generik)
- [ ] **History perubahan prediksi tampilan** (data tercatat, belum ada screen melihatnya)
- [ ] **Hubungkan gunung ke backend `/mountains`** (saat ini user input bebas)
- [ ] Map Solo (dibuat belakangan, bukan prioritas awal)
- [ ] `SoloProgress` disinkron ke backend (belum — lokal dulu)

---

## 6. CARA MENJALANKAN

### Backend (Laravel)
```bash
cd BE
composer install
cp .env.example .env
php artisan key:generate
# buat DB:  CREATE DATABASE jejak_aman;
php artisan migrate --seed
php artisan serve --host=0.0.0.0 --port=8000
```
Tunnel (jika perlu): `ngrok http 8000` → catat URL HTTPS.

### Mobile (Flutter, 2 HP)
```bash
cd FE_MOBILE
flutter pub get

# HP A
flutter run -d <DEVICE_A_ID> --dart-define=API_BASE_URL=https://<NGROK>/api/v1

# HP B
flutter run -d <DEVICE_B_ID> --dart-define=API_BASE_URL=https://<NGROK>/api/v1
```
> `API_BASE_URL` bersifat build-time (`--dart-define`). Setiap ganti network/tunnel harus rebuild.

### Frontend Admin (React, opsional)
```bash
cd FE
npm install
npm run dev
```

### Build APK (untuk install manual)
```bash
cd FE_MOBILE
flutter build apk --debug --dart-define=API_BASE_URL=https://<NGROK>/api/v1
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

### Verifikasi kode
```bash
cd FE_MOBILE
dart format .
flutter analyze
flutter test
git diff --check
```

---

## 7. ALUR KERJA (FLOW)

### Group Mode
```
Home
 └─ Group Mode
     ├─ Create group (server code) ─────────────┐
     └─ Join group (by code) ───────────────────┤
                                                ▼
                                GROUP DASHBOARD (poll 8s)
                                                │
         Host: Mulai Pendakian ─────────────────┤
         Member: tunggu host ───────────────────┤
                                                ▼
                          BLE advertise/scan + GPS + map markers
                                                │
                           status: AMAN / PERLU PERHATIAN / TIDAK AMAN
                           (lastSeen ≥ 60s → lost → CRITICAL)
                                                │
                ┌───────────────────────────────┴─────────────────────┐
                ▼                                                    ▼
      Host: Selesaikan Pendakian                          Member: Keluar dari Grup
      (finish session, SESSION_END broadcast)             (status left, stop monitor)
                │                                                    │
                ▼                                                    ▼
          History  ← ●  semua device auto-exit                Home (group tak aktif)
```

### Solo Mode
```
Home
 └─ Solo Mode (Solo Setup)
     ├─ Nama gunung
     ├─ Checkpoint dinamis (Pos 1..Pos N, Puncak selalu terakhir)
     ├─ Prediksi waktu tiba tiap checkpoint (tanggal + jam)
     └─ Mulai Pendakian
                ▼
        SOLO DASHBOARD
        ├─ Checkpoint berikutnya + countdown (target - now)
        ├─ Progress ✓ → ○
        ├─ Tandai Selesai (manual)
        ├─ Update Prediksi (ubah waktu → history)
        ├─ GPS stat (shared)
        ├─ SOS (konfirmasi) / Saya Aman (checkInSafe)
        └─ Selesaikan Pendakian
                │
                ▼
         Session COMPLETED → History
```

### Navigasi umum
- Back dari dashboard **tidak** mengakhiri session (PopScope + `go(Home)`).
- Masuk kembali → restore active session (solo/group dibedakan).
- Restart app → active session direstore ke dashboard yang tepat.

---

## 8. TEST CHECKLIST DI HP

### Group Mode (2 HP)
- [ ] Create group → kode stabil (restart tidak berubah)
- [ ] Join group → kedua HP lihat 2 marker
- [ ] Start session → status AMAN saat dekat
- [ ] Jauhkan 1 HP > 60 detik → member jadi TIDAK AMAN
- [ ] Dekatkan lagi → recovery AMAN
- [ ] HP A SOS → HP B menerima (detail member)
- [ ] HP B SOS → HP A menerima (simetris)
- [ ] Host selesaikan → member auto-keluar
- [ ] Member keluar grup → tidak muncul lagi di host
- [ ] Matikan internet → tanpa crash, polling gagal cepat, BLE lokal tetap jalan

### Solo Mode (1 HP)
- [ ] Setup: nama + beberapa pos + Puncak terakhir
- [ ] Mulai → countdown tampil
- [ ] Tandai Selesai → progress maju
- [ ] Update Prediksi → countdown berubah
- [ ] Semua selesai → prompt muncul
- [ ] Back → Home; masuk lagi → restore
- [ ] Restart app → sesi tetap active
- [ ] SOS → satu event; "Saya Aman" → tersimpan

---

**Catatan:** Status "belum" di atas adalah **verifikasi fisik** atau fitur lanjutan yang sengaja tidak dikerjakan dalam milestone ini — bukan bug yang diketahui. Lihat laporan individu (GROUP_MODE_FIX_REPORT.md, GROUP_MODE_SESSION_LIFECYCLE_FIX_REPORT.md, GROUP_MODE_LEAVE_SOS_FIX_REPORT.md, URGENT_BUG_FIX_REPORT.md) untuk detail teknis tiap fix.