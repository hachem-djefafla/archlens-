import '../impact/impact_result.dart';

/// Input for `flutter test`: one test file per line, `ALL` for the full
/// suite, or an empty string when no test is affected. No trailing newline.
String renderPaths(ImpactResult result) =>
    result.runAll ? 'ALL' : result.selectedTests.join('\n');
