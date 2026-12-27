## 0.1.4

- `.arb` files trigger a full run wherever they live. Before, only ARB files
  under `lib/`, `assets/` or `test/` did, so a project with a custom `arb-dir`
  in `l10n.yaml` (for example `l10n/` at the root) could skip tests after a
  translation change.

## 0.1.3

- The stderr summary uses the singular for one file ("1 changed file", not
  "1 changed files").
- Verified on a real Flutter app: in four scenarios (changed repository
  signature, widget label, barrel-exported helper, pubspec.yaml) every test
  that failed in the full suite was in the selection.
- README: demo recording of archlens on a Flutter app; scripts to rebuild the
  demo app and re-record it are in `docs/demo/` in the repository.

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
