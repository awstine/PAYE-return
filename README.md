# PAYE Return Helper

A monthly PAYE return helper built with a **Python (FastAPI + SQLite)** backend API and a **Flutter** mobile app. Users can prepare a return in a 3-step flow, save drafts at any step, search and filter saved returns, and submit returns as immutable read-only records.

---

## Project Structure

```text
paye-return-helper/
├── backend/
│   ├── tax_rules.json          # All tax rates, caps, minimums, bands & relief in one config file
│   ├── tax_calculator.py       # Exact Decimal (ROUND_HALF_UP) PAYE calculation logic
│   ├── database.py             # SQLite table setup and CRUD queries
│   ├── validation.py           # KRA PIN, month, and input validation helpers
│   ├── main.py                 # FastAPI endpoints and consistent JSON error handling
│   ├── requirements.txt
│   └── tests/
│       ├── test_tax_calculator.py
│       └── test_api.py
├── mobile/
│   ├── pubspec.yaml
│   ├── lib/
│   │   ├── config.dart         # Single API_BASE_URL configuration
│   │   ├── main.dart
│   │   ├── models/paye_return.dart
│   │   ├── services/api_service.dart
│   │   ├── utils/validators.dart
│   │   ├── widgets/breakdown_card.dart
│   │   └── screens/
│   │       ├── returns_list_screen.dart
│   │       ├── return_form_screen.dart
│   │       └── return_detail_screen.dart
│   └── test/
│       ├── validators_test.dart
│       └── widget_test.dart
├── docs/screenshots/
├── run_tests.sh                # One-command test runner
└── README.md
```

---

## Prerequisites

- **Backend:** Python 3.11–3.13 (the pinned dependencies have not been verified on Python 3.14+)
- **Mobile:** Flutter SDK 3.22+ (Dart 3.3+) and an Android emulator or physical Android phone

---

## How to Install and Run

### 1. Backend API (FastAPI + SQLite)

#### macOS / Linux

```bash
cd paye-return-helper/backend
python3.12 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

#### Windows PowerShell

From the repository root, use Python 3.12 (or another supported version):

```powershell
cd paye-return-helper\backend
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe -m uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

- API base URL on your machine: `http://localhost:8000`
- Interactive API docs (Swagger UI): `http://localhost:8000/docs`
- SQLite database file (`paye-return-helper/backend/paye_returns.db`) is created automatically on startup.

> Binding to `--host 0.0.0.0` is important so both an Android emulator and a physical Android phone on the same Wi-Fi network can reach the API.

### 2. Mobile App (Flutter — Android)

The Android project files are included in the repository. From the repository root, fetch packages and run the app:

```bash
cd paye-return-helper/mobile
flutter pub get
flutter run
```

#### Pointing the App at the Backend API

The API URL is configured in one place (`paye-return-helper/mobile/lib/config.dart`) and defaults to `http://10.0.2.2:8000`:

- **Android Emulator:**
  ```bash
  flutter run
  ```
  *(Inside an Android emulator, `10.0.2.2` maps directly to your computer's `localhost`.)*

- **Physical Android Phone (Option A — Same Wi-Fi LAN IP):**
  Find your computer's local IP address (e.g. `192.168.1.25`) and pass it with `--dart-define`:
  ```bash
  flutter run --dart-define=API_BASE_URL=http://192.168.1.25:8000
  ```

- **Physical Android Phone (Option B — USB with `adb reverse`):**
  ```bash
  adb reverse tcp:8000 tcp:8000
  flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000
  ```

---

## How to Run Tests (One Command)

From the repository root, use the script for your shell:

**macOS / Linux / Git Bash**

```bash
bash ./paye-return-helper/run_tests.sh
```

**Windows PowerShell**

```powershell
.\paye-return-helper\run_tests.ps1
```

This runs:
1. All backend unit tests (`paye-return-helper/backend/tests/test_tax_calculator.py` — 4 golden examples, exact tax band boundaries, NSSF cap, SHIF minimum, `ROUND_HALF_UP` rounding, invalid input rejection).
2. All backend API integration tests (`paye-return-helper/backend/tests/test_api.py` — `/calculate`, partial drafts, filter & search, validation error responses, submission flow, and `409 Conflict` immutability checks on Submitted returns).
3. All Flutter unit and widget tests (`paye-return-helper/mobile/test/validators_test.dart`, `paye-return-helper/mobile/test/widget_test.dart`) whenever `flutter` is installed in `PATH`.

---

## API Endpoints Summary

| Method | Path | Purpose |
|---|---|---|
| `GET` | `/health` | Health check |
| `POST` | `/calculate` | Calculate PAYE breakdown for a `gross_salary` (server source of truth) |
| `POST` | `/returns` | Create a new `DRAFT` return (gross salary optional for Step 1 drafts) |
| `GET` | `/returns` | List returns; supports `?status=DRAFT|SUBMITTED` and `?search=<name or PIN>` |
| `GET` | `/returns/{id}` | Fetch a single return |
| `PUT` | `/returns/{id}` | Update a `DRAFT` return (returns `409` if `SUBMITTED`) |
| `POST` | `/returns/{id}/submit` | Validate complete return, recalculate PAYE on server, lock as `SUBMITTED` |
| `DELETE` | `/returns/{id}` | Delete a `DRAFT` return (returns `409` if `SUBMITTED`) |

All error responses use a consistent JSON format:

```json
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Please fix the highlighted fields.",
    "details": {
      "kra_pin": "KRA PIN must start with A or P, followed by 9 digits and 1 capital letter (e.g. A123456789B)."
    }
  }
}
```

---

## Screenshots

| Returns List (Filter & Search) | Step 1 (KRA PIN Validation) | Step 3 (PAYE Breakdown) | Submitted (Read-Only) |
|---|---|---|---|
| <img src="paye-return-helper/docs/screenshots/01_returns_list.png" alt="Returns List" width="160" height="327"> | <img src="paye-return-helper/docs/screenshots/02_step1_validation.png" alt="Step 1 Details" width="160" height="327"> | <img src="paye-return-helper/docs/screenshots/03_step3_summary.png" alt="Step 3 Summary" width="160" height="327"> | <img src="paye-return-helper/docs/screenshots/04_submitted_readonly.png" alt="Submitted Detail" width="160" height="327"> |

---

## Assumptions

1. **Simplified tax rules only:** Calculations strictly follow the exercise rules stored in `paye-return-helper/backend/tax_rules.json` (not real KRA statutory law).
2. **Gross salary of `0.00`:** SHIF still applies the `300.00` minimum per the rule (`2.75% of gross salary, minimum 300`), and taxable pay is clamped to `0.00` (`never below 0`), giving `0.00` PAYE.
3. **Partial drafts:** Saving a draft at Step 1 requires valid `full_name`, `kra_pin`, and `month`, while `gross_salary` is optional (`null`). Submitting a return strictly requires `gross_salary` to be present and non-negative.
4. **KRA PIN strict uppercase:** The backend enforces `^[AP][0-9]{9}[A-Z]$` strictly without silently rewriting invalid lowercase input; the mobile input enables uppercase keyboard capitalization for convenience while validating the same rule inline.
5. **Monetary serialization:** Monetary amounts are stored as formatted 2-decimal strings (`"15503.60"`) in SQLite and JSON responses to avoid binary floating-point precision errors.
6. **Historical immutability:** When a return is submitted, the server recalculates and stores the breakdown snapshot on the record so later edits to `tax_rules.json` do not alter previously submitted returns.

---

## What I Would Do With More Time

- Add user authentication so each taxpayer/accountant only views their own returns.
- Add offline draft caching on the mobile app with automatic sync when connectivity returns.
- Support exporting/sharing a submitted return summary as a PDF receipt.
- Add duplicate-submission checks (e.g., warning or preventing two Submitted returns for the same KRA PIN and month).
- Add a Dockerfile for one-command backend deployment and a release APK build.

---

## How I Worked

- **Libraries used:** FastAPI, Uvicorn, Pydantic, Pytest, HTTPX, Python's standard `decimal` and `sqlite3` modules on the backend; Flutter Material widgets and the `http` package on mobile.
- **Approach:** Kept tax rules in `paye-return-helper/backend/tax_rules.json`, added decimal calculation tests for the reference examples and band boundaries, then built the SQLite API and Flutter three-step flow.
- **Tools and verification:** Used official FastAPI and Flutter documentation. AI assistance helped with initial scaffolding, edge-case test ideas, and clarity review. The backend test suite passes; Flutter test execution on this machine was blocked by Windows Application Control preventing `flutter_tester.exe` from running.
