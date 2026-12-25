// Runs archlens from Dart code and prints the tests affected by the current
// branch.
//
// From the root of a Flutter or Dart project that is a git repository:
//
//   dart run example/example.dart [base] [project-root]
//
// `base` defaults to origin/main and `project-root` to the current folder.
// The command line equivalent is:
//
//   archlens impact --base origin/main --format paths
//
// For CI pipelines, see example/ci/github_actions.yml and
// example/ci/gitlab-ci.yml.
import 'dart:io';

import 'package:archlens/archlens.dart';

Future<void> main(List<String> args) async {
  final base = args.isNotEmpty ? args[0] : 'origin/main';
  final root = args.length > 1 ? args[1] : '.';

  final lines = <String>[];
  final runner = ArchlensCommandRunner(stdoutWriter: lines.add);

  final code = await runner.run([
    'impact',
    '--base',
    base,
    '--root',
    root,
    '--format',
    'paths',
  ]);

  if (code != ExitCodes.ok) {
    stderr.writeln('archlens exited with code $code');
    exitCode = code;
    return;
  }

  final output = lines.join('\n').trim();
  if (output.isEmpty) {
    print('No tests are affected by changes since $base.');
  } else if (output == 'ALL') {
    print('Run the full test suite (archlens fell back to ALL).');
  } else {
    final tests = output.split('\n');
    print('${tests.length} affected test file(s):');
    for (final test in tests) {
      print('  $test');
    }
  }
}
