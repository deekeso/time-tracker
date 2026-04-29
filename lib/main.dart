import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';

import 'blocs/entries_bloc.dart';
import 'blocs/sync_cubit.dart';
import 'data/local/database.dart';
import 'data/repository.dart';
import 'ui/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    runApp(MaterialApp(
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'This demo targets Android / iOS / desktop (Drift SQLite + '
              'optional Postgres sync). Web is not enabled here.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    ));
    return;
  }

  runApp(
    MultiProvider(
      providers: [
        Provider<AppDatabase>(
          create: (_) => AppDatabase.open(),
          dispose: (_, d) => d.close(),
        ),
        ProxyProvider<AppDatabase, TimesheetRepository>(
          update: (_, db, _) => TimesheetRepository(db),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (ctx) =>
                EntriesBloc(ctx.read<TimesheetRepository>())..add(const EntriesStarted()),
          ),
          BlocProvider(
            create: (ctx) => SyncCubit(ctx.read<TimesheetRepository>()),
          ),
        ],
        child: MaterialApp(
          title: 'Time Tracker',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
          home: const HomePage(),
        ),
      ),
    ),
  );
}
