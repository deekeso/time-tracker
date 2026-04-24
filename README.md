# Time Tracker — Workbench Demo

A small offline timesheet app: log time spent by predefined **People** on
predefined **Tasks**. Built for the Sr. Flutter Developer technical exercise.

## Stack

| Concern         | Choice                                    |
| --------------- | ----------------------------------------- |
| Language        | Dart 3.11 / Flutter 3.41 (Material 3)     |
| Local storage   | **SQLite** via [`drift`] + `drift_flutter`|
| State management| **flutter\_bloc** + **provider**          |
| Targets         | Android, iOS, Web                         |

[`drift`]: https://drift.simonbinder.eu

## Architecture (clean separation of concerns)

```
lib/
├── data/        # SQLite tables, generated code, repository
├── blocs/       # EntriesBloc — reactive list + filters
├── ui/
│   ├── pages/   # entries, people, tasks, entry form
│   └── widgets/ # entry tile
└── main.dart    # MultiProvider + BlocProvider wiring
```

- **`AppDatabase`** owns the schema (`People`, `Tasks`, `TimeEntries`) and seeds
  reference data on first launch.
- **`TimesheetRepository`** wraps the DB so widgets/BLoCs never see SQL.
- **`EntriesBloc`** subscribes to a Drift `Stream` and reacts to filter events
  (`date`, `personId`).
- The form is a `StatefulWidget` with `Form` validation — the right tool for
  a single-screen flow without overengineering.

## Running

### Android emulator (or physical device)

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # one-time codegen
flutter run                                                # auto-detects device
```

### iOS simulator

```bash
open -a Simulator
flutter run
```

### Web (Chrome)

```bash
./scripts/run_web.sh
```

The script downloads `sqlite3.wasm` and `drift_worker.js` (required by Drift on
the web), then launches the app in Chrome. Persistence uses IndexedDB.

### Build a release APK

```bash
./scripts/build_apk.sh
# → build-output/time_tracker.apk
```

### DB sync / re-seed script

```bash
dart run tool/db_sync.dart           # idempotent seed (native SQLite file)
dart run tool/db_sync.dart --reset   # wipe & re-create the local DB
```

On the web the database lives in the browser's IndexedDB, so re-seeding only
needs to happen once per browser profile (the app does this automatically on
first open).

## Functional coverage

- ✅ Read-only **People** & **Tasks** lists (pre-filled).
- ✅ **Time Entries** with full CRUD via a validated form.
- ✅ Field validation: required Person, required Task, end-time after
  start-time.
- ✅ Filtering of entries by **date** and/or **person**.
- ✅ All data persisted locally — works fully offline.

## Assumptions & decisions

1. **Storage format.** Start/end times are stored as `int` minutes since
   midnight (0–1440), with the calendar `date` stored separately. This avoids
   timezone ambiguity and keeps the schema trivial.
2. **Reference data is read-only.** People & Tasks are seeded by the
   migration; the UI does not expose mutation controls (per spec).
3. **`host: admin / password: postgresql`.** SQLite is a file-based database
   and does not use credentials, so these were not applicable. They are
   recorded here for transparency. If a Postgres backend is required later,
   the `TimesheetRepository` is the only layer that would change.
4. **State management.** `flutter_bloc` drives the only reactive list
   (entries) — the simplest place where BLoC adds value. `provider` injects
   long-lived dependencies (DB + repository). Form state stays local.
5. **Codegen.** Drift generates `database.g.dart`. Re-run
   `dart run build_runner build --delete-conflicting-outputs` after schema
   changes.

## Tests

```bash
flutter test
```

A small unit test covers the time-formatting helper used in the entries list.
