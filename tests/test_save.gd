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
	_test_rejections()
	_test_isolated_resolution()
	_reset_dir()
	return failed


func _make_rich_world():
	var w = WorldScript.new()
	_check(w.place_building("julingzhen", Vector2i(30, 22)) != null, "fixture: 聚灵阵 placed")
	_check(w.place_building("danlu", Vector2i(28, 22)) != null, "fixture: 丹炉 placed")
	_check(w.place_building("xiulian", Vector2i(28, 24)) != null, "fixture: 修炼室 placed")
	_check(w.place_belt(Vector2i(19, 21), Vector2i.RIGHT), "fixture: outlet belt placed")
	_check(w.place_belt(Vector2i(20, 21), Vector2i.RIGHT), "fixture: middle belt placed")
	_check(w.place_belt(Vector2i(21, 21), Vector2i.DOWN), "fixture: turning belt placed")
	_check(w.place_belt(Vector2i(21, 22), Vector2i.DOWN), "fixture: downward belt placed")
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
	_check(int(meta.get("tick", -1)) == int(w.elapsed_ticks) and int(meta.get("play_seconds", -1)) == int(round(w.elapsed_time())), "meta tick and elapsed seconds match world")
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
	_check(int(info["world"]["schema"]) == WorldScript.SAVE_SCHEMA, "world schema matches current definition")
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
	_check(mx.origin == Defs.XUANYIN_FIELD_ORIGIN and mz.origin == Defs.ZIXIA_FIELD_ORIGIN and int(rw.buildings.size()) == int(old.buildings.size()) + 2, "补生灵圃使用首选地，不挪动或复制旧地标")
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
	var unexpected_rare: Dictionary = rw.to_save_dict()
	unexpected_rare["sect_first_breakthrough_done"] = false
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(unexpected_rare, "manual_1")))
	_check(str(SaveSystem.read_slot(TEST_DIR, "manual_1").get("error", "")) == "save:corrupt", "schema 3 未首破却携带新灵圃的档判为损坏")
	var old_fresh: Dictionary = WorldScript.new().to_save_dict()
	old_fresh["schema"] = 2
	old_fresh["creation_caskets"] = 6
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(old_fresh, "manual_1")))
	var fresh_legacy: Dictionary = SaveSystem.load_world(TEST_DIR, "manual_1")
	_check(bool(fresh_legacy.get("ok", false)) and int(fresh_legacy["world"].buildings.size()) == 5 and not fresh_legacy["world"].sect_first_breakthrough_done, "尚未首破的 M2 旧档照常读取，不提前出现新灵圃")
	_check(_abs_dir().replace("\\", "/").ends_with("_tmp/m2_test_saves"), "M3 存档测试全程只写隔离夹具目录")


func _test_wendao_persistence() -> void:
	_reset_dir()
	var w = WorldScript.new()
	w.disciples[1].realm_tier = 1
	w.disciples[1].realm = "zhuji"
	w.stats["second_breakthroughs"] = 1
	_set_caskets(w, 6)
	w.zhuji_stock = 0
	var terrace = w.place_building("wendaotai", Vector2i(30, 22))
	_check(terrace != null and w.casket_count() == 5 and int(w.stats["wendao_built"]) == 1, "问道台存档夹具：落成扣一匣并记录建成")
	_check(w.wendao_cycle_started and w.wendao_candidate.size() == 4, "落台即测灵一名候补并启动周期")
	var first_pid: String = str(w.wendao_candidate.get("profile_id", ""))
	var first_root: String = str(w.wendao_candidate.get("spirit_root", ""))
	var first_cult: int = int(w.wendao_candidate.get("cultivation", -1))
	w.wendao_stones = 3
	w.stats["wendao_stones_received"] = 3
	_check(w.set_wendao_target("water") and w.wendao_stones == 2 and w.wendao_guaranteed_root == "water", "问道台存档夹具：寄存灵石定向下一轮水灵根")
	w.step_tick()
	_check(w.recruit_wendao_candidate(), "问道台存档夹具：候补可真实招收入门")
	_check(w.disciples.size() == 3 and w.disciples[2].profile_id == first_pid and w.disciples[2].spirit_root == first_root and w.disciples[2].recruited and w.disciples[2].realm_tier == 0 and w.disciples[2].cultivation == first_cult, "新弟子以候补的档案、灵根、炼气境界与入门修为加入名册")
	_check(int(w.stats["wendao_recruited"]) == 1 and w.wendao_candidate.is_empty(), "招收计次且候补位清空，等待下一轮")
	var room = w.place_building("xiulian", Vector2i(28, 24))
	var assigned: bool = room != null and w.assign_disciple(2, room)
	_check(assigned and w.casket_count() == 4 and w.disciples[2].assigned_room == room, "新弟子可进入修炼室，原营造匣与地标不变")
	for i in range(306):
		w.step_tick()
	w.drain_events()
	var mid_pid: String = str(w.wendao_candidate.get("profile_id", ""))
	var mid_cult: int = int(w.wendao_candidate.get("cultivation", -1))
	_check(w.wendao_phase_ticks == 7 and not w.wendao_candidate.is_empty() and w.wendao_candidate_root() == "water" and w.wendao_guaranteed_root == "" and mid_pid != first_pid, "满三十秒生成下一位不同新弟子，消耗保底得到水灵根")
	_check(w.set_wendao_target("fire") and w.wendao_stones == 1 and int(w.stats["wendao_targets_set"]) == 2, "可为再下一轮定向火灵根并扣一枚寄存灵石")
	w.step_tick()
	w.drain_events()
	var saved_tick: int = int(w.elapsed_ticks)
	var saved_phase: int = int(w.wendao_phase_ticks)
	_check(saved_phase == 8 and int(w.stats["wendao_recruited"]) == 1 and w.guide_done.has("wendao_built") and w.guide_done.has("wendao_recruited"), "存档夹具处于周期中途：候补在座、寄存一枚、保底火、手札完成问道目标")
	var before: Dictionary = w.to_save_dict()
	_check(int(before.get("schema", -1)) == WorldScript.SAVE_SCHEMA and before.has("wendao") and int(before["disciples"].size()) == 3, "问道台、扩展名册与仓库状态使用当前 schema")
	var saved: Dictionary = SaveSystem.save_world(TEST_DIR, "manual_2", w, 1797683700)
	_check(bool(saved.get("ok", false)), "问道台半程状态可写入手动档：" + str(saved.get("error", "")))
	var loaded: Dictionary = SaveSystem.load_world(TEST_DIR, "manual_2")
	_check(bool(loaded.get("ok", false)), "问道台半程状态可完整读回：" + str(loaded.get("error", "")))
	var r = loaded.get("world")
	if r == null:
		return
	var errs: Array = []
	_same(before, r.to_save_dict(), "world", errs)
	_check(errs.is_empty(), "问道台周期、候补、名单、随机数状态与原世界逐项往返一致：%s" % str(errs.slice(0, 6)))
	_check(r.wendao_cycle_started and int(r.wendao_phase_ticks) == saved_phase and int(r.wendao_stones) == 1 and str(r.wendao_guaranteed_root) == "fire", "读档保留周期起点、已走进度、寄存灵石与未兑现保底")
	_check(r.wendao_candidate_name() == w.wendao_candidate_name() and r.wendao_candidate_root() == "water" and str(r.wendao_candidate.get("profile_id", "")) == mid_pid and int(r.wendao_candidate.get("cultivation", -1)) == mid_cult, "读档后候补仍是同一位水灵根新弟子，修为不变")
	_check(int(r.wendao_rng_state) == int(w.wendao_rng_state) and int(r.wendao_rng_state) != Defs.WENDAO_RNG_SEED, "随机数发生器已推进的原始状态随档保存")
	_check(r.disciples.size() == 3 and r.disciples[2].recruited and r.disciples[2].profile_id == first_pid and r.disciples[2].spirit_root == first_root and r.disciples[2].realm == "lianqi" and int(r.disciples[2].cultivation) == int(w.disciples[2].cultivation) and r.disciples[2].phase == w.disciples[2].phase, "招募弟子身份、灵根、修为与阶段保留，不退回固定双人旧模式")
	_check(r.disciples[0].profile_id == "qinglan" and r.disciples[1].profile_id == "yanzhou" and not r.disciples[0].recruited and not r.disciples[1].recruited and r.disciple_name_at(2) == w.disciple_name_at(2), "原有两位弟子的档案不被改写，新弟子名册显示其专属姓名")
	_check(r.disciples[2].assigned_room != null and r.disciples[2].assigned_room == r.building_at(Vector2i(28, 24)) and int(r.stats["wendao_recruited"]) == 1 and int(r.stats["wendao_stones_received"]) == 3 and int(r.stats["wendao_targets_set"]) == 2, "新弟子的修炼室双向关联与问道四项统计随档恢复")
	_check(r.has_building_kind("wendaotai") and r.wendao_building().origin == Vector2i(30, 22) and int(r.casket_count()) == 4, "读档后问道台位置与营造匣余数保持")
	for i in range(Defs.WENDAO_PERIOD_TICKS - saved_phase):
		r.step_tick()
	r.drain_events()
	_check(int(r.elapsed_ticks) == Defs.WENDAO_PERIOD_TICKS * 2 and int(r.wendao_phase_ticks) == 0 and str(r.wendao_guaranteed_root) == "", "读档续跑到下一轮准点更新并兑现保底")
	_check(not r.wendao_candidate.is_empty() and r.wendao_candidate_root() == "fire" and str(r.wendao_candidate.get("profile_id", "")) != mid_pid and str(r.wendao_candidate.get("profile_id", "")) != first_pid and int(r.wendao_stones) == 1, "新一轮得到火灵根的不同新弟子，寄存灵石不被续跑误扣")
	var next_pid: String = str(r.wendao_candidate.get("profile_id", ""))
	_check(int(w.elapsed_ticks) == saved_tick and int(w.wendao_phase_ticks) == saved_phase and str(w.wendao_guaranteed_root) == "fire" and str(w.wendao_candidate.get("profile_id", "")) == mid_pid, "读档与续跑不改动保存前的原世界")
	_check(next_pid != "" and next_pid != "qinglan" and next_pid != "yanzhou", "后续新弟子仍出自专属候补名册")

	# 中途刚招走候补、下一轮尚未到来也是合法周期状态，不应被误判为损坏。
	var waiting: Dictionary = before.duplicate(true)
	waiting["wendao"]["candidate"] = {}
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(waiting, "manual_1")))
	var waiting_read: Dictionary = SaveSystem.read_slot(TEST_DIR, "manual_1")
	_check(bool(waiting_read.get("ok", false)), "问道台已启动但候补位暂空的有效状态可读回：" + str(waiting_read.get("error", "")))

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
	for key in ["wendao_built", "wendao_recruited", "wendao_targets_set", "wendao_stones_received"]:
		ld["stats"].erase(key)
	for entry in ld["disciples"]:
		for key in ["profile_id", "spirit_root", "recruited"]:
			entry.erase(key)
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(ld, "manual_1")))
	var old_loaded: Dictionary = SaveSystem.load_world(TEST_DIR, "manual_1")
	var ow = old_loaded.get("world")
	_check(bool(old_loaded.get("ok", false)) and ow != null, "r12 的 schema 3 旧档仍可读取，不强制已有问道台：" + str(old_loaded.get("error", "")))
	if ow != null:
		_check(ow.disciples.size() == 2 and ow.disciples[0].profile_id == "qinglan" and ow.disciples[1].profile_id == "yanzhou" and ow.disciples[1].realm_tier == 1 and int(ow.stats["second_breakthroughs"]) == 1 and int(ow.casket_count()) == 12, "旧档原有境界、名册身份、营造匣与筑基计次不变")
		_check(not ow.wendao_cycle_started and int(ow.wendao_phase_ticks) == 0 and ow.wendao_candidate.is_empty() and str(ow.wendao_guaranteed_root) == "" and int(ow.wendao_stones) == 0 and int(ow.wendao_rng_state) == Defs.WENDAO_RNG_SEED and ow.wendao_building() == null, "旧档问道进度从干净初始态开始，不凭空送候补、灵石或保底")
		_check(int(ow.stats["wendao_built"]) == 0 and int(ow.stats["wendao_recruited"]) == 0 and not ow.guide_done.has("wendao_built") and not ow.guide_done.has("wendao_recruited"), "旧档不误发新问道统计或手札完成")
		_check(int(ow.to_save_dict()["schema"]) == WorldScript.SAVE_SCHEMA and ow.to_save_dict().has("wendao") and ow.to_save_dict()["stats"].has("gardens_built") and ow.to_save_dict()["disciples"][0].has("stationed_at_origin"), "旧档再次保存升级为含问道、五行与仓库状态的当前 schema")
		_check(ow.place_building("wendaotai", Vector2i(30, 22)) != null and ow.can_recruit_wendao_candidate(), "已二破的旧宗门升级后可正常建台并迎来首位候补")
	_check(_abs_dir().replace("\\", "/").ends_with("_tmp/m2_test_saves"), "问道台存档测试全程只写隔离夹具目录")

	# schema 4 的问道状态是完整性验证的一部分：非法或自相矛盾的数据必须拒绝。
	var bad: Dictionary = before.duplicate(true)
	bad.erase("wendao")
	_write_raw("manual_1", JSON.stringify(_wrap_fixture(bad, "manual_1")))
	_check(str(SaveSystem.read_slot(TEST_DIR, "manual_1").get("error", "")) == "save:corrupt", "schema 4 缺少问道状态判损坏")
	var corrupt_cases: Array = []
	for field in ["cycle_started", "phase_ticks", "candidate", "guaranteed_root", "stones", "rng_state"]:
		var missing: Dictionary = before.duplicate(true)
		missing["wendao"].erase(field)
		corrupt_cases.append(["undefined:" + field, missing])
	for spec in [["phase_ticks", 300], ["phase_ticks", -1], ["stones", 5], ["stones", -1], ["rng_state", 0], ["rng_state", 4294967296], ["guaranteed_root", "plasma"], ["cycle_started", "yes"], ["cycle_started", false]]:
		var altered: Dictionary = before.duplicate(true)
		altered["wendao"][str(spec[0])] = spec[1]
		if str(spec[0]) == "cycle_started":
			altered["wendao"]["candidate"] = {}
		corrupt_cases.append(["bad:" + str(spec[0]) + "=" + str(spec[1]), altered])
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
	_check(all_rejected, "非法/缺失问道字段、假候补、重复名册身份及旧档夹带问道台全部拒绝：%s" % str(accepted))

func _set_caskets(w, amount: int) -> void:
	if amount > 0:
		w.storage_ring.items[Defs.CASKET_OUTPUT] = amount
	else:
		w.storage_ring.items.erase(Defs.CASKET_OUTPUT)
