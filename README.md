# Safar_Driver_Mobile

Flutter mobile application for **Drivers** in the **Safar Intercity Transportation Coordination and Departure Management System** (Group 15).

Built to align with the Safar SRS/SDS specifications and the `Fita Alemayehu — Driver Mobile` UI flows, backed by the unified `Safar_Backend` REST API.

---

## Implemented Features

- **Driver Sign-In & Security Lockout (`FR-02`, `FR-18`)**
  - Station-Operator-onboarded login (`+251...` / `09...` phone normalization + 6-digit PIN), session restoration via `SharedPreferences`, and a 15-minute cooldown view after 5 failed attempts (`ACCOUNT_LOCKED`).
  - Live **EN / AM / AO** language selector (`English`, `አማርኛ`, `Afaan Oromo`).
- **Corridor Demand & Intended Trip Announcement (`FR-06`, `FR-07`)**
  - Read-only **Outbound vs. Return** passenger demand split (`Reserved` vs `Requests`, time windows, official locked MoL fare) plus empty-demand handling.
  - **Announce Intended Trip** modal bottom sheet (`POST /api/trips`) gated by APR & compliance readiness.
- **Trips, Manifest Privacy & Delay/Cancel Alerts (`FR-08`, `SRS 3.5 #4`)**
  - Filterable driver trips (`All`, `Announced`, `Boarding`, `Delayed`, `Flagged`) with `APR` badges.
  - Passenger manifest showing seat number, passenger name, booking code, and channel (`Mobile` / `*842# USSD`) while **never exposing Chapa/Telebirr payment credentials**.
  - Delay (`Delayed`) and Cancellation (`Cancelled`) alert sheet triggering `PATCH /api/trips/:id/status`.
- **Cash Settlement & Vehicle APR Compliance (`FR-05`, `FR-10`)**
  - Trip-by-trip **Cash Settlement Ledger** (Gross Fares, Cash Handover, Net Driver Payout) and settlement receipt dialog.
  - **Vehicle & APR Status** screen with valid APR capability slip and expired-license/permit compliance guard blocking new trip announcements.
- **Offline Cache & In-App `*842#` USSD Simulator (`FR-17`, `US-17`)**
  - Automatic connectivity monitoring (`connectivity_plus`) with `Offline Mode — Cached Data` banner showing cached snapshots (`LocalCache`).
  - Interactive in-app `*842#` / `*842*4#` dialer wired to `POST /api/ussd/session` with an automatic local mock GSM fallback.

---

## Project Structure

```text
lib/
├── main.dart
├── core/
│   ├── config/app_config.dart
│   ├── l10n/app_localizations.dart
│   ├── network/api_client.dart
│   ├── router/app_router.dart
│   ├── storage/local_cache.dart
│   └── theme/app_theme.dart
├── features/
│   ├── auth/          # LoginScreen, AuthService
│   ├── dashboard/     # DriverHomeScreen, DashboardService
│   ├── earnings/      # CheckoutSummaryScreen, EarningsService
│   ├── profile/       # ProfileScreen
│   ├── trips/         # AssignedTripsScreen, TripManifestScreen, TripService
│   ├── ussd/          # UssdSimulatorScreen, UssdService
│   └── vehicle/       # VehicleStatusScreen, VehicleService
└── shared/
    ├── models/        # DriverModel
    └── widgets/       # LanguageSwitcher, OfflineBanner, PrimaryButton, StatusBadge
```

---

## Running Locally

### 1. Backend Connection
By default (`lib/core/config/app_config.dart`), the app targets:
- **Android emulator:** `http://10.0.2.2:3000`
- **Linux / macOS / Web / iOS simulator:** `http://localhost:3000`

Override at runtime with `--dart-define`:

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

Demo driver credentials (when `Safar_Backend` is seeded via `npm run seed:driver`):
- **Phone:** `+251911482910` (or `0911482910`)
- **PIN:** `123456`

### 2. Debug Build on a Real Phone (Same Wi-Fi)

Connect your phone and computer to the same Wi-Fi network, find your computer's local IP address, and run:

```bash
flutter run --dart-define=API_BASE_URL=http://<computer-ip>:3000
```

Debug and profile builds allow plain `http://` addresses on a local network.

### 3. Static Analysis & Tests

```bash
flutter analyze --no-fatal-infos
flutter test
```

---

## Android Release Build

1. **Create an upload keystore** (once):

   ```bash
   keytool -genkey -v -keystore android/app/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

   Back up the keystore file and its passwords in a secure place outside Git. Both `android/key.properties` and `*.jks` / `*.keystore` files are already ignored by Git.

2. **Fill in `android/key.properties`**:

   Copy `android/key.properties.example` to `android/key.properties` and enter your real `storeFile`, `storePassword`, `keyAlias`, and `keyPassword` values. Release builds fail if this file is missing or incomplete and never fall back to the debug key.

3. **Build the release APK** with an `https://` backend URL:

   ```bash
   flutter build apk --release --dart-define=API_BASE_URL=https://your-server.example
   ```

   Release builds require a valid `https://` `API_BASE_URL` with a host and will show a setup error screen instead of falling back to `localhost` or `10.0.2.2`.

## Automatic checks

GitHub Actions runs checks on every push, pull request, and manual dispatch. It fetches locked dependencies, runs static analysis (failing on warnings or errors), executes tests, and builds the debug web target.

Run the same checks locally:

```bash
flutter pub get --enforce-lockfile && flutter analyze --no-fatal-infos
flutter test && flutter build web --debug --dart-define=API_BASE_URL=http://localhost:3000
```
