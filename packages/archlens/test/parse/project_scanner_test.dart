import 'dart:convert';
import 'dart:io';

import 'package:archlens/archlens.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const fixture = 'test_fixtures/sample_app';
const pkg = 'package:sample_app';

void main() {
  late ScanResult result;
  late Graph g;

  setUpAll(() {
    result = ProjectScanner(UriResolver.forProject(fixture)).scan();
    g = result.graph;
  });

  Set<String> localIds() => {
    for (final n in g.nodes.values)
      if (n.kind != NodeKind.external) n.id,
  };

  test('scans lib/ and test/ only, skipping integration_test/', () {
    expect(localIds(), {
      '$pkg/app.dart',
      '$pkg/main.dart',
      '$pkg/core/core.dart',
      '$pkg/core/logger.dart',
      '$pkg/core/platform/storage.dart',
      '$pkg/core/platform/storage_io.dart',
      '$pkg/core/platform/storage_stub.dart',
      '$pkg/core/platform/storage_web.dart',
      '$pkg/features/auth/data/auth_repository.dart',
      '$pkg/features/auth/domain/user.dart',
      '$pkg/features/auth/domain/user.g.dart',
      '$pkg/features/auth/presentation/auth_cubit.dart',
      '$pkg/features/auth/presentation/login_screen.dart',
      '$pkg/features/feed/feed_screen.dart',
      '$pkg/features/feed/feed_service.dart',
      'test/broken_test.dart',
      'test/features/auth/auth_cubit_test.dart',
      'test/features/auth/auth_repository_test.dart',
      'test/features/auth/login_screen_test.dart',
      'test/features/feed/feed_screen_test.dart',
      'test/helpers/pump_app.dart',
    });
  });

  test('assigns kinds and tags', () {
    expect(
      g.node('$pkg/features/auth/domain/user.g.dart')!.kind,
      NodeKind.generated,
    );
    expect(g.node('test/helpers/pump_app.dart')!.kind, NodeKind.testSupport);
    expect(
      g.node('test/features/auth/auth_cubit_test.dart')!.kind,
      NodeKind.testSuite,
    );
    expect(g.node('$pkg/features/auth/presentation/login_screen.dart')!.tags, {
      'widget',
    });
    expect(g.node('$pkg/features/auth/presentation/auth_cubit.dart')!.tags, {
      'stateController',
    });
    expect(g.node('$pkg/features/auth/data/auth_repository.dart')!.tags, {
      'repository',
    });
    expect(g.node('$pkg/features/auth/domain/user.dart')!.tags, {'model'});
  });

  test('stores posix paths and the sha256 of each file', () {
    final node = g.node('$pkg/features/feed/feed_screen.dart')!;
    final bytes = File(p.join(fixture, 'lib/features/feed/feed_screen.dart'))
        .readAsBytesSync();

    expect(node.path, 'lib/features/feed/feed_screen.dart');
    expect(node.contentHash, sha256.convert(bytes).toString());
  });

  test('resolves package, relative and test→lib relative imports', () {
    expect(g.dependenciesOf('$pkg/app.dart', kinds: {EdgeKind.import}), {
      'package:flutter/material.dart',
      '$pkg/features/auth/presentation/login_screen.dart',
      '$pkg/features/feed/feed_screen.dart',
    });
    expect(
      g.dependenciesOf('test/features/auth/auth_repository_test.dart'),
      contains('$pkg/features/auth/data/auth_repository.dart'),
    );
    expect(
      g.dependenciesOf('test/features/auth/login_screen_test.dart'),
      contains('test/helpers/pump_app.dart'),
    );
  });

  test('drops dart: imports and adds other packages as external leaves', () {
    expect(g.dependenciesOf('$pkg/core/logger.dart'), isEmpty);
    expect(g.node('package:flutter/material.dart')!.kind, NodeKind.external);
    expect(g.dependenciesOf('package:flutter/material.dart'), isEmpty);
  });

  test('conditional imports produce one conditional edge per branch', () {
    final edges = g.edges.where(
      (e) => e.from == '$pkg/core/platform/storage.dart',
    );

    expect(edges.map((e) => e.to).toSet(), {
      '$pkg/core/platform/storage_stub.dart',
      '$pkg/core/platform/storage_io.dart',
      '$pkg/core/platform/storage_web.dart',
    });
    expect(edges.every((e) => e.conditional), isTrue);
  });

  test('barrel exports become export edges', () {
    expect(g.dependenciesOf('$pkg/core/core.dart', kinds: {EdgeKind.export}), {
      '$pkg/core/platform/storage.dart',
      '$pkg/core/logger.dart',
    });
  });

  test('part files are linked to their library in both directions', () {
    const lib = '$pkg/features/auth/domain/user.dart';
    const part = '$pkg/features/auth/domain/user.g.dart';

    expect(g.dependenciesOf(lib, kinds: {EdgeKind.part}), {part});
    expect(g.dependenciesOf(part, kinds: {EdgeKind.part}), {lib});
  });

  test('files with syntax errors are reported and still contribute edges', () {
    expect(result.parseErrors.keys, ['test/broken_test.dart']);
    expect(g.dependenciesOf('test/broken_test.dart'), {
      '$pkg/core/logger.dart',
    });
  });

  test('changing a lib file reaches the right tests (smoke check)', () {
    final affected = g.reverseReachable({
      '$pkg/features/auth/data/auth_repository.dart',
    });

    expect(
      affected,
      containsAll([
        'test/features/auth/auth_repository_test.dart',
        'test/features/auth/auth_cubit_test.dart',
        'test/features/auth/login_screen_test.dart', // via pump_app → app → login
      ]),
    );
    expect(
      affected,
      isNot(contains('test/features/feed/feed_screen_test.dart')),
    );
  });

  test('scanning twice gives identical JSON', () {
    final again = ProjectScanner(UriResolver.forProject(fixture)).scan().graph;

    expect(jsonEncode(again.toJson()), jsonEncode(g.toJson()));
  });

  group('directory filtering', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('archlens_scan'));
    tearDown(() => dir.deleteSync(recursive: true));

    void write(String rel, String content) {
      File(p.join(dir.path, rel))
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    }

    test('skips .dart_tool, build, integration_test, hidden dirs and non-Dart files', () {
      write('pubspec.yaml', 'name: t\n');
      write('lib/a.dart', '');
      write('bin/run.dart', "import 'package:t/a.dart';");
      write('lib/.hidden/x.dart', '');
      write('lib/notes.txt', '');
      write('.dart_tool/x.dart', '');
      write('build/x.dart', '');
      write('integration_test/x_test.dart', '');
      write('tool/x.dart', '');

      final scan = ProjectScanner(UriResolver.forProject(dir.path)).scan();

      expect(scan.graph.nodes.keys, {'bin/run.dart', 'package:t/a.dart'});
      expect(scan.graph.dependenciesOf('bin/run.dart'), {'package:t/a.dart'});
    });
  });
}
