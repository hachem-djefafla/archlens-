import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../errors.dart';

final _posix = p.posix;

/// Turns file paths and directive URIs into stable node ids.
///
/// Ids are `package:<name>/<path>` for files under `lib/` and posix paths
/// relative to the project root for everything else (`test/a_test.dart`).
/// A lib file reached through a relative path (e.g. `../lib/a.dart` from a
/// test) gets the same `package:` id, so every file has exactly one id.
class UriResolver {
  const UriResolver({required this.packageName, this.projectRoot = '.'});

  /// Reads the package name from `<root>/pubspec.yaml`.
  factory UriResolver.forProject(String root) {
    final absRoot = p.normalize(p.absolute(root));
    final pubspec = File(p.join(absRoot, 'pubspec.yaml'));
    if (!pubspec.existsSync()) {
      throw ProjectConfigException(
        'No pubspec.yaml found in $absRoot. Run archlens from the root of a '
        'Dart/Flutter package or pass --root.',
      );
    }
    final Object? yaml;
    try {
      yaml = loadYaml(pubspec.readAsStringSync());
    } on YamlException catch (e) {
      throw ProjectConfigException('Invalid ${pubspec.path}: ${e.message}');
    }
    final name = yaml is YamlMap ? yaml['name'] : null;
    if (name is! String || name.isEmpty) {
      throw ProjectConfigException('${pubspec.path} has no "name" field.');
    }
    return UriResolver(packageName: name, projectRoot: absRoot);
  }

  final String packageName;
  final String projectRoot;

  String get _selfPrefix => 'package:$packageName/';

  /// Id for a path relative to the project root (either separator style).
  String idForRelativePath(String relativePath) {
    final normalized = _posix.normalize(relativePath.replaceAll(r'\', '/'));
    if (normalized.startsWith('lib/')) {
      return '$_selfPrefix${normalized.substring('lib/'.length)}';
    }
    return normalized;
  }

  /// Id for an absolute (or cwd-relative) file path, or null when the file is
  /// outside [projectRoot].
  String? idForPath(String path) {
    final root = p.normalize(p.absolute(projectRoot));
    final abs = p.normalize(p.absolute(path));
    if (!p.isWithin(root, abs)) return null;
    return idForRelativePath(p.relative(abs, from: root));
  }

  /// Project-relative posix path for a local id, or null for other packages.
  String? pathForId(String id) {
    if (id.startsWith(_selfPrefix)) {
      return 'lib/${id.substring(_selfPrefix.length)}';
    }
    if (id.startsWith('package:')) return null;
    return id;
  }

  /// True for ids of files in this project (own package or test/bin/...).
  bool isLocal(String id) =>
      id.startsWith(_selfPrefix) || !id.startsWith('package:');

  /// Resolves the [uri] of a directive found in the file [fromId].
  ///
  /// Returns null for `dart:` libraries, unparsable URIs, unsupported schemes
  /// and relative paths that escape `lib/` or the project root.
  String? resolve(String fromId, String uri) {
    final Uri parsed;
    try {
      parsed = Uri.parse(uri);
    } on FormatException {
      return null;
    }

    switch (parsed.scheme) {
      case 'package':
        final path = _posix.normalize(parsed.path);
        return _escapes(path) ? null : 'package:$path';
      case '':
        if (uri.startsWith('/')) return null;
        return _resolveRelative(fromId, parsed.path);
      default: // dart:, file:, http: ...
        return null;
    }
  }

  String? _resolveRelative(String fromId, String relative) {
    if (fromId.startsWith('package:')) {
      if (!fromId.startsWith(_selfPrefix)) return null;
      final fromInLib = fromId.substring(_selfPrefix.length);
      final joined = _posix.normalize(
        _posix.join(_posix.dirname(fromInLib), relative),
      );
      return _escapes(joined) ? null : '$_selfPrefix$joined';
    }
    final joined = _posix.normalize(
      _posix.join(_posix.dirname(fromId), relative),
    );
    return _escapes(joined) ? null : idForRelativePath(joined);
  }

  static bool _escapes(String normalizedPath) =>
      normalizedPath == '..' || normalizedPath.startsWith('../');
}
