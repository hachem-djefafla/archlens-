/// What a graph node represents.
enum NodeKind {
  /// A Dart library under `lib/` or `bin/`.
  library,

  /// A `*_test.dart` file under `test/`.
  testSuite,

  /// A non-test Dart file under `test/` (helpers, fakes, fixtures).
  testSupport,

  /// Generated code such as `*.g.dart` or `*.freezed.dart`.
  generated,

  /// A library from another package (e.g. `package:flutter/...`). Leaf only:
  /// archlens never parses or walks into it.
  external,
}

/// How one node depends on another.
enum EdgeKind {
  import,
  export,

  /// Library ↔ part file. Stored in both directions so a change to either side
  /// affects the other.
  part,

  /// Test suite → library it covers (directly or through test helpers).
  testCovers,
}

T parseEnum<T extends Enum>(List<T> values, Object? name, String field) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  throw FormatException('Unknown $field: $name');
}
