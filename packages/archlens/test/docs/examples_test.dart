import 'dart:io';

import 'package:archlens/archlens.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

/// Every `dart run archlens:impact ...` command found in [text], as argument
/// lists (shell quoting and `${{ }}` / `$VAR` placeholders kept as tokens).
List<List<String>> impactInvocations(String text) => [
  for (final m in RegExp(
    r'dart run archlens:impact((?:[ \t]+[^\s\\|>&;]+)*)',
  ).allMatches(text))
    [
      for (final arg in m.group(1)!.trim().split(RegExp(r'\s+')))
        if (arg.isNotEmpty) arg.replaceAll('"', ''),
    ],
];

void main() {
  final docs = {
    'README.md': File(p.join('..', '..', 'README.md')),
    'example/ci/github_actions.yml': File('example/ci/github_actions.yml'),
    'example/ci/gitlab-ci.yml': File('example/ci/gitlab-ci.yml'),
  };
  final impactParser = ArchlensCommandRunner().commands['impact']!.argParser;

  for (final MapEntry(key: name, value: file) in docs.entries) {
    test('$name exists and its archlens commands use real options', () {
      expect(file.existsSync(), isTrue, reason: '$name is missing');
      final invocations = impactInvocations(file.readAsStringSync());

      expect(invocations, isNotEmpty, reason: 'no archlens command in $name');
      for (final args in invocations) {
        expect(
          () => impactParser.parse(args),
          returnsNormally,
          reason: '$name: dart run archlens:impact ${args.join(' ')}',
        );
      }
    });
  }

  for (final name in [
    'example/ci/github_actions.yml',
    'example/ci/gitlab-ci.yml',
  ]) {
    test('$name is valid YAML', () {
      expect(() => loadYaml(File(name).readAsStringSync()), returnsNormally);
    });
  }

  test(
    'the package README (shown on pub.dev) matches the repository README',
    () {
      expect(
        File('README.md').readAsStringSync(),
        File(p.join('..', '..', 'README.md')).readAsStringSync(),
        reason: 'Copy the root README.md to packages/archlens/README.md.',
      );
    },
  );

  test('README links are absolute so they work on pub.dev and GitHub', () {
    final relative = RegExp(r'\]\((?!https?://|#)([^)]+)\)')
        .allMatches(File('README.md').readAsStringSync())
        .map((m) => m.group(1))
        .toList();

    expect(relative, isEmpty);
  });

  test('the extractor itself finds commands and their flags', () {
    expect(
      impactInvocations(
        'run: dart run archlens:impact --base "origin/x" --format md > a\n'
        'dart run archlens:impact -o out.txt',
      ),
      [
        ['--base', 'origin/x', '--format', 'md'],
        ['-o', 'out.txt'],
      ],
    );
  });
}
