# archlens

Architectural graph, change-impact analysis and test selection for Flutter apps.

archlens models a Flutter project as a graph of typed nodes (widgets, state
controllers, repositories, tests) and directed edges (imports, exports, parts,
test coverage). On a pull request it works out which files a change affects and
which tests cover them, so CI runs only the tests that matter.

> Status: early development (V1 in progress). Not yet usable.

## Roadmap

| Version | Focus |
|---|---|
| V1 | Static change impact and test selection (`dart run archlens:impact`) |
| V2 | Architecture rules (`architecture.yaml`), coupling metrics, cycle detection |
| V3 | DI-aware class-level graph, churn hotspots, visual explorer |
| V4 | Widget composition tree and runtime rebuild telemetry |

## Development

This is a Dart pub workspace. The CLI lives in `packages/archlens`.

```sh
dart pub get
cd packages/archlens
dart test
dart analyze --fatal-infos
dart run archlens --version
```
