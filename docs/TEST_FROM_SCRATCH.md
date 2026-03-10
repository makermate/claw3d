# Test OpenClaw + claw3d from Scratch

This guide runs a full cleanup and reinstall so you can test the 3D skills (ai-forger, printing, directory) from a clean state.

## Prerequisites

- **OpenClaw base** at `../openclaw-base` (or your path)
- **openclaw:local** image built: run `./docker-setup.sh` in openclaw-base first
- **curaengine-slicer-api** at `../curaengine-slicer-api` (for local slicing)
- **Telegram** connected to OpenClaw (or another channel)

## Step 1: Cleanup

Remove all claw3d skills, override, and images:

```bash
cd claw3d
chmod +x scripts/cleanup-openclaw-claw3d.sh
./scripts/cleanup-openclaw-claw3d.sh ../openclaw-base
```

This will:
- Stop claw3d stack
- Remove 3d-ai-forger, 3d-printing, 3d-directory from workspace
- Remove docker-compose.claw3d.yml
- Reset .env (OPENCLAW_IMAGE=openclaw:local, removes FAL/Thingiverse keys)
- Remove openclaw:claw3d and openclaw:slicer images

## Step 2: Run Setup

```bash
./scripts/setup-openclaw-docker.sh ../openclaw-base
```

The installer will ask:

1. **Skills** — Choose 1=All (or 2,3,4 for specific skills)
2. **AI Provider** — 1=FAL (if ai-forger selected)
3. **FAL_API_KEY** — Enter your key or skip to add later
4. **3D Directory provider** — 1=Thingiverse (if directory selected)
5. **THINGIVERSE_ACCESS_TOKEN** — Enter App Token or skip to add in Control UI later
6. **Slicer** — 1=Local (if printing selected)
7. **Printer backend** — 1=Moonraker (if printing selected)
8. **Restart gateway?** — Y

When you choose **"Restart gateway"**, the script uses `--force-recreate` so the newly built `openclaw:claw3d` image (with `claw3d search`) is used.

### Non-interactive (CI / automated)

```bash
./scripts/setup-openclaw-docker.sh ../openclaw-base \
  --skills all \
  --fal-api-key YOUR_FAL_KEY \
  --thingiverse-token YOUR_THINGIVERSE_TOKEN \
  --slicer local \
  --non-interactive
```

Then manually start: `cd ../openclaw-base && docker compose -f docker-compose.yml -f docker-compose.claw3d.yml up -d --force-recreate`

## Step 3: Verify

```bash
cd ../openclaw-base

# Containers running
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml ps

# claw3d has search
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml exec openclaw-gateway claw3d --help | grep search

# Skills check
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml exec openclaw-cli openclaw skills check
```

## Step 4: Test via Telegram

1. Open Control UI: http://127.0.0.1:18789
2. **Skills** tab — Verify 3d-ai-forger, 3d-printing, 3d-directory
3. Add any missing API keys (FAL_API_KEY, THINGIVERSE_ACCESS_TOKEN) in Skills or .env
4. In Telegram, try:
   - **"I need a cup"** → Bot should offer: create from text, from image, or search
   - **"Search for a bottle clamp on Thingiverse"** → Bot runs `claw3d search "bottle clamp"`
   - **"Create a 3D model of a robot from text"** → Bot runs `claw3d convert`

## Troubleshooting

| Issue | Fix |
|-------|-----|
| "Unknown command: search" | Gateway is using old image. Run `docker compose up -d --force-recreate` to recreate containers with the new image. |
| Skills not showing | Restart gateway after sync. Skills load from workspace at startup. |
| THINGIVERSE 401 | Add token in Control UI → Skills → 3d-directory, or to .env and restart. |
| FAL convert fails | Add FAL_API_KEY to .env or Control UI → Skills → 3d-ai-forger. |
