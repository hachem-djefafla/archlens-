import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

import '../model/node_kind.dart';

/// One `import` / `export` / `part` / `part of` URI as written in the source.
class DirectiveRef {
  const DirectiveRef(
    this.kind,
    this.uri, {
    this.conditional = false,
    this.partOf = false,
  });

  final EdgeKind kind;
  final String uri;

  /// Comes from a conditional import/export (`if (dart.library.io) ...`).
  final bool conditional;

  /// A `part of 'owner.dart'` directive (points from part to library).
  final bool partOf;

  @override
  bool operator ==(Object other) =>
      other is DirectiveRef &&
      other.kind == kind &&
      other.uri == uri &&
      other.conditional == conditional &&
      other.partOf == partOf;

  @override
  int get hashCode => Object.hash(kind, uri, conditional, partOf);

  @override
  String toString() =>
      'DirectiveRef(${kind.name} $uri'
      '${conditional ? ', conditional' : ''}${partOf ? ', partOf' : ''})';
}

/// A top-level class, as far as an unresolved parse can tell.
class ClassInfo {
  const ClassInfo(this.name, {this.superclass, this.annotations = const []});

  final String name;

  /// Superclass name without import prefix or type arguments.
  final String? superclass;

  /// Annotation names without prefix (`@freezed` → `freezed`).
  final List<String> annotations;

  @override
  bool operator ==(Object other) =>
      other is ClassInfo &&
      other.name == name &&
      other.superclass == superclass &&
      _listEquals(other.annotations, annotations);

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(name, superclass, Object.hashAll(annotations));

  @override
  String toString() =>
      'ClassInfo($name${superclass == null ? '' : ' extends $superclass'}'
      '${annotations.isEmpty ? '' : ' @$annotations'})';
}

/// What archlens needs from one Dart file.
class ParsedFile {
  const ParsedFile({
    required this.directives,
    required this.classes,
    required this.errors,
  });

  final List<DirectiveRef> directives;
  final List<ClassInfo> classes;

  /// Syntax error messages. Non-empty means the result may be incomplete.
  final List<String> errors;
}

/// Parses [source] without resolution and extracts directives and classes.
/// Never throws on syntax errors; they are returned in [ParsedFile.errors].
ParsedFile extractDirectives(String source) {
  final result = parseString(content: source, throwIfDiagnostics: false);
  final directives = <DirectiveRef>[];

  for (final directive in result.unit.directives) {
    switch (directive) {
      case NamespaceDirective(): // import or export
        final kind = directive is ExportDirective
            ? EdgeKind.export
            : EdgeKind.import;
        final configs = directive.configurations;
        final conditional = configs.isNotEmpty;
        for (final uri in [
          directive.uri.stringValue,
          for (final c in configs) c.uri.stringValue,
        ]) {
          if (uri != null) {
            directives.add(DirectiveRef(kind, uri, conditional: conditional));
          }
        }
      case PartDirective():
        final uri = directive.uri.stringValue;
        if (uri != null) directives.add(DirectiveRef(EdgeKind.part, uri));
      case PartOfDirective():
        // `part of my.lib;` cannot be resolved by name; the owner's `part`
        // directive still links the two files.
        final uri = directive.uri?.stringValue;
        if (uri != null) {
          directives.add(DirectiveRef(EdgeKind.part, uri, partOf: true));
        }
      default:
        break;
    }
  }

  final classes = [
    for (final c in result.unit.declarations.whereType<ClassDeclaration>())
      ClassInfo(
        c.namePart.typeName.lexeme,
        superclass: c.extendsClause?.superclass.name.lexeme,
        annotations: [for (final a in c.metadata) a.name.name.split('.').last],
      ),
  ];

  return ParsedFile(
    directives: directives,
    classes: classes,
    errors: [for (final e in result.errors) e.message],
  );
}
