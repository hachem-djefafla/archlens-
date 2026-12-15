/// Process exit codes used by every archlens command.
abstract final class ExitCodes {
  static const ok = 0;

  /// Bad arguments or project configuration (e.g. no pubspec.yaml).
  static const usage = 2;

  /// A git command failed (unknown base ref, shallow clone, not a repo).
  static const git = 3;
}
