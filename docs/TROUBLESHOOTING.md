# Troubleshooting: Bot Says "I Can't Convert Images to 3D"

If you asked the OpenClaw bot (e.g. via Telegram) to turn an image into a 3D model and it replied that it doesn't have that capability, the 3d-ai-forger skill is either not loaded or not eligible. Follow these checks.

## Quick Checklist

### 1. Use the claw3d Docker image

The base OpenClaw image does **not** include the claw3d CLI. You must run the claw3d image.

```bash
cd openclaw-base

# Use BOTH compose files so the claw3d image and env vars are used
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml up -d openclaw-gateway
```

Verify:

```bash
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml exec openclaw-gateway which claw3d
# Should print a path (e.g. /usr/local/bin/claw3d), not "not found"
```

### 2. Set FAL_API_KEY

You can set it in either place (both work):

**A. Control UI** — Open the Control UI, go to Skills, find 3d-ai-forger, and paste your FAL API key in the API key field. Stored in config.

**B. In .env** — Add to `openclaw-base/.env`:

```
FAL_API_KEY=your-fal-api-key
```

Get your key from [fal.ai/dashboard/keys](https://fal.ai/dashboard/keys). Restart the gateway after changes.

### 3. Skill is in the workspace

The 3d-ai-forger and 3d-printing skills must be in the workspace directory that the gateway uses:

```bash
ls ~/.openclaw/workspace/skills/3d-ai-forger/
ls ~/.openclaw/workspace/skills/3d-printing/
# Each should show SKILL.md, reference.md, examples.md
```

If missing, run the setup script:

```bash
cd claw3d
./scripts/setup-openclaw-docker.sh ../openclaw-base
```

### 4. Restart the gateway after changes

After changing `.env`, Control UI keys, or copying the skill:

```bash
cd openclaw-base
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml down
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml up -d openclaw-gateway
```

### 5. Check skill eligibility (CLI)

From the claw3d or openclaw-base directory, with the gateway running:

```bash
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml exec openclaw-cli openclaw skills check
```

Look for `3d-ai-forger` (and `3d-printing`) in the output. They should show as **eligible**. If they show missing requirements (e.g. `FAL_API_KEY`, `claw3d`), fix those first.

## Security: Is it safe to set API keys in the Control UI?

Yes. OpenClaw treats skill API keys as sensitive config:

- **Storage**: Keys are saved in the config file (e.g. `~/.openclaw/openclaw.json`) with the same file permissions as `.env`.
- **Redaction**: When config is sent to clients (e.g. for display), API keys are redacted — they are not shown in logs or UI responses.
- **Transmission**: If the Control UI is over HTTPS or localhost, the key is sent securely to the gateway.

Using the Control UI is as safe as putting the key in `.env`. Choose whichever is more convenient.

| Symptom | Cause | Fix |
|--------|-------|-----|
| Bot says "I don't have that capability" | 3d-ai-forger skill not in prompt | Check 1–4 above; skill must be eligible |
| Skill shows "missing: claw3d" | Using openclaw:local image | Use compose with docker-compose.claw3d.yml |
| Skill shows "missing: FAL_API_KEY" | API key not set | Set in Control UI or .env (both work) |
| Skill eligible but bot still says no | LLM didn't match the request | Rephrase: "Turn this image into a 3D model" or send an actual image and ask |
| "No image URL in FLUX 2 Pro Edit response" | FAL response parsing (fixed in 0.1.0+) | Rebuild the claw3d Docker image |
| Convert runs without `--image` when user sent image | Model didn't pass MediaPath | Ensure skill is latest; prompt: "turn this image into 3D" |
| "missing tool result in session history; inserted synthetic error" | Agent run **timed out** (default 10 min) while a long tool (e.g. edit-3d) was still running | Increase `agents.defaults.timeoutSeconds` to 900 or 1200 (see below) |

## Edit-3D / long runs: increase agent timeout

The edit-3D flow (modify existing GLB) can take **10+ minutes** when FAL's Hunyuan is cold. The default agent timeout is 10 minutes, so the run may be killed before the tool returns — causing the "missing tool result" synthetic error even though FAL finished.

**Fix:** In your OpenClaw config (e.g. `~/.openclaw/openclaw.json` or Control UI → Settings), set:

```json
{
  "agents": {
    "defaults": {
      "timeoutSeconds": 1200
    }
  }
}
```

Use 900 for 15 minutes or 1200 for 20 minutes. Restart the gateway after changing config.

## Test with an actual image

The bot learns from the skill prompt. Try sending a **real image** (not just text) and say:

> "Turn this image into a 3D model"

or

> "Can you convert this sketch to a 3D printable model?"

If the skill is eligible and in the prompt, the agent should invoke `claw3d convert --image ...` for you.
