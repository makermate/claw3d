#!/usr/bin/env bash
# Full cleanup of claw3d from OpenClaw. Removes skills, compose override, images.
# Run this before a fresh install.
#
# Usage:
#   cd claw3d
#   ./scripts/cleanup-openclaw-claw3d.sh [path-to-openclaw-base]
#
# After cleanup, run ./scripts/setup-openclaw-docker.sh to reinstall.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OPENCLAW_BASE="${1:-$REPO_ROOT/../openclaw-base}"
WORKSPACE="${OPENCLAW_WORKSPACE_DIR:-$HOME/.openclaw/workspace}"

if [[ ! -d "$OPENCLAW_BASE" ]]; then
  echo "OpenClaw base not found at $OPENCLAW_BASE" >&2
  echo "Usage: ./scripts/cleanup-openclaw-claw3d.sh [path-to-openclaw-base]" >&2
  exit 1
fi

echo ""
echo "╭─────────────────────────────────────────────────────────╮"
echo "│  claw3d cleanup — remove 3D skills and claw3d stack      │"
echo "╰─────────────────────────────────────────────────────────╯"
echo ""

# Stop containers
echo "▸ Stopping containers..."
cd "$OPENCLAW_BASE"
if [[ -f docker-compose.claw3d.yml ]]; then
  docker compose -f docker-compose.yml -f docker-compose.claw3d.yml down --remove-orphans 2>/dev/null || true
else
  docker compose down --remove-orphans 2>/dev/null || true
fi
echo "  Stopped."

# Remove 3D skills from workspace (legacy + unified)
echo ""
echo "▸ Removing 3D skills from workspace..."
for skill in 3d-ai-forger 3d-printing 3d-directory claw3d; do
  if [[ -d "$WORKSPACE/skills/$skill" ]]; then
    rm -rf "$WORKSPACE/skills/$skill"
    echo "  Removed: $skill"
  fi
done
echo "  Workspace: $WORKSPACE/skills"

# Remove claw3d override and slicer from openclaw-base
echo ""
echo "▸ Removing claw3d override..."
rm -f "$OPENCLAW_BASE/docker-compose.claw3d.yml"
echo "  Removed docker-compose.claw3d.yml"

rm -rf "$OPENCLAW_BASE/curaengine-slicer-api"
echo "  Removed curaengine-slicer-api"

# Reset .env (remove claw3d-specific entries, reset image)
ENV_FILE="$OPENCLAW_BASE/.env"
if [[ -f "$ENV_FILE" ]]; then
  echo ""
  echo "▸ Resetting .env..."
  for key in OPENCLAW_IMAGE GOOGLE_API_KEY FAL_API_KEY REPLICATE_API_TOKEN THINGIVERSE_ACCESS_TOKEN CLAW3D_DIRECTORY_PROVIDERS; do
    if grep -q "^${key}=" "$ENV_FILE" 2>/dev/null; then
      grep -v "^${key}=" "$ENV_FILE" > "${ENV_FILE}.tmp" || true
      mv "${ENV_FILE}.tmp" "$ENV_FILE"
      echo "  Removed: $key"
    fi
  done
  # Set back to base image
  echo "OPENCLAW_IMAGE=openclaw:local" >> "$ENV_FILE"
  echo "  Set OPENCLAW_IMAGE=openclaw:local"
fi

# Remove claw3d images (optional — forces full rebuild on next setup)
echo ""
echo "▸ Removing claw3d/slicer images (forces rebuild)..."
docker rmi openclaw:claw3d openclaw:slicer 2>/dev/null || true
echo "  Done."

# OpenClaw config dir (Telegram, channels, etc. live here — we only remove claw3d-related parts)
OPENCLAW_CONFIG="${OPENCLAW_CONFIG_DIR:-$HOME/.openclaw}"
CONFIG_JSON="$OPENCLAW_CONFIG/openclaw.json"

# Remove claw3d persistent config (printers, profiles, AI provider)
echo ""
echo "▸ Removing claw3d config (printers, profiles)..."
if [[ -d "$OPENCLAW_CONFIG/claw3d" ]]; then
  rm -rf "$OPENCLAW_CONFIG/claw3d"
  echo "  Removed $OPENCLAW_CONFIG/claw3d"
fi
# Also ~/.config/claw3d if used outside Docker
if [[ -d "$HOME/.config/claw3d" ]]; then
  rm -rf "$HOME/.config/claw3d"
  echo "  Removed $HOME/.config/claw3d"
fi

# Remove claw3d skill entries from OpenClaw config (apiKeys, etc.)
if [[ -f "$CONFIG_JSON" ]] && command -v jq >/dev/null 2>&1; then
  if jq -e 'del(.skills.entries["claw3d"], .skills.entries["3d-ai-forger"], .skills.entries["3d-printing"], .skills.entries["3d-directory"])' "$CONFIG_JSON" > "${CONFIG_JSON}.tmp" 2>/dev/null; then
    mv "${CONFIG_JSON}.tmp" "$CONFIG_JSON"
    echo "  Removed claw3d skill entries from openclaw.json"
  fi
elif [[ -f "$CONFIG_JSON" ]]; then
  echo "  (Install jq to auto-remove skill entries from openclaw.json; or edit manually)"
fi

# Clear conversation memory (session transcripts) — stops AI from "remembering" 3D context
echo ""
echo "▸ Clearing conversation memory (session transcripts)..."
SESSIONS_DIR="$OPENCLAW_CONFIG/agents/main/sessions"
if [[ -d "$SESSIONS_DIR" ]]; then
  count=0
  for f in "$SESSIONS_DIR"/*.jsonl; do
    [[ -f "$f" ]] || continue
    rm -f "$f"
    ((count++)) || true
  done
  if [[ $count -gt 0 ]]; then
    echo "  Removed $count session transcript(s)"
  fi
  # Reset sessions store so no stale session keys
  if [[ -f "$SESSIONS_DIR/sessions.json" ]]; then
    echo "{}" > "$SESSIONS_DIR/sessions.json"
    echo "  Reset sessions.json"
  fi
fi

# Clear workspace memory (MEMORY.md, memory/*.md) — persistent notes the AI recalls
echo ""
echo "▸ Clearing workspace memory..."
if [[ -f "$WORKSPACE/MEMORY.md" ]]; then
  rm -f "$WORKSPACE/MEMORY.md"
  echo "  Removed MEMORY.md"
fi
if [[ -d "$WORKSPACE/memory" ]]; then
  rm -rf "$WORKSPACE/memory"
  echo "  Removed memory/"
fi

echo ""
echo "=== Cleanup complete ==="
echo ""
echo "To reinstall from scratch:"
echo "  cd claw3d"
echo "  ./scripts/setup-openclaw-docker.sh $OPENCLAW_BASE"
echo ""
