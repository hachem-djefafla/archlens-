import 'dart:io';

import 'package:args/command_runner.dart';

import '../cache/graph_cache.dart';
import '../errors.dart';
import '../git/diff.dart' show GitException;
import '../git/git_client.dart';
import '../impact/fallback_policy.dart';
import '../impact/impact_analyzer.dart';
import '../impact/impact_result.dart';
import '../parse/project_scanner.dart';
import '../parse/uri_resolver.dart';
import '../report/json_reporter.dart';
import '../report/markdown_reporter.dart';
import '../report/paths_reporter.dart';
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
        allowed: ['paths', 'md', 'json'],
        defaultsTo: 'paths',
        allowedHelp: {
          'paths':
              'Test files to run, one per line, or ALL for the full suite.',
          'md': 'Markdown summary for a pull request comment.',
          'json': 'Full machine-readable report.',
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
      )
      ..addFlag(
        'cache',
        defaultsTo: true,
        help:
            'Reuse parse results from .archlens/graph.json for unchanged '
            'files, and update it afterwards.',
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
      final scan = _scan(resolver, useCache: args.flag('cache'));
      final result = ImpactAnalyzer(
        resolver: resolver,
        policy: FallbackPolicy(allThreshold: threshold),
      ).analyze(scan, changes);

      _summarize(result);
      final base = args.option('base')!;
      _write(args.option('output'), switch (args.option('format')) {
        'md' => renderMarkdown(result, scan.graph, base: base),
        'json' => renderJson(result, scan.graph, base: base),
        _ => renderPaths(result),
      });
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

  ScanResult _scan(UriResolver resolver, {required bool useCache}) {
    final cache = useCache ? GraphCache.forProject(resolver) : null;
    final loaded = cache?.load();
    if (loaded?.warning case final w?) err('archlens: warning: $w');

    final scan = ProjectScanner(resolver)
        .scan(previous: loaded?.facts ?? const {});
    err(
      'archlens: parsed ${scan.parsedFiles} of ${scan.facts.length} files'
      '${useCache ? ' (rest from cache)' : ''}',
    );

    if (cache?.save(scan.facts) case final w?) err('archlens: warning: $w');
    return scan;
  }

  static String _count(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';

  void _summarize(ImpactResult r) {
    err(
      'archlens: ${_count(r.changes.length, 'changed file')} → '
      '${_count(r.affectedNodes.length, 'affected lib file')} → '
      '${r.selectedTests.length} of ${r.totalTests} tests selected',
    );
    final fallback = r.fallback;
    if (fallback != null) {
      err('archlens: running ALL tests. ${fallback.message}');
    }
  }

  /// Writes [content] (no trailing newline) to [outputPath] or stdout.
  /// Empty content prints nothing and writes an empty file.
  void _write(String? outputPath, String content) {
    if (outputPath == null) {
      if (content.isNotEmpty) content.split('\n').forEach(out);
      return;
    }
    File(outputPath)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(content.isEmpty ? '' : '$content\n');
  }
}
