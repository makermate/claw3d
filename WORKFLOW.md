# claw3d — Full Workflow Map

This document maps every path a user can take from message to physical print.

---

## System Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                  User (Telegram / Discord)                       │
└──────────────────────────────┬──────────────────────────────────┘
                               │ text / photo / video
                               ▼
┌─────────────────────────────────────────────────────────────────┐
│              OpenClaw Gateway  (Node.js)                        │
│         openclaw-base · docker-compose.claw3d.yml               │
└──────────────────────────────┬──────────────────────────────────┘
                               │ skill invocation
                               ▼
┌─────────────────────────────────────────────────────────────────┐
│                   claw3d Skill  (Claude)                        │
│   06-intent.md  ──  intent classifier  ──  routes to module     │
└────────┬───────────────────┬───────────────────────┬────────────┘
         │                   │                       │
         ▼                   ▼                       ▼
  ┌─────────────┐    ┌──────────────┐    ┌──────────────────────┐
  │ 02-ai-forger│    │ 03-directory │    │    05-printing       │
  │  AI Gen     │    │ Thingiverse  │    │  Print Control       │
  └──────┬──────┘    └──────┬───────┘    └──────────┬───────────┘
         │                  │                       │
         ▼                  ▼                       ▼
   [Flow A]            [Flow B]               [Flow C]
```

---

## Flow A — AI Generation

Convert a sketch, photo, or text prompt into a printable 3D model.

```
User photo / sketch / text prompt
         │
         ▼
claw3d analyze                     ← Gemini: classify intent
(create_new / find_existing)
         │
         ▼
claw3d convert                     ← FAL.ai pipeline:
  --image sketch.png               │   FLUX Schnell  →  Tripo (image→3D GLB)
  --prompt "..."                   │   FLUX 2 Pro    →  Hunyuan (multiview→3D)
  -o model_<UUID>.glb              │   edit-3d       →  render views → enhance → Hunyuan
         │
         ▼
claw3d preview                     ← pyrender turntable video (640×640 mp4)
  -i model.glb                         soft studio lighting, build plate overlay
  --build-volume WxDxH
  -o preview.mp4
         │
         ▼  User confirms / requests rotation
         │
         ├─ wants rotation? ──► claw3d preview --rotation-x/y/z → confirm
         │
         ▼
    ┌─────────────┐
    │  04-slicing │  (see Slicing section)
    └─────────────┘
```

**Key files:** [convert.py](src/claw3d/commands/convert.py) · [preview.py](src/claw3d/commands/preview.py) · [ai_providers/fal_provider.py](src/claw3d/ai_providers/fal_provider.py)

---

## Flow B — Thingiverse Search & Fetch

Find an existing printable model by keyword.

```
User: "find a mate cup holder"
         │
         ▼
claw3d search "mate cup holder" --limit 15
         │   returns: ID · name · URL · Thumbnail URL (per result)
         ▼
curl -sL <thumbnail_url> -o thumb_result<N>_id<ID>.jpg
  (15 thumbnails, sequential)
         │
         ▼
Agent views thumbnails (multimodal)
  → picks top 3 best visual matches
  → stamps 1 / 2 / 3 badge on each
  → sends to user, waits for choice
         │
         ▼  User picks "2"
         │
         ▼
claw3d fetch --list-grouped <thing_id>
         │   shows: best extension (GLB>3MF>STL>OBJ)
         │          sub-variants?  → ask user
         │          cosmetic variants? → auto-select
         │          multi-part? → fetch all, then pack
         ▼
claw3d fetch <thing_id> -o model_<ID>.glb
         │   writes: model_<ID>.glb   (Y-up, baked −90°X, for preview)
         │           model_<ID>.stl   (Z-up, original scale, for slicing)
         │           model_<ID>.stl.dimensions.json  (auto-computed)
         │
         ▼  (multi-part only)
claw3d pack -i model_<ID>_parts/ --build WxDxH -o model_<ID>.glb
         │
         ▼
claw3d preview -i model_<ID>.glb --build-volume WxDxH --real-scale -o preview.mp4
         │   --real-scale: shows model at true mm size (not stretched to fill plate)
         │
         ▼  User confirms / requests rotation
         │
         ├─ wants rotation?
         │     claw3d preview -i model_<ID>.glb --rotation-x 90 ... → confirm
         │
         ▼
    ┌─────────────┐
    │  04-slicing │  (see Slicing section)
    └─────────────┘
```

**Key files:** [search_cmd.py](src/claw3d/commands/search_cmd.py) · [fetch_cmd.py](src/claw3d/commands/fetch_cmd.py) · [directory/fetch.py](src/claw3d/directory/fetch.py) · [pack_cmd.py](src/claw3d/commands/pack_cmd.py)

---

## Flow B2 — Print Multiple Copies

Duplicate a single model N times and pack onto the build plate.

```
User: "print 4 of these standing up"
         │
         ▼
claw3d pack
  -i model_<ID>.stl
  --copies 4
  --rotation-x 90        ← baked into every copy before layout
  --build 220x215x245
  -o model_<ID>_x4.stl
         │   fits in one plate?  → model_<ID>_x4.stl
         │   overflows?          → model_<ID>_x4_plate1.stl, _plate2.stl, …
         ▼
claw3d preview
  -i model_<ID>_x4.stl   ← auto Z-up→Y-up conversion, all copies visible
  --build-volume WxDxH --real-scale
  -o preview_x4.mp4
         │
         ▼
    ┌─────────────┐
    │  04-slicing │  (per plate if multi-plate)
    └─────────────┘
```

**Key files:** [pack_cmd.py](src/claw3d/commands/pack_cmd.py)

---

## Slicing — Flow A / B common path

```
         ▼
claw3d slice
  -i model_<ID>.stl      (Thingiverse: STL, Z-up, correct scale)
  -i model_<ID>.glb      (AI-generated: GLB, Y-up, needs max-dimension)
  -p <profile_id>
  --build-volume WxDxH
  [-o model_<ID>.gcode]
         │
         │  GLB path:  convert/glb-to-stl (Y-up→Z-up +90°X fix, scale to max_dim)
         │  STL path:  sent directly (rotation baked via trimesh if --rotation-x/y/z)
         │
         ▼
CuraEngine API  (http://openclaw-slicer:8000)
         │
         ▼
model_<ID>.gcode   +   model_<ID>_gcode_preview.mp4
         │                   ↑
         │             gcode_preview_cmd.py
         │             body=red · supports=yellow
         │             build plate overlay
         ▼
    ┌─────────────┐
    │ 05-printing │
    └─────────────┘
```

**Key files:** [slice_cmd.py](src/claw3d/commands/slice_cmd.py) · [gcode_preview_cmd.py](src/claw3d/commands/gcode_preview_cmd.py) · [gcode_parser.py](src/claw3d/gcode_parser.py)

---

## Flow C — Print Control

```
User: "start printing"
         │
         ▼
claw3d printer list           ← check printers + linked profiles
  0 printers → onboarding:
    "Add a printer: claw3d printer add --name ... --host ... --port ... --profile-from-3mf ..."
  1 printer  → use it
  2+ printers → ask user which one
         │
         ▼
claw3d print upload <gcode>   ← POST file to Moonraker / PrusaLink
claw3d print start <filename> ← start job
         │
         ▼
claw3d print status           ← poll: progress %, temperatures, ETA
         │
         ├─ claw3d print pause / resume / cancel
         ├─ claw3d print camera                    (snapshot)
         ├─ claw3d printer home [--axes xyz]
         ├─ claw3d printer preheat [--temp N]
         └─ claw3d printer emergency-stop
```

**Multi-plate queue:**
```
claw3d queue add model_x4_plate1.gcode
claw3d queue add model_x4_plate2.gcode
claw3d queue next             ← prints next plate in queue, auto-advances
claw3d queue list
claw3d queue clear
```

**Key files:** [print_cmd.py](src/claw3d/commands/print_cmd.py) · [queue_cmd.py](src/claw3d/commands/queue_cmd.py) · [backends/moonraker.py](src/claw3d/backends/moonraker.py)

---

## Coordinate System Map

The entire pipeline uses a single standard: **Z-up** (slicer convention) for all stored files.

```
Stage                   Up axis    Notes
─────────────────────── ───────── ─────────────────────────────────────────
Thingiverse STL         Z         Native Z-up — no change needed
Thingiverse GLB         Z         ensure_glb_for_preview stores as-is (no rotation)
AI-generated GLB        Z         convert.py bakes +90°X after FAL/Tripo/Hunyuan output
Pack output STL/GLB     Z         Rotation baked, normalize bounds, Z-up throughout
CuraEngine (slicer)     Z         Receives Z-up directly — no coordinate fix
Gcode                   Z         Layer Z = print height

Preview (pyrender)      Y         Y-up world — preview.py applies −90°X for ALL inputs
                                  (GLB, STL, OBJ, 3MF) at render time, never stored

Conversion rule (single rule):
  Any stored file → pyrender:  apply −90°X at load time (Z-up → Y-up, not stored)
  FAL/Tripo/Hunyuan GLB (Y-up) → stored: apply +90°X in convert.py (baked once)
```

---

## Skill Module Map

```
claw3d/src/
├── 00-frontmatter.md   YAML metadata (skill name, emoji, homepage, env vars)
├── 01-core.md          Setup flow · printer-first rule · MediaPath → UUID
├── 02-ai-forger.md     AI generation (convert, edit-3d, multiview)
├── 03-directory.md     Thingiverse search (15 results, top 3, thumbnail badges)
│                         + copies / duplicate flow (pack --copies N)
├── 04-slicing.md       Profile selection · STL vs GLB paths · rotation preview
│                         · background polling · build-volume
├── 05-printing.md      Printer onboarding · print control · queue
└── 06-intent.md        Intent classifier (routes to above modules)
                          consider_search: true/false
                          is_vague, is_ai_only, is_printer_control, …
```

---

## Improvement Recommendations

The following are recommendations for making this world-class. Items marked ✅ are already implemented; 🔧 are proposed.

### Correctness

| # | Area | Issue | Recommendation |
|---|------|-------|----------------|
| 1 | `slice_cmd.py` STL rotation | After applying rotation, mesh may have negative coordinates (e.g. Y<0 after 90°X). CuraEngine behavior is undefined. | ✅ Normalize bounds post-rotation (translate so min=[0,0,0]) |
| 2 | `pack_cmd.py` Z-floor | After rotation, parts may have negative Z (below plate). Pack places them at Z=margin via `margin - min_corner[2]` — correct, but note: verify CuraEngine receives non-negative Z for all parts. | 🔧 Add assertion: final min Z ≥ 0 before export |
| 3 | `fetch_cmd.py` dimensions | Dimensions are only computed if agent explicitly calls `claw3d dimensions`. | ✅ Auto-run dimensions after fetch (saves `.stl.dimensions.json` alongside the STL sidecar) |
| 4 | `gcode_parser.py` sample_rate | With `sample_rate=1` (no skipping) on large gcodes, rendering can be slow. | ✅ Adaptive cap via TARGET_SEGMENTS (already done in gcode_preview_cmd) |

### Robustness

| # | Area | Issue | Recommendation |
|---|------|-------|----------------|
| 5 | `preview.py` missing build_volume | When `--build-volume` is omitted, the model is centered but no plate is shown — user has no spatial context. | 🔧 Read printer build volume from config as fallback (same as `claw3d printer list`) |
| 6 | `slice_cmd.py` timeout | 300 × 2s poll = 600s max. Large models can take longer. | 🔧 Raise to 600 iterations (20 min max) |
| 7 | `fetch_cmd.py` 3MF conversion | 3MF files contain multiple meshes; `trimesh.load(force="mesh")` concatenates them, potentially losing part identities. | 🔧 Use `force="scene"` + dump for 3MF, preserve separate bodies |
| 8 | `pack_cmd.py` rotation sign | `euler_matrix(rx, ry, rz, axes="rxyz")` interprets rotations as extrinsic. User-facing angles should match the preview's `--rotation-x/y/z`. | ✅ Both pack and preview use the same convention (trimesh extrinsic XYZ) |

### Usability

| # | Area | Issue | Recommendation |
|---|------|-------|----------------|
| 9 | `fetch_cmd.py` print size | User doesn't know how big the model is until they see the preview. | 🔧 Print "Model size: X × Y × Z mm" after dimensions are computed at fetch time |
| 10 | `pack_cmd.py` output | "Packed 4 parts on 1 plate" is ambiguous when using `--copies`. | ✅ Output distinguishes "Packed 4 copies of model.stl on 1 plate" |
| 11 | `slice_cmd.py` strength/quality | Strength/quality are integers 1–5 mapped to presets. User may not know what "strength 3" means in practice. | 🔧 Print "Layer: 0.20mm · Infill: 25% · Walls: 3" before slicing so user can verify |
| 12 | Rotation UX | Rotation preview only shows one angle. A standing-up model viewed from above may look fine but bad from the side. | 🔧 Add `--elevation` variants (15°, 45°, 75°) to preview for rotation confirmation |

### Architecture

| # | Area | Issue | Recommendation |
|---|------|-------|----------------|
| 13 | Model provenance | Agent must remember whether a model is Thingiverse or AI-generated to choose the right slicing path. If conversation context is lost, the agent may use the wrong path. | 🔧 Write `model_<ID>.source.json` at fetch/convert time: `{"source": "thingiverse", "thing_id": "660698"}` or `{"source": "ai", "provider": "fal"}`. Slice_cmd reads this automatically. |
| 14 | Printer build volume | Build volume is read from `claw3d printer list` each time. If the printer changes, all previews/slices use stale volume. | 🔧 Cache build volume per printer in config; `printer add` auto-extracts from 3MF |
| 15 | Multiple search providers | Currently only Thingiverse is supported but the registry supports multiple. | 🔧 Add Printables.com provider (no API key needed for basic search) |
| 16 | Test coverage | No automated tests. Bugs require manual Telegram testing. | 🔧 Add pytest for: coordinate transforms, pack layout, dimensions parsing, gcode segment count |
| 17 | `configure_cmd.py` | Provider/model configuration exists but is not wired to skill instructions — agent always uses defaults. | 🔧 Read per-step model from config in `convert.py` |

---

## Data Files per Model (lifecycle)

After fetching a Thingiverse model with ID `660698`:

```
workspace/
├── model_660698.glb               ← Y-up GLB (for preview)
├── model_660698.glb.dimensions.json
├── model_660698.stl               ← Z-up STL (for slicing)
├── model_660698.stl.dimensions.json  ← auto-computed at fetch
├── preview_660698.mp4             ← 3D turntable at real scale
├── model_660698_x4.stl            ← packed 4 copies (optional)
├── model_660698.gcode             ← sliced output
└── model_660698_gcode_preview.mp4 ← body=red, supports=yellow
```

After AI-generating a model:

```
workspace/
├── model_<UUID>.glb               ← Y-up GLB from FAL
├── preview_<UUID>.mp4             ← 3D turntable
├── model_<UUID>.gcode             ← sliced (after scale + slice)
└── model_<UUID>_gcode_preview.mp4
```
