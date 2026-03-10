# claw3d Skill Not Showing on /skills Page

## Investigation Summary

**What happens:**
- The claw3d skill **is** installed at `~/.openclaw/workspace/skills/claw3d/`
- The container correctly sees it at `/home/node/.openclaw/workspace/skills/claw3d/`
- Config has `agents.defaults.workspace: "/home/node/.openclaw/workspace"`
- Yet `skills list` shows **only** bundled skills (50+) — no workspace skills at all

**Root cause:** OpenClaw's workspace skill loading is not discovering the claw3d skill for an unknown reason (load order, pi-coding-agent behavior, or path resolution edge case). The workspace dir and skill files are correct.

## Fix: Add Workspace Skills as Extra Dir

Force-load the workspace skills by adding them to `skills.load.extraDirs` in your OpenClaw config.

### Option A: Edit config via Control UI

1. Open the Control UI: http://127.0.0.1:18789
2. Go to **Config**
3. Under `skills.load.extraDirs`, add:
   ```
   /home/node/.openclaw/workspace/skills
   ```
   (or `~/.openclaw/workspace/skills` — both resolve correctly inside the container)
4. Save and restart the gateway

### Option B: Edit config manually

```bash
# Backup first
cp ~/.openclaw/openclaw.json ~/.openclaw/openclaw.json.bak

# Add extraDirs (requires jq)
jq '.skills.load.extraDirs = ["/home/node/.openclaw/workspace/skills"]' ~/.openclaw/openclaw.json > ~/.openclaw/openclaw.json.tmp
mv ~/.openclaw/openclaw.json.tmp ~/.openclaw/openclaw.json

# Restart gateway
cd openclaw-base
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml restart openclaw-gateway
```

### Option C: Merge with existing config

If `skills.load` already exists:

```bash
jq '.skills.load.extraDirs = ((.skills.load.extraDirs // []) + ["/home/node/.openclaw/workspace/skills"])' ~/.openclaw/openclaw.json > ~/.openclaw/openclaw.json.tmp
mv ~/.openclaw/openclaw.json.tmp ~/.openclaw/openclaw.json
```

## Verify

After restart:

```bash
docker exec openclaw-base-openclaw-gateway-1 node dist/index.js skills list 2>&1 | grep -i claw3d
```

You should see claw3d in the list. The /skills page will then show it.

## Optional: Remove Stale Config Entry

Your config has `skills.entries.3dclaw` (likely a typo or old entry). It doesn't block claw3d, but you can remove it:

```bash
jq 'del(.skills.entries["3dclaw"])' ~/.openclaw/openclaw.json > ~/.openclaw/openclaw.json.tmp
mv ~/.openclaw/openclaw.json.tmp ~/.openclaw/openclaw.json
```
