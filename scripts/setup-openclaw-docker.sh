#!/usr/bin/env bash
# Setup claw3d for OpenClaw Docker. Run from claw3d repo root.
#
# Fully interactive: asks which capabilities, which providers, then the
# respective API keys for each chosen provider.
#
# Prerequisites: OpenClaw installed and docker-setup.sh already run (openclaw:local exists).
#
# Usage:
#   cd claw3d
#   ./scripts/setup-openclaw-docker.sh [path-to-openclaw-base]
#
# The script will prompt for:
#   1. Capabilities (AI, search, slice/print)
#   2. AI provider (FAL) → then FAL API key
#   3. Search library (Thingiverse) → then Thingiverse token
#   4. Slicer (local/cloud)
#   5. Printer backend (Moonraker)
#   6. Restart gateway
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# UI helpers
section() { echo ""; echo "▸ $1"; echo ""; }
step()   { echo "  $1"; }
dim()    { echo "  $1"; }

# Parse args: [path] only — no non-interactive flags; setup is always interactive
OPENCLAW_BASE=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      echo "Usage: ./scripts/setup-openclaw-docker.sh [path-to-openclaw-base]"
      echo ""
      echo "Interactive setup. Run from claw3d repo root."
      exit 0
      ;;
    -*)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
    *)
      OPENCLAW_BASE="$1"
      shift
      ;;
  esac
done
OPENCLAW_BASE="${OPENCLAW_BASE:-$REPO_ROOT/../openclaw-base}"

if [[ ! -d "$OPENCLAW_BASE" ]]; then
  echo "OpenClaw base not found at $OPENCLAW_BASE" >&2
  echo "Clone it: git clone https://github.com/openclaw/openclaw.git openclaw-base" >&2
  echo "Run docker-setup.sh there first, then run this script again." >&2
  exit 1
fi

if ! docker image inspect openclaw:local >/dev/null 2>&1; then
  echo "openclaw:local image not found. Run docker-setup.sh in $OPENCLAW_BASE first." >&2
  exit 1
fi

echo ""
echo "╭─────────────────────────────────────────────────────────╮"
echo "│  claw3d setup — 3D skills for OpenClaw                  │"
echo "╰─────────────────────────────────────────────────────────╯"

# --- Interactive mode: always prompt when stdin is a TTY ---
is_interactive() {
  [[ -t 0 ]]
}

# --- Skills: which claw3d modules to enable? (multi-select) ---
section "claw3d Capabilities"
if is_interactive; then
  echo "Which claw3d capabilities do you want? (select one or more, comma-separated)"
  echo ""
  echo "  1) All — Full workflow (AI, search, slice, print)"
  echo "  2) AI model creation — Convert images/text to 3D, edit 3D models (FAL)"
  echo "  3) Slice & print     — Slice models, control printers (Moonraker)"
  echo "  4) Model search     — Search Thingiverse for 3D models"
  echo ""
  printf "  Choice(s) [1]: "
  read -r raw_choice
  raw_choice="${raw_choice:-1}"
  # Parse comma/space-separated numbers (e.g. "2,4" or "2 3")
  SKILLS_CHOICE=""
  for n in $(echo "$raw_choice" | tr ',' ' '); do
    n="${n//[^0-9]/}"
    [[ -z "$n" ]] && continue
    if [[ "$n" == "1" ]]; then
      SKILLS_CHOICE="all"
      break
    fi
    case "$n" in
      2) SKILLS_CHOICE="${SKILLS_CHOICE:+$SKILLS_CHOICE,}ai-forger" ;;
      3) SKILLS_CHOICE="${SKILLS_CHOICE:+$SKILLS_CHOICE,}printing" ;;
      4) SKILLS_CHOICE="${SKILLS_CHOICE:+$SKILLS_CHOICE,}directory" ;;
      *) dim "  ($n invalid — skipped)" ;;
    esac
  done
  SKILLS_CHOICE="${SKILLS_CHOICE:-all}"
fi
SKILLS_CHOICE="${SKILLS_CHOICE:-all}"
[[ "$SKILLS_CHOICE" == "both" ]] && SKILLS_CHOICE="all"  # backward compat

# Resolve "all" to explicit list (extend when adding skills)
WANT_AI_FORGER=false
WANT_PRINTING=false
WANT_DIRECTORY=false
if [[ "$SKILLS_CHOICE" == "all" ]]; then
  WANT_AI_FORGER=true
  WANT_PRINTING=true
  WANT_DIRECTORY=true
else
  [[ "$SKILLS_CHOICE" == *"ai-forger"* ]] && WANT_AI_FORGER=true
  [[ "$SKILLS_CHOICE" == *"printing"* ]] && WANT_PRINTING=true
  [[ "$SKILLS_CHOICE" == *"directory"* ]] && WANT_DIRECTORY=true
fi

# Validate: at least one skill
if [[ "$WANT_AI_FORGER" != "true" && "$WANT_PRINTING" != "true" && "$WANT_DIRECTORY" != "true" ]]; then
  echo "Error: Select at least one skill (1=All, 2=ai-forger, 3=printing, 4=directory)" >&2
  exit 1
fi
step "Skills: $SKILLS_CHOICE"

# --- AI provider: only if ai-forger enabled ---
section "AI Provider"
if [[ "$WANT_AI_FORGER" == "true" ]] && is_interactive; then
  echo "Which provider do you want for AI model creation (image/text → 3D)?"
  echo ""
  echo "  1) FAL.ai — recommended (requires API key from fal.ai/dashboard)"
  echo "  2) Replicate (coming soon)"
  echo "  3) Local (coming soon)"
  echo ""
  printf "  Choice [1]: "
  read -r choice
  choice="${choice:-1}"
  if [[ "$choice" == "2" ]]; then
    AI_PROVIDER="replicate"
  elif [[ "$choice" == "3" ]]; then
    dim "Local is coming soon — using FAL for now"
    AI_PROVIDER="fal"
  else
    AI_PROVIDER="fal"
  fi
fi
AI_PROVIDER="${AI_PROVIDER:-fal}"
if [[ "$WANT_AI_FORGER" == "true" ]]; then
  if [[ "$AI_PROVIDER" != "fal" && "$AI_PROVIDER" != "replicate" ]]; then
    echo "Error: AI_PROVIDER must be 'fal' or 'replicate'" >&2
    exit 1
  fi
  step "AI provider: $AI_PROVIDER"
fi

# --- Slicer mode: only if slice/print enabled ---
section "Slicing"
if [[ "$WANT_PRINTING" == "true" ]] && is_interactive; then
  echo "How do you want to slice 3D models?"
  echo ""
  echo "  1) Local slicer (in container) — CuraEngine, recommended"
  echo "  2) Cloud slicer (coming soon)"
  echo ""
  printf "  Choice [1]: "
  read -r choice
  choice="${choice:-1}"
  if [[ "$choice" == "2" ]]; then
    SLICER_MODE="cloud"
  else
    SLICER_MODE="local"
  fi
fi
SLICER_MODE="${SLICER_MODE:-local}"
if [[ "$WANT_PRINTING" == "true" ]]; then
  if [[ "$SLICER_MODE" != "local" && "$SLICER_MODE" != "cloud" ]]; then
    echo "Error: SLICER_MODE must be 'local' or 'cloud'" >&2
    exit 1
  fi
  step "Slicer: $SLICER_MODE"
fi

# --- Printer backend: only if slice/print enabled ---
section "Printer backend"
if [[ "$WANT_PRINTING" == "true" ]] && is_interactive; then
  echo "Which protocol for 3D printer control?"
  echo ""
  echo "  1) Moonraker — Klipper/Fluidd/Mainsail"
  echo "  2) PrusaLink (coming soon)"
  echo ""
  printf "  Choice [1]: "
  read -r choice
  choice="${choice:-1}"
  if [[ "$choice" == "2" ]]; then
    PRINTER_BACKEND="prusalink"
  else
    PRINTER_BACKEND="moonraker"
  fi
fi
PRINTER_BACKEND="${PRINTER_BACKEND:-moonraker}"
if [[ "$WANT_PRINTING" == "true" ]]; then
  if [[ "$PRINTER_BACKEND" != "moonraker" && "$PRINTER_BACKEND" != "prusalink" ]]; then
    echo "Error: PRINTER_BACKEND must be 'moonraker' or 'prusalink'" >&2
    exit 1
  fi
  step "Printer backend: $PRINTER_BACKEND"
fi

# --- 3D directory library (only if model search enabled) ---
if [[ "$WANT_DIRECTORY" == "true" ]] && is_interactive; then
  section "3D model search — provider"
  echo "Which provider do you want for searching 3D models?"
  echo ""
  echo "  1) Thingiverse — free App Token (requires token from thingiverse.com/apps/create)"
  echo "  2) Printables, Sketchfab (coming soon)"
  echo ""
  printf "  Choice [1]: "
  read -r choice
  choice="${choice:-1}"
  if [[ "$choice" == "2" ]]; then
    dim "More libraries coming soon — using Thingiverse for now"
    DIRECTORY_PROVIDER="thingiverse"
  else
    DIRECTORY_PROVIDER="thingiverse"
  fi
  step "Default search library: $DIRECTORY_PROVIDER"
fi
DIRECTORY_PROVIDER="${DIRECTORY_PROVIDER:-thingiverse}"

# --- Multimodal agent: Gemini 2.5 Flash (required) ---
section "AI Agent (multimodal brain)"
if is_interactive; then
  echo "claw3d uses a multimodal AI agent for intent analysis, image understanding,"
  echo "and video processing. The agent also powers the conversational interface."
  echo ""
  echo "  1) Gemini 2.5 Flash — recommended (free tier at aistudio.google.com/apikey)"
  echo ""
  printf "  Choice [1]: "
  read -r agent_choice
  agent_choice="${agent_choice:-1}"
  dim "Agent model: Gemini 2.5 Flash"
  echo ""
  echo "Get a free API key at: https://aistudio.google.com/apikey"
  echo "This key is used for both the AI agent brain AND image/video analysis."
  echo ""
  printf "  Enter your Google API key (or press Enter to skip and add to .env later): "
  read -r GOOGLE_API_KEY
  echo ""
fi

# --- API keys: ask for each selected provider's key (interactive) ---
section "API keys for selected providers"
ENV_FILE="$OPENCLAW_BASE/.env"

# AI provider key (only if ai-forger + FAL selected)
if [[ "$WANT_AI_FORGER" == "true" && "$AI_PROVIDER" == "fal" ]] && [[ -t 0 ]]; then
  echo "You selected FAL.ai for AI model creation."
  echo "Get your API key at: https://fal.ai/dashboard/keys"
  echo ""
  printf "  Enter your FAL API key (or press Enter to skip and add to .env later): "
  read -r FAL_API_KEY
  echo ""
fi

# Replicate token (when/if Replicate is available)
if [[ "$WANT_AI_FORGER" == "true" && "$AI_PROVIDER" == "replicate" ]] && [[ -t 0 ]]; then
  echo "You selected Replicate for AI model creation."
  echo "Get your token at: https://replicate.com/account/api-tokens"
  echo ""
  printf "  Enter your Replicate API token (or press Enter to skip): "
  read -r REPLICATE_API_TOKEN
  echo ""
fi

# Directory provider key (only if directory + Thingiverse selected)
if [[ "$WANT_DIRECTORY" == "true" && "$DIRECTORY_PROVIDER" == "thingiverse" ]] && [[ -t 0 ]]; then
  echo "You selected Thingiverse for 3D model search."
  echo "Get a free App Token at: https://www.thingiverse.com/apps/create (create Web App, copy App Token)"
  echo ""
  printf "  Enter your Thingiverse App Token (or press Enter to skip and add to .env later): "
  read -r THINGIVERSE_ACCESS_TOKEN
  echo ""
fi

# Upsert key=value in .env (create file if missing, update or append)
upsert_env() {
  local key="$1"
  local val="$2"
  [[ -z "$key" ]] && return
  [[ ! -f "$ENV_FILE" ]] && touch "$ENV_FILE"
  if grep -q "^${key}=" "$ENV_FILE" 2>/dev/null; then
    grep -v "^${key}=" "$ENV_FILE" > "${ENV_FILE}.tmp" || true
    mv "${ENV_FILE}.tmp" "$ENV_FILE"
  fi
  printf '%s=%s\n' "$key" "$val" >> "$ENV_FILE"
}

# --- Write .env ---
section "Configuring .env"
# Trim whitespace from tokens (handles paste/typo from any source)
GOOGLE_API_KEY="${GOOGLE_API_KEY#"${GOOGLE_API_KEY%%[![:space:]]*}"}"
GOOGLE_API_KEY="${GOOGLE_API_KEY%"${GOOGLE_API_KEY##*[![:space:]]}"}"
FAL_API_KEY="${FAL_API_KEY#"${FAL_API_KEY%%[![:space:]]*}"}"
FAL_API_KEY="${FAL_API_KEY%"${FAL_API_KEY##*[![:space:]]}"}"
THINGIVERSE_ACCESS_TOKEN="${THINGIVERSE_ACCESS_TOKEN#"${THINGIVERSE_ACCESS_TOKEN%%[![:space:]]*}"}"
THINGIVERSE_ACCESS_TOKEN="${THINGIVERSE_ACCESS_TOKEN%"${THINGIVERSE_ACCESS_TOKEN##*[![:space:]]}"}"

# Trim Replicate token too
REPLICATE_API_TOKEN="${REPLICATE_API_TOKEN#"${REPLICATE_API_TOKEN%%[![:space:]]*}"}"
REPLICATE_API_TOKEN="${REPLICATE_API_TOKEN%"${REPLICATE_API_TOKEN##*[![:space:]]}"}"

[[ ! -f "$ENV_FILE" ]] && touch "$ENV_FILE"
upsert_env "OPENCLAW_IMAGE" "openclaw:claw3d"
[[ -n "${GOOGLE_API_KEY:-}" ]] && upsert_env "GOOGLE_API_KEY" "$GOOGLE_API_KEY"
[[ -n "${FAL_API_KEY:-}" ]] && upsert_env "FAL_API_KEY" "$FAL_API_KEY"
[[ -n "${REPLICATE_API_TOKEN:-}" ]] && upsert_env "REPLICATE_API_TOKEN" "$REPLICATE_API_TOKEN"
[[ -n "${THINGIVERSE_ACCESS_TOKEN:-}" ]] && upsert_env "THINGIVERSE_ACCESS_TOKEN" "$THINGIVERSE_ACCESS_TOKEN"
if grep -q "^OPENCLAW_IMAGE=openclaw:claw3d" "$ENV_FILE" 2>/dev/null; then
  step "OPENCLAW_IMAGE=openclaw:claw3d"
fi
if [[ -n "${GOOGLE_API_KEY:-}" ]]; then
  step "GOOGLE_API_KEY set (agent + image/video analysis)"
else
  dim "GOOGLE_API_KEY not set — add to .env later (required for agent + analysis)"
fi
if [[ -n "${FAL_API_KEY:-}" ]]; then
  step "FAL_API_KEY set"
elif [[ "$WANT_AI_FORGER" == "true" && "$AI_PROVIDER" == "fal" ]]; then
  dim "FAL_API_KEY not set — add to .env later for 3d-ai-forger"
fi
if [[ -n "${THINGIVERSE_ACCESS_TOKEN:-}" ]]; then
  step "THINGIVERSE_ACCESS_TOKEN set"
elif [[ "$WANT_DIRECTORY" == "true" ]]; then
  dim "THINGIVERSE_ACCESS_TOKEN not set — add to .env or Control UI → Skills → 3d-directory"
fi

# --- Configure openclaw.json: agent model + auth ---
section "Configuring agent model"
OPENCLAW_CONFIG="${OPENCLAW_CONFIG_DIR:-$HOME/.openclaw}/openclaw.json"
if command -v python3 >/dev/null 2>&1; then
  python3 - "$OPENCLAW_CONFIG" <<'PYEOF'
import json, sys
config_path = sys.argv[1]
try:
    with open(config_path) as f:
        cfg = json.load(f)
except (FileNotFoundError, json.JSONDecodeError):
    cfg = {}

changed = False

# Set agent model to Gemini 2.5 Flash
agents = cfg.setdefault("agents", {})
defaults = agents.setdefault("defaults", {})
model = defaults.setdefault("model", {})
if model.get("primary") != "google/gemini-2.5-flash":
    model["primary"] = "google/gemini-2.5-flash"
    changed = True
models = defaults.setdefault("models", {})
if "google/gemini-2.5-flash" not in models:
    models["google/gemini-2.5-flash"] = {}
    changed = True

# Set auth profile for Google API key
auth = cfg.setdefault("auth", {})
profiles = auth.setdefault("profiles", {})
if "google:default" not in profiles:
    profiles["google:default"] = {"provider": "google", "mode": "api_key"}
    changed = True

# Set workspace path (Docker mount)
if defaults.get("workspace") != "/home/node/.openclaw/workspace":
    defaults["workspace"] = "/home/node/.openclaw/workspace"
    changed = True

# Ensure skills.load.extraDirs includes workspace skills
skills = cfg.setdefault("skills", {})
load = skills.setdefault("load", {})
extra_dirs = load.setdefault("extraDirs", [])
docker_skills_path = "/home/node/.openclaw/workspace/skills"
if docker_skills_path not in extra_dirs:
    extra_dirs.append(docker_skills_path)
    changed = True

# Set media limits (video up to 50MB for Telegram video support)
tools = cfg.setdefault("tools", {})
media = tools.setdefault("media", {})
video = media.setdefault("video", {})
if video.get("maxBytes") != 52428800:
    video["maxBytes"] = 52428800
    changed = True

if changed:
    with open(config_path, "w") as f:
        json.dump(cfg, f, indent=2)
    print("  Updated openclaw.json: agent=google/gemini-2.5-flash, auth, workspace, skills")
else:
    print("  openclaw.json already configured")
PYEOF
else
  dim "python3 not found — configure openclaw.json manually (set agents.defaults.model.primary to google/gemini-2.5-flash)"
fi

# --- Build & copy ---
section "Building"
step "Building openclaw:claw3d (adds claw3d CLI to gateway)"
# Use host platform so FROM openclaw:local works (local image is native arch, not on Docker Hub)
docker build -f "$REPO_ROOT/Dockerfile.claw3d" -t openclaw:claw3d "$REPO_ROOT"

# Build slicer only when 3d-printing + local
if [[ "$WANT_PRINTING" == "true" && "$SLICER_MODE" == "local" ]]; then
  echo ""
  step "Building openclaw:slicer (CuraEngine slicing API)"
  docker build --platform linux/amd64 -f "$REPO_ROOT/../curaengine-slicer-api/Dockerfile" -t openclaw:slicer "$REPO_ROOT/../curaengine-slicer-api"
fi

section "Copying files"
step "Building unified claw3d skill (modular)"
CLAW3D_SKILL_DIR="$(cd "$REPO_ROOT/.." && pwd)/claw3d-skill"
if [[ -d "$CLAW3D_SKILL_DIR" ]] && [[ -f "$CLAW3D_SKILL_DIR/scripts/build-skill.sh" ]]; then
  # Build skill with selected modules
  CLAW3D_MODULES=""
  [[ "$WANT_AI_FORGER" == "true" ]] && CLAW3D_MODULES="${CLAW3D_MODULES:+$CLAW3D_MODULES,}ai-forger"
  [[ "$WANT_DIRECTORY" == "true" ]] && CLAW3D_MODULES="${CLAW3D_MODULES:+$CLAW3D_MODULES,}directory"
  [[ "$WANT_PRINTING" == "true" ]] && CLAW3D_MODULES="${CLAW3D_MODULES:+$CLAW3D_MODULES,}slicing,printing"
  CLAW3D_MODULES="${CLAW3D_MODULES:-slicing,printing}"  # minimum: slicing+printing
  export CLAW3D_MODULES
  (cd "$CLAW3D_SKILL_DIR" && ./scripts/build-skill.sh)
  dim "Modules: $CLAW3D_MODULES"
else
  echo "  Warning: claw3d skill not found at $CLAW3D_SKILL_DIR — falling back to legacy skills" >&2
fi

step "Copying skills to workspace"
WORKSPACE="${OPENCLAW_WORKSPACE_DIR:-$HOME/.openclaw/workspace}"
mkdir -p "$WORKSPACE/skills"

SKILLS_ROOT="$(cd "$REPO_ROOT/.." && pwd)"
# Use unified claw3d skill when available
if [[ -d "$CLAW3D_SKILL_DIR" ]] && [[ -f "$CLAW3D_SKILL_DIR/SKILL.md" ]]; then
  rm -rf "$WORKSPACE/skills/claw3d"
  cp -r "$CLAW3D_SKILL_DIR" "$WORKSPACE/skills/"
  # Remove legacy skills (unified skill replaces them)
  for legacy in 3d-ai-forger 3d-printing 3d-directory; do
    rm -rf "$WORKSPACE/skills/$legacy"
  done
  dim "Copied: claw3d (unified)"
else
  # Fallback: legacy per-skill copy
  SKILLS_TO_COPY=()
  [[ "$WANT_AI_FORGER" == "true" ]] && SKILLS_TO_COPY+=(3d-ai-forger)
  [[ "$WANT_PRINTING" == "true" ]] && SKILLS_TO_COPY+=(3d-printing)
  [[ "$WANT_DIRECTORY" == "true" ]] && SKILLS_TO_COPY+=(3d-directory)
  for skill in "${SKILLS_TO_COPY[@]}"; do
    if [[ -d "$SKILLS_ROOT/$skill" ]]; then
      rm -rf "$WORKSPACE/skills/$skill"
      cp -r "$SKILLS_ROOT/$skill" "$WORKSPACE/skills/"
      dim "Copied: $skill"
    fi
  done
fi
dim "Skills at: $WORKSPACE/skills"

step "Copying docker-compose override to openclaw-base"
# ai-forger only: no slicer needed. printing + local: slicer container. printing + cloud: no slicer.
USE_LOCAL_SLICER=false
[[ "$WANT_PRINTING" == "true" && "$SLICER_MODE" == "local" ]] && USE_LOCAL_SLICER=true
if [[ "$USE_LOCAL_SLICER" == "true" ]]; then
  cp "$REPO_ROOT/docker-compose.claw3d.yml" "$OPENCLAW_BASE/"
  rm -rf "$OPENCLAW_BASE/curaengine-slicer-api"
  cp -r "$REPO_ROOT/../curaengine-slicer-api" "$OPENCLAW_BASE/"
  dim "Using local slicer (slicer container + curaengine-slicer-api)"
else
  cp "$REPO_ROOT/docker-compose.claw3d.cloud.yml" "$OPENCLAW_BASE/docker-compose.claw3d.yml"
  rm -rf "$OPENCLAW_BASE/curaengine-slicer-api"
  dim "Using cloud/minimal (no slicer container)"
fi

# --- Restart gateway? ---
section "Finish"
RESTART_NOW=""
if is_interactive; then
  printf "  Restart gateway now to apply changes? [Y/n]: "
  read -r restart_choice
  restart_choice="${restart_choice:-Y}"
  case "$restart_choice" in
    [Yy]|[Yy][Ee][Ss]) RESTART_NOW=1 ;;
  esac
fi

if [[ -n "$RESTART_NOW" ]]; then
  step "Restarting gateway (--force-recreate to use newly built image)..."
  (cd "$OPENCLAW_BASE" && docker compose -f docker-compose.yml -f docker-compose.claw3d.yml up -d --force-recreate)
  echo ""
  echo "  Done. Open Control UI at http://127.0.0.1:18789"
else
  echo "  To start manually:"
  echo ""
  dim "cd $OPENCLAW_BASE"
  dim "docker compose -f docker-compose.yml -f docker-compose.claw3d.yml up -d --force-recreate"
  echo ""
  if [[ "$WANT_AI_FORGER" == "true" && -z "${FAL_API_KEY:-}" ]]; then
    dim "Add FAL_API_KEY to .env, then restart gateway for 3d-ai-forger."
  fi
  if [[ "$WANT_PRINTING" == "true" ]]; then
    dim "Add printers when ready: claw3d printer add --backend $PRINTER_BACKEND --host <printer-ip>"
  fi
  if [[ "$WANT_DIRECTORY" == "true" && -z "${THINGIVERSE_ACCESS_TOKEN:-}" ]]; then
    dim "For claw3d search: add THINGIVERSE_ACCESS_TOKEN to .env or Control UI → Skills → 3d-directory"
  fi
fi

echo ""
SUMMARY="Installed: $SKILLS_CHOICE"
[[ "$WANT_AI_FORGER" == "true" ]] && SUMMARY="$SUMMARY | AI=$AI_PROVIDER"
[[ "$WANT_PRINTING" == "true" ]] && SUMMARY="$SUMMARY | Slicer=$SLICER_MODE | Printer=$PRINTER_BACKEND"
[[ "$WANT_DIRECTORY" == "true" ]] && SUMMARY="$SUMMARY | Directory=$DIRECTORY_PROVIDER"
step "$SUMMARY"
