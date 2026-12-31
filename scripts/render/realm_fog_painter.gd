extends RefCounted
## 整图境界墨雾：开放区保持清晰，域外为一整片有浮沉层次的墨海；只负责表现，不裁决可操作范围。

const GOLD := Color(0.98, 0.84, 0.55, 1.0)
const INK_BASE := Color(0.023, 0.050, 0.074, 1.0)
const INK_CORE := Color(0.012, 0.030, 0.050, 1.0)
const INK_BLUE := Color(0.055, 0.125, 0.180, 1.0)
const INK_TEAL := Color(0.070, 0.165, 0.195, 1.0)
const HAZE := Color(0.24, 0.42, 0.51, 1.0)
const MIST := Color(0.61, 0.77, 0.80, 1.0)
const SHOAL := Color(0.116, 0.268, 0.250, 1.0)
const SHOAL_COOL := Color(0.080, 0.202, 0.244, 1.0)
const SHOAL_BODY := Color(0.052, 0.132, 0.164, 1.0)
const SHORE_STRIPS := 5
# 墨岸岬湾：沿周界排布的非等距墨岬，各有偏斜的肩宽、岬长和尖圆，彼此留出回湾缺口。
# 每项为 [中心 u, 左肩宽, 右肩宽, 高度 px, 肩部饱满度, 岬尖收束]，不按四边等量分布。
const SHORE_LOBES := [
	[0.160, 0.060, 0.080, 61.0, 1.35, 1.15],
	[0.204, 0.027, 0.024, 21.0, 1.40, 1.24],
	[0.365, 0.075, 0.105, 51.0, 1.45, 1.18],
	[0.585, 0.060, 0.085, 72.0, 1.30, 1.08],
	[0.667, 0.060, 0.065, 29.0, 1.50, 1.20],
	[0.815, 0.050, 0.085, 47.0, 1.50, 1.15],
	[0.940, 0.030, 0.040, 31.0, 1.35, 1.20],
]
# 回湾缺口：[中心 u, 半宽 u, 下切强度]。顺着大岬向内咬回，把整块凸起分成粗细不一的小岬与深湾。
const SHORE_NOTCHES := [
	[0.184, 0.014, 0.94],
	[0.348, 0.011, 0.93],
	[0.408, 0.010, 0.62],
	[0.625, 0.012, 0.94],
	[0.684, 0.009, 0.82],
	[0.845, 0.012, 0.93],
	[0.920, 0.010, 0.86],
]
const SHORE_CORNER_SPAN := 36.0
const SHORE_CORNER_STEPS := 8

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


func draw_world_fog(canvas: CanvasItem, revealed: Rect2, map_size: Vector2, phase: float, wave: float = 0.0) -> void:
	var map_rect := Rect2(Vector2.ZERO, map_size)
	var shown: Rect2 = revealed.intersection(map_rect)
	if shown.size.x >= map_size.x and shown.size.y >= map_size.y:
		return
	_fill_hidden(canvas, shown, map_size)
	_draw_ink_sea(canvas, shown, map_size, phase)
	_draw_shore(canvas, shown, map_size, phase)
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


func _clip_outside(shape: PackedVector2Array, boundary: Vector2, inward: Vector2) -> PackedVector2Array:
	# 保留半平面 dot(v - boundary, inward) <= 0 的部分；边线略退到雾域外，避免抗锯齿或栅格化沾染可用格。
	var clipped := PackedVector2Array()
	var origin: Vector2 = boundary - inward * 0.5
	var count: int = shape.size()
	for i in count:
		var a: Vector2 = shape[i]
		var b: Vector2 = shape[(i + 1) % count]
		var da: float = (a - origin).dot(inward)
		var db: float = (b - origin).dot(inward)
		if da <= 0.0:
			clipped.append(a)
		if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
			clipped.append(a.lerp(b, da / (da - db)))
	return clipped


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


func _shore_profile(u: float) -> float:
	var bend: float = u + 0.011 * sin(u * TAU * 3.0 + 1.3) + 0.005 * sin(u * TAU * 7.0 + 0.4)
	var base: float = 0.0
	for lobe in SHORE_LOBES:
		var centre: float = float(lobe[0]) - 0.0
		var d: float = fposmod(bend - centre + 0.5, 1.0) - 0.5
		var span: float = float(lobe[1]) if d < 0.0 else float(lobe[2])
		if absf(d) >= span:
			continue
		var q: float = absf(d) / span
		var shoulder: float = pow(maxf(0.0, 1.0 - pow(q, float(lobe[4]))), float(lobe[5]))
		base += float(lobe[3]) * shoulder
	if base <= 0.02:
		return 0.0
	# 回湾向内切回，切得深的地方露出原墨海，直到贴岸只剩深墨。
	var bite: float = 0.0
	for notch in SHORE_NOTCHES:
		var nd: float = fposmod(bend - float(notch[0]) + 0.5, 1.0) - 0.5
		var nspan: float = float(notch[1])
		if absf(nd) >= nspan:
			continue
		var nq: float = absf(nd) / nspan
		bite = maxf(bite, float(notch[2]) * pow(maxf(0.0, 1.0 - nq * nq), 1.15))
	base *= 1.0 - bite
	if base <= 0.02:
		return 0.0
	var glow: float = smoothstep(0.0, 8.0, base)
	var medium: float = _loop_noise(u, 19, 3) * 2.0 - 1.0
	var fine: float = _loop_noise(u, 43, 7) * 2.0 - 1.0
	var grain: float = _loop_noise(u, 83, 11) * 2.0 - 1.0
	return maxf(0.0, base * (1.0 + (0.225 * medium + 0.12 * fine) * glow) + 1.35 * grain * glow)


func _shore_limit(at: Vector2, normal: Vector2, map_size: Vector2) -> float:
	var margin: float = 1.0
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


func _shore_points(shown: Rect2, map_size: Vector2) -> Array[Dictionary]:
	var points: Array[Dictionary] = []
	var x0: float = shown.position.x
	var y0: float = shown.position.y
	var x1: float = shown.end.x
	var y1: float = shown.end.y
	var w: float = shown.size.x
	var h: float = shown.size.y
	var c: float = SHORE_CORNER_SPAN
	var total: float = 2.0 * (w + h) + 4.0 * c
	var top_n: int = maxi(2, int(ceil(w / 10.0)))
	var side_n: int = maxi(2, int(ceil(h / 10.0)))
	var corner_n: int = SHORE_CORNER_STEPS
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
		var angle: float = PI * 0.5 + PI * 0.25 * f * 2.0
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
		var limit: float = _shore_limit(item["p"], item["n"], map_size)
		var coast: float = _shore_profile(u)
		item["u"] = u
		item["h"] = clampf(coast, 0.0, maxf(0.0, limit))
	return points


# 一条沿法线向外的水色剖面：贴岸浅色 → 中段较实的墨青水腹 → 外缘融入墨海。
# 岬角处 h 很小，整套水色随 gate 退净，只剩深墨一直贴到岸线。
func _shore_wash(u: float, h: float, t: float, phase: float) -> Color:
	var depth: float = clampf(t, 0.0, 1.0)
	var lift: float = smoothstep(9.0, 40.0, h)
	var body_gate: float = smoothstep(5.0, 25.0, h)
	var drift: float = _loop_noise(u, 7, 29)
	var gentle: float = _loop_noise(u, 13, 31) * 2.0 - 1.0
	var tone_mix: float = clampf(drift * 0.72 + gentle * 0.28, 0.0, 1.0)
	var near: Color = SHOAL.lerp(SHOAL_COOL, tone_mix)
	var body: Color = SHOAL_BODY.lerp(SHOAL_COOL.darkened(0.26), 0.22 + 0.36 * drift)
	# 沿水势斜向抚过的干湿笔痕：只改明度，不另起同心轮廓。
	var flow: float = _loop_noise(u + depth * 0.13, 29, 41) * 2.0 - 1.0
	var striate: float = _loop_noise(u - depth * 0.07, 57, 43) * 2.0 - 1.0
	var wash_light: float = 1.0 + (0.14 * flow + 0.055 * striate) * smoothstep(0.06, 0.3, depth) * (1.0 - smoothstep(0.78, 0.96, depth))
	body = Color(clampf(body.r * wash_light, 0.0, 1.0), clampf(body.g * wash_light, 0.0, 1.0), clampf(body.b * wash_light, 0.0, 1.0), 1.0)
	var shallow: float = smoothstep(0.0, 0.36, depth)
	var outer: float = smoothstep(0.79, 1.0, depth)
	var inner_col: Color = INK_BASE.lerp(near, lift)
	var body_col: Color = INK_BASE.lerp(body, body_gate)
	var wash: Color = inner_col.lerp(body_col, shallow)
	return wash.lerp(INK_BASE, outer)


func _shore_break_a(u: float, phase: float) -> float:
	return 0.035 * sin(u * TAU * 4.0 + phase * 0.17) + 0.022 * sin(u * TAU * 9.0 - phase * 0.11)


func _draw_shore(canvas: CanvasItem, shown: Rect2, map_size: Vector2, phase: float) -> void:
	var points: Array[Dictionary] = _shore_points(shown, map_size)
	var count: int = points.size()
	if count < 3:
		return
	for i in count:
		var a: Dictionary = points[i]
		var b: Dictionary = points[(i + 1) % count]
		var ha: float = float(a["h"])
		var hb: float = float(b["h"])
		if ha < 0.15 or hb < 0.15:
			continue
		var pa: Vector2 = a["p"]
		var pb: Vector2 = b["p"]
		var na: Vector2 = a["n"]
		var nb: Vector2 = b["n"]
		var ua: float = float(a["u"])
		var ub: float = float(b["u"])
		var lift_a: float = clampf(1.0 + _shore_break_a(ua, phase), 0.86, 1.14)
		var lift_b: float = clampf(1.0 + _shore_break_a(ub, phase), 0.86, 1.14)
		for strip in SHORE_STRIPS:
			var t0: float = float(strip) / float(SHORE_STRIPS)
			var t1: float = float(strip + 1) / float(SHORE_STRIPS)
			var quad := PackedVector2Array()
			quad.append(pa + na * (ha * t0))
			quad.append(pa + na * (ha * t1))
			quad.append(pb + nb * (hb * t1))
			quad.append(pb + nb * (hb * t0))
			var colors := PackedColorArray()
			colors.append(_shore_wash(ua, ha * lift_a, t0, phase))
			colors.append(_shore_wash(ua, ha * lift_a, t1, phase))
			colors.append(_shore_wash(ub, hb * lift_b, t1, phase))
			colors.append(_shore_wash(ub, hb * lift_b, t0, phase))
			canvas.draw_polygon(quad, colors)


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
