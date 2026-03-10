# Thingiverse fetch 401 / token not working

When `claw3d fetch` fails with "THINGIVERSE_ACCESS_TOKEN is not set" or "Thingiverse API request failed", run these checks.

## 1. Inspect container environment

From your `openclaw-base` directory:

```bash
# Check if token is visible in the gateway container (value will show)
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml exec openclaw-gateway env | grep -E "THINGIVERSE|CLAW3D"
```

If `THINGIVERSE_ACCESS_TOKEN` is missing, the container isn't getting it from `.env`.

## 2. Check .env

```bash
cd openclaw-base  # or wherever your OpenClaw is
grep THINGIVERSE .env
```

If this is empty, add:

```
THINGIVERSE_ACCESS_TOKEN=your_app_token_here
```

Then restart:

```bash
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml up -d --force-recreate openclaw-gateway
```

## 3. Test fetch inside the container

```bash
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml exec openclaw-gateway \
  claw3d fetch "4293767" -o /tmp/test.glb
```

If this works, the token is correct and the problem is likely exec/skill env wiring. If it fails, run with debug:

```bash
docker compose -f docker-compose.yml -f docker-compose.claw3d.yml exec -e CLAW3D_DEBUG=1 openclaw-gateway \
  claw3d fetch "4293767" -o /tmp/test.glb
```

## 4. Control UI token vs .env

- **Control UI** (Skills → 3d-directory) stores the token in OpenClaw config (`~/.openclaw/config`). It is passed to exec via `skillEnvForExec` when the agent runs `claw3d fetch`.
- **.env** is read by docker-compose and passed to the container at startup.

Both can supply the token. If you set it in Control UI but not in .env, **restart is not required** – the config is read at runtime. If you set it in .env, **restart the gateway** so the container picks up the new value.

## 5. After adding or changing the token

1. Add to `.env` and restart: `docker compose ... up -d --force-recreate openclaw-gateway`
2. Or add in Control UI → Skills → 3d-directory (no restart needed)
