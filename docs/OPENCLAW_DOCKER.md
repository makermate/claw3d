# OpenClaw + Docker Setup for claw3d

This guide gets the claw3d skills working with OpenClaw running in Docker.

## I have OpenClaw + Telegram. What's next?

You've installed OpenClaw, set up Telegram, and discovered the 3D skills. Here's the flow:

1. **Decide which skills you want:**
   - **3d-ai-forger only** — Convert images/text to 3D models, edit 3D models. Needs FAL_API_KEY. No printer or slicer required.
   - **3d-printing only** — Slice and print *existing* 3D models (STL/GLB). Needs a slicer + printer. Use when you already have models from elsewhere.
   - **Both** — Full workflow: convert images → 3D → slice → print. Most common choice.

2. **Run the setup script** (see Step 2 below). It will prompt for your choices.

3. **Add env vars** (e.g. `FAL_API_KEY` for ai-forger) and restart the gateway.

4. **Talk to your bot** — Send an image and ask it to "convert to 3D" or "3D print this".

## Prerequisites

- Docker Desktop (or Docker Engine + Compose)
- [FAL.ai](https://fal.ai) API key (only for 3d-ai-forger)
- OpenClaw cloned (e.g. `openclaw-base`)

## Step 1: OpenClaw base setup

If you don't have OpenClaw running in Docker yet:

```bash
git clone https://github.com/openclaw/openclaw.git openclaw-base
cd openclaw-base
./docker-setup.sh
```

Complete the onboarding wizard (Telegram, etc.). When done, you'll have `openclaw:local` image and a running gateway.

## Step 2: Run the claw3d setup

From the claw3d repo:

```bash
cd claw3d
./scripts/setup-openclaw-docker.sh ../openclaw-base
```

The script will prompt:

1. **Which skills?** — 3d-ai-forger only | 3d-printing only | both
2. **AI provider** (if ai-forger) — FAL or Replicate (coming soon)
3. **Slicer** (if 3d-printing) — Local (CuraEngine in container) or Cloud slicer (coming soon)
4. **Printer backend** (if 3d-printing) — Moonraker or PrusaLink (coming soon)

- **ai-forger only** — Skips slicer/printer; uses lightweight compose (no slicer container).
- **3d-printing only** — Skips AI provider; prompts for slicer and printer backend.
- **Local slicer** — Builds `openclaw:slicer` (CuraEngine). Heavier, full offline.
- **Cloud slicer** — No slicer container. Set `CLAW3D_CLOUD_SLICER_URL` when available.

Non-interactive example:
```bash
./scripts/setup-openclaw-docker.sh ../openclaw-base --skills both --ai-provider fal --slicer local --printer-backend moonraker
```

## Step 3: Configure

Add to `openclaw-base/.env`:

```bash
OPENCLAW_IMAGE=openclaw:claw3d
FAL_API_KEY=your-fal-api-key
CLAW3D_PRINTER=192.168.1.100:7125   # optional
```

**Edit-3d / Hunyuan timeout:** Edit-3d uses Hunyuan multiview on FAL, which can take up to 10+ minutes when cold. The default agent timeout is 10 minutes. If edit-3d runs time out, increase `agents.defaults.timeoutSeconds` to 900 or 1200 (15–20 min) in OpenClaw Control UI → Config → Agents → defaults.

## Step 4: Start services

```bash
cd openclaw-base
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml up -d
```

- **Local slicer:** Gateway + slicer. Slicer on port 8000.
- **Cloud:** Gateway only. No slicer container. Add `CLAW3D_CLOUD_SLICER_URL` to `.env` when available.

**Switching modes:** Re-run the setup script and choose a different slicer mode. Use `--remove-orphans` if compose reports orphan containers.

## One-liner setup

If openclaw-base is beside claw3d:

```bash
cd claw3d
chmod +x scripts/setup-openclaw-docker.sh
./scripts/setup-openclaw-docker.sh ../openclaw-base
```

Then add `FAL_API_KEY` to `openclaw-base/.env` and run `docker compose up` as above.

## How it works

1. **openclaw:claw3d** — Extends `openclaw:local` with Python and the claw3d CLI. Provides convert, preview, scale, slice, print, etc. No CuraEngine inside this image.

2. **Slicing** — Choose during setup:
   - **Local:** `openclaw:slicer` container (CuraEngine API). Uses `linux/amd64`; on ARM hosts runs via emulation.
   - **Cloud:** No slicer container. Set `CLAW3D_CLOUD_SLICER_URL` when the cloud API is available.

3. **docker-compose.claw3d.yml** — Override added to openclaw-base. Content depends on slicer choice (local includes slicer service; cloud does not).

4. **Skills** — Installed based on your choice: 3d-ai-forger (convert/preview), 3d-printing (slice/print), or both. OpenClaw passes inbound media as `MediaPath`.

## Slicing

Slicing uses the remote `curaengine-slicer-api` running in the same compose stack. No local CuraEngine in the gateway.

1. Create a profile from a 3MF (export from Cura: "Save as Cura Universal Project"):
   ```bash
   docker exec -it openclaw-gateway claw3d profile create --from-3mf settings.3mf --name my_printer
   ```

2. Slice via the 3d-printing skill or CLI — the slice command talks to the slicer over HTTP.

## Printer

For print → Moonraker, use your printer's LAN IP. The gateway can reach devices on your LAN. Set `CLAW3D_PRINTER=ip:port` in `.env` or pass `--printer` in the skill workflow.
