import 'dart:convert';

import '../impact/impact_result.dart';
import '../model/graph.dart';
import '../version.dart';

/// Bump when the report's JSON shape changes incompatibly.
const impactReportSchemaVersion = 1;

/// Machine-readable impact report. No trailing newline.
String renderJson(ImpactResult result, Graph graph, {required String base}) {
  final featureOf = {
    for (final MapEntry(key: feature, value: ids)
        in result.affectedByFeature.entries)
      for (final id in ids) id: feature,
  };
  final fallback = result.fallback;

  return const JsonEncoder.withIndent('  ').convert({
    'schemaVersion': impactReportSchemaVersion,
    'archlensVersion': packageVersion,
    'base': base,
    'mergeBase': result.mergeBase,
    'runAll': result.runAll,
    'fallback': fallback == null
        ? null
        : {'code': fallback.code.name, 'message': fallback.message},
    'summary': {
      'changedFiles': result.changes.length,
      'affectedLibFiles': result.affectedNodes.length,
      'selectedTests': result.selectedTests.length,
      'totalTests': result.totalTests,
    },
    'changes': [
      for (final c in result.changes) {'path': c.path, 'type': c.type.name},
    ],
    'changedNodes': result.changedNodes,
    'affected': [
      for (final id in result.affectedNodes)
        if (graph.node(id) case final node?)
          {
            'id': id,
            'path': node.path,
            'kind': node.kind.name,
            'tags': node.tags.toList()..sort(),
            'feature': featureOf[id],
          },
    ],
    'selectedTests': result.selectedTests,
  });
}
