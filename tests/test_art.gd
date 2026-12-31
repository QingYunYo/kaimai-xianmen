extends RefCounted
## M2-A 美术交付检查：新资源包可加载、清单哈希一致、地貌与新地标可区分。

const ArtLibrary := preload("res://scripts/render/art_library.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func run_all(_tree: SceneTree) -> int:
	_test_pack_loads()
	_test_manifest_integrity()
	_test_sprites()
	_test_wendao_art()
	_test_wuxing_art()
	_test_xuanyin_redraw()
	_test_terrain()
	return failed


func _count_tones(image: Image, x0: int, y0: int, x1: int, y1: int, tones: Array) -> int:
	var count: int = 0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a > 0.99 and tones.has(pixel.to_rgba32() & 0xffffff):
				count += 1
	return count


func _test_wendao_art() -> void:
	var art := ArtLibrary.new()
	_check(art.structures.has("wendaotai") and art.required_structure_ids().has("wendaotai"), "r13 wendao terrace ships with the runtime pack")
	if not art.structures.has("wendaotai"):
		return
	var image: Image = (art.structures["wendaotai"] as Texture2D).get_image()
	_check(image.get_size() == Vector2i(38, 48), "wendao terrace keeps the shared 38x48 structure footprint")
	_check(art.structure_anchors.get("wendaotai", Vector2.ZERO) == Vector2(19, 48), "wendao terrace stands on the shared bottom-centre anchor [19,48]")
	var opaque: int = 0
	var clear: int = 0
	var gold: int = 0
	var cool: int = 0
	var colors := {}
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var c: Color = image.get_pixel(x, y)
			if c.a < 0.99:
				clear += 1
				continue
			opaque += 1
			colors[c.to_rgba32() & 0xffffff] = true
			if c.r > 0.6 and c.g > 0.4 and c.b < 0.65 and c.r > c.b * 1.8:
				gold += 1
			if c.g > c.r * 1.5 and c.b > c.r * 1.3:
				cool += 1
	_check(opaque >= 1200 and clear >= 400, "wendao terrace is a solid hand-pixelled silhouette with transparent surroundings (%d opaque, %d clear)" % [opaque, clear])
	_check(gold >= 90 and cool >= 250 and colors.size() >= 24, "wendao terrace reads as cool jade/teal stone warmed by copper-gold fittings (%d gold, %d cool, %d tones)" % [gold, cool, colors.size()])


func _test_wuxing_art() -> void:
	# r15：天工阁与两座玩家灵圃必须各有独立可辨的轮廓，且沿用建筑底锚。
	var art := ArtLibrary.new()
	var expected := {"tiangong_ge": [1262, 29], "qingya_lingpu": [1048, 19], "chiyang_lingpu": [1200, 20]}
	var buffers: Array = []
	for id in expected:
		var label: String = str(id)
		_check(art.structures.has(id) and art.required_structure_ids().has(id), "%s ships with the runtime pack" % label)
		if not art.structures.has(id):
			continue
		var image: Image = (art.structures[id] as Texture2D).get_image()
		var opaque: int = 0
		var clear: int = 0
		var colors := {}
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				var c: Color = image.get_pixel(x, y)
				if c.a < 0.01:
					clear += 1
				elif c.a > 0.99:
					opaque += 1
					colors[c.to_rgba32() & 0xffffff] = true
				else:
					clear = -10000
		_check(image.get_size() == Vector2i(38, 48) and opaque == 38 * 48 - clear and opaque > 0, "%s is an opaque pixel-art silhouette on transparent surroundings" % label)
		_check(art.structure_anchors.get(id, Vector2.ZERO) == Vector2(19, 48), "%s keeps bottom-centre anchor [19,48]" % label)
		_check(opaque == int(expected[id][0]) and colors.size() == int(expected[id][1]), "%s r15 silhouette and palette stay intact (%d opaque, %d tones)" % [label, opaque, colors.size()])
		buffers.append(image.get_data())
	_check(buffers.size() == 3 and buffers[0] != buffers[1] and buffers[1] != buffers[2] and buffers[0] != buffers[2], "workshop, green sprout garden and red blossom garden have distinct pixel silhouettes")


func _test_xuanyin_redraw() -> void:
	# r12：三排两列半埋参根；土环须同时包住两侧并压住前沿，冷紫参肩与短冰青芽仍清楚可辨。
	var art := ArtLibrary.new()
	var image: Image = (art.structures["xuanyin_field"] as Texture2D).get_image()
	var soil_tones: Array = [Color8(44, 33, 31).to_rgba32() & 0xffffff, Color8(73, 51, 42).to_rgba32() & 0xffffff,
		Color8(106, 70, 55).to_rgba32() & 0xffffff, Color8(143, 99, 72).to_rgba32() & 0xffffff, Color8(122, 74, 36).to_rgba32() & 0xffffff]
	var root_tones: Array = [Color8(48, 38, 63).to_rgba32() & 0xffffff, Color8(80, 56, 94).to_rgba32() & 0xffffff,
		Color8(120, 81, 126).to_rgba32() & 0xffffff, Color8(167, 119, 173).to_rgba32() & 0xffffff, Color8(214, 174, 216).to_rgba32() & 0xffffff]
	var bud_tones: Array = [Color8(27, 71, 99).to_rgba32() & 0xffffff, Color8(45, 114, 149).to_rgba32() & 0xffffff,
		Color8(84, 176, 203).to_rgba32() & 0xffffff, Color8(156, 227, 226).to_rgba32() & 0xffffff, Color8(140, 220, 200).to_rgba32() & 0xffffff]
	var positions: Array = [Vector2i(10, 17), Vector2i(27, 16), Vector2i(11, 31), Vector2i(28, 30), Vector2i(10, 44), Vector2i(27, 43)]
	_check(positions.size() == 6, "xuanyin redraw stages six half-buried plants in two columns and three rows")
	var total_soil: int = 0
	for i in range(positions.size()):
		var point: Vector2i = positions[i]
		var cx: int = point.x
		var gy: int = point.y
		var label: String = "xuanyin plant #%d at (%d,%d)" % [i + 1, cx, gy]
		var soil: int = _count_tones(image, cx - 8, gy - 2, cx + 8, gy + 3, soil_tones)
		var left: int = _count_tones(image, cx - 8, gy - 2, cx - 1, gy + 3, soil_tones)
		var right: int = _count_tones(image, cx + 1, gy - 2, cx + 8, gy + 3, soil_tones)
		var front: int = _count_tones(image, cx - 8, gy + 1, cx + 8, gy + 3, soil_tones)
		total_soil += soil
		_check(soil >= 24 and left >= 10 and right >= 10 and front >= 12, "%s has its own warm soil ring wrapping both sides and pressing the root foot (total=%d, left=%d, right=%d, front=%d)" % [label, soil, left, right, front])
		var shoulder: int = _count_tones(image, cx - 8, gy - 8, cx + 8, gy + 2, root_tones)
		_check(shoulder >= 36, "%s shows its cold-purple upper root shoulder above the front soil (%d px)" % [label, shoulder])
		var bud: int = _count_tones(image, cx - 9, gy - 12, cx + 9, gy - 4, bud_tones)
		_check(bud >= 12, "%s keeps a short ice-cyan sprout rather than tall leaves (%d px)" % [label, bud])
	_check(total_soil >= 180, "xuanyin redraw keeps six legible warm earth rings across the cool moss bed (%d soil px)" % total_soil)


func _test_pack_loads() -> void:
	var art := ArtLibrary.new()
	_check(art.is_ready(), "active art pack loads (%s)" % art.last_error)
	_check(art.active_pack == "inkvein_v1", "active pack is inkvein_v1")
	_check(art.issues.is_empty(), "pack loads without issues: %s" % str(art.issues))
	var listed: Array = ArtLibrary.discover_packs(art.base_dir)
	_check(listed.size() == 1 and str(listed[0].get("id", "")) == "inkvein_v1", "pack discovery finds M2-A pack")


func _test_manifest_integrity() -> void:
	var dir: String = ArtLibrary.new().pack_dir()
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(dir + "/pack.json"))
	_check(manifest is Dictionary, "manifest parses")
	if not manifest is Dictionary:
		return
	_check(str(manifest.get("schema", "")) == ArtLibrary.PACK_SCHEMA, "manifest schema")
	var counts: Dictionary = manifest.get("counts", {})
	_check(int(counts.get("structures", -1)) == 17, "seventeen structure sprites counted")
	_check(int(counts.get("items", -1)) == 11, "eleven item icons counted")
	_check(int(counts.get("belts", -1)) == 12 and int(counts.get("terrain_tiles", -1)) == 16, "belt and terrain counts")
	var files: Array = manifest.get("files", [])
	_check(files.size() == 51, "file inventory includes seventeen structures, eleven items, twelve belts, terrain and eight previews")
	var previews: Array = manifest.get("previews", [])
	_check(previews.has("previews/gardens.png") and FileAccess.file_exists(dir + "/previews/gardens.png"), "paired ground-garden inspection sheet is part of the pack")
	_check(previews.has("previews/m3-alpha.png") and FileAccess.file_exists(dir + "/previews/m3-alpha.png"), "M3-alpha new-item and new-field inspection sheet is part of the pack")
	_check(previews.has("previews/wendao-r13.png") and FileAccess.file_exists(dir + "/previews/wendao-r13.png"), "wendao inspection sheet is part of the r13 pack")
	_check(str(manifest.get("integration", {}).get("status", "")) == "m3-alpha-art-r16" and str(manifest.get("version", "")) == "1.6.0", "manifest identifies r16 with the twelve belt tiles")
	_check(previews.has("previews/wuxing-r15.png") and FileAccess.file_exists(dir + "/previews/wuxing-r15.png"), "wuxing workshop and garden inspection sheet is part of the r15 pack")
	_check(previews.has("previews/belts-r16.png") and FileAccess.file_exists(dir + "/previews/belts-r16.png"), "straight and corner belt inspection sheet is part of the r16 pack")
	var checked: int = 0
	var bad_hash: Array = []
	var bad_size: Array = []
	for entry in files:
		var rel: String = str(entry["path"])
		if int(entry["bytes"]) <= 0:
			bad_size.append(rel)
			continue
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(dir + "/" + rel)
		if bytes.size() != int(entry["bytes"]):
			bad_size.append(rel)
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(bytes)
		if ctx.finish().hex_encode() != str(entry["sha256"]):
			bad_hash.append(rel)
		checked += 1
	_check(checked == files.size(), "all manifest files exist and are nonempty where declared")
	_check(bad_size.is_empty(), "manifest byte counts match: %s" % str(bad_size))
	_check(bad_hash.is_empty(), "manifest SHA-256 matches: %s" % str(bad_hash))


func _test_sprites() -> void:
	var art := ArtLibrary.new()
	var expected: Array = art.required_structure_ids()
	_check(expected.size() == 17 and expected.has("wendaotai") and expected.has("tiangong_ge") and expected.has("qingya_lingpu") and expected.has("chiyang_lingpu"), "Defs derives seventeen structure ids including wendaotai and the three wuxing facilities")
	var old_ids: Array = []
	for id in expected:
		if not art.structures.has(id):
			old_ids.append(id)
	_check(old_ids.is_empty(), "all structures needed by Defs are loaded: %s" % str(old_ids))
	_check(art.structures.has("qingya_field") and art.structures.has("chiyang_field"), "both wild fields have art")
	_check(not art.structures.has("lingtian"), "old player field is not bundled")
	_check(art.items.size() == 11 and art.required_item_ids().size() == 11, "eleven item icons loaded including four M3 additions")
	_check(not art.items.has("lingcao"), "old generic herb icon is not bundled")
	var m3_icons: Array = ["peiyuan_dan", "xuanyin_shen", "zixia_zhi", "ningjin_dan"]
	var icon_buffers: Array = []
	var icon_shapes_ok := true
	for id in m3_icons:
		if not art.items.has(id):
			icon_shapes_ok = false
			continue
		var icon_image: Image = (art.items[id] as Texture2D).get_image()
		var opaque: int = 0
		var clear: int = 0
		for y in range(icon_image.get_height()):
			for x in range(icon_image.get_width()):
				if icon_image.get_pixel(x, y).a > 0.1:
					opaque += 1
				else:
					clear += 1
		if icon_image.get_size() != Vector2i(16, 16) or opaque < 100 or clear < 30:
			icon_shapes_ok = false
		icon_buffers.append(icon_image.get_data())
	_check(icon_shapes_ok, "all four M3 item icons are distinct 16x16 RGBA silhouettes with transparent surroundings")
	var distinct_icons := {}
	for buf in icon_buffers:
		distinct_icons[buf] = true
	_check(distinct_icons.size() == 4, "four M3 item icons have different pixel data, not recolored copies")
	var new_garden_issue: Array = []
	for id in ["xuanyin_field", "zixia_field"]:
		if not art.structures.has(id):
			new_garden_issue.append(id)
			continue
		var garden_tex: Texture2D = art.structures[id]
		var garden_img: Image = garden_tex.get_image()
		if garden_img.get_size() != Vector2i(38, 48):
			new_garden_issue.append(id + ":size")
		var anchor: Vector2 = art.structure_anchors.get(id, Vector2.ZERO)
		if anchor != Vector2(19, 48):
			new_garden_issue.append(id + ":anchor")
	_check(new_garden_issue.is_empty(), "both M3 herb gardens load with 38x48 sprites and bottom-centre anchor [19,48]: %s" % str(new_garden_issue))
	var m3_preview_missing := not FileAccess.file_exists(art.pack_dir() + "/previews/m3-alpha.png")
	_check(not m3_preview_missing, "M3-alpha preview ships with the runtime pack")
	var flower_image: Image = (art.items["chiyang_hua"] as Texture2D).get_image()
	var herb_image: Image = (art.items["qingya_cao"] as Texture2D).get_image()
	_check(flower_image.get_width() == 16 and flower_image.get_height() == 16, "flower icon is 16x16")
	_check(herb_image.get_width() == 16 and herb_image.get_height() == 16, "herb icon is 16x16")
	var red: int = 0
	var green: int = 0
	var gold: int = 0
	for y in range(flower_image.get_height()):
		for x in range(flower_image.get_width()):
			var c: Color = flower_image.get_pixel(x, y)
			if c.a < 0.1:
				continue
			if c.r > 0.65 and c.r > c.g * 1.35 and c.r > c.b * 1.4:
				red += 1
			if c.g > c.r * 1.15 and c.g > c.b * 1.1:
				green += 1
			if c.r > 0.8 and c.g > 0.55 and c.g < 0.92 and c.b < 0.55:
				gold += 1
	_check(red >= 45, "five-petal flower has a substantial coral-red petal mass (%d px)" % red)
	_check(gold >= 3, "flower has a visible warm golden heart (%d px)" % gold)
	_check(green < red / 4, "flower petals read red, not as a recolored green herb: red %d green %d" % [red, green])
	var wrong_sizes: Array = []
	for id in expected:
		var tex: Texture2D = art.structures[id]
		if tex.get_width() != 38 or tex.get_height() != 48:
			wrong_sizes.append("%s:%dx%d" % [str(id), tex.get_width(), tex.get_height()])
	_check(wrong_sizes.is_empty(), "every building and landmark is 38x48: %s" % str(wrong_sizes))
	var field_image: Image = (art.structures["chiyang_field"] as Texture2D).get_image()
	var qing_image: Image = (art.structures["qingya_field"] as Texture2D).get_image()
	_check(field_image.get_width() == 38 and field_image.get_height() == 48, "sunlit flower bed is drawn at 38x48 on the shared building canvas")
	_check(qing_image.get_width() == 38 and qing_image.get_height() == 48, "tender herb bed is redrawn at 38x48 on the shared building canvas")
	var qing_used: Rect2i = qing_image.get_used_rect()
	var field_used: Rect2i = field_image.get_used_rect()
	_check(qing_used == Rect2i(0, 0, 38, 48) and field_used == Rect2i(0, 0, 38, 48), "both ground-garden drawings fill the 38x48 canvas edge to edge with their tall three-row, two-column six-plant standard: %s / %s" % [str(qing_used), str(field_used)])
	var field_red: int = 0
	var field_green: int = 0
	var field_stalk_green: int = 0
	var stalk_light := Color8(82, 155, 79)
	for y in range(field_image.get_height()):
		for x in range(field_image.get_width()):
			var fc: Color = field_image.get_pixel(x, y)
			if fc.a < 0.1:
				continue
			if fc.r > 0.65 and fc.r > fc.g * 1.35 and fc.r > fc.b * 1.4:
				field_red += 1
			if fc.g > fc.r * 1.15 and fc.g > fc.b * 1.1:
				field_green += 1
			if fc.is_equal_approx(stalk_light):
				field_stalk_green += 1
	_check(field_red >= 100 and field_red > field_green / 2, "flower bed is visibly red-accented among its leaves (%d red, %d green)" % [field_red, field_green])
	_check(field_stalk_green >= 24, "bottom-row blossoms expose bright-green stalks and side leaves beneath the six native flower crowns (%d px)" % field_stalk_green)
	var brown_soil: int = 0
	var field_opaque: int = 0
	for y in range(field_image.get_height()):
		for x in range(field_image.get_width()):
			var c: Color = field_image.get_pixel(x, y)
			if c.a < 0.1:
				continue
			field_opaque += 1
			if c.r > c.g * 1.12 and c.g > c.b * 1.12 and c.r < 0.78 and c.r > 0.2:
				brown_soil += 1
	_check(brown_soil >= 6 and float(brown_soil) / float(field_opaque) < 0.12, "small warm soil pockets show at the two lower roots without dominating the garden (%d of %d px)" % [brown_soil, field_opaque])
	var qing_brown: int = 0
	var qing_opaque: int = 0
	var qing_ink: int = 0
	for y in range(qing_image.get_height()):
		for x in range(qing_image.get_width()):
			var c: Color = qing_image.get_pixel(x, y)
			if c.a < 0.1:
				continue
			qing_opaque += 1
			if c.r > c.g * 1.12 and c.g > c.b * 1.12 and c.r < 0.78 and c.r > 0.2:
				qing_brown += 1
			if c.r < 0.12 and c.g < 0.16 and c.b < 0.2:
				qing_ink += 1
	_check(qing_brown >= 12 and float(qing_brown) / float(qing_opaque) < 0.12, "tender field shows small soil pockets only at the roots (%d of %d px)" % [qing_brown, qing_opaque])
	_check(field_opaque >= 1200 and qing_opaque >= 900 and qing_ink > 0, "both gardens fill the larger ground-garden canvas with drawn foliage")
	# Gardens feather into the ground: only sparse earth touches the two lowest scanlines, unlike a pot rim.
	for pair in [["tender garden", qing_image], ["sunlit garden", field_image]]:
		var image: Image = pair[1]
		var lower_two: Array = []
		for y in [46, 47]:
			var opaque_on_line: int = 0
			for x in range(image.get_width()):
				if image.get_pixel(x, y).a > 0.1:
					opaque_on_line += 1
			lower_two.append(opaque_on_line)
		_check(lower_two[0] < 24 and lower_two[1] < 16, "%s tapers into sparse, irregular ground contact instead of a wide pot rim: %s" % [str(pair[0]), str(lower_two)])
	var keys: Array = ArtLibrary.required_belt_keys()
	_check(keys.size() == 12, "belt art requires four straight tiles and eight corner tiles")
	_check(ArtLibrary.belt_art_key("", "right") == "right" and ArtLibrary.belt_art_key("straight", "up") == "up", "straight and legacy belt art keys stay direction-only")
	_check(ArtLibrary.belt_art_key("left", "down") == "left_down" and ArtLibrary.belt_art_key("right", "up") == "right_up", "corner belt art keys combine shape and exit direction")
	for key in keys:
		_check(art.belts.has(key) and art.belt_images.has(key), "belt art: " + str(key))
		_check((art.belt_images[key] as Image).get_size() == Vector2i(16, 16), "belt RGBA 16x16: " + str(key))


func _test_terrain() -> void:
	var art := ArtLibrary.new()
	_check(art.terrain != null and art.terrain.get_size() == Vector2(1024, 768), "terrain texture follows 64x48 map at 16 px tiles")
	var layout = JSON.parse_string(FileAccess.get_file_as_string(art.pack_dir() + "/terrain/terrain_layout.json"))
	_check(layout is Dictionary, "terrain layout parses")
	if not layout is Dictionary:
		return
	var declared_size: Array = layout.get("map_size", [])
	_check(declared_size.size() == 2 and int(declared_size[0]) == 64 and int(declared_size[1]) == 48, "layout map_size is 64x48")
	var grid: Array = layout.get("grid", [])
	_check(grid.size() == 48, "layout has 48 rows")
	_check(grid.size() == 48 and (grid[0] as Array).size() == 64, "layout has 64 columns")
	_check(str(layout.get("grid_order", "")) == "row_major_top_left", "layout grid is row-major from the top-left")
	var order: Array = []
	for tile in layout.get("tiles", []):
		order.append(str(tile["id"]))
	var interiors: Array = ["meadow_a", "meadow_b", "meadow_c", "path_a"]
	if grid.size() == 48 and (grid[0] as Array).size() == 64:
		_check(str(order[int(grid[0][32])]) == "cliff_top", "north rim begins with cliff-top art")
		_check(str(order[int(grid[1][32])]).begins_with("cliff_wall_"), "north rim is enclosed by cliff wall")
		_check(interiors.has(str(order[int(grid[23][32])])), "valley centre is walkable meadow art")
		_check(str(order[int(grid[47][32])]) == "shore_bottom", "south rim ends in shoreline beyond the water")
		_check(str(order[int(grid[46][32])]) == "water_a" or str(order[int(grid[46][32])]) == "water_b", "south border is enclosed by water")
		_check(str(order[int(grid[24][0])]) == "rocky_a" or str(order[int(grid[24][0])]) == "rocky_b", "west rim begins with rocks")
		_check(str(order[int(grid[24][63])]) == "shore_right", "east rim ends at the shore")
	var atlas: Image = Image.load_from_file(ProjectSettings.globalize_path(art.pack_dir() + "/terrain/terrain_atlas.png"))
	_check(atlas != null and atlas.get_width() == 128 and atlas.get_height() == 32, "tile atlas remains a 128x32 sheet of sixteen tiles")
	_check(art.terrain.get_width() == 1024 and art.terrain.get_height() == 768, "composed runtime terrain covers the whole enlarged valley")
