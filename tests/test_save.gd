extends RefCounted
## M2-A 存档回归：全新格式版本往返完整，旧档明确拒绝；所有夹具仅写入 _tmp/m2_test_saves。

const SaveSystem := preload("res://scripts/app/save_system.gd")
const WorldScript := preload("res://scripts/sim/sim_world.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")

const TEST_DIR := "res://_tmp/m2_test_saves"

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _abs_dir() -> String:
	var abs_path: String = ProjectSettings.globalize_path(TEST_DIR)
	if not abs_path.replace("\\", "/").ends_with("_tmp/m2_test_saves"):
		push_error("refusing to clean unexpected test directory: " + abs_path)
		return ""
	return abs_path


func _reset_dir() -> void:
	var abs_path: String = _abs_dir()
	if abs_path == "":
		return
	var mk: int = DirAccess.make_dir_recursive_absolute(abs_path)
	if mk != OK and not DirAccess.dir_exists_absolute(abs_path):
		return
	var d := DirAccess.open(abs_path)
	if d == null:
		return
	d.list_dir_begin()
	var name: String = d.get_next()
	while name != "":
		if not d.current_is_dir():
			DirAccess.remove_absolute(abs_path.path_join(name))
		name = d.get_next()
	d.list_dir_end()


func _write_raw(slot: String, text: String) -> void:
	var abs_path: String = _abs_dir()
	DirAccess.make_dir_recursive_absolute(abs_path)
	var f := FileAccess.open(abs_path.path_join(slot + ".json"), FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()


func run_all(_tree: SceneTree) -> int:
	_reset_dir()
	_test_roundtrip_rich_world()
	_test_slots_and_metadata()
	_test_m3_persistence()
	_test_wendao_persistence()
	_test_wendao_legacy_refund_migration()
	_test_rejections()
	_test_isolated_resolution()
	_reset_dir()
	return failed


func _make_rich_world():
	var w = WorldScript.new()
	_check(w.place_building("julingzhen", Vector2i(30, 22)) != null, "fixture: 聚灵阵 placed")
	_check(w.place_building("danlu", Vector2i(28, 22)) != null, "fixture: 丹炉 placed")
	_check(w.place_building("xiulian", Vector2i(28, 24)) != null, "fixture: 修炼室 placed")
	_check(w.place_belt(Vector2i(30, 21), Vector2i.RIGHT), "fixture: outlet belt placed")
	_check(w.place_belt(Vector2i(31, 21), Vector2i.RIGHT), "fixture: middle belt placed")
	_check(w.place_belt(Vector2i(32, 21), Vector2i.DOWN), "fixture: turning belt placed")
	_check(w.place_belt(Vector2i(32, 22), Vector2i.DOWN), "fixture: downward belt placed")
	var room = w.building_at(Vector2i(28, 24))
	_check(w.assign_disciple(0, room), "fixture: first disciple assigned")
	for i in range(46):
		w.step_tick()
		w.drain_events()
	# The room is mid-dose: this state must survive even without a pill belt in this fixture.
	var active = w.disciples[0]
	active.cultivation = 30
	active.buffer_level = 3
	active.progress_ticks = 4
	active.phase = "serving"
	active.assigned_room = room
	room.occupant = 0
	room.crafting = true
	# A deliberate mid-run snapshot, including both persistent rewards and pending cards.
	w.sect_first_breakthrough_done = true
	w.sect_first_reserved = false
	_set_caskets(w, 12)
	w.zhuji_stock = 0
	w._unlock_m3_fields()
	w.vein_progress = 7
	w.vein_awake = false
	w.stats["second_breakthroughs"] = 1
	w.stats["zhuji_dan_crafted"] = 2
	w.stats["qingya_cao"] = 3
	w.stats["chiyang_hua"] = 1
	w.acknowledge_card("")
	w.pending_cards.append({"id": "honor:second:1", "type": "second_breakthrough", "disciple": 1, "honor_id": "shuangbi"})
	w._sync_guides()
	w.drain_events()
	return w


func _same(a: Variant, b: Variant, where: String, errs: Array) -> void:
	if typeof(a) == TYPE_DICTIONARY and typeof(b) == TYPE_DICTIONARY:
		for k in a.keys():
			if not b.has(k):
				errs.append("%s.%s missing" % [where, str(k)])
				continue
			_same(a[k], b[k], "%s.%s" % [where, str(k)], errs)
		for k in b.keys():
			if not a.has(k):
				errs.append("%s.%s unexpected" % [where, str(k)])
	elif typeof(a) == TYPE_ARRAY and typeof(b) == TYPE_ARRAY:
		if a.size() != b.size():
			errs.append("%s size %d != %d" % [where, a.size(), b.size()])
		else:
			for i in range(a.size()):
				_same(a[i], b[i], "%s[%d]" % [where, i], errs)
	elif (typeof(a) == TYPE_FLOAT or typeof(a) == TYPE_INT) and (typeof(b) == TYPE_FLOAT or typeof(b) == TYPE_INT):
		if absf(float(a) - float(b)) > 0.000001:
			errs.append("%s %s != %s" % [where, str(a), str(b)])
	elif a != b:
		errs.append("%s %s != %s" % [where, str(a), str(b)])


func _test_roundtrip_rich_world() -> void:
	var w = _make_rich_world()
	var before: Dictionary = w.to_save_dict()
	var res: Dictionary = SaveSystem.save_world(TEST_DIR, "manual_2", w, 1797682624)
	_check(bool(res.get("ok", false)), "rich world saves to manual_2: " + str(res.get("error", "")))
	_check(str(res.get("path", "")).begins_with(TEST_DIR + "/manual_2"), "save goes only to injected test directory")
	var meta: Dictionary = res.get("meta", {})
	_check(str(meta.get("slot", "")) == "manual_2" and str(meta.get("kind", "")) == "manual", "manual slot metadata")
	_check(int(meta.get("saved_at", 0)) == 1797682624 and not str(meta.get("saved_at_text", "")).is_empty(), "save timestamp stored and formatted")
	_check(int(meta.get("tick", -1)) == int(w.elapsed_ticks) and int(meta.get("play_days", -1)) == int(w.elapsed_days()), "meta tick and elapsed game days match world")
	_check(int(meta.get("buildings", 0)) == w.buildings.size(), "meta counts buildings")
	var info: Dictionary = SaveSystem.read_slot(TEST_DIR, "manual_2")
	_check(bool(info.get("ok", false)), "saved manual_2 validates: " + str(info.get("error", "")))
	var loaded: Dictionary = SaveSystem.load_world(TEST_DIR, "manual_2")
	_check(bool(loaded.get("ok", false)), "saved manual_2 restores")
	var r = loaded.get("world")
	if r == null:
		return
	var after: Dictionary = r.to_save_dict()
	var errs: Array = []
	_same(before, after, "world", errs)
	_check(errs.is_empty(), "roundtrip preserves every serialized field: %s" % str(errs.slice(0, 6)))
	_check(int(r.elapsed_ticks) == int(w.elapsed_ticks) and int(r.casket_count()) == 12, "elapsed ticks and granted caskets restored")
	_check(int(r.zhuji_stock) == 0 and r.sect_first_breakthrough_done and not r.sect_first_reserved, "first breakthrough flags and pill spent state restored")
	_check(str(r.disciples[0].phase) == "serving" and r.disciples[0].assigned_room != null, "disciple serving phase and room link restored")
	var room = r.disciples[0].assigned_room
	_check(room != null and r.building_at(Vector2i(28, 24)) == room and int(room.occupant) == 0, "restored cultivation room owns occupant")
	_check(int(r.stats["second_breakthroughs"]) == 1 and int(r.stats["zhuji_dan_crafted"]) == 2, "milestone and honor evidence persisted")
	_check(r.pending_cards.size() == 1 and str(r.pending_cards[0]["id"]) == "honor:second:1", "pending honor card survives save")
	_check(r.vein_progress == 7 and not r.vein_awake and r.zhuji_stock == 0, "vein progress persists")
	_check(SaveSystem.read_slot(TEST_DIR, "manual_2")["world"].has("schema"), "read_slot returns a schema-tagged world snapshot")
	_check(int(info["world"]["schema"]) == WorldScript.SAVE_SCHEMA and WorldScript.SAVE_SCHEMA == 15, "world schema matches current definition 15")
	_check(before.has("realm_fog_revealed") and before["realm_fog_revealed"] == [12, 8, 40, 32] and not before.has("sealed_fields") and not after.has("sealed_fields"),
		"schema 11 roundtrip stores realm_fog_revealed rectangle without site-only sealed_fields")
	_check(r.acknowledge_card("honor:second:1") and r.pending_cards.is_empty(), "restored pending card can be acknowledged")
	_check(w.pending_cards.size() == 1, "loading does not mutate the saved original world")
	# Restored world must remain simulatable, and an answered card must stay answered.
	for i in range(3):
		r.step_tick()
	r.drain_events()
	_check(r.elapsed_ticks == w.elapsed_ticks + 3, "restored world advances normally")
	_check(bool(SaveSystem.save_world(TEST_DIR, "auto", r, 1797682700).get("ok", false)), "restored world saves to auto")
	var third: Dictionary = SaveSystem.load_world(TEST_DIR, "auto")
	_check(bool(third.get("ok", false)) and third["world"].pending_cards.is_empty(), "acknowledged card stays gone after another roundtrip")


func _test_slots_and_metadata() -> void:
	var w = WorldScript.new()
	var res: Dictionary = SaveSystem.save_world(TEST_DIR, "auto", w, 1797683000)
	_check(bool(res.get("ok", false)) and str(res["meta"]["kind"]) == "auto", "auto save uses auto kind")
	var slots: Array = SaveSystem.list_slots(TEST_DIR)
	_check(slots.size() == 4, "one auto and three manual slots are listed")
	var status: Dictionary = {}
	for row in slots:
		status[str(row["slot"])] = row
	_check(bool(status["auto"]["ok"]) and str(status["manual_1"]["error"]) == "save:empty", "fresh isolate lists auto valid and manual_1 empty")
	_check(bool(status["manual_2"]["ok"]), "existing manual_2 fixture remains valid before reset")
	_check(SaveSystem.delete_slot(TEST_DIR, "auto") and SaveSystem.read_slot(TEST_DIR, "auto")["empty"], "deleting a slot leaves it empty")
	_check(not SaveSystem.delete_slot(TEST_DIR, "not_a_slot"), "unknown slot cannot be deleted")
	_check(not bool(SaveSystem.save_world(TEST_DIR, "not_a_slot", w).get("ok", true)), "unknown slot cannot be saved")
	_check(not bool(SaveSystem.save_world(TEST_DIR, "manual_1", null).get("ok", true)), "missing world is rejected")


func _test_rejections() -> void:
	_reset_dir()
	var w = WorldScript.new()
	var valid: Dictionary = SaveSystem.save_world(TEST_DIR, "manual_1", w, 1797683100)
	_check(bool(valid.get("ok", false)), "valid fixture saved")
	var raw: String = FileAccess.get_file_as_string(ProjectSettings.globalize_path(SaveSystem.slot_path(TEST_DIR, "manual_1")))
	var parsed: Dictionary = JSON.parse_string(raw)
	_write_raw("auto", "")
	_write_raw("manual_2", "{ broken json")
	var foreign_doc: Dictionary = parsed.duplicate(true)
	foreign_doc["meta"]["slot"] = "manual_1"
	_write_raw("manual_3", JSON.stringify(foreign_doc))
	var empty_doc: Dictionary = parsed.duplicate(true)
	empty_doc["format"] = "something_else"
	_check(str(SaveSystem.read_slot(TEST_DIR, "auto")["error"]) == "save:corrupt", "empty file is corrupt")
	_check(str(SaveSystem.read_slot(TEST_DIR, "manual_2")["error"]) == "save:corrupt", "malformed JSON is corrupt")
	var foreign_result: Dictionary = SaveSystem.read_slot(TEST_DIR, "manual_3")
	_check(str(foreign_result["error"]) == "save:corrupt", "foreign slot metadata is corrupt: " + str(foreign_result))
	_write_raw("auto", JSON.stringify(empty_doc))
	_check(str(SaveSystem.read_slot(TEST_DIR, "auto")["error"]) == "save:corrupt", "unknown format is corrupt")
	var legacy: Dictionary = parsed.duplicate(true)
	legacy["format_version"] = 1
	_write_raw("auto", JSON.stringify(legacy))
	var old_res: Dictionary = SaveSystem.read_slot(TEST_DIR, "auto")
	_check(str(old_res.get("error", "")) == "save:unsupported_version", "version 1 save is explicitly unsupported, not migrated")
	_check(SaveSystem.load_world(TEST_DIR, "auto").get("world") == null, "load_world refuses M1 saves without returning a world")
	var schema_old: Dictionary = parsed.duplicate(true)
	schema_old["world"]["schema"] = 1
	_write_raw("auto", JSON.stringify(schema_old))
	_check(str(SaveSystem.read_slot(TEST_DIR, "auto")["error"]) == "save:corrupt", "current wrapper with old world schema is rejected")
	var missing: Dictionary = parsed.duplicate(true)
	missing.erase("world")
	_write_raw("auto", JSON.stringify(missing))
	_check(str(SaveSystem.read_slot(TEST_DIR, "auto")["error"]) == "save:corrupt", "missing world object is corrupt")
	var no_meta: Dictionary = parsed.duplicate(true)
	no_meta["meta"] = []
	_write_raw("auto", JSON.stringify(no_meta))
	_check(str(SaveSystem.read_slot(TEST_DIR, "auto")["error"]) == "save:corrupt", "malformed meta is corrupt")
	var bad_world: Dictionary = parsed.duplicate(true)
	bad_world["world"]["caskets"] = -10
	_write_raw("auto", JSON.stringify(bad_world))
	_check(str(SaveSystem.read_slot(TEST_DIR, "auto")["error"]) == "save:corrupt", "world domain validation rejects negative caskets")
	# Valid manual_1 survived all negative probes; no corrupt write ever replaced it.
	_check(bool(SaveSystem.read_slot(TEST_DIR, "manual_1")["ok"]), "valid slot stays valid while neighbors are corrupt")


func _test_isolated_resolution() -> void:
	_reset_dir()
	var w = WorldScript.new()
	SaveSystem.save_world(TEST_DIR, "auto", w, 1797683200)
	var probe: Dictionary = SaveSystem.probe_dir(TEST_DIR)
	_check(bool(probe.get("ok", false)), "injected test dir is writable")
	var resolved: Dictionary = SaveSystem.resolve_dir([TEST_DIR, "res://_local_saves"])
	_check(str(resolved.get("dir", "")) == TEST_DIR and bool(resolved.get("has_saves", false)), "resolver prefers isolated dir with valid saves and never probes real saves")
	var names: Array = DirAccess.get_files_at(_abs_dir())
	_check(names.size() == 1 and str(names[0]) == "auto.json", "no temp or probe files leak into save dir: %s" % str(names))


func _wrap_fixture(world_data: Dictionary, slot: String) -> Dictionary:
	return {
		"format": SaveSystem.FORMAT_NAME, "format_version": SaveSystem.FORMAT_VERSION,
		"meta": {"slot": slot, "kind": SaveSystem.slot_kind(slot)}, "world": world_data,
	}


func _test_m3_persistence() -> void:
	_reset_dir()
	var w = WorldScript.new()
	w.sect_first_breakthrough_done = true
	w.sect_first_reserved = false
	_set_caskets(w, 9)
	w.zhuji_stock = 0
	w.stats["second_breakthroughs"] = 1
	w._unlock_m3_fields()
	var furnace = w.place_building("danlu", Vector2i(28, 22))
	var room = w.place_building("xiulian", Vector2i(28, 24))
	_check(furnace != null and room != null, "M3 存档夹具：丹炉与修炼室放置成功")
	_check(w.set_danlu_recipe(furnace, "ningjin_dan"), "M3 存档夹具：炉选凝金丹方")
	furnace.crafting = true
	furnace.active_recipe_id = "ningjin_dan"
	furnace.progress_ticks = 77
	furnace.input_buf["lingye"] = 3
	furnace.input_buf["chiyang_hua"] = 1
	furnace.input_buf["zixia_zhi"] = 1
	furnace.output_buf["ningjin_dan"] = 1
	w.stats["xuanyin_shen"] = 2
	w.stats["zixia_zhi"] = 1
	w.stats["peiyuan_dan"] = 10
	w.stats["peiyuan_dan_crafted"] = 2
	w.stats["peiyuan_dan_consumed"] = 8
	var d = w.disciples[0]
	d.realm_tier = 1
	d.realm = "zhuji"
	_check(w.assign_disciple(0, room), "M3 存档夹具：筑基弟子已入修炼室")
	d.cultivation = 200
	d.buffer_level = 2
	d.progress_ticks = 41
	d.phase = "serving"
	d.waiting_for_pill = false
	room.crafting = true
	room.input_buf["peiyuan_dan"] = 2
	room.input_buf["ningjin_dan"] = 1
	room.input_buf["juqi_dan"] = 1
	w._sync_guides()
	w.drain_events()
	_check(w.guide_done.has("peiyuan_dan") and not w.guide_done.has("ningjin_dan") and not w.guide_done.has("jindan"), "M3 存档夹具：手札进度处于中间态")
	var before: Dictionary = w.to_save_dict()
	_check(int(before.get("schema", 0)) == WorldScript.SAVE_SCHEMA, "问道台新档使用当前 schema")
	var res: Dictionary = SaveSystem.save_world(TEST_DIR, "manual_3", w, 1797683500)
	_check(bool(res.get("ok", false)), "M3 中间态可写入手动档： " + str(res.get("error", "")))
	var loaded: Dictionary = SaveSystem.load_world(TEST_DIR, "manual_3")
	_check(bool(loaded.get("ok", false)), "M3 中间态可完整读回： " + str(loaded.get("error", "")))
	var r = loaded.get("world")
	if r == null:
		return
	var after: Dictionary = r.to_save_dict()
	var errs: Array = []
	_same(before, after, "world", errs)
	_check(errs.is_empty(), "M3 新字段往返逐项一致：%s" % str(errs.slice(0, 6)))
	var rf = r.building_at(Vector2i(28, 22))
	_check(rf != null and str(rf.recipe_id) == "ningjin_dan" and str(rf.active_recipe_id) == "ningjin_dan", "读档后凝金丹方与在炼产物配方不丢失")
	_check(rf.crafting and int(rf.progress_ticks) == 77 and int(rf.output_buf["ningjin_dan"]) == 1, "读档后凝金丹炉的半程进度与一枚已出炉成品原样恢复")
	_check(int(rf.input_buf["lingye"]) == 3 and int(rf.input_buf["chiyang_hua"]) == 1 and int(rf.input_buf["zixia_zhi"]) == 1 and int(rf.input_buf.get("xuanyin_shen", -1)) == 0, "读档后凝金丹炉的下一炉余料逐味恢复")
	var rr = r.building_at(Vector2i(28, 24))
	var rd = r.disciples[0]
	_check(rr != null and int(rr.occupant) == 0 and rd.assigned_room == rr and rr.crafting, "读档后筑基弟子与修炼室的双向关联保持")
	_check(int(rd.realm_tier) == 1 and str(rd.realm) == "zhuji" and int(rd.cultivation) == 200 and int(rd.buffer_level) == 2 and int(rd.progress_ticks) == 41 and str(rd.phase) == "serving", "读档后筑基修为、药力缓冲、服丹进度与阶段一致")
	_check(int(rr.input_buf["peiyuan_dan"]) == 2 and int(rr.input_buf["ningjin_dan"]) == 1 and int(rr.input_buf["juqi_dan"]) == 1, "读档后室内的培元丹、专用凝金丹槽与遗留聚气丹分别保留")
	_check(int(r.stats["peiyuan_dan_crafted"]) == 2 and int(r.stats["peiyuan_dan_consumed"]) == 8 and int(r.stats["ningjin_dan_crafted"]) == 0 and int(r.stats["ningjin_dan_consumed"]) == 0, "读档后新旧丹药的产量、消耗与未发生次数均准确保存")
	_check(int(r.stats["xuanyin_shen"]) == 2 and int(r.stats["zixia_zhi"]) == 1 and int(r.stats["jindan_breakthroughs"]) == 0, "读档后新灵药库存与结丹计次保持")
	_check(r.guide_done.has("peiyuan_dan") and not r.guide_done.has("peiyuan_cultivation") and not r.guide_done.has("ningjin_dan") and not r.guide_done.has("jindan"), "读档后手札停在已完成培元丹、尚未完成后续进度的位置")
	var rf2 = r.building_at(Defs.XUANYIN_FIELD_ORIGIN)
	var rz2 = r.building_at(Defs.ZIXIA_FIELD_ORIGIN)
	_check(rf2 != null and str(rf2.kind) == "xuanyin_field" and rz2 != null and str(rz2.kind) == "zixia_field", "读档后两处新灵圃保留原地标身份")
	var saved_elapsed: int = int(r.elapsed_ticks)
	for i in range(3):
		r.step_tick()
	r.drain_events()
	_check(int(r.elapsed_ticks) == saved_elapsed + 3 and int(rf.progress_ticks) == 80 and rf.crafting, "读入的凝金丹炉可继续推进而不重头开始")
	_check(int(w.elapsed_ticks) == saved_elapsed and int(w.building_at(Vector2i(28, 22)).progress_ticks) == 77, "读档与续跑不改动保存前的原世界")

	var old = WorldScript.new()
	old.sect_first_breakthrough_done = true
	old.sect_first_reserved = false
	_set_caskets(old, 12)
	old.zhuji_stock = 0
	old.stats["second_breakthroughs"] = 1
	old.stats["zhuji_dan_crafted"] = 2
	old.disciples[0].realm_tier = 1
	old.disciples[0].realm = "zhuji"
	old._sync_guides()
	var old_world: Dictionary = old.to_save_dict()
	old_world["schema"] = 2
	old_world["creation_caskets"] = 12
	var old_buildings: Array = []
	for entry in old_world["buildings"]:
		if not (str(entry.get("kind", "")) in ["xuanyin_field", "zixia_field"]):
			old_buildings.append(entry)
	old_world["buildings"] = old_buildings
	for key in ["xuanyin_shen", "zixia_zhi", "peiyuan_dan", "ningjin_dan", "peiyuan_dan_crafted", "ningjin_dan_crafted", "peiyuan_dan_consumed", "ningjin_dan_consumed", "jindan_breakthroughs"]:
		old_world["stats"].erase(key)
	var old_world_text: String = JSON.stringify(_wrap_fixture(old_world, "manual_3"))
	_write_raw("manual_3", old_world_text)
	var legacy_read: Dictionary = SaveSystem.read_slot(TEST_DIR, "manual_3")
	_check(bool(legacy_read.get("ok", false)), "M2 的 schema 2 真实形态旧档仍可读取：" + str(legacy_read.get("error", "")))
	var migrated: Dictionary = SaveSystem.load_world(TEST_DIR, "manual_3")
	var rw = migrated.get("world")
	_check(rw != null, "M2 旧档迁移返回有效世界")
	if rw == null:
		return
	var mx = rw.building_at(Defs.XUANYIN_FIELD_ORIGIN)
	var mz = rw.building_at(Defs.ZIXIA_FIELD_ORIGIN)
	_check(rw.sect_first_breakthrough_done and rw.casket_count() == 12 and rw.zhuji_stock == 0 and int(rw.stats["second_breakthroughs"]) == 1 and int(rw.stats["zhuji_dan_crafted"]) == 2, "旧档原首破进度、营造匣、荣誉与原有统计不变")
	_check(mx != null and str(mx.kind) == "xuanyin_field" and mz != null and str(mz.kind) == "zixia_field", "旧档首破后读入会补生两处新灵圃")
	_check(mx.origin == Defs.XUANYIN_FIELD_ORIGIN and mz.origin == Defs.ZIXIA_FIELD_ORIGIN and int(rw.buildings.size()) == old_buildings.size() + 2, "补生灵圃使用首选地，不挪动或复制旧地标")
	_check(rw.belts.is_empty() and rw.stats.get("peiyuan_dan_crafted", -1) == 0 and rw.stats.get("ningjin_dan_crafted", -1) == 0 and rw.stats.get("peiyuan_dan_consumed", -1) == 0 and rw.stats.get("ningjin_dan_consumed", -1) == 0 and rw.stats.get("jindan_breakthroughs", -1) == 0, "旧档未发生的新丹药统计补零，不凭空送丹药、灵渠或结丹次数")
	_check(rw.stats.get("xuanyin_shen", -1) == 0 and rw.stats.get("zixia_zhi", -1) == 0 and not rw.guide_done.has("peiyuan_dan") and not rw.guide_done.has("jindan"), "旧档新灵药库存与后续手札从零开始")
	_check(int(rw.disciples[0].realm_tier) == 1 and str(rw.disciples[0].realm) == "zhuji" and int(rw.to_save_dict()["schema"]) == WorldScript.SAVE_SCHEMA, "旧档中已筑基的弟子保留境界，再次保存使用新 schema")
	_check(int(rw.to_save_dict()["schema"]) == WorldScript.SAVE_SCHEMA and int(rw.to_save_dict()["stats"].get("ningjin_dan_consumed", -1)) == 0, "迁移后的世界序列化为当前 schema")
	var resaved: Dictionary = SaveSystem.save_world(TEST_DIR, "auto", rw, 1797683600)
	_check(bool(resaved.get("ok", false)), "迁移后的旧档可另存为当前档")
	var again: Dictionary = SaveSystem.load_world(TEST_DIR, "auto")
	_check(bool(again.get("ok", false)) and again["world"].has_building_kind("xuanyin_field") and again["world"].has_building_kind("zixia_field"), "迁移结果再次读档不会重复补生灵圃")

	var missing_rare: Dictionary = rw.to_save_dict()
	var filtered_missing: Array = []
	for entry in missing_rare["buildings"]:
		if str(entry.get("kind", "")) != "zixia_field":
			filtered_missing.append(entry)
	missing_rare["buildings"] = filtered_missing
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(missing_rare, "manual_1")))
	_check(str(SaveSystem.read_slot(TEST_DIR, "manual_1").get("error", "")) == "save:corrupt", "schema 3 已首破却缺少必需新灵圃的档判为损坏")
	var fresh_rank0: Dictionary = WorldScript.new().to_save_dict()
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(fresh_rank0, "manual_1")))
	var fresh_rank0_read: Dictionary = SaveSystem.load_world(TEST_DIR, "manual_1")
	var fresh_rank0_world = fresh_rank0_read.get("world")
	var hidden_xuanyin = fresh_rank0_world.building_at(Defs.XUANYIN_FIELD_ORIGIN) if fresh_rank0_world != null else null
	var hidden_zixia = fresh_rank0_world.building_at(Defs.ZIXIA_FIELD_ORIGIN) if fresh_rank0_world != null else null
	_check(bool(fresh_rank0_read.get("ok", false)) and fresh_rank0_world != null and int(fresh_rank0_world.realm_fog_rank()) == 0
		and fresh_rank0_world.buildings.size() == 7 and hidden_xuanyin != null and hidden_zixia != null
		and not fresh_rank0_world.is_building_revealed(hidden_xuanyin) and not fresh_rank0_world.is_building_revealed(hidden_zixia)
		and fresh_rank0_world.is_building_locked(hidden_xuanyin) and fresh_rank0_world.is_building_locked(hidden_zixia),
		"schema 11 未首破新局合法携带两处新灵圃物理实体，但都被境界雾隐藏且锁定")
	var short_fog: Dictionary = rw.to_save_dict()
	short_fog["realm_fog_revealed"] = [22, 14, 20, 20]
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(short_fog, "manual_1")))
	_check(str(SaveSystem.read_slot(TEST_DIR, "manual_1").get("error", "")) == "save:corrupt", "schema 11 已筑基却只保存炼气雾区判为损坏")
	var old_rare: Dictionary = rw.to_save_dict()
	old_rare["schema"] = 10
	old_rare.erase("realm_fog_revealed")
	old_rare["sealed_fields"] = []
	for entry in old_rare["buildings"]:
		var fixed_kind: String = str(entry.get("kind", ""))
		if Defs.LEGACY_FIXED_ORIGINS.has(fixed_kind):
			entry["origin"] = [Defs.LEGACY_FIXED_ORIGINS[fixed_kind].x, Defs.LEGACY_FIXED_ORIGINS[fixed_kind].y]
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(old_rare, "manual_1")))
	var legacy_sites_read: Dictionary = SaveSystem.load_world(TEST_DIR, "manual_1")
	var legacy_sites_world = legacy_sites_read.get("world")
	_check(bool(legacy_sites_read.get("ok", false)) and legacy_sites_world != null and legacy_sites_world.buildings.size() == 7,
		"旧十版已首破档可在旧址读取四处兼容固定地标和两稀圃，不重复生圃")
	if legacy_sites_world != null:
		var kept_legacy: bool = true
		for legacy_kind in Defs.LEGACY_FIXED_ORIGINS.keys():
			var kept = legacy_sites_world.building_at(Defs.LEGACY_FIXED_ORIGINS[legacy_kind])
			var copies: Array = legacy_sites_world.buildings.filter(func(b): return str(b.kind) == str(legacy_kind))
			kept_legacy = kept_legacy and kept != null and str(kept.kind) == str(legacy_kind) and copies.size() == 1
		_check(kept_legacy, "旧档旧坐标的四座固定地标保持原址，不迁到新址也不复制")
		var old_rare_upgraded: Dictionary = JSON.parse_string(JSON.stringify(legacy_sites_world.to_save_dict()))
		var old_rare_again = WorldScript.new()
		_check(int(old_rare_upgraded["schema"]) == WorldScript.SAVE_SCHEMA and old_rare_upgraded.has("realm_fog_revealed") and not old_rare_upgraded.has("sealed_fields")
			and old_rare_again.restore_from_save_dict(old_rare_upgraded) and old_rare_again.buildings.size() == 7
			and old_rare_again.building_at(Defs.LEGACY_FIXED_ORIGINS["xuanyin_field"]) != null and old_rare_again.building_at(Defs.XUANYIN_FIELD_ORIGIN) == null
			and old_rare_again.building_at(Defs.LEGACY_FIXED_ORIGINS["zixia_field"]) != null and old_rare_again.building_at(Defs.ZIXIA_FIELD_ORIGIN) == null,
			"旧十版迁后升存为 schema 15，仍保留旧址两稀圃且重读不迁址、不复制")
	var old_fresh: Dictionary = WorldScript.new().to_save_dict()
	old_fresh["schema"] = 2
	old_fresh["creation_caskets"] = 6
	var old_fresh_buildings: Array = []
	for entry in old_fresh["buildings"]:
		if not (str(entry.get("kind", "")) in ["xuanyin_field", "zixia_field"]):
			old_fresh_buildings.append(entry)
	old_fresh["buildings"] = old_fresh_buildings
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(old_fresh, "manual_1")))
	var fresh_legacy: Dictionary = SaveSystem.load_world(TEST_DIR, "manual_1")
	var fresh_legacy_world = fresh_legacy.get("world")
	_check(bool(fresh_legacy.get("ok", false)) and fresh_legacy_world != null and int(fresh_legacy_world.buildings.size()) == 7 and not fresh_legacy_world.sect_first_breakthrough_done,
		"尚未首破的 M2 旧档照常读取，并补齐两处稀圃固定实体")
	if fresh_legacy_world != null:
		var legacy_xuanyin = fresh_legacy_world.building_at(Vector2i(Defs.LEGACY_FIXED_ORIGINS["xuanyin_field"])) if Defs.LEGACY_FIXED_ORIGINS.has("xuanyin_field") else null
		var added_xuanyin = fresh_legacy_world.building_at(Defs.XUANYIN_FIELD_ORIGIN)
		var added_zixia = fresh_legacy_world.building_at(Defs.ZIXIA_FIELD_ORIGIN)
		_check(added_xuanyin != null and str(added_xuanyin.kind) == "xuanyin_field" and added_zixia != null and str(added_zixia.kind) == "zixia_field"
			and legacy_xuanyin == null and fresh_legacy_world.buildings.size() == 7,
			"尚未首破的 M2 旧档按新址补齐两稀圃，不重复生圃")
		_check(added_xuanyin != null and added_zixia != null and not fresh_legacy_world.is_building_revealed(added_xuanyin) and not fresh_legacy_world.is_building_revealed(added_zixia)
			and fresh_legacy_world.is_building_locked(added_xuanyin) and fresh_legacy_world.is_building_locked(added_zixia)
			and fresh_legacy_world.realm_fog_rank() == 0,
			"旧未首破补生的稀圃留在雾中不可见、不可操作，不提前显露")
		var existing_visible: bool = true
		for entry in old_fresh_buildings:
			var existing = fresh_legacy_world.building_at(Vector2i(int(entry["origin"][0]), int(entry["origin"][1])))
			existing_visible = existing_visible and fresh_legacy_world.is_building_revealed(existing)
		_check(existing_visible, "旧档既有固定地标仍留在原处并保持可见")
	_check(_abs_dir().replace("\\", "/").ends_with("_tmp/m2_test_saves"), "M3 存档测试全程只写隔离夹具目录")


func _new_wendao_line() -> Dictionary:
	var w = WorldScript.new()
	w.sect_first_breakthrough_done = true
	for i in 2:
		w.disciples[i].realm_tier = 1
		w.disciples[i].realm = "zhuji"
		w.disciples[i].cultivation = 0
	w.stats["second_breakthroughs"] = 2
	w.zhuji_stock = 0
	_set_caskets(w, 6)
	w._unlock_m3_fields()
	var terrace = w.place_building("wendaotai", Vector2i(28, 24))
	var source = w.place_building("julingshi", Vector2i(32, 24))
	var feed_a: bool = w.place_belt(Vector2i(31, 24), Vector2i.LEFT)
	var feed_b: bool = w.place_belt(Vector2i(30, 24), Vector2i.LEFT)
	w.drain_events()
	return {"world": w, "terrace": terrace, "source": source, "belts": [feed_a, feed_b]}


func _legacy_wendao_raw(fill_ring: bool) -> Dictionary:
	var line: Dictionary = _new_wendao_line()
	var w = line["world"]
	if fill_ring:
		w.storage_ring.clear()
		var regular: Array = []
		for id in Defs.ITEMS.keys():
			if str(id) != "lingshi":
				regular.append(id)
		for i in regular.size():
			w.storage_ring.items[regular[i]] = 300 if i < 4 else 200
		w.storage_ring.items[Defs.CASKET_OUTPUT] = 100
		w.pending_caskets = 0
	var raw: Dictionary = JSON.parse_string(JSON.stringify(w.to_save_dict()))
	raw["schema"] = 8
	raw["wendao"]["guaranteed_root"] = "water"
	raw["wendao"]["stones"] = 2
	raw["stats"]["wendao_stones_received"] = 2
	raw.erase("pending_wendao_refund")
	return raw


func _test_wendao_persistence() -> void:
	_reset_dir()
	var line: Dictionary = _new_wendao_line()
	var w = line["world"]
	var terrace = line["terrace"]
	var source = line["source"]
	_check(terrace != null and source != null and bool(line["belts"][0]) and bool(line["belts"][1]),
		"问道台存档夹具：真实落成问道台、聚灵石阵与两格相邻灵渠")
	_check(w.casket_count() == 4 and int(w.stats["wendao_built"]) == 1 and int(w.stats["julingshi_built"]) == 1,
		"落成两台各扣一枚营造匣并记录建成")
	_check(w.wendao_cycle_started and w.wendao_candidate.size() == 4 and w.wendao_auto_status() == "needs_stones",
		"落台即测灵一名在册之外的候补并等候灵石")
	var initial_candidate: Dictionary = w.wendao_candidate.duplicate(true)
	var initial_pid: String = str(initial_candidate["profile_id"])
	_check(not w.wendao_candidate.has("guaranteed_root") and Defs.WENDAO_ROOTS.has(str(initial_candidate["spirit_root"]))
		and initial_candidate.has("realm_tier") and initial_candidate.has("cultivation"),
		"候补只包含身份、灵根、入门境界与修为，没有保底字段")
	w.drain_events()
	var ticks: int = 0
	var first_tick: int = -1
	var second_tick: int = -1
	var first_spent: int = -1
	var second_spent: int = -1
	var first_received: int = -1
	var second_received: int = -1
	var first_stored_after: int = -1
	var second_stored_after: int = -1
	var first_received_mark: int = -1
	var second_received_mark: int = -1
	var first_phase_after: int = -1
	var second_phase_after: int = -1
	var first_cleared: bool = false
	var second_cleared: bool = false
	var first_event_ok: bool = false
	var second_event_ok: bool = false
	while w.disciples.size() < 4 and ticks < 1800:
		if int(source.total_produced.get("lingshi", 0)) < 8 and not source.crafting and int(source.input_buf.get("lingye", 0)) < 2:
			source.input_buf["lingye"] = 4
		ticks += 1
		w.step_tick()
		for ev in w.events:
			if str(ev.get("type", "")) != "wendao_recruited":
				continue
			var who = ev.get("disciple")
			if int(w.stats["wendao_recruited"]) == 1:
				first_tick = ticks
				first_spent = int(ev.get("spent", -1))
				first_received = int(w.stats["wendao_stones_received"])
				first_stored_after = int(w.wendao_stones)
				first_phase_after = int(w.wendao_phase_ticks)
				first_cleared = w.wendao_candidate.is_empty()
				first_event_ok = who == w.disciples[2] and w.disciples.size() == 3
				for recv in w.events:
					if str(recv.get("type", "")) == "wendao_stone_received":
						first_received_mark = int(recv.get("stored", -1))
			elif int(w.stats["wendao_recruited"]) == 2:
				second_tick = ticks
				second_spent = int(ev.get("spent", -1))
				second_received = int(w.stats["wendao_stones_received"])
				second_stored_after = int(w.wendao_stones)
				second_phase_after = int(w.wendao_phase_ticks)
				second_cleared = w.wendao_candidate.is_empty()
				second_event_ok = who == w.disciples[3] and w.disciples.size() == 4
				for recv in w.events:
					if str(recv.get("type", "")) == "wendao_stone_received":
						second_received_mark = int(recv.get("stored", -1))
		w.drain_events()
	_check(first_tick > 0 and second_tick > first_tick,
		"真实产线分两批送达，两名弟子在各自第四枚入库的同一刻依次自动结缘")
	_check(first_received == 4 and first_received_mark == 4 and first_spent == 4 and first_stored_after == 0
		and first_phase_after == 0 and first_cleared and first_event_ok,
		"首批入库至四即花四石招入首位新弟子：台内清算、候补离座、问灵周期从头计")
	_check(second_received == 8 and second_received_mark == 4 and second_spent == 4 and second_stored_after == 0
		and second_phase_after == 0 and second_cleared and second_event_ok,
		"第二批再送四枚即自动招入第二位，仍只花台内四石，不花营造匣也不留候补")
	_check(w.disciples.size() == 4 and int(w.stats["wendao_recruited"]) == 2 and int(w.stats["wendao_stones_received"]) == 8,
		"两批共收八枚、自动招入两人，问道统计随真实产线成长")
	_check(int(source.total_produced.get("lingshi", 0)) == 8 and w.belts[Vector2i(31, 24)].item == ""
		and w.belts[Vector2i(30, 24)].item == "" and int(w.wendao_stones) == 0 and int(w.storage_ring.count("lingshi")) == 0
		and int(w.casket_count()) == 4,
		"八枚灵石全部由聚灵石阵炼成并经相邻灵渠消耗，台外戒内无额外灵石，余匣四枚")
	var first_pid: String = str(w.disciples[2].profile_id)
	var second_pid: String = str(w.disciples[3].profile_id)
	var first_root: String = str(w.disciples[2].spirit_root)
	var second_root: String = str(w.disciples[3].spirit_root)
	var first_cultivation: int = int(w.disciples[2].cultivation)
	var second_cultivation: int = int(w.disciples[3].cultivation)
	var first_name: String = w.disciple_name_at(2)
	var second_name: String = w.disciple_name_at(3)
	_check(first_pid != second_pid and not Defs.recruit_identity(first_pid).is_empty() and not Defs.recruit_identity(second_pid).is_empty()
		and Defs.WENDAO_ROOTS.has(first_root) and Defs.WENDAO_ROOTS.has(second_root)
		and w.disciples[2].recruited and w.disciples[3].recruited and w.disciples[2].realm_tier == 0 and w.disciples[3].realm_tier == 0
		and w.disciples[2].realm == "lianqi" and w.disciples[3].realm == "lianqi",
		"两名自动结缘者是专属名册中不同且灵根合法的炼气新徒")
	var room = w.place_building("xiulian", Vector2i(24, 24))
	var assigned: bool = room != null and w.assign_disciple(2, room)
	_check(assigned and w.casket_count() == 3 and w.disciples[2].assigned_room == room and room.occupant == 2,
		"首位新弟子实际进入新建修炼室，落室再扣一枚营造匣并建立双向关联")
	while (int(w.wendao_stones) < 1 or w.wendao_candidate.is_empty()) and ticks < second_tick + 500:
		if int(source.total_produced.get("lingshi", 0)) < 9 and not source.crafting and int(source.input_buf.get("lingye", 0)) < 2:
			source.input_buf["lingye"] = 2
		ticks += 1
		w.step_tick()
		w.drain_events()
	for i in 8:
		ticks += 1
		w.step_tick()
		w.drain_events()
	var saved_tick: int = int(w.elapsed_ticks)
	var saved_phase: int = int(w.wendao_phase_ticks)
	_check(saved_phase == 8 and int(w.stats["wendao_recruited"]) == 2 and int(w.stats["wendao_stones_received"]) == 9
		and int(w.wendao_stones) == 1 and not w.wendao_candidate.is_empty() and int(source.total_produced.get("lingshi", 0)) == 9,
		"存档夹具处于新一轮中途：两名新徒在册、动态候补在座、台内寄存一枚且进度已走入八拍")
	_check(w.guide_done.has("wendao_built") and w.guide_done.has("wendao_recruited"),
		"手札同时记下问道台建成与首次自动结缘")
	var mid_candidate: Dictionary = w.wendao_candidate.duplicate(true)
	var mid_pid: String = str(mid_candidate["profile_id"])
	_check(mid_pid != "" and mid_pid != first_pid and mid_pid != second_pid and mid_candidate != initial_candidate
		and not mid_candidate.has("guaranteed_root"),
		"第二轮问灵重新测出在册之外、与原候补不同的候选，不沿用旧保底")
	var before: Dictionary = w.to_save_dict()
	_check(int(before.get("schema", -1)) == WorldScript.SAVE_SCHEMA and WorldScript.SAVE_SCHEMA == 15 and WorldScript.REALM_FOG_SCHEMA == 11 and WorldScript.TRANSPLANT_SCHEMA == 12 and before["disciples"].size() == 4,
		"问道台、扩展名册、仓库、整图境界雾与田园迁植保留各自历史版本，灵渠形状使用当前 schema 15")
	_check(before.has("realm_fog_revealed") and before["realm_fog_revealed"] == [12, 8, 40, 32] and not before.has("sealed_fields"),
		"schema 11 仅以顶层 realm_fog_revealed 保存筑基开放矩形，不再写 sealed_fields")
	_check(before.has("wendao") and not before["wendao"].has("guaranteed_root") and not before["stats"].has("wendao_targets_set"),
		"新档不写已取消的定向保底字段与定向刷新统计")
	_check(before.has("pending_wendao_refund") and typeof(before["pending_wendao_refund"]) == TYPE_INT
		and int(before["pending_wendao_refund"]) == 0 and int(before["wendao"]["stones"]) == 1,
		"新档顶层写整数 pending_wendao_refund：无待退款为 0，寄存的一枚仍在问道台内")
	var saved: Dictionary = SaveSystem.save_world(TEST_DIR, "manual_2", w, 1797683700)
	_check(bool(saved.get("ok", false)), "问道台中途进度可写入现有存档格式")
	if not bool(saved.get("ok", false)):
		return
	var loaded: Dictionary = SaveSystem.load_world(TEST_DIR, "manual_2")
	_check(bool(loaded.get("ok", false)), "含问道台、灵渠、产线与新弟子的中途存档可读回")
	var r = loaded.get("world")
	if r == null:
		return
	var errs: Array[String] = []
	_same(before, r.to_save_dict(), "world", errs)
	_check(errs.is_empty(), "问道台、扩展名册、仓库与新弟子状态在 JSON 往返后逐字段一致：%s" % str(errs.slice(0, 6)))
	_check(r.wendao_cycle_started and int(r.wendao_phase_ticks) == saved_phase and int(r.wendao_stones) == 1
		and int(r.pending_wendao_refund) == 0 and not r.to_save_dict()["wendao"].has("guaranteed_root"),
		"读档保留周期起点、进行中的进度与台内一枚寄存石，不借读档退款也不重建保底字段")
	_check(str(r.wendao_candidate.get("profile_id", "")) == mid_pid and r.wendao_candidate_name() == w.wendao_candidate_name()
		and r.wendao_candidate_root() == str(mid_candidate["spirit_root"]) and int(r.wendao_candidate.get("realm_tier", -1)) == int(mid_candidate["realm_tier"])
		and int(r.wendao_candidate.get("cultivation", -1)) == int(mid_candidate["cultivation"]),
		"在座候补的身份、灵根与入门资质随档完整恢复")
	_check(int(r.wendao_rng_state) == int(w.wendao_rng_state) and int(r.wendao_rng_state) != Defs.WENDAO_RNG_SEED,
		"问灵随机流进度随档恢复且不是初始种子")
	_check(r.disciples.size() == 4 and r.disciples[2].recruited and r.disciples[3].recruited
		and str(r.disciples[2].profile_id) == first_pid and str(r.disciples[3].profile_id) == second_pid
		and str(r.disciples[2].spirit_root) == first_root and str(r.disciples[3].spirit_root) == second_root
		and int(r.disciples[2].cultivation) == first_cultivation and int(r.disciples[3].cultivation) == second_cultivation
		and r.disciples[2].realm == "lianqi" and r.disciples[3].realm == "lianqi"
		and int(r.disciples[2].phase) == int(w.disciples[2].phase) and int(r.disciples[3].phase) == int(w.disciples[3].phase)
		and r.disciple_name_at(2) == first_name and r.disciple_name_at(3) == second_name,
		"两名自动招入弟子的名号、身份、灵根、修为、境界与轮转相位随档恢复")
	_check(str(r.disciples[0].profile_id) == "qinglan" and str(r.disciples[1].profile_id) == "yanzhou"
		and not r.disciples[0].recruited and not r.disciples[1].recruited and r.disciples[0].realm_tier == 1 and r.disciples[1].realm_tier == 1,
		"原有两名筑基弟子身份与境界不被自动结缘改动")
	var restored_room = r.building_at(Vector2i(24, 24))
	_check(r.disciples[2].assigned_room != null and r.disciples[2].assigned_room == restored_room and restored_room != null and restored_room.occupant == 2,
		"新弟子与修炼室的双向关联随档恢复")
	_check(int(r.stats["wendao_built"]) == 1 and int(r.stats["wendao_recruited"]) == 2 and int(r.stats["wendao_stones_received"]) == 9
		and not r.stats.has("wendao_targets_set"), "读档后问道建成、结缘、收石统计保持，不留已取消的定向统计")
	_check(r.has_building_kind("wendaotai") and r.wendao_building().origin == Vector2i(28, 24) and r.has_building_kind("julingshi")
		and r.building_at(Vector2i(32, 24)) != null and int(r.casket_count()) == 3 and r.guide_done.has("wendao_recruited"),
		"读档后问道台、聚灵石阵的位置、余下三枚营造匣与结缘手札均保持")
	r.drain_events()
	var wait_ticks: int = Defs.wendao_period_ticks() - saved_phase
	for i in wait_ticks:
		r.step_tick()
	_check(int(r.elapsed_ticks) == saved_tick + wait_ticks and int(r.wendao_phase_ticks) == 0 and not r.wendao_candidate.is_empty(),
		"读档续跑恰好走到下一轮换签时刻，不因重读多走或少走")
	var next_candidate: Dictionary = r.wendao_candidate.duplicate(true)
	var next_pid: String = str(next_candidate["profile_id"])
	_check(next_pid != mid_pid and next_pid != "" and not Defs.recruit_identity(next_pid).is_empty() and Defs.WENDAO_ROOTS.has(str(next_candidate["spirit_root"])),
		"下一轮从专属名册动态测出新候补并替换原候补")
	var premature: int = 0
	for ev in r.events:
		if str(ev.get("type", "")) == "wendao_recruited":
			premature += 1
	_check(int(r.wendao_stones) == 1 and int(r.stats["wendao_recruited"]) == 2 and r.disciples.size() == 4 and premature == 0,
		"新候补出现但四石未齐：原寄存一枚不动，不提前招收、不发结缘事件")
	_check(int(w.elapsed_ticks) == saved_tick and int(w.wendao_phase_ticks) == saved_phase and int(w.wendao_stones) == 1
		and str(w.wendao_candidate.get("profile_id", "")) == mid_pid and not w.wendao_candidate.is_empty(),
		"读档后续跑不反向改变原内存世界")
	r.drain_events()
	var r_source = r.building_at(Vector2i(32, 24))
	var third_spent: int = -1
	var third_received: int = -1
	var third_stones: int = -1
	var third_phase: int = -1
	var third_cleared: bool = false
	var third_event_ok: bool = false
	var gap: int = 0
	while r.disciples.size() < 5 and gap < 900 and r_source != null:
		if int(r_source.total_produced.get("lingshi", 0)) < 12 and not r_source.crafting and int(r_source.input_buf.get("lingye", 0)) < 2:
			r_source.input_buf["lingye"] = 2
		r.step_tick()
		gap += 1
		for ev in r.events:
			if str(ev.get("type", "")) == "wendao_recruited":
				third_spent = int(ev.get("spent", -1))
				third_received = int(r.stats["wendao_stones_received"])
				third_stones = int(r.wendao_stones)
				third_phase = int(r.wendao_phase_ticks)
				third_cleared = r.wendao_candidate.is_empty()
				third_event_ok = ev.get("disciple") == r.disciples[4] and r.disciples.size() == 5
		r.drain_events()
	_check(third_event_ok and third_spent == 4 and third_received == 12 and third_stones == 0 and third_phase == 0 and third_cleared,
		"读档后继续运来三枚补足原寄存的一枚，第四枚入库即自动招入本轮候补并清空台内灵石")
	_check(r.disciples.size() == 5 and str(r.disciples[4].profile_id) == next_pid and str(r.disciples[4].spirit_root) == str(next_candidate["spirit_root"])
		and int(r.disciples[4].cultivation) == int(next_candidate["cultivation"]) and int(r.disciples[4].realm_tier) == int(next_candidate["realm_tier"])
		and r.disciples[4].recruited and r.disciples[0].realm_tier == 1 and r.disciples[1].realm_tier == 1,
		"新招入的第三名新弟子正是读档后换签所得的候补，资质与立绘身份均由该候选兑现")
	var fourth_spent: int = -1
	var fourth_received: int = -1
	var fourth_stones: int = -1
	var fourth_phase: int = -1
	var fourth_cleared: bool = false
	var fourth_event_ok: bool = false
	gap = 0
	while r.disciples.size() < 6 and gap < 1000 and r_source != null:
		if int(r_source.total_produced.get("lingshi", 0)) < 16 and not r_source.crafting and int(r_source.input_buf.get("lingye", 0)) < 2:
			r_source.input_buf["lingye"] = 2
		r.step_tick()
		gap += 1
		for ev in r.events:
			if str(ev.get("type", "")) == "wendao_recruited":
				fourth_spent = int(ev.get("spent", -1))
				fourth_received = int(r.stats["wendao_stones_received"])
				fourth_stones = int(r.wendao_stones)
				fourth_phase = int(r.wendao_phase_ticks)
				fourth_cleared = r.wendao_candidate.is_empty()
				fourth_event_ok = ev.get("disciple") == r.disciples[5] and r.disciples.size() == 6
		r.drain_events()
	_check(fourth_event_ok and fourth_spent == 4 and fourth_received == 16 and fourth_stones == 0 and fourth_phase == 0 and fourth_cleared,
		"再沿真实产线送满四枚，自动招入第二位本轮新弟子，两组共四名新徒各耗四石")
	var roster_ok: bool = r.disciples.size() == 6 and int(r.stats["wendao_recruited"]) == 4 and int(r.stats["wendao_stones_received"]) == 16
	var seen_pids: Dictionary = {}
	for i in range(2, 6):
		seen_pids[str(r.disciples[i].profile_id)] = true
		roster_ok = roster_ok and r.disciples[i].recruited and not Defs.recruit_identity(str(r.disciples[i].profile_id)).is_empty() and Defs.WENDAO_ROOTS.has(str(r.disciples[i].spirit_root)) and int(r.disciples[i].realm_tier) == 0 and r.disciples[i].realm == "lianqi"
	_check(roster_ok and seen_pids.size() == 4 and int(r.casket_count()) == 3 and int(r_source.total_produced.get("lingshi", 0)) == 16,
		"续跑后的名册含原两人与四名互不重复的自动结缘新徒，十六枚灵石全由同一聚灵石阵炼成，营造匣仍为三")
	_check(r.disciples[2].assigned_room != null and r.disciples[2].assigned_room.origin == Vector2i(24, 24) and r.disciples[2].assigned_room.occupant == 2,
		"后续自动招收与轮转不改动已建立的修炼室关联")
	var final_copy = WorldScript.new()
	var final_raw = JSON.parse_string(JSON.stringify(r.to_save_dict()))
	var final_ok: bool = final_copy.restore_from_save_dict(final_raw)
	_check(final_ok and final_copy.disciples.size() == 6 and int(final_copy.stats["wendao_recruited"]) == 4
		and int(final_copy.stats["wendao_stones_received"]) == 16 and int(final_copy.casket_count()) == 3
		and final_copy.building_at(Vector2i(24, 24)) != null and final_copy.building_at(Vector2i(24, 24)).occupant == 2
		and not final_copy.to_save_dict()["wendao"].has("guaranteed_root") and int(final_copy.pending_wendao_refund) == 0,
		"两组自动结缘后的六人名册、统计与关联可再次存入新档并完整读回")


	# 中途刚招走候补、下一轮尚未到来也是合法周期状态，不应被误判为损坏。
	var waiting_mid: Dictionary = before.duplicate(true)
	waiting_mid["wendao"]["candidate"] = {}
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(waiting_mid, "manual_1")))
	var waiting_read: Dictionary = SaveSystem.read_slot(TEST_DIR, "manual_1")
	_check(bool(waiting_read.get("ok", false)), "问道台已启动但候补位暂空的合法周期状态可读回：" + str(waiting_read.get("error", "")))
	# r12/schema 3 旧档无问道字段、只有两名旧弟子：读入后默认台未建、周期未启、灵石为零。
	var legacy = WorldScript.new()
	legacy.stats["second_breakthroughs"] = 1
	legacy.disciples[1].realm_tier = 1
	legacy.disciples[1].realm = "zhuji"
	_set_caskets(legacy, 12)
	legacy._sync_guides()
	var ld: Dictionary = legacy.to_save_dict()
	ld["schema"] = 3
	ld["creation_caskets"] = 12
	ld.erase("wendao")
	ld.erase("pending_wendao_refund")
	for key in ["wendao_built", "wendao_recruited", "wendao_stones_received"]:
		ld["stats"].erase(key)
	for entry in ld["disciples"]:
		for key in ["profile_id", "spirit_root", "recruited"]:
			entry.erase(key)
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(ld, "manual_1")))
	var old_loaded: Dictionary = SaveSystem.load_world(TEST_DIR, "manual_1")
	var ow = old_loaded.get("world")
	_check(bool(old_loaded.get("ok", false)) and ow != null, "r12 的 schema 3 旧档仍可读取，不强制已有问道台：" + str(old_loaded.get("error", "")))
	if ow != null:
		_check(ow.disciples.size() == 2 and ow.disciples[0].profile_id == "qinglan" and ow.disciples[1].profile_id == "yanzhou" and ow.disciples[1].realm_tier == 1 and int(ow.stats["second_breakthroughs"]) == 1 and int(ow.casket_count()) == 12,
			"旧档原有境界、名册身份、营造匣与筑基计次不变")
		_check(not ow.wendao_cycle_started and int(ow.wendao_phase_ticks) == 0 and ow.wendao_candidate.is_empty() and int(ow.wendao_stones) == 0 and int(ow.wendao_rng_state) == Defs.WENDAO_RNG_SEED and ow.wendao_building() == null and int(ow.pending_wendao_refund) == 0,
			"旧档问道进度从干净初始态开始，不凭空送候补、寄存灵石或待退款")
		_check(int(ow.stats["wendao_built"]) == 0 and int(ow.stats["wendao_recruited"]) == 0 and not ow.stats.has("wendao_targets_set") and not ow.guide_done.has("wendao_built") and not ow.guide_done.has("wendao_recruited"),
			"旧档不误发新问道统计、定向统计或手札完成")
		var upgraded: Dictionary = ow.to_save_dict()
		_check(int(upgraded["schema"]) == WorldScript.SAVE_SCHEMA and upgraded.has("wendao") and upgraded["stats"].has("gardens_built") and upgraded["disciples"][0].has("stationed_at_origin") and upgraded.has("pending_wendao_refund") and not upgraded["wendao"].has("guaranteed_root"),
			"旧档再次保存升级为含问道、五行与仓库状态的当前 schema，且不补写保底字段")
		_check(ow.place_building("wendaotai", Vector2i(28, 24)) != null and ow.wendao_cycle_started and not ow.wendao_candidate.is_empty() and ow.wendao_auto_status() == "needs_stones",
			"已二破的旧宗门升级后可正常建台并迎来首位候补，等候真实灵石而非旧手动接口")
	_check(_abs_dir().replace("\\", "/").ends_with("_tmp/m2_test_saves"), "问道台存档测试全程只写隔离夹具目录")
	# schema 9 的问道状态仍是完整性验证的一部分：非法字段或自相矛盾的数据必须拒绝，合法的空座不误杀。
	var bad: Dictionary = before.duplicate(true)
	bad.erase("wendao")
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(bad, "manual_1")))
	_check(str(SaveSystem.read_slot(TEST_DIR, "manual_1").get("error", "")) == "save:corrupt", "当前 schema 11 缺少问道状态判损坏")
	var corrupt_cases: Array = []
	for field in ["cycle_started", "phase_ticks", "candidate", "stones", "rng_state"]:
		var missing: Dictionary = before.duplicate(true)
		missing["wendao"].erase(field)
		corrupt_cases.append(["undefined:" + field, missing])
	for spec in [["phase_ticks", 300], ["phase_ticks", -1], ["stones", 5], ["stones", -1], ["rng_state", 0], ["rng_state", 4294967296], ["cycle_started", "yes"]]:
		var altered: Dictionary = before.duplicate(true)
		altered["wendao"][str(spec[0])] = spec[1]
		corrupt_cases.append(["bad:" + str(spec[0]) + "=" + str(spec[1]), altered])
	for retired in ["", "water", "plasma"]:
		var with_guarantee: Dictionary = before.duplicate(true)
		with_guarantee["wendao"]["guaranteed_root"] = retired
		corrupt_cases.append(["retired:guaranteed_root=" + retired, with_guarantee])
	for spec in [["profile_id", "unknown_guest"], ["profile_id", first_pid], ["spirit_root", "lightning"], ["realm_tier", 1], ["cultivation", 31], ["cultivation", -1], ["cultivation", "ten"]]:
		var altered_candidate: Dictionary = before.duplicate(true)
		altered_candidate["wendao"]["candidate"][str(spec[0])] = spec[1]
		corrupt_cases.append(["candidate:" + str(spec[0]) + "=" + str(spec[1]), altered_candidate])
	var dup_entry: Dictionary = before["disciples"][2].duplicate(true)
	dup_entry["index"] = 3
	var dup: Dictionary = before.duplicate(true)
	dup["disciples"].append(dup_entry)
	corrupt_cases.append(["duplicate recruited identity", dup])
	var wrong_orig: Dictionary = before.duplicate(true)
	wrong_orig["disciples"][0]["profile_id"] = "yanzhou"
	corrupt_cases.append(["original identity replaced", wrong_orig])
	var forged_recruit: Dictionary = before.duplicate(true)
	forged_recruit["disciples"][0]["recruited"] = true
	corrupt_cases.append(["original marked recruited", forged_recruit])
	var legacy_smuggle: Dictionary = before.duplicate(true)
	legacy_smuggle["schema"] = 3
	legacy_smuggle["creation_caskets"] = int(before["storage_ring"].get(Defs.CASKET_OUTPUT, 0))
	corrupt_cases.append(["schema 3 carrying wendao terrace", legacy_smuggle])
	var all_rejected: bool = true
	var accepted: Array = []
	for case in corrupt_cases:
		_write_raw("manual_1", JSON.stringify(_wrap_fixture(case[1], "manual_1")))
		if str(SaveSystem.read_slot(TEST_DIR, "manual_1").get("error", "")) != "save:corrupt":
			all_rejected = false
			accepted.append(str(case[0]))
	_check(all_rejected, "非法/缺失问道字段、退役保底字段、假候补、重复名册身份及旧档夹带问道台全部拒绝：%s" % str(accepted))


func _test_wendao_legacy_refund_migration() -> void:
	var old_raw: Dictionary = _legacy_wendao_raw(false)
	var repaired = WorldScript.new()
	var ok: bool = repaired.restore_from_save_dict(old_raw.duplicate(true))
	var deposits: Array = []
	for ev in repaired.events:
		if str(ev.get("type", "")) == "wendao_refund_deposited":
			deposits.append(ev)
	_check(ok and int(repaired.pending_wendao_refund) == 0 and int(repaired.storage_ring.count("lingshi")) == 1 and deposits.size() == 1
		and int(deposits[0].get("amount", -1)) == 1 and int(deposits[0].get("remaining", -1)) == 0,
		"旧 schema 8 档里未兑现的定向保底在读完时折成待退款一枚，戒指有格则当刻入账并留下退款事件")
	_check(int(repaired.wendao_stones) == 2 and int(repaired.stats["wendao_stones_received"]) == 2 and int(repaired.casket_count()) == 4
		and str(repaired.wendao_candidate.get("profile_id", "")) == str((old_raw["wendao"]["candidate"] as Dictionary).get("profile_id", "")),
		"旧档退款不动问道台内原寄存的两枚、不改收石统计，也不清掉在座候补")
	var repaired_save: Dictionary = repaired.to_save_dict()
	_check(int(repaired_save.get("schema", -1)) == WorldScript.SAVE_SCHEMA and not repaired_save["wendao"].has("guaranteed_root")
		and typeof(repaired_save["pending_wendao_refund"]) == TYPE_INT and int(repaired_save["pending_wendao_refund"]) == 0
		and int(repaired_save["storage_ring"].get("lingshi", 0)) == 1,
		"迁移后的新档升级为当前 schema 11、移除 guaranteed_root、已退尽写整数 pending_wendao_refund=0，退款留在戒指里")
	var full_raw: Dictionary = _legacy_wendao_raw(true)
	var waiting = WorldScript.new()
	var full_ok: bool = waiting.restore_from_save_dict(full_raw.duplicate(true))
	_check(full_ok and int(waiting.pending_wendao_refund) == 1 and waiting.storage_ring.used_slots() == 25 and int(waiting.storage_ring.count("lingshi")) == 0
		and int(waiting.wendao_stones) == 2 and waiting.events.is_empty(),
		"旧档戒指二十五格全满且无灵石：一枚待退款寄存为 pending=1，不吞石也不误发入账事件")
	var waiting_save: Dictionary = waiting.to_save_dict()
	_check(int(waiting_save.get("schema", -1)) == WorldScript.SAVE_SCHEMA and not waiting_save["wendao"].has("guaranteed_root")
		and waiting_save.has("pending_wendao_refund") and typeof(waiting_save["pending_wendao_refund"]) == TYPE_INT
		and int(waiting_save["pending_wendao_refund"]) == 1 and int(waiting_save["wendao"]["stones"]) == 2 and int(waiting_save["storage_ring"].get("lingshi", 0)) == 0,
		"满戒迁移结果写新档时仅顶层待退款为整数 1，原保底字段消失、台内寄存仍为两枚")
	var saved: Dictionary = SaveSystem.save_world(TEST_DIR, "manual_3", waiting, 1797683700)
	var loaded: Dictionary = SaveSystem.load_world(TEST_DIR, "manual_3")
	var ww = loaded.get("world")
	_check(bool(saved.get("ok", false)) and bool(loaded.get("ok", false)) and ww != null,
		"满戒且有待退款的新档可以正常落盘并读回")
	if ww == null:
		return
	var errs: Array[String] = []
	_same(waiting_save, ww.to_save_dict(), "world", errs)
	_check(errs.is_empty(), "待退款的原样往返逐字段保持，不在读档时改写成已退或旧保底：%s" % str(errs.slice(0, 6)))
	_check(int(ww.pending_wendao_refund) == 1 and ww.storage_ring.used_slots() == 25 and int(ww.storage_ring.count("lingshi")) == 0
		and ww.events.is_empty() and int(ww.wendao_stones) == 2,
		"新格式满戒读回后仍耐心等待：pending=1、无灵石入戒、无退款事件、台内两枚原封不动")
	var freed_key: String = ""
	var regular: Array = Defs.ITEMS.keys()
	for i in range(2, regular.size()):
		var id: String = str(regular[i])
		if id != "lingshi" and int(ww.storage_ring.items.get(id, 0)) >= 200:
			ww.storage_ring.items[id] = int(ww.storage_ring.items[id]) - 100
			freed_key = id
			break
	_check(freed_key != "" and ww.storage_ring.used_slots() == 24 and ww.storage_ring.max_addable("lingshi") > 0,
		"清掉一类普通材料的一整叠腾出一格，戒指现可接收灵石")
	ww.step_tick()
	var paid: Array = []
	for ev in ww.events:
		if str(ev.get("type", "")) == "wendao_refund_deposited":
			paid.append(ev)
	_check(int(ww.pending_wendao_refund) == 0 and int(ww.storage_ring.count("lingshi")) == 1 and paid.size() == 1
		and int(paid[0].get("amount", -1)) == 1 and int(paid[0].get("remaining", -1)) == 0 and ww.storage_ring.used_slots() == 25,
		"腾格后下一刻只把待退款的一枚灵石实退入戒，补满最后一个格并只发一次退款事件")
	_check(int(ww.wendao_stones) == 2 and int(ww.stats["wendao_stones_received"]) == 2 and int(ww.casket_count()) == 100,
		"延迟退款不碰问道台内寄存两枚、不改收石统计，也不动满戒原有的营造匣")
	var again = WorldScript.new()
	var again_ok: bool = again.restore_from_save_dict(JSON.parse_string(JSON.stringify(ww.to_save_dict())))
	var repaid: int = 0
	for ev in again.events:
		if str(ev.get("type", "")) == "wendao_refund_deposited":
			repaid += 1
	_check(again_ok and int(again.pending_wendao_refund) == 0 and int(again.storage_ring.count("lingshi")) == 1 and repaid == 0,
		"退款已兑付后再保存并读回，不重复退第二枚也不重发退款事件")


func _set_caskets(w, amount: int) -> void:
	if amount > 0:
		w.storage_ring.items[Defs.CASKET_OUTPUT] = amount
	else:
		w.storage_ring.items.erase(Defs.CASKET_OUTPUT)
