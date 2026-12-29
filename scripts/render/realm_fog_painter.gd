extends RefCounted
## 墨色境界雾：以流动的墨云、游丝与金印封住尚未显形的三处原位。

const Loc := preload("res://scripts/i18n.gd")

const GOLD := Color(0.98, 0.84, 0.55, 1.0)
const GOLD_DIM := Color(0.69, 0.61, 0.42, 1.0)
const INK_CORE := Color(0.025, 0.052, 0.085, 1.0)
const INK_BLUE := Color(0.060, 0.120, 0.175, 1.0)
const INK_TEAL := Color(0.075, 0.155, 0.185, 1.0)
const HAZE := Color(0.22, 0.38, 0.48, 1.0)
const MIST := Color(0.62, 0.78, 0.81, 1.0)
const LOCK_ROWS: Array[String] = ["..###..", ".#...#.", ".#...#.", "#######", "#..#..#", "#..#..#", "#######"]


func draw_site(canvas: CanvasItem, site: Dictionary, phase: float, font: Font, strength: float = 1.0, dissolve: float = 0.0) -> void:
	var kind: String = str(site.get("kind", ""))
	var origin: Vector2i = site.get("origin", Vector2i.ZERO)
	var centre: Vector2 = Vector2(origin) * 16.0 + Vector2(16.0, 16.0)
	var d: float = clampf(dissolve, 0.0, 1.0)
	var a: float = clampf(strength, 0.0, 1.0) * pow(1.0 - d, 1.35)
	if a <= 0.002:
		return
	var shift: float = 0.0 if kind == "lingyan_b" else (1.9 if kind == "xuanyin_field" else 3.8)
	var flow: float = phase * 0.72 + shift + d * 1.9
	var grow: float = 1.0 + d * 0.28
	# 三处墨云各取不同卷向与尾势，避免成为同一枚徽章的镜像复制。
	var curl: float = 1.0 if kind == "lingyan_b" else (-1.0 if kind == "xuanyin_field" else 0.42)
	_draw_outer_haze(canvas, centre, flow, a, shift, grow, curl)
	_draw_ribbons(canvas, centre, flow, a, shift, grow, true, curl)
	_draw_ink_body(canvas, centre, flow, a, shift, grow, curl)
	_draw_wisps(canvas, centre, flow, a, shift, grow, curl)
	_draw_ribbons(canvas, centre, flow, a, shift, grow, false, curl)
	if d > 0.0:
		_draw_release_sparks(canvas, centre, d, shift)
	var seal_a: float = clampf(1.0 - d * 3.6, 0.0, 1.0) * clampf(strength, 0.0, 1.0)
	if seal_a > 0.0:
		_draw_seal(canvas, centre, phase, seal_a)
		_draw_tag(canvas, centre, font, seal_a)


func _soft_blob(canvas: CanvasItem, at: Vector2, radius: float, rgb: Color, ring_alpha: float) -> void:
	for ring in range(6, 0, -1):
		var t: float = float(ring) / 6.0
		canvas.draw_circle(at, radius * t, Color(rgb, ring_alpha), true, -1.0, true)


func _draw_outer_haze(canvas: CanvasItem, centre: Vector2, flow: float, a: float, shift: float, grow: float, curl: float) -> void:
	for i in 9:
		var ang: float = TAU * float(i) / 9.0 + sin(flow * 0.45 + i * 1.7 + shift) * 0.32
		var pos: Vector2 = centre + Vector2(cos(ang) * 25.0, sin(ang) * 16.5) * grow
		pos += Vector2(sin(flow * 0.83 + i * 1.31 + shift) * 2.2, cos(flow * 0.62 + i * 1.93) * 1.4)
		var radius: float = (12.4 + 2.4 * sin(i * 2.13 + shift + flow * 0.36)) * grow
		_soft_blob(canvas, pos, radius, HAZE, a * 0.035)
	var tail: float = 0.5 + 0.5 * sin(flow * 0.31 + shift)
	var tail_at: Vector2 = centre + Vector2(-curl * (30.0 + 4.0 * tail), 4.0 + 5.0 * tail) * grow
	_soft_blob(canvas, tail_at, 8.5 * grow, HAZE, a * 0.055)


func _draw_ink_body(canvas: CanvasItem, centre: Vector2, flow: float, a: float, shift: float, grow: float, curl: float) -> void:
	for i in 10:
		var ang: float = TAU * float(i) / 10.0 + 0.31 * sin(i * 1.61 + shift) * curl
		var orbit: float = 0.43 + 0.13 * sin(i * 2.37 + shift + (0.6 if curl < 0.0 else 0.0))
		var pos: Vector2 = centre + Vector2(cos(ang) * 20.5, sin(ang) * 11.5) * (orbit * 2.0 * grow)
		pos += Vector2(sin(flow * 0.76 + i * 1.9 + shift) * 2.2, cos(flow * 0.58 + i * 1.37) * 1.25)
		var radius: float = (11.0 + 2.1 * sin(i * 1.73 + shift + flow * 0.5)) * grow
		var tone: Color = INK_TEAL if i % 3 == 0 else INK_BLUE
		_soft_blob(canvas, pos, radius, tone, a * 0.096)
		var core_pos: Vector2 = centre.lerp(pos, 0.62)
		core_pos.x += sin(flow * 0.51 + i * 2.1 + shift) * 1.3
		_soft_blob(canvas, core_pos, radius * 0.78, INK_CORE, a * 0.14)
	var drift: float = 0.5 + 0.5 * sin(flow * 0.29 + shift * 1.7)
	var ink_tail: Vector2 = centre + Vector2(-curl * (27.0 + 5.0 * drift), 3.5 - 4.5 * drift) * grow
	_soft_blob(canvas, ink_tail, 7.8 * grow, INK_BLUE, a * 0.15)
	_soft_blob(canvas, ink_tail + Vector2(-curl * 3.0, 1.4), 4.3 * grow, INK_CORE, a * 0.12)


func _draw_wisps(canvas: CanvasItem, centre: Vector2, flow: float, a: float, shift: float, grow: float, curl: float) -> void:
	for i in 7:
		var ang: float = TAU * float(i) / 7.0 + (flow * 0.22 + shift) * curl
		var pos: Vector2 = centre + Vector2(cos(ang) * 21.0, sin(ang) * 10.5 + sin(flow * 0.9 + i) * 1.8) * grow
		var radius: float = (4.3 + 1.8 * sin(i * 2.2 + flow * 0.65)) * grow
		_soft_blob(canvas, pos, radius, MIST, a * 0.048)
	var fleck: Vector2 = centre + Vector2(curl * 25.0, -8.5 + 1.6 * sin(flow * 0.54 + shift)) * grow
	_soft_blob(canvas, fleck, 2.0 * grow, MIST, a * 0.11)


func _draw_ribbons(canvas: CanvasItem, centre: Vector2, flow: float, a: float, shift: float, grow: float, under: bool, curl: float) -> void:
	for strand in 3:
		var points := PackedVector2Array()
		var sweep: float = (flow * (0.53 if strand % 2 == 0 else -0.44) * curl + strand * 0.7)
		for j in 25:
			var t: float = float(j) / 24.0
			var x: float = lerpf(-31.0, 31.0, t) * grow
			var envelope: float = sin(t * PI)
			var y: float = [-5.5, 2.5, 9.0][strand] + (sin(t * TAU * 1.3 + sweep + shift) * [4.8, 6.4, 3.8][strand] + curl * (t - 0.5) * 4.5) * envelope
			x += sin(flow * 0.37 + strand * 1.6) * 1.5
			points.append(centre + Vector2(x, y * grow))
		if under:
			canvas.draw_polyline(points, Color(INK_CORE, a * 0.27), 2.6, true)
		else:
			canvas.draw_polyline(points, Color(MIST, a * 0.19), 1.05, true)
	for i in 2:
		var radius: float = 6.3 + i * 2.0
		var at: Vector2 = centre + Vector2((-8.0 + i * 14.0) * curl, -5.5 + i * 8.0) * grow
		var begin: float = flow * (0.72 + i * 0.19) + shift + i * 2.2
		canvas.draw_arc(at, radius, begin, begin + PI * 1.28 * curl, 18, Color(MIST, a * 0.27), 1.15, true)


func _draw_seal(canvas: CanvasItem, centre: Vector2, phase: float, seal_a: float) -> void:
	var at: Vector2 = centre + Vector2(0.0, -1.0 + sin(phase * 1.45) * 0.65)
	_soft_blob(canvas, at, 14.5, Color(0.95, 0.79, 0.45, 1.0), seal_a * 0.035)
	canvas.draw_circle(at, 10.6, Color(0.035, 0.075, 0.105, 0.955 * seal_a), true, -1.0, true)
	canvas.draw_arc(at, 10.7, 0.0, TAU, 32, Color(GOLD_DIM, 0.78 * seal_a), 1.2, true)
	canvas.draw_arc(at, 8.55, 0.0, TAU, 28, Color(GOLD_DIM, 0.48 * seal_a), 0.8, true)
	for i in 4:
		var begin: float = phase * 0.36 + float(i) * TAU / 4.0 + PI * 0.15
		canvas.draw_arc(at, 13.1, begin, begin + 0.73, 10, Color(GOLD_DIM, 0.58 * seal_a), 1.05, true)
	_draw_pixel_lock(canvas, at + Vector2(0.0, 0.25), 1.14, Color(0.98, 0.86, 0.64, seal_a))


func _draw_pixel_lock(canvas: CanvasItem, centre: Vector2, px: float, col: Color) -> void:
	var origin: Vector2 = (centre - Vector2(3.5 * px, 3.5 * px)).round()
	for r in range(LOCK_ROWS.size()):
		var row: String = LOCK_ROWS[r]
		for c in range(row.length()):
			if row.substr(c, 1) == "#":
				canvas.draw_rect(Rect2(origin + Vector2(c * px, r * px), Vector2(px, px)), col, true)


func _draw_tag(canvas: CanvasItem, centre: Vector2, font: Font, seal_a: float) -> void:
	var tag_w: float = 58.0
	var tag_rect := Rect2(round(centre.x - tag_w * 0.5), round(centre.y + 13.0), tag_w, 15.0)
	canvas.draw_rect(tag_rect, Color(0.028, 0.056, 0.082, 0.94 * seal_a), true)
	canvas.draw_rect(tag_rect, Color(0.78, 0.70, 0.49, 0.92 * seal_a), false, 1.0)
	if font != null:
		canvas.draw_string(font, Vector2(tag_rect.position.x, tag_rect.position.y + 11.3), Loc.t("view.locked_tag"), HORIZONTAL_ALIGNMENT_CENTER, tag_w, 10, Color(0.95, 0.88, 0.68, seal_a))


func _draw_release_sparks(canvas: CanvasItem, centre: Vector2, d: float, shift: float) -> void:
	var fade: float = sin(clampf(d, 0.0, 1.0) * PI)
	var radius: float = 12.0 + 28.0 * d
	canvas.draw_arc(centre, radius, 0.0, TAU, 36, Color(GOLD, fade * 0.52), 1.4, true)
	for i in 16:
		var ang: float = TAU * float(i) / 16.0 + shift + d * 0.72
		var dist: float = radius + 2.5 + 4.0 * sin(i * 2.1 + d * 5.0)
		var pos: Vector2 = centre + Vector2(cos(ang) * dist, sin(ang) * dist * 0.68 - 12.0 * d)
		var warm: Color = GOLD if i % 3 == 0 else MIST
		canvas.draw_circle(pos, 1.15 + 0.55 * sin(i * 1.7 + d * 8.0), Color(warm, fade * (0.62 if i % 3 == 0 else 0.38)), true, -1.0, true)
