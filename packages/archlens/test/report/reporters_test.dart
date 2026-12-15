import 'dart:convert';
import 'dart:io';

import 'package:archlens/archlens.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Compares [actual] with `test/report/goldens/<name>`.
/// Run with UPDATE_GOLDENS=1 to rewrite the golden files.
void expectGolden(String actual, String name) {
  final file = File(p.join('test', 'report', 'goldens', name));
  if (Platform.environment['UPDATE_GOLDENS'] == '1') {
    file
      ..createSync(recursive: true)
      ..writeAsStringSync(actual);
  }
  expect(actual, file.readAsStringSync(), reason: 'golden $name');
}

void main() {
  late UriResolver resolver;
  late ScanResult scan;

  setUpAll(() {
    resolver = UriResolver.forProject('test_fixtures/sample_app');
    scan = ProjectScanner(resolver).scan();
  });

  ImpactResult analyze(
    List<FileChange> changes, {
    List<String> outside = const [],
  }) => ImpactAnalyzer(resolver: resolver).analyze(
    scan,
    ChangeSet(mergeBase: 'abc123', changes: changes, outsideProject: outside),
  );

  final typical = [
    const FileChange('README.md', ChangeType.modified),
    const FileChange(
      'lib/features/auth/data/auth_repository.dart',
      ChangeType.modified,
    ),
    const FileChange(
      'lib/features/auth/domain/user.g.dart',
      ChangeType.deleted,
    ),
    const FileChange('lib/features/auth/new_thing.dart', ChangeType.added),
  ];

  group('paths', () {
    test('lists selected tests one per line', () {
      expect(
        renderPaths(analyze(typical)),
        'test/features/auth/auth_cubit_test.dart\n'
        'test/features/auth/auth_repository_test.dart\n'
        'test/features/auth/login_screen_test.dart',
      );
    });

    test('prints ALL on fallback and nothing when no tests are affected', () {
      expect(
        renderPaths(
          analyze([const FileChange('pubspec.yaml', ChangeType.modified)]),
        ),
        'ALL',
      );
      expect(
        renderPaths(
          analyze([const FileChange('README.md', ChangeType.modified)]),
        ),
        '',
      );
    });
  });

  group('markdown', () {
    test('matches the golden report', () {
      expectGolden(
        renderMarkdown(analyze(typical), scan.graph, base: 'origin/main'),
        'impact.md',
      );
    });

    test('starts with a marker for sticky PR comments', () {
      expect(
        renderMarkdown(analyze(typical), scan.graph, base: 'main'),
        startsWith('<!-- archlens-impact -->\n'),
      );
    });

    test('shows the fallback reason prominently', () {
      final md = renderMarkdown(
        analyze([const FileChange('pubspec.yaml', ChangeType.modified)]),
        scan.graph,
        base: 'main',
      );

      expect(md, contains('**Running all tests.**'));
      expect(md, contains('Build/test configuration changed: pubspec.yaml'));
    });

    test('says so when nothing is affected', () {
      final md = renderMarkdown(
        analyze([const FileChange('README.md', ChangeType.modified)]),
        scan.graph,
        base: 'main',
      );

      expect(md, contains('No tests are affected by this change.'));
      expect(md, isNot(contains('<summary>Selected tests')));
    });

    test('escapes pipes in table cells', () {
      final md = renderMarkdown(
        analyze([const FileChange('docs/a|b.md', ChangeType.added)]),
        scan.graph,
        base: 'main',
      );

      expect(md, contains(r'`docs/a\|b.md`'));
    });

    test('truncates long lists', () {
      final many = [
        for (var i = 0; i < 60; i++)
          FileChange('docs/f$i.md', ChangeType.added),
      ];
      final md = renderMarkdown(analyze(many), scan.graph, base: 'main');

      expect(md, contains('docs/f49.md'));
      expect(md, isNot(contains('docs/f50.md')));
      expect(md, contains('…and 10 more'));
    });
  });

  group('json', () {
    test('matches the golden report', () {
      expectGolden(
        renderJson(analyze(typical), scan.graph, base: 'origin/main'),
        'impact.json',
      );
    });

    test(
      'is valid, versioned JSON with a fallback object when running all',
      () {
        final json = jsonDecode(
          renderJson(
            analyze([const FileChange('pubspec.yaml', ChangeType.modified)]),
            scan.graph,
            base: 'main',
          ),
        ) as Map<String, Object?>;

        expect(json['schemaVersion'], 1);
        expect(json['archlensVersion'], packageVersion);
        expect(json['runAll'], isTrue);
        expect(json['fallback'], {
          'code': 'configChanged',
          'message': 'Build/test configuration changed: pubspec.yaml',
        });
      },
    );
  });
}
