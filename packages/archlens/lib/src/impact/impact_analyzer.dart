import 'dart:collection';

import '../git/diff.dart';
import '../model/node.dart';
import '../model/node_kind.dart';
import '../parse/project_scanner.dart';
import '../parse/uri_resolver.dart';
import 'fallback_policy.dart';
import 'impact_result.dart';

/// Combines the dependency graph with a git change set.
class ImpactAnalyzer {
  const ImpactAnalyzer({
    required this.resolver,
    this.policy = const FallbackPolicy(),
    this.featuresRoot = 'lib/features',
  });

  final UriResolver resolver;
  final FallbackPolicy policy;

  /// Folder whose direct children are features (`lib/features/<name>/`).
  /// Other lib files are grouped by their top-level folder under lib/, or
  /// `(root)` for files directly in lib/.
  final String featuresRoot;

  static const _graphRoots = ['lib/', 'bin/', 'test/'];

  ImpactResult analyze(ScanResult scan, ChangeSet changeSet) {
    final graph = scan.graph;

    final seeds = {
      for (final c in changeSet.changes)
        if (c.path.endsWith('.dart') && _graphRoots.any(c.path.startsWith))
          resolver.idForRelativePath(c.path),
    };

    // A file the diff reports as deleted must never be selected, even if the
    // scanned tree still has it (diff and working tree can disagree).
    final deletedPaths = {
      for (final c in changeSet.changes)
        if (c.type == ChangeType.deleted) c.path,
    };

    final affected = graph.reverseReachable(seeds);
    final affectedNodes = <Node>[];
    final tests = <String>[];
    for (final id in affected) {
      final node = graph.node(id);
      if (node == null || deletedPaths.contains(node.path)) continue;
      switch (node.kind) {
        case NodeKind.testSuite:
          tests.add(node.path);
        case NodeKind.library || NodeKind.generated:
          affectedNodes.add(node);
        case NodeKind.testSupport || NodeKind.external:
          break;
      }
    }
    affectedNodes.sort((a, b) => a.id.compareTo(b.id));
    tests.sort();

    final totalTests = graph.nodes.values
        .where((n) => n.kind == NodeKind.testSuite)
        .length;

    final fallback =
        policy.checkChanges(changeSet) ??
        policy.checkParseErrors(seeds, scan.parseErrors) ??
        policy.checkThreshold(selected: tests.length, total: totalTests);

    return ImpactResult(
      mergeBase: changeSet.mergeBase,
      changes: changeSet.changes,
      changedNodes: seeds.toList()..sort(),
      affectedNodes: [for (final n in affectedNodes) n.id],
      affectedByFeature: _groupByFeature(affectedNodes),
      selectedTests: tests,
      totalTests: totalTests,
      fallback: fallback,
    );
  }

  Map<String, List<String>> _groupByFeature(List<Node> nodes) {
    final groups = SplayTreeMap<String, List<String>>();
    for (final node in nodes) {
      (groups[featureOf(node.path)] ??= []).add(node.id);
    }
    return groups;
  }

  /// Feature name for a project-relative posix path.
  String featureOf(String path) {
    final prefix = '$featuresRoot/';
    if (path.startsWith(prefix)) {
      final rest = path.substring(prefix.length);
      final slash = rest.indexOf('/');
      if (slash > 0) return rest.substring(0, slash);
    }
    final segments = path.split('/');
    if (segments.first == 'lib') {
      return segments.length > 2 ? segments[1] : '(root)';
    }
    return segments.first; // bin, ...
  }
}
