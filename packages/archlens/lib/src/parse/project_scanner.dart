import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../model/edge.dart';
import '../model/graph.dart';
import '../model/node.dart';
import '../model/node_kind.dart';
import 'directive_extractor.dart';
import 'node_classifier.dart';
import 'test_linker.dart';
import 'uri_resolver.dart';

/// Result of scanning a project.
class ScanResult {
  const ScanResult(this.graph, this.parseErrors);

  final Graph graph;

  /// Node id → first syntax error, for files that did not parse cleanly.
  /// Their edges may be incomplete, so callers should treat them with care.
  final Map<String, String> parseErrors;
}

/// Walks a project's `lib/`, `bin/` and `test/` folders and builds the file
/// dependency graph.
class ProjectScanner {
  ProjectScanner(this.resolver);

  final UriResolver resolver;

  /// Top-level folders that are scanned. `integration_test/` is skipped in V1.
  static const scannedRoots = ['lib', 'bin', 'test'];

  /// Folder names never descended into, at any depth.
  static const skippedDirs = {'.dart_tool', 'build'};

  ScanResult scan() {
    final nodes = <Node>[];
    final edges = <Edge>[];
    final externals = <String>{};
    final errors = <String, String>{};

    for (final file in _dartFiles()) {
      final rel = p.relative(file.path, from: resolver.projectRoot);
      final id = resolver.idForRelativePath(rel);
      final path = resolver.pathForId(id)!;
      final bytes = file.readAsBytesSync();
      final parsed = extractDirectives(
        utf8.decode(bytes, allowMalformed: true),
      );
      if (parsed.errors.isNotEmpty) errors[id] = parsed.errors.first;

      nodes.add(
        Node(
          id: id,
          path: path,
          kind: classifyKind(path),
          tags: classifyTags(path, parsed.classes),
          contentHash: sha256.convert(bytes).toString(),
        ),
      );

      for (final d in parsed.directives) {
        final target = resolver.resolve(id, d.uri);
        if (target == null) continue;
        if (!resolver.isLocal(target)) externals.add(target);
        if (d.kind == EdgeKind.part) {
          // Library and part change together: link both directions.
          edges
            ..add(Edge(from: id, to: target, kind: EdgeKind.part))
            ..add(Edge(from: target, to: id, kind: EdgeKind.part));
        } else {
          edges.add(
            Edge(
              from: id,
              to: target,
              kind: d.kind,
              conditional: d.conditional,
            ),
          );
        }
      }
    }

    nodes.addAll([
      for (final id in externals)
        Node(id: id, path: id, kind: NodeKind.external),
    ]);
    return ScanResult(linkTests(Graph(nodes: nodes, edges: edges)), errors);
  }

  Iterable<File> _dartFiles() sync* {
    for (final root in scannedRoots) {
      final dir = Directory(p.join(resolver.projectRoot, root));
      if (!dir.existsSync()) continue;
      final files = <File>[];
      _collect(dir, files);
      files.sort((a, b) => a.path.compareTo(b.path));
      yield* files;
    }
  }

  void _collect(Directory dir, List<File> out) {
    for (final entity in dir.listSync(followLinks: false)) {
      final name = p.basename(entity.path);
      if (entity is Directory) {
        if (name.startsWith('.') || skippedDirs.contains(name)) continue;
        _collect(entity, out);
      } else if (entity is File && name.endsWith('.dart')) {
        out.add(entity);
      }
    }
  }
}
