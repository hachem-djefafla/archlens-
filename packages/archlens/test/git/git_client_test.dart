import 'dart:io';

import 'package:archlens/archlens.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// A throwaway git repository for one test.
class TempRepo {
  TempRepo() : dir = Directory.systemTemp.createTempSync('archlens_git');

  final Directory dir;

  String get path => dir.path;

  Future<String> git(List<String> args) async {
    final r = await Process.run('git', args, workingDirectory: path);
    if (r.exitCode != 0) fail('git ${args.join(' ')} failed: ${r.stderr}');
    return (r.stdout as String).trim();
  }

  Future<void> init() async {
    await git(['init', '-q', '-b', 'main']);
    await git(['config', 'user.name', 'Test']);
    await git(['config', 'user.email', 'test@example.com']);
    await git(['config', 'commit.gpgsign', 'false']);
    await git(['config', 'core.autocrlf', 'false']);
  }

  void write(String rel, [String content = 'x']) => File(p.join(path, rel))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  void delete(String rel) => File(p.join(path, rel)).deleteSync();

  Future<void> commitAll(String message) async {
    await git(['add', '-A']);
    await git(['commit', '-q', '-m', message]);
  }

  void dispose() => dir.deleteSync(recursive: true);
}

FileChange added(String p) => FileChange(p, ChangeType.added);
FileChange modified(String p) => FileChange(p, ChangeType.modified);
FileChange deleted(String p) => FileChange(p, ChangeType.deleted);

void main() {
  late TempRepo repo;

  setUp(() async {
    repo = TempRepo();
    await repo.init();
    repo
      ..write('lib/a.dart')
      ..write('lib/b.dart')
      ..write('lib/old_name.dart', 'rename me');
    await repo.commitAll('base');
    await repo.git(['checkout', '-q', '-b', 'feature']);
  });

  tearDown(() => repo.dispose());

  GitClient client([String? dir]) =>
      GitClient(workingDirectory: dir ?? repo.path);

  test(
    'reports added, modified and deleted files on the branch, sorted',
    () async {
      repo
        ..write('lib/a.dart', 'changed')
        ..write('test/new_test.dart')
        ..delete('lib/b.dart');
      await repo.commitAll('feature work');

      final changes = await client().changedFiles(base: 'main');

      expect(changes.changes, [
        modified('lib/a.dart'),
        deleted('lib/b.dart'),
        added('test/new_test.dart'),
      ]);
      expect(changes.outsideProject, isEmpty);
      expect(changes.mergeBase, await repo.git(['rev-parse', 'main']));
    },
  );

  test('a rename is a delete plus an add', () async {
    await repo.git(['mv', 'lib/old_name.dart', 'lib/new_name.dart']);
    await repo.commitAll('rename');

    final changes = await client().changedFiles(base: 'main');

    expect(changes.changes, [
      added('lib/new_name.dart'),
      deleted('lib/old_name.dart'),
    ]);
  });

  test('paths with spaces and non-ASCII characters survive', () async {
    repo
      ..write('lib/my file.dart')
      ..write('lib/café.dart');
    await repo.commitAll('odd names');

    final changes = await client().changedFiles(base: 'main');

    expect(changes.changes, [
      added('lib/café.dart'),
      added('lib/my file.dart'),
    ]);
  });

  test('commits made on the base after branching are ignored', () async {
    repo.write('lib/a.dart', 'feature');
    await repo.commitAll('feature');
    await repo.git(['checkout', '-q', 'main']);
    repo.write('lib/only_on_main.dart');
    await repo.commitAll('main moves on');
    await repo.git(['checkout', '-q', 'feature']);

    final changes = await client().changedFiles(base: 'main');

    expect(changes.changes, [modified('lib/a.dart')]);
  });

  group('uncommitted work', () {
    setUp(() async {
      repo.write('lib/committed.dart');
      await repo.commitAll('committed');
      repo
        ..write('lib/a.dart', 'unstaged edit')
        ..write('lib/staged.dart')
        ..write('lib/untracked.dart')
        ..write('build/ignored.dart')
        ..write('.gitignore', 'build/\n')
        ..delete('lib/b.dart');
      await repo.git(['add', 'lib/staged.dart']);
    });

    test('is excluded by default', () async {
      final changes = await client().changedFiles(base: 'main');

      expect(changes.changes, [added('lib/committed.dart')]);
    });

    test('is included on request, without gitignored files', () async {
      final changes = await client().changedFiles(
        base: 'main',
        includeUncommitted: true,
      );

      expect(changes.changes, [
        added('.gitignore'),
        modified('lib/a.dart'),
        deleted('lib/b.dart'),
        added('lib/committed.dart'),
        added('lib/staged.dart'),
        added('lib/untracked.dart'),
      ]);
    });

    test(
      'a committed file deleted again in the working tree nets out',
      () async {
        repo.delete('lib/committed.dart');

        final changes = await client().changedFiles(
          base: 'main',
          includeUncommitted: true,
        );

        expect(
          changes.changes.map((c) => c.path),
          isNot(contains('lib/committed.dart')),
        );
      },
    );
  });

  test('a project in a subfolder gets project-relative paths', () async {
    repo
      ..write('apps/my_app/lib/a.dart')
      ..write('apps/my_app/pubspec.yaml')
      ..write('packages/shared/lib/s.dart')
      ..write('README.md');
    await repo.commitAll('monorepo');

    final changes = await client(p.join(repo.path, 'apps', 'my_app'))
        .changedFiles(base: 'main');

    expect(changes.changes, [added('lib/a.dart'), added('pubspec.yaml')]);
    expect(changes.outsideProject, ['README.md', 'packages/shared/lib/s.dart']);
  });

  group('errors', () {
    test('unknown base ref', () async {
      expect(
        () => client().changedFiles(base: 'origin/nope'),
        throwsA(
          isA<GitException>().having(
            (e) => e.message,
            'message',
            contains('origin/nope'),
          ),
        ),
      );
    });

    test(
      'no merge base (e.g. shallow clone) suggests fetch-depth: 0',
      () async {
        await repo.git(['checkout', '-q', '--orphan', 'unrelated']);
        await repo.commitAll('unrelated history');

        expect(
          () => client().changedFiles(base: 'main'),
          throwsA(
            isA<GitException>().having(
              (e) => e.message,
              'message',
              contains('fetch-depth: 0'),
            ),
          ),
        );
      },
    );

    test('not a git repository', () async {
      final plain = Directory.systemTemp.createTempSync('archlens_nogit');
      addTearDown(() => plain.deleteSync(recursive: true));

      expect(
        () =>
            GitClient(workingDirectory: plain.path).changedFiles(base: 'main'),
        throwsA(
          isA<GitException>().having(
            (e) => e.message,
            'message',
            contains('not a git repository'),
          ),
        ),
      );
    });
  });
}
