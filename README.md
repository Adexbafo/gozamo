# GoZaMo (Goal Zap Monero)

Privacy-first Nostr football prediction game with Lightning (sats) zaps, Monero (XMR) tipping, weighted pools, and supporters clubs.

## Repository Layout
- `mobile/` — Flutter frontend prototype (Android, iOS, Desktop/Linux)
- `backend/` — Laravel REST API (scaffolded, upcoming)
- `docs/` — Game design document and specs (`docs/GAME_DESIGN.md`)

## Running the Flutter Prototype
```bash
cd mobile
flutter pub get
flutter run -d linux
```

## Local Development Quickstart

### Laravel API
```bash
cd backend
php artisan migrate:fresh --seed
php artisan serve --host=127.0.0.1 --port=8000
php artisan test
```

### Flutter app

The app runs in mock mode by default:
```bash
cd mobile
flutter run -d linux
```

To connect it to the local Laravel API:
```bash
cd mobile
flutter run -d linux --dart-define=USE_MOCK_API=false --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```

Live Nostr sign-in currently requires real NIP-98 BIP-340 Schnorr verification; this is scheduled for the hardening pass.

Run the Flutter checks from `mobile/`:
```bash
flutter analyze
flutter test
```

## Status
Early UI/UX prototype using mock fixture, prediction, club, and claim data.

## License
See [LICENSE](LICENSE) for details.
