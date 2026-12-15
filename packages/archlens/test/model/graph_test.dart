import 'dart:convert';

import 'package:archlens/archlens.dart';
import 'package:test/test.dart';

Node lib(String id, {Set<String> tags = const {}}) => Node(
  id: id,
  path: id,
  kind: NodeKind.library,
  tags: tags,
  contentHash: 'h-$id',
);

Node testSuite(String id) =>
    Node(id: id, path: id, kind: NodeKind.testSuite, contentHash: 'h-$id');

Edge imp(String from, String to, {bool conditional = false}) =>
    Edge(from: from, to: to, kind: EdgeKind.import, conditional: conditional);

void main() {
  group('Graph adjacency', () {
    final graph = Graph(
      nodes: [lib('a'), lib('b'), lib('c')],
      edges: [imp('a', 'b'), imp('b', 'c'), imp('a', 'c')],
    );

    test('dependenciesOf returns direct outgoing targets', () {
      expect(graph.dependenciesOf('a'), {'b', 'c'});
      expect(graph.dependenciesOf('c'), isEmpty);
    });

    test('dependentsOf returns direct incoming sources', () {
      expect(graph.dependentsOf('c'), {'a', 'b'});
      expect(graph.dependentsOf('a'), isEmpty);
    });

    test('unknown ids have no neighbours', () {
      expect(graph.dependenciesOf('zzz'), isEmpty);
      expect(graph.dependentsOf('zzz'), isEmpty);
    });

    test('kinds filter restricts which edges are followed', () {
      final g = Graph(
        nodes: [lib('a'), lib('b'), testSuite('t')],
        edges: [
          imp('a', 'b'),
          const Edge(from: 't', to: 'b', kind: EdgeKind.testCovers),
        ],
      );

      expect(g.dependentsOf('b'), {'a', 't'});
      expect(g.dependentsOf('b', kinds: {EdgeKind.import}), {'a'});
    });

    test('duplicate edges are collapsed', () {
      final g = Graph(
        nodes: [lib('a'), lib('b')],
        edges: [imp('a', 'b'), imp('a', 'b')],
      );

      expect(g.edges, hasLength(1));
    });

    test('duplicate node ids are rejected', () {
      expect(
        () => Graph(nodes: [lib('a'), lib('a')], edges: []),
        throwsArgumentError,
      );
    });
  });

  group('reverseReachable', () {
    test('collects seeds plus all transitive dependents', () {
      // ui -> cubit -> repo -> model ; other -> util
      final g = Graph(
        nodes: ['ui', 'cubit', 'repo', 'model', 'other', 'util'].map(lib),
        edges: [
          imp('ui', 'cubit'),
          imp('cubit', 'repo'),
          imp('repo', 'model'),
          imp('other', 'util'),
        ],
      );

      expect(g.reverseReachable({'model'}), {'model', 'repo', 'cubit', 'ui'});
      expect(g.reverseReachable({'cubit'}), {'cubit', 'ui'});
      expect(g.reverseReachable({'util'}), {'util', 'other'});
    });

    test('terminates on import cycles', () {
      final g = Graph(
        nodes: ['a', 'b', 'c', 'x'].map(lib),
        edges: [imp('a', 'b'), imp('b', 'c'), imp('c', 'a'), imp('x', 'a')],
      );

      expect(g.reverseReachable({'b'}), {'a', 'b', 'c', 'x'});
    });

    test('follows export and part edges by default', () {
      final g = Graph(
        nodes: ['barrel', 'impl', 'user', 'lib', 'part'].map(lib),
        edges: [
          const Edge(from: 'barrel', to: 'impl', kind: EdgeKind.export),
          imp('user', 'barrel'),
          const Edge(from: 'lib', to: 'part', kind: EdgeKind.part),
          const Edge(from: 'part', to: 'lib', kind: EdgeKind.part),
        ],
      );

      expect(g.reverseReachable({'impl'}), {'impl', 'barrel', 'user'});
      expect(g.reverseReachable({'part'}), {'part', 'lib'});
    });

    test('dangling edges still lead to dependents of a deleted file', () {
      // 'gone.dart' was deleted: no node exists, but the import edge remains.
      final g = Graph(
        nodes: [lib('user'), testSuite('user_test')],
        edges: [imp('user', 'gone'), imp('user_test', 'user')],
      );

      expect(g.node('gone'), isNull);
      expect(g.reverseReachable({'gone'}), {'gone', 'user', 'user_test'});
    });

    test('follows conditional import edges', () {
      final g = Graph(
        nodes: [lib('a'), lib('io_impl')],
        edges: [imp('a', 'io_impl', conditional: true)],
      );

      expect(g.reverseReachable({'io_impl'}), {'io_impl', 'a'});
    });

    test('empty seeds give an empty result', () {
      final g = Graph(nodes: [lib('a')], edges: []);

      expect(g.reverseReachable({}), isEmpty);
    });
  });

  group('JSON', () {
    final graph = Graph(
      nodes: [
        lib('package:app/b.dart', tags: {'widget'}),
        lib('package:app/a.dart'),
        const Node(
          id: 'package:flutter/material.dart',
          path: 'package:flutter/material.dart',
          kind: NodeKind.external,
        ),
      ],
      edges: [
        imp('package:app/b.dart', 'package:app/a.dart'),
        const Edge(
          from: 'package:app/a.dart',
          to: 'package:flutter/material.dart',
          kind: EdgeKind.import,
          weight: 2.5,
          conditional: true,
        ),
      ],
    );

    test('round-trips through toJson/fromJson', () {
      final decoded = Graph.fromJson(
        jsonDecode(jsonEncode(graph.toJson())) as Map<String, Object?>,
      );

      expect(decoded.nodes, graph.nodes);
      expect(decoded.edges.toSet(), graph.edges.toSet());
      expect(decoded.dependentsOf('package:app/a.dart'), {
        'package:app/b.dart',
      });
    });

    test('output is deterministic (sorted nodes and edges)', () {
      final json = graph.toJson();
      final ids = (json['nodes']! as List)
          .map((n) => (n as Map)['id'])
          .toList();

      expect(json['schemaVersion'], Graph.schemaVersion);
      expect(ids, [...ids]..sort());
      expect(jsonEncode(Graph.fromJson(json).toJson()), jsonEncode(json));
    });

    test('edge order does not depend on input order', () {
      final plain = imp('a', 'b');
      final conditional = imp('a', 'b', conditional: true);
      String encode(List<Edge> edges) =>
          jsonEncode(Graph(nodes: [lib('a'), lib('b')], edges: edges).toJson());

      expect(encode([plain, conditional]), encode([conditional, plain]));
    });

    test('rejects an unknown schemaVersion', () {
      final json = graph.toJson()..['schemaVersion'] = 999;

      expect(() => Graph.fromJson(json), throwsFormatException);
    });

    test('rejects malformed input', () {
      expect(
        () => Graph.fromJson({
          'schemaVersion': Graph.schemaVersion,
          'nodes': 'x',
        }),
        throwsFormatException,
      );
    });
  });
}
