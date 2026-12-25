## 0.1.2

- Add `example/example.dart`, which runs `archlens impact` from Dart code and
  prints the affected test files.

## 0.1.1

- Show the full documentation on pub.dev (the package README was a short
  pointer to the repository README).

## 0.1.0

First release: change-impact analysis and test selection (V1).

- `archlens impact` (also `dart run archlens:impact`) lists the tests affected
  by the changes on a branch, compared with the merge base of `--base`
  (default `origin/main`).
- Dependency graph built from `import`, `export` and `part` directives in
  `lib/`, `bin/` and `test/`, including conditional imports, barrel files,
  part files and relative imports from tests into `lib/`.
- Tests are linked to the code they cover, including through test helpers.
- Falls back to running all tests when build or test configuration changes,
  non-Dart files under `lib/`, `assets/` or `test/` change, files outside the
  project change, a changed file has syntax errors, or the selection exceeds
  `--all-threshold` (default 60%).
- Output formats: `paths` (input for `flutter test`), `md` (pull request
  summary with a sticky-comment marker) and `json` (versioned report).
- Per-file parse cache in `.archlens/graph.json`, validated by content hash.
- Includes uncommitted changes locally (off when `CI` is set), works for apps in
  a subfolder of a monorepo, and reports renames as a delete plus an add.
- Example pipelines for GitHub Actions and GitLab CI in `example/ci/`.
