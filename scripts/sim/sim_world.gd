extends RefCounted
## 确定性模拟世界：固定地标、野生灵田、营造匣、统一取放料、修炼与破境、手札统计。

const Defs := preload("res://scripts/sim/game_defs.gd")
const StorageRing := preload("res://scripts/sim/storage_ring.gd")
const ROTATION_SCHEMA := 7
const CASKET_RING_SCHEMA := 8
const AUTO_RECRUIT_SCHEMA := 9
const SITE_FOG_SCHEMA := 10
const REALM_FOG_SCHEMA := 11
const TRANSPLANT_SCHEMA := 12
const SPRING_SCHEMA := 13
const BELT_SHAPES_SCHEMA := 14
const SAVE_SCHEMA := BELT_SHAPES_SCHEMA
const LEGACY_SAVE_SCHEMA := 2
const WENDAO_LEGACY_SCHEMA := 3
const WUXING_LEGACY_SCHEMA := 4
const WUXING_FIELDS_SCHEMA := 5
const MANUAL_RECIPE_SCHEMA := 6
const RARE_FIELDS := ["xuanyin_field", "zixia_field"]
const CARD_FIRST := "first_breakthrough"
const CARD_SECOND := "second_breakthrough"


class BeltCell:
	var item: String = ""
	var dir: Vector2i = Vector2i.RIGHT
	var shape: String = "straight"
	var steps: int = 0
	var bonus_units: int = 0


class Building:
	var kind: String = ""
	var origin: Vector2i = Vector2i.ZERO
	var recipe_id: String = ""
	var active_recipe_id: String = ""
	var crafting: bool = false
	var progress_ticks: int = 0
	var bonus_units: int = 0
	var input_buf: Dictionary = {}
	var output_buf: Dictionary = {}
	var total_produced: Dictionary = {}
	var occupant: int = -1
	var out_cursor: int = 0
	var rotation_enabled: bool = false
	var rotation_tier: int = -1
	var transplanted: bool = false


class Disciple:
	var index: int = 0
	var profile_id: String = ""
	var spirit_root: String = ""
	var recruited: bool = false
	var realm_tier: int = 0
	var realm: String = "lianqi"
	var cultivation: int = 0
	var assigned_room = null
	var stationed_at = null
	var phase: String = "idle"
	var buffer_level: int = 0
	var progress_ticks: int = 0
	var breakthrough_ticks: int = 0
	var breakthrough_stage: String = ""
	var waiting_for_pill: bool = false


var belts: Dictionary = {}
var buildings: Array[Building] = []
var occupied: Dictionary = {}
# 整图境界墨雾的可见可操作矩形；新局随筑基、金丹扩大，旧档可含既有建设用地。
var realm_fog_revealed: Rect2i = Rect2i(22, 14, 20, 20)
var disciples: Array[Disciple] = []
var events: Array[Dictionary] = []
var stats: Dictionary = {}
var elapsed_ticks: int = 0
var sect_first_reserved: bool = true
var sect_first_breakthrough_done: bool = false
var vein_progress: int = 0
var vein_awake: bool = false
var vein_wake_ticks: int = 0
var storage_ring = StorageRing.new()
var pending_caskets: int = 0
var zhuji_stock: int = 1
var guide_done: Array[String] = []
var pending_cards: Array[Dictionary] = []
var wendao_cycle_started: bool = false
var wendao_phase_ticks: int = 0
var wendao_candidate: Dictionary = {}
var wendao_stones: int = 0
var wendao_rng_state: int = Defs.WENDAO_RNG_SEED
var pending_wendao_refund: int = 0
# 仅记录已起出的初始田，因此每块初始田最多被替代成一块可反复移址的迁植田。
var uprooted_wild_fields: Dictionary = {}


func _init() -> void:
	_reset_runtime()
	_add_fixed("lingyan_a", Defs.LINGYAN_A_ORIGIN)
	_add_fixed("lingyan_b", Defs.LINGYAN_B_ORIGIN)
	_add_fixed("quanyan", Defs.VEIN_ORIGIN)
	_add_fixed("qingya_field", Defs.QINGYA_FIELD_ORIGIN)
	_add_fixed("chiyang_field", Defs.CHIYANG_FIELD_ORIGIN)
	_add_fixed("xuanyin_field", Defs.XUANYIN_FIELD_ORIGIN)
	_add_fixed("zixia_field", Defs.ZIXIA_FIELD_ORIGIN)
	for i in Defs.DISCIPLE_DEFS.size():
		var d := Disciple.new()
		d.index = i
		d.profile_id = str(Defs.DISCIPLE_DEFS[i]["id"])
		d.spirit_root = str(Defs.DISCIPLE_DEFS[i]["spirit_root"])
		disciples.append(d)


func _reset_runtime() -> void:
	belts.clear()
	buildings.clear()
	occupied.clear()
	realm_fog_revealed = Defs.REALM_FOG_RECTS[0]
	disciples.clear()
	events.clear()
	stats = {
		"qi": 0, "lingye": 0, "qingya_cao": 0, "chiyang_hua": 0, "juqi_dan": 0, "lingshi": 0, "zhuji_dan": 0,
		"xuanyin_shen": 0, "zixia_zhi": 0, "peiyuan_dan": 0, "ningjin_dan": 0,
		"zhuji_dan_crafted": 0, "peiyuan_dan_crafted": 0, "ningjin_dan_crafted": 0,
		"juqi_dan_consumed": 0, "zhuji_dan_consumed": 0, "peiyuan_dan_consumed": 0, "ningjin_dan_consumed": 0,
		"room_assigned": 0, "cultivation_peak": 0, "qi_belt_flow": 0,
		"second_breakthroughs": 0, "jindan_breakthroughs": 0, "julingshi_built": 0, "lingshi_offered": 0,
		"wendao_built": 0, "wendao_recruited": 0, "wendao_stones_received": 0,
		"gardens_built": 0, "caskets_crafted": 0, "station_assigned": 0,
	}
	elapsed_ticks = 0
	sect_first_reserved = true
	sect_first_breakthrough_done = false
	vein_progress = 0
	vein_awake = false
	vein_wake_ticks = 0
	storage_ring.clear()
	pending_caskets = 0
	storage_ring.add(Defs.CASKET_OUTPUT, Defs.INITIAL_CASKETS)
	zhuji_stock = 1
	guide_done.clear()
	pending_cards.clear()
	wendao_cycle_started = false
	wendao_phase_ticks = 0
	wendao_candidate = {}
	wendao_stones = 0
	wendao_rng_state = Defs.WENDAO_RNG_SEED
	pending_wendao_refund = 0
	uprooted_wild_fields.clear()


func _add_fixed(kind: String, origin: Vector2i) -> Building:
	var b := _make_building(kind, origin)
	buildings.append(b)
	for cell in footprint_cells(kind, origin):
		occupied[cell] = b
	return b


func _make_building(kind: String, origin: Vector2i) -> Building:
	var def: Dictionary = Defs.BUILDING_KINDS[kind]
	var b := Building.new()
	b.kind = kind
	b.origin = origin
	b.recipe_id = str(def.get("recipe", ""))
	var inputs: Array[String] = []
	var outputs: Array[String] = []
	match str(def["category"]):
		"source", "vein":
			outputs.append(str(def["output"]))
		"wild", "garden":
			outputs.append(str(def["output"]))
		"machine":
			for rid in _recipes_for_kind(kind):
				var rec: Dictionary = Defs.RECIPES[rid]
				for item in rec["inputs"].keys():
					if not inputs.has(str(item)):
						inputs.append(str(item))
				for item in rec["outputs"].keys():
					if not outputs.has(str(item)):
						outputs.append(str(item))
		"cultivation":
			for rule in Defs.CULTIVATION_RULES.values():
				for item in [rule["daily_item"], rule["breakthrough_item"]]:
					if not inputs.has(str(item)):
						inputs.append(str(item))
	for item in inputs:
		b.input_buf[item] = 0
	for item in outputs:
		b.output_buf[item] = 0
		b.total_produced[item] = 0
	if kind == "danlu":
		b.recipe_id = ""
	return b


func _recipes_for_kind(kind: String) -> Array[String]:
	var out: Array[String] = []
	var def: Dictionary = Defs.BUILDING_KINDS.get(kind, {})
	if def.has("recipe"):
		out.append(str(def["recipe"]))
	if def.has("alternate_recipe"):
		out.append(str(def["alternate_recipe"]))
	for rid in def.get("extra_recipes", []):
		if not out.has(str(rid)):
			out.append(str(rid))
	return out


func elapsed_days() -> float:
	return Defs.ticks_to_days(float(elapsed_ticks))


func in_bounds(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < Defs.MAP_SIZE.x and tile.y < Defs.MAP_SIZE.y


## 64×48 青岚谷：外圈三格为围合地貌，中央 58×42 全部可建。
func is_terrain_blocked(tile: Vector2i) -> bool:
	if not in_bounds(tile):
		return true
	return tile.x < 3 or tile.x > Defs.MAP_SIZE.x - 4 or tile.y < 3 or tile.y > Defs.MAP_SIZE.y - 4


func footprint_cells(kind: String, origin: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var def: Dictionary = Defs.BUILDING_KINDS.get(kind, {})
	if def.is_empty():
		return out
	var size: Vector2i = def["size"]
	for dy in size.y:
		for dx in size.x:
			out.append(origin + Vector2i(dx, dy))
	return out


func building_at(tile: Vector2i):
	return occupied.get(tile, null)


func has_building_kind(kind: String) -> bool:
	for b in buildings:
		if b.kind == kind:
			return true
	return false


func _fixed_building(kind: String):
	for b in buildings:
		if b.kind == kind:
			return b
	return null


func disciple_name_at(index: int) -> String:
	if index < 0 or index >= disciples.size():
		return Defs.disciple_name(index)
	var d: Disciple = disciples[index]
	if d.recruited:
		return Defs.recruit_name(d.profile_id)
	return Defs.disciple_name(index)


func disciple_root_at(index: int) -> String:
	if index < 0 or index >= disciples.size():
		return ""
	return Defs.root_name(disciples[index].spirit_root)


func disciple_capacity_for_tier(tier: int) -> int:
	if tier < 0:
		return 0
	var highest: int = 0
	for d in disciples:
		highest = maxi(highest, d.realm_tier)
	if tier > highest:
		return 0
	return 1 << (highest - tier + 1)


func disciple_count_at_tier(tier: int) -> int:
	var count: int = 0
	for d in disciples:
		if d.realm_tier == tier:
			count += 1
	return count


## 破境名额按目标境界结算：若此次突破会抬高宗门最高大境界，新上限立即生效。
## 只限制新进入目标境界者；在炼破境者预留名额，旧档已超额在册的弟子不被移除或降境。
func has_breakthrough_slot(disciple_index: int) -> bool:
	if disciple_index < 0 or disciple_index >= disciples.size():
		return false
	var d: Disciple = disciples[disciple_index]
	if not Defs.CULTIVATION_RULES.has(d.realm_tier) or d.realm_tier + 1 >= Defs.REALM_NAMES.size():
		return false
	var target_tier: int = d.realm_tier + 1
	var highest: int = target_tier
	for other in disciples:
		highest = maxi(highest, other.realm_tier)
	var target_cap: int = 1 << (highest - target_tier + 1)
	var committed: int = disciple_count_at_tier(target_tier)
	for other in disciples:
		if other.index != d.index and other.phase == "breaking" and other.realm_tier + 1 == target_tier:
			committed += 1
	return committed < target_cap


func wendao_unlocked() -> bool:
	return int(stats.get("second_breakthroughs", 0)) >= 1


func wendao_building():
	for b in buildings:
		if b.kind == Defs.WENDAO_KIND:
			return b
	return null


func wuxing_unlocked() -> bool:
	return int(stats.get("wendao_built", 0)) >= 1


func _root_provider(root_id: String):
	var best = null
	if not wuxing_unlocked():
		return null
	for d in disciples:
		if d.spirit_root != root_id:
			continue
		if best == null or d.realm_tier > best.realm_tier:
			best = d
	return best


func root_qi_provider_index(root_id: String) -> int:
	var d = _root_provider(root_id)
	return -1 if d == null else d.index


func root_qi_percent(root_id: String) -> int:
	var d = _root_provider(root_id)
	if d == null:
		return 0
	return mini(Defs.WUXING_QI_CAP, (d.realm_tier + 1) * Defs.WUXING_QI_PER_TIER)


func station_work_percent(disciple_index: int) -> int:
	if disciple_index < 0 or disciple_index >= disciples.size():
		return 0
	var d: Disciple = disciples[disciple_index]
	var cap: int = Defs.cultivation_cap(d.realm_tier)
	if cap <= 0:
		return 0
	var work: int = (d.realm_tier + 1) * Defs.WUXING_WORK_PER_TIER + (d.cultivation * Defs.WUXING_WORK_PROGRESS) / cap
	return mini(Defs.WUXING_WORK_CAP, work)


func station_same_percent(disciple_index: int, building_kind: String) -> int:
	if not wuxing_unlocked() or disciple_index < 0 or disciple_index >= disciples.size():
		return 0
	var d: Disciple = disciples[disciple_index]
	var applies: bool = building_kind == "danlu" and d.spirit_root == "fire"
	applies = applies or (building_kind == Defs.TIANGONG_KIND and d.spirit_root in ["metal", "fire"])
	if not applies:
		return 0
	return mini(Defs.WUXING_SAME_CAP, (d.realm_tier + 1) * Defs.WUXING_SAME_PER_TIER)


func building_bonus_detail(b) -> Dictionary:
	var out: Dictionary = {
		"total": 0, "qi_root": "", "qi_percent": 0, "dual": false,
		"stationed": -1, "station_work": 0, "station_same": 0,
	}
	if b == null or not buildings.has(b) or not wuxing_unlocked():
		return out
	var kind: String = str(b.kind)
	match kind:
		"julingzhen":
			out["qi_root"] = "water"
		"julingshi":
			out["qi_root"] = "earth"
		"danlu":
			out["qi_root"] = "fire"
		Defs.QINGYA_PLOT_KIND, Defs.CHIYANG_PLOT_KIND:
			out["qi_root"] = "wood"
		Defs.TIANGONG_KIND:
			out["dual"] = true
			var metal: int = root_qi_percent("metal")
			var fire: int = root_qi_percent("fire")
			out["qi_root"] = "fire" if fire > metal else "metal"
			out["qi_percent"] = maxi(metal, fire)
	if str(out["qi_root"]) != "" and not bool(out["dual"]):
		out["qi_percent"] = root_qi_percent(str(out["qi_root"]))
	if kind in Defs.STATION_KINDS and b.occupant >= 0 and b.occupant < disciples.size():
		var d: Disciple = disciples[b.occupant]
		if d.stationed_at == b and d.phase == "stationed":
			out["stationed"] = d.index
			out["station_work"] = station_work_percent(d.index)
			out["station_same"] = station_same_percent(d.index, kind)
	out["total"] = int(out["qi_percent"]) + int(out["station_work"]) + int(out["station_same"])
	return out


func building_bonus_percent(b) -> int:
	return int(building_bonus_detail(b)["total"])


func belt_bonus_percent() -> int:
	return root_qi_percent("water")


func wendao_days_left() -> float:
	if wendao_building() == null or not wendao_cycle_started:
		return 0.0
	return Defs.ticks_to_days(float(maxi(0, Defs.wendao_period_ticks() - wendao_phase_ticks)))


func wendao_candidate_name() -> String:
	if wendao_candidate.is_empty():
		return ""
	return Defs.recruit_name(str(wendao_candidate.get("profile_id", "")))


func wendao_candidate_root() -> String:
	if wendao_candidate.is_empty():
		return ""
	return str(wendao_candidate.get("spirit_root", ""))


func _wendao_profile_in_use(profile_id: String) -> bool:
	for d in disciples:
		if d.profile_id == profile_id:
			return true
	return false


func _wendao_available_profile_ids() -> Array[String]:
	var available: Array[String] = []
	for profile_id in Defs.recruit_profile_ids():
		if not _wendao_profile_in_use(profile_id):
			available.append(profile_id)
	return available


func wendao_auto_status() -> String:
	if wendao_building() == null or not wendao_cycle_started:
		return "inactive"
	if _wendao_available_profile_ids().is_empty():
		return "roster_exhausted"
	if wendao_stones < Defs.WENDAO_RECRUIT_COST:
		return "needs_stones"
	if disciple_count_at_tier(0) >= disciple_capacity_for_tier(0):
		return "quota_full"
	if wendao_candidate.is_empty():
		return "awaiting_candidate"
	return "ready"


func _wendao_candidate_admissible() -> bool:
	if wendao_building() == null or wendao_candidate.is_empty():
		return false
	var profile_id: String = str(wendao_candidate.get("profile_id", ""))
	return not Defs.recruit_identity(profile_id).is_empty() and not _wendao_profile_in_use(profile_id)


func _try_auto_recruit_wendao() -> bool:
	if not _wendao_candidate_admissible() or wendao_stones < Defs.WENDAO_RECRUIT_COST:
		return false
	if disciple_count_at_tier(0) >= disciple_capacity_for_tier(0):
		return false
	var d := Disciple.new()
	d.index = disciples.size()
	d.profile_id = str(wendao_candidate["profile_id"])
	d.spirit_root = str(wendao_candidate["spirit_root"])
	d.recruited = true
	d.realm_tier = 0
	d.realm = "lianqi"
	d.cultivation = clampi(int(wendao_candidate.get("cultivation", 0)), Defs.WENDAO_CULTIVATION_MIN, Defs.WENDAO_CULTIVATION_MAX)
	wendao_stones -= Defs.WENDAO_RECRUIT_COST
	disciples.append(d)
	_inc_stat("wendao_recruited")
	events.append({"type": "wendao_recruited", "disciple": d, "spent": Defs.WENDAO_RECRUIT_COST})
	wendao_candidate = {}
	wendao_phase_ticks = 0
	_sync_guides()
	return true


func _wendao_randi(size: int) -> int:
	if size <= 1:
		return 0
	var x: int = wendao_rng_state & 0xffffffff
	x ^= (x << 13) & 0xffffffff
	x ^= x >> 17
	x ^= (x << 5) & 0xffffffff
	wendao_rng_state = x & 0xffffffff
	return wendao_rng_state % size


func _generate_wendao_candidate() -> bool:
	var available: Array[String] = _wendao_available_profile_ids()
	if available.is_empty():
		wendao_candidate = {}
		return false
	var profile_id: String = available[_wendao_randi(available.size())]
	var root_id: String = str(Defs.WENDAO_ROOTS[_wendao_randi(Defs.WENDAO_ROOTS.size())])
	wendao_candidate = {
		"profile_id": profile_id, "spirit_root": root_id, "realm_tier": 0,
		"cultivation": Defs.WENDAO_CULTIVATION_MIN + _wendao_randi(Defs.WENDAO_CULTIVATION_MAX - Defs.WENDAO_CULTIVATION_MIN + 1),
	}
	return true


func _begin_wendao() -> void:
	if wendao_cycle_started:
		return
	wendao_cycle_started = true
	wendao_phase_ticks = 0
	if wendao_candidate.is_empty():
		_generate_wendao_candidate()


func _step_wendao(_b: Building) -> void:
	if wendao_building() == null:
		return
	if wendao_stones < Defs.WENDAO_STONE_CAP:
		for tile in _adjacent_belt_tiles(_b):
			if not _is_inbound_for(tile, _b):
				continue
			var belt: BeltCell = belts[tile]
			if belt.item != "lingshi":
				continue
			belt.item = ""
			belt.steps = 0
			belt.bonus_units = 0
			wendao_stones += 1
			_inc_stat("wendao_stones_received")
			events.append({"type": "wendao_stone_received", "amount": 1, "stored": wendao_stones})
			break
	if _try_auto_recruit_wendao():
		return
	wendao_phase_ticks += 1
	if wendao_phase_ticks >= Defs.wendao_period_ticks():
		wendao_phase_ticks = 0
		_generate_wendao_candidate()
		_try_auto_recruit_wendao()


func _flush_pending_wendao_refund(announce: bool = false) -> int:
	if pending_wendao_refund <= 0:
		return 0
	var amount: int = mini(pending_wendao_refund, storage_ring.max_addable("lingshi"))
	if amount <= 0 or not storage_ring.add("lingshi", amount):
		return 0
	pending_wendao_refund -= amount
	if announce:
		events.append({"type": "wendao_refund_deposited", "amount": amount, "remaining": pending_wendao_refund})
	return amount


## 当前最高已达成大境界：0 炼气、1 筑基、2 金丹；只增不减。
func realm_fog_rank() -> int:
	var rank: int = 1 if sect_first_breakthrough_done else 0
	for d in disciples:
		rank = maxi(rank, clampi(int(d.realm_tier), 0, 2))
	return rank


func realm_fog_rect() -> Rect2i:
	return realm_fog_revealed


func is_realm_fogged(tile: Vector2i) -> bool:
	return not realm_fog_revealed.has_point(tile)


func is_building_revealed(b) -> bool:
	return b != null and not is_realm_fogged(b.origin)


func is_building_locked(b) -> bool:
	if b == null:
		return false
	if str(b.kind) == "lingyan_b" and not sect_first_breakthrough_done:
		return true
	return is_realm_fogged(b.origin)


func is_landmark_locked(tile: Vector2i) -> bool:
	return is_building_locked(building_at(tile))


func _union_rect(a: Rect2i, b: Rect2i) -> Rect2i:
	var x0: int = mini(a.position.x, b.position.x)
	var y0: int = mini(a.position.y, b.position.y)
	var x1: int = maxi(a.end.x, b.end.x)
	var y1: int = maxi(a.end.y, b.end.y)
	return Rect2i(x0, y0, x1 - x0, y1 - y0)


## 把已开放区域扩到该境界标准矩形；旧档异常靠外的既有建设用地也不回缩。
func _expand_realm_fog_to_rank(rank: int) -> Dictionary:
	var target: Rect2i = Defs.REALM_FOG_RECTS[clampi(rank, 0, Defs.REALM_FOG_RECTS.size() - 1)]
	var expanded: Rect2i = _union_rect(realm_fog_revealed, target)
	if expanded == realm_fog_revealed:
		return {}
	var old_rect: Rect2i = realm_fog_revealed
	realm_fog_revealed = expanded
	return {"from_rect": _rect_to_array(old_rect), "to_rect": _rect_to_array(expanded)}


func _rect_to_array(rect: Rect2i) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]


func _array_to_rect(raw: Array) -> Rect2i:
	return Rect2i(int(raw[0]), int(raw[1]), int(raw[2]), int(raw[3]))


func _rect_contains(outer: Rect2i, inner: Rect2i) -> bool:
	return inner.position.x >= outer.position.x and inner.position.y >= outer.position.y and inner.end.x <= outer.end.x and inner.end.y <= outer.end.y


## 旧档不把已有物罩回雾里：可见区至少包住全部既有建筑与灵渠；迁移补建的雾下固定物不算。
func _legacy_revealed_rect(rank: int, exclude_fixed: Array[String] = []) -> Rect2i:
	var rect: Rect2i = Defs.REALM_FOG_RECTS[clampi(rank, 0, Defs.REALM_FOG_RECTS.size() - 1)]
	for b in buildings:
		if exclude_fixed.has(str(b.kind)):
			continue
		for cell in footprint_cells(b.kind, b.origin):
			rect = _union_rect(rect, Rect2i(cell, Vector2i.ONE))
	for tile in belts.keys():
		rect = _union_rect(rect, Rect2i(tile, Vector2i.ONE))
	return rect


func _can_fixed_site(kind: String, origin: Vector2i) -> bool:
	for cell in footprint_cells(kind, origin):
		if not in_bounds(cell) or is_terrain_blocked(cell) or occupied.has(cell) or belts.has(cell):
			return false
	return true


func _nearest_fixed_site(kind: String, preferred: Vector2i, avoid: Rect2i = Rect2i()) -> Vector2i:
	var avoiding: bool = avoid.size.x > 0 and avoid.size.y > 0
	if not avoiding and _can_fixed_site(kind, preferred):
		return preferred
	var best := Vector2i(-1, -1)
	var best_distance: int = 1 << 30
	var size: Vector2i = Defs.BUILDING_KINDS[kind]["size"]
	for y in range(3, Defs.MAP_SIZE.y - 3 - size.y + 1):
		for x in range(3, Defs.MAP_SIZE.x - 3 - size.x + 1):
			var candidate := Vector2i(x, y)
			var distance: int = abs(x - preferred.x) + abs(y - preferred.y)
			if distance >= best_distance or not _can_fixed_site(kind, candidate):
				continue
			if avoiding and avoid.intersects(Rect2i(candidate, size)):
				continue
			best = candidate
			best_distance = distance
	return best


## 旧档读取：两稀圃此前可能尚未落成；如今作为固定设施存在，但应留在未开放区到筑基。
func _ensure_legacy_fixed_fields() -> Array[String]:
	var added: Array[String] = []
	for kind in RARE_FIELDS:
		if has_building_kind(kind):
			continue
		var preferred: Vector2i = Defs.XUANYIN_FIELD_ORIGIN if kind == "xuanyin_field" else Defs.ZIXIA_FIELD_ORIGIN
		var avoid: Rect2i = Defs.REALM_FOG_RECTS[0] if not sect_first_breakthrough_done else Rect2i()
		var site: Vector2i = _nearest_fixed_site(kind, preferred, avoid)
		if site == Vector2i(-1, -1):
			added.append("__failed__")
			return added
		_add_fixed(kind, site)
		added.append(kind)
	return added


func can_build(kind: String) -> bool:
	if kind == "belt":
		return true
	if not Defs.BUILDING_KINDS.has(kind):
		return false
	var def: Dictionary = Defs.BUILDING_KINDS[kind]
	if not bool(def.get("buildable", false)):
		return false
	if str(def.get("unlock", "")) == "first_breakthrough" and not sect_first_breakthrough_done:
		return false
	if str(def.get("unlock", "")) == Defs.WENDAO_UNLOCK:
		if not wendao_unlocked() or has_building_kind(kind):
			return false
	if str(def.get("unlock", "")) == Defs.WUXING_UNLOCK and not wuxing_unlocked():
		return false
	return true


func casket_count() -> int:
	return storage_ring.count(Defs.CASKET_OUTPUT)


func _flush_pending_caskets(announce: bool = false) -> int:
	if pending_caskets <= 0:
		return 0
	var amount: int = mini(pending_caskets, storage_ring.max_addable(Defs.CASKET_OUTPUT))
	if amount <= 0 or not storage_ring.add(Defs.CASKET_OUTPUT, amount):
		return 0
	pending_caskets -= amount
	if announce:
		events.append({"type": "casket_reward_stored", "amount": amount, "remaining": pending_caskets})
	return amount


func _grant_caskets(amount: int) -> void:
	if amount <= 0:
		return
	pending_caskets += amount
	_flush_pending_caskets()
	if pending_caskets > 0:
		events.append({"type": "casket_reward_waiting", "amount": pending_caskets})


func can_afford_building(_kind: String) -> bool:
	return casket_count() > 0


func can_place_building(kind: String, origin: Vector2i) -> bool:
	if not Defs.BUILDING_KINDS.has(kind):
		return false
	for cell in footprint_cells(kind, origin):
		if not in_bounds(cell) or is_terrain_blocked(cell) or occupied.has(cell) or belts.has(cell) or is_realm_fogged(cell):
			return false
	return true


func can_place_belt(tile: Vector2i) -> bool:
	if not in_bounds(tile) or is_terrain_blocked(tile) or occupied.has(tile) or is_realm_fogged(tile):
		return false
	return true


func place_belt(tile: Vector2i, dir: Vector2i, shape: String = "straight") -> bool:
	if not can_place_belt(tile) or not Defs.is_cardinal(dir) or not Defs.is_belt_shape(shape):
		return false
	if belts.has(tile):
		var existing: BeltCell = belts[tile]
		existing.dir = dir
		existing.shape = shape
		return true
	var cell := BeltCell.new()
	cell.dir = dir
	cell.shape = shape
	belts[tile] = cell
	return true


func remove_belt(tile: Vector2i) -> bool:
	if not belts.has(tile) or is_realm_fogged(tile):
		return false
	belts.erase(tile)
	return true


func place_building(kind: String, origin: Vector2i):
	if not can_build(kind) or not can_afford_building(kind) or not can_place_building(kind, origin):
		return null
	if not storage_ring.take_one(Defs.CASKET_OUTPUT):
		return null
	var b := _make_building(kind, origin)
	buildings.append(b)
	for cell in footprint_cells(kind, origin):
		occupied[cell] = b
	if kind == "julingshi":
		_inc_stat("julingshi_built")
	if kind in Defs.PLAYER_GARDENS:
		_inc_stat("gardens_built")
		_sync_guides()
	if kind == Defs.WENDAO_KIND:
		_inc_stat("wendao_built")
		_begin_wendao()
		_sync_guides()
	return b


func _add_refund(refund: Dictionary, item: String, amount: int) -> void:
	if amount > 0:
		refund[item] = int(refund.get(item, 0)) + amount


func _building_removal_refund(b: Building) -> Dictionary:
	var refund: Dictionary = {Defs.CASKET_OUTPUT: 1}
	if str(Defs.BUILDING_KINDS[b.kind]["category"]) == "machine" and b.crafting:
		var active: String = b.active_recipe_id if b.active_recipe_id != "" else b.recipe_id
		if Defs.RECIPES.has(active):
			for item in Defs.RECIPES[active]["inputs"].keys():
				_add_refund(refund, str(item), int(Defs.RECIPES[active]["inputs"][item]))
	for item in b.input_buf.keys():
		_add_refund(refund, str(item), int(b.input_buf[item]))
	for item in b.output_buf.keys():
		_add_refund(refund, str(item), int(b.output_buf[item]))
	if b.kind == "xiulian" and b.occupant >= 0:
		var d: Disciple = disciples[b.occupant]
		if d.assigned_room == b and d.buffer_level > 0 and Defs.CULTIVATION_RULES.has(d.realm_tier):
			var daily: String = str(Defs.CULTIVATION_RULES[d.realm_tier]["daily_item"])
			_add_refund(refund, daily, d.buffer_level)
	if b.kind == Defs.WENDAO_KIND:
		_add_refund(refund, "lingshi", wendao_stones)
	return refund


func building_removal_block_reason(origin: Vector2i) -> String:
	var b = occupied.get(origin, null)
	if b == null or not bool(Defs.BUILDING_KINDS[b.kind].get("buildable", false)):
		return "not_buildable"
	if is_realm_fogged(b.origin):
		return "fogged"
	if b.kind == "xiulian" and b.occupant >= 0 and disciples[b.occupant].phase == "breaking":
		return "breaking"
	if not storage_ring.can_add_many(_building_removal_refund(b)):
		return "ring_full"
	return ""


func remove_building_at(origin: Vector2i) -> bool:
	var b = occupied.get(origin, null)
	var reason: String = building_removal_block_reason(origin)
	if reason != "":
		return false
	var refund: Dictionary = _building_removal_refund(b)
	if not storage_ring.add_many(refund):
		return false
	if b.kind == "xiulian" and b.occupant >= 0:
		var d: Disciple = disciples[b.occupant]
		d.assigned_room = null
		d.phase = "idle"
		d.waiting_for_pill = false
		d.buffer_level = 0
		b.occupant = -1
		b.crafting = false
	elif b.kind in Defs.STATION_KINDS and b.occupant >= 0:
		var worker: Disciple = disciples[b.occupant]
		worker.stationed_at = null
		worker.phase = "idle"
		b.occupant = -1
	if b.kind == Defs.WENDAO_KIND:
		wendao_stones = 0
	for cell in footprint_cells(b.kind, b.origin):
		occupied.erase(cell)
	buildings.erase(b)
	return true


func is_transplant_field_kind(kind: String) -> bool:
	return Defs.TRANSPLANT_FIELD_ITEMS.has(kind)


func is_original_wild_field(b) -> bool:
	return b != null and buildings.has(b) and is_transplant_field_kind(str(b.kind)) and not b.transplanted


func is_transplanted_wild_field(b) -> bool:
	return b != null and buildings.has(b) and is_transplant_field_kind(str(b.kind)) and b.transplanted


## 仅尚未重种的已起田：每种对应一块迁植名额，不因库存里另有灵草而增加。
func pending_transplant_kinds() -> Array[String]:
	var out: Array[String] = []
	for kind in Defs.TRANSPLANT_FIELD_ITEMS.keys():
		if uprooted_wild_fields.has(str(kind)) and not has_building_kind(str(kind)):
			out.append(str(kind))
	return out


## 选中野生田时区分初始田与已迁植田；普通建筑、商铺灵圃和稀有灵圃均返回空串。
func wild_field_action_at(origin: Vector2i) -> String:
	var b = building_at(origin)
	if b == null or not buildings.has(b) or not is_transplant_field_kind(str(b.kind)):
		return ""
	return "relocate" if b.transplanted else "uproot"


func _wild_field_return_refund(b: Building) -> Dictionary:
	var kind: String = str(b.kind)
	var item: String = str(Defs.TRANSPLANT_FIELD_ITEMS.get(kind, ""))
	if item == "":
		return {}
	var refund: Dictionary = {}
	# 尚未送出的已收获灵草随田一起回收，不把生长中的半轮折现。
	_add_refund(refund, item, Defs.TRANSPLANT_PLANT_COST if b.transplanted else Defs.FIELD_UPROOT_RETURN)
	for other in b.output_buf.keys():
		_add_refund(refund, str(other), int(b.output_buf[other]))
	return refund


func field_uproot_refund(origin: Vector2i) -> Dictionary:
	var b = building_at(origin)
	if b == null or not buildings.has(b) or not is_transplant_field_kind(str(b.kind)):
		return {}
	return _wild_field_return_refund(b)


func wild_field_uproot_block_reason(origin: Vector2i) -> String:
	var b = building_at(origin)
	if b == null or not buildings.has(b) or not is_transplant_field_kind(str(b.kind)):
		return "not_field"
	if is_realm_fogged(b.origin):
		return "fogged"
	if not storage_ring.can_add_many(_wild_field_return_refund(b)):
		return "ring_full"
	return ""


## 整笔回收 6（初始田）或 4（迁植田）株，以及田内已产出的缓冲；不耗/不返营造匣。
func uproot_wild_field(origin: Vector2i) -> bool:
	if wild_field_uproot_block_reason(origin) != "":
		return false
	var b: Building = occupied.get(origin, null)
	var refund: Dictionary = _wild_field_return_refund(b)
	if not storage_ring.add_many(refund):
		return false
	var was_initial: bool = not b.transplanted
	for cell in footprint_cells(b.kind, b.origin):
		occupied.erase(cell)
	buildings.erase(b)
	if was_initial:
		uprooted_wild_fields[str(b.kind)] = true
	return true


func can_sow_transplant_kind(kind: String) -> bool:
	if not is_transplant_field_kind(kind) or not uprooted_wild_fields.has(kind) or has_building_kind(kind):
		return false
	return storage_ring.count(str(Defs.TRANSPLANT_FIELD_ITEMS[kind])) >= Defs.TRANSPLANT_PLANT_COST


func sow_transplant_block_reason(kind: String, origin: Vector2i) -> String:
	if not is_transplant_field_kind(kind):
		return "not_field"
	if not uprooted_wild_fields.has(kind):
		return "not_uprooted"
	if has_building_kind(kind):
		return "already_planted"
	if storage_ring.count(str(Defs.TRANSPLANT_FIELD_ITEMS[kind])) < Defs.TRANSPLANT_PLANT_COST:
		return "need_herbs"
	for cell in footprint_cells(kind, origin):
		if not in_bounds(cell) or is_terrain_blocked(cell):
			return "terrain"
		if is_realm_fogged(cell):
			return "fogged"
		if occupied.has(cell) or belts.has(cell):
			return "occupied"
	return ""


func can_sow_transplanted_field(kind: String, origin: Vector2i) -> bool:
	return sow_transplant_block_reason(kind, origin) == ""


## 以四株同草在原地种出迁植田；从首刻重新生长，不耗营造匣。
func sow_transplanted_field(kind: String, origin: Vector2i):
	if sow_transplant_block_reason(kind, origin) != "":
		return null
	var item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[kind])
	if not storage_ring.take(item, Defs.TRANSPLANT_PLANT_COST):
		return null
	var b := _make_building(kind, origin)
	b.transplanted = true
	buildings.append(b)
	for cell in footprint_cells(kind, origin):
		occupied[cell] = b
	events.append({"type": "wild_field_transplanted", "kind": kind, "origin": origin, "item": item, "spent": Defs.TRANSPLANT_PLANT_COST})
	return b


func assign_disciple(disciple_index: int, room) -> bool:
	if room == null or not buildings.has(room) or str(room.kind) != "xiulian":
		return false
	if disciple_index < 0 or disciple_index >= disciples.size():
		return false
	var d: Disciple = disciples[disciple_index]
	if d.assigned_room != null or d.stationed_at != null or d.phase == "breaking" or not Defs.CULTIVATION_RULES.has(d.realm_tier):
		return false
	if int(room.occupant) != -1:
		return false
	d.assigned_room = room
	d.phase = "idle"
	d.waiting_for_pill = false
	room.occupant = d.index
	_inc_stat("room_assigned")
	return true


func unassign_disciple(disciple_index: int) -> bool:
	if disciple_index < 0 or disciple_index >= disciples.size():
		return false
	var d: Disciple = disciples[disciple_index]
	if d.assigned_room == null or d.phase == "breaking":
		return false
	var room: Building = d.assigned_room
	room.occupant = -1
	room.crafting = false
	# 手点召回即接管这间修炼室，保留所选境界但不再自动补人。
	room.rotation_enabled = false
	d.assigned_room = null
	d.phase = "idle"
	d.waiting_for_pill = false
	return true


func rotation_unlocked() -> bool:
	return int(stats.get("second_breakthroughs", 0)) >= 1


func _valid_rotation_tier(tier: int) -> bool:
	return tier == 0 or tier == 1


func rotation_candidate_index(room) -> int:
	if not rotation_unlocked() or room == null or not buildings.has(room):
		return -1
	if str(room.kind) != "xiulian" or not room.rotation_enabled or not _valid_rotation_tier(int(room.rotation_tier)):
		return -1
	if int(room.occupant) != -1:
		return -1
	for d in disciples:
		if d.realm_tier != int(room.rotation_tier):
			continue
		if d.phase == "idle" and d.assigned_room == null and d.stationed_at == null and Defs.CULTIVATION_RULES.has(d.realm_tier):
			return d.index
	return -1


func _fill_room_rotation(room) -> bool:
	var candidate: int = rotation_candidate_index(room)
	if candidate < 0 or not assign_disciple(candidate, room):
		return false
	events.append({"type": "rotation_assigned", "disciple": candidate, "origin": room.origin, "realm_tier": int(room.rotation_tier)})
	return true


## 启用或更换目标只影响今后补位，不逐出在室者；关闭（含手动召回）保留目标境界。
func set_room_rotation(room, enabled: bool, tier: int = -1) -> bool:
	if typeof(room) != TYPE_OBJECT or room == null or not (room is Building) or not buildings.has(room) or str(room.kind) != "xiulian":
		return false
	if not rotation_unlocked():
		return false
	if tier >= 0 and not _valid_rotation_tier(tier):
		return false
	var chosen: int = tier if tier >= 0 else int(room.rotation_tier)
	if enabled and not _valid_rotation_tier(chosen):
		return false
	room.rotation_enabled = enabled
	if tier >= 0:
		room.rotation_tier = tier
	if enabled and int(room.occupant) == -1:
		_fill_room_rotation(room)
	return true


func can_station_disciple(disciple_index: int, facility) -> bool:
	if not wuxing_unlocked() or facility == null or not buildings.has(facility):
		return false
	if not bool(Defs.BUILDING_KINDS.get(str(facility.kind), {}).get("stationable", false)):
		return false
	if disciple_index < 0 or disciple_index >= disciples.size() or int(facility.occupant) != -1:
		return false
	var d: Disciple = disciples[disciple_index]
	return d.assigned_room == null and d.stationed_at == null and d.phase == "idle"


func station_disciple(disciple_index: int, facility) -> bool:
	if not can_station_disciple(disciple_index, facility):
		return false
	var d: Disciple = disciples[disciple_index]
	d.stationed_at = facility
	d.phase = "stationed"
	facility.occupant = d.index
	_inc_stat("station_assigned")
	events.append({"type": "disciple_stationed", "disciple": d.index, "origin": facility.origin})
	_sync_guides()
	return true


func unstation_disciple(disciple_index: int) -> bool:
	if disciple_index < 0 or disciple_index >= disciples.size():
		return false
	var d: Disciple = disciples[disciple_index]
	if d.stationed_at == null or d.phase != "stationed":
		return false
	var facility: Building = d.stationed_at
	facility.occupant = -1
	d.stationed_at = null
	d.phase = "idle"
	events.append({"type": "disciple_unstationed", "disciple": d.index, "origin": facility.origin})
	return true


func _danlu_pending_materials(building: Building) -> Dictionary:
	var pending: Dictionary = {}
	for item in building.input_buf.keys():
		var amount: int = int(building.input_buf[item])
		if amount > 0:
			pending[str(item)] = amount
	return pending


## 只返回丹炉当前空闲待料；在炼一炉已扣的原料随炉保留，不返还。
func can_set_danlu_recipe(building, recipe_id: String) -> bool:
	if building == null or not buildings.has(building) or str(building.kind) != "danlu":
		return false
	if not Defs.RECIPES.has(recipe_id) or not _recipes_for_kind("danlu").has(recipe_id):
		return false
	if not _recipe_available(building, recipe_id):
		return false
	if building.crafting:
		return false
	return storage_ring.can_add_many(_danlu_pending_materials(building))


## 供界面说明手选方暂不能切换的原因；空串表示当前可切换。
func danlu_recipe_block_reason(building, recipe_id: String) -> String:
	if building == null or not buildings.has(building) or str(building.kind) != "danlu":
		return "invalid"
	if not Defs.RECIPES.has(recipe_id) or not _recipes_for_kind("danlu").has(recipe_id) or not _recipe_available(building, recipe_id):
		return "unavailable"
	if building.recipe_id == recipe_id:
		return ""
	if building.crafting:
		return "crafting"
	if not can_set_danlu_recipe(building, recipe_id):
		return "ring_full"
	return ""


func set_danlu_recipe(building, recipe_id: String) -> bool:
	if building == null or not buildings.has(building) or str(building.kind) != "danlu":
		return false
	if not Defs.RECIPES.has(recipe_id) or not _recipes_for_kind("danlu").has(recipe_id) or not _recipe_available(building, recipe_id):
		return false
	if building.recipe_id == recipe_id:
		return true
	if not can_set_danlu_recipe(building, recipe_id):
		return false
	var returned: Dictionary = _danlu_pending_materials(building)
	if not storage_ring.add_many(returned):
		return false
	for item in returned.keys():
		building.input_buf[item] = 0
	building.recipe_id = recipe_id
	events.append({"type": "danlu_recipe_changed", "origin": building.origin, "recipe": recipe_id, "returned": returned})
	return true


## 从储物戒向选中丹炉或天工阁送回一份已选方的原料；拒绝时不扣戒指也不改槽位。
func ring_return_block_reason(building, item_id: String) -> String:
	if building == null or not buildings.has(building) or not Defs.RING_RETURN_KINDS.has(str(building.kind)):
		return "invalid_target"
	if not Defs.ITEMS.has(item_id):
		return "unknown_item"
	if storage_ring.count(item_id) <= 0:
		return "empty"
	if str(building.kind) == "danlu" and str(building.recipe_id) == "":
		return "recipe_unselected"
	var accepted: Dictionary = _accepted_for(building)
	if not accepted.has(item_id):
		return "not_accepted"
	if int(building.input_buf.get(item_id, 0)) >= Defs.INPUT_BUFFER_CAP:
		return "input_full"
	return ""


func return_ring_item(building, item_id: String) -> bool:
	if ring_return_block_reason(building, item_id) != "":
		return false
	if not storage_ring.take_one(item_id):
		return false
	var held: int = int(building.input_buf.get(item_id, 0)) + 1
	building.input_buf[item_id] = held
	events.append({"type": "ring_item_returned", "origin": building.origin, "kind": str(building.kind), "item": item_id, "held": held})
	return true


func available_recipes(b: Building) -> Array[String]:
	if b == null or not buildings.has(b):
		return []
	var out: Array[String] = []
	for rid in _recipes_for_kind(str(b.kind)):
		if _recipe_available(b, rid):
			out.append(rid)
	return out


func _recipe_available(b: Building, rid: String) -> bool:
	if rid in ["zhuji_dan", "peiyuan_dan", "ningjin_dan"]:
		return sect_first_breakthrough_done and b.kind == "danlu"
	if rid == "lingshi":
		return b.kind == "julingshi" and sect_first_breakthrough_done
	if rid == "zaoxia":
		return b.kind == Defs.TIANGONG_KIND and wuxing_unlocked()
	return Defs.RECIPES.has(rid)


func _accepted_for(b: Building) -> Dictionary:
	var accepted: Dictionary = {}
	var def: Dictionary = Defs.BUILDING_KINDS[b.kind]
	if str(def.get("category", "")) != "machine":
		return accepted
	# 丹炉只收当前已选手选方的原料；其他机器仍按其可用配方取料。
	var rid: String = str(b.recipe_id)
	if rid == "" or not _recipes_for_kind(b.kind).has(rid) or not _recipe_available(b, rid):
		return accepted
	var rec: Dictionary = Defs.RECIPES[rid]
	for item in rec["inputs"].keys():
		accepted[str(item)] = true
	return accepted


func _adjacent_belt_tiles(b: Building) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary = {}
	var dirs: Array[Vector2i] = [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]
	for cell in footprint_cells(b.kind, b.origin):
		for dir in dirs:
			var n: Vector2i = cell + dir
			if occupied.has(n) or seen.has(n):
				continue
			seen[n] = true
			if belts.has(n):
				out.append(n)
	return out


func outflow_belt_count(b: Building) -> int:
	var count: int = 0
	for tile in _adjacent_belt_tiles(b):
		if _is_outbound_from(tile, b):
			count += 1
	return count


func _pull_items(b: Building) -> void:
	var accepted: Dictionary = _accepted_for(b)
	if accepted.is_empty():
		return
	for tile in _adjacent_belt_tiles(b):
		if not _is_inbound_for(tile, b):
			continue
		var belt: BeltCell = belts[tile]
		if belt.item == "" or not accepted.has(belt.item):
			continue
		if int(b.input_buf.get(belt.item, 0)) >= Defs.INPUT_BUFFER_CAP:
			continue
		b.input_buf[belt.item] = int(b.input_buf.get(belt.item, 0)) + 1
		belt.item = ""
		belt.steps = 0
		belt.bonus_units = 0


func _can_start(b: Building, rid: String) -> bool:
	if not _recipe_available(b, rid):
		return false
	var rec: Dictionary = Defs.RECIPES[rid]
	for item in rec["inputs"].keys():
		if int(b.input_buf.get(item, 0)) < int(rec["inputs"][item]):
			return false
	for item in rec["outputs"].keys():
		if int(b.output_buf.get(item, 0)) + int(rec["outputs"][item]) > Defs.OUTPUT_BUFFER_CAP:
			return false
	return true


func _consume_inputs(b: Building, rid: String) -> void:
	var rec: Dictionary = Defs.RECIPES[rid]
	for item in rec["inputs"].keys():
		b.input_buf[item] = int(b.input_buf.get(item, 0)) - int(rec["inputs"][item])


func _advance_work(b: Building, bonus_percent: int, period: int) -> bool:
	b.progress_ticks += 1
	if bonus_percent > 0:
		b.bonus_units += bonus_percent
		if b.bonus_units >= 100:
			b.progress_ticks += int(b.bonus_units / 100)
			b.bonus_units %= 100
	return b.progress_ticks >= period


func _step_machine(b: Building) -> void:
	_pull_items(b)
	if not b.crafting:
		var rid: String = b.recipe_id
		if _can_start(b, rid):
			_consume_inputs(b, rid)
			b.crafting = true
			b.progress_ticks = 0
			b.bonus_units = 0
			b.active_recipe_id = rid
	if b.crafting:
		var active: String = b.active_recipe_id if b.active_recipe_id != "" else b.recipe_id
		var rec: Dictionary = Defs.RECIPES[active]
		var period: int = Defs.recipe_period_ticks(rec)
		if _advance_work(b, building_bonus_percent(b), period):
			var ring_ready: bool = true
			for item in rec["outputs"].keys():
				if str(item) == Defs.CASKET_OUTPUT and not storage_ring.can_add(str(item), int(rec["outputs"][item])):
					ring_ready = false
			if ring_ready:
				for item in rec["outputs"].keys():
					var amount: int = int(rec["outputs"][item])
					if str(item) == Defs.CASKET_OUTPUT:
						if not storage_ring.add(str(item), amount):
							continue
						b.total_produced[item] = int(b.total_produced.get(item, 0)) + amount
						_inc_stat("caskets_crafted", amount)
						events.append({"type": "casket_crafted", "amount": amount, "origin": b.origin})
						continue
					b.total_produced[item] = int(b.total_produced.get(item, 0)) + amount
					b.output_buf[item] = int(b.output_buf.get(item, 0)) + amount
					_inc_stat(item, amount)
					if str(item) in ["zhuji_dan", "peiyuan_dan", "ningjin_dan"]:
						_inc_stat(str(item) + "_crafted", amount)
					_emit_produced(b, str(item), amount)
				b.crafting = false
				b.progress_ticks = 0
				b.bonus_units = 0
				b.active_recipe_id = ""
			else:
				b.progress_ticks = period
				b.bonus_units = 0
	_push_outputs(b)


func _emit_produced(b: Building, item: String, amount: int) -> void:
	events.append({"type": "produced", "item": item, "amount": amount, "building": b, "origin": b.origin})


func _is_inbound_for(tile: Vector2i, b: Building) -> bool:
	if not belts.has(tile):
		return false
	var belt: BeltCell = belts[tile]
	var nxt: Vector2i = tile + belt.dir
	for cell in footprint_cells(b.kind, b.origin):
		if cell == nxt:
			return true
	return false


## 机器只能从灵渠入口边的正对面出货：入口边必须紧贴机器占地。
func _is_outbound_from(tile: Vector2i, b: Building) -> bool:
	if not belts.has(tile):
		return false
	var belt: BeltCell = belts[tile]
	var entry_neighbor: Vector2i = tile + Defs.belt_entry_dir(belt.dir, belt.shape)
	for cell in footprint_cells(b.kind, b.origin):
		if cell == entry_neighbor:
			return true
	return false


func _push_outputs(b: Building) -> void:
	var adjacent: Array[Vector2i] = _adjacent_belt_tiles(b)
	if adjacent.is_empty():
		return
	for item in b.output_buf.keys():
		if int(b.output_buf[item]) <= 0 or str(item) == Defs.CASKET_OUTPUT:
			continue
		for offset in adjacent.size():
			var slot: int = (b.out_cursor + offset) % adjacent.size()
			var tile: Vector2i = adjacent[slot]
			var belt: BeltCell = belts[tile]
			if belt.item != "" or not _is_outbound_from(tile, b):
				continue
			belt.item = str(item)
			belt.steps = 0
			belt.bonus_units = 0
			b.output_buf[item] = int(b.output_buf[item]) - 1
			b.out_cursor = (slot + 1) % adjacent.size()
			if str(item) == "qi":
				_inc_stat("qi_belt_flow")
			return


func _step_source(b: Building) -> void:
	if not is_building_revealed(b):
		return
	if b.kind == "lingyan_b" and not sect_first_breakthrough_done:
		return
	var out_item: String = str(Defs.BUILDING_KINDS[b.kind]["output"])
	var period: int = Defs.source_ticks(float(Defs.BUILDING_KINDS[b.kind]["period_days"]), vein_awake)
	var nxt: int = b.progress_ticks + 1
	if nxt >= period:
		if int(b.output_buf.get(out_item, 0)) < Defs.OUTPUT_BUFFER_CAP:
			b.progress_ticks = 0
			b.output_buf[out_item] = int(b.output_buf.get(out_item, 0)) + 1
			b.total_produced[out_item] = int(b.total_produced.get(out_item, 0)) + 1
			_inc_stat(out_item)
			_emit_produced(b, out_item, 1)
		else:
			b.progress_ticks = period
	else:
		b.progress_ticks = nxt
	_push_outputs(b)


func _step_wild(b: Building) -> void:
	if not is_building_revealed(b):
		return
	var def: Dictionary = Defs.BUILDING_KINDS[b.kind]
	var out_item: String = str(def["output"])
	var period: int = Defs.days_to_ticks(float(def["period_days"]))
	if b.progress_ticks + 1 >= period:
		if int(b.output_buf.get(out_item, 0)) < Defs.OUTPUT_BUFFER_CAP:
			b.progress_ticks = 0
			b.output_buf[out_item] = int(b.output_buf.get(out_item, 0)) + 1
			b.total_produced[out_item] = int(b.total_produced.get(out_item, 0)) + 1
			_inc_stat(out_item)
			_emit_produced(b, out_item, 1)
		else:
			b.progress_ticks = period
	else:
		b.progress_ticks += 1
	_push_outputs(b)


func _step_garden(b: Building) -> void:
	var def: Dictionary = Defs.BUILDING_KINDS[b.kind]
	var out_item: String = str(def["output"])
	var period: int = Defs.days_to_ticks(float(def["period_days"]))
	if b.progress_ticks >= period:
		if int(b.output_buf.get(out_item, 0)) >= Defs.OUTPUT_BUFFER_CAP:
			_push_outputs(b)
			return
	elif not _advance_work(b, building_bonus_percent(b), period):
		_push_outputs(b)
		return
	if int(b.output_buf.get(out_item, 0)) < Defs.OUTPUT_BUFFER_CAP:
		b.progress_ticks = 0
		b.bonus_units = 0
		b.output_buf[out_item] = int(b.output_buf.get(out_item, 0)) + 1
		b.total_produced[out_item] = int(b.total_produced.get(out_item, 0)) + 1
		_inc_stat(out_item)
		_emit_produced(b, out_item, 1)
	_push_outputs(b)


func _step_vein(b: Building) -> void:
	if not is_building_revealed(b):
		return
	if vein_awake:
		var def: Dictionary = Defs.BUILDING_KINDS[b.kind]
		var out_item: String = str(def["output"])
		var period: int = Defs.days_to_ticks(float(def["period_days"]))
		if b.progress_ticks < period:
			b.progress_ticks += 1
		if b.progress_ticks >= period and int(b.output_buf.get(out_item, 0)) < Defs.OUTPUT_BUFFER_CAP:
			b.progress_ticks = 0
			b.output_buf[out_item] = int(b.output_buf.get(out_item, 0)) + 1
			b.total_produced[out_item] = int(b.total_produced.get(out_item, 0)) + 1
			_inc_stat(out_item)
			_emit_produced(b, out_item, 1)
		_push_outputs(b)
		return
	for tile in _adjacent_belt_tiles(b):
		if not _is_inbound_for(tile, b):
			continue
		var belt: BeltCell = belts[tile]
		if belt.item != "lingshi":
			continue
		belt.item = ""
		belt.steps = 0
		belt.bonus_units = 0
		vein_progress += 1
		_inc_stat("lingshi_offered")
		events.append({"type": "vein_absorbed", "amount": 1, "progress": vein_progress, "origin": b.origin})
		if vein_progress >= Defs.VEIN_GOAL:
			vein_progress = Defs.VEIN_GOAL
			vein_awake = true
			vein_wake_ticks = 0
			events.append({"type": "vein_awake", "origin": b.origin})
		return


func _step_cultivation(b: Building) -> void:
	if b.occupant < 0 or b.occupant >= disciples.size():
		b.crafting = false
		return
	var d: Disciple = disciples[b.occupant]
	if d.assigned_room != b:
		return
	var rule: Dictionary = Defs.cultivation_rule(d.realm_tier)
	if rule.is_empty():
		d.phase = "idle"
		d.waiting_for_pill = false
		b.crafting = false
		return
	var daily: String = str(rule["daily_item"])
	var special: String = str(rule["breakthrough_item"])
	var cap: int = int(rule["cap"])
	for tile in _adjacent_belt_tiles(b):
		if not _is_inbound_for(tile, b):
			continue
		var belt: BeltCell = belts[tile]
		if belt.item == daily and int(b.input_buf.get(daily, 0)) < Defs.INPUT_BUFFER_CAP:
			b.input_buf[daily] = int(b.input_buf.get(daily, 0)) + 1
			belt.item = ""
			belt.steps = 0
			belt.bonus_units = 0
	var remaining: int = cap - d.cultivation
	var needed: int = int(ceil(float(remaining) / float(int(rule["daily_gain"]))))
	var wanted_buffer: int = mini(Defs.PILL_BUFFER_CAP, needed)
	if d.cultivation < cap and d.buffer_level < wanted_buffer and int(b.input_buf.get(daily, 0)) > 0:
		b.input_buf[daily] = int(b.input_buf.get(daily, 0)) - 1
		d.buffer_level += 1
	if d.realm_tier > 0 or sect_first_breakthrough_done:
		if int(b.input_buf.get(special, 0)) < Defs.PILL_CAP and int(b.input_buf.get(special, 0)) < Defs.INPUT_BUFFER_CAP:
			# 破境丹只从相邻灵渠进入专用的一格缓冲，不混入日常丹药队列。
			_pull_special(b, special)
	if d.phase == "breaking":
		_step_breaking(d)
		b.crafting = d.phase == "breaking"
		return
	if d.phase == "serving":
		if d.buffer_level <= 0 or d.cultivation >= cap:
			d.phase = "idle"
		else:
			d.progress_ticks += 1
			if d.progress_ticks >= Defs.days_to_ticks(float(rule["serve_period_days"])):
				d.progress_ticks = 0
				d.buffer_level -= 1
				d.cultivation = mini(cap, d.cultivation + int(rule["daily_gain"]))
				_inc_stat(daily + "_consumed")
				if d.cultivation > int(stats["cultivation_peak"]):
					stats["cultivation_peak"] = d.cultivation
				if d.cultivation >= cap or d.buffer_level <= 0:
					d.phase = "idle"
	if d.phase == "idle":
		if d.cultivation >= cap:
			_try_breakthrough(b, d)
		elif d.buffer_level > 0:
			d.phase = "serving"
	if d.phase == "breaking":
		_try_breakthrough(b, d)
	b.crafting = d.phase == "serving" or d.phase == "breaking"


func _pull_special(b: Building, item: String) -> void:
	for tile in _adjacent_belt_tiles(b):
		if not _is_inbound_for(tile, b):
			continue
		var belt: BeltCell = belts[tile]
		if belt.item != item:
			continue
		var have: int = int(b.input_buf.get(item, 0))
		if have >= Defs.PILL_CAP:
			return
		b.input_buf[item] = have + 1
		belt.item = ""
		belt.steps = 0
		belt.bonus_units = 0
		return


func _try_breakthrough(b: Building, d: Disciple) -> void:
	var rule: Dictionary = Defs.cultivation_rule(d.realm_tier)
	if rule.is_empty() or d.phase == "breaking" or d.cultivation < int(rule["cap"]):
		return
	if not has_breakthrough_slot(d.index):
		d.waiting_for_pill = false
		return
	if d.realm_tier == 0 and not sect_first_breakthrough_done:
		if zhuji_stock <= 0:
			d.waiting_for_pill = true
			return
		zhuji_stock -= 1
		_inc_stat("zhuji_dan_consumed")
	else:
		var item: String = str(rule["breakthrough_item"])
		if int(b.input_buf.get(item, 0)) < 1:
			d.waiting_for_pill = true
			return
		b.input_buf[item] = int(b.input_buf.get(item, 0)) - 1
		_inc_stat(item + "_consumed")
	d.waiting_for_pill = false
	d.phase = "breaking"
	d.breakthrough_ticks = 0
	d.breakthrough_stage = "charge"
	sect_first_reserved = true
	events.append({"type": "breakthrough_started", "disciple": d})


func _step_breaking(d: Disciple) -> void:
	d.breakthrough_ticks += 1
	if d.breakthrough_ticks > Defs.days_to_ticks(Defs.BREAKTHROUGH_CHARGE_DAYS):
		d.breakthrough_stage = "burst"
	if d.breakthrough_ticks >= Defs.days_to_ticks(Defs.BREAKTHROUGH_CHARGE_DAYS) + Defs.days_to_ticks(Defs.BREAKTHROUGH_BURST_DAYS):
		_settle_breakthrough(d)


func skip_breakthrough(disciple_index: int) -> bool:
	if disciple_index < 0 or disciple_index >= disciples.size():
		return false
	var d: Disciple = disciples[disciple_index]
	if d.phase != "breaking":
		return false
	_settle_breakthrough(d)
	return true


func _settle_breakthrough(d: Disciple) -> void:
	var first: bool = not sect_first_breakthrough_done
	var old_rank: int = realm_fog_rank()
	var became_second: bool = false
	var room: Building = d.assigned_room
	d.realm_tier += 1
	d.realm = str(Defs.REALM_NAMES[d.realm_tier])
	d.cultivation = 0
	d.buffer_level = 0
	d.phase = "idle"
	d.progress_ticks = 0
	d.breakthrough_ticks = 0
	d.breakthrough_stage = ""
	d.waiting_for_pill = false
	if room != null:
		room.occupant = -1
		room.crafting = false
		d.assigned_room = null
	if d.realm_tier == 1:
		if first:
			sect_first_breakthrough_done = true
			_grant_caskets(Defs.HONOR_CASKETS)
			_queue_card({
				"id": "honor:first:%d" % elapsed_ticks, "type": CARD_FIRST, "disciple": d.index,
				"honor_id": Defs.HONOR_ID, "caskets": Defs.HONOR_CASKETS,
			})
		else:
			became_second = not wendao_unlocked()
			_inc_stat("second_breakthroughs")
			if became_second:
				_queue_card({
					"id": "honor:second:%d" % elapsed_ticks, "type": CARD_SECOND, "disciple": d.index,
					"honor_id": Defs.HONOR_ID, "unlock": Defs.WENDAO_KIND,
				})
				events.append({"type": "wendao_unlocked", "origin": d.index})
	elif d.realm_tier == 2:
		_inc_stat("jindan_breakthroughs")
		events.append({"type": "jindan_reached", "disciple": d})
	var new_rank: int = realm_fog_rank()
	var fog_change: Dictionary = _expand_realm_fog_to_rank(new_rank)
	if not fog_change.is_empty():
		events.append({
			"type": "realm_fog_cleared", "disciple": d, "from_rank": old_rank, "to_rank": new_rank,
			"from_rect": fog_change["from_rect"], "to_rect": fog_change["to_rect"],
		})
	events.append({"type": "breakthrough_settled", "disciple": d, "first": first, "realm_tier": d.realm_tier, "became_second": became_second})
	if room != null and room.rotation_enabled:
		_fill_room_rotation(room)
	_sync_guides()


## 兼容旧测试夹具：境界标志已置位时，把开放区补到该境界并返回已显形的两圃。
func _unlock_m3_fields() -> Array[Dictionary]:
	_expand_realm_fog_to_rank(realm_fog_rank())
	var revealed: Array[Dictionary] = []
	for kind in RARE_FIELDS:
		var b = _fixed_building(kind)
		if b != null:
			revealed.append({"kind": kind, "origin": b.origin})
	return revealed


func _queue_card(card: Dictionary) -> void:
	pending_cards.append(card)
	events.append({"type": "honor_unlocked", "card": card})


func acknowledge_card(card_id: String) -> bool:
	for i in pending_cards.size():
		if str(pending_cards[i].get("id", "")) == card_id:
			pending_cards.remove_at(i)
			return true
	return false


func _belt_order() -> Array[Vector2i]:
	var visited: Dictionary = {}
	var order: Array[Vector2i] = []
	for start in belts.keys():
		_visit_belt(start, visited, order)
	return order


func _visit_belt(tile: Vector2i, visited: Dictionary, order: Array[Vector2i]) -> void:
	if visited.has(tile) or not belts.has(tile):
		return
	visited[tile] = true
	var belt: BeltCell = belts[tile]
	var nxt: Vector2i = tile + belt.dir
	if belts.has(nxt):
		_visit_belt(nxt, visited, order)
	order.append(tile)


func _step_belts() -> void:
	for tile in _belt_order():
		var belt: BeltCell = belts[tile]
		if belt.item == "":
			continue
		var nxt: Vector2i = tile + belt.dir
		if not belts.has(nxt):
			continue
		var target: BeltCell = belts[nxt]
		if target.item != "" or target.dir == -belt.dir:
			continue
		belt.steps += 1
		var water_bonus: int = belt_bonus_percent()
		if water_bonus > 0:
			belt.bonus_units += water_bonus
			if belt.bonus_units >= 100:
				belt.steps += int(belt.bonus_units / 100)
				belt.bonus_units %= 100
		if belt.steps >= Defs.STEPS_PER_TILE:
			var item: String = belt.item
			belt.item = ""
			belt.steps = 0
			belt.bonus_units = 0
			target.item = item
			target.steps = 0
			target.bonus_units = 0
			if item == "qi":
				_inc_stat("qi_belt_flow")


func _inc_stat(key: String, amount: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + amount


func _goal_complete(id: String) -> bool:
	match id:
		"lingqi":
			return int(stats.get("qi_belt_flow", 0)) >= 1
		"lingye":
			return int(stats.get("lingye", 0)) >= 1
		"lingcao":
			return int(stats.get("qingya_cao", 0)) + int(stats.get("chiyang_hua", 0)) >= 1
		"juqi_dan":
			return int(stats.get("juqi_dan", 0)) >= 1
		"room":
			return int(stats.get("room_assigned", 0)) >= 1
		"cultivation":
			return int(stats.get("cultivation_peak", 0)) >= Defs.CULTIVATION_CAP
		"quanyan":
			return vein_awake
		"zhuji_dan":
			return int(stats.get("zhuji_dan_crafted", 0)) >= 1
		"second":
			return int(stats.get("second_breakthroughs", 0)) >= 1
		"peiyuan_dan":
			return int(stats.get("peiyuan_dan_crafted", 0)) >= 1
		"peiyuan_cultivation":
			return int(stats.get("peiyuan_dan_consumed", 0)) >= 12
		"ningjin_dan":
			return int(stats.get("ningjin_dan_crafted", 0)) >= 1
		"jindan":
			return int(stats.get("jindan_breakthroughs", 0)) >= 1
		"wendao_built":
			return int(stats.get("wendao_built", 0)) >= 1
		"wendao_recruited":
			return int(stats.get("wendao_recruited", 0)) >= 1
		"lingpu_built":
			return int(stats.get("gardens_built", 0)) >= 1
		"casket_crafted":
			return int(stats.get("caskets_crafted", 0)) >= 1
		"disciple_stationed":
			return int(stats.get("station_assigned", 0)) >= 1
		"sect":
			for g in Defs.GUIDE:
				if str(g["id"]) != "sect" and not _goal_complete(str(g["id"])):
					return false
			return true
	return false


func current_guide() -> Dictionary:
	for g in Defs.all_guides():
		if not _goal_complete(str(g["id"])):
			return g
	return {}


func guide_progress(id: String) -> int:
	var target: int = 1
	for g in Defs.all_guides():
		if str(g["id"]) == id:
			target = int(g["target"])
			break
	if _goal_complete(id):
		return target
	match id:
		"lingqi":
			return mini(target, int(stats.get("qi_belt_flow", 0)))
		"lingye":
			return mini(target, int(stats.get("lingye", 0)))
		"lingcao":
			return mini(target, int(stats.get("qingya_cao", 0)) + int(stats.get("chiyang_hua", 0)))
		"juqi_dan":
			return mini(target, int(stats.get("juqi_dan", 0)))
		"room":
			return mini(target, int(stats.get("room_assigned", 0)))
		"cultivation":
			var peak: int = int(stats.get("cultivation_peak", 0))
			for d in disciples:
				if d.assigned_room != null and d.phase != "breaking":
					peak = maxi(peak, d.cultivation)
			return mini(target, peak)
		"quanyan":
			return mini(Defs.VEIN_GOAL, vein_progress)
		"zhuji_dan":
			return mini(target, int(stats.get("zhuji_dan_crafted", 0)))
		"second":
			return mini(target, int(stats.get("second_breakthroughs", 0)))
		"peiyuan_dan":
			return mini(target, int(stats.get("peiyuan_dan_crafted", 0)))
		"peiyuan_cultivation":
			return mini(target, int(stats.get("peiyuan_dan_consumed", 0)))
		"ningjin_dan":
			return mini(target, int(stats.get("ningjin_dan_crafted", 0)))
		"jindan":
			return mini(target, int(stats.get("jindan_breakthroughs", 0)))
		"wendao_built":
			return mini(target, int(stats.get("wendao_built", 0)))
		"wendao_recruited":
			return mini(target, int(stats.get("wendao_recruited", 0)))
		"lingpu_built":
			return mini(target, int(stats.get("gardens_built", 0)))
		"casket_crafted":
			return mini(target, int(stats.get("caskets_crafted", 0)))
		"disciple_stationed":
			return mini(target, int(stats.get("station_assigned", 0)))
		"sect":
			var done: int = 0
			for g in Defs.GUIDE:
				if str(g["id"]) != "sect" and _goal_complete(str(g["id"])):
					done += 1
			return done
	return 0


func _sync_guides() -> void:
	var guides: Array = Defs.all_guides()
	for i in guides.size():
		var id: String = str(guides[i]["id"])
		if guide_done.has(id):
			continue
		if _goal_complete(id):
			guide_done.append(id)
			events.append({"type": "guide_unlocked", "id": id, "guide_index": i})


func step_tick() -> void:
	_flush_pending_caskets(true)
	_flush_pending_wendao_refund(true)
	elapsed_ticks += 1
	for b in buildings:
		if not is_building_revealed(b):
			continue
		var category: String = str(Defs.BUILDING_KINDS[b.kind]["category"])
		match category:
			"source":
				_step_source(b)
			"wild":
				_step_wild(b)
			"garden":
				_step_garden(b)
			"vein":
				_step_vein(b)
			"cultivation":
				_step_cultivation(b)
			"machine":
				_step_machine(b)
			"wendao":
				_step_wendao(b)
	_step_belts()
	# 新入册、被召回或刚解除驻派的合格弟子，从下一次轮值检查起可补入空室。
	for b in buildings:
		if b.kind == "xiulian" and b.rotation_enabled and int(b.occupant) == -1:
			_fill_room_rotation(b)
	if vein_awake and vein_wake_ticks < Defs.days_to_ticks(Defs.VEIN_WAKE_DAYS):
		vein_wake_ticks += 1
	_sync_guides()


func drain_events() -> Array[Dictionary]:
	var out: Array[Dictionary] = events.duplicate()
	events.clear()
	return out


func _dir_to_array(dir: Vector2i) -> Array:
	return [dir.x, dir.y]


func _array_to_dir(raw) -> Vector2i:
	if typeof(raw) != TYPE_ARRAY or raw.size() != 2:
		return Vector2i.ZERO
	return Vector2i(int(raw[0]), int(raw[1]))


func _building_to_dict(b: Building) -> Dictionary:
	return {
		"kind": b.kind, "origin": [b.origin.x, b.origin.y], "recipe_id": b.recipe_id,
		"active_recipe_id": b.active_recipe_id, "crafting": b.crafting, "progress_ticks": b.progress_ticks,
		"bonus_units": b.bonus_units,
		"input_buf": b.input_buf.duplicate(true), "output_buf": b.output_buf.duplicate(true),
		"total_produced": b.total_produced.duplicate(true), "occupant": b.occupant, "out_cursor": b.out_cursor,
		"rotation_enabled": b.rotation_enabled, "rotation_tier": b.rotation_tier, "transplanted": b.transplanted,
	}


func to_save_dict() -> Dictionary:
	var belts_out: Array = []
	for tile in belts.keys():
		var belt: BeltCell = belts[tile]
		belts_out.append({"cell": [tile.x, tile.y], "dir": _dir_to_array(belt.dir), "shape": belt.shape, "item": belt.item, "steps": belt.steps, "bonus_units": belt.bonus_units})
	var buildings_out: Array = []
	for b in buildings:
		buildings_out.append(_building_to_dict(b))
	var disciples_out: Array = []
	for d in disciples:
		var room_origin = null
		if d.assigned_room != null:
			room_origin = [d.assigned_room.origin.x, d.assigned_room.origin.y]
		var station_origin = null
		if d.stationed_at != null:
			station_origin = [d.stationed_at.origin.x, d.stationed_at.origin.y]
		disciples_out.append({
			"index": d.index, "profile_id": d.profile_id, "spirit_root": d.spirit_root, "recruited": d.recruited,
			"realm_tier": d.realm_tier, "realm": d.realm, "cultivation": d.cultivation,
			"assigned_room_origin": room_origin, "stationed_at_origin": station_origin,
			"phase": d.phase, "buffer_level": d.buffer_level,
			"progress_ticks": d.progress_ticks, "breakthrough_ticks": d.breakthrough_ticks,
			"breakthrough_stage": d.breakthrough_stage, "waiting_for_pill": d.waiting_for_pill,
		})
	var uprooted_out: Array = []
	for kind in Defs.TRANSPLANT_FIELD_ITEMS.keys():
		if uprooted_wild_fields.has(str(kind)):
			uprooted_out.append(str(kind))
	return {
		"schema": SAVE_SCHEMA, "realm_fog_revealed": _rect_to_array(realm_fog_revealed), "uprooted_wild_fields": uprooted_out,
		"elapsed_ticks": elapsed_ticks, "stats": stats.duplicate(true),
		"sect_first_reserved": sect_first_reserved, "sect_first_breakthrough_done": sect_first_breakthrough_done,
		"vein_progress": vein_progress, "vein_awake": vein_awake, "vein_wake_ticks": vein_wake_ticks,
		"storage_ring": storage_ring.to_save(), "pending_caskets": pending_caskets, "pending_wendao_refund": pending_wendao_refund,
		"ring_overcap": storage_ring.used_slots() > Defs.STORAGE_RING_SLOTS, "zhuji_stock": zhuji_stock,
		"guide_done": guide_done.duplicate(), "pending_cards": pending_cards.duplicate(true),
		"wendao": {
			"cycle_started": wendao_cycle_started, "phase_ticks": wendao_phase_ticks,
			"candidate": wendao_candidate.duplicate(true), "stones": wendao_stones, "rng_state": wendao_rng_state,
		},
		"belts": belts_out, "buildings": buildings_out, "disciples": disciples_out,
	}


func restore_from_save_dict(data: Dictionary) -> bool:
	var schema: int = int(data.get("schema", -1))
	if not [BELT_SHAPES_SCHEMA, SPRING_SCHEMA, TRANSPLANT_SCHEMA, REALM_FOG_SCHEMA, SITE_FOG_SCHEMA, AUTO_RECRUIT_SCHEMA, CASKET_RING_SCHEMA, ROTATION_SCHEMA, MANUAL_RECIPE_SCHEMA, WUXING_FIELDS_SCHEMA, WUXING_LEGACY_SCHEMA, WENDAO_LEGACY_SCHEMA, LEGACY_SAVE_SCHEMA].has(schema):
		return false
	if schema >= WUXING_LEGACY_SCHEMA and (not data.has("wendao") or typeof(data["wendao"]) != TYPE_DICTIONARY):
		return false
	var required_keys: Array = ["elapsed_ticks", "stats", "sect_first_breakthrough_done", "vein_progress", "vein_awake", "belts", "buildings", "disciples"]
	if schema < CASKET_RING_SCHEMA:
		required_keys.append("creation_caskets")
	else:
		required_keys.append("pending_caskets")
	for key in required_keys:
		if not data.has(key):
			return false
	if typeof(data["stats"]) != TYPE_DICTIONARY or typeof(data["belts"]) != TYPE_ARRAY or typeof(data["buildings"]) != TYPE_ARRAY or typeof(data["disciples"]) != TYPE_ARRAY:
		return false
	var et: int = int(data["elapsed_ticks"])
	var legacy_caskets: int = 0
	var pending_caskets_saved: int = 0
	var pending_wendao_saved: int = 0
	var saved_fog_rect: Rect2i = Defs.REALM_FOG_RECTS[0]
	var saved_uprooted: Array[String] = []
	if schema >= TRANSPLANT_SCHEMA:
		var uprooted_raw = data.get("uprooted_wild_fields", null)
		if typeof(uprooted_raw) != TYPE_ARRAY:
			return false
		for raw_kind in uprooted_raw:
			if typeof(raw_kind) != TYPE_STRING or not is_transplant_field_kind(str(raw_kind)) or saved_uprooted.has(str(raw_kind)):
				_restore_failed()
				return false
			saved_uprooted.append(str(raw_kind))
	if schema >= REALM_FOG_SCHEMA:
		var fog_raw = data.get("realm_fog_revealed", null)
		if typeof(fog_raw) != TYPE_ARRAY or fog_raw.size() != 4:
			return false
		for value in fog_raw:
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)) or float(value) != float(int(value)):
				return false
		saved_fog_rect = Rect2i(int(fog_raw[0]), int(fog_raw[1]), int(fog_raw[2]), int(fog_raw[3]))
		if saved_fog_rect.size.x <= 0 or saved_fog_rect.size.y <= 0 or saved_fog_rect.position.x < 0 or saved_fog_rect.position.y < 0 or saved_fog_rect.end.x > Defs.MAP_SIZE.x or saved_fog_rect.end.y > Defs.MAP_SIZE.y:
			return false
	elif schema == SITE_FOG_SCHEMA:
		var sealed_raw = data.get("sealed_fields", null)
		if typeof(sealed_raw) != TYPE_ARRAY:
			return false
		var seen_sealed: Dictionary = {}
		for entry in sealed_raw:
			if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("kind", null)) != TYPE_STRING or typeof(entry.get("origin", null)) != TYPE_ARRAY:
				return false
			var fog_kind: String = str(entry["kind"])
			var fog_point = entry["origin"]
			if not RARE_FIELDS.has(fog_kind) or seen_sealed.has(fog_kind) or fog_point.size() != 2:
				return false
			for axis in fog_point:
				if typeof(axis) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(axis)) or float(axis) != float(int(axis)):
					return false
			seen_sealed[fog_kind] = true
	if schema >= AUTO_RECRUIT_SCHEMA:
		var refund_raw = data.get("pending_wendao_refund", null)
		if typeof(refund_raw) not in [TYPE_INT, TYPE_FLOAT] or float(refund_raw) != float(int(refund_raw)):
			return false
		pending_wendao_saved = int(refund_raw)
		if pending_wendao_saved < 0 or pending_wendao_saved > 1:
			return false
	if schema < CASKET_RING_SCHEMA:
		var legacy_raw = data["creation_caskets"]
		if typeof(legacy_raw) not in [TYPE_INT, TYPE_FLOAT] or float(legacy_raw) != float(int(legacy_raw)):
			return false
		legacy_caskets = int(legacy_raw)
		if legacy_caskets < 0:
			return false
	else:
		var pending_raw = data["pending_caskets"]
		if typeof(pending_raw) not in [TYPE_INT, TYPE_FLOAT] or float(pending_raw) != float(int(pending_raw)):
			return false
		pending_caskets_saved = int(pending_raw)
		if pending_caskets_saved < 0:
			return false
	var ring_overcap: bool = false
	if schema >= CASKET_RING_SCHEMA:
		if typeof(data.get("ring_overcap", null)) != TYPE_BOOL:
			_restore_failed()
			return false
		ring_overcap = bool(data["ring_overcap"])
	var vp_raw = data.get("vein_progress", null)
	if typeof(vp_raw) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(vp_raw)) or float(vp_raw) != float(int(vp_raw)):
		return false
	var vp: int = int(vp_raw)
	if et < 0 or vp < 0 or vp > Defs.VEIN_GOAL:
		return false
	if schema >= SPRING_SCHEMA:
		var wake_ticks_raw = data.get("vein_wake_ticks", null)
		if typeof(data.get("vein_awake", null)) != TYPE_BOOL or typeof(wake_ticks_raw) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(wake_ticks_raw)) or float(wake_ticks_raw) != float(int(wake_ticks_raw)):
			return false
		if int(wake_ticks_raw) < 0 or int(wake_ticks_raw) > Defs.days_to_ticks(Defs.VEIN_WAKE_DAYS):
			return false
	if schema >= MANUAL_RECIPE_SCHEMA and not storage_ring.restore(data.get("storage_ring", null), schema >= CASKET_RING_SCHEMA, ring_overcap):
		_restore_failed()
		return false
	_reset_runtime()
	for field_kind in saved_uprooted:
		uprooted_wild_fields[field_kind] = true
	if schema >= MANUAL_RECIPE_SCHEMA:
		storage_ring.restore(data["storage_ring"], schema >= CASKET_RING_SCHEMA, ring_overcap)
		if schema < CASKET_RING_SCHEMA:
			storage_ring.adopt_legacy_caskets(legacy_caskets)
	else:
		storage_ring.clear()
		storage_ring.adopt_legacy_caskets(legacy_caskets)
	pending_caskets = pending_caskets_saved
	for i in Defs.DISCIPLE_DEFS.size():
		var fresh := Disciple.new()
		fresh.index = i
		fresh.profile_id = str(Defs.DISCIPLE_DEFS[i]["id"])
		fresh.spirit_root = str(Defs.DISCIPLE_DEFS[i]["spirit_root"])
		disciples.append(fresh)
	elapsed_ticks = et
	for key in stats.keys():
		stats[key] = int(data["stats"].get(key, 0))
	if schema >= WUXING_FIELDS_SCHEMA:
		for key in ["gardens_built", "caskets_crafted", "station_assigned"]:
			if typeof(data["stats"].get(key, null)) not in [TYPE_INT, TYPE_FLOAT] or int(data["stats"][key]) < 0:
				_restore_failed()
				return false
		if not wuxing_unlocked() and (int(stats["gardens_built"]) > 0 or int(stats["caskets_crafted"]) > 0 or int(stats["station_assigned"]) > 0):
			_restore_failed()
			return false
	sect_first_breakthrough_done = bool(data["sect_first_breakthrough_done"])
	sect_first_reserved = bool(data.get("sect_first_reserved", true))
	vein_progress = vp
	vein_awake = bool(data["vein_awake"])
	vein_wake_ticks = clampi(int(data.get("vein_wake_ticks", 0)), 0, Defs.days_to_ticks(Defs.VEIN_WAKE_DAYS))
	zhuji_stock = clampi(int(data.get("zhuji_stock", 0)), 0, 1)
	for id in data.get("guide_done", []):
		var gid: String = str(id)
		if not guide_done.has(gid):
			guide_done.append(gid)
	for card in data.get("pending_cards", []):
		if typeof(card) == TYPE_DICTIONARY and card.has("id"):
			pending_cards.append(card.duplicate(true))
	# 问道台：候补、已送到的灵石、周期与随机数状态一体保存；旧档未兑现的定向保底转为灵石退款。
	if schema >= WUXING_LEGACY_SCHEMA:
		var wr: Dictionary = data["wendao"]
		var required_wendao: Array = ["cycle_started", "phase_ticks", "candidate", "stones", "rng_state"]
		if schema < AUTO_RECRUIT_SCHEMA:
			required_wendao.append("guaranteed_root")
		elif wr.has("guaranteed_root"):
			_restore_failed()
			return false
		for key in required_wendao:
			if not wr.has(key):
				_restore_failed()
				return false
		var started = wr["cycle_started"]
		var candidate_raw = wr["candidate"]
		if typeof(started) != TYPE_BOOL or typeof(candidate_raw) != TYPE_DICTIONARY:
			_restore_failed()
			return false
		if typeof(wr["phase_ticks"]) not in [TYPE_INT, TYPE_FLOAT] or typeof(wr["stones"]) not in [TYPE_INT, TYPE_FLOAT] or typeof(wr["rng_state"]) not in [TYPE_INT, TYPE_FLOAT]:
			_restore_failed()
			return false
		var phase: int = int(wr["phase_ticks"])
		var stones: int = int(wr["stones"])
		var rng_state: int = int(wr["rng_state"])
		if phase < 0 or phase >= Defs.wendao_period_ticks() or stones < 0 or stones > Defs.WENDAO_STONE_CAP or rng_state <= 0 or rng_state > 0xffffffff:
			_restore_failed()
			return false
		var legacy_refund: int = 0
		if schema < AUTO_RECRUIT_SCHEMA:
			var root_raw = wr["guaranteed_root"]
			if typeof(root_raw) != TYPE_STRING:
				_restore_failed()
				return false
			var pending_root: String = str(root_raw)
			if pending_root != "" and not Defs.WENDAO_ROOTS.has(pending_root):
				_restore_failed()
				return false
			if pending_root != "":
				legacy_refund = 1
		var candidate: Dictionary = {}
		if not candidate_raw.is_empty():
			var pid: String = str(candidate_raw.get("profile_id", ""))
			var cand_root: String = str(candidate_raw.get("spirit_root", ""))
			if Defs.recruit_identity(pid).is_empty() or not Defs.WENDAO_ROOTS.has(cand_root) or int(candidate_raw.get("realm_tier", -1)) != 0:
				_restore_failed()
				return false
			if typeof(candidate_raw.get("cultivation")) not in [TYPE_INT, TYPE_FLOAT]:
				_restore_failed()
				return false
			var cultivation: int = int(candidate_raw["cultivation"])
			if cultivation < Defs.WENDAO_CULTIVATION_MIN or cultivation > Defs.WENDAO_CULTIVATION_MAX:
				_restore_failed()
				return false
			candidate = {"profile_id": pid, "spirit_root": cand_root, "realm_tier": 0, "cultivation": cultivation}
		if not started and (not candidate.is_empty() or phase != 0 or stones != 0):
			_restore_failed()
			return false
		if (started or not candidate.is_empty() or phase != 0 or stones != 0) and not wendao_unlocked():
			_restore_failed()
			return false
		wendao_cycle_started = bool(started)
		wendao_phase_ticks = phase
		wendao_candidate = candidate
		wendao_stones = stones
		wendao_rng_state = rng_state
		pending_wendao_refund = pending_wendao_saved + legacy_refund
	# 灵渠
	for raw in data["belts"]:
		if typeof(raw) != TYPE_DICTIONARY or not raw.has("cell") or not raw.has("dir"):
			_restore_failed()
			return false
		var cell: Vector2i = _array_to_dir(raw["cell"])
		var dir: Vector2i = _array_to_dir(raw["dir"])
		var item: String = str(raw.get("item", ""))
		var steps: int = int(raw.get("steps", 0))
		if not in_bounds(cell) or is_terrain_blocked(cell) or not Defs.is_cardinal(dir) or steps < 0 or steps > Defs.STEPS_PER_TILE:
			_restore_failed()
			return false
		if item != "" and not Defs.ITEMS.has(item):
			_restore_failed()
			return false
		var bonus_units: int = 0
		if schema >= WUXING_FIELDS_SCHEMA:
			if typeof(raw.get("bonus_units", null)) not in [TYPE_INT, TYPE_FLOAT]:
				_restore_failed()
				return false
			bonus_units = int(raw["bonus_units"])
			if bonus_units < 0 or bonus_units >= 100 or (item == "" and bonus_units != 0):
				_restore_failed()
				return false
		if belts.has(cell):
			_restore_failed()
			return false
		var shape: String = "straight"
		if schema >= BELT_SHAPES_SCHEMA:
			if typeof(raw.get("shape", null)) != TYPE_STRING or not Defs.is_belt_shape(str(raw["shape"])):
				_restore_failed()
				return false
			shape = str(raw["shape"])
		var belt := BeltCell.new()
		belt.dir = dir
		belt.shape = shape
		belt.item = item
		belt.steps = steps
		belt.bonus_units = bonus_units
		belts[cell] = belt
	# 建筑
	if schema < WUXING_FIELDS_SCHEMA:
		var new_kinds: Array = [Defs.TIANGONG_KIND, Defs.QINGYA_PLOT_KIND, Defs.CHIYANG_PLOT_KIND]
		for legacy_b in data["buildings"]:
			if typeof(legacy_b) != TYPE_DICTIONARY:
				continue
			var legacy_kind: String = str(legacy_b.get("kind", ""))
			if schema < WUXING_LEGACY_SCHEMA and legacy_kind == Defs.WENDAO_KIND:
				_restore_failed()
				return false
			if new_kinds.has(legacy_kind):
				_restore_failed()
				return false
	for raw in data["buildings"]:
		if typeof(raw) != TYPE_DICTIONARY or not raw.has("kind") or not raw.has("origin"):
			_restore_failed()
			return false
		var kind: String = str(raw["kind"])
		if not Defs.BUILDING_KINDS.has(kind):
			_restore_failed()
			return false
		var origin: Vector2i = _array_to_dir(raw["origin"])
		if not _restore_building(kind, origin, raw, schema):
			_restore_failed()
			return false
	var legacy_added_fixed: Array[String] = []
	if schema < REALM_FOG_SCHEMA:
		legacy_added_fixed = _ensure_legacy_fixed_fields()
		if legacy_added_fixed.has("__failed__"):
			_restore_failed()
			return false
	for fixed_kind in ["lingyan_a", "lingyan_b", "quanyan", "xuanyin_field", "zixia_field"]:
		if not has_building_kind(fixed_kind):
			_restore_failed()
			return false
	# 初始田未被起出时必须仍是那块初始田；起出后最多有一块替代它的迁植田（也可暂未重种）。
	for field_kind in Defs.TRANSPLANT_FIELD_ITEMS.keys():
		if not uprooted_wild_fields.has(str(field_kind)):
			var found_initial: bool = false
			for b in buildings:
				if b.kind == str(field_kind) and not b.transplanted:
					found_initial = true
					break
			if not found_initial:
				_restore_failed()
				return false
	# 弟子：旧档固定两位；schema 4 起，名册可含从问道台入册的新弟子。
	var fixed_count: int = Defs.DISCIPLE_DEFS.size()
	var raw_disciples: Array = data["disciples"]
	if schema >= WUXING_LEGACY_SCHEMA:
		if raw_disciples.size() < fixed_count or raw_disciples.size() > fixed_count + Defs.RECRUIT_NAMES.size():
			_restore_failed()
			return false
	elif raw_disciples.size() != fixed_count:
		_restore_failed()
		return false
	if wendao_building() != null and not wendao_cycle_started:
		_restore_failed()
		return false
	var seen_profiles: Dictionary = {}
	for i in raw_disciples.size():
		var raw = raw_disciples[i]
		if typeof(raw) != TYPE_DICTIONARY or int(raw.get("index", -1)) != i:
			_restore_failed()
			return false
		if i >= disciples.size():
			disciples.append(Disciple.new())
		var d: Disciple = disciples[i]
		d.index = i
		if schema >= WUXING_LEGACY_SCHEMA:
			var raw_pid = raw.get("profile_id", null)
			var raw_root = raw.get("spirit_root", null)
			var raw_recruited = raw.get("recruited", null)
			if typeof(raw_pid) != TYPE_STRING or typeof(raw_root) != TYPE_STRING or typeof(raw_recruited) != TYPE_BOOL:
				_restore_failed()
				return false
			var pid: String = str(raw_pid)
			var root_id: String = str(raw_root)
			if seen_profiles.has(pid) or not Defs.WENDAO_ROOTS.has(root_id):
				_restore_failed()
				return false
			if i < fixed_count:
				if pid != str(Defs.DISCIPLE_DEFS[i]["id"]) or bool(raw_recruited) or root_id != str(Defs.DISCIPLE_DEFS[i]["spirit_root"]):
					_restore_failed()
					return false
			elif not bool(raw_recruited) or Defs.recruit_identity(pid).is_empty():
				_restore_failed()
				return false
			seen_profiles[pid] = true
			d.profile_id = pid
			d.spirit_root = root_id
			d.recruited = bool(raw_recruited)
		else:
			d.profile_id = str(Defs.DISCIPLE_DEFS[i]["id"])
			d.spirit_root = str(Defs.DISCIPLE_DEFS[i]["spirit_root"])
			d.recruited = false
			seen_profiles[d.profile_id] = true
		d.realm_tier = int(raw.get("realm_tier", 0))
		if d.realm_tier < 0 or d.realm_tier >= Defs.REALM_NAMES.size():
			_restore_failed()
			return false
		d.realm = str(Defs.REALM_NAMES[d.realm_tier])
		d.cultivation = clampi(int(raw.get("cultivation", 0)), 0, Defs.cultivation_cap(d.realm_tier))
		d.phase = str(raw.get("phase", "idle"))
		var allowed_phases: Array = ["idle", "serving", "breaking"]
		if schema >= WUXING_FIELDS_SCHEMA:
			allowed_phases.append("stationed")
		if not allowed_phases.has(d.phase) or (d.realm_tier >= 2 and not ["idle", "stationed"].has(d.phase)):
			_restore_failed()
			return false
		d.buffer_level = clampi(int(raw.get("buffer_level", 0)), 0, Defs.PILL_BUFFER_CAP)
		if schema == LEGACY_SAVE_SCHEMA and d.realm_tier > 0:
			d.buffer_level = 0
		d.progress_ticks = maxi(0, int(raw.get("progress_ticks", 0)))
		d.breakthrough_ticks = maxi(0, int(raw.get("breakthrough_ticks", 0)))
		d.breakthrough_stage = str(raw.get("breakthrough_stage", ""))
		d.waiting_for_pill = bool(raw.get("waiting_for_pill", false))
		var ro = raw.get("assigned_room_origin", null)
		if ro != null:
			var room_origin: Vector2i = _array_to_dir(ro)
			var room = occupied.get(room_origin, null)
			if room == null or str(room.kind) != "xiulian" or int(room.occupant) != i or not Defs.CULTIVATION_RULES.has(d.realm_tier) or d.phase == "stationed":
				_restore_failed()
				return false
			d.assigned_room = room
		elif d.phase == "serving" or d.phase == "breaking":
			_restore_failed()
			return false
		if schema >= WUXING_FIELDS_SCHEMA:
			if not raw.has("stationed_at_origin"):
				_restore_failed()
				return false
			var so = raw.get("stationed_at_origin", null)
			if so != null:
				if d.phase != "stationed" or d.assigned_room != null or typeof(so) != TYPE_ARRAY:
					_restore_failed()
					return false
				var station = occupied.get(_array_to_dir(so), null)
				if station == null or not Defs.STATION_KINDS.has(str(station.kind)) or int(station.occupant) != i:
					_restore_failed()
					return false
				d.stationed_at = station
			elif d.phase == "stationed":
				_restore_failed()
				return false
		if d.realm_tier >= 2:
			d.waiting_for_pill = false
	if not wendao_candidate.is_empty() and seen_profiles.has(str(wendao_candidate["profile_id"])):
		_restore_failed()
		return false
	for b in buildings:
		if b.occupant >= 0:
			if b.occupant >= disciples.size():
				_restore_failed()
				return false
			var worker: Disciple = disciples[b.occupant]
			if str(Defs.BUILDING_KINDS[b.kind]["category"]) == "cultivation":
				if worker.assigned_room != b or worker.stationed_at != null:
					_restore_failed()
					return false
			elif Defs.STATION_KINDS.has(str(b.kind)):
				if worker.stationed_at != b or worker.assigned_room != null or worker.phase != "stationed":
					_restore_failed()
					return false
			else:
				_restore_failed()
				return false
	if schema >= REALM_FOG_SCHEMA:
		realm_fog_revealed = saved_fog_rect
		var rank: int = realm_fog_rank()
		var required_rect: Rect2i = Defs.REALM_FOG_RECTS[clampi(rank, 0, Defs.REALM_FOG_RECTS.size() - 1)]
		if not _rect_contains(realm_fog_revealed, required_rect):
			_restore_failed()
			return false
		for tile in belts.keys():
			if is_realm_fogged(tile):
				_restore_failed()
				return false
		for b in buildings:
			if not is_realm_fogged(b.origin):
				continue
			var hidden_by_realm: bool = not sect_first_breakthrough_done and (str(b.kind) == "lingyan_b" or str(b.kind) == "quanyan" or RARE_FIELDS.has(str(b.kind)))
			if not hidden_by_realm:
				_restore_failed()
				return false
	else:
		realm_fog_revealed = _legacy_revealed_rect(realm_fog_rank(), legacy_added_fixed)
	# 读档时重新进入未完成的破境演出；不重播已完成目标。
	for d in disciples:
		if d.phase == "breaking":
			d.breakthrough_ticks = 0
			d.breakthrough_stage = "charge"
	_sync_guides()
	events.clear()
	_flush_pending_wendao_refund(true)
	return true


func _restore_building(kind: String, origin: Vector2i, raw: Dictionary, schema: int) -> bool:
	var def: Dictionary = Defs.BUILDING_KINDS[kind]
	var transplanted: bool = false
	if is_transplant_field_kind(kind) and schema >= TRANSPLANT_SCHEMA:
		if typeof(raw.get("transplanted", null)) != TYPE_BOOL:
			return false
		transplanted = bool(raw["transplanted"])
		if transplanted != uprooted_wild_fields.has(kind):
			return false
	if bool(def.get("fixed", false)):
		if has_building_kind(kind):
			return false
		if transplanted:
			# 迁植田可在任意合法已揭示的空地；后续通用校验负责边界、雾、地形和占格。
			if schema < TRANSPLANT_SCHEMA:
				return false
		else:
			var canonical := Vector2i(-1, -1)
			match kind:
				"lingyan_a": canonical = Defs.LINGYAN_A_ORIGIN
				"lingyan_b": canonical = Defs.LINGYAN_B_ORIGIN
				"quanyan": canonical = Defs.VEIN_ORIGIN
				"qingya_field": canonical = Defs.QINGYA_FIELD_ORIGIN
				"chiyang_field": canonical = Defs.CHIYANG_FIELD_ORIGIN
				"xuanyin_field": canonical = Defs.XUANYIN_FIELD_ORIGIN
				"zixia_field": canonical = Defs.ZIXIA_FIELD_ORIGIN
			var allowed: bool = origin == canonical
			if Defs.LEGACY_FIXED_ORIGINS.has(kind):
				allowed = allowed or origin == Defs.LEGACY_FIXED_ORIGINS[kind]
			if not allowed:
				return false
	elif not can_build(kind) and not (kind == "julingshi" and sect_first_breakthrough_done):
		return false
	if kind == "julingshi" and not sect_first_breakthrough_done:
		return false
	var b := _make_building(kind, origin)
	b.transplanted = transplanted
	if schema >= SPRING_SCHEMA and kind == "quanyan":
		# JSON 中的整数读回为浮点；只接受整值数字，不能用布尔、字符串或截断小数掩盖坏档。
		var spring_ticks = raw.get("progress_ticks", null)
		if typeof(spring_ticks) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(spring_ticks)) or float(spring_ticks) != float(int(spring_ticks)):
			return false
		for field in ["input_buf", "output_buf", "total_produced"]:
			if typeof(raw.get(field, null)) != TYPE_DICTIONARY:
				return false
		if not (raw["input_buf"] as Dictionary).is_empty():
			return false
		var output_raw: Dictionary = raw["output_buf"]
		var total_raw: Dictionary = raw["total_produced"]
		if output_raw.size() != 1 or total_raw.size() != 1 or not output_raw.has("lingye") or not total_raw.has("lingye"):
			return false
		for value in [output_raw["lingye"], total_raw["lingye"]]:
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)) or float(value) != float(int(value)):
				return false
		var spring_progress: int = int(spring_ticks)
		var spring_out: int = int(output_raw["lingye"])
		var spring_total: int = int(total_raw["lingye"])
		var spring_period: int = Defs.days_to_ticks(float(Defs.BUILDING_KINDS["quanyan"]["period_days"]))
		if spring_progress < 0 or spring_progress > spring_period or spring_out < 0 or spring_out > Defs.OUTPUT_BUFFER_CAP or spring_total < spring_out:
			return false
		if not vein_awake and (spring_progress != 0 or spring_out != 0 or spring_total != 0):
			return false
		var raw_bonus = raw.get("bonus_units", null)
		if typeof(raw_bonus) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(raw_bonus)) or float(raw_bonus) != 0.0:
			return false
		if typeof(raw.get("crafting", null)) != TYPE_BOOL or bool(raw["crafting"]):
			return false
		if typeof(raw.get("active_recipe_id", null)) != TYPE_STRING or str(raw["active_recipe_id"]) != "":
			return false
		if typeof(raw.get("recipe_id", null)) != TYPE_STRING or str(raw["recipe_id"]) != "":
			return false
	for cell in footprint_cells(kind, origin):
		if not in_bounds(cell) or is_terrain_blocked(cell) or occupied.has(cell) or belts.has(cell):
			return false
	if kind == "danlu" and schema >= MANUAL_RECIPE_SCHEMA:
		if typeof(raw.get("recipe_id", null)) != TYPE_STRING:
			return false
		var chosen: String = str(raw["recipe_id"])
		if chosen != "":
			if not _recipes_for_kind(kind).has(chosen) or not _recipe_available(b, chosen):
				return false
			b.recipe_id = chosen
	elif kind == "danlu":
		# 旧存档的丹炉总有选方；缺省字段是现代码之前的固定聚气丹方。
		b.recipe_id = str(def.get("recipe", ""))
		var legacy_rid: String = str(raw.get("recipe_id", b.recipe_id))
		if legacy_rid != b.recipe_id and _recipes_for_kind(kind).has(legacy_rid) and _recipe_available(b, legacy_rid):
			b.recipe_id = legacy_rid
	elif b.recipe_id != "":
		var rid: String = str(raw.get("recipe_id", b.recipe_id))
		if _recipes_for_kind(kind).has(rid) and _recipe_available(b, rid):
			b.recipe_id = rid
	b.active_recipe_id = str(raw.get("active_recipe_id", ""))
	b.crafting = bool(raw.get("crafting", false))
	b.progress_ticks = maxi(0, int(raw.get("progress_ticks", 0)))
	if schema >= WUXING_FIELDS_SCHEMA:
		if typeof(raw.get("bonus_units", null)) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		b.bonus_units = int(raw["bonus_units"])
		var category: String = str(def.get("category", ""))
		var earns_bonus: bool = category == "garden" or kind in ["julingzhen", "danlu", "julingshi", Defs.TIANGONG_KIND]
		if b.bonus_units < 0 or b.bonus_units >= 100 or (b.bonus_units != 0 and not earns_bonus):
			return false
		if category == "garden" and b.bonus_units != 0 and b.progress_ticks == 0:
			return false
		if category == "machine" and b.bonus_units != 0 and not b.crafting:
			return false
	if schema >= ROTATION_SCHEMA:
		if typeof(raw.get("rotation_enabled", null)) != TYPE_BOOL or typeof(raw.get("rotation_tier", null)) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		var rot_enabled: bool = bool(raw["rotation_enabled"])
		var rot_tier: int = int(raw["rotation_tier"])
		if str(def.get("category", "")) != "cultivation":
			if rot_enabled or rot_tier != -1:
				return false
		else:
			if rot_tier != -1 and not _valid_rotation_tier(rot_tier):
				return false
			if rot_enabled and (not rotation_unlocked() or not _valid_rotation_tier(rot_tier)):
				return false
			b.rotation_enabled = rot_enabled
			b.rotation_tier = rot_tier
	b.occupant = int(raw.get("occupant", -1))
	b.out_cursor = maxi(0, int(raw.get("out_cursor", 0)))
	if b.occupant < -1 or b.occupant >= Defs.DISCIPLE_DEFS.size() + Defs.RECRUIT_NAMES.size():
		return false
	for item in b.input_buf.keys():
		var item_cap: int = Defs.INPUT_BUFFER_CAP
		if kind == "xiulian" and str(item) in ["zhuji_dan", "ningjin_dan"]:
			item_cap = Defs.PILL_CAP
		b.input_buf[item] = clampi(int(raw.get("input_buf", {}).get(item, 0)), 0, item_cap)
	for item in b.output_buf.keys():
		b.output_buf[item] = clampi(int(raw.get("output_buf", {}).get(item, 0)), 0, Defs.OUTPUT_BUFFER_CAP)
		b.total_produced[item] = maxi(0, int(raw.get("total_produced", {}).get(item, 0)))
	if str(def.get("category", "")) == "machine" and b.active_recipe_id != "":
		if not _recipes_for_kind(kind).has(b.active_recipe_id) or not _recipe_available(b, b.active_recipe_id):
			return false
	if schema >= MANUAL_RECIPE_SCHEMA and str(def.get("category", "")) == "machine":
		if b.crafting and (b.active_recipe_id == "" or b.active_recipe_id != b.recipe_id):
			return false
		if not b.crafting and b.active_recipe_id != "":
			return false
		if kind == "danlu" and b.recipe_id == "":
			for item in b.input_buf.keys():
				if int(b.input_buf[item]) != 0:
					return false
			if b.progress_ticks != 0:
				return false
	buildings.append(b)
	for cell in footprint_cells(kind, origin):
		occupied[cell] = b
	return true


func _restore_failed() -> void:
	pass
