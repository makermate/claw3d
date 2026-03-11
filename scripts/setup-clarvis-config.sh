#!/usr/bin/env bash
# Patch openclaw.json with claw3d-specific config.
# Sourced by clarvis-ai/setup.sh after the interactive setup.
# Expects: CONFIG_DIR from caller.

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

if changed:
    with open(config_path, "w") as f:
        json.dump(cfg, f, indent=2)
    print("  Updated openclaw.json: agent=google/gemini-2.5-flash, auth, workspace, skills, media")
else:
    print("  openclaw.json already configured")
PYEOF
else
  echo "  Skipped — openclaw.json will be configured on first start"
fi
