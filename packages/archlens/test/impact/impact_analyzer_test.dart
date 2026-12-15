import 'package:archlens/archlens.dart';
import 'package:test/test.dart';

const pkg = 'package:sample_app';
const authRepoTest = 'test/features/auth/auth_repository_test.dart';
const authCubitTest = 'test/features/auth/auth_cubit_test.dart';
const loginTest = 'test/features/auth/login_screen_test.dart';
const feedTest = 'test/features/feed/feed_screen_test.dart';
const brokenTest = 'test/broken_test.dart';

void main() {
  late UriResolver resolver;
  late ScanResult scan;

  setUpAll(() {
    resolver = UriResolver.forProject('test_fixtures/sample_app');
    scan = ProjectScanner(resolver).scan();
  });

  // Threshold 1.0 so selection tests are not hidden by the fallback.
  ImpactResult analyze(
    Map<String, ChangeType> changes, {
    List<String> outside = const [],
    FallbackPolicy policy = const FallbackPolicy(allThreshold: 1.0),
  }) => ImpactAnalyzer(resolver: resolver, policy: policy).analyze(
    scan,
    ChangeSet(
      mergeBase: 'abc',
      changes: [for (final e in changes.entries) FileChange(e.key, e.value)],
      outsideProject: outside,
    ),
  );

  const m = ChangeType.modified;
  const d = ChangeType.deleted;
  const a = ChangeType.added;

  test('a repository change selects every test that reaches it', () {
    final r = analyze({'lib/features/auth/data/auth_repository.dart': m});

    expect(r.changedNodes, ['$pkg/features/auth/data/auth_repository.dart']);
    expect(r.selectedTests, [authCubitTest, authRepoTest, loginTest]);
    expect(r.totalTests, 5);
    expect(r.runAll, isFalse);
  });

  test('affected lib files are listed and grouped by feature', () {
    final r = analyze({'lib/features/auth/data/auth_repository.dart': m});

    expect(r.affectedNodes, [
      '$pkg/app.dart',
      '$pkg/features/auth/data/auth_repository.dart',
      '$pkg/features/auth/presentation/auth_cubit.dart',
      '$pkg/features/auth/presentation/login_screen.dart',
      '$pkg/main.dart',
    ]);
    expect(r.affectedByFeature, {
      '(root)': ['$pkg/app.dart', '$pkg/main.dart'],
      'auth': [
        '$pkg/features/auth/data/auth_repository.dart',
        '$pkg/features/auth/presentation/auth_cubit.dart',
        '$pkg/features/auth/presentation/login_screen.dart',
      ],
    });
  });

  test('files outside lib/features are grouped by their top-level folder', () {
    final r = analyze({'lib/core/platform/storage_io.dart': m});

    expect(r.affectedByFeature.keys, containsAll(['core', 'auth', '(root)']));
  });

  test('a feature change also selects app-level tests that show it', () {
    final r = analyze({'lib/features/feed/feed_service.dart': m});

    expect(r.selectedTests, [loginTest, feedTest]);
  });

  test('a changed test selects itself', () {
    expect(analyze({feedTest: m}).selectedTests, [feedTest]);
  });

  test('a changed test helper selects the tests that use it', () {
    expect(analyze({'test/helpers/pump_app.dart': m}).selectedTests, [
      loginTest,
    ]);
  });

  test('a deleted part file still reaches its library and dependents', () {
    final r = analyze({'lib/features/auth/domain/user.g.dart': d});

    expect(r.selectedTests, [authCubitTest, authRepoTest, loginTest]);
  });

  test('a deleted test is not selected (it cannot run)', () {
    expect(analyze({feedTest: d}).selectedTests, isEmpty);
  });

  test('a new file nobody imports yet selects nothing', () {
    expect(
      analyze({'lib/features/feed/new_widget.dart': a}).selectedTests,
      isEmpty,
    );
  });

  test('no Dart changes means no tests and no fallback', () {
    final r = analyze({'README.md': m});

    expect(r.selectedTests, isEmpty);
    expect(r.runAll, isFalse);
  });

  group('fallback', () {
    test('config changes run everything but still report the selection', () {
      final r = analyze({
        'pubspec.yaml': m,
        'lib/features/feed/feed_service.dart': m,
      });

      expect(r.runAll, isTrue);
      expect(r.fallback!.code, FallbackCode.configChanged);
      expect(r.selectedTests, [loginTest, feedTest]);
    });

    test('a changed file with syntax errors runs everything', () {
      final r = analyze({brokenTest: m});

      expect(r.fallback?.code, FallbackCode.parseError);
    });

    test('changes outside the project run everything', () {
      final r = analyze({}, outside: ['packages/shared/lib/s.dart']);

      expect(r.fallback?.code, FallbackCode.outsideProject);
    });

    test('selecting most of the suite runs everything', () {
      // logger is re-exported by core.dart, which the auth repository imports.
      final r = analyze({
        'lib/core/logger.dart': m,
      }, policy: const FallbackPolicy());

      expect(r.selectedTests, hasLength(5));
      expect(r.fallback?.code, FallbackCode.threshold);
    });
  });
}
