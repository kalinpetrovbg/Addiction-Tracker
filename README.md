# AddictionTracker

An offline-first tracker for habits and compulsive behaviours, built for mobile and web.

## First release

- Add a predefined or custom habit with the date of the last occurrence, estimated daily expense in EUR, and personal motivation.
- Browse addiction categories from the desktop sidebar or the mobile navigation drawer, and filter trackers by category.
- See a live counter, cumulative estimated savings, personal best, and milestone progress.
- Restart a counter while preserving completed streaks.
- View statistics and milestone achievements.
- Store data locally in SQLite on Android, iOS, and web (SQLite WebAssembly with IndexedDB persistence).

## Project layout

- `frontend/` — Flutter application targeting Android, iOS and web.
- `backend/` — FastAPI and SQLAlchemy backed by a separate SQLite database.

The current frontend operates independently on the device. Accounts, cloud synchronization, notifications and privacy lock are planned separately. The backend currently provides token-scoped habit endpoints for development.

## Run the web application

Install Flutter 3.50 or newer. From the repository root:

```powershell
cd frontend
flutter pub get
flutter run -d chrome
```

The checked-in SQLite web assets are generated from the pinned dependencies. When upgrading the SQLite web package, regenerate them with `dart run sqflite_common_ffi_web:setup`. On Windows systems where webdev cannot run, use:

```powershell
dart compile js -O2 --no-source-maps tool/sqflite_worker.dart -o web/sqflite_sw.js
Invoke-WebRequest -Uri 'https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-3.9.3/sqlite3.wasm' -OutFile 'web/sqlite3.wasm'
```

For a release build with an offline application shell, run `python tool/build_web.py`. The output is in `frontend/build/web/`.
Serve that directory over HTTP on localhost or HTTPS on a deployed web server.

For GitHub Pages, the Pages workflow passes the repository's URL path as `--base-href` and deploys the static web build automatically on pushes to `main`.

For Android, install the Android SDK, start an emulator or connect a device, then run `flutter run` from the frontend directory. iOS builds require macOS and Xcode.

Build an installable Android test APK with `flutter build apk --release` in the frontend directory. The Android workflow also uploads the APK as a CI artifact. The current Android project uses the debug signing configuration for test distribution.

## Run the backend

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r backend/requirements.txt
.\.venv\Scripts\python.exe -m uvicorn backend.main:app --reload
```

If Windows application control blocks SQLAlchemy's optional native extension, install its pure Python distribution:

```powershell
$env:DISABLE_SQLALCHEMY_CEXT = '1'
.\.venv\Scripts\python.exe -m pip install --no-binary sqlalchemy --force-reinstall 'sqlalchemy>=2.0,<2.1'
```

The development API documentation is available at http://127.0.0.1:8000/docs.
The default server database is `addiction_tracker.sqlite3`; set `ADDICTION_TRACKER_DATABASE_URL` to choose another SQLite file.

Habit endpoints require an `Authorization: Bearer <token>` header. Generate a random private access token with `python -c "import secrets; print(secrets.token_urlsafe(32))"`.
The server stores a hash of the token for record ownership. An authenticated cloud account and the client synchronization protocol remain future work.

## Checks

```powershell
cd frontend
flutter analyze
flutter test
```
