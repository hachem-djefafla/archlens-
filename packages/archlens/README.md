# archlens

Change-impact analysis and test selection for Flutter apps.

```sh
dart run archlens:impact --base origin/main            # affected tests, or ALL
dart run archlens:impact --base origin/main --format md  # pull request summary
```

Install with `flutter pub add --dev archlens`. See the
[repository README](https://github.com/hachem-djefafla/archlens-#readme)
for installation, the CLI reference and CI setup. Ready-to-copy pipelines are in
[`example/ci/`](example/ci/).
