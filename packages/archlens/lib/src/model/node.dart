import 'node_kind.dart';

/// A unit in the architectural graph. In V1 every node is one Dart file.
class Node {
  const Node({
    required this.id,
    required this.path,
    required this.kind,
    this.tags = const {},
    this.contentHash,
  });

  /// Normalized URI: `package:app/x.dart` for lib files, a posix path
  /// relative to the project root for test files.
  final String id;

  /// Posix path relative to the project root (or the URI for externals).
  final String path;

  final NodeKind kind;

  /// Name-based hints such as `widget` or `stateController`.
  final Set<String> tags;

  /// sha256 of the file content; null for external nodes.
  final String? contentHash;

  Map<String, Object?> toJson() => {
    'id': id,
    'path': path,
    'kind': kind.name,
    if (tags.isNotEmpty) 'tags': (tags.toList()..sort()),
    if (contentHash != null) 'contentHash': contentHash,
  };

  factory Node.fromJson(Map<String, Object?> json) {
    final tags = json['tags'];
    return Node(
      id: _string(json, 'id'),
      path: _string(json, 'path'),
      kind: parseEnum(NodeKind.values, json['kind'], 'node kind'),
      tags: tags == null ? const {} : {...(tags as List).cast<String>()},
      contentHash: json['contentHash'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Node &&
      other.id == id &&
      other.path == path &&
      other.kind == kind &&
      other.contentHash == contentHash &&
      other.tags.length == tags.length &&
      other.tags.containsAll(tags);

  @override
  int get hashCode =>
      Object.hash(id, path, kind, contentHash, Object.hashAllUnordered(tags));

  @override
  String toString() => 'Node($id, ${kind.name})';
}

String _string(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v is! String) throw FormatException('Expected string "$key"', json);
  return v;
}
