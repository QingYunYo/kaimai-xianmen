extends RefCounted
## 整图境界墨雾：开放区保持清晰，域外为一整片有浮沉层次的墨海；只负责表现，不裁决可操作范围。

const GOLD := Color(0.98, 0.84, 0.55, 1.0)
const INK_BASE := Color(0.023, 0.050, 0.074, 1.0)
const INK_CORE := Color(0.012, 0.030, 0.050, 1.0)
const INK_BLUE := Color(0.055, 0.125, 0.180, 1.0)
const INK_TEAL := Color(0.070, 0.165, 0.195, 1.0)
const MIST := Color(0.61, 0.77, 0.80, 1.0)
# 土地外缘的起伏、湿润暗缘与岸线墨钩全部收在这一带宽内，小于一格的三分之一（16 / 3 px）。
const COAST_OUTWARD_MAX := 4.8
const COAST_EDGE_BASE := 0.5
const COAST_RIM_WIDTH := 1.2
const COAST_INNER_LAP := 0.8
const COAST_MIN_DEPTH := 0.3
const COAST_MAX_DEPTH := 3.7
const COAST_STRIPS := 4
const COAST_STEP := 6.0
const COAST_CORNER_SPAN := 24.0
const COAST_CORNER_STEPS := 8

var _soft: ImageTexture = null


func _soft_disc() -> ImageTexture:
	if _soft != null:
		return _soft
	var side: int = 96
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var centre := Vector2(float(side - 1), float(side - 1)) * 0.5
	for y in side:
		for x in side:
			var r: float = (Vector2(float(x), float(y)) - centre).length() / (float(side) * 0.5)
			var fall: float = pow(maxf(0.0, 1.0 - r), 2.35)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, fall))
	_soft = ImageTexture.create_from_image(img)
	return _soft


func draw_world_fog(canvas: CanvasItem, revealed: Rect2, map_size: Vector2, phase: float, wave: float = 0.0, terrain: Texture2D = null) -> void:
	var map_rect := Rect2(Vector2.ZERO, map_size)
	var shown: Rect2 = revealed.intersection(map_rect)
	if shown.size.x >= map_size.x and shown.size.y >= map_size.y:
		return
	_fill_hidden(canvas, shown, map_size)
	_draw_ink_sea(canvas, shown, map_size, phase)
	if terrain != null:
		_draw_land_coast(canvas, shown, map_size, terrain, phase)
	if wave > 0.0:
		_draw_clear_wave(canvas, shown, phase, wave)


func _fill_hidden(canvas: CanvasItem, shown: Rect2, map_size: Vector2) -> void:
	var w: float = map_size.x
	var h: float = map_size.y
	if shown.position.y > 0.0:
		canvas.draw_rect(Rect2(0.0, 0.0, w, shown.position.y), INK_BASE, true)
	if shown.end.y < h:
		canvas.draw_rect(Rect2(0.0, shown.end.y, w, h - shown.end.y), INK_BASE, true)
	if shown.position.x > 0.0:
		canvas.draw_rect(Rect2(0.0, shown.position.y, shown.position.x, shown.size.y), INK_BASE, true)
	if shown.end.x < w:
		canvas.draw_rect(Rect2(shown.end.x, shown.position.y, w - shown.end.x, shown.size.y), INK_BASE, true)


func _draw_ink_sea(canvas: CanvasItem, shown: Rect2, map_size: Vector2, phase: float) -> void:
	var tex: ImageTexture = _soft_disc()
	var step_x: float = 51.0
	var step_y: float = 43.0
	var cols: int = int(ceil(map_size.x / step_x)) + 1
	var rows: int = int(ceil(map_size.y / step_y)) + 1
	for gy in rows:
		for gx in cols:
			var seed: float = float(gx) * 1.73 + float(gy) * 2.41
			var pos := Vector2(
				(float(gx) + 0.5) * step_x + sin(seed * 2.13) * 17.0,
				(float(gy) + 0.5) * step_y + cos(seed * 1.37) * 13.0)
			pos += Vector2(sin(phase * 0.12 + seed) * 5.0, cos(phase * 0.10 + seed * 1.3) * 3.6)
			var breath: float = 0.5 + 0.5 * sin(phase * 0.19 + seed)
			var rx: float = 37.0 + 9.0 * sin(seed * 2.7) + 5.0 * breath
			var ry: float = 25.0 + 6.0 * cos(seed * 1.9 + phase * 0.08)
			if pos.x - rx < 0.0 or pos.x + rx > map_size.x or pos.y - ry < 0.0 or pos.y + ry > map_size.y:
				continue
			if _ink_cloud_bounds(pos, rx, ry).intersects(shown):
				continue
			var tone: Color = INK_TEAL if (gx + gy * 2) % 3 == 0 else INK_BLUE
			var cloud_alpha: float = 0.26 + 0.12 * breath
			_bloom(canvas, tex, pos + Vector2(sin(seed * 1.3) * 6.0, cos(seed * 2.1) * 4.0), rx, ry, tone, cloud_alpha)
			_bloom(canvas, tex, pos + Vector2(12.0 + 6.0 * sin(seed), -4.0 + 5.0 * cos(seed * 1.6)), rx * 0.48, ry * 0.72, INK_CORE, 0.64)
			if (gx * 3 + gy * 5) % 6 == 0:
				var length: float = 62.0 + 22.0 * breath
				var from: Vector2 = pos + Vector2(-length * 0.5, -ry * 0.25 + (breath - 0.5) * 15.0)
				if not _wisp_bounds(from, length).intersects(shown):
					draw_wisp(canvas, from, length, seed, phase, 0.66)
			elif (gx * 2 + gy * 3) % 7 == 0:
				_bloom(canvas, tex, pos + Vector2(-13.0, ry * 0.45), rx * 0.50, ry * 0.36, MIST, 0.09)


# 软纹理连同其位移后的第二层一起包围；碰到开放域就整团不画，避免透明边缘探入可用格。
func _ink_cloud_bounds(pos: Vector2, rx: float, ry: float) -> Rect2:
	return Rect2(pos.x - rx - 24.0, pos.y - ry - 12.0, rx * 2.0 + 48.0, ry * 2.0 + 24.0)


func _wisp_bounds(from: Vector2, length: float) -> Rect2:
	return Rect2(from.x - 2.0, from.y - 10.5, length + 4.0, 21.0)


func _bloom(canvas: CanvasItem, tex: ImageTexture, at: Vector2, rx: float, ry: float, tone: Color, alpha: float) -> void:
	canvas.draw_texture_rect(tex, Rect2(at.x - rx, at.y - ry, rx * 2.0, ry * 2.0), false, Color(tone.r, tone.g, tone.b, alpha))


func draw_wisp(canvas: CanvasItem, from: Vector2, length: float, seed: float, phase: float, strength: float = 1.0) -> void:
	var points := PackedVector2Array()
	for j in 17:
		var t: float = float(j) / 16.0
		var envelope: float = sin(t * PI)
		var x: float = t * length
		var y: float = sin(t * TAU * (0.85 + 0.18 * sin(seed)) + seed + phase * 0.36) * 7.2 * envelope
		points.append(from + Vector2(x, y))
	canvas.draw_polyline(points, Color(INK_CORE, 0.30 * strength), 3.4, true)
	var wake := PackedVector2Array()
	for j in 17:
		var t2: float = float(j) / 16.0
		var envelope2: float = sin(t2 * PI)
		var x2: float = t2 * length
		var y2: float = sin(t2 * TAU * (0.85 + 0.18 * sin(seed)) + seed + phase * 0.36) * 7.2 * envelope2
		wake.append(from + Vector2(x2, y2 - 2.1))
	canvas.draw_polyline(wake, Color(MIST, 0.20 * strength), 1.15, true)


func _periodic_catmull(values: Array, u: float) -> float:
	var count: int = values.size()
	var x: float = fposmod(u, 1.0) * float(count)
	var i: int = int(floor(x))
	var t: float = x - float(i)
	var p0: float = float(values[posmod(i - 1, count)])
	var p1: float = float(values[posmod(i, count)])
	var p2: float = float(values[posmod(i + 1, count)])
	var p3: float = float(values[posmod(i + 2, count)])
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)


func _loop_hash(cell: int, cells: int, seed: int) -> float:
	var wrapped: int = posmod(cell, cells)
	var v: float = sin(float(wrapped + 1) * 12.9898 + float(seed) * 78.233 + float(wrapped * wrapped) * 0.137) * 43758.5453
	return v - floor(v)


func _loop_noise(u: float, cells: int, seed: int) -> float:
	var x: float = fposmod(u, 1.0) * float(cells)
	var i: int = int(floor(x))
	var f: float = x - float(i)
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0)
	return lerpf(_loop_hash(i, cells, seed), _loop_hash(i + 1, cells, seed), f)


# 周界上的连续细浪：多尺度平滑起伏叠成不规则浅湾和圆缓岬尖，不留下整段笔直边。
func _coast_profile(u: float) -> float:
	var broad: float = _loop_noise(u, 13, 17)
	var rolling: float = _loop_noise(u, 31, 29)
	var curl: float = _loop_noise(u, 67, 43)
	var height: float = smoothstep(0.24, 0.76, 0.55 * broad + 0.30 * rolling + 0.15 * curl)
	return lerpf(COAST_MIN_DEPTH, COAST_MAX_DEPTH, height)


func _coast_limit(at: Vector2, normal: Vector2, map_size: Vector2) -> float:
	var margin: float = COAST_RIM_WIDTH * 0.5 + 0.25
	var limit: float = 1e9
	if normal.x > 0.0001:
		limit = minf(limit, (map_size.x - margin - at.x) / normal.x)
	elif normal.x < -0.0001:
		limit = minf(limit, (margin - at.x) / normal.x)
	if normal.y > 0.0001:
		limit = minf(limit, (map_size.y - margin - at.y) / normal.y)
	elif normal.y < -0.0001:
		limit = minf(limit, (margin - at.y) / normal.y)
	return limit


func _coast_points(shown: Rect2, map_size: Vector2) -> Array[Dictionary]:
	var points: Array[Dictionary] = []
	var x0: float = shown.position.x
	var y0: float = shown.position.y
	var x1: float = shown.end.x
	var y1: float = shown.end.y
	var w: float = shown.size.x
	var h: float = shown.size.y
	var c: float = COAST_CORNER_SPAN
	var total: float = 2.0 * (w + h) + 4.0 * c
	var top_n: int = maxi(2, int(ceil(w / COAST_STEP)))
	var side_n: int = maxi(2, int(ceil(h / COAST_STEP)))
	var corner_n: int = COAST_CORNER_STEPS
	for k in top_n:
		var t: float = float(k) / float(top_n)
		points.append({"p": Vector2(x0 + t * w, y0 - 0.5), "n": Vector2(0.0, -1.0), "s": t * w})
	for j in corner_n:
		var f: float = float(j) / float(corner_n)
		var angle: float = -PI * 0.5 + PI * 0.5 * f
		var n := Vector2(cos(angle), sin(angle))
		points.append({"p": Vector2(x1, y0) + n * 0.5, "n": n, "s": w + c * f})
	for k in side_n:
		var t: float = float(k) / float(side_n)
		points.append({"p": Vector2(x1 + 0.5, y0 + t * h), "n": Vector2(1.0, 0.0), "s": w + c + t * h})
	for j in corner_n:
		var f: float = float(j) / float(corner_n)
		var angle: float = PI * 0.5 * f
		var n := Vector2(cos(angle), sin(angle))
		points.append({"p": Vector2(x1, y1) + n * 0.5, "n": n, "s": w + c + h + c * f})
	for k in top_n:
		var t: float = float(k) / float(top_n)
		points.append({"p": Vector2(x1 - t * w, y1 + 0.5), "n": Vector2(0.0, 1.0), "s": w + c + h + c + t * w})
	for j in corner_n:
		var f: float = float(j) / float(corner_n)
		var angle: float = PI * 0.5 + PI * 0.5 * f
		var n := Vector2(cos(angle), sin(angle))
		points.append({"p": Vector2(x0, y1) + n * 0.5, "n": n, "s": 2.0 * w + h + 2.0 * c + c * f})
	for k in side_n:
		var t: float = float(k) / float(side_n)
		points.append({"p": Vector2(x0 - 0.5, y1 - t * h), "n": Vector2(-1.0, 0.0), "s": 2.0 * w + h + 2.0 * c + c + t * h})
	for j in corner_n:
		var f: float = float(j) / float(corner_n)
		var angle: float = PI + PI * 0.5 * f
		var n := Vector2(cos(angle), sin(angle))
		points.append({"p": Vector2(x0, y0) + n * 0.5, "n": n, "s": 2.0 * w + 2.0 * h + 3.0 * c + c * f})
	for item in points:
		var u: float = float(item["s"]) / total
		var limit: float = _coast_limit(item["p"], item["n"], map_size)
		item["u"] = u
		item["h"] = clampf(_coast_profile(u), 0.0, maxf(0.0, limit - COAST_EDGE_BASE))
	return points


# 越近外缘越被墨色洇湿；开放格内的采样始终是原纹理乘纯白，不染色、不压暗。
func _coast_tint(distance: float, depth: float, u: float, phase: float) -> Color:
	if distance <= 0.0:
		return Color(1.0, 1.0, 1.0, 1.0)
	var t: float = clampf(distance / depth, 0.0, 1.0)
	var drift: float = _loop_noise(u, 17, 61)
	var flow: float = 0.5 + 0.5 * sin(u * TAU * 31.0 + sin(u * TAU * 5.0) * 1.3 + phase * 0.07)
	var shade: float = 0.58 - 0.11 * drift - 0.04 * flow
	var damp := Color(shade + 0.04, shade + 0.16, shade + 0.16, 1.0)
	var early := Color(0.86, 0.94, 0.90, 1.0)
	return Color(1.0, 1.0, 1.0, 1.0).lerp(early, smoothstep(0.0, 0.45, t) * 0.45).lerp(damp, smoothstep(0.22, 0.95, t))


# 亮色土地本身向雾侧起伏：贴图取世界原位，内侧与原地貌无缝相接；最外侧以细墨线收住湿缘。
func _draw_land_coast(canvas: CanvasItem, shown: Rect2, map_size: Vector2, terrain: Texture2D, phase: float) -> void:
	var points: Array[Dictionary] = _coast_points(shown, map_size)
	var count: int = points.size()
	if count < 3:
		return
	var tex_size := Vector2(terrain.get_size())
	var rim := PackedVector2Array()
	for i in count:
		var a: Dictionary = points[i]
		var b: Dictionary = points[(i + 1) % count]
		var pa: Vector2 = a["p"]
		var pb: Vector2 = b["p"]
		var na: Vector2 = a["n"]
		var nb: Vector2 = b["n"]
		var ha: float = float(a["h"])
		var hb: float = float(b["h"])
		var ba: Vector2 = pa - na * COAST_INNER_LAP
		var bb: Vector2 = pb - nb * COAST_INNER_LAP
		var oa: Vector2 = pa + na * ha
		var ob: Vector2 = pb + nb * hb
		rim.append(oa)
		var ua: float = float(a["u"])
		var ub: float = float(b["u"])
		for strip in COAST_STRIPS:
			var t0: float = float(strip) / float(COAST_STRIPS)
			var t1: float = float(strip + 1) / float(COAST_STRIPS)
			var p0: Vector2 = ba.lerp(oa, t0)
			var p1: Vector2 = ba.lerp(oa, t1)
			var p2: Vector2 = bb.lerp(ob, t1)
			var p3: Vector2 = bb.lerp(ob, t0)
			var s0: float = -COAST_INNER_LAP + (ha + COAST_INNER_LAP) * t0
			var s1: float = -COAST_INNER_LAP + (ha + COAST_INNER_LAP) * t1
			var s3: float = -COAST_INNER_LAP + (hb + COAST_INNER_LAP) * t0
			var s2: float = -COAST_INNER_LAP + (hb + COAST_INNER_LAP) * t1
			var c0: Color = _coast_tint(s0, ha, ua, phase)
			var c1: Color = _coast_tint(s1, ha, ua, phase)
			var c2: Color = _coast_tint(s2, hb, ub, phase)
			var c3: Color = _coast_tint(s3, hb, ub, phase)
			canvas.draw_primitive(PackedVector2Array([p0, p1, p2]), PackedColorArray([c0, c1, c2]), PackedVector2Array([p0 / tex_size, p1 / tex_size, p2 / tex_size]), terrain)
			canvas.draw_primitive(PackedVector2Array([p0, p2, p3]), PackedColorArray([c0, c2, c3]), PackedVector2Array([p0 / tex_size, p2 / tex_size, p3 / tex_size]), terrain)
	if rim.size() >= 3:
		rim.append(rim[0])
		canvas.draw_polyline(rim, Color(INK_CORE, 0.92), COAST_RIM_WIDTH, true)


func _draw_clear_wave(canvas: CanvasItem, shown: Rect2, phase: float, wave: float) -> void:
	var alpha: float = sin(clampf(wave, 0.0, 1.0) * PI)
	if alpha <= 0.01:
		return
	# 金屑只沿新开放边界向外散落，留在已解锁格之外的墨域中。
	var perimeter_count: int = 48
	for i in perimeter_count:
		var t: float = float(i) / float(perimeter_count)
		var perimeter: float = 2.0 * (shown.size.x + shown.size.y)
		var d: float = t * perimeter
		var point: Vector2 = Vector2(shown.position.x, shown.position.y)
		if d <= shown.size.x:
			point.x += d
		elif d <= shown.size.x + shown.size.y:
			point.x = shown.end.x
			point.y += d - shown.size.x
		elif d <= 2.0 * shown.size.x + shown.size.y:
			point.x = shown.end.x - (d - shown.size.x - shown.size.y)
			point.y = shown.end.y
		else:
			point.y = shown.end.y - (d - 2.0 * shown.size.x - shown.size.y)
		var spark: float = 0.5 + 0.5 * sin(float(i) * 2.27 + phase * 2.4)
		var outward := (point - shown.get_center()).normalized()
		var p: Vector2 = point + outward * (4.0 + 10.0 * spark) + Vector2(sin(phase + i) * 2.0, cos(phase * 0.8 + i) * 2.0)
		var col: Color = GOLD if i % 3 == 0 else MIST
		canvas.draw_circle(p, 1.05 + 0.65 * spark, Color(col, alpha * (0.52 if i % 3 == 0 else 0.26)), true, -1.0, true)
