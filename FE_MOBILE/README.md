# JejakAman Mobile

Flutter mobile application. The API URL is supplied at build/run time; changing a phone, Wi-Fi network, tunnel, or deployment environment does not require Dart source changes.

## API environment configuration

Use one `API_BASE_URL` value for every environment. It must be an absolute `http` or `https` URL. The app normalizes the trailing slash and sends `mountains` to `<API_BASE_URL>/mountains`.

The app intentionally fails with a clear configuration error when `API_BASE_URL` is omitted. Do not add a LAN IP, tunnel URL, or production domain to Dart source code.

### LAN development

Start Laravel so it is reachable from the network:

```powershell
php artisan serve --host=0.0.0.0 --port=8000
```

Then run Flutter from `FE_MOBILE` using the current PC IPv4 address:

```powershell
flutter run -d <DEVICE_ID> `
  --dart-define=API_BASE_URL=http://<PC_LAN_IP>:8000/api/v1
```

The phone and PC must be on the same LAN. The PC address may change; pass the current address at runtime.

### Cloudflare Tunnel

Run Laravel on port `8000`, start the tunnel, then pass the HTTPS URL supplied by Cloudflare:

```powershell
flutter run -d <DEVICE_ID> `
  --dart-define=API_BASE_URL=https://<TUNNEL_HOST>/api/v1
```

Do not commit or hardcode a temporary tunnel hostname.

### ngrok

```powershell
ngrok http 8000
flutter run -d <DEVICE_ID> `
  --dart-define=API_BASE_URL=https://<NGROK_HOST>/api/v1
```

Use the current HTTPS hostname shown by ngrok.

### Production or staging

Use the real API domain supplied by the deployment owner:

```powershell
flutter build apk --release `
  --dart-define=API_BASE_URL=https://api.example.com/api/v1
```

`api.example.com` is only a placeholder. Do not treat it as a real project domain.

## Checks

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug `
  --dart-define=API_BASE_URL=http://<PC_LAN_IP>:8000/api/v1
```

For a physical Android phone, use the PC LAN address. For an Android emulator, use the host address appropriate to the emulator, supplied through `API_BASE_URL`; the application source does not select URLs by device.

## Security

The app does not attach Dio's verbose request logger. Authorization headers, passwords, tokens, and sensitive payloads must not be written to logs. Release builds must use HTTPS. No TLS verification bypass is configured.

Android currently permits cleartext traffic for LAN development. Use HTTPS tunnel/staging/production URLs outside local development and review this manifest setting before a production release.
