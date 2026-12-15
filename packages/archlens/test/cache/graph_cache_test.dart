import 'dart:convert';
import 'dart:io';

import 'package:archlens/archlens.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/temp_repo.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('archlens_cache');
    copyDirectory(Directory('test_fixtures/sample_app'), dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  UriResolver resolver() => UriResolver.forProject(dir.path);
  ScanResult fullScan() => ProjectScanner(resolver()).scan();
  String graphJson(ScanResult s) => jsonEncode(s.graph.toJson());
  File cacheFile() => File(p.join(dir.path, '.archlens', 'graph.json'));

  void write(String rel, String content) => File(p.join(dir.path, rel))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  group('incremental scanning', () {
    test('reusing facts from an unchanged tree parses nothing', () {
      final first = fullScan();
      final second = ProjectScanner(resolver()).scan(previous: first.facts);

      expect(first.parsedFiles, first.facts.length);
      expect(second.parsedFiles, 0);
      expect(graphJson(second), graphJson(first));
    });

    test('only changed and new files are parsed; deleted files drop out', () {
      final first = fullScan();
      write(
        'lib/features/feed/feed_service.dart',
        "import 'package:sample_app/main.dart';",
      );
      write('lib/features/feed/new_widget.dart', "import 'feed_service.dart';");
      File(p.join(dir.path, 'lib/core/logger.dart')).deleteSync();

      final incremental = ProjectScanner(resolver())
          .scan(previous: first.facts);

      expect(incremental.parsedFiles, 2);
      expect(
        incremental.graph.node('package:sample_app/core/logger.dart'),
        isNull,
      );
      expect(graphJson(incremental), graphJson(fullScan()));
    });

    test('removing a part directive gives the same graph as a full scan', () {
      final first = fullScan();
      write('lib/features/auth/domain/user.dart', 'class User {}');

      final incremental = ProjectScanner(resolver())
          .scan(previous: first.facts);

      expect(graphJson(incremental), graphJson(fullScan()));
    });

    test('syntax errors are remembered for reused files', () {
      final first = fullScan();
      final second = ProjectScanner(resolver()).scan(previous: first.facts);

      expect(second.parseErrors.keys, ['test/broken_test.dart']);
    });
  });

  group('GraphCache', () {
    test('save then load round-trips the facts', () {
      final scan = fullScan();
      final cache = GraphCache.forProject(resolver());

      expect(cache.save(scan.facts), isNull);
      final loaded = cache.load();

      expect(loaded.warning, isNull);
      expect(
        jsonEncode({
          for (final e in loaded.facts.entries) e.key: e.value.toJson(),
        }),
        jsonEncode({
          for (final e in scan.facts.entries) e.key: e.value.toJson(),
        }),
      );
      expect(
        graphJson(ProjectScanner(resolver()).scan(previous: loaded.facts)),
        graphJson(scan),
      );
    });

    test('the cache folder ignores itself in git', () {
      GraphCache.forProject(resolver()).save(fullScan().facts);

      expect(
        File(p.join(dir.path, '.archlens', '.gitignore')).readAsStringSync(),
        '*\n',
      );
    });

    test('a missing cache loads empty without a warning', () {
      final loaded = GraphCache.forProject(resolver()).load();

      expect(loaded.facts, isEmpty);
      expect(loaded.warning, isNull);
    });

    test('a corrupt cache loads empty with a warning', () {
      write('.archlens/graph.json', '{not json');

      final loaded = GraphCache.forProject(resolver()).load();

      expect(loaded.facts, isEmpty);
      expect(loaded.warning, contains('graph.json'));
    });

    test('a cache from another version or package is ignored silently', () {
      final cache = GraphCache.forProject(resolver())..save(fullScan().facts);
      final json =
          jsonDecode(cacheFile().readAsStringSync()) as Map<String, Object?>;

      cacheFile().writeAsStringSync(
        jsonEncode({...json, 'archlensVersion': '0.0.0-old'}),
      );
      expect(cache.load().facts, isEmpty);
      expect(cache.load().warning, isNull);

      cacheFile().writeAsStringSync(
        jsonEncode({...json, 'packageName': 'other_app'}),
      );
      expect(cache.load().facts, isEmpty);
    });

    test('saving leaves no temporary files behind', () {
      GraphCache.forProject(resolver()).save(fullScan().facts);

      expect(
        Directory(p.join(dir.path, '.archlens'))
            .listSync()
            .map((e) => p.basename(e.path))
            .toSet(),
        {'.gitignore', 'graph.json'},
      );
    });
  });
}
