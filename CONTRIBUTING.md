# Contributing to claw3d

Thanks for your interest in contributing! claw3d is the Python CLI that powers 3D model creation, slicing, and printer control.

## Getting started

```bash
# Clone and install in editable mode
git clone https://github.com/makermate/claw3d.git
cd claw3d
pip install -e ".[dev]"
```

## Where does what live

| Area | Path |
|------|------|
| CLI commands | `src/claw3d/commands/` |
| AI providers (FAL, Replicate) | `src/claw3d/ai_providers/` |
| Printer backends (Moonraker) | `src/claw3d/printer_backends/` |
| 3D model directories (Thingiverse) | `src/claw3d/directories/` |
| Rendering (preview, edit-3D views) | `src/claw3d/commands/preview.py`, `src/claw3d/ai_providers/edit_3d_render.py` |

## How to contribute

1. Fork the repo and create a branch from `main`
2. Make your changes — one topic per PR
3. Test locally (run the CLI commands you changed)
4. Open a pull request with a clear description of what and why

## Guidelines

- Follow existing code style
- Add comments only where the logic isn't self-evident
- If adding a new CLI command, update the skill instructions in [claw3d-skill](https://github.com/makermate/claw3d-skill) too
- For new AI providers or printer backends, follow the existing base class patterns

## Adding a new AI provider

1. Create a new file in `src/claw3d/ai_providers/`
2. Implement the same interface as the existing providers (see `fal_provider.py`)
3. Register it in the provider factory

## Adding a new printer backend

1. Create a new file in `src/claw3d/printer_backends/`
2. Implement the same interface as `moonraker.py`
3. Register it in the backend factory

## Reporting issues

Open an issue here, or on [clarvis-ai](https://github.com/makermate/clarvis-ai/issues) if you're not sure which component is involved.
