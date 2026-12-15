/// The analysed project is missing or has invalid configuration
/// (e.g. no `pubspec.yaml`). Maps to exit code 2.
class ProjectConfigException implements Exception {
  const ProjectConfigException(this.message);

  final String message;

  @override
  String toString() => 'ProjectConfigException: $message';
}
