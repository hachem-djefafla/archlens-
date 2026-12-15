import '../git/diff.dart';
import 'fallback_policy.dart';

/// What a change set affects and which tests to run.
class ImpactResult {
  const ImpactResult({
    required this.mergeBase,
    required this.changes,
    required this.changedNodes,
    required this.affectedNodes,
    required this.affectedByFeature,
    required this.selectedTests,
    required this.totalTests,
    this.fallback,
  });

  /// Commit the change set was computed from.
  final String mergeBase;

  /// Every changed file in the project, Dart or not.
  final List<FileChange> changes;

  /// Node ids of changed Dart files under lib/, bin/ and test/, sorted.
  final List<String> changedNodes;

  /// Non-test project files affected by the change (changed ones included),
  /// sorted.
  final List<String> affectedNodes;

  /// [affectedNodes] grouped by feature (see [ImpactAnalyzer.featuresRoot]).
  final Map<String, List<String>> affectedByFeature;

  /// Test files to run, as project-relative posix paths, sorted. Filled in
  /// even when [runAll] is true, for reporting.
  final List<String> selectedTests;

  /// Number of test suites in the project.
  final int totalTests;

  /// Set when the whole suite must run instead of [selectedTests].
  final FallbackReason? fallback;

  bool get runAll => fallback != null;
}
