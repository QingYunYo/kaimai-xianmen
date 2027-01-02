extends RefCounted

const SimWorld := preload("res://scripts/sim/sim_world.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")

const START := Rect2i(22, 14, 20, 20)

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func run_all(_tree: SceneTree) -> int:
	_test_free_planting()
	_test_gardens()
	_test_initial_schema_guards()
	_test_opening_and_limits()
	_test_uproot_and_extra_herbs()
	_test_sow_relocate_and_growth()
	_test_both_kinds_and_pending_save()
	_test_ring_boundaries()
	_test_schema_validation()
	return failed


func _free(w, rect: Rect2i, size: int = 2) -> Vector2i:
	for y in range(rect.position.y, rect.end.y - size + 1):
		for x in range(rect.position.x, rect.end.x - size + 1):
			var p := Vector2i(x, y)
			if w.is_terrain_blocked(p) or w.is_realm_fogged(p):
				continue
			var clear: bool = true
			for dy in size:
				for dx in size:
					var cell: Vector2i = p + Vector2i(dx, dy)
					if w.is_terrain_blocked(cell) or w.is_realm_fogged(cell) or w.occupied.has(cell) or w.belts.has(cell):
						clear = false
						break
				if not clear:
					break
			if clear:
				return p
	return Vector2i(-1, -1)


func _json_roundtrip(raw: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(raw))


func _field_raw(raw: Dictionary, kind: String) -> Dictionary:
	for entry in raw["buildings"]:
		if str(entry["kind"]) == kind:
			return entry
	return {}


func _replace_field(raw: Dictionary, kind: String, source: Dictionary) -> void:
	var list: Array = raw["buildings"]
	for i in list.size():
		if str(list[i]["kind"]) == kind:
			list[i] = source
			return
	list.append(source)


func _test_free_planting() -> void:
	for pair in [["qingya_field", "qingya_cao"], ["chiyang_field", "chiyang_hua"], ["xuanyin_field", "xuanyin_shen"], ["zixia_field", "zixia_zhi"]]:
		var kind: String = pair[0]
		var item: String = pair[1]
		var w = SimWorld.new()
		var native = w.buildings.filter(func(b): return b.kind == kind).front()
		if w.is_realm_fogged(native.origin):
			_check(w.wild_field_uproot_block_reason(native.origin) == "fogged" and not w.uproot_wild_field(native.origin), kind + "雾中禁止移除")
		w.storage_ring.items = {item: 8}
		_check(w.can_sow_transplant_kind(kind) and w.sow_transplant_block_reason(kind, Vector2i(22, 13)) == "fogged", kind + "有草即可备种，雾中不可落地")
		for i in 2:
			var p := _free(w, START)
			var plant = w.sow_transplanted_field(kind, p)
			_check(plant != null and plant.kind == kind and w.field_uproot_refund(p) == {item: 4} and w.storage_ring.count(item) == 4 - 4 * i, kind + "保留原田，无匣重复种植")
		var saved: Dictionary = _json_roundtrip(w.to_save_dict())
		var restored = SimWorld.new()
		_check(restored.restore_from_save_dict(saved) and restored.buildings.size() == 9, kind + "原田与多块新田共存读档")
		var legacy := saved.duplicate(true)
		legacy["schema"] = 14
		_check(not SimWorld.new().restore_from_save_dict(legacy), "旧档仍拒绝多田")
		w.realm_fog_revealed = Rect2i(0, 0, 64, 48)
		native.output_buf[item] = 1
		native.progress_ticks = 5
		_check(w.uproot_wild_field(native.origin) and w.storage_ring.count(item) == 7, kind + "原田六株加缓冲")
		_check(restored.restore_from_save_dict(_json_roundtrip(w.to_save_dict())) and restored.building_at(native.origin) == null and restored.buildings.size() == 8, kind + "移除后不补原田")


func _test_gardens() -> void:
	for pair in [["qingya_lingpu", "qingya_cao"], ["chiyang_lingpu", "chiyang_hua"]]:
		var w = SimWorld.new()
		w.stats["wendao_built"] = 1
		var p := _free(w, START)
		var b = w.place_building(pair[0], p)
		b.output_buf[pair[1]] = 1
		_check(w.wild_field_action_at(p) == "relocate" and w.field_uproot_refund(p) == {pair[1]: 5}, "人工灵田返四加缓冲")
		_check(not w.can_sow_transplant_kind(pair[0]) and w.sow_transplant_block_reason(pair[0], p) == "not_field", "不直接种人工灵圃")
		var removed: bool = w.remove_building_at(p) if pair[0] == "qingya_lingpu" else w.uproot_wild_field(p)
		_check(removed and w.casket_count() == 5 and w.storage_ring.count(pair[1]) == 5 and w.uprooted_wild_fields.is_empty(), "两种移除入口均不返匣，不影响原田")


func _test_opening_and_limits() -> void:
	var w = SimWorld.new()
	_check(w.buildings.size() == 7 and w.SAVE_SCHEMA == 15 and w.BELT_SHAPES_SCHEMA == 14 and w.SPRING_SCHEMA == 13 and w.TRANSPLANT_SCHEMA == 12, "新局七处固定地标、schema 12 是迁植版本，当前存档为 schema 15")
	for pair in [["qingya_field", "qingya_cao"], ["chiyang_field", "chiyang_hua"]]:
		var b = w.building_at(Defs.QINGYA_FIELD_ORIGIN if str(pair[0]) == "qingya_field" else Defs.CHIYANG_FIELD_ORIGIN)
		_check(b != null and str(b.kind) == str(pair[0]) and not b.transplanted and w.wild_field_action_at(b.origin) == "uproot", "初始%s不是迁植田，面板动作是起出并备种" % str(pair[0]))
		_check(w.field_uproot_refund(b.origin) == {str(pair[1]): 6} and w.wild_field_uproot_block_reason(b.origin) == "", "初始%s空缓冲时可整笔回收六株同草" % str(pair[0]))
	_check(w.uprooted_wild_fields.is_empty() and not w.has_building_kind("qingya_lingpu"), "新局没有待重种、也不预置可售卖的灵圃")
	for kind in ["lingyan_a", "lingyan_b", "quanyan"]:
		var fixed = w.buildings.filter(func(b): return b.kind == kind).front()
		_check(w.wild_field_action_at(fixed.origin) == "" and w.field_uproot_refund(fixed.origin).is_empty() and w.wild_field_uproot_block_reason(fixed.origin) == "not_field" and not w.uproot_wild_field(fixed.origin), "%s是固定地标，不能借迁植起出或回收" % kind)
	_check(w.wild_field_action_at(Vector2i(-1, -1)) == "" and w.wild_field_uproot_block_reason(Vector2i.ZERO) == "not_field" and not w.uproot_wild_field(Vector2i.ZERO) and w.wild_field_action_at(Defs.QINGYA_FIELD_ORIGIN + Vector2i(1, 1)) == "uproot", "空地或无效位置不产生起出动作；点到田的内侧格仍指向同一整块田")


func _test_uproot_and_extra_herbs() -> void:
	var w = SimWorld.new()
	var origin: Vector2i = Defs.QINGYA_FIELD_ORIGIN
	var field = w.building_at(origin)
	var furnace = w.place_building("danlu", _free(w, START))
	_check(furnace != null and w.casket_count() == 5 and w.set_danlu_recipe(furnace, "juqi_dan"), "真实落一座丹炉只耗一枚营造匣，并真实选择聚气丹方用于余草制丹")
	var period: int = Defs.days_to_ticks(float(Defs.BUILDING_KINDS["qingya_field"]["period_days"]))
	field.progress_ticks = period - 3
	field.bonus_units = 0
	field.output_buf["qingya_cao"] = 2
	field.total_produced["qingya_cao"] = 9
	var before_buildings: int = w.buildings.size()
	var before_stats: Dictionary = w.stats.duplicate(true)
	var expected_refund: Dictionary = w.field_uproot_refund(origin)
	_check(expected_refund == {"qingya_cao": 8}, "待起田的回收=六株基础+二株已收缓冲，半轮生长不折现")
	_check(w.place_belt(Vector2i(26, 16), Vector2i.RIGHT), "额外移址落位时不应把迁植田误当灵渠；先在空地铺一截灵渠")
	_check(w.uproot_wild_field(origin), "真实起出初始青芽草田")
	var ring_count: int = w.storage_ring.count("qingya_cao")
	_check(w.building_at(origin) == null and w.building_at(origin + Vector2i(1, 1)) == null and w.buildings.size() == before_buildings - 1, "四格占位及建筑均移除，不遗留幽灵田")
	_check(ring_count == 8 and w.casket_count() == 5 and w.storage_ring.used_slots() == 2, "八株青芽草全入戒，不耗不返营造匣；青芽新占一格")
	_check(w.uprooted_wild_fields.has("qingya_field") and not w.has_building_kind("qingya_field"), "起出后进入可重种的待种状态，并保留可恢复标记")
	_check(w.stats["qingya_cao"] == int(before_stats["qingya_cao"]) and int(w.stats.get("juqi_dan_crafted", 0)) == int(before_stats.get("juqi_dan_crafted", 0)), "起出只回收实际灵草，不伪造成收获或炼丹统计")
	_check(w.wild_field_uproot_block_reason(origin) == "not_field" and not w.uproot_wild_field(origin), "同一原址不能重复起出或重复领草")
	_check(w.can_sow_transplant_kind("qingya_field") and not w.can_sow_transplant_kind("chiyang_field"), "青芽够四株，缺赤阳不能串种")
	_check(w.ring_return_block_reason(furnace, "qingya_cao") == "" and w.return_ring_item(furnace, "qingya_cao") and w.storage_ring.count("qingya_cao") == 7, "真实UI同口径的炉前送回能从戒指取一株回收灵草")
	_check(w.storage_ring.add("lingye", 1) and w.return_ring_item(furnace, "lingye"), "额外的一株青芽草可与真实灵液一起进入聚气丹炉前缓冲")
	for _i in range(Defs.days_to_ticks(float(Defs.RECIPES["juqi_dan"]["period_days"]))):
		w.step_tick()
	_check(int(furnace.total_produced.get("juqi_dan", 0)) == 1 and w.storage_ring.count("qingya_cao") == 7 and not w.uprooted_wild_fields.has("chiyang_field"), "余下回收灵草仍能真实炼成一枚聚气丹，统计消耗余七株")


func _test_sow_relocate_and_growth() -> void:
	var w = SimWorld.new()
	var old_origin: Vector2i = Defs.QINGYA_FIELD_ORIGIN
	var old_field = w.building_at(old_origin)
	old_field.output_buf["qingya_cao"] = 0
	_check(w.uproot_wild_field(old_origin) and w.storage_ring.count("qingya_cao") == 6, "重种链起点：初始田起出得六株")
	var first: Vector2i = _free(w, START)
	_check(first != Vector2i(-1, -1), "开局可见土地内有真实2×2空位可安放迁植田")
	_check(w.sow_transplant_block_reason("qingya_field", old_origin) == "" and w.sow_transplant_block_reason("qingya_field", Vector2i(-1, 0)) == "terrain" and w.sow_transplant_block_reason("quanyan", first) == "not_field", "重种校验区分合法起出地、越界和非目标田种")
	var caskets_before: int = w.casket_count()
	var belt_pos: Vector2i = first + Vector2i(0, 2)
	_check(w.place_belt(belt_pos, Vector2i.RIGHT, "right") and w.sow_transplant_block_reason("qingya_field", first) == "" and w.sow_transplant_block_reason("qingya_field", belt_pos) == "occupied", "迁植田下缘紧邻一截朝上接田的弯灵渠，邻接不妨碍落田而覆盖渠道会被拒绝")
	var b = w.sow_transplanted_field("qingya_field", first)
	_check(b != null and b.transplanted and str(b.kind) == "qingya_field" and b.origin == first, "四株同草在首次选择的合法空地种成新的迁植田")
	_check(w.storage_ring.count("qingya_cao") == 2 and w.casket_count() == caskets_before, "重种实扣四株、余二株留戒，不耗匣，不再等待种回")
	_check(w.wild_field_action_at(first) == "relocate" and w.wild_field_action_at(first + Vector2i(1, 1)) == "relocate" and w.is_transplanted_wild_field(b) and not w.is_transplanted_wild_field(old_field), "选中迁植田或其内侧格都能识别再次移址；起出的旧对象已非现实建筑")
	_check(b.progress_ticks == 0 and int(b.output_buf.get("qingya_cao", -1)) == 0 and int(b.total_produced.get("qingya_cao", -1)) == 0, "新田从零开始，不继承旧田成长、已收缓冲或累计产出")
	_check(not w.can_sow_transplant_kind("qingya_field") and w.sow_transplant_block_reason("qingya_field", old_origin) == "need_herbs" and w.sow_transplanted_field("qingya_field", old_origin) == null and w.storage_ring.count("qingya_cao") == 2, "只剩两株不足以种第二块，也不另扣材料")
	var again_origin: Vector2i = first
	var period: int = Defs.days_to_ticks(float(Defs.BUILDING_KINDS["qingya_field"]["period_days"]))
	for _i in range(period):
		w.step_tick()
	_check(b.progress_ticks == 0 and int(b.total_produced.get("qingya_cao", 0)) == 1 and int(b.output_buf.get("qingya_cao", 0)) == 0 and int(w.stats["qingya_cao"]) == 1 and w.belts.has(belt_pos) and str(w.belts[belt_pos].item) == "qingya_cao", "迁植田按真实周期从零产出第一株，实际送到下缘相邻灵渠并记收获统计")
	_check(w.storage_ring.count("qingya_cao") == 2, "已送上渠的一株不暗送回戒，也不误算作田内缓冲")
	b.progress_ticks = period - 7
	_check(w.field_uproot_refund(again_origin) == {"qingya_cao": 4} and w.wild_field_uproot_block_reason(again_origin) == "", "再次移址回收四株基础，已上渠的一株不属于田内缓冲，未成熟进度不兑现")
	var caskets: int = w.casket_count()
	_check(w.uproot_wild_field(again_origin) and w.storage_ring.count("qingya_cao") == 6 and w.casket_count() == caskets, "第一次换址田起出返四株变六株，仍不耗匣并回到待种")
	_check(w.building_at(again_origin) == null and w.belts.has(belt_pos) and str(w.belts[belt_pos].item) == "qingya_cao", "起出整块迁植田但不破坏下缘紧邻的既有灵渠及在途灵草")
	var second: Vector2i = _free(w, START)
	_check(w.place_belt(second + Vector2i(1, 1), Vector2i.RIGHT), "在待种时于目标位置内侧铺一截真实灵渠，验证重种不可压占渠道")
	_check(w.sow_transplant_block_reason("qingya_field", second) == "occupied" and w.sow_transplanted_field("qingya_field", second) == null and w.storage_ring.count("qingya_cao") == 6, "目标2×2内有灵渠时拒绝种回，不扣四株且仍等待重种")
	var third_pos: Vector2i = _free(w, START)
	_check(third_pos != second, "冲突新址被排除后仍能找到另一个合法2×2空地")
	var third = w.sow_transplanted_field("qingya_field", third_pos)
	_check(third != null and third.transplanted and third.origin == third_pos and int(third.output_buf.get("qingya_cao", -1)) == 0 and int(third.total_produced.get("qingya_cao", -1)) == 0 and w.storage_ring.count("qingya_cao") == 2 and w.casket_count() == caskets, "用四株把同一块田迁到第二个新址，余二株戒内存货且建筑重开一轮成长")
	for _i in range(2):
		third.progress_ticks = 11
		_check(w.uproot_wild_field(third_pos) and w.storage_ring.count("qingya_cao") == 6, "迁植田可连续再次起出：每次四株，绝不再按初始六株结算")
		var next_pos: Vector2i = _free(w, START)
		third = w.sow_transplanted_field("qingya_field", next_pos)
		third_pos = next_pos
		_check(third != null and third.transplanted and w.storage_ring.count("qingya_cao") == 2, "每轮再用四株重种成功，不额外增加库存")


func _test_both_kinds_and_pending_save() -> void:
	var w = SimWorld.new()
	_check(w.uproot_wild_field(Defs.QINGYA_FIELD_ORIGIN) and w.uproot_wild_field(Defs.CHIYANG_FIELD_ORIGIN), "初始青芽与赤阳都真实起出")
	_check(w.storage_ring.count("qingya_cao") == 6 and w.storage_ring.count("chiyang_hua") == 6, "两种田各自回收六株且互不串料")
	_check(w.buildings.size() == 5 and w.stats["qingya_cao"] == 0 and w.stats["chiyang_hua"] == 0, "两块初始田暂起后无假田、无虚假收获，固定五处仍在")
	var saved: Dictionary = _json_roundtrip(w.to_save_dict())
	_check(int(saved["schema"]) == 15 and saved["uprooted_wild_fields"] == ["qingya_field", "chiyang_field"] and saved["buildings"].size() == 5, "两份原田回收标记显式写入当前 schema 15，不存伪建筑")
	var pending = SimWorld.new()
	_check(pending.restore_from_save_dict(saved) and pending.buildings.size() == 5 and pending.storage_ring.count("qingya_cao") == 6 and pending.storage_ring.count("chiyang_hua") == 6, "全待重种档往返后仍各六株，不复制也不以初始田补齐")
	_check(pending.uproot_wild_field(Defs.QINGYA_FIELD_ORIGIN) == false and pending.storage_ring.count("qingya_cao") == 6, "读档后的待种状态不能再次冒领六株")
	var first: Vector2i = _free(pending, START)
	pending.place_belt(first, Vector2i.RIGHT)
	_check(pending.sow_transplant_block_reason("qingya_field", first) == "occupied" and pending.sow_transplanted_field("qingya_field", first) == null and pending.storage_ring.count("qingya_cao") == 6, "待种田的目标格若已有真实灵渠则拒绝，青芽与赤阳库存均不动")
	var second: Vector2i = _free(pending, START)
	var q = pending.sow_transplanted_field("qingya_field", second)
	_check(q != null and pending.storage_ring.count("chiyang_hua") == 6 and pending.storage_ring.count("qingya_cao") == 2, "先重种已起出的青芽不吞另一块赤阳的库存")
	q.output_buf["qingya_cao"] = 2
	q.total_produced["qingya_cao"] = 7
	q.progress_ticks = 23
	q.bonus_units = 0
	var grown: Dictionary = _json_roundtrip(pending.to_save_dict())
	var planted = SimWorld.new()
	_check(planted.restore_from_save_dict(grown) and planted.storage_ring.count("qingya_cao") == 2, "迁植田与仍待种的另一块田可混合保存、重读")
	var restored_q = planted.building_at(second)
	_check(restored_q != null and restored_q.transplanted and restored_q.progress_ticks == 23 and int(restored_q.output_buf.get("qingya_cao", 0)) == 2 and int(restored_q.total_produced.get("qingya_cao", 0)) == 7, "重读后保留迁植标记、成长进度、缓冲、累计产出与原新址")
	_check(planted.wild_field_action_at(second) == "relocate" and planted.wild_field_uproot_block_reason(second) == "" and planted.building_at(Defs.QINGYA_FIELD_ORIGIN) == null, "读档不把迁植田错认回初始田或迁回旧坐标")
	var fourth: Vector2i = _free(planted, START)
	var c = planted.sow_transplanted_field("chiyang_field", fourth)
	_check(c != null and c.transplanted and c.origin == fourth and planted.storage_ring.count("chiyang_hua") == 2, "另一块赤阳之后也能用它的四株库存独立种回")


func _test_ring_boundaries() -> void:
	var w = SimWorld.new()
	var field = w.building_at(Defs.QINGYA_FIELD_ORIGIN)
	field.output_buf["qingya_cao"] = 2
	w.storage_ring.items = {Defs.CASKET_OUTPUT: 100, "lingye": 2300, "qingya_cao": 95}
	var before: Dictionary = w.storage_ring.to_save().duplicate(true)
	_check(w.storage_ring.used_slots() == 25 and w.storage_ring.free_slots() == 0, "满戒夹具恰好25格且已有一份95株青芽堆")
	_check(w.wild_field_uproot_block_reason(Defs.QINGYA_FIELD_ORIGIN) == "ring_full" and not w.uproot_wild_field(Defs.QINGYA_FIELD_ORIGIN), "回收共需六株基础+二株缓冲+新堆格，但只有5株空位可继堆，整笔拒绝")
	_check(w.building_at(Defs.QINGYA_FIELD_ORIGIN) == field and field.progress_ticks == 0 and w.uprooted_wild_fields.is_empty() and w.storage_ring.to_save() == before, "满戒拒绝不改田、进度、戒指、待种或重复发料")
	w.storage_ring.items["lingye"] = 2200
	_check(w.storage_ring.used_slots() == 24 and w.storage_ring.free_slots() == 1, "腾出一格后仍能接续已有部分青芽堆")
	_check(w.uproot_wild_field(Defs.QINGYA_FIELD_ORIGIN) and w.storage_ring.count("qingya_cao") == 103 and w.storage_ring.used_slots() == 25 and w.storage_ring.count("lingye") == 2200 and w.casket_count() == 100, "同堆95加回收8变103占两格，全量入戒且不吞其他货或错返匣")
	var free_then: Dictionary = w.storage_ring.to_save().duplicate(true)
	_check(w.uproot_wild_field(Defs.QINGYA_FIELD_ORIGIN + Vector2i(1, 1)) == false and w.storage_ring.to_save() == free_then, "成功后再次点击内侧格不能重复回收，库存保持一致")
	var no_ring = SimWorld.new()
	no_ring.uproot_wild_field(Defs.CHIYANG_FIELD_ORIGIN)
	no_ring.storage_ring.take("chiyang_hua", 3)
	_check(no_ring.storage_ring.count("chiyang_hua") == 3 and not no_ring.can_sow_transplant_kind("chiyang_field") and no_ring.sow_transplant_block_reason("chiyang_field", _free(no_ring, START)) == "need_herbs" and no_ring.sow_transplanted_field("chiyang_field", _free(no_ring, START)) == null and no_ring.storage_ring.count("chiyang_hua") == 3, "不足四株同草时不能重种、不消耗三株，仍保留待种标记")


func _test_initial_schema_guards() -> void:
	var w = SimWorld.new()
	var raw: Dictionary = _json_roundtrip(w.to_save_dict())
	_check(str(typeof(raw["uprooted_wild_fields"])) != "" and raw.has("uprooted_wild_fields") and raw["uprooted_wild_fields"].is_empty() and _field_raw(raw, "qingya_field").get("transplanted", null) == false and _field_raw(raw, "chiyang_field").get("transplanted", null) == false, "新局显式存空待种数组，两块初始田都为transplanted=false")
	var w2 = SimWorld.new()
	_check(w2.restore_from_save_dict(raw) and w2.building_at(Defs.QINGYA_FIELD_ORIGIN) != null and w2.building_at(Defs.CHIYANG_FIELD_ORIGIN) != null, "新局15版存档往返仍两初始田原位未迁植")
	var no_key: Dictionary = _json_roundtrip(raw)
	no_key.erase("uprooted_wild_fields")
	_check(not SimWorld.new().restore_from_save_dict(no_key), "schema 15缺回收数组拒绝")
	for bad in [null, {}, "qingya_field", 4]:
		var r: Dictionary = _json_roundtrip(raw)
		r["uprooted_wild_fields"] = bad
		_check(not SimWorld.new().restore_from_save_dict(r), "待种字段必须为数组，拒绝%s" % str(bad))
	for bad_list in [["xuanyin_field"], ["qingya_lingpu"], [""], ["qingya_field", "qingya_field"], ["qingya_field", "xuanyin_field"], [1], [null]]:
		var r: Dictionary = _json_roundtrip(raw)
		r["uprooted_wild_fields"] = bad_list
		_check(not SimWorld.new().restore_from_save_dict(r), "原田记录不得重复、与现存原田冲突或含非法类型：拒绝%s" % str(bad_list))
	for bad in [null, "false", "true", "yes", 0, 1, 4, [], {}]:
		var r: Dictionary = _json_roundtrip(raw)
		_field_raw(r, "qingya_field")["transplanted"] = bad
		_check(not SimWorld.new().restore_from_save_dict(r), "田的transplanted必须为布尔，拒绝%s" % str(bad))
	var missing_bool: Dictionary = _json_roundtrip(raw)
	_field_raw(missing_bool, "qingya_field").erase("transplanted")
	_check(not SimWorld.new().restore_from_save_dict(missing_bool), "schema 15初始田缺少transplanted标记拒绝")
	var chiyang_missing: Dictionary = _json_roundtrip(raw)
	_field_raw(chiyang_missing, "chiyang_field").erase("transplanted")
	_check(not SimWorld.new().restore_from_save_dict(chiyang_missing), "另一初始田也逐个校验transplanted标记")
	var no_initial: Dictionary = _json_roundtrip(raw)
	no_initial["buildings"] = no_initial["buildings"].filter(func(b): return str(b["kind"]) != "qingya_field")
	_check(not SimWorld.new().restore_from_save_dict(no_initial), "待种为空但青芽初始田消失拒绝，不能借删建筑重种或吞并")
	var moved_unflagged: Dictionary = _json_roundtrip(raw)
	var f: Dictionary = _field_raw(moved_unflagged, "qingya_field")
	f["origin"] = [_free(w, START).x, _free(w, START).y]
	f["transplanted"] = true
	_check(not SimWorld.new().restore_from_save_dict(moved_unflagged), "未起出标记却自称transplanted且迁至新址拒绝")
	var forged_initial: Dictionary = _json_roundtrip(raw)
	forged_initial["uprooted_wild_fields"] = ["qingya_field"]
	_check(not SimWorld.new().restore_from_save_dict(forged_initial), "有起出标记却仍把同种田存成原位初始transplanted=false拒绝，不能既领六株又保留初始田")
	var fake_up: Dictionary = _json_roundtrip(raw)
	fake_up["uprooted_wild_fields"] = ["chiyang_field"]
	_field_raw(fake_up, "qingya_field")["transplanted"] = true
	_check(not SimWorld.new().restore_from_save_dict(fake_up), "复制田标记必须对应本种起出，不接受串种或额外迁植建筑")
	var schema11: Dictionary = _json_roundtrip(raw)
	schema11["schema"] = 11
	schema11.erase("uprooted_wild_fields")
	for entry in schema11["buildings"]:
		entry.erase("transplanted")
	_check(SimWorld.new().restore_from_save_dict(schema11), "旧schema 11存档不要求新字段，仍按原版两块初始田恢复")


func _test_schema_validation() -> void:
	var w = SimWorld.new()
	var original: Dictionary = _field_raw(_json_roundtrip(w.to_save_dict()), "qingya_field").duplicate(true)
	w.uproot_wild_field(Defs.QINGYA_FIELD_ORIGIN)
	var pending_raw: Dictionary = _json_roundtrip(w.to_save_dict())
	var restored = SimWorld.new()
	_check(restored.restore_from_save_dict(pending_raw) and restored.storage_ring.count("qingya_cao") == 6 and restored.buildings.size() == 6, "合法待种档：存标记+六株库存，重读待种且不补田")
	var spot: Vector2i = _free(w, START)
	var moved: Dictionary = _json_roundtrip(pending_raw)
	var planted = original.duplicate(true)
	planted["origin"] = [spot.x, spot.y]
	planted["transplanted"] = true
	_replace_field(moved, "qingya_field", planted)
	for version in [12, 13, 14]:
		for fixture in [pending_raw, moved]:
			var legacy: Dictionary = fixture.duplicate(true)
			legacy["schema"] = version
			var upgraded = SimWorld.new()
			_check(upgraded.restore_from_save_dict(legacy) and upgraded.storage_ring.count("qingya_cao") == 6 and upgraded.to_save_dict()["schema"] == 15, "旧档读入不赠草，保存升级至15")
			_check(upgraded.sow_transplanted_field("qingya_field", _free(upgraded, START)) != null and upgraded.storage_ring.count("qingya_cao") == 2, "旧档迁移后可自由种植")
	var planted_world = SimWorld.new()
	_check(planted_world.restore_from_save_dict(moved) and planted_world.is_transplanted_wild_field(planted_world.building_at(spot)) and planted_world.building_at(Defs.QINGYA_FIELD_ORIGIN) == null and planted_world.storage_ring.count("qingya_cao") == 6, "合法已种档：标记+新址transplanted=true恢复为真实迁植田，不从库存再扣")
	for bad_bool in [null, "true", 0, 1, [], {}]:
		var r: Dictionary = _json_roundtrip(pending_raw)
		var bad_field: Dictionary = original.duplicate(true)
		bad_field["origin"] = [spot.x, spot.y]
		bad_field["transplanted"] = bad_bool
		_replace_field(r, "qingya_field", bad_field)
		_check(not SimWorld.new().restore_from_save_dict(r), "有起出标记时迁植田也必须布尔true，拒绝%s" % str(bad_bool))
	var false_flag: Dictionary = _json_roundtrip(pending_raw)
	var unflagged: Dictionary = original.duplicate(true)
	unflagged["transplanted"] = false
	_replace_field(false_flag, "qingya_field", unflagged)
	_check(not SimWorld.new().restore_from_save_dict(false_flag), "起出标记在但田仍为初始false拒绝")
	var canonical_fake: Dictionary = _json_roundtrip(pending_raw)
	var canonical_entry: Dictionary = original.duplicate(true)
	canonical_entry["transplanted"] = true
	_replace_field(canonical_fake, "qingya_field", canonical_entry)
	var cf = SimWorld.new()
	_check(cf.restore_from_save_dict(canonical_fake) and cf.building_at(Defs.QINGYA_FIELD_ORIGIN) != null and cf.is_transplanted_wild_field(cf.building_at(Defs.QINGYA_FIELD_ORIGIN)), "标记为已种时允许就在旧原位种回，但仍标为迁植田，后续只返四株")
	var belt_world = SimWorld.new()
	var belt_spot: Vector2i = _free(belt_world, START)
	belt_world.place_belt(belt_spot, Vector2i.RIGHT)
	belt_world.uproot_wild_field(Defs.QINGYA_FIELD_ORIGIN)
	var belt_raw: Dictionary = _json_roundtrip(belt_world.to_save_dict())
	var belt_field: Dictionary = original.duplicate(true)
	belt_field["origin"] = [belt_spot.x, belt_spot.y]
	belt_field["transplanted"] = true
	_replace_field(belt_raw, "qingya_field", belt_field)
	_check(not SimWorld.new().restore_from_save_dict(belt_raw), "迁植田不可与真实灵渠重叠，重读判为非法")
	for blocked_pos in [[13, 10], [30, 16], [-1, 5], [63, 47]]:
		var r: Dictionary = _json_roundtrip(pending_raw)
		var f: Dictionary = original.duplicate(true)
		f["origin"] = blocked_pos
		f["transplanted"] = true
		_replace_field(r, "qingya_field", f)
		_check(not SimWorld.new().restore_from_save_dict(r), "迁植田必须落在已揭示的可操作土地，拒绝未开放雾格或已占固定地、越界位置%s" % str(blocked_pos))
	var duplicate: Dictionary = _json_roundtrip(pending_raw)
	duplicate["buildings"].append(planted.duplicate(true))
	duplicate["buildings"].append(planted.duplicate(true))
	_check(not SimWorld.new().restore_from_save_dict(duplicate), "同种田也不可重复占格")
	var bad_building: Dictionary = _json_roundtrip(pending_raw)
	bad_building["buildings"].append({"kind": "not_a_field"})
	_check(not SimWorld.new().restore_from_save_dict(bad_building), "坏建筑不会借迁植等待队列绕过通用校验")
	_check(original["transplanted"] == false and int(original["origin"][0]) == Defs.QINGYA_FIELD_ORIGIN.x, "验证所用原始深拷贝不改合法档内的初始田")
