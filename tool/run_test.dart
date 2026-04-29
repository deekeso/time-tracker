import 'dart:io';

Future<void> run(String cmd, List<String> args) async {
  final process = await Process.start(cmd, args);

  stdout.addStream(process.stdout);
  stderr.addStream(process.stderr);

  await process.exitCode;
}

Future<void> main() async {
  await run('flutter', ['clean']);
  await run('flutter', ['pub', 'get']);
  await run('flutter', ['doctor']);
  await run('flutter', ['run']);
}
