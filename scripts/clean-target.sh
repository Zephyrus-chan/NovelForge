#!/usr/bin/env bash
# Reclaim disk space used by NovelForge's Rust build tree.
# ---------------------------------------------------------------------------
# A debug build keeps symbols plus clippy and test binaries, and Cargo never
# prunes stale build-script output. That reached 42 GiB here after a few
# weeks. This script reports the current cost and removes only what Cargo can
# rebuild:
#
#   ./scripts/clean-target.sh             # debug, clippy and test artifacts
#   ./scripts/clean-target.sh --all       # the whole target/ tree
#   ./scripts/clean-target.sh --dry-run   # print sizes, delete nothing
#
# The installed AppImage lives outside the build tree and is never touched.
# ---------------------------------------------------------------------------
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST="$ROOT/src-tauri/Cargo.toml"
TARGET="$ROOT/src-tauri/target"

ALL=0
DRY_RUN=0

usage() {
  sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
}

for arg in "$@"; do
  case "$arg" in
    --all) ALL=1 ;;
    --dry-run) DRY_RUN=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; usage >&2; exit 2 ;;
  esac
done

if [ ! -d "$TARGET" ]; then
  echo "No build tree at $TARGET — nothing to clean."
  exit 0
fi

size_kb() {
  du -sk "$1" 2>/dev/null | cut -f1
}

size_human() {
  du -sh "$1" 2>/dev/null | cut -f1
}

echo "Build tree: $TARGET"
printf '  %-7s %s\n' "total" "$(size_human "$TARGET")"
for profile in debug release; do
  if [ -d "$TARGET/$profile" ]; then
    printf '  %-7s %s\n' "$profile" "$(size_human "$TARGET/$profile")"
  fi
done

if [ "$DRY_RUN" -eq 1 ]; then
  echo "Dry run · nothing deleted."
  exit 0
fi

before="$(size_kb "$TARGET")"

if [ "$ALL" -eq 1 ]; then
  echo "Removing the whole build tree (debug, release and bundles)…"
  cargo clean --manifest-path "$MANIFEST"
else
  echo "Removing debug, clippy and test artifacts (release is kept)…"
  cargo clean --profile dev --manifest-path "$MANIFEST"
fi

after=0
if [ -d "$TARGET" ]; then
  after="$(size_kb "$TARGET")"
fi

awk -v kb="$((before - after))" 'BEGIN { printf "Freed %.1f GiB\n", kb / 1048576 }'
if [ -d "$TARGET" ]; then
  echo "Remaining: $(size_human "$TARGET")"
else
  echo "Remaining: 0"
fi
