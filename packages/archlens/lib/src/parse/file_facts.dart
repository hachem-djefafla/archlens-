import '../model/edge.dart';
import '../model/node.dart';

/// Everything archlens learns from parsing one file. The graph is assembled
/// from these, so a cached [FileFacts] can stand in for re-parsing a file
/// whose content hash has not changed.
class FileFacts {
  const FileFacts({
    required this.node,
    required this.edges,
    this.externals = const {},
    this.parseError,
  });

  /// The file's node; `node.contentHash` identifies the parsed content.
  final Node node;

  /// Edges produced by this file's directives (a `part` directive yields both
  /// directions). Test coverage edges are not included; they are derived.
  final List<Edge> edges;

  /// Ids of other packages' libraries this file references.
  final Set<String> externals;

  /// First syntax error, if the file did not parse cleanly.
  final String? parseError;

  Map<String, Object?> toJson() => {
    'node': node.toJson(),
    'edges': [for (final e in edges) e.toJson()],
    if (externals.isNotEmpty) 'externals': externals.toList()..sort(),
    if (parseError != null) 'parseError': parseError,
  };

  factory FileFacts.fromJson(Map<String, Object?> json) {
    final externals = json['externals'] as List?;
    return FileFacts(
      node: Node.fromJson((json['node']! as Map).cast<String, Object?>()),
      edges: [
        for (final e in json['edges']! as List)
          Edge.fromJson((e as Map).cast<String, Object?>()),
      ],
      externals: externals == null ? const {} : {...externals.cast<String>()},
      parseError: json['parseError'] as String?,
    );
  }
}
