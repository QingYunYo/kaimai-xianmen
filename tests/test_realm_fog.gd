extends RefCounted
## 0.34 墨色境界雾：起始原位封存、不可占用、首破原位显形、旧档迁移与真实 HUD 回执。

const SimWorld := preload("res://scripts/sim/sim_world.gd")
const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")

const TEST_DIR := "res://_tmp/m2_test_realm_fog"
const SETTINGS_PATH := "res://_tmp/m2_test_realm_fog_settings.json"

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _origin_of(kind: String) -> Vector2i:
	match kind:
		"lingyan_b": return Defs.LINGYAN_B_ORIGIN
		"xuanyin_field": return Defs.XUANYIN_FIELD_ORIGIN
		_:
			_check(kind == "zixia_field", "test asks for a known fog kind")
			return Defs.ZIXIA_FIELD_ORIGIN


func _site_for(w, kind: String) -> Dictionary:
	for site in w.realm_fog_sites():
		if str(site["kind"]) == kind:
			return site
	return {}


func _remove_file(abs_path: String) -> void:
	if FileAccess.file_exists(abs_path):
		DirAccess.remove_absolute(abs_path)


func _cleanup_fixture() -> void:
	for slot in SaveSystem.ALL_SLOTS:
		_remove_file(ProjectSettings.globalize_path(SaveSystem.slot_path(TEST_DIR, slot)))
	_remove_file(ProjectSettings.globalize_path(SETTINGS_PATH))
	var dir_abs: String = ProjectSettings.globalize_path(TEST_DIR)
	if DirAccess.dir_exists_absolute(dir_abs) and DirAccess.get_files_at(dir_abs).is_empty() and DirAccess.get_directories_at(dir_abs).is_empty():
		DirAccess.remove_absolute(dir_abs)


func run_all(tree: SceneTree) -> int:
	_test_opening_seals()
	_test_legacy_migration()
	_test_first_breakthrough_reveal()
	_test_fog_schema_guards()
	await _test_main_feedback(tree)
	return failed


func _test_opening_seals() -> void:
	var w = SimWorld.new()
	_check(SimWorld.SAVE_SCHEMA == 10 and not w.sect_first_breakthrough_done, "schema 10 opening is before first breakthrough")
	var kinds: Array = []
	for b in w.buildings:
		kinds.append(b.kind)
	_check(kinds == ["lingyan_a", "lingyan_b", "quanyan", "qingya_field", "chiyang_field"], "only existing landmarks and locked second eye are physical entities")
	_check(w.sealed_fields.size() == 2, "two hidden rare fields are reserved separately from the existing locked second eye")
	var sites: Array = w.realm_fog_sites()
	_check(sites.size() == 3, "three fog sites are returned for rendering")
	for i in Defs.REALM_FOG_KINDS.size():
		var kind: String = Defs.REALM_FOG_KINDS[i]
		var origin: Vector2i = _origin_of(kind)
		var site: Dictionary = _site_for(w, kind)
		_check(not site.is_empty() and Vector2i(site["origin"]) == origin, "%s fog stays at its canonical origin" % kind)
		var cells: Array = w.footprint_cells(kind, origin)
		var all_fogged: bool = true
		for cell in cells:
			all_fogged = all_fogged and w.realm_fog_kind_at(cell) == kind
		_check(all_fogged and cells.size() >= 4, "%s entire footprint reports the correct fog kind" % kind)
		var outside: Vector2i = origin + Vector2i(2, 0)
		_check(w.realm_fog_kind_at(outside) == "", "%s fog does not extend beyond the footprint" % kind)
		if kind != "lingyan_b":
			_check(not w.has_building_kind(kind) and not w.can_build(kind), "%s is not a new placement and cannot be manually built" % kind)
			_check(w.place_building(kind, origin) == null and not w.has_building_kind(kind), "%s placement is refused" % kind)
			_check(w.place_building(kind, origin + Vector2i(3, 0)) == null and not w.has_building_kind(kind), "%s cannot be placed outside its reserved site" % kind)
		_check(not w.can_place_belt(origin) and not w.place_belt(origin, Vector2i.RIGHT) and not w.belts.has(origin), "%s refuses belts on fog" % kind)
		_check(not w.can_place_building("danlu", origin) and w.place_building("danlu", origin) == null and w.casket_count() == 6, "%s blocks construction without charging a casket" % kind)
		var interior = w.building_at(origin + Vector2i(1, 1))
		_check(not w.can_place_building("danlu", origin + Vector2i(1, 1)) and (interior != null if kind == "lingyan_b" else interior == null), "%s blocks construction on every interior fog tile" % kind)
		_check(w.can_build("danlu") and w.can_place_building("danlu", Vector2i(20, 24)), "controls: normal empty tile remains buildable")
	_check(w.is_building_locked(w.building_at(Defs.LINGYAN_B_ORIGIN)), "second eye keeps its first-breakthrough lock")
	for i in 35:
		w.step_tick()
	_check(int(w.stats.get("xuanyin_shen", 0)) == 0 and int(w.stats.get("zixia_zhi", 0)) == 0, "sealed rare fields yield nothing while fog remains")
	var eye_b = w.building_at(Defs.LINGYAN_B_ORIGIN)
	_check(eye_b != null and int(eye_b.progress_ticks) == 0 and int(eye_b.output_buf.get("qi", 0)) == 0, "fogged second eye does not charge production")
	_check(w.place_building("danlu", Vector2i(21, 24)) != null and w.casket_count() == 5, "ordinary construction still works beside sealed sites")


func _test_legacy_migration() -> void:
	var old_w = SimWorld.new()
	var raw: Dictionary = old_w.to_save_dict()
	raw["schema"] = 9
	raw.erase("sealed_fields")
	var legacy_belt: Vector2i = Defs.XUANYIN_FIELD_ORIGIN
	raw["belts"].append({"cell": [legacy_belt.x, legacy_belt.y], "dir": [1, 0], "item": "", "steps": 0, "bonus_units": 0})
	var w = SimWorld.new()
	_check(w.restore_from_save_dict(raw) and w.belts.has(legacy_belt), "legacy save with a belt on a future site still loads without deleting anything")
	var moved: Vector2i = Vector2i(_site_for(w, "xuanyin_field").get("origin", Vector2i(-1, -1)))
	_check(w.sealed_fields.size() == 2 and moved != legacy_belt and w.belts.has(legacy_belt), "occupied canonical site relocates only the fog reservation for migration")
	_check(w.realm_fog_kind_at(legacy_belt) == "" and w.realm_fog_kind_at(moved) == "xuanyin_field", "migrated fog protects its new reservation, never the occupied legacy belt")
	var saved: Dictionary = w.to_save_dict()
	_check(int(saved["schema"]) == 10 and saved["sealed_fields"].size() == 2, "migrated save serializes as schema 10 with both reserved rare fields")
	var loaded = SimWorld.new()
	_check(loaded.restore_from_save_dict(saved) and loaded.sealed_fields["xuanyin_field"] == moved and loaded.belts.has(legacy_belt), "migrated reservation and legacy belt survive a second load")
	# 旧局已经首破：实体药圃保留原坐标，不需要补雾或重新迁移。
	var cleared = SimWorld.new()
	var room = cleared.place_building("xiulian", Vector2i(20, 24))
	cleared.assign_disciple(0, room)
	cleared.disciples[0].cultivation = 100
	cleared.step_tick()
	_check(cleared.skip_breakthrough(0), "fixture settles its first breakthrough")
	var modern: Dictionary = cleared.to_save_dict()
	modern["schema"] = 9
	modern.erase("sealed_fields")
	var old_done = SimWorld.new()
	_check(old_done.restore_from_save_dict(modern) and old_done.sect_first_breakthrough_done, "schema 9 after first breakthrough still loads")
	_check(old_done.realm_fog_sites().is_empty() and old_done.has_building_kind("xuanyin_field") and old_done.building_at(Defs.XUANYIN_FIELD_ORIGIN) != null, "old post-breakthrough save keeps revealed fields at their original homes with no fog")
	var upgraded: Dictionary = old_done.to_save_dict()
	_check(int(upgraded["schema"]) == 10 and upgraded["sealed_fields"].is_empty(), "revealed legacy world upgrades with an explicit empty fog list")


func _test_first_breakthrough_reveal() -> void:
	var w = SimWorld.new()
	var room = w.place_building("xiulian", Vector2i(20, 24))
	_check(room != null and w.assign_disciple(0, room), "cultivation room can be built outside fog")
	var d = w.disciples[0]
	d.cultivation = int(Defs.cultivation_rule(0)["cap"])
	w.drain_events()
	w.step_tick()
	_check(d.phase == "breaking" and not w.sect_first_breakthrough_done, "first disciple enters breakthrough while the three sites are still sealed")
	var raw_mid: Dictionary = w.to_save_dict()
	_check(int(raw_mid["schema"]) == 10 and raw_mid["sealed_fields"].size() == 2, "mid-breakthrough save keeps both reserved rare fields")
	var mid = SimWorld.new()
	_check(mid.restore_from_save_dict(raw_mid) and mid.sealed_fields.size() == 2 and mid.realm_fog_sites().size() == 3, "loading mid-breakthrough preserves the two reservations and the still-locked eye fog")
	w.drain_events()
	_check(w.skip_breakthrough(0) and w.sect_first_breakthrough_done, "first breakthrough settles")
	_check(w.realm_fog_sites().is_empty() and w.sealed_fields.is_empty(), "settling the first breakthrough clears every fog site")
	var events: Array = w.drain_events()
	var cleared: Array = []
	for ev in events:
		if str(ev["type"]) == "realm_fog_cleared":
			cleared.append(ev)
	_check(cleared.size() == 1 and cleared[0]["sites"].size() == 3 and cleared[0]["disciple"] == d, "exactly one clear event carries the three original site descriptors")
	for kind in Defs.REALM_FOG_KINDS:
		var origin: Vector2i = _origin_of(kind)
		var b = w.building_at(origin)
		_check(b != null and b.kind == kind and b.origin == origin, "%s becomes a real building at its original position" % kind)
		_check(w.realm_fog_kind_at(origin) == "" and w.realm_fog_kind_at(origin + Vector2i(1, 1)) == "", "%s tiles are released after the reveal" % kind)
		_check(w.place_building(kind, origin) == null and w.place_building(kind, origin + Vector2i(3, 0)) == null, "%s remains unique and cannot be duplicated after reveal" % kind)
	var before_count: int = w.buildings.size()
	var probe: Vector2i = Defs.ZIXIA_FIELD_ORIGIN + Vector2i(2, 0)
	_check(not w.occupied.has(probe) and w.can_place_belt(probe) and w.place_belt(probe, Vector2i.RIGHT), "neighbour tile next to newly revealed garden accepts belts")
	_check(w.buildings.size() == before_count, "revealed fields did not consume caskets or add extra buildings")
	_check(w.casket_count() == 11, "first breakthrough casket reward still settles once")
	var later_events: bool = false
	for _i in 10:
		w.step_tick()
		for ev in w.drain_events():
			if str(ev["type"]) == "realm_fog_cleared":
				later_events = true
	_check(not later_events and w.realm_fog_sites().is_empty(), "later ticks never replay the fog-clear event")
	var saved: Dictionary = w.to_save_dict()
	var loaded = SimWorld.new()
	_check(loaded.restore_from_save_dict(saved) and loaded.realm_fog_sites().is_empty() and loaded.sealed_fields.is_empty(), "cleared schema 10 state round-trips explicitly")
	_check(loaded.has_building_kind("xuanyin_field") and loaded.has_building_kind("zixia_field") and loaded.building_at(Defs.XUANYIN_FIELD_ORIGIN).origin == Defs.XUANYIN_FIELD_ORIGIN, "loaded revealed gardens keep canonical positions and identities")


func _migrated_raw() -> Dictionary:
	var w = SimWorld.new()
	var raw: Dictionary = w.to_save_dict()
	raw["schema"] = 9
	raw.erase("sealed_fields")
	return raw


func _test_fog_schema_guards() -> void:
	var missing: Dictionary = _migrated_raw()
	var w = SimWorld.new()
	_check(w.restore_from_save_dict(missing), "control legacy payload restores")
	var malformed: Array = []
	var absent: Dictionary = _migrated_raw()
	absent["schema"] = 10
	malformed.append([absent, "schema 10 requires sealed_fields"])
	var unknown: Dictionary = _migrated_raw()
	unknown["schema"] = 10
	unknown["sealed_fields"] = [{"kind": "wuxing_field", "origin": [12, 12]}]
	malformed.append([unknown, "unknown fog kind is refused"])
	var dup: Dictionary = _migrated_raw()
	dup["schema"] = 10
	dup["sealed_fields"] = [{"kind": "xuanyin_field", "origin": [26, 16]}, {"kind": "xuanyin_field", "origin": [24, 18]}]
	malformed.append([dup, "duplicate fog kind is refused"])
	var bad_coord: Dictionary = _migrated_raw()
	bad_coord["schema"] = 10
	bad_coord["sealed_fields"] = [{"kind": "xuanyin_field", "origin": [26.5, 16]}]
	malformed.append([bad_coord, "non-integral fog coordinate is refused"])
	var out_of_bounds: Dictionary = _migrated_raw()
	out_of_bounds["schema"] = 10
	out_of_bounds["sealed_fields"] = [{"kind": "xuanyin_field", "origin": [-1, 16]}, {"kind": "zixia_field", "origin": [25, 28]}]
	malformed.append([out_of_bounds, "out-of-bounds fog reservation is refused"])
	for entry in malformed:
		var candidate = SimWorld.new()
		_check(not candidate.restore_from_save_dict(entry[0]), str(entry[1]))


func _test_main_feedback(tree: SceneTree) -> void:
	_cleanup_fixture()
	Loc.reset_missing()
	var m = MainScript.new()
	m.save_dir_override = TEST_DIR
	m.settings_path_override = SETTINGS_PATH
	tree.root.add_child(m)
	_check(m.start_new_game(false), "real Main starts isolated new game")
	m.set_process(false)
	m.view.set_process(false)
	var w = m.world
	var hud = m.hud
	for kind in Defs.REALM_FOG_KINDS:
		var origin: Vector2i = _origin_of(kind)
		m.selected = null
		m._on_left_click_tile(origin)
		_check(m.selected == null and hud._toast.text == Loc.t("toast.landmark_locked.realm_fog"), "%s click explains fog and selects nothing" % kind)
		_check(hud._toast.text.contains("不可占用") and hud._toast.text.contains("筑基成功"), "%s fog message states restriction and unlock condition" % kind)
	_check(not hud._toast.text.contains("下一息") and not hud._toast.text.contains("秒"), "fog feedback uses established days, not old real-time units")
	m._set_tool("danlu")
	m._on_left_click_tile(Defs.ZIXIA_FIELD_ORIGIN)
	m._set_tool("")
	_check(not w.has_building_kind("danlu") and w.casket_count() == 6, "placement click on fog neither builds nor spends")
	m.selected = w.building_at(Defs.XUANYIN_FIELD_ORIGIN)
	m._on_left_click_tile(Defs.XUANYIN_FIELD_ORIGIN)
	_check(m.selected == null and hud._toast.text.contains("墨雾封存"), "fog tiles hide any underlying reference and reject selection")
	m.selected = w.building_at(Defs.LINGYAN_B_ORIGIN)
	m._refresh_hud()
	_check(hud._status_label.text == Loc.t("hud.desc.lingyan_b_sleeping") and hud._status_label.text.contains("墨雾封存"), "inspecting the second eye reports that it is sealed")
	m.selected = null
	m._refresh_hud()
	var room = w.place_building("xiulian", Vector2i(20, 24))
	w.assign_disciple(0, room)
	var d = w.disciples[0]
	d.cultivation = 100
	hud._toast.text = ""
	w.drain_events()
	w.step_tick()
	_check(d.phase == "breaking" and w.skip_breakthrough(0), "real HUD fixture settles first breakthrough")
	m._drain_events()
	var expected_toast: String = Loc.tf("toast.first_unlock", [w.disciple_name_at(0)])
	_check(hud._toast.text == expected_toast, "first-unlock receipt replaces the generic settlement on top")
	_check(expected_toast.contains(w.disciple_name_at(0)) and expected_toast.contains("墨雾散尽") and expected_toast.contains("原位显现"), "receipt names the disciple and states original-position reveal")
	_check(m.view._fog_dissolves.size() == 3, "GameView starts three visual fog-clear effects")
	var all_started: bool = true
	for kind in Defs.REALM_FOG_KINDS:
		all_started = all_started and m.view._fog_dissolves.has(kind) and is_zero_approx(float(m.view._fog_dissolves[kind]["age"]))
	_check(all_started, "every dissolve effect starts at age zero")
	m.view._process(1.0)
	_check(m.view._fog_dissolves.size() == 3 and float(m.view._fog_dissolves["lingyan_b"]["age"]) >= 0.99, "fog ghosts persist during the dissolve")
	m.view._process(2.2)
	_check(m.view._fog_dissolves.is_empty() and w.realm_fog_sites().is_empty(), "dissolve effects finish without restoring the sealed state")
	m._refresh_hud()
	m.selected = w.building_at(Defs.XUANYIN_FIELD_ORIGIN)
	m._refresh_hud()
	var desc: String = "%s\n%s" % [hud._status_label.text, hud._detail_label.text]
	_check(not desc.contains("墨雾封存") and desc.contains("玄阴参"), "revealed garden is inspectable with its new production details")
	m.selected = w.building_at(Defs.LINGYAN_B_ORIGIN)
	m._refresh_hud()
	_check(hud._status_label.text != Loc.t("hud.desc.lingyan_b_sleeping"), "revealed second eye leaves the sleeping status")
	_check(m.view._fog_painter != null and m.view._fog_painter.LOCK_ROWS.size() == 7, "dedicated fog painter stays available for static and dissolve drawing")
	_cleanup_fixture()
	m.queue_free()
	await tree.process_frame
