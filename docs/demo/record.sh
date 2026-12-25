#!/usr/bin/env bash
# Records the archlens demo video with VHS.
#
# Usage: docs/demo/record.sh <demo-app-folder>
# Build the demo app first with docs/demo/setup.sh. Requires vhs, ttyd, ffmpeg.
#
# The shell VHS starts does not inherit this environment, so it is written to
# <demo-app>/.demo_env and sourced by the tape.
#
# The published archlens-demo-short.mp4/.gif is this recording with frozen
# stretches (waiting for `dart run` to compile, `flutter test` to start)
# shortened with ffmpeg: freezes found with `freezedetect`, long waits cut to
# 2 s and short pauses to 5 s. Nothing else is edited.
set -euo pipefail

demo="${1:?usage: record.sh <demo-app-folder>}"
here="$(cd "$(dirname "$0")" && pwd)"

cd "$demo"
if ! grep -q '^name: demo_app$' pubspec.yaml 2>/dev/null; then
  echo "error: $demo is not the demo app (see docs/demo/setup.sh)" >&2
  exit 1
fi

# The whole exported environment: dart decides whether its compiled
# executable is current partly from environment variables.
export -p | grep -vE '^declare -x (PWD|OLDPWD|SHLVL|_)(=|$)' > .demo_env

rm -f archlens-demo.mp4 archlens-demo.gif
vhs "$here/demo.tape"
mv archlens-demo.mp4 archlens-demo.gif "$here/"
echo "Saved $here/archlens-demo.mp4 and $here/archlens-demo.gif"
