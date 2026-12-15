import 'dart:io';

import 'package:archlens/archlens.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('ArchlensCommandRunner', () {
    late List<String> out;
    late ArchlensCommandRunner runner;

    setUp(() {
      out = [];
      runner = ArchlensCommandRunner(stdoutWriter: out.add);
    });

    test('--version prints the package version and exits 0', () async {
      final code = await runner.run(['--version']);

      expect(code, 0);
      expect(out, ['archlens $packageVersion']);
    });

    test('packageVersion matches pubspec.yaml', () {
      final pubspec = loadYaml(File('pubspec.yaml').readAsStringSync()) as Map;

      expect(packageVersion, pubspec['version']);
    });

    test('unknown command exits with usage error code 2', () async {
      final code = await runner.run(['nope']);

      expect(code, 2);
    });

    test('no arguments prints usage and exits 0', () async {
      final code = await runner.run([]);

      expect(code, 0);
      expect(out.join('\n'), contains('Usage: archlens'));
    });
  });
}
