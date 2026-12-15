import 'node_kind.dart';

/// A directed dependency: [from] depends on [to].
///
/// [to] may name a node that does not exist (a deleted or unresolved file).
/// Such dangling edges are kept on purpose so dependents of deleted files are
/// still found.
class Edge implements Comparable<Edge> {
  const Edge({
    required this.from,
    required this.to,
    required this.kind,
    this.weight = 1.0,
    this.conditional = false,
  });

  final String from;
  final String to;
  final EdgeKind kind;

  /// Unused in V1 (always 1.0); reserved for later versions.
  final double weight;

  /// True for edges from conditional imports/exports (`if (dart.library.io)`).
  final bool conditional;

  Map<String, Object?> toJson() => {
    'from': from,
    'to': to,
    'kind': kind.name,
    if (weight != 1.0) 'weight': weight,
    if (conditional) 'conditional': true,
  };

  factory Edge.fromJson(Map<String, Object?> json) {
    final from = json['from'], to = json['to'], weight = json['weight'];
    if (from is! String || to is! String) {
      throw FormatException('Edge needs string "from" and "to"', json);
    }
    return Edge(
      from: from,
      to: to,
      kind: parseEnum(EdgeKind.values, json['kind'], 'edge kind'),
      weight: weight == null ? 1.0 : (weight as num).toDouble(),
      conditional: json['conditional'] == true,
    );
  }

  @override
  int compareTo(Edge other) {
    var c = from.compareTo(other.from);
    if (c != 0) return c;
    c = to.compareTo(other.to);
    if (c != 0) return c;
    c = kind.index.compareTo(other.kind.index);
    if (c != 0) return c;
    c = (conditional ? 1 : 0).compareTo(other.conditional ? 1 : 0);
    if (c != 0) return c;
    return weight.compareTo(other.weight);
  }

  @override
  bool operator ==(Object other) =>
      other is Edge &&
      other.from == from &&
      other.to == to &&
      other.kind == kind &&
      other.weight == weight &&
      other.conditional == conditional;

  @override
  int get hashCode => Object.hash(from, to, kind, weight, conditional);

  @override
  String toString() => 'Edge($from -${kind.name}-> $to)';
}
