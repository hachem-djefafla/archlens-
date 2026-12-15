import 'dart:collection';

import 'edge.dart';
import 'node.dart';
import 'node_kind.dart';

/// Immutable dependency graph with forward and reverse adjacency indexes.
class Graph {
  /// Bump whenever the JSON shape changes; old caches are then discarded.
  static const schemaVersion = 1;

  /// Edge kinds that carry change impact: if `to` changes, `from` is affected.
  static const structuralKinds = {
    EdgeKind.import,
    EdgeKind.export,
    EdgeKind.part,
  };

  factory Graph({
    required Iterable<Node> nodes,
    required Iterable<Edge> edges,
  }) {
    final nodeMap = SplayTreeMap<String, Node>();
    for (final n in nodes) {
      if (nodeMap.containsKey(n.id)) {
        throw ArgumentError.value(n.id, 'nodes', 'Duplicate node id');
      }
      nodeMap[n.id] = n;
    }
    final edgeList = edges.toSet().toList()..sort();
    final forward = <String, List<Edge>>{};
    final reverse = <String, List<Edge>>{};
    for (final e in edgeList) {
      (forward[e.from] ??= []).add(e);
      (reverse[e.to] ??= []).add(e);
    }
    return Graph._(
      UnmodifiableMapView(nodeMap),
      List.unmodifiable(edgeList),
      forward,
      reverse,
    );
  }

  Graph._(this.nodes, this.edges, this._forward, this._reverse);

  /// All nodes, keyed and sorted by id.
  final Map<String, Node> nodes;

  /// All edges, de-duplicated and sorted.
  final List<Edge> edges;

  final Map<String, List<Edge>> _forward;
  final Map<String, List<Edge>> _reverse;

  Node? node(String id) => nodes[id];

  /// Ids that [id] directly depends on.
  Set<String> dependenciesOf(String id, {Set<EdgeKind>? kinds}) => {
    for (final e in _forward[id] ?? const <Edge>[])
      if (kinds == null || kinds.contains(e.kind)) e.to,
  };

  /// Ids that directly depend on [id].
  Set<String> dependentsOf(String id, {Set<EdgeKind>? kinds}) => {
    for (final e in _reverse[id] ?? const <Edge>[])
      if (kinds == null || kinds.contains(e.kind)) e.from,
  };

  /// The [seeds] plus every id that transitively depends on one of them,
  /// following only edges of [kinds]. Seeds need not exist as nodes (deleted
  /// files are found through dangling edges). Safe on cycles.
  Set<String> reverseReachable(
    Set<String> seeds, {
    Set<EdgeKind> kinds = structuralKinds,
  }) {
    final visited = <String>{...seeds};
    final queue = Queue<String>.of(seeds);
    while (queue.isNotEmpty) {
      for (final dependent in dependentsOf(queue.removeFirst(), kinds: kinds)) {
        if (visited.add(dependent)) queue.add(dependent);
      }
    }
    return visited;
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'nodes': [for (final n in nodes.values) n.toJson()],
    'edges': [for (final e in edges) e.toJson()],
  };

  factory Graph.fromJson(Map<String, Object?> json) {
    final version = json['schemaVersion'];
    if (version != schemaVersion) {
      throw FormatException(
        'Unsupported graph schemaVersion $version (expected $schemaVersion)',
      );
    }
    try {
      return Graph(
        nodes: (json['nodes']! as List).map(
          (n) => Node.fromJson((n as Map).cast<String, Object?>()),
        ),
        edges: (json['edges']! as List).map(
          (e) => Edge.fromJson((e as Map).cast<String, Object?>()),
        ),
      );
    } on FormatException {
      rethrow;
    } on Object catch (e) {
      // TypeError / null-check failures from a malformed document.
      throw FormatException('Malformed graph JSON: $e');
    }
  }
}
