#!/usr/bin/env bash
# Refresh the read-only snapshots of each component's CLAUDE.md. Run from the repo root.
set -euo pipefail
base="$(cd "$(dirname "$0")/../.." && pwd)"
for d in Analysts DataFeeder EventHub InfraSetup NewsFeeder Registrar Operator Desk Proxy Predictor Screener; do
  cp "$base/$d/CLAUDE.md" "$(dirname "$0")/components/$d.CLAUDE.md"
done
echo "snapshots refreshed; review with git diff"
