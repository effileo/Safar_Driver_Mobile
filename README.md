# Safar_Driver_Mobile

Flutter mobile application for **Drivers** in the **Safar Intercity Transportation Coordination and Departure Management System** (Group 15).

Built to align with the Safar SRS/SDS specifications and the `Fita Alemayehu — Driver Mobile` UI flows, backed by the unified `Safar_Backend` REST API.

---

## Implemented Features

Requirement numbers are those of the Safar SRS (D5).

- **Sign-in (`FR-01`, `US-00`)**
  - Phone and PIN sign-in for drivers registered by a Station Operator, with a 15-minute lockout after 5 wrong attempts.
  - The sign-in token is kept in the device's secure storage. The National ID is never saved on the device. With "Keep shift active" off, nothing about the driver or passengers is saved.
- **Demand (`FR-04`, `US-03`)**
  - Read-only outbound and return demand per route and day, with a separate day for the return direction. Safar never assigns trips.
- **Announce a trip (`FR-03`, `US-02`)**
  - Any date and time up to 60 days ahead, vehicle choice and an **optional return trip** with its own time. Going and return are saved together or not at all (`POST /api/trips`, `POST /api/trips/round-trip`).
  - Blocked when the licence or permit expires before departure, or when trips overlap.
- **Trips, passenger list and seats (`FR-14`, `US-12`)**
  - Trip list with status filters, passenger list without payment credentials, and a seat map drawn from the vehicle's own seat count.
  - Delay and cancellation, which notify booked passengers in their own language (simulated SMS).
- **Settlement (`FR-10`, `US-08`)**
  - Fares paid by passengers, money received from the station and money still owed. No fee is deducted.
- **Vehicle and approval (`FR-02`, `FR-11`)**
  - Licence, permit and the station's inspection result and approval code. A failed inspection blocks only that trip.
- **Languages and offline use (`FR-18`, `US-16`, `US-17`)**
  - English, Amharic and Afaan Oromo. Saved data is labelled with its time, and changes are disabled while offline.
- **USSD `*842#` (`FR-15`, `US-13`)**
  - A signed-in screen that runs the real USSD menu through `POST /api/ussd/simulator`. It needs a connection and never pretends that a request succeeded.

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
│   ├── storage/       # LocalCache, SecureTokenStore
│   └── theme/app_theme.dart
├── features/
│   ├── auth/          # LoginScreen, AuthService
│   ├── dashboard/     # DriverHomeScreen, DashboardService
│   ├── earnings/      # CheckoutSummaryScreen, EarningsService
│   ├── profile/       # ProfileScreen
│   ├── trips/         # AssignedTripsScreen, TripManifestScreen, TripSeatsScreen, TripService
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
