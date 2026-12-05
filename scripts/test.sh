#!/usr/bin/env bash
# Runs the Poly Catch unit tests on the first available iPhone simulator.
set -euo pipefail
cd "$(dirname "$0")/.."

SIM_ID="${SIM_ID:-$(xcrun simctl list devices available | grep -E '^[[:space:]]+iPhone' | head -1 | sed -E 's/.*\(([0-9A-Fa-f-]{36})\).*/\1/')}"
if [ -z "$SIM_ID" ]; then
  echo "No iPhone simulator found. Install one in Xcode > Settings > Components." >&2
  exit 1
fi

echo "Testing on simulator $SIM_ID"
xcodebuild test \
  -project PolyCatch.xcodeproj \
  -scheme PolyCatch \
  -destination "id=$SIM_ID" \
  CODE_SIGNING_ALLOWED=NO
