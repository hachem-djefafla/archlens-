import 'package:archlens/archlens.dart';
import 'package:test/test.dart';

ChangeSet changeSet(List<String> paths, {List<String> outside = const []}) =>
    ChangeSet(
      mergeBase: 'abc',
      changes: [for (final p in paths) FileChange(p, ChangeType.modified)],
      outsideProject: outside,
    );

void main() {
  const policy = FallbackPolicy();

  group('checkChanges', () {
    test('ordinary Dart changes need no fallback', () {
      expect(
        policy.checkChanges(changeSet(['lib/a.dart', 'test/a_test.dart'])),
        isNull,
      );
    });

    for (final file in [
      'pubspec.yaml',
      'pubspec.lock',
      'analysis_options.yaml',
      'build.yaml',
      'l10n.yaml',
      'dart_test.yaml',
      'test/flutter_test_config.dart',
      'test/features/flutter_test_config.dart',
    ]) {
      test('$file triggers a full run', () {
        final reason = policy.checkChanges(changeSet(['lib/a.dart', file]));

        expect(reason?.code, FallbackCode.configChanged);
        expect(reason?.message, contains(file));
      });
    }

    for (final file in [
      'lib/l10n/app_en.arb',
      'assets/logo.png',
      'test/goldens/home.png',
      // ARB files outside lib/ (custom `arb-dir` in l10n.yaml).
      'l10n/app_en.arb',
      'resources/translations/intl_fr.arb',
    ]) {
      test('non-Dart file $file triggers a full run', () {
        final reason = policy.checkChanges(changeSet([file]));

        expect(reason?.code, FallbackCode.nonDartChanged);
        expect(reason?.message, contains(file));
      });
    }

    test('the non-Dart rule can be switched off', () {
      const lenient = FallbackPolicy(nonDartTriggersAll: false);

      expect(lenient.checkChanges(changeSet(['assets/logo.png'])), isNull);
    });

    test('files that cannot affect Dart tests are ignored', () {
      expect(
        policy.checkChanges(
          changeSet([
            'README.md',
            'android/app/build.gradle',
            '.github/workflows/ci.yml',
            'integration_test/app_test.dart',
            'lib/generated.dart', // Dart files are handled by the graph
          ]),
        ),
        isNull,
      );
    });

    test('changes outside the project folder trigger a full run', () {
      final reason = policy.checkChanges(
        changeSet(['lib/a.dart'], outside: ['packages/shared/lib/s.dart']),
      );

      expect(reason?.code, FallbackCode.outsideProject);
      expect(reason?.message, contains('packages/shared/lib/s.dart'));
    });

    test('the outside-project rule can be switched off', () {
      const lenient = FallbackPolicy(outsideProjectTriggersAll: false);

      expect(
        lenient.checkChanges(changeSet([], outside: ['README.md'])),
        isNull,
      );
    });
  });

  group('checkParseErrors', () {
    test('a changed file that failed to parse triggers a full run', () {
      final reason = policy.checkParseErrors(
        {'test/a_test.dart', 'package:app/b.dart'},
        {'package:app/b.dart': 'Expected a ;'},
      );

      expect(reason?.code, FallbackCode.parseError);
      expect(reason?.message, contains('package:app/b.dart'));
    });

    test('parse errors in unchanged files are ignored', () {
      expect(
        policy.checkParseErrors(
          {'package:app/a.dart'},
          {'package:app/b.dart': 'x'},
        ),
        isNull,
      );
    });
  });

  group('checkThreshold', () {
    test(
      'selecting more than the threshold share of tests runs everything',
      () {
        final reason = policy.checkThreshold(selected: 7, total: 10);

        expect(reason?.code, FallbackCode.threshold);
        expect(reason?.message, contains('7 of 10'));
      },
    );

    test('at or below the threshold is fine', () {
      expect(policy.checkThreshold(selected: 6, total: 10), isNull);
      expect(policy.checkThreshold(selected: 0, total: 0), isNull);
    });

    test('threshold is configurable', () {
      expect(
        const FallbackPolicy(allThreshold: 0.5)
            .checkThreshold(selected: 6, total: 10),
        isNotNull,
      );
    });
  });
}
