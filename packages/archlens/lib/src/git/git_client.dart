import 'dart:convert';
import 'dart:io';

import 'diff.dart';

/// Reads change information from git by running the `git` executable.
class GitClient {
  GitClient({required this.workingDirectory});

  /// The project folder. May be a subfolder of the repository.
  final String workingDirectory;

  /// Files changed since the merge base of [base] and `HEAD`.
  ///
  /// With [includeUncommitted], staged, unstaged and untracked (not ignored)
  /// files are included too, so the result describes the working tree. Renames
  /// are reported as a delete plus an add.
  Future<ChangeSet> changedFiles({
    required String base,
    bool includeUncommitted = false,
  }) async {
    final prefix = await _projectPrefix();
    final mergeBase = await _mergeBase(base);

    const diff = ['diff', '--name-status', '-z', '--no-renames'];
    final byPath = <String, ChangeType>{};
    final diffOutput = await _git([
      ...diff,
      mergeBase,
      if (!includeUncommitted) 'HEAD',
    ]);
    _parseNameStatus(diffOutput).forEach((path, type) => byPath[path] = type);

    if (includeUncommitted) {
      final untracked = await _git([
        'ls-files', '--others', '--exclude-standard', '--full-name', '-z', //
        '--', ':/',
      ]);
      for (final path in _splitZ(untracked)) {
        byPath[path] = ChangeType.added;
      }
    }

    final changes = <FileChange>[];
    final outside = <String>[];
    for (final MapEntry(key: path, value: type) in byPath.entries) {
      if (path.startsWith(prefix)) {
        changes.add(FileChange(path.substring(prefix.length), type));
      } else {
        outside.add(path);
      }
    }
    return ChangeSet(
      mergeBase: mergeBase,
      changes: changes..sort(),
      outsideProject: outside..sort(),
    );
  }

  /// Path of [workingDirectory] inside the repo, e.g. `apps/my_app/` or ``.
  Future<String> _projectPrefix() async {
    final r = await _run(['rev-parse', '--show-prefix']);
    if (r.exitCode != 0) {
      throw GitException(
        '$workingDirectory is not a git repository (or git failed: '
        '${(r.stderr as String).trim()}).',
      );
    }
    return (r.stdout as String).trim();
  }

  Future<String> _mergeBase(String base) async {
    final verify = await _run([
      'rev-parse', '--verify', '--quiet', '$base^{commit}', //
    ]);
    if (verify.exitCode != 0) {
      throw GitException(
        'Base ref "$base" not found. Fetch it first (e.g. '
        '`git fetch origin main`) or pass a different --base.',
      );
    }
    final r = await _run(['merge-base', base, 'HEAD']);
    if (r.exitCode != 0) {
      throw GitException(
        'No common ancestor between "$base" and HEAD. In CI this usually means '
        'a shallow clone: check out with full history (GitHub Actions: '
        '`fetch-depth: 0`; GitLab: `GIT_DEPTH: 0`).',
      );
    }
    return (r.stdout as String).trim();
  }

  Future<String> _git(List<String> args) async {
    final r = await _run(args);
    if (r.exitCode != 0) {
      throw GitException(
        'git ${args.join(' ')} failed: ${(r.stderr as String).trim()}',
      );
    }
    return r.stdout as String;
  }

  Future<ProcessResult> _run(List<String> args) async {
    try {
      return await Process.run(
        'git',
        args,
        workingDirectory: workingDirectory,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
    } on ProcessException catch (e) {
      throw GitException('Could not run git: ${e.message}. Is git installed?');
    }
  }

  static List<String> _splitZ(String output) =>
      output.split('\x00').where((s) => s.isNotEmpty).toList();

  /// Parses `git diff --name-status -z --no-renames` output: alternating
  /// status and path fields.
  static Map<String, ChangeType> _parseNameStatus(String output) {
    final fields = _splitZ(output);
    final result = <String, ChangeType>{};
    for (var i = 0; i + 1 < fields.length; i += 2) {
      result[fields[i + 1]] = switch (fields[i][0]) {
        'A' => ChangeType.added,
        'D' => ChangeType.deleted,
        _ => ChangeType.modified, // M, T (type change), U (unmerged), ...
      };
    }
    return result;
  }
}
