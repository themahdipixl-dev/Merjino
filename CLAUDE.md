# Merjino (مرجینو) — Godot

Mobile merge + restoration game. Each chapter has its own theme and setting.
Android-first, portrait. 2D true-isometric, art made with an AI image generator (not code).
Chapter 1 = a walled 30x30 m garden (Achaemenid four-part garden theme, Cyrus/Darius era). **Only the chapter 1 environment exists right now**; merge logic, steps, orders and UI are not built yet.

## Source of truth
The game design spec (`garden_spec_final.md`, owned by the user, not in the repo) defines the grid, items, layout table, zones and merge chains. Keep the numbers below in sync with it.

## Fixed conventions (never change after art production started)
- 1 m = 1 world unit, `PPM = 100` px per meter. Ground is 30x30 m, x and z from -15 to +15.
- True isometric: 45 deg rotation, `EL = 35.26 deg`. `GardenConfig.world_to_screen(x, y, z)` is the only conversion.
- On screen: +x = bottom-right, +z = bottom-left. Light is always from the top-left.
- `z_index = round((x + z) * 100)` (+ optional `z_bias`); bigger = in front. Godot only allows z_index from -4096 to 4096, so ground layers use -4000 and up.
- Back walls (x = -15, z = -15) are 3 m high; front walls (x = +15, z = +15) are 1.2 m. Corner towers 4 m.
- Entry gate: `(0, 14.6)` facing +z. Palace gate: `(0, -14.5)` facing +z. Never `flip_h` directional items (gate, palace_gate, fountain, terrace, walls).
- Only the `restored` state exists. Do not add `ruined` until the owner asks.
- Do not put brand/game/character names in image-generator prompts.

## Layout
- `scenes/main.tscn`: `Garden` (instance of `garden.tscn`) + `Camera2D` with `garden_camera.gd`.
- `scripts/config/garden_config.gd` (`GardenConfig`): constants + `world_to_screen` + `z_for`.
- `scripts/world/garden.gd` (`Garden`): builds the environment from `assets/garden_assets/manifest.json`: grass and paving as textured Polygon2D (uv = (x, z) * 512), four canal arms from the V1..V4 canal pieces, every manifest placement as a Sprite2D (gates, fountain, towers, trees, walls...), and cropped wall pieces beside the two gate gaps. Exported test toggles: `front_wall_alpha`, `grass_mirror_repeat`, `show_human_ref`. No fog yet.
- `scripts/world/garden_camera.gd` (`GardenCamera`): one-finger pan, pinch zoom, `focus_on_world(x, z)`. Zoom values are TEST overview values (min 0.2, start 0.24); game values are 0.7 min and 1.5 start.
- `assets/garden_assets/manifest.json`: `assets` (file, size, pivot per image), `tiles` and `placements` (every placed instance: world x, z, z_index, zone, flip_h). Change positions there, not in code. Canal pieces are composed in code (`CANAL_ARM_X` / `CANAL_ARM_Z` in `garden.gd`).
- `assets/garden_assets/sprites/*.png` and `tiles/*.png`: final images at 1x (PPM 100). Do not rename or edit them.

## Item pivot
Each sprite is a `Sprite2D` with `centered = false` and `offset = -pivot` (x mirrored when `flip_h`). The manifest pivot is the center of the item's footprint on the ground: `pivot.y = height - half footprint diamond`, with half diamond = `(w + d) * 20.41` px.

## Zones
A entry, B central basin and canals, C bottom quadrant (rose beds, bull column), D left quadrant (palms, almonds, kiosk), E top quadrant (pergola, planes), F right quadrant (terrace), G palace path. Zone fog is not built yet.

## Conventions
- snake_case files, one `class_name` per file, typed GDScript, `##` doc comments.
- Code, comments and commit messages in English. Reply to the user in Persian.
- Keep tunables in exported vars, constants or the manifest.
- Make minimal edits, one commit per task. Don't edit the PNGs.
- If the game can't be run, say the change is untested and give 2-3 short manual test steps.
