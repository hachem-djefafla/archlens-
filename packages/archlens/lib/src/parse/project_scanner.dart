import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../model/edge.dart';
import '../model/graph.dart';
import '../model/node.dart';
import '../model/node_kind.dart';
import 'directive_extractor.dart';
import 'file_facts.dart';
import 'node_classifier.dart';
import 'test_linker.dart';
import 'uri_resolver.dart';

/// Result of scanning a project.
class ScanResult {
  const ScanResult({
    required this.graph,
    required this.parseErrors,
    required this.facts,
    required this.parsedFiles,
  });

  final Graph graph;

  /// Node id → first syntax error, for files that did not parse cleanly.
  /// Their edges may be incomplete, so callers should treat them with care.
  final Map<String, String> parseErrors;

  /// Per-file facts keyed by project-relative path; what the cache stores.
  final Map<String, FileFacts> facts;

  /// How many files were actually parsed (the rest came from `previous`).
  final int parsedFiles;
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

  /// Scans the project. Files whose content hash matches their entry in
  /// [previous] reuse it instead of being parsed again.
  ScanResult scan({Map<String, FileFacts> previous = const {}}) {
    final facts = <String, FileFacts>{};
    var parsed = 0;

    for (final file in _dartFiles()) {
      final id = resolver.idForRelativePath(
        p.relative(file.path, from: resolver.projectRoot),
      );
      final path = resolver.pathForId(id)!;
      final bytes = file.readAsBytesSync();
      final hash = sha256.convert(bytes).toString();

      final cached = previous[path];
      if (cached != null && cached.node.contentHash == hash) {
        facts[path] = cached;
      } else {
        facts[path] = _parse(id, path, bytes, hash);
        parsed++;
      }
    }

    return ScanResult(
      graph: _assemble(facts.values),
      parseErrors: {
        for (final f in facts.values)
          if (f.parseError != null) f.node.id: f.parseError!,
      },
      facts: facts,
      parsedFiles: parsed,
    );
  }

  FileFacts _parse(String id, String path, List<int> bytes, String hash) {
    final parsed = extractDirectives(utf8.decode(bytes, allowMalformed: true));
    final edges = <Edge>[];
    final externals = <String>{};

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
          Edge(from: id, to: target, kind: d.kind, conditional: d.conditional),
        );
      }
    }

    return FileFacts(
      node: Node(
        id: id,
        path: path,
        kind: classifyKind(path),
        tags: classifyTags(path, parsed.classes),
        contentHash: hash,
      ),
      edges: edges,
      externals: externals,
      parseError: parsed.errors.isEmpty ? null : parsed.errors.first,
    );
  }

  static Graph _assemble(Iterable<FileFacts> facts) {
    final externals = {for (final f in facts) ...f.externals};
    return linkTests(
      Graph(
        nodes: [
          for (final f in facts) f.node,
          for (final id in externals)
            Node(id: id, path: id, kind: NodeKind.external),
        ],
        edges: [for (final f in facts) ...f.edges],
      ),
    );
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
