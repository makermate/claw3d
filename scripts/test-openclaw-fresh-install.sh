#!/usr/bin/env bash
# Full cleanup + fresh install of claw3d for OpenClaw Docker.
#
# Usage:
#   cd claw3d
#   ./scripts/test-openclaw-fresh-install.sh [path-to-openclaw-base]
#
# Prerequisites:
#   - openclaw:local exists (run docker-setup.sh in openclaw-base first)
#   - API keys either already in .env or entered during interactive setup
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OPENCLAW_BASE="${1:-$REPO_ROOT/../openclaw-base}"

if [[ ! -d "$OPENCLAW_BASE" ]]; then
  echo "OpenClaw base not found at $OPENCLAW_BASE" >&2
  exit 1
fi

echo "=== Phase 1: Cleanup ==="
echo ""
"$REPO_ROOT/scripts/cleanup-openclaw-claw3d.sh" "$OPENCLAW_BASE"
echo ""

echo "=== Phase 2: Fresh install (interactive) ==="
echo ""
"$REPO_ROOT/scripts/setup-openclaw-docker.sh" "$OPENCLAW_BASE"
echo ""

echo "=== Phase 3: Sanity checks ==="
sleep 5
cd "$OPENCLAW_BASE"
echo "Containers:"
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml ps

echo ""
echo "claw3d CLI (in gateway):"
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml exec openclaw-gateway claw3d --help 2>/dev/null | head -15 || echo "  (exec may fail if container not ready yet)"

echo ""
echo "Slicer health:"
curl -s http://localhost:8000/health 2>/dev/null | head -3 || echo "  (curl to localhost:8000 - slicer may need a few more seconds)"

echo ""
echo "=== Done ==="
echo "Images: openclaw:claw3d, openclaw:slicer"
echo ""
echo "Verify API keys in $OPENCLAW_BASE/.env:"
echo "  GOOGLE_API_KEY (agent brain + analysis)"
echo "  FAL_API_KEY (3D generation)"
echo "  THINGIVERSE_ACCESS_TOKEN (model search)"
echo ""
echo "Create a profile: docker exec -it openclaw-gateway claw3d profile create --from-3mf <path> --name my_printer"
