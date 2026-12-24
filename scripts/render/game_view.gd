extends Node2D
## 墨青灵脉渲染层：只使用 ArtLibrary 从 art/<美术包>/ 加载的像素素材（无程序化回退）。
## 绘制层次：地貌底图 → 地面遮罩 → 灵渠静态砖块 → 物体层（灵渠上的物品、建筑、灵泉/灵眼地标统一按视觉底边 y 从高到低绘制）
## → 粒子与文字反馈 → 破境光环 → 悬停/幽灵预览。视觉底边越靠下的物体后画，覆盖靠上的物体。

const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const ArtLibrary := preload("res://scripts/render/art_library.gd")

var world = null
var art = null
var tool_id: String = ""
var hover_tile: Vector2i = Vector2i(-1, -1)
var hover_footprint: Vector2i = Vector2i.ONE
var selected = null
## 拆除模式：鼠标悬停时给可拆目标红色描边；按住拖动时绘制框选矩形（红框 + 淡红半透明）。
var demolish_mode: bool = false
var demolish_box: Rect2i = Rect2i()
var _font: Font = null
var _time: float = 0.0
var _texture: Texture2D = null
var _belts_layer: Image = null
var _animated_belts: Dictionary = {}
var _last_step: int = 0
var _belt_revision: int = -1
var _fade_in: float = 1.0
var _last_goal: int = 0
var _fx: Array = []
var _world_time: float = 0.0
var _last_world_tick: int = -1
var _textures: Dictionary = {}
var _terrain_mask: Texture2D = null
var _rift_seen: bool = false
var _grade_seen: bool = false
var _vein_awake_seen: bool = false
var _seed: int = 0
const PIXEL_ZOOM := 3.0
const BASE_BELT := 6.0
const BASE_GROUND := 2.0


func _ready() -> void:
	if art == null:
		art = ArtLibrary.new("res://art")
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "sans-serif"])
	sf.font_weight = 500
	_font = sf
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if world != null:
		_rift_seen = bool(world.sect_first_breakthrough_done)
		_grade_seen = _rift_seen
		_vein_awake_seen = bool(world.vein_awake)
		_last_goal = world.elapsed_ticks
		_last_step = world.elapsed_ticks
	_build_texture()
	set_process(true)


func _process(delta: float) -> void:
	if world == null:
		return
	_time = _time + delta if not get_tree().paused else _time
	if world.elapsed_ticks != _last_world_tick:
		_last_world_tick = world.elapsed_ticks
		_world_time += Defs.TICK
	if not _rift_seen and world.sect_first_breakthrough_done:
		_rift_seen = true
		_spawn_fx("rift", Vector2(Defs.LINGYAN_B_ORIGIN) * Defs.TILE + Vector2(16, 16))
	if not _grade_seen and world.sect_first_breakthrough_done:
		_grade_seen = true
		_spawn_fx("grade", Vector2(Defs.LINGYAN_B_ORIGIN) * Defs.TILE + Vector2(16, 16))
	if not _vein_awake_seen and world.vein_awake:
		_vein_awake_seen = true
		_spawn_fx("vein", Vector2(Defs.VEIN_ORIGIN) * Defs.TILE + Vector2(16, 16))
	for i in range(_fx.size() - 1, -1, -1):
		var item: Dictionary = _fx[i]
		item["age"] = float(item["age"]) + (0.0 if get_tree().paused else delta)
		if float(item["age"]) >= float(item["duration"]):
			_fx.remove_at(i)
	_redraw_belts()
	queue_redraw()


func _draw() -> void:
	if world == null or _texture == null or art == null or not art.is_ready():
		return
	var ts: float = Defs.TILE
	draw_texture_rect(_texture, Rect2(0.0, 0.0, ts * Defs.MAP_SIZE.x, ts * Defs.MAP_SIZE.y), false)
	if _terrain_mask != null:
		draw_texture_rect(_terrain_mask, Rect2(0.0, 0.0, ts * Defs.MAP_SIZE.x, ts * Defs.MAP_SIZE.y), false)
	_draw_belts(ts)
	_draw_objects(ts)
	_draw_fx(ts)
	_draw_breakthrough_fx(ts)
	_draw_ghost_and_cursor(ts)


## 重置新局画面状态：清粒子、清灵渠缓存、把跟随镜头拉回初始位置与缩放。
## 注意：新局/演示局共用；在切换美术包（F9/错误页重试）时不移动镜头。
func reset_camera_state() -> void:
	_fx.clear()
	_textures.erase("belts")
	_belt_revision = -1
	_redraw_belts(true)
	_time = 0.0
	_world_time = 0.0
	_last_world_tick = -1
	if world != null:
		_rift_seen = bool(world.sect_first_breakthrough_done)
		_grade_seen = _rift_seen
		_vein_awake_seen = bool(world.vein_awake)
		_last_goal = world.elapsed_ticks
		_last_step = world.elapsed_ticks
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.position = Defs.CAMERA_HOME * Defs.TILE
		cam.zoom = Vector2(1.0, 1.0)
		cam.make_current()


## 切换/重载美术包成功后调用：重建底图与灵渠层，保留当前粒子与镜头状态。
func refresh_art() -> void:
	_build_texture()


func _dir_name(d: Vector2i) -> String:
	if d == Vector2i.RIGHT:
		return "right"
	if d == Vector2i.LEFT:
		return "left"
	if d == Vector2i.DOWN:
		return "down"
	return "up"


func _art_structure_tex(id: String) -> Texture2D:
	if art == null or not art.is_ready():
		return null
	var tex: Texture2D = art.structures.get(id, null)
	if tex == null:
		push_error("ArtLibrary: missing structure '%s' in pack '%s'" % [id, art.active_pack])
	return tex


func _art_item_tex(id: String) -> Texture2D:
	if art == null or not art.is_ready():
		return null
	var tex: Texture2D = art.items.get(id, null)
	if tex == null:
		push_error("ArtLibrary: missing item '%s' in pack '%s'" % [id, art.active_pack])
	return tex


## 把包内 sprites 的 bottom-center 锚点对齐到 footprint 底边中点；返回原尺寸像素矩形。
func _art_building_rect(art_id: String, origin: Vector2i, size: Vector2i, ts: float) -> Rect2:
	var tex := _art_structure_tex(art_id)
	if tex == null:
		return Rect2()
	var anchor_map := Vector2(origin) * ts + Vector2(size) * ts * Vector2(0.5, 1.0)
	var anchor: Vector2 = art.structure_anchors.get(art_id, Vector2(tex.get_width() * 0.5, tex.get_height()))
	return Rect2((anchor_map - anchor).round(), Vector2(tex.get_width(), tex.get_height()))


func _building_art_id(b) -> String:
	match b.kind:
		"quanyan":
			return "quanyan_awake" if world.vein_awake else "quanyan_dormant"
		"lingyan_b":
			return "lingyan_b_awake" if world.sect_first_breakthrough_done else "lingyan_b_dormant"
		_:
			return b.kind


func _build_texture() -> void:
	if art == null or not art.is_ready():
		_texture = null
		_terrain_mask = null
		return
	_texture = art.terrain
	_rebuild_terrain_mask()
	# 换包后灵渠图块已变，必须强制重建静态灵渠层。
	_belt_revision = -1
	_redraw_belts(true)


## 地貌障碍（外围山体 + 右下岩地）是永久不可建造区：用暗色斜纹雾层整格盖住并加小锁标。
## 在换包/开局/重载时重建一次，绘制在底图之上、灵渠与建筑之下，不是可交互的半透明天窗。
func _rebuild_terrain_mask() -> void:
	_terrain_mask = null
	if world == null or art == null or not art.is_ready():
		return
	var mw: int = Defs.MAP_SIZE.x * Defs.TILE
	var mh: int = Defs.MAP_SIZE.y * Defs.TILE
	var img := Image.create(mw, mh, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var any_blocked: bool = false
	var fill_col := Color(0.028, 0.068, 0.082, 0.88)
	var hatch_col := Color(0.14, 0.22, 0.23, 0.62)
	var lock_col := Color(0.76, 0.74, 0.58, 0.88)
	var lock_rows: Array[String] = ["..###..", ".#...#.", ".#...#.", "#######", "#..#..#", "#..#..#", "#######"]
	for cy in range(Defs.MAP_SIZE.y):
		for cx in range(Defs.MAP_SIZE.x):
			if not world.is_terrain_blocked(Vector2i(cx, cy)):
				continue
			any_blocked = true
			var ox: int = cx * 16
			var oy: int = cy * 16
			for py in range(16):
				for px in range(16):
					var col: Color = fill_col
					if posmod(px + py, 4) == 0:
						col = hatch_col
					img.set_pixel(ox + px, oy + py, col)
			# 每格中央 7×7 像素小锁：一眼看出是封锁区，而不是可选的迷雾。
			for r in range(lock_rows.size()):
				var row: String = lock_rows[r]
				for c in range(row.length()):
					if row.substr(c, 1) == "#":
						img.set_pixel(ox + 5 + c, oy + 5 + r, lock_col)
	if any_blocked:
		_terrain_mask = ImageTexture.create_from_image(img)


func _redraw_belts(force: bool = false) -> void:
	if world == null:
		return
	# Dynamic item index: items enter, move and leave belts without changing belt directions,
	# so this set must be rebuilt on every call *before* the static-layer cache early-return.
	_animated_belts.clear()
	# Keys may be removed and recreated at the same cell; explicit rebuild on input, cheap hash otherwise.
	var dir_hash: int = 0
	for c in world.belts:
		if world.belts[c].item != "":
			_animated_belts[c] = true
		var d: Vector2i = world.belts[c].dir
		dir_hash += (c.x * 73856093) ^ (c.y * 19349663) ^ (d.x * 83492791) ^ (d.y * 9746341)
	if not force and dir_hash == _belt_revision:
		return
	_belt_revision = dir_hash
	_belts_layer = Image.create(Defs.MAP_SIZE.x * 16, Defs.MAP_SIZE.y * 16, false, Image.FORMAT_RGBA8)
	_belts_layer.fill(Color(0, 0, 0, 0))
	for c in world.belts:
		if art == null or not art.is_ready():
			break
		var x: int = c.x * 16
		var y: int = c.y * 16
		var dir_name: String = _dir_name(world.belts[c].dir)
		var tile_img: Image = art.belt_images.get(dir_name, null)
		if tile_img == null:
			push_error("ArtLibrary: missing belt tile '%s' in pack '%s'" % [dir_name, art.active_pack])
			continue
		_belts_layer.blit_rect(tile_img, Rect2i(0, 0, 16, 16), Vector2i(x, y))
	_textures["belts"] = ImageTexture.create_from_image(_belts_layer)


func _draw_belts(ts: float) -> void:
	if not _textures.has("belts"):
		return
	draw_texture_rect(_textures["belts"], Rect2(0, 0, ts * Defs.MAP_SIZE.x, ts * Defs.MAP_SIZE.y), false)


## 物体层排序规则（测试直接调用此纯函数，不依赖实际绘制）：
## 视觉底边 y 越大 → 越晚绘制 → 越盖在上面；
## 底边相同：先物品(layer 0)后建筑/地标(layer 1)，再按 x、注册顺序稳定决胜。
static func drawable_before(a: Dictionary, b: Dictionary) -> bool:
	var ay: float = float(a.get("bottom_y", 0.0))
	var by: float = float(b.get("bottom_y", 0.0))
	if ay != by:
		return ay < by
	var al: int = int(a.get("layer", 1))
	var bl: int = int(b.get("layer", 1))
	if al != bl:
		return al < bl
	var ax: float = float(a.get("x", 0.0))
	var bx: float = float(b.get("x", 0.0))
	if ax != bx:
		return ax < bx
	return int(a.get("order", 0)) < int(b.get("order", 0))


## 收集本帧物体层：移动中的灵渠物品、所有建筑与灵泉/灵眼地标在同一屏面深度排序。
## 物品按精灵实际位置、建筑/地标按贴图实际视觉底边（ar.end.y）计算，不按格子中心。
func _collect_drawables(ts: float) -> Array:
	var out: Array = []
	var order: int = 0
	for cell in _animated_belts:
		if not world.belts.has(cell):
			continue
		var bc = world.belts[cell]
		if bc.item == "":
			continue
		var d: Vector2 = Vector2(bc.dir)
		var f: float = clampf(float(bc.steps) / float(Defs.belt_ticks()), 0.0, 0.82)
		var pos: Vector2 = (Vector2(cell.x + 0.5, cell.y + 0.5) * ts + d * f * ts).floor()
		out.append({
			"kind": "item",
			"layer": 0,
			"bottom_y": pos.y + 8.0,
			"x": pos.x,
			"order": order,
			"item": str(bc.item),
			"pos": pos,
		})
		order += 1
	for b in world.buildings:
		var art_id: String = _building_art_id(b)
		var tex := _art_structure_tex(art_id)
		if tex == null:
			continue
		var fsize: Vector2i = Defs.BUILDING_KINDS[b.kind]["size"]
		var ar := _art_building_rect(art_id, b.origin, fsize, ts)
		out.append({
			"kind": "building",
			"layer": 1,
			"bottom_y": ar.end.y,
			"x": ar.position.x + ar.size.x * 0.5,
			"order": order,
			"art_id": art_id,
			"b": b,
			"rect": ar,
		})
		order += 1
	out.sort_custom(func(a, b): return drawable_before(a, b))
	return out


func _draw_wild_ambient(ts: float) -> void:
	for b in world.buildings:
		var kind_def: Dictionary = Defs.BUILDING_KINDS[b.kind]
		if str(kind_def.get("category", "")) != "wild" or world.is_building_locked(b):
			continue
		var art_id: String = _building_art_id(b)
		var tex := _art_structure_tex(art_id)
		if tex == null:
			continue
		var fsize: Vector2i = kind_def["size"]
		var ar := _art_building_rect(art_id, b.origin, fsize, ts)
		var warm: bool = b.kind == "chiyang_field"
		var tint: Color = Defs.ITEMS[str(kind_def["output"])]["color"]
		var period: float = 3.8 if warm else (4.6 if b.kind == "qingya_field" else 5.2)
		var pulse: float = 0.5 + 0.5 * sin(float(world.elapsed_ticks) * Defs.TICK * TAU / period)
		var center: Vector2 = ar.position + Vector2(ar.size.x * 0.5, ar.size.y * (0.43 if warm else 0.45))
		var base_radius: float = (21.0 if warm else (11.0 if b.kind == "qingya_field" else 14.0)) + 2.0 * pulse
		for ring in range(3):
			var radius: float = base_radius * (1.0 - 0.24 * ring)
			var alpha: float = (0.026 + 0.024 * pulse) * (1.0 + 0.7 * ring)
			draw_circle(center, radius, Color(tint, alpha))


func _draw_objects(ts: float) -> void:
	_draw_wild_ambient(ts)
	for entry in _collect_drawables(ts):
		if str(entry["kind"]) == "item":
			var item_tex := _art_item_tex(str(entry["item"]))
			if item_tex == null:
				continue
			var pos: Vector2 = entry["pos"]
			# 只画物品像素图标；不加任何半透明背景底块，让图标直接落在灵渠砖面上。
			draw_texture(item_tex, pos - Vector2(8, 8))
		else:
			var b = entry["b"]
			var ar: Rect2 = entry["rect"]
			_draw_one_building(b, str(entry["art_id"]), ar)


func _draw_one_building(b, art_id: String, ar: Rect2) -> void:
	var art_tex := _art_structure_tex(art_id)
	if art_tex == null:
		return
	# 固定地标与普通建筑在同一条深度队列里：地标不再永远置顶，靠上的地标可被靠下的建筑正确遮挡。
	if b.kind in ["lingyan_a", "lingyan_b", "quanyan"]:
		draw_texture(art_tex, ar.position)
		if world.is_building_locked(b):
			_draw_locked_landmark(ar)
		if b.kind in ["lingyan_a", "lingyan_b"]:
			var awake: bool = b.kind == "lingyan_a" or world.sect_first_breakthrough_done
			if awake:
				draw_string(_font, Vector2(ar.position.x, ar.position.y - 3.0), Defs.building_short(b.kind), HORIZONTAL_ALIGNMENT_CENTER, ar.size.x, 9, Defs.COL_TEXT)
		return
	var frac: float = _progress_frac(b)
	if selected == b:
		draw_rect(ar.grow(1), Defs.COL_HIGHLIGHT, false, 1)
	draw_texture(art_tex, ar.position)
	if frac > 0.0 and b.kind != "xiulian":
		var abw: float = 24.0
		var abx: float = round(ar.position.x + ar.size.x * 0.5 - abw * 0.5)
		draw_rect(Rect2(abx, ar.end.y - 4.0, abw, 2), Color(0.03, 0.06, 0.08, 0.8), true)
		draw_rect(Rect2(abx, ar.end.y - 4.0, abw * frac, 2), Defs.COL_GOLD, true)


## 封印地标：半透明暗罩 + 中央像素锁徽 + 下方「未解锁」标签；解锁后不再绘制。
func _draw_locked_landmark(lr: Rect2) -> void:
	draw_rect(lr.grow(1.0), Color(0.025, 0.06, 0.075, 0.42), true)
	var center: Vector2 = lr.position + lr.size * 0.5
	var badge := Rect2((center - Vector2(11.0, 11.0)).round(), Vector2(22.0, 22.0))
	draw_rect(badge, Color(0.025, 0.06, 0.075, 0.88), true)
	draw_rect(badge, Color(0.72, 0.69, 0.52, 0.9), false, 1.0)
	_draw_pixel_lock(center, 2.0, Color(0.88, 0.83, 0.62, 1.0))
	# 标签放在贴图下沿之外，避开发顶栏/手札和底部工具栏。
	var tag_w: float = maxf(48.0, lr.size.x)
	var tag_rect := Rect2(round(lr.position.x + lr.size.x * 0.5 - tag_w * 0.5), round(lr.end.y + 8.0), tag_w, 15.0)
	draw_rect(tag_rect, Color(0.025, 0.06, 0.075, 0.92), true)
	draw_rect(tag_rect, Color(0.78, 0.72, 0.52, 0.95), false, 1.0)
	draw_string(_font, Vector2(tag_rect.position.x, tag_rect.position.y + 11.5), Loc.t("view.locked_tag"), HORIZONTAL_ALIGNMENT_CENTER, tag_w, 10, Color(0.93, 0.86, 0.64))


func _draw_pixel_lock(center: Vector2, px: float, col: Color) -> void:
	var rows: Array[String] = ["..###..", ".#...#.", ".#...#.", "#######", "#..#..#", "#..#..#", "#######"]
	var origin: Vector2 = (center - Vector2(3.5 * px, 3.5 * px)).round()
	for r in range(rows.size()):
		var row: String = rows[r]
		for c in range(row.length()):
			if row.substr(c, 1) == "#":
				draw_rect(Rect2(origin + Vector2(c * px, r * px), Vector2(px, px)), col, true)


func _spawn_fx(type: String, pos: Vector2, text: String = "") -> void:
	var duration: float = {"tap": 0.4, "remove": 0.3, "produce": 0.8, "unlock": 3.0, "rift": 2.5, "grade": 0.8, "vein": 2.5, "goal": 0.3}[type]
	_fx.append({"type": type, "pos": pos, "age": 0.0, "duration": duration, "text": text})


func _draw_fx(ts: float) -> void:
	var veil: float = 0.0
	for item in _fx:
		var t: float = clampf(float(item["age"]) / float(item["duration"]), 0.0, 1.0)
		var pos: Vector2 = item["pos"]
		var kind: String = str(item["type"])
		if kind == "tap":
			draw_rect(Rect2(pos - Vector2(ts, ts) * (0.25 + t), Vector2(ts, ts) * (0.5 + t * 2.0)), Color(Defs.COL_OK, 0.8 * (1.0 - t)), false, 1.0)
		elif kind == "remove":
			for j in range(4):
				draw_rect(Rect2(pos + Vector2((j - 1.5) * 8.0 * t, -8.0 * t), Vector2(2, 2)), Color(Defs.COL_OK, 0.8 * (1.0 - t)), true)
		elif kind == "produce":
			draw_string(_font, pos + Vector2(-30, -12.0 * t), str(item["text"]), HORIZONTAL_ALIGNMENT_CENTER, 60, 11, Color(Defs.COL_TEXT, 1.0 - t))
		elif kind == "rift":
			var center := pos
			draw_rect(Rect2(center - Vector2(64, 56) * minf(1.0, t * 5.0), Vector2(128, 112) * minf(1.0, t * 5.0)), Color(0.9, 0.79, 0.51, 0.18 * (1.0 - t)), true)
			for j in range(4):
				var rad: float = 4.0 + 34.0 * minf(1.0, t * 3.0) + j * 5.0
				draw_rect(Rect2(center - Vector2(rad, rad), Vector2(rad * 2, rad * 2)), Color(Defs.COL_GOLD, (0.65 - j * 0.13) * (1.0 - t)), false, 2)
		elif kind == "grade":
			for j in range(9):
				var offset := Vector2((j - 4) * 22.0, (j * 7) % 24 - 10)
				draw_rect(Rect2(pos + offset + Vector2(0, 16.0 * t), Vector2(3, 3)), Color(Defs.COL_GOLD, 1.0 - t), true)
		elif kind == "vein":
			if t < 0.2:
				var f: float = t / 0.2
				draw_rect(Rect2(pos - Vector2(15, 15) * f, Vector2(30, 30) * f), Color(0.82, 0.96, 0.83, 0.4 + 0.6 * f), false, 2)
			else:
				var ft: float = (t - 0.2) / 0.8
				var radius: float = 12.0 + 90.0 * ft
				for a in range(24):
					var ang: float = a * TAU / 24.0
					var p := pos + Vector2(cos(ang), sin(ang)) * radius
					if p.x >= 0 and p.x < Defs.MAP_SIZE.x * ts and p.y >= 0 and p.y < Defs.MAP_SIZE.y * ts:
						draw_rect(Rect2(p.floor(), Vector2(3, 3)), Color(0.91, 0.81, 0.52, (1.0 - ft) * 0.75), true)
				draw_rect(Rect2(pos - Vector2(36, 27), Vector2(72, 54)), Color(0.83, 0.96, 0.87, 0.08 * (1.0 - ft)), true)
		if kind in ["rift", "vein"]:
			veil = maxf(veil, 0.11 * sin(t * PI))
	if veil > 0.0:
		draw_rect(Rect2(0, 0, Defs.MAP_SIZE.x * ts, Defs.MAP_SIZE.y * ts), Color(1.0, 0.93, 0.75, veil), true)


# ---------------------------------------------------------------------
# 建筑
# ---------------------------------------------------------------------
func _progress_frac(b) -> float:
	if b.kind == "xiulian":
		return 0.0
	var def = Defs.BUILDING_KINDS[b.kind]
	var cat: String = str(def["category"])
	if cat == "source":
		var period: int = Defs.source_ticks(float(def["period_days"]), world.vein_awake)
		if b.kind == "lingyan_b" and not world.sect_first_breakthrough_done:
			return 0.0
		return clampf(float(b.progress_ticks) / float(period), 0.0, 1.0)
	if cat == "wild":
		return clampf(float(b.progress_ticks) / float(Defs.days_to_ticks(float(def["period_days"]))), 0.0, 1.0)
	if cat == "machine":
		var rid: String = str(b.active_recipe_id) if b.active_recipe_id != "" else str(b.recipe_id)
		if not Defs.RECIPES.has(rid):
			rid = str(def["recipe"])
		if b.crafting or b.progress_ticks > 0:
			return clampf(float(b.progress_ticks) / float(Defs.recipe_period_ticks(Defs.RECIPES[rid])), 0.0, 1.0)
	return 0.0


func _cultivation_frac(b) -> float:
	if b.occupant == -1:
		return 0.0
	var d = world.disciples[b.occupant]
	var rule: Dictionary = Defs.cultivation_rule(d.realm_tier)
	if rule.is_empty():
		return 1.0
	return clampf(float(d.cultivation) / float(int(rule["cap"])), 0.0, 1.0)


func _draw_progress_bar(rect: Rect2, frac: float, col: Color) -> void:
	draw_rect(rect, Color(0.0, 0.0, 0.0, 0.45), true)
	if frac > 0.0:
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(frac, 0.0, 1.0), rect.size.y)), col, true)


func _status_short(b) -> String:
	var def = Defs.BUILDING_KINDS[b.kind]
	var cat: String = str(def["category"])
	if cat == "source" or cat == "wild":
		var out_id: String = str(def["output"])
		return Loc.tf("view.buffer_short", [Defs.item_short(out_id), int(b.output_buf.get(out_id, 0))])
	if cat == "machine":
		var rid: String = str(b.active_recipe_id) if b.active_recipe_id != "" else str(b.recipe_id)
		if not Defs.RECIPES.has(rid):
			rid = str(def["recipe"])
		for out_id in Defs.RECIPES[rid]["outputs"]:
			return Loc.tf("view.buffer_short", [Defs.item_short(out_id), int(b.output_buf.get(out_id, 0))])
		return ""
	if cat == "cultivation":
		if b.occupant == -1:
			return Loc.t("view.status.empty")
		var d = world.disciples[b.occupant]
		var rule: Dictionary = Defs.cultivation_rule(d.realm_tier)
		if d.phase == "breaking":
			return Loc.t("view.status.breaking")
		if rule.is_empty():
			return Loc.t("view.status.jindan")
		if d.waiting_for_pill:
			return Loc.t("view.status.waiting_pill")
		return Loc.tf("view.cultivation_ratio", [d.cultivation, int(rule["cap"])])
	return ""


# ---------------------------------------------------------------------
# 破境光环（聚气内收 → 绽放外扩）
# ---------------------------------------------------------------------
func _draw_breakthrough_fx(ts: float) -> void:
	for d in world.disciples:
		if d.phase != "breaking":
			continue
		var room = d.assigned_room
		if room == null or not world.buildings.has(room):
			continue
		var rsize: Vector2i = Defs.BUILDING_KINDS["xiulian"]["size"]
		var center := Vector2((room.origin.x + rsize.x * 0.5) * ts, (room.origin.y + rsize.y * 0.5) * ts)
		if d.breakthrough_stage == "charge":
			var f: float = clampf(float(d.breakthrough_ticks) / float(Defs.days_to_ticks(Defs.BREAKTHROUGH_CHARGE_DAYS)), 0.0, 1.0)
			var rad: float = 8.0 + 10.0 * f + sin(f * PI) * 2.0
			draw_arc(center, rad, 0.0, TAU, 28, Color(1.0, 0.843, 0.416, 0.35 + 0.5 * f), 2.0)
			draw_circle(center, rad * 0.55, Color(1.0, 0.86, 0.5, 0.06 + 0.08 * f))
		else:
			var f2: float = clampf(float(d.breakthrough_ticks - Defs.days_to_ticks(Defs.BREAKTHROUGH_CHARGE_DAYS)) / float(Defs.days_to_ticks(Defs.BREAKTHROUGH_BURST_DAYS)), 0.0, 1.0)
			var rad2: float = 10.0 + 34.0 * f2
			draw_arc(center, rad2, 0.0, TAU, 36, Color(1.0, 0.843, 0.416, (1.0 - f2) * 0.95), 2.5)
			draw_arc(center, maxf(4.0, rad2 - 7.0), 0.0, TAU, 28, Color(1.0, 0.94, 0.72, (1.0 - f2) * 0.55), 1.5)
			draw_circle(center, 10.0 + 6.0 * f2, Color(1.0, 0.88, 0.55, (1.0 - f2) * 0.18))


# ---------------------------------------------------------------------
# 幽灵预览 / 悬停与选中描边
# ---------------------------------------------------------------------
func _outline_building(b, ts: float, col: Color, width: float) -> void:
	var art_id: String = _building_art_id(b)
	var tex := _art_structure_tex(art_id)
	var fsize: Vector2i = Defs.BUILDING_KINDS[b.kind]["size"]
	if tex != null:
		draw_rect(_art_building_rect(art_id, b.origin, fsize, ts), col, false, width)
	else:
		draw_rect(Rect2(b.origin.x * ts, b.origin.y * ts, fsize.x * ts, fsize.y * ts), col, false, width)


func _draw_ghost_and_cursor(ts: float) -> void:
	if demolish_mode and demolish_box.size.x > 0 and demolish_box.size.y > 0:
		var box_rect := Rect2(Vector2(demolish_box.position) * ts, Vector2(demolish_box.size) * ts)
		draw_rect(box_rect, Color(0.95, 0.30, 0.24, 0.20), true)
		draw_rect(box_rect, Color(1.0, 0.40, 0.30, 0.95), false, 1.5)
		return
	if not world.in_bounds(hover_tile):
		return
	var hb = world.building_at(hover_tile)
	if demolish_mode:
		if hb != null:
			if not world.is_building_locked(hb):
				_outline_building(hb, ts, Color(1.0, 0.38, 0.30, 0.92), 1.5)
		else:
			var dr := Rect2(hover_tile.x * ts + 1.0, hover_tile.y * ts + 1.0, ts - 2.0, ts - 2.0)
			draw_rect(dr, Color(1.0, 0.38, 0.30, 0.20), true)
			draw_rect(dr, Color(1.0, 0.38, 0.30, 0.9), false, 1.0)
		return
	# 封印地标已用暗罩/锁徽标明不可操作：不再叠加白色悬停框或红绿幽灵造成“可点”的假象。
	if hb != null and world.is_building_locked(hb):
		return
	if tool_id == "":
		if hb != null:
			_outline_building(hb, ts, Color(Defs.COL_TEXT, 0.8), 1.5)
	elif tool_id == "belt":
		if hb == null:
			var ok: bool = world.can_place_belt(hover_tile)
			var col: Color = Defs.COL_OK if ok else Defs.COL_BAD
			var rr := Rect2(hover_tile.x * ts + 1.0, hover_tile.y * ts + 1.0, ts - 2.0, ts - 2.0)
			draw_rect(rr, Color(col, 0.22), true)
			draw_rect(rr, Color(col, 0.9), false, 1.0)
	else:
		var def = Defs.BUILDING_KINDS.get(tool_id, null)
		if def != null:
			var size: Vector2i = def["size"]
			var ok2: bool = world.can_build(tool_id) and world.can_place_building(tool_id, hover_tile)
			var col2: Color = Defs.COL_OK if ok2 else Defs.COL_BAD
			var gr := Rect2(Vector2(hover_tile) * ts, Vector2(size) * ts)
			var ghost_art := _art_structure_tex(tool_id)
			if ghost_art != null:
				draw_texture(ghost_art, _art_building_rect(tool_id, hover_tile, size, ts).position, Color(1, 1, 1, 0.6))
			draw_rect(gr.grow(-1.0), Color(col2, 0.24), true)
			draw_rect(gr.grow(-1.0), Color(col2, 0.95), false, 1.0)
	var cursor_size: Vector2i = hover_footprint if tool_id != "" and tool_id != "belt" else Vector2i.ONE
	draw_rect(Rect2(Vector2(hover_tile) * ts, Vector2(cursor_size) * ts), Color(1.0, 1.0, 1.0, 0.35), false, 1.0)
