/// How a file differs between the merge base and the compared tree.
enum ChangeType { added, modified, deleted }

/// One changed file. [path] is posix and relative to the project root.
class FileChange implements Comparable<FileChange> {
  const FileChange(this.path, this.type);

  final String path;
  final ChangeType type;

  @override
  int compareTo(FileChange other) => path.compareTo(other.path);

  @override
  bool operator ==(Object other) =>
      other is FileChange && other.path == path && other.type == type;

  @override
  int get hashCode => Object.hash(path, type);

  @override
  String toString() => '${type.name}: $path';
}

/// The files changed on a branch relative to its base.
class ChangeSet {
  const ChangeSet({
    required this.mergeBase,
    required this.changes,
    required this.outsideProject,
  });

  /// Commit the comparison starts from (`git merge-base <base> HEAD`).
  final String mergeBase;

  /// Changes inside the project folder, sorted by path.
  final List<FileChange> changes;

  /// Repo-root-relative paths of changes outside the project folder (other
  /// packages in a monorepo, root README, ...), sorted.
  final List<String> outsideProject;
}

/// A git command failed or the repository is not in a usable state.
/// Maps to exit code 3.
class GitException implements Exception {
  const GitException(this.message);

  final String message;

  @override
  String toString() => 'GitException: $message';
}
