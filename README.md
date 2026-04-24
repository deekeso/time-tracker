# Time Tracker — Workbench Demo

A small timesheet app: log time spent by predefined **People** on predefined
**Tasks**, persisted in a local **Postgres** database.

## Stack

| Concern          | Choice                                       |
| ---------------- | -------------------------------------------- |
| Language         | Dart 3.11 / Flutter 3.41 (Material 3)        |
| Database         | **PostgreSQL** via `package:postgres` (pure Dart) |
| State management | **flutter_bloc** + **provider**              |
| Targets          | Android, iOS, macOS / desktop                |

> Web is not supported by design — `package:postgres` needs raw TCP sockets,
> which browsers don't allow. The app shows an explanatory screen on web.

## Architecture

```
lib/
├── data/
│   ├── models.dart         # plain Dart Person / Task / TimeEntry
│   ├── db_config.dart      # connection settings + platform host helper
│   └── repository.dart     # TimesheetRepository (Postgres)
├── blocs/
│   └── entries_bloc.dart   # reactive list + filter events
├── ui/
│   ├── pages/              # entries, people, tasks, entry form
│   └── widgets/            # entry tile
└── main.dart               # MultiProvider + BlocProvider wiring
```

- The repository is the **only** place that knows about Postgres. Models are
  driver-agnostic, so swapping to a REST API or SQLite later only touches one
  file.
- **`EntriesBloc`** subscribes to `repository.watchEntries(...)`, which
  re-emits after every write via a broadcast `StreamController`.
- The form is a single `StatefulWidget` with `Form` validation — the right
  tool for a one-screen flow.

## Database

Connection defaults match the brief:

| Setting    | Value             |
| ---------- | ----------------- |
| Host       | `localhost` (auto-rewritten to `10.0.2.2` on Android emulator) |
| Port       | `5432`            |
| Database   | `time_tracker_db` |
| Schema     | `time_tracker`    |
| Username   | `admin`           |
| Password   | `postgresql`      |

Override at build time with dart-defines:

```bash
flutter run --dart-define=PG_HOST=192.168.1.50 --dart-define=PG_PASS=secret
```

### One-time setup

```bash
# Creates the time_tracker schema + people / tasks / time_entries tables
# and seeds reference data. Idempotent. Use --reset to rebuild.
dart run tool/db_sync_postgres.dart
```

Verify in `psql`:

```bash
psql -h localhost -U admin -d time_tracker_db -c "\dt time_tracker.*"
```

## Running

### Android emulator

```bash
flutter run -d emulator-5554
```

The app reaches your host's Postgres at `10.0.2.2:5432` automatically. The
manifest declares `INTERNET` and a `network_security_config.xml` that permits
cleartext to `10.0.2.2` / `localhost` (development only).

### iOS simulator

```bash
open -a Simulator
flutter run
```

`Info.plist` enables `NSAllowsLocalNetworking` so the simulator can reach
`localhost:5432` without TLS.

### Build a release APK

```bash
./scripts/build_apk.sh
# → build-output/time_tracker.apk
```

## Functional coverage

- ✅ Read-only **People** & **Tasks** lists (pre-filled).
- ✅ **Time Entries** with full CRUD via a validated form.
- ✅ Field validation: required Person, required Task, end-time after
  start-time.
- ✅ Filtering of entries by **date** and/or **person** (server-side).
- ✅ All persistence in Postgres, queries flow through the repository.

## Assumptions & decisions

1. **Brief says “SQLite” *and* “use this Postgres connection”.** Those are
   contradictory. The candidate brief explicitly provided Postgres
   credentials and the user later asked to "connect it to this database", so
   the runtime data store is Postgres. The previous SQLite/Drift
   implementation has been removed; this also drops the native NDK
   dependency, making Android builds significantly faster.
2. **Time storage.** Start/end times are stored as `int` minutes since
   midnight (0–1440), with a separate `DATE` column. CHECK constraints in
   Postgres enforce a valid range and `end > start`.
3. **Reference data is read-only.** People & Tasks are seeded by
   `tool/db_sync_postgres.dart`; the UI does not expose mutation controls.
4. **Reactivity.** Postgres has no built-in "watch query" primitive (Drift's
   strong suit), so the repository owns a broadcast `StreamController` that
   ticks after each write. For higher-load production use this would be
   replaced with `LISTEN/NOTIFY` or logical replication.
5. **Platform host rewriting.** `DbConfig.defaultHost()` returns `10.0.2.2`
   on Android (the emulator's host loopback) and `localhost` everywhere else.
6. **State management split.**
   - `provider` injects long-lived dependencies (the `TimesheetRepository`).
   - `flutter_bloc` drives the only reactive list (entries) — the simplest
     place where a BLoC adds value.
   - Form state stays local in a `StatefulWidget` — no need for a BLoC.

## Tests

```bash
flutter test
```

A small unit test covers the time-formatting helper.
