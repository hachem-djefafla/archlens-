# archlens

Change-impact analysis and test selection for Flutter apps.

archlens reads your project's `import`, `export` and `part` directives into a
dependency graph. On a pull request it works out which files a change
affects and which tests reach them, so CI runs those tests instead of the
whole suite, and reviewers get a summary of what the change touches.

![archlens selecting 4 of 9 tests for a change to the auth repository, then running all tests after a pubspec.yaml change](https://raw.githubusercontent.com/hachem-djefafla/archlens-/main/docs/demo/archlens-demo-short.gif)

<sub>A real run on a demo Flutter app ([setup script](https://github.com/hachem-djefafla/archlens-/blob/main/docs/demo/setup.sh)); waits for compilation are shortened.</sub>

```text
$ dart run archlens:impact --base origin/main
archlens: parsed 3 of 412 files (rest from cache)
archlens: 4 changed files → 11 affected lib files → 9 of 380 tests selected
test/features/auth/auth_cubit_test.dart
test/features/auth/auth_repository_test.dart
...
```

> **Status:** V1 (change impact and test selection) is complete.

## Install

Add archlens as a dev dependency of your Flutter app:

```sh
flutter pub add --dev archlens
```

archlens needs Dart 3.13 or later and `git` on the `PATH`.

## Quick start

From your app's folder (the one with `pubspec.yaml`):

```sh
# Which tests does my branch affect? (includes uncommitted work locally)
dart run archlens:impact

# Run exactly those tests
dart run archlens:impact --output impacted.txt
xargs flutter test < impacted.txt     # or run everything if the file says ALL

# A Markdown summary, as it would appear on a pull request
dart run archlens:impact --format md
```

## How tests are selected

1. **Changed files:** `git diff --name-status` from the merge base of `--base`
   and `HEAD`. Renames count as a delete plus an add. Locally, staged,
   unstaged and untracked files are included too.
2. **Graph:** every Dart file in `lib/`, `bin/` and `test/` is a node; every
   `import`, `export` and `part` is an edge. Relative and `package:` imports of
   the same file resolve to the same node, and each branch of a conditional
   import counts as a dependency.
3. **Blast radius:** archlens walks the graph backwards from the changed
   files to everything that depends on them, directly or indirectly, through
   barrels, part files and test helpers. Every `*_test.dart` reached is
   selected. Imports of deleted files are kept, so their dependents are still
   found.

### When archlens runs all tests

archlens prefers running too many tests to missing one. It prints `ALL` (and
the reason) when:

| Reason | Examples |
|---|---|
| Build or test configuration changed | `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `build.yaml`, `l10n.yaml`, `dart_test.yaml`, `flutter_test_config.dart` |
| Non-Dart files tests may read changed | anything under `lib/`, `assets/` or `test/` that is not a `.dart` file: images, ARB files, golden files, JSON fixtures |
| Files outside the project folder changed | another package in a monorepo |
| A changed Dart file has syntax errors | its imports may be incomplete |
| The selection is large anyway | more than `--all-threshold` of all tests (default 60%) |

## CLI reference

`dart run archlens:impact [options]` is short for `dart run archlens impact [options]`.

| Option | Default | Description |
|---|---|---|
| `--base` | `origin/main` | Branch or commit to compare against (merge base with `HEAD`). |
| `--format` | `paths` | `paths`: test files one per line, `ALL`, or nothing. `md`: pull request summary. `json`: full report. |
| `-o`, `--output` | stdout | Write the result to a file. |
| `--[no-]include-uncommitted` | on locally, off when `CI` is set | Include staged, unstaged and untracked changes. |
| `--all-threshold` | `0.6` | Run all tests when more than this share (0–1) is selected. |
| `--root` | `.` | Project folder (containing `pubspec.yaml`). May be a subfolder of the repository. |
| `--[no-]cache` | on | Reuse parse results from `.archlens/graph.json` for unchanged files. |

The selection goes to stdout (or `--output`); a one-line summary and any
fallback reason go to stderr.

| Exit code | Meaning |
|---|---|
| `0` | Success, including when all tests should run. |
| `2` | Bad arguments or project configuration (e.g. no `pubspec.yaml`). |
| `3` | Git problem: unknown base ref, no merge base (shallow clone), not a repository. |

### Output formats

- **`paths`:** input for `flutter test`. Empty output means no test is affected.
- **`md`:** a summary for a pull request comment: counts, changed files with
  their kind (library, test, generated…) and tags (widget, state controller,
  repository, service, model), affected features, and collapsible lists of
  affected files and selected tests. It starts with
  `<!-- archlens-impact -->` so sticky-comment actions update one comment.
- **`json`:** versioned (`schemaVersion: 1`); includes base, merge base,
  fallback reason, summary counts, changes, affected files (with kind, tags
  and feature) and selected tests.

Features are the folders under `lib/features/`; other files are grouped by
their top-level folder under `lib/`.

### Cache

archlens stores per-file parse results in `.archlens/graph.json` and only
re-parses files whose content hash changed. The folder ignores itself in git.
Entries are checked by hash, so a stale cache can make a run slower but never
wrong. Delete the folder or pass `--no-cache` to bypass it.

## CI

Ready-to-copy pipelines:

- GitHub Actions: [`packages/archlens/example/ci/github_actions.yml`](https://github.com/hachem-djefafla/archlens-/blob/main/packages/archlens/example/ci/github_actions.yml).
  Selects tests on pull requests, posts a sticky summary comment, and runs
  everything on `main`.
- GitLab CI: [`packages/archlens/example/ci/gitlab-ci.yml`](https://github.com/hachem-djefafla/archlens-/blob/main/packages/archlens/example/ci/gitlab-ci.yml).
  Uses `CI_MERGE_REQUEST_DIFF_BASE_SHA` as the base and keeps the summary as an artifact.

Both need the full git history (`fetch-depth: 0` / `GIT_DEPTH: 0`) so archlens
can find the merge base. Without it archlens exits with code `3` and says so.

## Limitations (V1)

- **Imports only.** Dependencies that bypass imports aren't seen: reflection,
  code loaded by string name, or a service locator resolving a type the test
  never imports. Usually the registering code imports the type, so the edge
  exists anyway. V3 adds DI-aware analysis.
- **`integration_test/` is not analysed.** Run integration tests on their own
  schedule.
- **Path dependencies in a monorepo** aren't followed; any change outside the
  project folder runs all tests.
- **Barrel files widen the blast radius.** A test that imports
  `lib/core/core.dart` depends on everything that barrel exports.

## Roadmap

| Version | Focus |
|---|---|
| **V1** ✅ | Change impact and test selection (`archlens impact`) |
| V2 | Architecture rules (`architecture.yaml`), coupling metrics, cycle detection, untested critical code |
| V3 | Class-level and DI-aware graph, churn hotspots, visual explorer |
| V4 | Widget composition tree and runtime rebuild telemetry |

## Development

This repository is a Dart pub workspace; the CLI lives in `packages/archlens`.

```sh
dart pub get
cd packages/archlens
dart test                          # unit, golden and end-to-end tests
dart analyze --fatal-infos
dart format lib test bin
UPDATE_GOLDENS=1 dart test test/report   # after intentional report changes
```

Tests run against real temporary git repositories and a sample app in
`packages/archlens/test_fixtures/sample_app`.
