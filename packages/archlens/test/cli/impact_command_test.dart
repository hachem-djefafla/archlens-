import 'dart:convert';
import 'dart:io';

import 'package:archlens/archlens.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/temp_repo.dart';

/// feed_service.dart is used by FeedScreen, which App also shows, so the
/// login widget test (it pumps App) is affected too.
const feedImpact = [
  'test/features/auth/login_screen_test.dart',
  'test/features/feed/feed_screen_test.dart',
];

void main() {
  late TempRepo repo;
  late List<String> out;
  late List<String> err;

  setUp(() async {
    repo = TempRepo();
    await repo.init();
    copyDirectory(Directory('test_fixtures/sample_app'), repo.dir);
    await repo.commitAll('base');
    await repo.git(['checkout', '-q', '-b', 'feature']);
    out = [];
    err = [];
  });

  tearDown(() => repo.dispose());

  Future<int> run(List<String> args, {Map<String, String> env = const {}}) =>
      ArchlensCommandRunner(
        stdoutWriter: out.add,
        stderrWriter: err.add,
        environment: env,
      ).run(['impact', '--root', repo.path, ...args]);

  test('prints the impacted test files, one per line', () async {
    repo.write('lib/features/feed/feed_service.dart', 'class FeedService {}');
    await repo.commitAll('change feed');

    final code = await run(['--base', 'main']);

    expect(code, ExitCodes.ok);
    expect(out, feedImpact);
    expect(err.join('\n'), contains('2 of 5 tests'));
    // One file changed: the summary must use the singular.
    expect(err.join('\n'), contains('1 changed file →'));
  });

  test('prints ALL and the reason when it falls back', () async {
    repo.write('pubspec.yaml', 'name: sample_app\n# changed\n');
    await repo.commitAll('change pubspec');

    final code = await run(['--base', 'main']);

    expect(code, ExitCodes.ok);
    expect(out, ['ALL']);
    expect(err.join('\n'), contains('pubspec.yaml'));
  });

  test('prints nothing when no tests are affected', () async {
    repo.write('README.md', 'docs');
    await repo.commitAll('docs');

    expect(await run(['--base', 'main']), ExitCodes.ok);
    expect(out, isEmpty);
  });

  test('--output writes the list to a file instead of stdout', () async {
    repo.write('lib/features/feed/feed_service.dart', 'class FeedService {}');
    await repo.commitAll('change feed');
    final file = p.join(repo.path, 'impacted.txt');

    await run(['--base', 'main', '--output', file]);

    expect(out, isEmpty);
    expect(File(file).readAsStringSync(), '${feedImpact.join('\n')}\n');
  });

  test('--format md prints the Markdown report', () async {
    repo.write('lib/features/feed/feed_service.dart', 'class FeedService {}');
    await repo.commitAll('change feed');

    await run(['--base', 'main', '--format', 'md']);

    final md = out.join('\n');
    expect(md, startsWith('<!-- archlens-impact -->'));
    expect(md, contains('(base: `main`)'));
    expect(md, contains('`lib/features/feed/feed_service.dart`'));
  });

  test('--format json prints the JSON report', () async {
    repo.write('lib/features/feed/feed_service.dart', 'class FeedService {}');
    await repo.commitAll('change feed');

    await run(['--base', 'main', '--format', 'json']);

    final json = jsonDecode(out.join('\n')) as Map<String, Object?>;
    expect(json['selectedTests'], feedImpact);
    expect(json['mergeBase'], await repo.git(['rev-parse', 'main']));
  });

  group('cache', () {
    setUp(() async {
      repo.write('lib/features/feed/feed_service.dart', 'class FeedService {}');
      await repo.commitAll('change feed');
    });

    File cacheFile() => File(p.join(repo.path, '.archlens', 'graph.json'));

    test('the first run writes the cache and later runs reuse it', () async {
      await run(['--base', 'main']);
      expect(cacheFile().existsSync(), isTrue);
      expect(err.join('\n'), contains('parsed 21 of 21 files'));

      err.clear();
      out.clear();
      await run(['--base', 'main']);

      expect(err.join('\n'), contains('parsed 0 of 21 files'));
      expect(out, feedImpact);
    });

    test('the cache never shows up as a changed file', () async {
      await run(['--base', 'main']);
      out.clear();

      await run(['--base', 'main', '--format', 'json']);

      final json = jsonDecode(out.join('\n')) as Map<String, Object?>;
      expect(json['changes'], [
        {'path': 'lib/features/feed/feed_service.dart', 'type': 'modified'},
      ]);
    });

    test('--no-cache neither reads nor writes the cache', () async {
      await run(['--base', 'main', '--no-cache']);

      expect(cacheFile().existsSync(), isFalse);
    });

    test('a corrupt cache warns and still succeeds', () async {
      cacheFile()
        ..createSync(recursive: true)
        ..writeAsStringSync('garbage');

      expect(await run(['--base', 'main']), ExitCodes.ok);
      expect(err.join('\n'), contains('warning'));
      expect(out, feedImpact);
    });
  });

  test('--all-threshold is applied', () async {
    repo.write('lib/features/feed/feed_service.dart', 'class FeedService {}');
    await repo.commitAll('change feed');

    await run(['--base', 'main', '--all-threshold', '0.1']);

    expect(out, ['ALL']);
  });

  group('uncommitted changes', () {
    setUp(
      () => repo.write(
        'lib/features/feed/feed_service.dart',
        'class FeedService {}',
      ),
    );

    test('are included by default on a developer machine', () async {
      await run(['--base', 'main']);

      expect(out, feedImpact);
    });

    test('are excluded by default in CI', () async {
      await run(['--base', 'main'], env: {'CI': 'true'});

      expect(out, isEmpty);
    });

    test('can be forced on in CI', () async {
      await run(
        ['--base', 'main', '--include-uncommitted'],
        env: {'CI': 'true'},
      );

      expect(out, feedImpact);
    });
  });

  group('errors', () {
    test('unknown base ref exits 3', () async {
      expect(await run(['--base', 'origin/nope']), ExitCodes.git);
      expect(err.join('\n'), contains('origin/nope'));
    });

    test('a folder without pubspec.yaml exits 2', () async {
      final empty = Directory.systemTemp.createTempSync('archlens_empty');
      addTearDown(() => empty.deleteSync(recursive: true));

      final code = await ArchlensCommandRunner(
        stdoutWriter: out.add,
        stderrWriter: err.add,
      ).run(['impact', '--root', empty.path]);

      expect(code, ExitCodes.usage);
      expect(err.join('\n'), contains('pubspec.yaml'));
    });

    test('an invalid --all-threshold exits 2', () async {
      expect(await run(['--all-threshold', 'abc']), ExitCodes.usage);
      expect(await run(['--all-threshold', '1.5']), ExitCodes.usage);
    });
  });

  test('bin/impact.dart runs the impact command', () async {
    repo.write('lib/features/feed/feed_service.dart', 'class FeedService {}');
    await repo.commitAll('change feed');

    final r = await Process.run(Platform.resolvedExecutable, [
      'run',
      'bin/impact.dart',
      '--root',
      repo.path,
      '--base',
      'main',
    ]);

    expect(r.exitCode, 0, reason: '${r.stderr}');
    expect((r.stdout as String).trim(), feedImpact.join('\n'));
  });
}
