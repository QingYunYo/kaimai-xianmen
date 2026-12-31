extends RefCounted
## 0.34 整域墨雾：中心起局、筑基与金丹逐圈开放、旧档保留布置与真实 HUD 回执。

const SimWorld := preload("res://scripts/sim/sim_world.gd")
const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")
const RealmFogPainter := preload("res://scripts/render/realm_fog_painter.gd")

const TEST_DIR := "res://_tmp/m2_test_realm_fog"
const SETTINGS_PATH := "res://_tmp/m2_test_realm_fog_settings.json"
const START := Rect2i(22, 14, 20, 20)
const MID := Rect2i(12, 8, 40, 32)
const WHOLE := Rect2i(0, 0, 64, 48)
const LEGACY_RECT := Rect2i(17, 14, 32, 20)
const HIDDEN := ["lingyan_b", "quanyan", "xuanyin_field", "zixia_field"]

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _cleanup_fixture() -> void:
	for slot in SaveSystem.ALL_SLOTS:
		var abs_path: String = ProjectSettings.globalize_path(SaveSystem.slot_path(TEST_DIR, slot))
		if FileAccess.file_exists(abs_path):
			DirAccess.remove_absolute(abs_path)
	var settings_abs: String = ProjectSettings.globalize_path(SETTINGS_PATH)
	if FileAccess.file_exists(settings_abs):
		DirAccess.remove_absolute(settings_abs)
	var dir_abs: String = ProjectSettings.globalize_path(TEST_DIR)
	if DirAccess.dir_exists_absolute(dir_abs) and DirAccess.get_files_at(dir_abs).is_empty() and DirAccess.get_directories_at(dir_abs).is_empty():
		DirAccess.remove_absolute(dir_abs)


func run_all(tree: SceneTree) -> int:
	_test_opening_domain()
	_test_first_reveal()
	_test_jindan_reveal()
	_test_legacy_migration()
	_test_fog_schema_guards()
	_test_painter_edge_guards()
	_test_ink_shore_guards()
	await _test_main_feedback(tree)
	return failed


func _empty_spot(w, rect: Rect2i, size: int = 1) -> Vector2i:
	for y in range(rect.position.y, rect.end.y - size + 1):
		for x in range(rect.position.x, rect.end.x - size + 1):
			var p := Vector2i(x, y)
			if w.can_place_belt(p) and not w.belts.has(p):
				var clear: bool = true
				for dy in size:
					for dx in size:
						var c: Vector2i = p + Vector2i(dx, dy)
						if w.is_terrain_blocked(c) or w.occupied.has(c):
							clear = false
				if clear:
					return p
	return Vector2i(-1, -1)


func _fog_spot(w, rect: Rect2i) -> Vector2i:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var p := Vector2i(x, y)
			if w.is_terrain_blocked(p) or w.occupied.has(p) or w.belts.has(p):
				continue
			return p
	return Vector2i(-1, -1)


func _first_breakthrough(w, room = null):
	if room == null:
		var p: Vector2i = _empty_spot(w, Rect2i(w.realm_fog_rect()), 2)
		room = w.place_building("xiulian", p)
	_check(room != null and w.assign_disciple(0, room), "fixture places and staffs a real cultivation room in the visible area")
	w.drain_events()
	var d = w.disciples[0]
	d.cultivation = int(Defs.cultivation_rule(0)["cap"])
	w.step_tick()
	var breaking: bool = d.phase == "breaking"
	w.drain_events()
	_check(breaking and w.skip_breakthrough(0), "fixture consumes the first pill and settles through the real skip path")
	return room


func _jindan_breakthrough(w, room) -> bool:
	if room == null or not w.assign_disciple(0, room):
		return false
	room.input_buf["ningjin_dan"] = 1
	w.disciples[0].cultivation = int(Defs.cultivation_rule(1)["cap"])
	w.drain_events()
	w.step_tick()
	var breaking: bool = w.disciples[0].phase == "breaking"
	w.drain_events()
	return breaking and w.skip_breakthrough(0)


func _test_opening_domain() -> void:
	var w = SimWorld.new()
	_check(SimWorld.REALM_FOG_SCHEMA == 11 and SimWorld.TRANSPLANT_SCHEMA == 12 and SimWorld.SPRING_SCHEMA == 13 and SimWorld.SAVE_SCHEMA == 13 and SimWorld.SITE_FOG_SCHEMA == 10, "whole-world fog uses schema 11 and keeps schema 10 as a legacy reader; transplant and spring advance through schemas 12 and 13")
	for i in 3:
		_check(Defs.REALM_FOG_RECTS[i] == [START, MID, WHOLE][i], "stage %d has its configured concentric extent" % i)
	var rect: Rect2i = w.realm_fog_rect()
	_check(w.realm_fog_rank() == 0 and rect == START and rect.get_area() == 400, "opening reveals exactly the centered 20x20 area")
	_check(rect.position.x == Defs.MAP_SIZE.x - rect.end.x and rect.position.y == Defs.MAP_SIZE.y - rect.end.y, "opening rectangle is centered on both axes")
	var open_count: int = 0
	for y in Defs.MAP_SIZE.y:
		for x in Defs.MAP_SIZE.x:
			if not w.is_realm_fogged(Vector2i(x, y)):
				open_count += 1
	_check(open_count == 400, "only 400 of 3072 cells are outside ink fog at opening")
	for tile in [Vector2i(21, 20), Vector2i(42, 20), Vector2i(30, 13), Vector2i(30, 34), Vector2i(0, 0), Vector2i(63, 47)]:
		_check(w.is_realm_fogged(tile), "outside tile %s is sealed in ink" % tile)
	var kinds: Array = []
	for b in w.buildings:
		kinds.append(b.kind)
	_check(kinds == ["lingyan_a", "lingyan_b", "quanyan", "qingya_field", "chiyang_field", "xuanyin_field", "zixia_field"], "all seven fixed forms exist physically, with outer four hidden rather than deleted")
	_check(w.building_at(Defs.LINGYAN_A_ORIGIN).kind == "lingyan_a" and w.building_at(Defs.QINGYA_FIELD_ORIGIN).kind == "qingya_field" and w.building_at(Defs.CHIYANG_FIELD_ORIGIN).kind == "chiyang_field", "required opening sources sit inside the initial domain")
	var opening_origins: Array[Vector2i] = [Defs.LINGYAN_A_ORIGIN, Defs.QINGYA_FIELD_ORIGIN, Defs.CHIYANG_FIELD_ORIGIN]
	_check(opening_origins == [Vector2i(30, 16), Vector2i(24, 27), Vector2i(36, 27)], "new games use the approved eye and two field origins")
	var min_buffers: Array[int] = []
	for site in opening_origins:
		var footprint := Rect2i(site, Vector2i(2, 2))
		var clearance: Array[int] = [footprint.position.x - START.position.x, START.end.x - footprint.end.x, footprint.position.y - START.position.y, START.end.y - footprint.end.y]
		clearance.sort()
		min_buffers.append(clearance[0])
		_check(START.encloses(footprint) and clearance[0] >= 2, "opening unit %s leaves at least two layers of visible land before the fog" % str(site))
	_check(min_buffers == [2, 2, 4], "three opening units have measured fog buffers of 2, 2 and 4 visible cells")
	var eye_qingya_gap: int = maxi(opening_origins[1].x - (opening_origins[0].x + 1) - 1, opening_origins[0].x - (opening_origins[1].x + 1) - 1)
	var eye_chiyang_gap: int = maxi(opening_origins[2].x - (opening_origins[0].x + 1) - 1, opening_origins[0].x - (opening_origins[2].x + 1) - 1)
	var field_gap: int = opening_origins[2].x - (opening_origins[1].x + 1) - 1
	_check(eye_qingya_gap == 4 and eye_chiyang_gap == 4 and field_gap == 10, "approved layout separates the eye and either field by four empty columns and the two fields by ten")
	for kind in HIDDEN:
		var b = w.building_at(_origin(kind))
		_check(b != null and w.is_realm_fogged(b.origin) and w.is_building_locked(b) and not w.is_building_revealed(b), "%s is physically present but locked outside the domain" % kind)
		_check(w.building_removal_block_reason(b.origin) in ["not_buildable", "fogged"] and not w.remove_building_at(b.origin) and w.has_building_kind(kind), "%s cannot be removed through the fog" % kind)
	_check(not w.is_building_locked(w.building_at(Defs.LINGYAN_A_ORIGIN)), "initial eye is not locked")
	_check(Defs.VEIN_ORIGIN == Vector2i(47, 29) and MID.has_point(Defs.VEIN_ORIGIN) and not START.has_point(Defs.VEIN_ORIGIN), "spirit spring remains at its site in the foundation ring")
	var caskets: int = w.casket_count()
	var open_spot: Vector2i = _empty_spot(w, START)
	_check(open_spot != Vector2i(-1, -1) and w.place_belt(open_spot, Vector2i.RIGHT), "visible starting land accepts a real belt")
	_check(w.remove_belt(open_spot), "visible belt can be removed")
	var fog_spot: Vector2i = _fog_spot(w, WHOLE)
	_check(fog_spot != Vector2i(-1, -1) and not w.can_place_belt(fog_spot) and not w.place_belt(fog_spot, Vector2i.RIGHT), "empty fogged land rejects belt placement")
	for kind in HIDDEN:
		_check(not w.can_place_building("danlu", _origin(kind)) and w.place_building("danlu", _origin(kind)) == null, "building cannot be placed on hidden %s" % kind)
	var free_fog: Vector2i = _fog_spot(w, Rect2i(0, 0, 20, 12))
	if free_fog == Vector2i(-1, -1):
		free_fog = fog_spot
	_check(not w.can_place_building("danlu", free_fog) and w.place_building("danlu", free_fog) == null and w.casket_count() == caskets, "fog rejection neither builds nor spends a casket")
	_check(w.belts.size() == 0 and not w.has_building_kind("danlu"), "rejected construction leaves no belt or building")
	var hidden_progress: Array = []
	for kind in HIDDEN:
		var b = w.building_at(_origin(kind))
		hidden_progress.append([b.progress_ticks, b.crafting, b.total_produced.duplicate(), b.output_buf.duplicate(), b.input_buf.duplicate()])
	w.step_tick()
	for i in 4:
		var b = w.building_at(_origin(HIDDEN[i]))
		_check(b.progress_ticks == int(hidden_progress[i][0]) and not b.crafting and b.total_produced == hidden_progress[i][2] and b.output_buf == hidden_progress[i][3] and b.input_buf == hidden_progress[i][4], "fogged %s does not advance production or silently collect inputs" % HIDDEN[i])
	var saved: Dictionary = w.to_save_dict()
	_check(int(saved["schema"]) == 13 and saved["realm_fog_revealed"] == [22, 14, 20, 20] and not saved.has("sealed_fields"), "opening save explicitly records semantic revealed rectangle")
	var loaded = SimWorld.new()
	_check(loaded.restore_from_save_dict(saved) and loaded.realm_fog_rect() == START and loaded.realm_fog_rank() == 0, "opening rectangle round-trips through strict schema 11")


func _origin(kind: String) -> Vector2i:
	match kind:
		"lingyan_a": return Defs.LINGYAN_A_ORIGIN
		"lingyan_b": return Defs.LINGYAN_B_ORIGIN
		"quanyan": return Defs.VEIN_ORIGIN
		"xuanyin_field": return Defs.XUANYIN_FIELD_ORIGIN
		"zixia_field": return Defs.ZIXIA_FIELD_ORIGIN
	return Vector2i(-1, -1)


func _test_first_reveal() -> void:
	var w = SimWorld.new()
	var room = _first_breakthrough(w)
	var events: Array = w.drain_events()
	_check(w.sect_first_breakthrough_done and w.realm_fog_rank() == 1 and w.realm_fog_rect() == MID, "first disciple foundation expands the revealed domain to 40x32")
	var ev: Dictionary = {}
	var fog_count: int = 0
	var fog_at: int = -1
	var settle_at: int = -1
	var honor_at: int = -1
	for i in events.size():
		var kind: String = str(events[i]["type"])
		if kind == "realm_fog_cleared":
			fog_count += 1
			fog_at = i
			ev = events[i]
		elif kind == "breakthrough_settled":
			settle_at = i
		elif kind == "honor_unlocked":
			honor_at = i
	_check(fog_count == 1 and fog_at >= 0 and settle_at == fog_at + 1 and honor_at >= 0 and honor_at < fog_at, "settlement queues one fog expansion after its honor card and immediately before the normal breakthrough receipt")
	_check(ev.get("from_rank", -1) == 0 and ev.get("to_rank", -1) == 1 and ev.get("from_rect", []) == [22, 14, 20, 20] and ev.get("to_rect", []) == [12, 8, 40, 32], "foundation event carries exact old and new rectangles")
	var founder = ev.get("disciple", null)
	_check(founder != null and int(founder.index) == 0, "event identifies the actual first founder")
	_check(w.casket_count() == 11 and w.pending_cards.size() == 1 and w.pending_cards[0]["type"] == SimWorld.CARD_FIRST, "spending one casket on the room then receiving the existing six rewards leaves eleven and one first card")
	for kind in HIDDEN:
		var b = w.building_at(_origin(kind))
		_check(not w.is_building_locked(b) and not w.is_realm_fogged(b.origin) and w.is_building_revealed(b), "%s is revealed and unlocked at the same original coordinates" % kind)
	var open_count: int = 0
	for y in Defs.MAP_SIZE.y:
		for x in Defs.MAP_SIZE.x:
			if not w.is_realm_fogged(Vector2i(x, y)):
				open_count += 1
	_check(open_count == 1280 and w.is_realm_fogged(Vector2i(11, 20)) and w.is_realm_fogged(Vector2i(52, 20)) and w.is_realm_fogged(Vector2i(30, 7)) and w.is_realm_fogged(Vector2i(30, 40)), "foundation opens 1280 cells and leaves only the outer region fogged")
	var ring_spot: Vector2i = _empty_spot(w, Rect2i(12, 8, 10, 32), 2)
	_check(ring_spot != Vector2i(-1, -1) and not START.has_point(ring_spot), "fixture finds legal new construction land inside the foundation ring")
	var before_ring: int = w.casket_count()
	var new_b = w.place_building("danlu", ring_spot)
	_check(new_b != null and w.casket_count() == before_ring - 1, "revealed foundation ring is immediately usable for construction")
	_check(w.place_belt(w.building_at(Defs.VEIN_ORIGIN).origin + Vector2i(-1, 0), Vector2i.RIGHT), "revealed spirit spring can receive a belt")
	w.drain_events()
	for i in 4:
		w.step_tick()
	var later: Array = w.drain_events()
	var fog_events: int = 0
	for e in later:
		if e["type"] == "realm_fog_cleared":
			fog_events += 1
	_check(fog_events == 0 and w.realm_fog_rank() == 1 and w.realm_fog_rect() == MID, "later ticks never replay the same fog expansion")
	var saved: Dictionary = w.to_save_dict()
	_check(saved["realm_fog_revealed"] == [12, 8, 40, 32], "foundation save records expanded rectangle")
	var loaded = SimWorld.new()
	_check(loaded.restore_from_save_dict(saved) and loaded.realm_fog_rect() == MID and loaded.building_at(Defs.XUANYIN_FIELD_ORIGIN) != null and loaded.building_at(Defs.LINGYAN_B_ORIGIN) != null, "expanded world and original fields survive a save/load round trip")
	var before_ticks: int = loaded.elapsed_ticks
	loaded.drain_events()
	loaded.step_tick()
	var replayed: bool = false
	for e in loaded.drain_events():
		if e["type"] == "realm_fog_cleared":
			replayed = true
	_check(not replayed and loaded.elapsed_ticks == before_ticks + 1 and loaded.realm_fog_rect() == MID, "loading an expanded save never replays the reveal or roll back the rectangle")


func _test_jindan_reveal() -> void:
	var w = SimWorld.new()
	var room = _first_breakthrough(w)
	w.drain_events()
	var caskets_before: int = w.casket_count()
	var cards_before: int = w.pending_cards.size()
	_check(_jindan_breakthrough(w, room), "second realm uses a real Ningjin pill in cultivation room")
	var events: Array = w.drain_events()
	_check(w.disciples[0].realm_tier == 2 and w.realm_fog_rank() == 2 and w.realm_fog_rect() == WHOLE, "first Golden Core expands the domain to the entire 64x48 map")
	var ev: Dictionary = {}
	var fog_count: int = 0
	var fog_at: int = -1
	var settle_at: int = -1
	var reached_at: int = -1
	for i in events.size():
		var kind: String = str(events[i]["type"])
		if kind == "realm_fog_cleared":
			fog_count += 1
			fog_at = i
			ev = events[i]
		elif kind == "breakthrough_settled":
			settle_at = i
		elif kind == "jindan_reached":
			reached_at = i
	_check(fog_count == 1 and reached_at >= 0 and reached_at < fog_at and settle_at == fog_at + 1, "Golden Core emits one fog-clear event after realm advance and immediately before the normal settlement event")
	_check(ev.get("from_rank", -1) == 1 and ev.get("to_rank", -1) == 2 and ev.get("from_rect", []) == [12, 8, 40, 32] and ev.get("to_rect", []) == [0, 0, 64, 48], "Golden Core event carries foundation-to-world rectangles")
	_check(w.casket_count() == caskets_before and w.pending_cards.size() == cards_before, "outer reveal does not duplicate foundation gifts or cards")
	var fogged: int = 0
	var blocked_land: int = 0
	for y in Defs.MAP_SIZE.y:
		for x in Defs.MAP_SIZE.x:
			if w.is_realm_fogged(Vector2i(x, y)):
				fogged += 1
	# 最外三格仍为永久山界；可见全图后普通可建土地从中心向外都通过雾检查。
	for y in range(3, Defs.MAP_SIZE.y - 3):
		for x in range(3, Defs.MAP_SIZE.x - 3):
			if not w.is_terrain_blocked(Vector2i(x, y)) and not w.occupied.has(Vector2i(x, y)):
				blocked_land += 1
	_check(fogged == 0 and blocked_land > 1000, "Golden Core leaves zero fogged cells while existing permanent mountain borders remain terrain rules")
	var outer_spot: Vector2i = _empty_spot(w, Rect2i(0, 0, 10, MID.size.y))
	_check(outer_spot != Vector2i(-1, -1) and not MID.has_point(outer_spot) and w.place_belt(outer_spot, Vector2i.RIGHT), "previously locked outer land accepts a belt after Golden Core")
	var saved: Dictionary = w.to_save_dict()
	var loaded = SimWorld.new()
	_check(loaded.restore_from_save_dict(saved) and loaded.realm_fog_rect() == WHOLE and loaded.realm_fog_rank() == 2, "whole-world reveal saves and restores as schema 11")


func _legacy10_from(w) -> Dictionary:
	var raw: Dictionary = w.to_save_dict()
	raw["schema"] = 10
	raw.erase("realm_fog_revealed")
	raw["sealed_fields"] = [{"kind": "xuanyin_field", "origin": [26, 16]}, {"kind": "zixia_field", "origin": [25, 28]}]
	var out: Array = []
	for bd in raw["buildings"]:
		var kind: String = str(bd["kind"])
		if kind in SimWorld.RARE_FIELDS:
			continue
		bd = bd.duplicate(true)
		if kind == "lingyan_a":
			bd["origin"] = [17, 21]
		elif kind == "lingyan_b":
			bd["origin"] = [35, 15]
		elif kind == "qingya_field":
			bd["origin"] = [22, 21]
		elif kind == "chiyang_field":
			bd["origin"] = [37, 27]
		out.append(bd)
	raw["buildings"] = out
	return raw


func _test_legacy_migration() -> void:
	var seed = SimWorld.new()
	var old_belt := Vector2i(26, 16)
	_check(seed.place_belt(old_belt, Vector2i.RIGHT), "fixture can lay a legal schema-10 belt on the old Xuanyin site")
	var w = SimWorld.new()
	var raw: Dictionary = _legacy10_from(w)
	raw["belts"] = seed.to_save_dict()["belts"]
	var migrated = SimWorld.new()
	_check(migrated.restore_from_save_dict(raw), "schema 10 pre-foundation save restores without refogging existing construction")
	_check(migrated.realm_fog_rank() == 0 and migrated.realm_fog_rect() == LEGACY_RECT, "legacy domain extends around every existing structure and old eye, not blindly to the new canonical layout")
	_check(migrated.belts.has(old_belt) and not migrated.is_realm_fogged(old_belt), "existing old belt keeps its cell and stays operable")
	_check(migrated.building_at(Defs.LINGYAN_A_ORIGIN) == null and migrated.building_at(Vector2i(17, 21)) != null, "existing old landmarks keep their own positions instead of moving into the new layout")
	var xu = migrated._fixed_building("xuanyin_field")
	var zi = migrated._fixed_building("zixia_field")
	_check(xu != null and zi != null and migrated.is_realm_fogged(xu.origin) and migrated.is_realm_fogged(zi.origin), "missing rare fields are added for future reveal but remain under fog before foundation")
	_check(not START.has_point(xu.origin) and not START.has_point(zi.origin) and xu.origin != zi.origin, "migration reserves missing fields outside the opening domain without overlap")
	var upgraded: Dictionary = migrated.to_save_dict()
	_check(int(upgraded["schema"]) == 13 and upgraded["realm_fog_revealed"] == [17, 14, 32, 20] and not upgraded.has("sealed_fields"), "migrated old world writes explicit schema 13 rectangle and drops site-only fog fields")
	var loaded = SimWorld.new()
	_check(loaded.restore_from_save_dict(upgraded) and loaded.realm_fog_rect() == LEGACY_RECT and loaded.belts.has(old_belt) and loaded.building_at(xu.origin) != null and loaded.building_at(zi.origin) != null, "migrated layout survives a second save/load without moving or duplicating fields")
	var room = _first_breakthrough(migrated)
	var evs: Array = migrated.drain_events()
	var migrated_fog: Dictionary = {}
	var migrated_fog_count: int = 0
	for e in evs:
		if e["type"] == "realm_fog_cleared":
			migrated_fog = e
			migrated_fog_count += 1
	_check(migrated_fog_count == 1 and migrated_fog.get("from_rect", []) == [17, 14, 32, 20] and migrated_fog.get("to_rect", []) == [12, 8, 40, 32], "foundation expands an already wider legacy domain without shrinking it")
	_check(migrated.realm_fog_rect() == MID and not migrated.is_realm_fogged(xu.origin) and not migrated.is_realm_fogged(zi.origin) and migrated.belts.has(old_belt), "legacy reserved fields become real revealed gardens and old belt remains untouched")
	_check(_jindan_breakthrough(migrated, room), "migrated foundation can naturally proceed to its Golden Core reveal")
	migrated.drain_events()
	_check(migrated.realm_fog_rect() == WHOLE, "migrated world reaches the full map at Golden Core")

	var old_done_raw: Dictionary = w.to_save_dict()
	var old_done = SimWorld.new()
	_first_breakthrough(old_done)
	_check(old_done.sect_first_breakthrough_done and old_done.realm_fog_rect() == MID, "fixture performs foundation for old completed save")
	old_done.drain_events()
	old_done_raw = old_done.to_save_dict()
	old_done_raw["schema"] = 10
	old_done_raw.erase("realm_fog_revealed")
	old_done_raw["sealed_fields"] = []
	var done_build: Array = []
	for bd in old_done_raw["buildings"]:
		bd = bd.duplicate(true)
		if bd["kind"] == "xuanyin_field":
			bd["origin"] = [26, 16]
		elif bd["kind"] == "zixia_field":
			bd["origin"] = [25, 28]
		elif bd["kind"] == "lingyan_a":
			bd["origin"] = [17, 21]
		elif bd["kind"] == "lingyan_b":
			bd["origin"] = [35, 15]
		elif bd["kind"] == "qingya_field":
			bd["origin"] = [22, 21]
		elif bd["kind"] == "chiyang_field":
			bd["origin"] = [37, 27]
		done_build.append(bd)
	old_done_raw["buildings"] = done_build
	var done = SimWorld.new()
	_check(done.restore_from_save_dict(old_done_raw) and done.building_at(Vector2i(26, 16)) != null and done.building_at(Vector2i(25, 28)) != null, "schema 10 post-foundation save keeps already revealed rare fields at old homes")
	_check(done.realm_fog_rect() == MID and done.realm_fog_rank() == 1 and not done.is_realm_fogged(Vector2i(26, 16)) and not done.is_realm_fogged(Vector2i(25, 28)), "completed old world opens its required range without adding new fog")
	done.drain_events()
	done.step_tick()
	var replay: bool = false
	for e in done.drain_events():
		if e["type"] == "realm_fog_cleared":
			replay = true
	_check(not replay and done.realm_fog_rect() == MID, "completed old world never replays foundation rewards or fog transition")

	var far = SimWorld.new()
	far._expand_realm_fog_to_rank(1)
	var spot: Vector2i = _empty_spot(far, Rect2i(12, 8, 10, 32), 2)
	var far_b = far.place_building("danlu", spot)
	_check(far_b != null and not START.has_point(spot), "fixture builds a real workshop in newly planned ring using a schema-11 world")
	var old_far_raw: Dictionary = _legacy10_from(far)
	var old_far = SimWorld.new()
	_check(old_far.restore_from_save_dict(old_far_raw), "old save with an existing workshop in the future ring loads")
	_check(old_far.realm_fog_rank() == 0 and old_far.realm_fog_rect().has_point(spot) and not old_far.is_realm_fogged(spot) and old_far.building_at(spot) != null, "existing workshop outside the starting square remains visible and operable in place")
	_check(old_far.realm_fog_rect().position.x <= spot.x and old_far.realm_fog_rect().end.x >= spot.x + 2 and old_far.realm_fog_rect().position.y <= spot.y and old_far.realm_fog_rect().end.y >= spot.y + 2, "legacy revealed rectangle covers every occupied cell of existing construction")

	var no_world = SimWorld.new()
	var s9: Dictionary = _legacy10_from(no_world)
	s9["schema"] = 9
	s9.erase("sealed_fields")
	var migrated9 = SimWorld.new()
	_check(migrated9.restore_from_save_dict(s9) and migrated9.realm_fog_rank() == 0 and migrated9.building_at(Defs.XUANYIN_FIELD_ORIGIN) != null and migrated9.building_at(Defs.ZIXIA_FIELD_ORIGIN) != null, "schema 9 pre-foundation migrates sources and hidden future fields without requiring the removed schema-10 field")
	_check(migrated9.realm_fog_rect().has_point(Vector2i(17, 21)) and not migrated9.is_realm_fogged(Vector2i(37, 27)), "schema 9 legacy visible fixed structures lie in its expanded domain")


func _test_fog_schema_guards() -> void:
	var w = SimWorld.new()
	var good: Dictionary = w.to_save_dict()
	var cases: Array = []
	var missing: Dictionary = good.duplicate(true)
	missing.erase("realm_fog_revealed")
	cases.append([missing, "missing revealed rectangle"])
	for bad in [null, "22,14,20,20", [], [22, 14, 20], [22, 14, 20, 20, 1]]:
		var raw: Dictionary = good.duplicate(true)
		raw["realm_fog_revealed"] = bad
		cases.append([raw, "wrong rectangle shape %s" % str(bad)])
	for bad in [[22.5, 14, 20, 20], [22, 14, "20", 20], [22, 14, 20, true], [INF, 14, 20, 20], [22, 14, 0, 20], [22, 14, 20, -1], [-1, 14, 20, 20], [22, -1, 20, 20], [22, 14, 43, 20], [22, 14, 20, 35], [23, 14, 20, 20]]:
		var raw: Dictionary = good.duplicate(true)
		raw["realm_fog_revealed"] = bad
		cases.append([raw, "invalid rectangle %s" % str(bad)])
	for pair in cases:
		var candidate = SimWorld.new()
		_check(not candidate.restore_from_save_dict(pair[0]), str(pair[1]))
	var larger: Dictionary = good.duplicate(true)
	larger["realm_fog_revealed"] = [12, 8, 40, 32]
	var accepted = SimWorld.new()
	_check(accepted.restore_from_save_dict(larger) and accepted.realm_fog_rect() == MID and accepted.realm_fog_rank() == 0, "a valid enlarged legacy-compatible rectangle is preserved even at rank zero")
	var active_hidden: Dictionary = good.duplicate(true)
	for bd in active_hidden["buildings"]:
		if bd["kind"] == "lingyan_a":
			bd["origin"] = [17, 21]
	var hidden_load = SimWorld.new()
	_check(not hidden_load.restore_from_save_dict(active_hidden), "schema 11 refuses a save whose active fixed source lies outside its revealed area")
	var rank_lie: Dictionary = good.duplicate(true)
	rank_lie["sect_first_breakthrough_done"] = true
	rank_lie["realm_fog_revealed"] = [22, 14, 20, 20]
	var rank_load = SimWorld.new()
	_check(not rank_load.restore_from_save_dict(rank_lie), "schema 11 refuses a foundation-complete save whose rectangle is still only the opening square")
	var rank_two_lie: Dictionary = good.duplicate(true)
	rank_two_lie["disciples"][0]["realm_tier"] = 2
	rank_two_lie["disciples"][0]["realm"] = "jindan"
	rank_two_lie["realm_fog_revealed"] = [12, 8, 40, 32]
	_check(not SimWorld.new().restore_from_save_dict(rank_two_lie), "schema 11 refuses a Golden Core disciple while outer land is still logged as sealed")
	var old_shape: Dictionary = good.duplicate(true)
	old_shape["schema"] = 10
	old_shape.erase("realm_fog_revealed")
	old_shape["sealed_fields"] = "broken"
	_check(not SimWorld.new().restore_from_save_dict(old_shape), "schema 10 compatibility still strictly validates its own legacy sealed_fields container")
	var old_bad_origin: Dictionary = old_shape.duplicate(true)
	old_bad_origin["sealed_fields"] = [{"kind": "xuanyin_field", "origin": [26.5, 16]}, {"kind": "zixia_field", "origin": [25, 28]}]
	_check(not SimWorld.new().restore_from_save_dict(old_bad_origin), "schema 10 compatibility rejects fractional legacy reserve coordinates")


func _test_painter_edge_guards() -> void:
	var painter = RealmFogPainter.new()
	var target := Rect2(352.0, 224.0, 640.0, 512.0)
	var edge_cases: Array[Dictionary] = [
		{"point": Vector2(500.0, 224.0), "inward": Vector2(0.0, 1.0), "name": "top"},
		{"point": Vector2(500.0, 736.0), "inward": Vector2(0.0, -1.0), "name": "bottom"},
		{"point": Vector2(352.0, 400.0), "inward": Vector2(1.0, 0.0), "name": "left"},
		{"point": Vector2(992.0, 400.0), "inward": Vector2(-1.0, 0.0), "name": "right"},
	]
	for edge in edge_cases:
		var point: Vector2 = edge["point"]
		var inward: Vector2 = edge["inward"]
		var circle := PackedVector2Array()
		for i in 24:
			var angle: float = TAU * float(i) / 24.0
			circle.append(point - inward * 6.0 + Vector2(cos(angle), sin(angle)) * 29.0)
		var clipped: PackedVector2Array = painter._clip_outside(circle, point, inward)
		var outside: bool = clipped.size() >= 3
		var had_intruding: bool = false
		for vertex in circle:
			if (vertex - point).dot(inward) > 0.0:
				had_intruding = true
		for vertex in clipped:
			if (vertex - point).dot(inward) > -0.4999:
				outside = false
		_check(outside and had_intruding, "%s boundary clips the intruding billow a half pixel outside usable land" % str(edge["name"]))

	var phase: float = 7.25
	var map_size := Vector2(Defs.MAP_SIZE) * Defs.TILE
	var step_x: float = 51.0
	var step_y: float = 43.0
	var clouds: int = 0
	var all_outside: bool = true
	for gy in int(ceil(map_size.y / step_y)) + 1:
		for gx in int(ceil(map_size.x / step_x)) + 1:
			var seed: float = float(gx) * 1.73 + float(gy) * 2.41
			var pos := Vector2((float(gx) + 0.5) * step_x + sin(seed * 2.13) * 17.0, (float(gy) + 0.5) * step_y + cos(seed * 1.37) * 13.0)
			pos += Vector2(sin(phase * 0.12 + seed) * 5.0, cos(phase * 0.10 + seed * 1.3) * 3.6)
			var breath: float = 0.5 + 0.5 * sin(phase * 0.19 + seed)
			var rx: float = 37.0 + 9.0 * sin(seed * 2.7) + 5.0 * breath
			var ry: float = 25.0 + 6.0 * cos(seed * 1.9 + phase * 0.08)
			if pos.x - rx < 0.0 or pos.x + rx > map_size.x or pos.y - ry < 0.0 or pos.y + ry > map_size.y:
				continue
			if painter._ink_cloud_bounds(pos, rx, ry).intersects(target):
				continue
			clouds += 1
			var primary := Rect2(pos + Vector2(sin(seed * 1.3) * 6.0, cos(seed * 2.1) * 4.0) - Vector2(rx, ry), Vector2(rx, ry) * 2.0)
			var second := Rect2(pos + Vector2(12.0 + 6.0 * sin(seed), -4.0 + 5.0 * cos(seed * 1.6)) - Vector2(rx * 0.48, ry * 0.72), Vector2(rx * 0.96, ry * 1.44))
			if primary.intersects(target) or second.intersects(target):
				all_outside = false
	_check(clouds > 0 and all_outside, "every allowed ink cloud and its secondary bloom stays outside usable world pixels")
	_check(painter._ink_cloud_bounds(Vector2(480.0, 224.0), 37.0, 25.0).intersects(target) and not painter._ink_cloud_bounds(Vector2(100.0, 100.0), 37.0, 25.0).intersects(target), "cloud bounds reject a soft bloom before it can touch open land")
	_check(painter._wisp_bounds(Vector2(460.0, 220.0), 70.0).intersects(target) and not painter._wisp_bounds(Vector2(60.0, 60.0), 70.0).intersects(target), "wisp bounds reject strokes that would cross into open land")


func _shore_outside(q: Vector2, r: Rect2) -> float:
	return maxf(maxf(r.position.x - q.x, q.x - r.end.x), maxf(r.position.y - q.y, q.y - r.end.y))


func _test_ink_shore_guards() -> void:
	var painter = RealmFogPainter.new()
	var map_size := Vector2(Defs.MAP_SIZE) * Defs.TILE
	var opening_px := Rect2(352.0, 224.0, 320.0, 320.0)
	var mid_px := Rect2(192.0, 128.0, 640.0, 512.0)
	var shifted_px := Rect2(112.0, 96.0, 400.0, 272.0)
	var ink: Color = painter.INK_BASE
	var phase: float = 7.25
	for area_value in [opening_px, mid_px, shifted_px]:
		var area: Rect2 = area_value
		var pts: Array[Dictionary] = painter._shore_points(area, map_size)
		var point_count: int = pts.size()
		var min_clearance: float = INF
		var min_height: float = INF
		var max_height: float = 0.0
		var tall_points: int = 0
		var unit_normals: bool = true
		var nonnegative_heights: bool = true
		var stays_outside: bool = true
		var inside_world: bool = true
		var wash_bounded: bool = true
		var tips_fade_to_ink: bool = true
		var lifted_wash: bool = false
		for idx in point_count:
			var a: Dictionary = pts[idx]
			var b: Dictionary = pts[(idx + 1) % point_count]
			var pa: Vector2 = a["p"]
			var pb: Vector2 = b["p"]
			var na: Vector2 = a["n"]
			var nb: Vector2 = b["n"]
			var ha: float = float(a["h"])
			var hb: float = float(b["h"])
			var ua: float = float(a["u"])
			min_clearance = minf(min_clearance, minf(_shore_outside(pa, area), _shore_outside(pb, area)))
			min_height = minf(min_height, minf(ha, hb))
			max_height = maxf(max_height, maxf(ha, hb))
			if ha >= 20.0:
				tall_points += 1
			if not is_equal_approx(na.length(), 1.0) or not is_equal_approx(nb.length(), 1.0):
				unit_normals = false
			if ha < 0.0 or hb < 0.0 or ha > 80.0 or hb > 80.0:
				nonnegative_heights = false
			# 水色条带只能沿外法线 p + normal*d（0 <= d <= h）铺开；逐条检查采样点及段间线性插值。
			for fi in [0.0, 0.5, 1.0]:
				var ff: float = fi
				for di in [0.0, 0.5, 1.0]:
					var dd: float = di
					var q: Vector2 = pa.lerp(pb, ff) + na.lerp(nb, ff).normalized() * lerpf(ha, hb, ff) * dd
					if _shore_outside(q, area) < 0.35:
						stays_outside = false
					if q.x < 0.0 or q.x > map_size.x or q.y < 0.0 or q.y > map_size.y:
						inside_world = false
			if ha >= 30.0 and not painter._shore_wash(ua, ha, 0.2, phase).is_equal_approx(ink):
				lifted_wash = true
			for tv in [0.0, 0.2, 0.45, 0.8, 1.0]:
				var tt: float = tv
				var wc: Color = painter._shore_wash(ua, ha, tt, phase)
				if not is_equal_approx(wc.a, 1.0) or wc.r < 0.0 or wc.r > 1.0 or wc.g < 0.0 or wc.g > 1.0 or wc.b < 0.0 or wc.b > 1.0:
					wash_bounded = false
				if tt == 1.0 and not wc.is_equal_approx(ink):
					tips_fade_to_ink = false
		var flat_is_ink: bool = painter._shore_wash(0.3, 0.0, 0.5, phase).is_equal_approx(ink)
		_check(point_count >= 150 and point_count <= 280, "%s keeps shore strip sampling bounded at %d boundary points per frame" % [str(area), point_count])
		_check(unit_normals and nonnegative_heights and max_height >= 55.0 and min_height <= 0.05 and tall_points >= point_count / 5, "%s keeps unit normals, nonnegative outward heights, real capes >=55 px and dark inlets" % str(area))
		_check(stays_outside and inside_world, "%s keeps every interpolated shore strip vertex outside open land (min clearance %.3f px) and inside the map" % [str(area), min_clearance])
		_check(wash_bounded and lifted_wash and tips_fade_to_ink and flat_is_ink, "%s uses opaque bounded wash that is visible on tall capes, fades to base ink at every outer tip, and is invisible for flat shore" % str(area))

	var sample_n: int = 1000
	var samples: Array[float] = []
	var profile_min: float = INF
	var profile_max: float = 0.0
	var zero_samples: int = 0
	for k in sample_n:
		var h: float = painter._shore_profile((float(k) + 0.5) / float(sample_n))
		samples.append(h)
		profile_min = minf(profile_min, h)
		profile_max = maxf(profile_max, h)
		if h <= 0.5:
			zero_samples += 1
	_check(profile_min <= 0.05 and profile_max >= 55.0, "shore profile has both flat inlets and forward capes (range %.2f..%.2f px)" % [profile_min, profile_max])
	var zero_fraction: float = float(zero_samples) / float(sample_n)
	_check(zero_fraction >= 0.10 and zero_fraction <= 0.50, "shore profile alternates ink-free inlets with capes instead of one uniform collar (flat fraction %.3f)" % zero_fraction)

	var peaks: Array = []
	var coves: int = 0
	for k in sample_n:
		var hk: float = samples[k]
		var prev_h: float = samples[(k + sample_n - 1) % sample_n]
		var next_h: float = samples[(k + 1) % sample_n]
		if hk > 5.0 and hk >= prev_h and hk > next_h:
			if peaks.is_empty() or k - int(peaks[-1][0]) > 4:
				peaks.append([k, hk])
			elif hk > float(peaks[-1][1]):
				peaks[-1] = [k, hk]
		if k > 0 and k < sample_n - 1 and hk > 0.5 and hk <= 20.0 and hk <= prev_h and hk < next_h:
			var left_shoulder: float = 0.0
			var right_shoulder: float = 0.0
			for d in range(1, 26):
				left_shoulder = maxf(left_shoulder, samples[maxi(0, k - d)])
				right_shoulder = maxf(right_shoulder, samples[mini(sample_n - 1, k + d)])
			if left_shoulder >= 30.0 and right_shoulder >= 30.0:
				coves += 1
	var peak_low: float = INF
	var peak_high: float = 0.0
	for pk in peaks:
		peak_low = minf(peak_low, float(pk[1]))
		peak_high = maxf(peak_high, float(pk[1]))
	_check(peaks.size() >= 9 and peaks.size() <= 18 and peak_high - peak_low >= 25.0, "shore silhouette is built from mostly unequal headlands (%d peaks, heights %.1f..%.1f px), not repeated equal disks" % [peaks.size(), peak_low, peak_high])
	var gaps: Array[float] = []
	var gap_sum: float = 0.0
	for pi in peaks.size():
		var at_now: int = int(peaks[pi][0])
		var at_next: int = int(peaks[(pi + 1) % peaks.size()][0])
		var gap: float = float(at_next - at_now)
		if gap <= 0.0:
			gap += float(sample_n)
		gaps.append(gap)
		gap_sum += gap
	var gap_mean: float = gap_sum / float(gaps.size())
	var gap_sq: float = 0.0
	for gv in gaps:
		gap_sq += (gv - gap_mean) * (gv - gap_mean)
	var gap_cv: float = sqrt(gap_sq / float(gaps.size())) / gap_mean
	_check(gap_cv >= 0.25, "headland spacing is irregular rather than a mechanical ripple (gap coefficient of variation %.3f)" % gap_cv)
	_check(coves >= 2, "at least two recessed coves bite back between taller headlands (%d found)" % coves)


func _test_main_feedback(tree: SceneTree) -> void:
	_cleanup_fixture()
	Loc.reset_missing()
	var m = MainScript.new()
	m.save_dir_override = TEST_DIR
	m.settings_path_override = SETTINGS_PATH
	tree.root.add_child(m)
	_check(m.start_new_game(false), "real Main starts an isolated new game")
	m.set_process(false)
	m.view.set_process(false)
	var w = m.world
	var hud = m.hud
	_check(w.realm_fog_rect() == START and m.view._fog_transition.is_empty(), "real opening renders normal ink sea without a clear transition")
	var fog_spot: Vector2i = _fog_spot(w, Rect2i(0, 0, 8, Defs.MAP_SIZE.y))
	m._on_left_click_tile(fog_spot)
	var foundation_hint: String = Loc.t("toast.realm_fog.locked_foundation")
	_check(m.selected == null and hud._toast.text == foundation_hint, "click on empty dark land explains opening domain and selects nothing")
	_check(foundation_hint.contains("20×20") and foundation_hint.contains("40×32") and foundation_hint.contains("筑基"), "foundation lock text states current extent, next extent and condition")
	for kind in HIDDEN:
		m.selected = null
		m._on_left_click_tile(_origin(kind))
		_check(m.selected == null and hud._toast.text == foundation_hint, "click on hidden %s uses the same whole-domain rule, not a site-specific exception" % kind)
	_check(not hud._toast.text.contains("下一息") and not hud._toast.text.contains("秒"), "fog feedback uses days and stage names, not old real-time units")
	m._set_tool("danlu")
	var caskets: int = w.casket_count()
	m._on_left_click_tile(Defs.XUANYIN_FIELD_ORIGIN)
	m._set_tool("")
	_check(not w.has_building_kind("danlu") and w.casket_count() == caskets and hud._toast.text == foundation_hint, "real placement tool click on fog neither builds nor spends and reports the blocked domain")
	m.selected = w.building_at(Defs.LINGYAN_B_ORIGIN)
	m._refresh_hud()
	_check(hud._status_label.text == Loc.t("hud.desc.lingyan_b_sleeping") and hud._status_label.text.contains("墨雾封存"), "sleeping second eye reports that it is waiting for foundation and the outer reveal")
	m.selected = null
	m._refresh_hud()
	var room_spot: Vector2i = _empty_spot(w, START, 2)
	m._set_tool("xiulian")
	m._on_left_click_tile(room_spot)
	m._set_tool("")
	var room = w.building_at(room_spot)
	_check(room != null and room.kind == "xiulian" and w.assign_disciple(0, room), "real HUD tool builds and staffs a cultivation room inside opening domain")
	var d = w.disciples[0]
	d.cultivation = int(Defs.cultivation_rule(0)["cap"])
	hud._toast.text = ""
	w.drain_events()
	w.step_tick()
	_check(d.phase == "breaking" and w.skip_breakthrough(0), "real HUD fixture settles first foundation breakthrough")
	m._drain_events()
	var expected_toast: String = Loc.tf("toast.first_unlock", [w.disciple_name_at(0)])
	_check(hud._toast.text == expected_toast, "first-unlock receipt replaces the generic settlement on top")
	_check(expected_toast.contains(w.disciple_name_at(0)) and expected_toast.contains("20×20") and expected_toast.contains("40×32") and expected_toast.contains("灵泉"), "foundation receipt names founder, both extents and newly shown resources")
	var opening_px := Rect2(22 * 16, 14 * 16, 20 * 16, 20 * 16)
	var mid_px := Rect2(12 * 16, 8 * 16, 40 * 16, 32 * 16)
	_check(m.view._fog_transition.size() == 4 and m.view._fog_transition["from"] == opening_px and m.view._fog_transition["to"] == mid_px, "GameView records the opening-to-foundation reveal for the outside shimmer")
	_check(is_zero_approx(float(m.view._fog_transition["age"])) and m.view._current_fog_rect() == mid_px, "foundation ring is fully clear in the fog mask on the very first frame")
	m.view._process(1.0)
	var during_reveal: Rect2 = m.view._current_fog_rect()
	_check(m.view._fog_transition.size() == 4 and during_reveal == mid_px and m.view._fog_progress() > 0.0 and m.view._fog_progress() < 1.0, "real elapsed time animates only the outside wave while the entire newly opened ring stays uncovered")
	tree.paused = true
	var frozen_age: float = float(m.view._fog_transition["age"])
	m.view._process(1.5)
	tree.paused = false
	_check(is_equal_approx(float(m.view._fog_transition["age"]), frozen_age) and m.view._current_fog_rect() == mid_px, "paused game freezes the wave and never restores fog over open land")
	m.view._process(2.2)
	_check(m.view._fog_transition.is_empty() and m.view._current_fog_rect() == mid_px and w.realm_fog_rect() == MID, "visual wave finishes and removes itself while the mask stays aligned to simulation visibility")
	_check(w.elapsed_ticks == 1, "render-only transition does not advance game calendar ticks")
	m._on_left_click_tile(Defs.XUANYIN_FIELD_ORIGIN)
	m._refresh_hud()
	var desc: String = "%s\n%s" % [hud._status_label.text, hud._detail_label.text]
	_check(m.selected != null and m.selected.kind == "xuanyin_field" and not desc.contains("墨雾封存") and desc.contains("玄阴参"), "revealed Xuanyin can be selected normally with production details")
	m._on_left_click_tile(Defs.LINGYAN_B_ORIGIN)
	m._refresh_hud()
	_check(m.selected != null and m.selected.kind == "lingyan_b" and hud._status_label.text != Loc.t("hud.desc.lingyan_b_sleeping"), "revealed second eye leaves sleeping status")
	m._on_left_click_tile(Defs.VEIN_ORIGIN)
	m._refresh_hud()
	_check(m.selected != null and m.selected.kind == "quanyan" and not w.is_building_locked(m.selected), "spirit spring appears and is operable at foundation without awakening immediately")
	m._on_left_click_tile(fog_spot)
	var jindan_hint: String = Loc.t("toast.realm_fog.locked_jindan")
	_check(m.selected == null and hud._toast.text == jindan_hint and jindan_hint.contains("40×32") and jindan_hint.contains("64×48") and jindan_hint.contains("金丹"), "after foundation the outer fog explains the remaining Golden Core condition")
	_check(w.assign_disciple(0, room), "founder can re-enter room for core formation")
	room.input_buf["ningjin_dan"] = 1
	d.cultivation = int(Defs.cultivation_rule(1)["cap"])
	w.drain_events()
	w.step_tick()
	_check(d.phase == "breaking" and w.skip_breakthrough(0), "real HUD fixture settles Golden Core with a real pill")
	m._drain_events()
	var expected_jindan: String = Loc.tf("toast.jindan_reached_expanded", [w.disciple_name_at(0)])
	_check(hud._toast.text == expected_jindan and expected_jindan.contains("40×32") and expected_jindan.contains("64×48") and expected_jindan.contains("外环"), "Golden Core receipt replaces ordinary toast with founder, previous range and full outer land")
	var whole_px := Rect2(0, 0, 64 * 16, 48 * 16)
	_check(m.view._fog_transition.size() == 4 and m.view._fog_transition["from"] == mid_px and m.view._fog_transition["to"] == whole_px and m.view._current_fog_rect() == whole_px, "Golden Core exposes the full outer land immediately while reserving its wave for the fogged side")
	m.view._process(1.2)
	var outer_moving: Rect2 = m.view._current_fog_rect()
	_check(outer_moving == whole_px and m.view._fog_progress() > 0.0 and m.view._fog_progress() < 1.0, "Golden Core overlay animation never re-covers the newly available outer ring")
	m.view._process(2.0)
	_check(m.view._fog_transition.is_empty() and w.realm_fog_rect() == WHOLE and m.view._fog_painter != null and m.view._fog_painter.get_script() != null, "Golden Core reveal finishes into clear whole-world drawing with dedicated painter available")
	m._on_left_click_tile(fog_spot)
	_check(m.selected == null and not w.is_realm_fogged(fog_spot), "former fog cell is normal selectable map space once the full realm is open")
	_cleanup_fixture()
	m.queue_free()
	await tree.process_frame
