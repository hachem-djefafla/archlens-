/// archlens: architectural graph, change-impact analysis and test selection
/// for Flutter apps.
library;

export 'src/cache/graph_cache.dart';
export 'src/cli/command_runner.dart' show ArchlensCommandRunner;
export 'src/cli/exit_codes.dart';
export 'src/errors.dart';
export 'src/git/diff.dart';
export 'src/git/git_client.dart';
export 'src/impact/fallback_policy.dart';
export 'src/impact/impact_analyzer.dart';
export 'src/impact/impact_result.dart';
export 'src/model/edge.dart';
export 'src/model/graph.dart';
export 'src/model/node.dart';
export 'src/model/node_kind.dart' show EdgeKind, NodeKind;
export 'src/parse/directive_extractor.dart';
export 'src/parse/file_facts.dart';
export 'src/parse/node_classifier.dart';
export 'src/parse/project_scanner.dart';
export 'src/parse/test_linker.dart';
export 'src/parse/uri_resolver.dart';
export 'src/report/json_reporter.dart';
export 'src/report/markdown_reporter.dart';
export 'src/report/paths_reporter.dart';
export 'src/version.dart' show packageVersion;
