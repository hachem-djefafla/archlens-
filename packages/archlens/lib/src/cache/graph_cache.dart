import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../parse/file_facts.dart';
import '../parse/uri_resolver.dart';
import '../version.dart';

/// Bump when [FileFacts] or the cache file layout changes.
const cacheSchemaVersion = 1;

/// Result of [GraphCache.load].
class CacheLoad {
  const CacheLoad(this.facts, {this.warning});

  /// Cached facts keyed by project-relative path; empty when unusable.
  final Map<String, FileFacts> facts;

  /// Set when a cache file existed but could not be read.
  final String? warning;
}

/// Per-file parse results stored in `<project>/.archlens/graph.json`.
///
/// Entries are validated by content hash when scanning, so a stale cache can
/// make archlens slower but never wrong. The whole cache is ignored when the
/// archlens version, cache schema or package name differ.
class GraphCache {
  GraphCache(this.directory, {required this.packageName});

  factory GraphCache.forProject(UriResolver resolver) => GraphCache(
    Directory(p.join(resolver.projectRoot, '.archlens')),
    packageName: resolver.packageName,
  );

  final Directory directory;
  final String packageName;

  File get file => File(p.join(directory.path, 'graph.json'));

  CacheLoad load() {
    final f = file;
    if (!f.existsSync()) return const CacheLoad({});
    try {
      final json = jsonDecode(f.readAsStringSync());
      if (json is! Map<String, Object?> ||
          json['cacheSchemaVersion'] != cacheSchemaVersion ||
          json['archlensVersion'] != packageVersion ||
          json['packageName'] != packageName) {
        return const CacheLoad({}); // other version/project: just rebuild
      }
      final facts = <String, FileFacts>{};
      for (final entry in json['files']! as List) {
        final ff = FileFacts.fromJson((entry as Map).cast<String, Object?>());
        facts[ff.node.path] = ff;
      }
      return CacheLoad(facts);
    } on Object catch (e) {
      return CacheLoad(
        const {},
        warning: 'Ignoring unreadable cache ${f.path} ($e); rebuilding.',
      );
    }
  }

  /// Writes the cache atomically. Returns a warning instead of throwing, since
  /// a failed cache write must never fail the run.
  String? save(Map<String, FileFacts> facts) {
    final tmp = File('${file.path}.tmp');
    try {
      directory.createSync(recursive: true);
      final ignore = File(p.join(directory.path, '.gitignore'));
      if (!ignore.existsSync()) ignore.writeAsStringSync('*\n');

      final paths = facts.keys.toList()..sort();
      tmp.writeAsStringSync(
        jsonEncode({
          'cacheSchemaVersion': cacheSchemaVersion,
          'archlensVersion': packageVersion,
          'packageName': packageName,
          'files': [for (final path in paths) facts[path]!.toJson()],
        }),
      );
      tmp.renameSync(file.path);
      return null;
    } on FileSystemException catch (e) {
      if (tmp.existsSync()) tmp.deleteSync();
      return 'Could not write cache ${file.path}: ${e.message}';
    }
  }
}
