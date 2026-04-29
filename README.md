# Time Tracker — Workbench Demo

Offline-first timesheet: **SQLite (Drift)** on device, with a **manual “Sync
to Postgres”** action that pushes dirty rows to your central database when
the network is available.

## Stack

| Concern          | Choice                                      |
| ---------------- | ------------------------------------------- |
| Local DB         | **SQLite** via **Drift** + `drift_flutter`  |
| Remote DB        | **PostgreSQL** via `package:postgres` (on demand only) |
| State management | **flutter_bloc** + **provider**             |
| Targets          | Android, iOS, desktop (web disabled here)   |

## Architecture (short)

```
lib/data/local/database.dart   # Drift schema + seed (People, Tasks, TimeEntries)
lib/data/repository.dart       # All UI reads/writes go here (local only)
lib/data/remote_sync.dart      # Push pending rows → Postgres (no UI import)
lib/blocs/entries_bloc.dart    # Reactive list + filters (Drift watch stream)
lib/blocs/sync_cubit.dart      # Busy / error / last count for sync button
```

- **Offline:** every create / edit / delete touches SQLite only. Rows carry
  `pending_sync` and `remote_id` (server PK after first successful push).
- **Sync:** the cloud icon opens a **short-lived** TCP connection to Postgres,
  `INSERT … RETURNING id` for new rows, `UPDATE` for edits that already have a
  `remote_id`, then clears `pending_sync` locally.
- **Provider** wires `AppDatabase` → `TimesheetRepository`. **Bloc/Cubit**
  owns list filters (`EntriesBloc`) and sync UI state (`SyncCubit`).

## One-time Postgres setup

Same schema + seed as before (needed so `person_id` / `task_id` FKs resolve):

```bash
dart run tool/db_sync_postgres.dart
```

Defaults: `localhost:5432`, DB `time_tracker_db`, schema `time_tracker`,
user `admin`, password `postgresql`. Override with `PGHOST`, `PGDATABASE`, etc.

## Running

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # after schema edits
flutter run
```

**Android emulator → host Postgres:** the app uses `10.0.2.2` automatically
(`DbConfig.defaultHost`). Cleartext + `INTERNET` are enabled for dev only.

**Override host** (e.g. physical device on Wi‑Fi):

```bash
flutter run --dart-define=PG_HOST=192.168.1.10
```

## UX

- **Entries tab:** cloud-upload icon = **Sync to Postgres** (shows a spinner
  while running, snackbar with result).
- Unsynced rows show an orange **cloud-off** icon in the list.

## Assumptions

1. **ID alignment.** Local `people` / `tasks` IDs (1…4) must match Postgres
   after `db_sync_postgres.dart`. If your server has different IDs, add a
   mapping layer in `RemoteSync` (only place that touches both stores).
2. **Deletes.** Removing a row locally does **not** delete it on the server
   (keeps the demo small; extend with tombstones if you need two-way sync).
3. **Web.** Drift + raw Postgres TCP are not wired for web; the app shows a
   short message. Production web would use HTTPS to a backend API.

## Tests / APK

```bash
flutter test
./scripts/build_apk.sh
```
