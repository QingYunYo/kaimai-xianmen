extends RefCounted
## 灵渠三形：入口/出口几何、机器对位、渠间三向合流、存档迁移。

const Defs := preload("res://scripts/sim/game_defs.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var passed: int = 0
var failed: int = 0
var _w


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _fresh() -> void:
	_w = SimWorld.new()
	_w.realm_fog_revealed = Rect2i(0, 0, Defs.MAP_SIZE.x, Defs.MAP_SIZE.y)


func _put(tile: Vector2i, dir: Vector2i, shape: String, item: String = "", steps: int = 0):
	_check(_w.place_belt(tile, dir, shape), "铺设灵渠 %s %s/%s" % [str(tile), shape, str(dir)])
	var belt = _w.belts.get(tile, null)
	if belt != null:
		belt.item = item
		belt.steps = steps
	return belt


func _port(b, index: int = 0):
	var cells: Array = _w.footprint_cells(b.kind, b.origin)
	var out: Array = []
	for cell in cells:
		for dir in DIRS:
			var tile: Vector2i = cell + dir
			if cells.has(tile) or out.any(func(p): return p[0] == tile):
				continue
			if _w.can_place_belt(tile):
				out.append([tile, -dir])
	if out.is_empty() or index >= out.size():
		return null
	return out[index]


func run_all(_tree: SceneTree = null) -> int:
	passed = 0
	failed = 0
	print("--- 灵渠三形与对位规则 ---")
	_test_geometry()
	_test_inter_belt_exit_rule()
	_test_intransit_follows_new_exit()
	_test_machine_output_follows_inlet()
	_test_machine_pull_follows_exit()
	_test_cultivation_intake()
	_test_vein_intake()
	_test_wendao_intake()
	_test_save_roundtrip_and_migration()
	return failed


func _test_geometry() -> void:
	_check(Defs.BELT_SHAPES == ["straight", "left", "right"], "灵渠仅有直行、左弯、右弯三种")
	_check(Defs.rotate_dir_cw(Vector2i.RIGHT) == Vector2i.DOWN and Defs.rotate_dir_cw(Vector2i.DOWN) == Vector2i.LEFT and Defs.rotate_dir_cw(Vector2i.LEFT) == Vector2i.UP and Defs.rotate_dir_cw(Vector2i.UP) == Vector2i.RIGHT, "顺时针旋转依次右→下→左→上")
	_check(Defs.belt_entry_dir(Vector2i.RIGHT, "right") == Vector2i.UP, "入口在上、出口向右的是右弯")
	_check(Defs.belt_entry_dir(Vector2i.LEFT, "left") == Vector2i.UP, "入口在上、出口向左的是左弯")
	_check(Defs.belt_entry_dir(Vector2i.RIGHT, "straight") == Vector2i.LEFT and Defs.belt_entry_dir(Vector2i.UP, "straight") == Vector2i.DOWN, "直行的入口在出口正后方")
	for shape in Defs.BELT_SHAPES:
		for dir in DIRS:
			var entry: Vector2i = Defs.belt_entry_dir(dir, shape)
			_check(Defs.is_cardinal(entry), "%s/%s 入口边是正交方向" % [shape, str(dir)])
			if shape == "straight":
				_check(entry == -dir, "直行入口与出口相对 %s" % str(dir))
			else:
				_check(entry.x * dir.x + entry.y * dir.y == 0, "%s/%s 入口与出口相邻" % [shape, str(dir)])
			_check(Defs.belt_shape_for(entry, dir) == shape, "%s/%s 入口与出口可唯一反推出砖形" % [shape, str(dir)])
			_check(Defs.belt_shape_for(entry, entry) == "", "入口同时作为出口的 U 形无效 %s/%s" % [shape, str(dir)])
	_check(Defs.belt_shape_for(Vector2i.LEFT, Vector2i(1, 1)) == "" and not Defs.is_belt_shape("diagonal"), "非正交方向与非三形名称被拒绝")


func _test_inter_belt_exit_rule() -> void:
	var source_tile := Vector2i(32, 22)
	var target_tile := source_tile + Vector2i.RIGHT
	for target_shape in Defs.BELT_SHAPES:
		for target_dir in [Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			_fresh()
			var src = _put(source_tile, Vector2i.RIGHT, "straight", "qi", Defs.STEPS_PER_TILE - 1)
			var dst = _put(target_tile, target_dir, target_shape)
			_w._step_belts()
			_check(dst.item == "qi" and src.item == "", "渠间只按出口：目标 %s/%s 不反向即可三向接货" % [target_shape, str(target_dir)])
	_fresh()
	var src = _put(source_tile, Vector2i.RIGHT, "straight", "qi", Defs.STEPS_PER_TILE - 1)
	var back = _put(target_tile, Vector2i.LEFT, "left")
	_w._step_belts()
	_check(src.item == "qi" and back.item == "" and src.steps == Defs.STEPS_PER_TILE - 1, "目标出口反向指回来源时整次输送不成立")
	_fresh()
	src = _put(source_tile, Vector2i.RIGHT, "straight", "qi", Defs.STEPS_PER_TILE - 1)
	var full = _put(target_tile, Vector2i.RIGHT, "straight", "lingshi")
	_w._step_belts()
	_check(src.item == "qi" and full.item == "lingshi", "目标格已有一份物品时不能叠放")
	# 三条渠接力：弯砖入口并不朝向来源，仍只按出口进入下一格。
	_fresh()
	src = _put(source_tile, Vector2i.RIGHT, "straight", "qi", Defs.STEPS_PER_TILE - 1)
	var bend = _put(target_tile, Vector2i.UP, "left")
	var tail_tile: Vector2i = target_tile + Vector2i.UP
	var tail = _put(tail_tile, Vector2i.RIGHT, "straight")
	_w._step_belts()
	_check(bend.item == "qi" and bend.steps == 0, "不朝来源的弯砖可接收上游物品，不要求入口朝向来源")
	# 送达当拍尾格可能已推进一格；补到临门一步，再走一拍验证它按自身出口送货。
	bend.steps = Defs.STEPS_PER_TILE - 1
	_w._step_belts()
	_check(tail.item == "qi" and bend.item == "", "弯砖按自身出口把物品送往下游")


func _test_intransit_follows_new_exit() -> void:
	_fresh()
	var tile := Vector2i(32, 22)
	var clue_tile := Vector2i(33, 22)
	_put(clue_tile, Vector2i.RIGHT, "straight")
	_put(Vector2i(32, 23), Vector2i.RIGHT, "straight")
	var belt = _put(tile, Vector2i.RIGHT, "straight", "qi", 2)
	_check(_w.place_belt(tile, Vector2i.DOWN, "left"), "在途灵渠可改向换形")
	_check(belt.item == "qi" and belt.steps == 2 and belt.dir == Vector2i.DOWN and belt.shape == "left", "转向保留在途物品与原进度并更新出口/形状")
	for i in range(Defs.STEPS_PER_TILE):
		_w._step_belts()
	_check(belt.item == "" and _w.belts[Vector2i(32, 23)].item == "qi" and _w.belts[clue_tile].item == "", "在途物品沿新出口继续走，不沿旧方向分叉")


func _test_machine_output_follows_inlet() -> void:
	_fresh()
	var origin := Vector2i(33, 19)
	var m = _w.place_building("julingzhen", origin)
	_check(m != null, "布置聚灵石阵作为机器对位样本")
	if m == null:
		return
	var cells: Array = _w.footprint_cells(m.kind, m.origin)
	var adjacent: Array = []
	for cell in cells:
		for dir in DIRS:
			var tile: Vector2i = cell + dir
			if not cells.has(tile) and not adjacent.has(tile) and _w.can_place_belt(tile):
				adjacent.append(tile)
	_check(adjacent.size() == 8, "2×2 机器四边共 8 个可贴渠格")
	var accepted: int = 0
	for tile in adjacent:
		for shape in Defs.BELT_SHAPES:
			for dir in DIRS:
				var belt = _put(tile, dir, shape)
				m.output_buf["lingye"] = 1
				m.out_cursor = 0
				_w._push_outputs(m)
				var inlet_neighbor: Vector2i = tile + Defs.belt_entry_dir(dir, shape)
				var expected: bool = cells.has(inlet_neighbor)
				var ok: bool = (belt.item == "lingye") == expected
				ok = ok and int(m.output_buf.get("lingye", 0)) == (0 if expected else 1)
				if expected:
					accepted += 1
				_check(ok, "机器仅从入口边出货：格 %s %s/%s" % [str(tile), shape, str(dir)])
	_check(accepted == 24, "每个贴渠面 12 种朝向中仅 3 种入口贴机可出货，共 24/96")
	# 机器出货到弯砖：入口贴着机器即可，出口可侧向离开。
	_fresh()
	m = _w.place_building("julingzhen", origin)
	var port = _port(m, 0)
	_check(port != null, "找到机器旁可铺渠面")
	if port != null:
		var tile: Vector2i = port[0]
		var into_dir: Vector2i = port[1]
		# 入口朝向机器、出口与入口垂直的弯砖。
		var sideways: Vector2i = Defs.rotate_dir_cw(into_dir)
		var shape: String = Defs.belt_shape_for(into_dir, sideways)
		var corner = _put(tile, sideways, shape)
		m.output_buf["lingye"] = 1
		_w._push_outputs(m)
		_check(shape != "" and Defs.belt_entry_dir(sideways, shape) == into_dir and corner.item == "lingye", "弯砖入口贴机即可接货，出口无需朝外直对")


func _test_machine_pull_follows_exit() -> void:
	_fresh()
	var origin := Vector2i(33, 19)
	var m = _w.place_building("julingzhen", origin)
	if m == null:
		_check(false, "布置聚灵石阵作为进货样本")
		return
	var cells: Array = _w.footprint_cells(m.kind, m.origin)
	var adjacent: Array = []
	for cell in cells:
		for dir in DIRS:
			var tile: Vector2i = cell + dir
			if not cells.has(tile) and not adjacent.has(tile) and _w.can_place_belt(tile):
				adjacent.append(tile)
	var accepted: int = 0
	for tile in adjacent:
		for shape in Defs.BELT_SHAPES:
			for dir in DIRS:
				var belt = _put(tile, dir, shape, "qi")
				m.input_buf["qi"] = 0
				_w._pull_items(m)
				var expected: bool = cells.has(tile + dir)
				var ok: bool = (belt.item == "") == expected
				ok = ok and int(m.input_buf.get("qi", 0)) == (1 if expected else 0)
				if expected:
					accepted += 1
				_check(ok, "机器仅从出口边进货：格 %s %s/%s" % [str(tile), shape, str(dir)])
	_check(accepted == 24, "每个贴渠面 12 种朝向中仅 3 种出口指机可进货，共 24/96")
	# 入口贴机但出口侧向离机的弯砖：可接机器出货，却不能被机器从该侧进货。
	_fresh()
	m = _w.place_building("julingzhen", origin)
	var port = _port(m, 0)
	if port != null:
		var tile: Vector2i = port[0]
		var into_dir: Vector2i = port[1]
		var sideways: Vector2i = Defs.rotate_dir_cw(into_dir)
		var shape: String = Defs.belt_shape_for(into_dir, sideways)
		var corner = _put(tile, sideways, shape, "qi")
		m.input_buf["qi"] = 0
		_w._pull_items(m)
		_check(corner.item == "qi" and int(m.input_buf.get("qi", 0)) == 0, "弯砖入口贴机只准出不准进；机器不能隔侧吸走货物")


func _test_cultivation_intake() -> void:
	_fresh()
	var room = _w.place_building("xiulian", Vector2i(33, 19))
	_check(room != null, "布置修炼室")
	if room == null:
		return
	var d = _w.disciples[0]
	room.occupant = d.index
	d.assigned_room = room
	d.realm_tier = 0
	d.realm = "lianqi"
	d.phase = "idle"
	d.cultivation = 0
	d.progress_ticks = 0
	d.buffer_level = Defs.PILL_BUFFER_CAP
	var port = _port(room, 0)
	_check(port != null, "找到修炼室可贴渠面")
	if port == null:
		return
	var tile: Vector2i = port[0]
	var into_dir: Vector2i = port[1]
	var outward_belt = _put(tile, -into_dir, "straight", "juqi_dan")
	_w._step_cultivation(room)
	_check(outward_belt.item == "juqi_dan" and int(room.input_buf.get("juqi_dan", 0)) == 0, "修炼室不吞入口贴室但出口朝外的直渠丹")
	d.phase = "idle"
	d.buffer_level = Defs.PILL_BUFFER_CAP
	d.progress_ticks = 0
	var inbound_corner = _put(tile, into_dir, "left", "juqi_dan")
	_w._step_cultivation(room)
	_check(inbound_corner.item == "" and int(room.input_buf.get("juqi_dan", 0)) == 1, "修炼室接受出口正对室内的弯砖丹药，即使入口不贴室")
	# 破境丹专用缓冲遵循同一进货规则。
	room.input_buf.clear()
	outward_belt = _put(tile, -into_dir, "straight", "zhuji_dan")
	_w._pull_special(room, "zhuji_dan")
	_check(outward_belt.item == "zhuji_dan" and int(room.input_buf.get("zhuji_dan", 0)) == 0, "专用破境丹不从出口朝外的灵渠进货")
	inbound_corner = _put(tile, into_dir, "right", "zhuji_dan")
	_w._pull_special(room, "zhuji_dan")
	_check(inbound_corner.item == "" and int(room.input_buf.get("zhuji_dan", 0)) == 1, "专用破境丹接受出口正对室内的弯砖")


func _test_vein_intake() -> void:
	_fresh()
	var vein = _w.building_at(Defs.VEIN_ORIGIN)
	_check(vein != null and _w.is_building_revealed(vein), "泉眼已揭示")
	if vein == null or not _w.is_building_revealed(vein):
		return
	_w.vein_awake = false
	_w.vein_progress = 0
	var port = _port(vein, 0)
	_check(port != null, "找到泉眼可贴渠面")
	if port == null:
		return
	var tile: Vector2i = port[0]
	var into_dir: Vector2i = port[1]
	var outward_belt = _put(tile, -into_dir, "straight", "lingshi")
	_w._step_vein(vein)
	_check(outward_belt.item == "lingshi" and _w.vein_progress == 0 and not _w.vein_awake, "沉睡泉眼不吞入口贴泉但出口朝外的灵石")
	var inbound_corner = _put(tile, into_dir, "left", "lingshi")
	_w._step_vein(vein)
	_check(inbound_corner.item == "" and _w.vein_progress == 1 and not _w.vein_awake, "沉睡泉眼接受出口正对泉眼的弯砖灵石")


func _test_wendao_intake() -> void:
	_fresh()
	_w.sect_first_breakthrough_done = true
	_w.stats["second_breakthroughs"] = 1
	var terrace = _w.place_building(Defs.WENDAO_KIND, Vector2i(28, 24))
	_check(terrace != null and _w.wendao_building() == terrace, "布置问道台")
	if terrace == null:
		return
	var port = _port(terrace, 0)
	_check(port != null, "找到问道台可贴渠面")
	if port == null:
		return
	var tile: Vector2i = port[0]
	var into_dir: Vector2i = port[1]
	var outward_belt = _put(tile, -into_dir, "straight", "lingshi")
	_w._step_wendao(terrace)
	_check(outward_belt.item == "lingshi" and _w.wendao_stones == 0, "问道台不吞入口贴台但出口朝外的灵石")
	var inbound_corner = _put(tile, into_dir, "left", "lingshi")
	_w._step_wendao(terrace)
	_check(inbound_corner.item == "" and _w.wendao_stones == 1, "问道台接受出口正对台内的弯砖灵石")


func _test_save_roundtrip_and_migration() -> void:
	_fresh()
	var placements: Array = [
		[Vector2i(32, 22), Vector2i.RIGHT, "straight"],
		[Vector2i(33, 22), Vector2i.DOWN, "left"],
		[Vector2i(34, 22), Vector2i.LEFT, "right"],
	]
	for i in placements.size():
		var p: Array = placements[i]
		_put(p[0], p[1], p[2], "qi" if i == 1 else "", 2 if i == 1 else 0)
	var snapshot: Dictionary = _w.to_save_dict()
	_check(int(snapshot["schema"]) == 14, "当前存档 schema 为 14")
	var restored = SimWorld.new()
	_check(restored.restore_from_save_dict(snapshot.duplicate(true)), "含三种砖形的存档可读回")
	for p in placements:
		var b = restored.belts.get(p[0], null)
		_check(b != null and b.dir == p[1] and b.shape == p[2] and b.item == ("qi" if p[0] == placements[1][0] else "") and b.steps == (2 if p[0] == placements[1][0] else 0), "读回保留砖形、方向、在途物品与进度 %s" % str(p[0]))
	var legacy: Dictionary = snapshot.duplicate(true)
	legacy["schema"] = 13
	for raw in legacy["belts"]:
		raw.erase("shape")
	var migrated = SimWorld.new()
	_check(migrated.restore_from_save_dict(legacy), "schema 13 旧档缺少 shape 时仍可迁移读取")
	var all_straight: bool = true
	for b in migrated.belts.values():
		if b.shape != "straight":
			all_straight = false
	_check(migrated.belts.size() == placements.size() and all_straight, "无形状旧渠迁移为直行，方向和物品不丢失")
	var corrupt: Dictionary = snapshot.duplicate(true)
	corrupt["belts"][0]["shape"] = "diagonal"
	var refused = SimWorld.new()
	_check(not refused.restore_from_save_dict(corrupt), "schema 14 非法砖形判为损坏并拒绝")
	var missing: Dictionary = snapshot.duplicate(true)
	missing["belts"][0].erase("shape")
	refused = SimWorld.new()
	_check(not refused.restore_from_save_dict(missing), "schema 14 缺少砖形字段判为损坏并拒绝")
