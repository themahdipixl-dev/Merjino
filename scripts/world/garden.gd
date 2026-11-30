class_name Garden
extends Node2D
## Chapter 1 environment: a walled 30x30 m Achaemenid four-part garden (environment only, no logic or UI).
## Ground and paving are textured Polygon2D (top-down tiles, affine-mapped to isometric).
## Canals, walls and every item are Sprite2D nodes built from the asset manifest.

const ASSET_DIR := "res://assets/garden_assets/"
const MANIFEST_PATH := ASSET_DIR + "manifest.json"
const SPRITE_DIR := ASSET_DIR + "sprites/"
const TILE_DIR := ASSET_DIR + "tiles/"
const GRASS_TILE := "tile_grass_g1_square1024.png"
const PAVING_TILE := "tile_paving_p2_square1024.png"
## Texture pixels per world meter on the top-down tiles (1024 px = 2 m).
const TILE_PX_PER_M := 512.0

# Draw order layers (z_index). Godot only allows -4096 to 4096.
const Z_GROUND := -4000
const Z_PAVING := -3950
const Z_CANAL := -3800
const Z_BACK_WALL := -3000

const WALL_PIECE := 5.0
const WALL_THICKNESS := 0.6
const HUMAN_HEIGHT_PX := 139.0

## Paved rectangles as [x0, z0, x1, z1] in meters.
const PAVING := [
	[-1.3, -15.0, 1.3, 15.0], # main axis, entry gate to palace gate
	[-13.5, -1.3, 13.5, 1.3], # cross axis
	[-4.0, -4.0, 4.0, 4.0], # around the basin
	[-4.0, 10.0, 4.0, 15.0], # entry plaza (zone A)
	[-5.0, -15.0, 5.0, -10.0], # palace plaza (zone G)
]

## Canal pieces of one arm as [variant, distance of the piece center from the garden center].
## "end" is the closed piece: v3 on the + side, v4 on the - side. The tank sits at 5.6 (placements).
const CANAL_ARM_X := [["v2", 4.15], ["v1", 7.65], ["v1", 10.15], ["end", 11.95]]
const CANAL_ARM_Z := [["v2", 4.15], ["v1", 7.65], ["end", 9.45]]

## Wall pieces cropped next to the gate gaps: [asset id, wall z, piece center x, keep x from, keep x to].
const WALL_FILLERS := [
	["wall_tall_ax", -15.0, -2.5, -5.0, -4.2],
	["wall_tall_ax", -15.0, 2.5, 4.2, 5.0],
	["wall_short_ax", 15.0, -2.5, -5.0, -2.35],
	["wall_short_ax", 15.0, 2.5, 2.35, 5.0],
]

## Alpha of the low front walls (try about 0.6 if they hide the garden).
@export_range(0.0, 1.0) var front_wall_alpha := 1.0
## Mirror-repeats the grass tile to hide its visible seam (tile_grass_g1 is not seamless).
@export var grass_mirror_repeat := true
## Shows a 1.7 m reference figure near the entry gate (scale check).
@export var show_human_ref := false

var _defs: Dictionary = {}


func _ready() -> void:
	var manifest := _load_manifest()
	if manifest.is_empty():
		return
	_defs = _index_assets(manifest)
	_build_ground()
	_build_paving()
	_build_canals()
	_build_placements(manifest)
	_build_wall_fillers()
	_build_human_ref()


# --- helpers -----------------------------------------------------------------

func _s(x: float, y: float, z: float) -> Vector2:
	return GardenConfig.world_to_screen(x, y, z)


func _load_manifest() -> Dictionary:
	var res := load(MANIFEST_PATH) as JSON
	if res == null or not res.data is Dictionary:
		push_error("Garden manifest missing or invalid: " + MANIFEST_PATH)
		return {}
	return res.data


## Maps "id" or "id_variant" (for example "canal_v1") to its manifest asset entry.
func _index_assets(manifest: Dictionary) -> Dictionary:
	var defs := {}
	for entry in manifest.get("assets", []):
		var e: Dictionary = entry
		var key := String(e["id"])
		if e.get("variant") != null:
			key += "_" + String(e["variant"])
		defs[key] = e
	return defs


func _pivot(entry: Dictionary) -> Vector2:
	var p: Array = entry["pivot"]
	return Vector2(float(p[0]), float(p[1]))


## Adds one item sprite. Pivot = center of the item's footprint on the ground.
func _add_sprite(parent: Node, entry: Dictionary, x: float, z: float, zi: int, flip: bool, label: String) -> Sprite2D:
	var tex := load(SPRITE_DIR + String(entry["file"])) as Texture2D
	if tex == null:
		push_warning("Garden sprite skipped (missing texture): " + String(entry["file"]))
		return null
	var pivot := _pivot(entry)
	var sprite := Sprite2D.new()
	sprite.name = label.replace(".", "_")
	sprite.texture = tex
	sprite.centered = false
	sprite.flip_h = flip
	# A flipped texture mirrors inside its rect, so the pivot column mirrors too.
	var pivot_x := float(tex.get_width()) - pivot.x if flip else pivot.x
	sprite.offset = Vector2(-pivot_x, -pivot.y)
	sprite.position = _s(x, 0.0, z)
	sprite.z_index = zi
	parent.add_child(sprite)
	return sprite


# --- ground and paving ---------------------------------------------------------

## Flat quad on the ground with a top-down tile. uv = (x, z) * 512 gives exact isometric mapping.
func _textured_quad(r: Array, tile: String, fallback: Color, zi: int, repeat: CanvasItem.TextureRepeat) -> void:
	var x0: float = r[0]
	var z0: float = r[1]
	var x1: float = r[2]
	var z1: float = r[3]
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([
		_s(x0, 0.0, z0), _s(x1, 0.0, z0), _s(x1, 0.0, z1), _s(x0, 0.0, z1)])
	poly.z_index = zi
	var tex := load(TILE_DIR + tile) as Texture2D
	if tex != null:
		poly.texture = tex
		poly.uv = PackedVector2Array([
			Vector2(x0, z0) * TILE_PX_PER_M, Vector2(x1, z0) * TILE_PX_PER_M,
			Vector2(x1, z1) * TILE_PX_PER_M, Vector2(x0, z1) * TILE_PX_PER_M])
		poly.texture_repeat = repeat
	else:
		push_warning("Garden tile missing, using flat color: " + tile)
		poly.color = fallback
	add_child(poly)


func _build_ground() -> void:
	var h := GardenConfig.HALF
	var repeat := CanvasItem.TEXTURE_REPEAT_MIRROR if grass_mirror_repeat else CanvasItem.TEXTURE_REPEAT_ENABLED
	_textured_quad([-h, -h, h, h], GRASS_TILE, GardenConfig.GROUND, Z_GROUND, repeat)


func _build_paving() -> void:
	for r in PAVING:
		_textured_quad(r, PAVING_TILE, GardenConfig.STONE, Z_PAVING, CanvasItem.TEXTURE_REPEAT_ENABLED)


# --- canals ---------------------------------------------------------------------

## Four cross arms from V1..V4 pieces. Arms along z use the same pieces with flip_h.
func _build_canals() -> void:
	var root := Node2D.new()
	root.name = "Canals"
	add_child(root)
	for along_x in [true, false]:
		var pieces: Array = CANAL_ARM_X if along_x else CANAL_ARM_Z
		for dir in [1.0, -1.0]:
			for i in pieces.size():
				var piece: Array = pieces[i]
				var variant := String(piece[0])
				if variant == "end":
					variant = "v3" if float(dir) > 0.0 else "v4"
				var def: Dictionary = _defs.get("canal_" + variant, {})
				if def.is_empty():
					push_warning("Garden canal piece missing: canal_" + variant)
					continue
				var d := float(piece[1]) * float(dir)
				var x := d if along_x else 0.0
				var z := 0.0 if along_x else d
				var label := "canal_%s_%d_%d" % ["x" if along_x else "z", int(signf(d)), i]
				_add_sprite(root, def, x, z, Z_CANAL, not along_x, label)


# --- placements and walls -----------------------------------------------------------

## Every instance of the manifest (gates, fountain, towers, trees, walls...).
func _build_placements(manifest: Dictionary) -> void:
	var root := Node2D.new()
	root.name = "Items"
	add_child(root)
	for entry in manifest.get("placements", []):
		var p: Dictionary = entry
		var world: Array = p["world"]
		var sprite := _add_sprite(root, p, float(world[0]), float(world[1]),
			int(p["z_index"]), bool(p.get("flip_h", false)), String(p["id"]))
		if sprite == null:
			continue
		sprite.set_meta("zone", String(p.get("zone", "")))
		if String(p.get("item", "")).begins_with("wall_short"):
			sprite.modulate.a = front_wall_alpha


## Screen column of world x on the front (+z) face of a wall piece texture.
func _wall_col(pivot_x: float, center_x: float, x: float) -> float:
	var px_per_m := GardenConfig.ISO_K * GardenConfig.PPM
	return pivot_x + (x - center_x) * px_per_m - WALL_THICKNESS * 0.5 * px_per_m


## Fills the strips between the removed wall pieces and the gate openings by cropping the same piece.
func _build_wall_fillers() -> void:
	var root := Node2D.new()
	root.name = "WallFillers"
	add_child(root)
	var half := WALL_PIECE * 0.5
	for f in WALL_FILLERS:
		var def: Dictionary = _defs.get(String(f[0]), {})
		var tex := load(SPRITE_DIR + String(def.get("file", ""))) as Texture2D
		if def.is_empty() or tex == null:
			push_warning("Garden wall filler skipped: " + String(f[0]))
			continue
		var wall_z: float = f[1]
		var center_x: float = f[2]
		var keep_a: float = f[3]
		var keep_b: float = f[4]
		var pivot := _pivot(def)
		var w := float(tex.get_width())
		var col_a := 0.0
		if keep_a > center_x - half + 0.001:
			col_a = clampf(_wall_col(pivot.x, center_x, keep_a), 0.0, w)
		var col_b := w
		if keep_b < center_x + half - 0.001:
			col_b = clampf(_wall_col(pivot.x, center_x, keep_b), 0.0, w)
		var sprite := Sprite2D.new()
		sprite.name = "filler_%s_%d" % [String(f[0]), int(signf(center_x))]
		sprite.texture = tex
		sprite.centered = false
		sprite.region_enabled = true
		sprite.region_rect = Rect2(col_a, 0.0, col_b - col_a, float(tex.get_height()))
		sprite.offset = Vector2(col_a - pivot.x, -pivot.y)
		sprite.position = _s(center_x, 0.0, wall_z)
		if String(f[0]).begins_with("wall_short"):
			sprite.z_index = GardenConfig.z_for(center_x, wall_z)
			sprite.modulate.a = front_wall_alpha
		else:
			sprite.z_index = Z_BACK_WALL
		root.add_child(sprite)


# --- debug ----------------------------------------------------------------------------

func _build_human_ref() -> void:
	var figure := ColorRect.new()
	figure.name = "HumanRef"
	figure.size = Vector2(60.0, HUMAN_HEIGHT_PX)
	figure.color = Color(0.85, 0.2, 0.2, 0.8)
	figure.position = _s(0.0, 0.0, 12.0) - Vector2(30.0, HUMAN_HEIGHT_PX)
	figure.z_index = GardenConfig.z_for(0.0, 12.0) + 1
	figure.visible = show_human_ref
	add_child(figure)
