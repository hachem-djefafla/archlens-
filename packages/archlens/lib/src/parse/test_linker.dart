import 'dart:collection';

import '../model/edge.dart';
import '../model/graph.dart';
import '../model/node.dart';
import '../model/node_kind.dart';

/// Returns [graph] plus a [EdgeKind.testCovers] edge from every test suite to
/// each project file it directly exercises.
///
/// A test covers the non-test files it imports, either itself or through a
/// chain of test-side files (helpers, fakes, generated mocks), plus whatever
/// those files re-export (barrels) or include as parts. Imports *between*
/// lib files are not followed: a widget test that pumps the whole app covers
/// `App`, not every screen beneath it. Change impact does not depend on these
/// edges (it follows imports); they exist to answer "which tests cover X?".
///
/// Idempotent: existing coverage edges are kept and not duplicated.
Graph linkTests(Graph graph) {
  final covers = <Edge>[];
  for (final suite in graph.nodes.values) {
    if (suite.kind != NodeKind.testSuite) continue;
    for (final target in _coveredBy(graph, suite.id)) {
      covers.add(Edge(from: suite.id, to: target, kind: EdgeKind.testCovers));
    }
  }
  return Graph(nodes: graph.nodes.values, edges: [...graph.edges, ...covers]);
}

const _fromTestSide = {EdgeKind.import, EdgeKind.export, EdgeKind.part};
const _fromLibSide = {EdgeKind.export, EdgeKind.part};

Set<String> _coveredBy(Graph graph, String suiteId) {
  final covered = <String>{};
  final visited = <String>{suiteId};
  final queue = Queue<String>.of([suiteId]);

  while (queue.isNotEmpty) {
    final current = queue.removeFirst();
    final kinds = _isTestSide(graph.node(current)!)
        ? _fromTestSide
        : _fromLibSide;
    for (final target in graph.dependenciesOf(current, kinds: kinds)) {
      final node = graph.node(target);
      // Skip deleted/unresolved targets and other packages.
      if (node == null || node.kind == NodeKind.external) continue;
      if (!_isTestSide(node)) covered.add(target);
      if (visited.add(target)) queue.add(target);
    }
  }
  return covered;
}

bool _isTestSide(Node node) => node.path.startsWith('test/');
