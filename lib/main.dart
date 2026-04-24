import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';

import 'blocs/entries_bloc.dart';
import 'data/db_config.dart';
import 'data/repository.dart';
import 'ui/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TimeTrackerApp());
}

/// Opens the Postgres connection once on startup, then mounts a single
/// [MaterialApp] with the repository and BLoC providers ABOVE it so every
/// pushed route can access them.
class TimeTrackerApp extends StatefulWidget {
  const TimeTrackerApp({super.key});

  @override
  State<TimeTrackerApp> createState() => _TimeTrackerAppState();
}

class _TimeTrackerAppState extends State<TimeTrackerApp> {
  late final Future<TimesheetRepository> _repoFuture =
      TimesheetRepository.connect(DbConfig.fromEnvironment());

  @override
  void dispose() {
    _repoFuture.then((r) => r.close()).ignore();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true);

    if (kIsWeb) return _shell(theme, const _WebUnsupportedScreen());

    return FutureBuilder<TimesheetRepository>(
      future: _repoFuture,
      builder: (_, snap) {
        if (snap.hasError) {
          return _shell(theme, _ConnectionErrorScreen(error: snap.error!));
        }
        if (!snap.hasData) {
          return _shell(
            theme,
            const Scaffold(body: Center(child: CircularProgressIndicator())),
          );
        }
        final repo = snap.data!;
        return MultiProvider(
          providers: [Provider<TimesheetRepository>.value(value: repo)],
          child: BlocProvider(
            create: (_) => EntriesBloc(repo)..add(const EntriesStarted()),
            child: _shell(theme, const HomePage()),
          ),
        );
      },
    );
  }

  Widget _shell(ThemeData theme, Widget home) => MaterialApp(
        title: 'Time Tracker',
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: home,
      );
}

class _ConnectionErrorScreen extends StatelessWidget {
  const _ConnectionErrorScreen({required this.error});
  final Object error;

  @override
  Widget build(BuildContext context) {
    final cfg = DbConfig.fromEnvironment();
    return Scaffold(
      appBar: AppBar(title: const Text('Database connection failed')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            Text(
              'Could not connect to ${cfg.host}:${cfg.port}/${cfg.database}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            SelectableText('$error',
                style: const TextStyle(fontFamily: 'monospace')),
            const SizedBox(height: 16),
            const Text(
              'Tips:\n'
              '• Make sure Postgres is running locally.\n'
              '• Android emulator must reach the host at 10.0.2.2.\n'
              '• Run: dart run tool/db_sync_postgres.dart',
            ),
          ],
        ),
      ),
    );
  }
}

class _WebUnsupportedScreen extends StatelessWidget {
  const _WebUnsupportedScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Web target requires an HTTP API in front of Postgres '
            '(browsers cannot open raw TCP). Run on Android, iOS or desktop.',
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
