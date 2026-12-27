import 'package:path/path.dart' as p;

import '../git/diff.dart';

/// Why archlens decided to run the whole test suite.
enum FallbackCode {
  /// A build or test configuration file changed (pubspec, analysis options…).
  configChanged,

  /// A non-Dart file that tests may read changed (assets, ARB, goldens…).
  nonDartChanged,

  /// Something outside the project folder changed (e.g. a monorepo package).
  outsideProject,

  /// A changed Dart file could not be parsed, so its edges may be wrong.
  parseError,

  /// The selection is so large that running everything is simpler.
  threshold,
}

class FallbackReason {
  const FallbackReason(this.code, this.message);

  final FallbackCode code;

  /// Human-readable explanation, shown in reports.
  final String message;

  @override
  String toString() => '${code.name}: $message';
}

/// Decides when the graph cannot be trusted and all tests must run.
/// The rule of thumb: over-select rather than under-select.
class FallbackPolicy {
  const FallbackPolicy({
    this.allThreshold = 0.6,
    this.nonDartTriggersAll = true,
    this.outsideProjectTriggersAll = true,
  });

  /// Run everything when more than this share of tests is selected.
  final double allThreshold;

  /// Non-Dart files under lib/, assets/ or test/, and `.arb` files anywhere,
  /// trigger a full run.
  final bool nonDartTriggersAll;

  /// Changes outside the project folder trigger a full run.
  final bool outsideProjectTriggersAll;

  static const configFiles = {
    'pubspec.yaml',
    'pubspec.lock',
    'analysis_options.yaml',
    'build.yaml',
    'l10n.yaml',
    'dart_test.yaml',
  };

  static const _nonDartRoots = ['lib/', 'assets/', 'test/'];

  FallbackReason? checkChanges(ChangeSet changeSet) {
    final paths = [for (final c in changeSet.changes) c.path];

    final config = paths.where(_isConfig).toList();
    if (config.isNotEmpty) {
      return FallbackReason(
        FallbackCode.configChanged,
        'Build/test configuration changed: ${_list(config)}',
      );
    }

    if (nonDartTriggersAll) {
      final nonDart = paths.where(_isRelevantNonDart).toList();
      if (nonDart.isNotEmpty) {
        return FallbackReason(
          FallbackCode.nonDartChanged,
          'Non-Dart files that tests may depend on changed: ${_list(nonDart)}',
        );
      }
    }

    if (outsideProjectTriggersAll && changeSet.outsideProject.isNotEmpty) {
      return FallbackReason(
        FallbackCode.outsideProject,
        'Files outside the project changed: '
        '${_list(changeSet.outsideProject)}',
      );
    }
    return null;
  }

  /// [changedIds]: node ids of changed files. [parseErrors]: id → message.
  FallbackReason? checkParseErrors(
    Set<String> changedIds,
    Map<String, String> parseErrors,
  ) {
    final broken = changedIds.where(parseErrors.containsKey).toList()..sort();
    if (broken.isEmpty) return null;
    return FallbackReason(
      FallbackCode.parseError,
      'Changed files have syntax errors, so their imports may be incomplete: '
      '${_list(broken)}',
    );
  }

  FallbackReason? checkThreshold({required int selected, required int total}) {
    if (total == 0 || selected / total <= allThreshold) return null;
    final pct = (selected * 100 / total).round();
    return FallbackReason(
      FallbackCode.threshold,
      '$selected of $total tests ($pct%) selected, above the '
      '${(allThreshold * 100).round()}% threshold',
    );
  }

  static bool _isConfig(String path) =>
      configFiles.contains(path) ||
      (path.startsWith('test/') &&
          p.posix.basename(path) == 'flutter_test_config.dart');

  /// ARB files count wherever they live: `l10n.yaml` can point `arb-dir`
  /// anywhere in the project, and generated localizations read them.
  static bool _isRelevantNonDart(String path) =>
      path.endsWith('.arb') ||
      (!path.endsWith('.dart') && _nonDartRoots.any(path.startsWith));

  static String _list(List<String> items, {int max = 5}) {
    final shown = items.take(max).join(', ');
    return items.length > max ? '$shown and ${items.length - max} more' : shown;
  }
}
