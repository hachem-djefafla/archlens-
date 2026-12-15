import 'package:args/command_runner.dart';

import '../version.dart';

/// Process exit codes used by every archlens command.
abstract final class ExitCodes {
  static const ok = 0;
  static const usage = 2;
  static const git = 3;
}

/// Top-level `archlens` CLI. Output goes through [stdoutWriter] so the runner
/// can be tested without touching the real stdout.
class ArchlensCommandRunner extends CommandRunner<int> {
  ArchlensCommandRunner({void Function(String line)? stdoutWriter})
    : _out = stdoutWriter ?? print,
      super(
        'archlens',
        'Architectural graph, change-impact analysis and test selection '
            'for Flutter apps.',
      ) {
    argParser.addFlag(
      'version',
      negatable: false,
      help: 'Print the archlens version.',
    );
  }

  final void Function(String line) _out;

  @override
  void printUsage() => _out(usage);

  @override
  Future<int> run(Iterable<String> args) async {
    try {
      final results = parse(args);
      if (results.flag('version')) {
        _out('archlens $packageVersion');
        return ExitCodes.ok;
      }
      return await runCommand(results) ?? ExitCodes.ok;
    } on UsageException catch (e) {
      _out('${e.message}\n\n${e.usage}');
      return ExitCodes.usage;
    }
  }
}
