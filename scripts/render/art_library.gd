extends RefCounted
## 运行时像素美术加载器：美术包就是 art/ 下的一个直接子文件夹（如 art/inkvein_v1/）。
## 当前只随游戏维护墨青灵脉；切换美术包 = 调用 load_pack()/switch_pack() 加载另一个子文件夹，
## 不需要活动指针、不需要经典回退。
##
## 约定：
## - art/ 目录被 .gdignore 忽略（避免 Godot 导入污染校验和），这里用
##   Image.load_from_file 读取原始 PNG 并校验尺寸、清单与地貌布局。
## - 清单里出现的每一项都必须成功加载；游戏所需建筑/物品/灵渠/地貌缺一不可。
## - 任一问题 → 整包失败（load_failed=true，last_error 为首个问题码），
##   不保留半套资源，也不混用其他外观。F9 重载先加载到临时实例，
##   失败时保留当前画面并只更新 last_error。

const Defs := preload("res://scripts/sim/game_defs.gd")

const PACK_SCHEMA := "inkvein-art-pack-v1"
const LAYOUT_SCHEMA := "inkvein-layout-v1"
const PACK_ID := "inkvein_v1"
const PACK_NAME_ZH := "墨青灵脉"

var base_dir: String = "res://art"
var current_pack_dir: String = ""
var active_pack: String = ""
var load_failed: bool = false
var last_error: String = ""
var pack_name: String = ""
var issues: Array[String] = []
var structures: Dictionary = {}        # id -> Texture2D
var structure_anchors: Dictionary = {} # id -> Vector2
var belts: Dictionary = {}             # direction -> Texture2D
var belt_images: Dictionary = {}       # direction -> Image (RGBA8)
var items: Dictionary = {}             # id -> Texture2D
var terrain: Texture2D = null


func _init(base_dir_param: String = "res://art", auto_load: bool = true) -> void:
	base_dir = str(base_dir_param).trim_suffix("/")
	current_pack_dir = base_dir.path_join(PACK_ID)
	if auto_load:
		load_active()


func is_ready() -> bool:
	return active_pack != "" and not load_failed


func pack_dir() -> String:
	return current_pack_dir if current_pack_dir != "" else base_dir.path_join(PACK_ID)


func _clear_assets() -> void:
	structures.clear()
	structure_anchors.clear()
	belts.clear()
	belt_images.clear()
	items.clear()
	terrain = null
	pack_name = ""
	issues.clear()
	load_failed = false
	last_error = ""
	active_pack = ""


func _copy_from(other) -> void:
	active_pack = other.active_pack
	current_pack_dir = other.current_pack_dir
	load_failed = other.load_failed
	last_error = other.last_error
	pack_name = other.pack_name
	issues = other.issues.duplicate()
	structures = other.structures.duplicate()
	structure_anchors = other.structure_anchors.duplicate()
	belts = other.belts.duplicate()
	belt_images = other.belt_images.duplicate()
	items = other.items.duplicate()
	terrain = other.terrain


func _abs_path(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	return path


func _issue(text: String) -> void:
	issues.append(text)


func _record_fatal(code: String) -> void:
	load_failed = true
	last_error = code
	if not issues.has(code):
		issues.append(code)


## 丢弃半成品资源但保留失败信息。用于初始加载失败或显式失败场景。
func _discard_partial_assets() -> void:
	structures.clear()
	structure_anchors.clear()
	belts.clear()
	belt_images.clear()
	items.clear()
	terrain = null
	active_pack = ""


func error_code() -> String:
	return last_error


## 显式加载某个美术包子文件夹（默认 art/inkvein_v1）。
## 失败时库保持不可用状态，由主流程展示素材加载失败页；成功则切换为当前包。
func load_pack(dir_path: String) -> bool:
	current_pack_dir = str(dir_path).trim_suffix("/")
	_clear_assets()
	var ok := _load_pack(pack_dir())
	if not ok or load_failed or not issues.is_empty():
		if last_error == "":
			_record_fatal(issues[0] if not issues.is_empty() else "pack:unknown_failure")
		_discard_partial_assets()
		return false
	active_pack = current_pack_dir.get_file()
	return true


## 首次加载当前包（默认 art/inkvein_v1）。
func load_active() -> bool:
	return load_pack(pack_dir())


## 运行时切换：先严格加载另一个包子文件夹到临时实例，成功才替换；失败保留当前画面。
func switch_pack(dir_path: String) -> bool:
	var temp = get_script().new(base_dir, false)
	temp.current_pack_dir = str(dir_path).trim_suffix("/")
	var ok: bool = temp.load_active()
	if not ok or temp.load_failed:
		last_error = temp.last_error
		return false
	_copy_from(temp)
	return true


## F9 热重载：在临时实例上严格加载，成功才整体替换，失败时旧画面与旧资源保持不动。
func reload_current() -> bool:
	return switch_pack(pack_dir())


## 美术包显示名：兼容 “墨青灵脉 / Ink-vein” 这类双语标题，界面只显示前半段。
static func display_name_of(raw_name: String) -> String:
	var out := raw_name.split("/")[0].strip_edges()
	return out if out != "" else PACK_NAME_ZH


## 发现 art/ 下所有能通过完整校验的美术包。无效/半成品目录不进入列表，也不影响当前画面。
## 每个条目：{id, name, path, dir}；按目录名排序，保证按钮顺序稳定。
static func discover_packs(base_dir_param: String) -> Array:
	var out: Array = []
	var base_abs := ProjectSettings.globalize_path(base_dir_param)
	var da := DirAccess.open(base_abs)
	if da == null:
		return out
	var script: Script = load("res://scripts/render/art_library.gd")
	var names: Array = []
	for sub in da.get_directories():
		if str(sub).begins_with("."):
			continue
		names.append(str(sub))
	names.sort()
	for sub_name in names:
		var candidate_path: String = str(base_dir_param).trim_suffix("/") + "/" + str(sub_name)
		if not FileAccess.file_exists(candidate_path.path_join("pack.json")):
			continue
		var probe = script.new(base_dir_param, false)
		probe.current_pack_dir = candidate_path
		if not probe.load_active() or probe.load_failed:
			continue
		out.append({
			"id": str(sub_name),
			"name": display_name_of(str(probe.pack_name)),
			"path": candidate_path,
			"dir": str(sub_name),
		})
	return out


static func required_structure_ids() -> Array[String]:
	# 从玩法定义推导必需建筑，避免新增建筑时忘补美术却静默缺图。
	var out: Array[String] = []
	for kind in Defs.BUILDING_KINDS.keys():
		var k := str(kind)
		if k == "lingyan_b":
			out.append_array(["lingyan_b_dormant", "lingyan_b_awake"])
		elif k == "quanyan":
			out.append_array(["quanyan_dormant", "quanyan_awake"])
		else:
			out.append(k)
	return out


static func required_belt_dirs() -> Array[String]:
	return ["right", "down", "left", "up"]


static func belt_art_key(shape: String, direction: String) -> String:
	if shape == "straight" or shape == "":
		return direction
	return shape + "_" + direction


static func required_belt_keys() -> Array[String]:
	var out: Array[String] = []
	for shape in ["straight", "left", "right"]:
		for direction in required_belt_dirs():
			out.append(belt_art_key(shape, direction))
	return out


static func required_item_ids() -> Array[String]:
	var out: Array[String] = []
	for item_id in Defs.ITEMS.keys():
		out.append(str(item_id))
	return out


func _read_manifest(dir_path: String) -> Variant:
	var path := dir_path.path_join("pack.json")
	if not FileAccess.file_exists(path):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	return parsed


func _load_pack(dir_path: String) -> bool:
	var expected_id: String = dir_path.get_file()
	if not FileAccess.file_exists(dir_path.path_join("pack.json")):
		_record_fatal("pack:missing:" + expected_id)
		return false
	var manifest: Variant = _read_manifest(dir_path)
	if typeof(manifest) != TYPE_DICTIONARY:
		_record_fatal("pack:invalid_manifest:" + expected_id)
		return false
	if str(manifest.get("schema", "")) != PACK_SCHEMA:
		_record_fatal("pack:bad_schema:" + expected_id)
		return false
	if str(manifest.get("pack_id", "")) != expected_id:
		_record_fatal("pack:id_mismatch:" + expected_id)
		return false
	var style: Variant = manifest.get("style", {})
	if typeof(style) == TYPE_DICTIONARY and str(style.get("name", "")) != "":
		pack_name = display_name_of(str(style["name"]))
	else:
		pack_name = PACK_NAME_ZH
	var assets: Variant = manifest.get("assets", {})
	if typeof(assets) != TYPE_DICTIONARY:
		_record_fatal("pack:missing_assets:" + expected_id)
		return false

	_load_structures(dir_path, assets.get("structures", null))
	_load_belts(dir_path, assets.get("belts", null))
	_load_items(dir_path, assets.get("items", null))
	_load_terrain(dir_path, assets.get("terrain", null))

	for sid in required_structure_ids():
		if not structures.has(sid):
			_issue("asset:structures:" + sid + ":missing_entry")
	for belt_key in required_belt_keys():
		if not belts.has(belt_key):
			_issue("asset:belts:" + belt_key + ":missing_entry")
	for iid in required_item_ids():
		if not items.has(iid):
			_issue("asset:items:" + iid + ":missing_entry")
	if terrain == null:
		_issue("terrain:unavailable")
	if issues.is_empty():
		return true
	_record_fatal(issues[0])
	return false


func _load_structures(dir_path: String, defs: Variant) -> void:
	if typeof(defs) != TYPE_ARRAY:
		_issue("assets:structures:not_array")
		return
	var by_path := {}
	for entry in defs:
		if typeof(entry) != TYPE_DICTIONARY:
			_issue("asset:structures:entry_not_object")
			continue
		var sid := str(entry.get("id", ""))
		if sid == "":
			_issue("asset:structures:missing_id")
			continue
		if structures.has(sid):
			_issue("asset:structures:" + sid + ":duplicate_id")
			continue
		var loaded := _load_png_entry(dir_path, entry, "asset:structures:" + sid, by_path)
		if loaded["texture"] == null:
			continue
		if not entry.has("size"):
			_issue("asset:structures:" + sid + ":missing_size")
			continue
		var anchor_arr: Variant = entry.get("anchor", null)
		if typeof(anchor_arr) != TYPE_ARRAY or anchor_arr.size() != 2:
			_issue("asset:structures:" + sid + ":bad_anchor")
			continue
		if not (typeof(anchor_arr[0]) in [TYPE_INT, TYPE_FLOAT]) or not (typeof(anchor_arr[1]) in [TYPE_INT, TYPE_FLOAT]):
			_issue("asset:structures:" + sid + ":bad_anchor")
			continue
		structures[sid] = loaded["texture"]
		structure_anchors[sid] = Vector2(float(anchor_arr[0]), float(anchor_arr[1]))


func _load_belts(dir_path: String, defs: Variant) -> void:
	if typeof(defs) != TYPE_ARRAY:
		_issue("assets:belts:not_array")
		return
	for entry in defs:
		if typeof(entry) != TYPE_DICTIONARY:
			_issue("asset:belts:entry_not_object")
			continue
		var direction := str(entry.get("direction", ""))
		if direction == "":
			_issue("asset:belts:missing_direction")
			continue
		if not required_belt_dirs().has(direction):
			_issue("asset:belts:" + direction + ":unknown_direction")
			continue
		var shape := str(entry.get("shape", "straight"))
		if shape != "straight" and shape != "left" and shape != "right":
			_issue("asset:belts:" + direction + ":unknown_shape")
			continue
		var belt_key: String = belt_art_key(shape, direction)
		if belts.has(belt_key):
			_issue("asset:belts:" + direction + ":duplicate_direction")
			continue
		var loaded := _load_png_entry(dir_path, entry, "asset:belts:" + belt_key)
		if loaded["image"] == null:
			continue
		belts[belt_key] = loaded["texture"]
		belt_images[belt_key] = loaded["image"]


func _load_items(dir_path: String, defs: Variant) -> void:
	if typeof(defs) != TYPE_ARRAY:
		_issue("assets:items:not_array")
		return
	for entry in defs:
		if typeof(entry) != TYPE_DICTIONARY:
			_issue("asset:items:entry_not_object")
			continue
		var iid := str(entry.get("id", ""))
		if iid == "":
			_issue("asset:items:missing_id")
			continue
		if items.has(iid):
			_issue("asset:items:" + iid + ":duplicate_id")
			continue
		var loaded := _load_png_entry(dir_path, entry, "asset:items:" + iid)
		if loaded["texture"] == null:
			continue
		items[iid] = loaded["texture"]


func _vec2i(value: Variant, fallback: Vector2i) -> Vector2i:
	if typeof(value) == TYPE_ARRAY and value.size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	return fallback


func _load_png_entry(dir_path: String, entry: Dictionary, issue_prefix: String, by_path: Dictionary = {}) -> Dictionary:
	var rel := str(entry.get("path", ""))
	if rel == "" or rel.begins_with("/") or rel.contains("..") or rel.contains("\\"):
		_issue(issue_prefix + ":bad_path")
		return {"texture": null, "image": null}
	if not entry.has("size"):
		_issue(issue_prefix + ":missing_size_field")
		return {"texture": null, "image": null}
	var size_arr: Variant = entry.get("size", [])
	if typeof(size_arr) != TYPE_ARRAY or size_arr.size() != 2 or int(size_arr[0]) <= 0 or int(size_arr[1]) <= 0:
		_issue(issue_prefix + ":bad_size_field")
		return {"texture": null, "image": null}
	var expected := Vector2i(int(size_arr[0]), int(size_arr[1]))
	var img: Image
	if by_path.has(rel):
		img = by_path[rel]["image"]
	else:
		var abs_path := _abs_path(dir_path.path_join(rel))
		if not FileAccess.file_exists(abs_path):
			_issue(issue_prefix + ":missing")
			return {"texture": null, "image": null}
		img = Image.load_from_file(abs_path)
		if img == null or img.is_empty():
			_issue(issue_prefix + ":decode_failed")
			return {"texture": null, "image": null}
	if img.get_size() != expected:
		_issue(issue_prefix + ":bad_size:" + str(img.get_width()) + "x" + str(img.get_height()))
		return {"texture": null, "image": null}
	if not by_path.has(rel):
		img.convert(Image.FORMAT_RGBA8)
		by_path[rel] = {"texture": ImageTexture.create_from_image(img), "image": img}
	return by_path[rel]


func _load_terrain(dir_path: String, terrain_def: Variant) -> void:
	if typeof(terrain_def) != TYPE_DICTIONARY:
		_issue("terrain:missing_definition")
		return
	var atlas_rel := str(terrain_def.get("atlas", ""))
	var layout_rel := str(terrain_def.get("layout", ""))
	if atlas_rel == "" or atlas_rel.begins_with("/") or atlas_rel.contains("..") or atlas_rel.contains("\\"):
		_issue("terrain:atlas_bad_path")
		return
	if layout_rel == "" or layout_rel.begins_with("/") or layout_rel.contains("..") or layout_rel.contains("\\"):
		_issue("terrain:layout_bad_path")
		return
	if not terrain_def.has("atlas_size") or not terrain_def.has("map_size"):
		_issue("terrain:missing_size_fields")
		return
	var atlas_path := _abs_path(dir_path.path_join(atlas_rel))
	var layout_path := _abs_path(dir_path.path_join(layout_rel))
	if not FileAccess.file_exists(atlas_path):
		_issue("terrain:atlas_missing")
		return
	if not FileAccess.file_exists(layout_path):
		_issue("terrain:layout_missing")
		return
	var atlas_img := Image.load_from_file(atlas_path)
	if atlas_img == null or atlas_img.is_empty():
		_issue("terrain:atlas_decode_failed")
		return
	var expected_atlas := _vec2i(terrain_def.get("atlas_size", []), Vector2i(-1, -1))
	if expected_atlas.x <= 0 or expected_atlas.y <= 0 or atlas_img.get_size() != expected_atlas:
		_issue("terrain:atlas_bad_size")
		return
	var tile_size := int(terrain_def.get("tile_size", 16))
	if tile_size <= 0:
		_issue("terrain:bad_tile_size")
		return
	var layout: Variant = JSON.parse_string(FileAccess.get_file_as_string(layout_path))
	if typeof(layout) != TYPE_DICTIONARY:
		_issue("terrain:layout_decode_failed")
		return
	if str(layout.get("schema", "")) != LAYOUT_SCHEMA:
		_issue("terrain:layout_bad_schema")
		return
	var map_size := _vec2i(terrain_def.get("map_size", []), Vector2i.ZERO)
	if map_size.x <= 0 or map_size.y <= 0 or map_size != _vec2i(layout.get("map_size", []), Vector2i(-1, -1)):
		_issue("terrain:map_size_mismatch")
		return
	if int(layout.get("tile_size", -1)) != tile_size:
		_issue("terrain:tile_size_mismatch")
		return
	var grid: Variant = layout.get("grid", [])
	if typeof(grid) != TYPE_ARRAY or grid.size() != map_size.y:
		_issue("terrain:bad_grid_rows")
		return
	var rects: Dictionary = {}
	var tiles_def: Variant = terrain_def.get("tiles", [])
	if typeof(tiles_def) != TYPE_ARRAY or tiles_def.is_empty():
		_issue("terrain:missing_tiles")
		return
	var atlas_size := atlas_img.get_size()
	for entry in tiles_def:
		if typeof(entry) != TYPE_DICTIONARY:
			_issue("terrain:tile_entry_not_object")
			continue
		var idx := int(entry.get("index", -1))
		var rv: Variant = entry.get("rect", [])
		if idx < 0 or typeof(rv) != TYPE_ARRAY or rv.size() != 4:
			_issue("terrain:bad_tile_entry:" + str(idx))
			continue
		if rects.has(idx):
			_issue("terrain:duplicate_tile_index:" + str(idx))
			continue
		var rect := Rect2i(int(rv[0]), int(rv[1]), int(rv[2]), int(rv[3]))
		if rect.size.x != tile_size or rect.size.y != tile_size or not Rect2i(Vector2i.ZERO, atlas_size).encloses(rect):
			_issue("terrain:bad_tile_rect:" + str(idx))
			continue
		rects[idx] = rect
	if rects.is_empty():
		_issue("terrain:no_valid_tiles")
		return
	atlas_img.convert(Image.FORMAT_RGBA8)
	var out := Image.create(map_size.x * tile_size, map_size.y * tile_size, false, Image.FORMAT_RGBA8)
	for gy in range(map_size.y):
		var row: Variant = grid[gy]
		if typeof(row) != TYPE_ARRAY or row.size() != map_size.x:
			_issue("terrain:bad_grid_row:" + str(gy))
			return
		for gx in range(map_size.x):
			var cell_idx := int(row[gx])
			if not rects.has(cell_idx):
				_issue("terrain:bad_tile_index:" + str(gx) + "," + str(gy))
				return
			out.blit_rect(atlas_img, rects[cell_idx], Vector2i(gx * tile_size, gy * tile_size))
	terrain = ImageTexture.create_from_image(out)
