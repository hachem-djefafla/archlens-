import 'package:archlens/archlens.dart';
import 'package:test/test.dart';

void main() {
  group('classifyKind', () {
    test('test files', () {
      expect(classifyKind('test/a_test.dart'), NodeKind.testSuite);
      expect(classifyKind('test/helpers/pump.dart'), NodeKind.testSupport);
    });

    test('generated files win over location', () {
      expect(classifyKind('lib/user.g.dart'), NodeKind.generated);
      expect(classifyKind('lib/user.freezed.dart'), NodeKind.generated);
      expect(classifyKind('test/mocks.mocks.dart'), NodeKind.generated);
    });

    test('everything else is a library', () {
      expect(classifyKind('lib/a.dart'), NodeKind.library);
      expect(classifyKind('bin/tool.dart'), NodeKind.library);
      // "_test" only counts at the end of the file name.
      expect(classifyKind('lib/test_utils.dart'), NodeKind.library);
    });
  });

  group('classifyTags', () {
    Set<String> tags(List<ClassInfo> classes, {String path = 'lib/a.dart'}) =>
        classifyTags(path, classes);

    test('widgets', () {
      expect(tags([const ClassInfo('A', superclass: 'StatelessWidget')]), {
        'widget',
      });
      expect(tags([const ClassInfo('A', superclass: 'State')]), {'widget'});
      expect(tags([const ClassInfo('A', superclass: 'ConsumerWidget')]), {
        'widget',
      });
    });

    test('state controllers', () {
      for (final s in [
        'Cubit',
        'Bloc',
        'ChangeNotifier',
        'StateNotifier',
        'AsyncNotifier',
      ]) {
        expect(tags([ClassInfo('A', superclass: s)]), {
          'stateController',
        }, reason: s);
      }
      expect(tags([const ClassInfo('CounterBloc', superclass: 'BaseBloc')]), {
        'stateController',
      });
    });

    test('repositories and services by class name', () {
      expect(tags([const ClassInfo('AuthRepository')]), {'repository'});
      expect(tags([const ClassInfo('AuthRepositoryImpl')]), {'repository'});
      expect(tags([const ClassInfo('FeedService')]), {'service'});
    });

    test('models by annotation or folder', () {
      expect(
        tags([
          const ClassInfo('U', annotations: ['freezed']),
        ]),
        {'model'},
      );
      expect(
        tags([
          const ClassInfo('U', annotations: ['JsonSerializable']),
        ]),
        {'model'},
      );
      expect(tags([const ClassInfo('U')], path: 'lib/domain/entities/u.dart'), {
        'model',
      });
      expect(tags([const ClassInfo('U')], path: 'lib/models/u.dart'), {
        'model',
      });
    });

    test('combines tags from several classes; plain classes add none', () {
      expect(
        tags([
          const ClassInfo('A', superclass: 'StatelessWidget'),
          const ClassInfo('B', superclass: 'Cubit'),
          const ClassInfo('Plain'),
        ]),
        {'widget', 'stateController'},
      );
    });
  });
}
