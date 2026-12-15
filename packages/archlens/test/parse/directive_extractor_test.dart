import 'package:archlens/archlens.dart';
import 'package:test/test.dart';

void main() {
  group('extractDirectives', () {
    test('reads imports, exports and parts in source order', () {
      final parsed = extractDirectives('''
import 'dart:async';
import 'package:flutter/material.dart' as m show Widget;
export 'src/a.dart' hide B;
part 'x.g.dart';
''');

      expect(parsed.directives, [
        const DirectiveRef(EdgeKind.import, 'dart:async'),
        const DirectiveRef(EdgeKind.import, 'package:flutter/material.dart'),
        const DirectiveRef(EdgeKind.export, 'src/a.dart'),
        const DirectiveRef(EdgeKind.part, 'x.g.dart'),
      ]);
      expect(parsed.errors, isEmpty);
    });

    test('conditional imports yield every URI, all marked conditional', () {
      final parsed = extractDirectives('''
import 'stub.dart'
    if (dart.library.io) 'io.dart'
    if (dart.library.js_interop) 'web.dart';
export 'e_stub.dart' if (dart.library.io) 'e_io.dart';
''');

      expect(parsed.directives, [
        const DirectiveRef(EdgeKind.import, 'stub.dart', conditional: true),
        const DirectiveRef(EdgeKind.import, 'io.dart', conditional: true),
        const DirectiveRef(EdgeKind.import, 'web.dart', conditional: true),
        const DirectiveRef(EdgeKind.export, 'e_stub.dart', conditional: true),
        const DirectiveRef(EdgeKind.export, 'e_io.dart', conditional: true),
      ]);
    });

    test('part of with a URI is reported as a part edge to the owner', () {
      final parsed = extractDirectives("part of 'user.dart';\n");

      expect(parsed.directives, [
        const DirectiveRef(EdgeKind.part, 'user.dart', partOf: true),
      ]);
    });

    test('legacy part of <library name> yields nothing', () {
      expect(extractDirectives('part of my.lib;\n').directives, isEmpty);
    });

    test('collects class names, superclasses and annotations', () {
      final parsed = extractDirectives('''
@JsonSerializable()
class User {}
class LoginScreen extends StatefulWidget {}
class _S extends State<LoginScreen> {}
class C extends p.Cubit<int> {}
''');

      expect(parsed.classes, [
        const ClassInfo('User', annotations: ['JsonSerializable']),
        const ClassInfo('LoginScreen', superclass: 'StatefulWidget'),
        const ClassInfo('_S', superclass: 'State'),
        const ClassInfo('C', superclass: 'Cubit'),
      ]);
    });

    test('syntax errors are reported but earlier directives survive', () {
      final parsed = extractDirectives('''
import 'a.dart';
void main( {
''');

      expect(parsed.directives, [
        const DirectiveRef(EdgeKind.import, 'a.dart'),
      ]);
      expect(parsed.errors, isNotEmpty);
    });
  });
}
