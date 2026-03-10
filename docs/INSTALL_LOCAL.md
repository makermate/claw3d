# Installing claw3d Skills (Local — Pre-ClawHub)

Use this guide when OpenClaw is clean (fresh install + Telegram) and the skills are **not yet on ClawHub**. Everything is installed from your local repo.

---

## Prerequisites

- **Docker** (Desktop or Engine + Compose)
- **FAL.ai API key** — [fal.ai/dashboard/keys](https://fal.ai/dashboard/keys) (for 3d-ai-forger)
- **Repo layout** — Ensure this structure exists:

```
openclaw-base/             # OpenClaw (clone if needed)
claw3d/                    # claw3d CLI + setup script
3d-ai-forger/              # Skill: convert images/text to 3D
3d-printing/               # Skill: slice & print
curaengine-slicer-api/     # Slicer (needed if you choose local slicer)
```

---

## Step 1: OpenClaw Base (if not done yet)

If you don't have OpenClaw running:

```bash
git clone https://github.com/openclaw/openclaw.git openclaw-base
cd openclaw-base
./docker-setup.sh
```

Complete the wizard (choose Docker, set up Telegram, etc.). When done:

- `openclaw:local` image exists
- Gateway is running
- Telegram bot is paired

---

## Step 2: Run the claw3d Setup Script

From the `claw3d` folder:

```bash
cd claw3d
chmod +x scripts/setup-openclaw-docker.sh
./scripts/setup-openclaw-docker.sh ../openclaw-base
```

The script will ask:

1. **Skills** — `3d-ai-forger only` | `3d-printing only` | `both` (default: both)
2. **AI provider** — FAL (default) or Replicate (coming soon) — only if ai-forger
3. **FAL_API_KEY** — prompt for your key when ai-forger + FAL (or skip and add later)
4. **Slicer** — Local (CuraEngine in Docker) or Cloud — only if 3d-printing
5. **Printer backend** — Moonraker or PrusaLink — only if 3d-printing
6. **Restart gateway?** — [Y/n] to apply changes immediately

It will:

- Build `openclaw:claw3d` image (adds claw3d CLI)
- Build `openclaw:slicer` if you chose local slicer
- Copy selected skills to `~/.openclaw/workspace/skills/`
- Copy `docker-compose.claw3d.yml` into openclaw-base
- **Auto-write** `OPENCLAW_IMAGE` and `FAL_API_KEY` to `openclaw-base/.env`

**Non-interactive** (e.g. for scripts):

```bash
./scripts/setup-openclaw-docker.sh ../openclaw-base --skills both --ai-provider fal --fal-api-key <key> --slicer local --printer-backend moonraker --non-interactive
```

---

## Step 3: Verify (or finish manually)

If you skipped the restart prompt, start manually:

```bash
cd openclaw-base
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml up -d
```

If you skipped the FAL_API_KEY prompt, add it to `openclaw-base/.env` and restart:

```bash
# Add to openclaw-base/.env
FAL_API_KEY=your-fal-api-key-here
```

---

## Step 4: Verify Installation

1. **Skills loaded:**
   ```bash
   docker compose -f docker-compose.yml -f docker-compose.claw3d.yml exec openclaw-cli openclaw skills check
   ```
   You should see `3d-ai-forger` and `3d-printing` as **eligible**.

2. **claw3d CLI:**
   ```bash
   docker compose -f docker-compose.yml -f docker-compose.claw3d.yml exec openclaw-gateway claw3d --help
   ```

3. **Try it** — Send an image to your Telegram bot and say: *"Turn this into a 3D model"*

---

## Quick Reference

| Step | Command |
|------|---------|
| Setup | `cd claw3d && ./scripts/setup-openclaw-docker.sh ../openclaw-base` |
| Add key (if skipped) | Edit `../openclaw-base/.env` — add `FAL_API_KEY=...` |
| Start | `cd ../openclaw-base && docker compose -f docker-compose.yml -f docker-compose.claw3d.yml up -d` |
| Check skills | `docker compose -f docker-compose.yml -f docker-compose.claw3d.yml exec openclaw-cli openclaw skills check` |

---

## Troubleshooting

- **Bot says "I can't convert"** — See [TROUBLESHOOTING.md](TROUBLESHOOTING.md)
- **Skill shows "missing: claw3d"** — You're using `openclaw:local`. Use the claw3d compose override.
- **Skill shows "missing: FAL_API_KEY"** — Add to `.env` and restart.

---

## After ClawHub Release

Once skills and `claw3d` are on ClawHub/PyPI, the flow will be:

1. `clawhub install 3d-ai-forger` (and/or `3d-printing`)
2. `uv tool install claw3d`
3. Set `FAL_API_KEY` in OpenClaw config
4. Restart

For now, everything comes from your local repo.
