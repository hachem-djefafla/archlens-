import 'dart:io';

import 'package:archlens/archlens.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const r = UriResolver(packageName: 'app');

  group('idForRelativePath', () {
    test('lib files become package: URIs', () {
      expect(r.idForRelativePath('lib/main.dart'), 'package:app/main.dart');
      expect(
        r.idForRelativePath('lib/features/auth/auth_cubit.dart'),
        'package:app/features/auth/auth_cubit.dart',
      );
    });

    test('files outside lib keep their posix path', () {
      expect(r.idForRelativePath('test/a_test.dart'), 'test/a_test.dart');
      expect(r.idForRelativePath('bin/tool.dart'), 'bin/tool.dart');
    });

    test('Windows separators and dot segments are normalized', () {
      expect(
        r.idForRelativePath(r'lib\features\.\auth\x.dart'),
        'package:app/features/auth/x.dart',
      );
      expect(
        r.idForRelativePath(r'test\helpers\pump.dart'),
        'test/helpers/pump.dart',
      );
    });

    test('a file named lib.dart at the root is not under lib/', () {
      expect(r.idForRelativePath('library.dart'), 'library.dart');
    });
  });

  group('idForPath (absolute paths)', () {
    final root = p.join(Directory.systemTemp.path, 'proj');
    final resolver = UriResolver(packageName: 'app', projectRoot: root);

    test('maps an absolute path under the root to an id', () {
      expect(
        resolver.idForPath(p.join(root, 'lib', 'a.dart')),
        'package:app/a.dart',
      );
      expect(
        resolver.idForPath(p.join(root, 'test', 'a_test.dart')),
        'test/a_test.dart',
      );
    });

    test('returns null for paths outside the root', () {
      expect(resolver.idForPath(p.join(root, '..', 'other', 'x.dart')), isNull);
    });
  });

  group('pathForId', () {
    test('inverts idForRelativePath', () {
      expect(r.pathForId('package:app/a/b.dart'), 'lib/a/b.dart');
      expect(r.pathForId('test/a_test.dart'), 'test/a_test.dart');
    });

    test('returns null for other packages', () {
      expect(r.pathForId('package:flutter/material.dart'), isNull);
    });
  });

  group('resolve', () {
    test('dart: URIs are dropped', () {
      expect(r.resolve('package:app/a.dart', 'dart:async'), isNull);
    });

    test('own package: URIs are normalized', () {
      expect(
        r.resolve('test/a_test.dart', 'package:app/src/../a.dart'),
        'package:app/a.dart',
      );
    });

    test('other package: URIs are kept as-is (external)', () {
      expect(
        r.resolve('package:app/a.dart', 'package:flutter/material.dart'),
        'package:flutter/material.dart',
      );
    });

    test('relative import from a lib file', () {
      expect(
        r.resolve(
          'package:app/features/auth/ui/screen.dart',
          '../auth_cubit.dart',
        ),
        'package:app/features/auth/auth_cubit.dart',
      );
      expect(r.resolve('package:app/a.dart', 'b.dart'), 'package:app/b.dart');
    });

    test('relative import from a test into lib maps to the package: id', () {
      expect(
        r.resolve(
          'test/features/auth_test.dart',
          '../../lib/features/auth.dart',
        ),
        'package:app/features/auth.dart',
      );
    });

    test('relative import between test files', () {
      expect(
        r.resolve('test/features/auth_test.dart', '../helpers/pump.dart'),
        'test/helpers/pump.dart',
      );
    });

    test('relative import escaping lib/ or the project returns null', () {
      expect(r.resolve('package:app/a.dart', '../../outside.dart'), isNull);
      expect(r.resolve('test/a_test.dart', '../../outside.dart'), isNull);
    });

    test('invalid URIs return null instead of throwing', () {
      expect(r.resolve('package:app/a.dart', 'http://[bad'), isNull);
    });
  });

  group('isLocal', () {
    test('own package and project files are local, others are not', () {
      expect(r.isLocal('package:app/a.dart'), isTrue);
      expect(r.isLocal('test/a_test.dart'), isTrue);
      expect(r.isLocal('package:flutter/material.dart'), isFalse);
    });
  });

  group('UriResolver.forProject', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('archlens_uri'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('reads the package name from pubspec.yaml', () {
      File(p.join(dir.path, 'pubspec.yaml'))
          .writeAsStringSync('name: my_app\nenvironment:\n  sdk: ^3.0.0\n');

      final resolver = UriResolver.forProject(dir.path);

      expect(resolver.packageName, 'my_app');
      expect(resolver.projectRoot, p.normalize(p.absolute(dir.path)));
    });

    test('throws a clear error when pubspec.yaml is missing', () {
      expect(
        () => UriResolver.forProject(dir.path),
        throwsA(
          isA<ProjectConfigException>().having(
            (e) => e.message,
            'message',
            contains('pubspec.yaml'),
          ),
        ),
      );
    });

    test('throws when pubspec.yaml has no name', () {
      File(p.join(dir.path, 'pubspec.yaml'))
          .writeAsStringSync('version: 1.0.0\n');

      expect(
        () => UriResolver.forProject(dir.path),
        throwsA(isA<ProjectConfigException>()),
      );
    });
  });
}
