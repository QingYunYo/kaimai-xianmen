extends RefCounted
## 整图境界墨雾：开放区保持清晰，域外为一整片有浮沉层次的墨海；只负责表现，不裁决可操作范围。

const GOLD := Color(0.98, 0.84, 0.55, 1.0)
const INK_BASE := Color(0.023, 0.050, 0.074, 1.0)
const INK_CORE := Color(0.012, 0.030, 0.050, 1.0)
const INK_BLUE := Color(0.055, 0.125, 0.180, 1.0)
const INK_TEAL := Color(0.070, 0.165, 0.195, 1.0)
const HAZE := Color(0.24, 0.42, 0.51, 1.0)
const MIST := Color(0.61, 0.77, 0.80, 1.0)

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
	_draw_boundary_clouds(canvas, shown, map_size, phase)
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


func _boundary_billow(canvas: CanvasItem, point: Vector2, radius: float, phase: float, seed: float, inward: Vector2) -> void:
	# 云团只在雾域一侧起伏；裁掉朝开放域膨胀的部分，不以软边或透明度侵入可用格。
	var tangent := Vector2(-inward.y, inward.x)
	var drift: float = sin(phase * 0.31 + seed) * 1.8
	var centre: Vector2 = point - inward * (radius * 0.24) + tangent * (sin(seed * 2.2) * 4.2 + drift)
	var shape := PackedVector2Array()
	var lobes: int = 24
	for i in lobes:
		var a: float = TAU * float(i) / float(lobes)
		var swell: float = 1.0 + 0.20 * sin(a * 3.0 + seed * 1.9) + 0.13 * sin(a * 5.0 - seed * 0.83 + phase * 0.07)
		shape.append(centre + Vector2(cos(a), sin(a)) * radius * swell)
	var clipped: PackedVector2Array = _clip_outside(shape, point, inward)
	if clipped.size() < 3:
		return
	var tone: Color = Color(0.050, 0.121, 0.169, 1.0) if int(floor(seed * 3.0)) % 2 == 0 else Color(0.053, 0.132, 0.166, 1.0)
	canvas.draw_colored_polygon(clipped, tone)


func _draw_boundary_clouds(canvas: CanvasItem, shown: Rect2, map_size: Vector2, phase: float) -> void:
	var map_rect := Rect2(Vector2.ZERO, map_size)
	var edges: Array[Dictionary] = [
		{"a": Vector2(shown.position.x, shown.position.y), "in": Vector2(0.0, 1.0), "horizontal": true, "len": shown.size.x, "open": shown.position.y > 0.5},
		{"a": Vector2(shown.position.x, shown.end.y), "in": Vector2(0.0, -1.0), "horizontal": true, "len": shown.size.x, "open": shown.end.y < map_size.y - 0.5},
		{"a": Vector2(shown.position.x, shown.position.y), "in": Vector2(1.0, 0.0), "horizontal": false, "len": shown.size.y, "open": shown.position.x > 0.5},
		{"a": Vector2(shown.end.x, shown.position.y), "in": Vector2(-1.0, 0.0), "horizontal": false, "len": shown.size.y, "open": shown.end.x < map_size.x - 0.5},
	]
	var edge_index: int = 0
	for edge in edges:
		edge_index += 1
		if not bool(edge["open"]):
			continue
		var a: Vector2 = edge["a"]
		var inward: Vector2 = edge["in"]
		var tangent := Vector2(-inward.y, inward.x)
		var length: float = float(edge["len"])
		var count: int = maxi(1, int(ceil(length / 13.0)))
		for i in count + 1:
			var t: float = float(i) / float(count)
			var along: float = t * length + sin(float(i) * 2.7 + float(edge_index)) * 5.0
			var seed: float = float(i) * 1.91 + float(edge_index) * 3.17
			var point: Vector2 = a + (Vector2(1.0, 0.0) if bool(edge["horizontal"]) else Vector2(0.0, 1.0)) * along
			var radius: float = clampf(18.0 + 7.0 * sin(seed * 0.73 + phase * 0.26) + 4.0 * sin(seed * 2.3), 11.0, 29.0)
			if not map_rect.grow(radius * 0.68).has_point(point):
				continue
			_boundary_billow(canvas, point, radius, phase, seed, inward)
			if i % 9 == 3:
				var from: Vector2 = point + tangent * 4.0 - inward * (radius * 0.48)
				var wisp_length: float = 27.0 + radius * 0.4
				if not _wisp_bounds(from, wisp_length).intersects(shown):
					draw_wisp(canvas, from, wisp_length, seed + 1.4, phase + float(edge_index), 0.42)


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
