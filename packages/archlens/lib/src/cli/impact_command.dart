import 'dart:io';

import 'package:args/command_runner.dart';

import '../errors.dart';
import '../git/diff.dart' show GitException;
import '../git/git_client.dart';
import '../impact/fallback_policy.dart';
import '../impact/impact_analyzer.dart';
import '../impact/impact_result.dart';
import '../parse/project_scanner.dart';
import '../parse/uri_resolver.dart';
import 'exit_codes.dart';

/// `archlens impact`: which tests does this branch affect?
class ImpactCommand extends Command<int> {
  ImpactCommand({
    required this.out,
    required this.err,
    required this.environment,
  }) {
    argParser
      ..addOption(
        'base',
        defaultsTo: 'origin/main',
        help: 'Branch or commit to compare against (merge base with HEAD).',
      )
      ..addOption(
        'format',
        allowed: ['paths'],
        defaultsTo: 'paths',
        allowedHelp: {
          'paths':
              'Test files to run, one per line, or ALL for the full suite.',
        },
      )
      ..addOption(
        'output',
        abbr: 'o',
        help: 'Write the result to this file instead of stdout.',
      )
      ..addFlag(
        'include-uncommitted',
        help:
            'Include staged, unstaged and untracked changes. '
            'Defaults to on locally and off when the CI variable is set.',
      )
      ..addOption(
        'all-threshold',
        defaultsTo: '0.6',
        help: 'Run all tests when more than this share (0–1) is selected.',
      )
      ..addOption(
        'root',
        defaultsTo: '.',
        help: 'Project folder (the one containing pubspec.yaml).',
      );
  }

  final void Function(String) out;
  final void Function(String) err;
  final Map<String, String> environment;

  @override
  String get name => 'impact';

  @override
  String get description =>
      'List the tests affected by the changes on this branch.';

  @override
  Future<int> run() async {
    final args = argResults!;
    final threshold = double.tryParse(args.option('all-threshold')!);
    if (threshold == null || threshold < 0 || threshold > 1) {
      usageException('--all-threshold must be a number between 0 and 1.');
    }
    final includeUncommitted = args.wasParsed('include-uncommitted')
        ? args.flag('include-uncommitted')
        : !_isCi;

    try {
      final resolver = UriResolver.forProject(args.option('root')!);
      final changes = await GitClient(workingDirectory: resolver.projectRoot)
          .changedFiles(
            base: args.option('base')!,
            includeUncommitted: includeUncommitted,
          );
      final scan = ProjectScanner(resolver).scan();
      final result = ImpactAnalyzer(
        resolver: resolver,
        policy: FallbackPolicy(allThreshold: threshold),
      ).analyze(scan, changes);

      _summarize(result);
      _write(args.option('output'), [
        if (result.runAll) 'ALL' else ...result.selectedTests,
      ]);
      return ExitCodes.ok;
    } on ProjectConfigException catch (e) {
      err('archlens: ${e.message}');
      return ExitCodes.usage;
    } on GitException catch (e) {
      err('archlens: ${e.message}');
      return ExitCodes.git;
    }
  }

  bool get _isCi {
    final ci = environment['CI'];
    return ci != null && ci.isNotEmpty && ci.toLowerCase() != 'false';
  }

  void _summarize(ImpactResult r) {
    err(
      'archlens: ${r.changes.length} changed files → '
      '${r.affectedNodes.length} affected lib files → '
      '${r.selectedTests.length} of ${r.totalTests} tests selected',
    );
    final fallback = r.fallback;
    if (fallback != null) {
      err('archlens: running ALL tests. ${fallback.message}');
    }
  }

  void _write(String? outputPath, List<String> lines) {
    if (outputPath == null) {
      lines.forEach(out);
      return;
    }
    File(outputPath)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(lines.isEmpty ? '' : '${lines.join('\n')}\n');
  }
}
