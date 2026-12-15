import 'dart:io';

import 'package:args/command_runner.dart';

import '../version.dart';
import 'exit_codes.dart';
import 'impact_command.dart';

/// Top-level `archlens` CLI. Output and environment are injectable so the
/// runner can be tested without touching the real process.
class ArchlensCommandRunner extends CommandRunner<int> {
  ArchlensCommandRunner({
    void Function(String line)? stdoutWriter,
    void Function(String line)? stderrWriter,
    Map<String, String>? environment,
  }) : _out = stdoutWriter ?? stdout.writeln,
       _err = stderrWriter ?? stderr.writeln,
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
    addCommand(
      ImpactCommand(
        out: _out,
        err: _err,
        environment: environment ?? Platform.environment,
      ),
    );
  }

  final void Function(String line) _out;
  final void Function(String line) _err;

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
      _err('${e.message}\n\n${e.usage}');
      return ExitCodes.usage;
    }
  }
}
