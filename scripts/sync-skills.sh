#!/usr/bin/env bash
# Sync claw3d skill (unified) to OpenClaw workspace.
# Run after updating skill docs — no Docker rebuild needed.
#
# Usage:
#   cd claw3d
#   ./scripts/sync-skills.sh [workspace-dir] [modules]
#
# modules: ai-forger,directory,slicing,printing (default: all)
# Example: ./scripts/sync-skills.sh ~/.openclaw/workspace ai-forger,printing
#
# Default workspace: ~/.openclaw/workspace
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CLAW3D_SKILL_DIR="${CLAW3D_SKILL_DIR:-$REPO_ROOT/../claw3d-skill}"

case "${1:-}" in
  -h|--help)
    echo "Usage: ./scripts/sync-skills.sh [workspace-dir] [modules]"
    echo "  workspace-dir: default ~/.openclaw/workspace"
    echo "  modules: ai-forger,directory,slicing,printing (default: all)"
    echo "  Example: ./scripts/sync-skills.sh . ai-forger,printing"
    exit 0
    ;;
esac

WORKSPACE="${1:-${OPENCLAW_WORKSPACE_DIR:-$HOME/.openclaw/workspace}}"
MODULES_ARG="${2:-ai-forger,directory,slicing,printing}"

mkdir -p "$WORKSPACE/skills"

if [[ ! -d "$CLAW3D_SKILL_DIR" ]]; then
  echo "Error: claw3d skill not found at $CLAW3D_SKILL_DIR" >&2
  exit 1
fi

# Build unified skill with selected modules
CLAW3D_MODULES="$MODULES_ARG" "$CLAW3D_SKILL_DIR/scripts/build-skill.sh"

# Remove old skills (unified replaces them)
for old in 3d-ai-forger 3d-printing 3d-directory; do
  if [[ -d "$WORKSPACE/skills/$old" ]]; then
    rm -rf "$WORKSPACE/skills/$old"
    echo "Removed old skill: $old"
  fi
done

# Copy unified claw3d
rm -rf "$WORKSPACE/skills/claw3d"
cp -r "$CLAW3D_SKILL_DIR" "$WORKSPACE/skills/claw3d"
echo "Synced: claw3d (modules: $MODULES_ARG) -> $WORKSPACE/skills/claw3d"

echo ""
echo "Done. Restart gateway if skills are loaded at startup."
