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
  - Trip-by-trip **Cash Settlement Ledger** (Gross Fares, 10% Station Fee, Cash Handover, Net Driver Payout) and settlement receipt dialog.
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

### 2. Static Analysis & Tests

```bash
flutter analyze --no-fatal-infos
flutter test
```
