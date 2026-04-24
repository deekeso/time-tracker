import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';

import 'blocs/entries_bloc.dart';
import 'data/database.dart';
import 'data/database_executor.dart';
import 'data/repository.dart';
import 'ui/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TimeTrackerApp());
}

class TimeTrackerApp extends StatelessWidget {
  const TimeTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Provider injects long-lived dependencies (DB + Repository).
    // BlocProvider exposes the entries BLoC to the widget tree.
    return MultiProvider(
      providers: [
        Provider<AppDatabase>(
          create: (_) => AppDatabase(appDbExecutor()),
          dispose: (_, db) => db.close(),
        ),
        ProxyProvider<AppDatabase, TimesheetRepository>(
          update: (_, db, _) => TimesheetRepository(db),
        ),
      ],
      child: MaterialApp(
        title: 'Time Tracker',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: Colors.indigo,
          useMaterial3: true,
        ),
        home: BlocProvider(
          create: (ctx) =>
              EntriesBloc(ctx.read<TimesheetRepository>())..add(const EntriesStarted()),
          child: const HomePage(),
        ),
      ),
    );
  }
}
