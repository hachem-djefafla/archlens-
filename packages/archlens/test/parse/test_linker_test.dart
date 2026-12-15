import 'package:archlens/archlens.dart';
import 'package:test/test.dart';

Node n(String id, NodeKind kind) =>
    Node(id: id, path: id, kind: kind, contentHash: 'h');
Node lib(String id) => n('package:app/$id', NodeKind.library);
Node suite(String id) => n('test/$id', NodeKind.testSuite);
Node helper(String id) => n('test/$id', NodeKind.testSupport);

Edge e(String from, String to, [EdgeKind kind = EdgeKind.import]) =>
    Edge(from: from, to: to, kind: kind);

const a = 'package:app/a.dart';
const b = 'package:app/b.dart';
const t = 'test/a_test.dart';

Set<String> covered(Graph g, String test) =>
    g.dependenciesOf(test, kinds: {EdgeKind.testCovers});

void main() {
  test('a test covers the lib files it imports directly', () {
    final g = linkTests(
      Graph(nodes: [lib('a.dart'), suite('a_test.dart')], edges: [e(t, a)]),
    );

    expect(covered(g, t), {a});
    expect(g.dependentsOf(a, kinds: {EdgeKind.testCovers}), {t});
  });

  test('coverage flows through chains of test helpers', () {
    final g = linkTests(
      Graph(
        nodes: [
          lib('a.dart'),
          suite('a_test.dart'),
          helper('h1.dart'),
          helper('h2.dart'),
        ],
        edges: [
          e(t, 'test/h1.dart'),
          e('test/h1.dart', 'test/h2.dart'),
          e('test/h2.dart', a),
        ],
      ),
    );

    expect(covered(g, t), {a});
  });

  test('lib-to-lib imports are not followed', () {
    final g = linkTests(
      Graph(
        nodes: [lib('a.dart'), lib('b.dart'), suite('a_test.dart')],
        edges: [e(t, a), e(a, b)],
      ),
    );

    expect(covered(g, t), {a});
  });

  test('barrel exports are followed, including nested barrels', () {
    const barrel = 'package:app/barrel.dart';
    const inner = 'package:app/inner.dart';
    final g = linkTests(
      Graph(
        nodes: [
          lib('barrel.dart'),
          lib('inner.dart'),
          lib('a.dart'),
          lib('b.dart'),
          suite('a_test.dart'),
        ],
        edges: [
          e(t, barrel),
          e(barrel, a, EdgeKind.export),
          e(barrel, inner, EdgeKind.export),
          e(inner, b, EdgeKind.export),
        ],
      ),
    );

    expect(covered(g, t), {barrel, inner, a, b});
  });

  test('part files of a covered library are covered too', () {
    const part = 'package:app/a.g.dart';
    final g = linkTests(
      Graph(
        nodes: [
          lib('a.dart'),
          n(part, NodeKind.generated),
          suite('a_test.dart'),
        ],
        edges: [e(t, a), e(a, part, EdgeKind.part), e(part, a, EdgeKind.part)],
      ),
    );

    expect(covered(g, t), {a, part});
  });

  test('external packages and missing files are never covered', () {
    const flutter = 'package:flutter/material.dart';
    final g = linkTests(
      Graph(
        nodes: [suite('a_test.dart'), n(flutter, NodeKind.external)],
        edges: [e(t, flutter), e(t, 'package:app/deleted.dart')],
      ),
    );

    expect(covered(g, t), isEmpty);
  });

  test('only test suites get coverage edges, not helpers', () {
    final g = linkTests(
      Graph(
        nodes: [lib('a.dart'), helper('h.dart')],
        edges: [e('test/h.dart', a)],
      ),
    );

    expect(g.edges.where((x) => x.kind == EdgeKind.testCovers), isEmpty);
  });

  test('terminates on helper import cycles', () {
    final g = linkTests(
      Graph(
        nodes: [
          lib('a.dart'),
          suite('a_test.dart'),
          helper('h1.dart'),
          helper('h2.dart'),
        ],
        edges: [
          e(t, 'test/h1.dart'),
          e('test/h1.dart', 'test/h2.dart'),
          e('test/h2.dart', 'test/h1.dart'),
          e('test/h2.dart', a),
        ],
      ),
    );

    expect(covered(g, t), {a});
  });

  test('keeps existing nodes and edges and is idempotent', () {
    final input = Graph(
      nodes: [lib('a.dart'), lib('b.dart'), suite('a_test.dart')],
      edges: [e(t, a), e(a, b)],
    );

    final once = linkTests(input);
    final twice = linkTests(once);

    expect(once.nodes, input.nodes);
    expect(once.edges, containsAll(input.edges));
    expect(twice.edges, once.edges);
  });

  group('on the sample_app fixture', () {
    late Graph g;
    setUpAll(() {
      g = ProjectScanner(UriResolver.forProject('test_fixtures/sample_app'))
          .scan()
          .graph;
    });

    test('scan() links tests automatically', () {
      expect(covered(g, 'test/features/auth/auth_repository_test.dart'), {
        'package:sample_app/features/auth/data/auth_repository.dart',
      });
      expect(covered(g, 'test/features/feed/feed_screen_test.dart'), {
        'package:sample_app/features/feed/feed_screen.dart',
      });
    });

    test(
      'a widget test that pumps the app through a helper covers App only',
      () {
        expect(covered(g, 'test/features/auth/login_screen_test.dart'), {
          'package:sample_app/app.dart',
        });
      },
    );
  });
}
