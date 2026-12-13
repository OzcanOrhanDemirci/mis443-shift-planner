#!/bin/zsh
# Builds the presenter's macOS app against the local servers, with the clock
# fixed in a published week of the sample season. A build with a fixed clock
# is for the presenter's own Mac and is not handed out.
#
#   FLUTTER=~/dev/flutter-3.41.4/bin/flutter scripts/macos/build.sh
#
# FLUTTER defaults to `flutter` on PATH; the lock file resolves on 3.41.x.

set -eu
ROOT="${0:A:h:h:h}"
FLUTTER="${FLUTTER:-flutter}"

cd "$ROOT/app"
"$FLUTTER" build macos --release \
  --dart-define=PB_URL=http://127.0.0.1:8190 \
  --dart-define=ENGINE_URL=http://127.0.0.1:8191 \
  --dart-define=DEMO_NOW=2026-07-24T14:00
echo "Built: $ROOT/app/build/macos/Build/Products/Release/Vardiya.app"
