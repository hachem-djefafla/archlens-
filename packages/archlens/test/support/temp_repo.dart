import 'dart:io';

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

/// Recursively copies [from] into [to].
void copyDirectory(Directory from, Directory to) {
  for (final entity in from.listSync(recursive: true)) {
    final target = p.join(to.path, p.relative(entity.path, from: from.path));
    if (entity is Directory) {
      Directory(target).createSync(recursive: true);
    } else if (entity is File) {
      File(target).parent.createSync(recursive: true);
      entity.copySync(target);
    }
  }
}
