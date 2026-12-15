import 'package:path/path.dart' as p;

import '../model/node_kind.dart';
import 'directive_extractor.dart';

const _generatedSuffixes = [
  '.g.dart',
  '.freezed.dart',
  '.gr.dart',
  '.config.dart',
  '.mocks.dart',
  '.gen.dart',
];

/// Kind of a project file from its posix path relative to the project root.
NodeKind classifyKind(String relativePath) {
  if (_generatedSuffixes.any(relativePath.endsWith)) return NodeKind.generated;
  if (relativePath.startsWith('test/')) {
    return relativePath.endsWith('_test.dart')
        ? NodeKind.testSuite
        : NodeKind.testSupport;
  }
  return NodeKind.library;
}

const _widgetBases = {
  'StatelessWidget',
  'StatefulWidget',
  'State',
  'InheritedWidget',
  'HookWidget',
  'StatefulHookWidget',
  'ConsumerWidget',
  'ConsumerStatefulWidget',
  'ConsumerState',
  'HookConsumerWidget',
};

const _controllerBases = {
  'Bloc',
  'Cubit',
  'HydratedBloc',
  'HydratedCubit',
  'ChangeNotifier',
  'ValueNotifier',
  'StateNotifier',
  'Notifier',
  'AsyncNotifier',
  'StreamNotifier',
  'GetxController',
};

const _controllerSuffixes = ['Bloc', 'Cubit', 'Notifier'];
const _modelAnnotations = {
  'freezed',
  'Freezed',
  'JsonSerializable',
  'HiveType',
};
const _modelDirs = {'model', 'models', 'entity', 'entities'};

/// Name-based hints about what a file contains. Cheap and approximate: V3
/// replaces this with resolved types.
Set<String> classifyTags(String relativePath, List<ClassInfo> classes) {
  final tags = <String>{};
  for (final c in classes) {
    final s = c.superclass;
    if (s != null && _widgetBases.contains(s)) {
      tags.add('widget');
    } else if (s != null &&
        (_controllerBases.contains(s) || _controllerSuffixes.any(s.endsWith))) {
      tags.add('stateController');
    }
    if (c.name.contains('Repository')) tags.add('repository');
    if (c.name.contains('Service')) tags.add('service');
    if (c.annotations.any(_modelAnnotations.contains)) tags.add('model');
  }
  if (classes.isNotEmpty &&
      p.posix.split(p.posix.dirname(relativePath)).any(_modelDirs.contains)) {
    tags.add('model');
  }
  return tags;
}
