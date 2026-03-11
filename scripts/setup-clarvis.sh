#!/usr/bin/env bash
# claw3d onboarding for Clarvis AI distribution.
#
# Sourced by clarvis-ai/setup.sh after OpenClaw's own onboarding.
# Expects these variables from the caller:
#   ENV_FILE    — path to .env file
#   CONFIG_DIR  — path to config dir (~/.clarvis)
#   SCRIPT_DIR  — clarvis-ai repo root
#
# Handles:
#   - Capabilities selection (AI, search, slice/print)
#   - Provider selection (FAL, CuraEngine, Moonraker, Thingiverse)
#   - API keys for selected providers
#   - Skill building + installation
#   - openclaw.json claw3d-specific config

# ── UI helpers (may already be defined by caller) ─────────────────
section() { echo ""; echo "▸ $1"; echo ""; }
step()    { echo "  $1"; }
dim()     { echo "  $1"; }
is_interactive() { [[ -t 0 ]]; }

upsert_env() {
  local key="$1" val="$2"
  [[ -z "$key" ]] && return
  [[ ! -f "$ENV_FILE" ]] && touch "$ENV_FILE"
  if grep -q "^${key}=" "$ENV_FILE" 2>/dev/null; then
    grep -v "^${key}=" "$ENV_FILE" > "${ENV_FILE}.tmp" || true
    mv "${ENV_FILE}.tmp" "$ENV_FILE"
  fi
  printf '%s=%s\n' "$key" "$val" >> "$ENV_FILE"
}

# ── Capabilities ──────────────────────────────────────────────────
section "claw3d Capabilities"

WANT_AI_FORGER=false
WANT_PRINTING=false
WANT_DIRECTORY=false

if is_interactive; then
  echo "Which capabilities do you want? (select one or more, comma-separated)"
  echo ""
  echo "  1) All — Full workflow (AI, search, slice, print)"
  echo "  2) AI model creation — Convert images/text to 3D, edit 3D models (FAL)"
  echo "  3) Slice & print     — Slice models, control printers (Moonraker)"
  echo "  4) Model search      — Search Thingiverse for 3D models"
  echo ""
  printf "  Choice(s) [1]: "
  read -r raw_choice
  raw_choice="${raw_choice:-1}"

  for n in $(echo "$raw_choice" | tr ',' ' '); do
    n="${n//[^0-9]/}"
    [[ -z "$n" ]] && continue
    case "$n" in
      1) WANT_AI_FORGER=true; WANT_PRINTING=true; WANT_DIRECTORY=true; break ;;
      2) WANT_AI_FORGER=true ;;
      3) WANT_PRINTING=true ;;
      4) WANT_DIRECTORY=true ;;
      *) dim "($n invalid — skipped)" ;;
    esac
  done
fi

# Default to all if nothing selected
if [[ "$WANT_AI_FORGER" != "true" && "$WANT_PRINTING" != "true" && "$WANT_DIRECTORY" != "true" ]]; then
  WANT_AI_FORGER=true; WANT_PRINTING=true; WANT_DIRECTORY=true
fi

SKILLS_SUMMARY=""
[[ "$WANT_AI_FORGER" == "true" ]] && SKILLS_SUMMARY="${SKILLS_SUMMARY:+$SKILLS_SUMMARY, }AI creation"
[[ "$WANT_DIRECTORY" == "true" ]] && SKILLS_SUMMARY="${SKILLS_SUMMARY:+$SKILLS_SUMMARY, }model search"
[[ "$WANT_PRINTING" == "true" ]] && SKILLS_SUMMARY="${SKILLS_SUMMARY:+$SKILLS_SUMMARY, }slice & print"
step "Selected: $SKILLS_SUMMARY"

# ── AI Provider ───────────────────────────────────────────────────
AI_PROVIDER="fal"
if [[ "$WANT_AI_FORGER" == "true" ]] && is_interactive; then
  section "AI Provider"
  echo "Which provider for AI model creation (image/text → 3D)?"
  echo ""
  echo "  1) FAL.ai — recommended (requires API key from fal.ai/dashboard)"
  echo "  2) Replicate (coming soon)"
  echo "  3) Local (coming soon)"
  echo ""
  printf "  Choice [1]: "
  read -r choice
  choice="${choice:-1}"
  case "$choice" in
    2) AI_PROVIDER="replicate" ;;
    3) dim "Local is coming soon — using FAL for now"; AI_PROVIDER="fal" ;;
    *) AI_PROVIDER="fal" ;;
  esac
  step "AI provider: $AI_PROVIDER"
fi

# ── Slicer ────────────────────────────────────────────────────────
SLICER_MODE="local"
if [[ "$WANT_PRINTING" == "true" ]] && is_interactive; then
  section "Slicing"
  echo "How do you want to slice 3D models?"
  echo ""
  echo "  1) Local slicer (in container) — CuraEngine, recommended"
  echo "  2) Cloud slicer (coming soon)"
  echo ""
  printf "  Choice [1]: "
  read -r choice
  choice="${choice:-1}"
  case "$choice" in
    2) dim "Cloud slicer coming soon — using local for now"; SLICER_MODE="local" ;;
    *) SLICER_MODE="local" ;;
  esac
  step "Slicer: $SLICER_MODE"
fi

# ── Printer backend ──────────────────────────────────────────────
PRINTER_BACKEND="moonraker"
if [[ "$WANT_PRINTING" == "true" ]] && is_interactive; then
  section "Printer backend"
  echo "Which protocol for 3D printer control?"
  echo ""
  echo "  1) Moonraker — Klipper/Fluidd/Mainsail"
  echo "  2) PrusaLink (coming soon)"
  echo ""
  printf "  Choice [1]: "
  read -r choice
  choice="${choice:-1}"
  case "$choice" in
    2) dim "PrusaLink coming soon — using Moonraker for now"; PRINTER_BACKEND="moonraker" ;;
    *) PRINTER_BACKEND="moonraker" ;;
  esac
  step "Printer backend: $PRINTER_BACKEND"
fi

# ── Directory provider ───────────────────────────────────────────
DIRECTORY_PROVIDER="thingiverse"
if [[ "$WANT_DIRECTORY" == "true" ]] && is_interactive; then
  section "3D model search — provider"
  echo "Which provider for searching 3D models?"
  echo ""
  echo "  1) Thingiverse — free App Token (thingiverse.com/apps/create)"
  echo "  2) Printables, Sketchfab (coming soon)"
  echo ""
  printf "  Choice [1]: "
  read -r choice
  choice="${choice:-1}"
  case "$choice" in
    2) dim "More libraries coming soon — using Thingiverse for now"; DIRECTORY_PROVIDER="thingiverse" ;;
    *) DIRECTORY_PROVIDER="thingiverse" ;;
  esac
  step "Search library: $DIRECTORY_PROVIDER"
fi

# ── AI Agent ─────────────────────────────────────────────────────
section "AI Agent (multimodal brain)"
if is_interactive; then
  echo "claw3d uses a multimodal AI agent for intent analysis, image"
  echo "understanding, and video processing."
  echo ""
  echo "  1) Gemini 2.5 Flash — recommended (free tier at aistudio.google.com/apikey)"
  echo ""
  printf "  Choice [1]: "
  read -r agent_choice
  agent_choice="${agent_choice:-1}"
  dim "Agent model: Gemini 2.5 Flash"
fi

# ── API keys for selected providers ──────────────────────────────
section "API keys for selected providers"

# Google API key (always needed)
if is_interactive; then
  echo "Get a free Google API key at: https://aistudio.google.com/apikey"
  echo "This key powers the AI agent brain AND image/video analysis."
  echo ""
  printf "  Google API Key (or Enter to add to .env later): "
  read -r GOOGLE_API_KEY
  echo ""
fi

# AI provider key
if [[ "$WANT_AI_FORGER" == "true" && "$AI_PROVIDER" == "fal" ]] && is_interactive; then
  echo "You selected FAL.ai for AI model creation."
  echo "Get your API key at: https://fal.ai/dashboard/keys"
  echo ""
  printf "  FAL API Key (or Enter to skip): "
  read -r FAL_API_KEY
  echo ""
fi

if [[ "$WANT_AI_FORGER" == "true" && "$AI_PROVIDER" == "replicate" ]] && is_interactive; then
  echo "You selected Replicate for AI model creation."
  echo "Get your token at: https://replicate.com/account/api-tokens"
  echo ""
  printf "  Replicate API Token (or Enter to skip): "
  read -r REPLICATE_API_TOKEN
  echo ""
fi

# Directory provider key
if [[ "$WANT_DIRECTORY" == "true" && "$DIRECTORY_PROVIDER" == "thingiverse" ]] && is_interactive; then
  echo "You selected Thingiverse for 3D model search."
  echo "Get a free App Token at: https://www.thingiverse.com/apps/create"
  echo ""
  printf "  Thingiverse App Token (or Enter to skip): "
  read -r THINGIVERSE_ACCESS_TOKEN
  echo ""
fi

# ── Write .env ───────────────────────────────────────────────────
section "Configuring .env"

# Trim whitespace from all tokens
for var in GOOGLE_API_KEY FAL_API_KEY REPLICATE_API_TOKEN THINGIVERSE_ACCESS_TOKEN; do
  val="${!var:-}"
  val="${val#"${val%%[![:space:]]*}"}"
  val="${val%"${val##*[![:space:]]}"}"
  declare "$var=$val"
done

upsert_env "OPENCLAW_IMAGE" "clarvis:latest"
upsert_env "OPENCLAW_GATEWAY_BIND" "lan"
upsert_env "CLAW3D_PROVIDER" "$AI_PROVIDER"
upsert_env "CLAW3D_DIRECTORY_PROVIDERS" "$DIRECTORY_PROVIDER"
[[ -n "${GOOGLE_API_KEY:-}" ]]           && upsert_env "GOOGLE_API_KEY" "$GOOGLE_API_KEY"
[[ -n "${FAL_API_KEY:-}" ]]              && upsert_env "FAL_API_KEY" "$FAL_API_KEY"
[[ -n "${REPLICATE_API_TOKEN:-}" ]]      && upsert_env "REPLICATE_API_TOKEN" "$REPLICATE_API_TOKEN"
[[ -n "${THINGIVERSE_ACCESS_TOKEN:-}" ]] && upsert_env "THINGIVERSE_ACCESS_TOKEN" "$THINGIVERSE_ACCESS_TOKEN"

# Show what was configured
[[ -n "${GOOGLE_API_KEY:-}" ]]           && step "GOOGLE_API_KEY set (agent + image/video analysis)" || dim "GOOGLE_API_KEY not set — add to .env later (required)"
[[ -n "${FAL_API_KEY:-}" ]]              && step "FAL_API_KEY set"
[[ -n "${REPLICATE_API_TOKEN:-}" ]]      && step "REPLICATE_API_TOKEN set"
[[ -n "${THINGIVERSE_ACCESS_TOKEN:-}" ]] && step "THINGIVERSE_ACCESS_TOKEN set"

# ── Build skill ──────────────────────────────────────────────────
section "Building skill"

mkdir -p "$CONFIG_DIR/workspace/skills"

CLAW3D_SKILL_DIR="$SCRIPT_DIR/claw3d-skill"
if [[ -f "$CLAW3D_SKILL_DIR/scripts/build-skill.sh" ]]; then
  CLAW3D_MODULES=""
  [[ "$WANT_AI_FORGER" == "true" ]] && CLAW3D_MODULES="${CLAW3D_MODULES:+$CLAW3D_MODULES,}ai-forger"
  [[ "$WANT_DIRECTORY" == "true" ]] && CLAW3D_MODULES="${CLAW3D_MODULES:+$CLAW3D_MODULES,}directory"
  [[ "$WANT_PRINTING" == "true" ]] && CLAW3D_MODULES="${CLAW3D_MODULES:+$CLAW3D_MODULES,}slicing,printing"
  CLAW3D_MODULES="${CLAW3D_MODULES:-slicing,printing}"
  export CLAW3D_MODULES

  (cd "$CLAW3D_SKILL_DIR" && ./scripts/build-skill.sh)
  dim "Modules: $CLAW3D_MODULES"
else
  echo "  Warning: build-skill.sh not found — using pre-built SKILL.md" >&2
fi

# Copy skill to workspace
rm -rf "$CONFIG_DIR/workspace/skills/claw3d"
cp -r "$CLAW3D_SKILL_DIR" "$CONFIG_DIR/workspace/skills/claw3d"
step "Skill installed to $CONFIG_DIR/workspace/skills/claw3d"

# ── Configure openclaw.json (claw3d-specific layer) ──────────────
section "Configuring agent model"

OPENCLAW_CONFIG="$CONFIG_DIR/openclaw.json"

if command -v python3 >/dev/null 2>&1 && [[ -f "$OPENCLAW_CONFIG" ]]; then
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

# Auth profile for Google API key
auth = cfg.setdefault("auth", {})
profiles = auth.setdefault("profiles", {})
if "google:default" not in profiles:
    profiles["google:default"] = {"provider": "google", "mode": "api_key"}
    changed = True

# Workspace path (Docker mount)
if defaults.get("workspace") != "/home/node/.openclaw/workspace":
    defaults["workspace"] = "/home/node/.openclaw/workspace"
    changed = True

# Skills dir
skills = cfg.setdefault("skills", {})
load = skills.setdefault("load", {})
extra_dirs = load.setdefault("extraDirs", [])
if "/home/node/.openclaw/workspace/skills" not in extra_dirs:
    extra_dirs.append("/home/node/.openclaw/workspace/skills")
    changed = True

# Media limits (50MB video, 20MB image)
tools = cfg.setdefault("tools", {})
media = tools.setdefault("media", {})
video = media.setdefault("video", {})
if video.get("maxBytes") != 52428800:
    video["maxBytes"] = 52428800
    changed = True
image = media.setdefault("image", {})
if image.get("maxBytes") != 20971520:
    image["maxBytes"] = 20971520
    changed = True

# Control UI allowed origins (required when gateway binds to LAN in Docker)
gw = cfg.setdefault("gateway", {})
cui = gw.setdefault("controlUi", {})
required_origins = ["http://localhost:18789", "http://127.0.0.1:18789"]
existing = cui.get("allowedOrigins", [])
if not all(o in existing for o in required_origins):
    cui["allowedOrigins"] = list(set(existing + required_origins))
    changed = True

# DM/group policy: open access for personal use (no pairing required)
channels = cfg.get("channels", {})
for ch_name, ch_cfg in channels.items():
    if isinstance(ch_cfg, dict):
        if ch_cfg.get("dmPolicy") != "open":
            ch_cfg["dmPolicy"] = "open"
            changed = True
        if ch_cfg.get("allowFrom") != ["*"]:
            ch_cfg["allowFrom"] = ["*"]
            changed = True
        if ch_cfg.get("groupPolicy") != "open":
            ch_cfg["groupPolicy"] = "open"
            changed = True
        if ch_cfg.get("groupAllowFrom") != ["*"]:
            ch_cfg["groupAllowFrom"] = ["*"]
            changed = True

if changed:
    with open(config_path, "w") as f:
        json.dump(cfg, f, indent=2)
    print("  Updated openclaw.json: agent=google/gemini-2.5-flash, auth, workspace, skills, media")
else:
    print("  openclaw.json already configured")
PYEOF
else
  dim "Skipped — openclaw.json will be configured on first start"
fi

# ── Summary ──────────────────────────────────────────────────────
echo ""
INSTALL_SUMMARY="Installed:"
[[ "$WANT_AI_FORGER" == "true" ]] && INSTALL_SUMMARY="$INSTALL_SUMMARY AI=$AI_PROVIDER"
[[ "$WANT_PRINTING" == "true" ]] && INSTALL_SUMMARY="$INSTALL_SUMMARY | Slicer=$SLICER_MODE | Printer=$PRINTER_BACKEND"
[[ "$WANT_DIRECTORY" == "true" ]] && INSTALL_SUMMARY="$INSTALL_SUMMARY | Directory=$DIRECTORY_PROVIDER"
step "$INSTALL_SUMMARY"

if [[ "$WANT_PRINTING" == "true" ]]; then
  dim "Add printers when ready: claw3d printer add --backend $PRINTER_BACKEND --host <printer-ip>"
fi
