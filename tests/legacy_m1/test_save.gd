extends RefCounted
## T11 存档 / 自动存档 / 手动存读档 / 设置 v2 迁移 / 窗口尺寸档位回归。

const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")
const SettingsStore := preload("res://scripts/app/settings_store.gd")
const MainScript := preload("res://scripts/main.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const ViewScript := preload("res://scripts/render/game_view.gd")
const MAIN_SCENE := "res://scenes/main.tscn"
const BASE := "user://test_save_flow"
const SAVE_DIR := "user://test_save_flow/saves"

var passed: int = 0
var failed: int = 0
var tree_ref: SceneTree = null


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func run_all(tree: SceneTree) -> int:
	print("== T11 settings v2 / window / save system / autosave ==")
	tree_ref = tree
	_cleanup()
	_test_settings_v2()
	_test_window_sizes()
	_test_save_system()
	await _test_main_save_flow()
	await _test_bugfix_regressions()
	await _test_fallback_resilience()
	_cleanup()
	return failed


func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)


func _rm_tree(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		var child := path.path_join(n)
		if d.current_is_dir():
			if n != "." and n != "..":
				_rm_tree(child)
		else:
			DirAccess.remove_absolute(child)
		n = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)


func _cleanup() -> void:
	var base := _abs(BASE)
	if DirAccess.dir_exists_absolute(base):
		_rm_tree(base)
	DirAccess.make_dir_recursive_absolute(_abs(SAVE_DIR))


func _write_text(abs_path: String, text: String) -> void:
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _make_world(ticks: int = 0):
	var w = SimWorld.new()
	for x in range(10, 13):
		w.place_belt(Vector2i(x, 15), Vector2i.RIGHT)
	w.place_building("julingzhen", Vector2i(13, 15))
	for x in range(15, 19):
		w.place_belt(Vector2i(x, 15), Vector2i.RIGHT)
	w.place_building("lingtian", Vector2i(19, 12))
	w.place_belt(Vector2i(19, 13), Vector2i.DOWN)
	w.place_belt(Vector2i(19, 14), Vector2i.DOWN)
	w.place_building("danlu", Vector2i(19, 15))
	for x in range(21, 25):
		w.place_belt(Vector2i(x, 15), Vector2i.RIGHT)
	var room = w.place_building("xiulian", Vector2i(25, 15))
	w.assign_disciple(0, room)
	for i in range(ticks):
		w.step_tick()
	return w


# ---------------------------------------------------------------------
# 设置 v2 / 迁移
# ---------------------------------------------------------------------
func _test_settings_v2() -> void:
	var p := _abs(BASE.path_join("settings_a.json"))
	var s = SettingsStore.new(p)
	_check(s.autosave_minutes() == 5 and is_equal_approx(s.autosave_seconds(), 300.0), "settings default autosave is 5 minutes (300 s)")
	_check(s.get_string("display.window_mode") == "windowed" and s.get_string("display.window_size") == "1920x1080" and s.get_bool("display.vsync") == true and s.get_string("controls.pan_speed") == "standard", "fresh settings defaults match v2 schema")
	_check(SettingsStore.GROUP_ORDER == ["display", "controls", "save"] and SettingsStore.has_setting("save.autosave_interval"), "save group registered after controls")
	var save_entry: Dictionary = SettingsStore.entry("save.autosave_interval")
	_check(save_entry.get("default") == 5 and save_entry.get("group") == "save" and SettingsStore.choice_values("save.autosave_interval") == [1, 2, 5, 10], "autosave options are exactly 1/2/5/10 minutes with default 5")
	# 可选频率与下限 1 分钟
	for m in [1, 2, 5, 10]:
		_check(s.set_value("save.autosave_interval", m) == true and s.autosave_minutes() == m and is_equal_approx(s.autosave_seconds(), float(m * 60)), "autosave interval %d accepted" % m)
	# JSON 回读会把整数变浮点，所以整数值浮点 5.0 按整数 5 接受并归一化。
	_check(s.set_value("save.autosave_interval", 5.0) == true and s.autosave_minutes() == 5 and typeof(s.get_value("save.autosave_interval")) == TYPE_INT, "integral float 5.0 accepted as integer 5")
	for bad in [0, -1, 3, 60, "1", 5.5, null]:
		_check(s.set_value("save.autosave_interval", bad) == false, "autosave invalid value rejected: %s" % str(bad))
	_check(s.autosave_minutes() == 5 and s.set_value("save.autosave_interval", 2) == true, "set autosave 2 minutes persists")
	var s2 = SettingsStore.new(p)
	_check(s2.autosave_minutes() == 2 and typeof(s2.get_value("save.autosave_interval")) == TYPE_INT and s2.load_warning == "" and s2.migrated_from_version == 0, "v2 autosave round-trips as integer without warning")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p))
	_check(int(raw.get("schema_version", -1)) == 4 and raw["values"]["save.autosave_interval"] == 2 and raw["values"]["display.window_size"] == "1920x1080" and raw["values"]["display.art_pack"] == "inkvein_v1" and raw["values"]["display.ui_scale"] == "100", "settings JSON is schema v4 with rescaled UI default 100")
	_check(SettingsStore.choice_values("display.ui_scale") == ["75", "90", "100", "110", "125"], "UI scale choices are 75/90/100/110/125")
	for pair in [["75", 0.6], ["90", 0.72], ["100", 0.8], ["110", 0.88], ["125", 1.0]]:
		_check(s2.set_value("display.ui_scale", pair[0]) == true and is_equal_approx(s2.ui_scale_factor(), pair[1]), "UI scale %s maps to factor %.2f" % [pair[0], pair[1]])
	_check(s2.set_value("display.ui_scale", "80") == false and s2.get_string("display.ui_scale") == "125" and is_equal_approx(s2.ui_scale_factor(), 1.0), "legacy 80 option is rejected; invalid change keeps last valid scale")
	# v3 → v4：旧百分比档位重新定标，旧缩放不沿用；其他合法设置保留。
	_write_text(_abs(BASE.path_join("settings_v3.json")), JSON.stringify({"schema_version": 3, "values": {"display.ui_scale": "125", "display.window_mode": "fullscreen", "display.vsync": false, "controls.pan_speed": "slow", "save.autosave_interval": 2, "display.art_pack": "inkvein_v1"}}))
	var s3 = SettingsStore.new(_abs(BASE.path_join("settings_v3.json")))
	_check(s3.migrated_from_version == 3 and s3.load_warning == "" and s3.get_string("display.ui_scale") == "100" and is_equal_approx(s3.ui_scale_factor(), 0.8), "v3 scale resets to new 100%% default (factor 0.8)")
	_check(s3.get_bool("display.vsync") == false and s3.get_string("controls.pan_speed") == "slow" and s3.autosave_minutes() == 2 and s3.get_string("display.window_mode") == "fullscreen", "v3→v4 migration preserves unrelated valid settings")
	_write_text(_abs(BASE.path_join("settings_v4bad.json")), JSON.stringify({"schema_version": 4, "values": {"display.ui_scale": "7"}}))
	var s4bad = SettingsStore.new(_abs(BASE.path_join("settings_v4bad.json")))
	_check(s4bad.load_warning == "settings:invalid_value:display.ui_scale" and s4bad.get_string("display.ui_scale") == "100" and is_equal_approx(s4bad.ui_scale_factor(), 0.8), "v4 invalid UI scale falls back to 100%% default")
	# 手写 v2：整数写成浮点也能读回为 int
	_write_text(_abs(BASE.path_join("settings_float.json")), JSON.stringify({"schema_version": 2, "values": {"save.autosave_interval": 2.0}}))
	var sf = SettingsStore.new(_abs(BASE.path_join("settings_float.json")))
	_check(sf.autosave_minutes() == 2 and typeof(sf.get_value("save.autosave_interval")) == TYPE_INT and sf.load_warning == "", "JSON float 2.0 normalized to int autosave option")
	# v1 → v2 迁移
	var v1 := {"schema_version": 1, "values": {"display.window_mode": "fullscreen", "display.window_size": "1280x720", "display.vsync": false, "controls.pan_speed": "fast"}}
	_write_text(_abs(BASE.path_join("settings_v1.json")), JSON.stringify(v1))
	var sm = SettingsStore.new(_abs(BASE.path_join("settings_v1.json")))
	_check(sm.migrated_from_version == 1 and sm.load_warning == "" and sm.get_string("display.window_mode") == "fullscreen" and sm.get_bool("display.vsync") == false and sm.get_string("controls.pan_speed") == "fast", "v1 migration preserves valid mode/vsync/pan")
	_check(sm.get_string("display.window_size") == "1920x1080" and sm.autosave_minutes() == 5, "v1 migration resets old window size to 1920x1080 and adds default 5-minute autosave")
	var v1bad := {"schema_version": 1, "values": {"display.window_mode": "huge", "display.window_size": "1920x1080", "display.vsync": "yes", "controls.pan_speed": "warp", "save.autosave_interval": 1}}
	_write_text(_abs(BASE.path_join("settings_v1bad.json")), JSON.stringify(v1bad))
	var sb = SettingsStore.new(_abs(BASE.path_join("settings_v1bad.json")))
	_check(sb.migrated_from_version == 1 and sb.get_string("display.window_mode") == "windowed" and sb.get_bool("display.vsync") == true and sb.get_string("controls.pan_speed") == "standard", "v1 migration falls back invalid old values")
	_check(sb.get_string("display.window_size") == "1920x1080" and sb.autosave_minutes() == 5, "v1 migration does not import a stray autosave key")
	# 未知版本/坏文件
	_write_text(_abs(BASE.path_join("settings_v99.json")), JSON.stringify({"schema_version": 99, "values": {"display.window_size": "1280x720", "save.autosave_interval": 1}}))
	var s99 = SettingsStore.new(_abs(BASE.path_join("settings_v99.json")))
	_check(s99.load_warning == "settings:unsupported_version" and s99.get_string("display.window_size") == "1920x1080" and s99.autosave_minutes() == 5, "unsupported future settings fall back to v2 defaults")
	_write_text(_abs(BASE.path_join("settings_v2bad.json")), JSON.stringify({"schema_version": 2, "values": {"save.autosave_interval": 0, "display.window_size": "auto"}}))
	var sbad = SettingsStore.new(_abs(BASE.path_join("settings_v2bad.json")))
	_check(sbad.autosave_minutes() == 5 and sbad.load_warning == "settings:invalid_value:save.autosave_interval" and sbad.get_string("display.window_size") == "auto", "v2 invalid autosave falls back to default while valid auto window size kept")
	# 面板选项：auto 始终可用；小屏固定档隐藏并提示
	var packed: PackedScene = load("res://scenes/ui/settings_panel.tscn")
	var panel = packed.instantiate()
	tree_ref.root.add_child(panel)
	panel.bind(s)
	panel.screen_usable_override = Vector2i(800, 600)
	panel._refresh_values()
	_check(panel.is_choice_available("display.window_size", "auto") == true and panel.is_choice_available("display.window_size", "1920x1080") == false, "auto always available; fixed 1920 hidden on 800x600")
	var auto_btn: Button = null
	var big_btn: Button = null
	for row in panel._rows:
		if str(row["entry"]["key"]) == "display.window_size":
			_check(row["unavailable"].visible and row["unavailable"].text == Loc.t("settings.unavailable.window_size"), "unavailable current fixed size shows explicit notice")
			for item in row["buttons"]:
				if item["value"] == "auto":
					auto_btn = item["button"]
				elif item["value"] == "1920x1080":
					big_btn = item["button"]
	_check(auto_btn != null and auto_btn.visible and big_btn != null and not big_btn.visible, "auto visible, oversized fixed hidden: no unselectable gray choices")
	if auto_btn != null:
		auto_btn.pressed.emit()
	_check(s.get_string("display.window_size") == "auto", "pressing auto saves value")
	panel.screen_usable_override = Vector2i.ZERO
	panel._refresh_values()
	_check(not panel.is_choice_available("save.autosave_interval", 1) == false, "non-window settings unaffected by screen availability")
	tree_ref.root.remove_child(panel)
	panel.free()


func _test_window_sizes() -> void:
	_check(MainScript.resolve_window_size("auto", Vector2i(1600, 860)) == Vector2i(1600, 860), "auto fills usable screen")
	_check(MainScript.resolve_window_size("auto", Vector2i.ZERO) == Vector2i(1920, 1080), "auto fallback when headless/no usable rect")
	_check(MainScript.resolve_window_size("1920x1080", Vector2i(1600, 860)) == Vector2i(1600, 860), "1920x1080 clamped to smaller usable rect")
	_check(MainScript.resolve_window_size("1600x900", Vector2i(1920, 1080)) == Vector2i(1600, 900), "fixed 1600x900 kept when screen fits")
	_check(MainScript.resolve_window_size("1280x720", Vector2i.ZERO) == Vector2i(1280, 720), "fixed size kept when usable unknown")
	_check(MainScript.resolve_window_size("1920x1080", Vector2i(1024, 600)) == Vector2i(1024, 600), "fixed size clamped to 1024x600")
	_check(MainScript.resolve_window_size("garbage", Vector2i(1920, 1080)) == Vector2i(1920, 1080), "garbage fixed size falls back to 1920x1080")


# ---------------------------------------------------------------------
# SaveSystem 单元：槽位/原子写/往返/坏档/版本
# ---------------------------------------------------------------------
func _test_save_system() -> void:
	var dir := _abs(SAVE_DIR.path_join("unit"))
	if DirAccess.dir_exists_absolute(dir):
		_rm_tree(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var infos: Array = SaveSystem.list_slots(dir)
	_check(infos.size() == 4 and infos[0]["slot"] == "auto" and infos[1]["slot"] == "manual_1" and infos[2]["slot"] == "manual_2" and infos[3]["slot"] == "manual_3", "four slots in fixed order: auto + manual_1..3")
	var all_empty := true
	for info in infos:
		if bool(info["exists"]) or SaveSystem.slot_status(info) != "empty":
			all_empty = false
	_check(all_empty, "fresh directory reports all slots explicitly empty")
	_check(SaveSystem.slot_kind("auto") == "auto" and SaveSystem.slot_kind("manual_2") == "manual" and SaveSystem.slot_kind("slot_x") == "", "slot kinds are fixed")
	var empty_read: Dictionary = SaveSystem.read_slot(dir, "manual_1")
	_check(not bool(empty_read["ok"]) and bool(empty_read["empty"]) and str(empty_read["error"]) == "save:empty", "empty slot is not mistaken for a corrupt save")
	# 世界往返
	var w = _make_world(320)
	var t0 := 1770000000
	var res: Dictionary = SaveSystem.save_world(dir, "auto", w, t0)
	_check(bool(res["ok"]) and FileAccess.file_exists(SaveSystem.slot_path(dir, "auto")), "save_world writes auto slot")
	_check(not FileAccess.file_exists(SaveSystem.slot_path(dir, "auto") + ".tmp"), "atomic write leaves no temp file")
	var meta: Dictionary = res["meta"]
	_check(str(meta["slot"]) == "auto" and str(meta["kind"]) == "auto" and int(meta["saved_at"]) == t0 and str(meta["saved_at_text"]) != "" and int(meta["tick"]) == w.elapsed_ticks and int(meta["play_seconds"]) == int(w.elapsed_ticks * Defs.TICK), "meta records slot, timestamp, tick and play seconds")
	_check(meta.has("first_breakthrough") and meta.has("vein_awake") and int(meta["buildings"]) == w.buildings.size() and meta["disciples"].size() == 2 and meta["disciples"][0].has("realm") and meta["disciples"][0].has("cultivation"), "meta summary includes summary fields for slot list")
	# 保存期间不影响运行中的世界，且后续演化可继续
	var sig_before := w.state_signature()
	var readback: Dictionary = SaveSystem.read_slot(dir, "auto")
	_check(bool(readback["ok"]) and readback["meta"]["slot"] == "auto", "valid slot reads back as ok")
	var loaded: Dictionary = SaveSystem.load_world(dir, "auto")
	_check(bool(loaded["ok"]) and loaded["world"] is SimWorld, "load_world returns a fresh SimWorld instance")
	var w2 = loaded["world"]
	_check(w2 != w and w2.state_signature() == sig_before, "loaded world state signature matches saved world")
	_check(w.state_signature() == sig_before, "saving does not mutate the running world")
	for i in range(40):
		w.step_tick()
		w2.step_tick()
	_check(w2.state_signature() == w.state_signature(), "loaded world evolves identically for 40 more ticks")
	# 覆盖保存 + manual 槽
	_check(SaveSystem.save_world(dir, "manual_2", w, t0 + 60)["ok"], "manual_2 saved")
	var m2: Dictionary = SaveSystem.load_world(dir, "manual_2")
	_check(bool(m2["ok"]) and m2["world"].elapsed_ticks == w.elapsed_ticks, "manual slot stores latest world tick")
	# 非法槽位
	var bad_slot: Dictionary = SaveSystem.save_world(dir, "auto_2", w)
	_check(not bool(bad_slot["ok"]) and str(bad_slot["error"]) == "save:unknown_slot" and not FileAccess.file_exists(dir.path_join("auto_2.json")), "unknown slot rejected without writing")
	# 槽位状态列表
	infos = SaveSystem.list_slots(dir)
	_check(SaveSystem.slot_status(infos[0]) == "ok" and SaveSystem.slot_status(infos[1]) == "empty" and SaveSystem.slot_status(infos[2]) == "ok" and SaveSystem.slot_status(infos[3]) == "empty", "slot list reports mixed ok/empty states")
	# 损坏档：非 JSON、缺键、错误格式名、meta 槽位不符、世界校验失败
	var auto_file: String = SaveSystem.slot_path(dir, "manual_1")
	_write_text(auto_file, "{broken json")
	var bad: Dictionary = SaveSystem.read_slot(dir, "manual_1")
	_check(not bool(bad["ok"]) and not bool(bad["empty"]) and str(bad["error"]) == "save:corrupt", "non-JSON manual slot reported as corrupt, not empty")
	_check(SaveSystem.slot_status(SaveSystem.list_slots(dir)[1]) == "error", "corrupt slot list status is error")
	var good_text: String = FileAccess.get_file_as_string(SaveSystem.slot_path(dir, "manual_2"))
	var payload: Dictionary = JSON.parse_string(good_text)
	# 版本不兼容
	var unsupported: Dictionary = payload.duplicate(true)
	unsupported["format_version"] = SaveSystem.FORMAT_VERSION + 1
	_write_text(auto_file, JSON.stringify(unsupported))
	var ub: Dictionary = SaveSystem.read_slot(dir, "manual_1")
	_check(not bool(ub["ok"]) and str(ub["error"]) == "save:unsupported_version", "future format_version reported as unsupported_version")
	var lu: Dictionary = SaveSystem.load_world(dir, "manual_1")
	_check(not bool(lu["ok"]) and str(lu["error"]) == "save:unsupported_version" and lu.get("world") == null, "unsupported slot refuses load and yields no world")
	# 错误 format name
	var wrong_name: Dictionary = payload.duplicate(true)
	wrong_name["format"] = "some_other_game"
	_write_text(auto_file, JSON.stringify(wrong_name))
	_check(str(SaveSystem.read_slot(dir, "manual_1")["error"]) == "save:corrupt", "wrong format name reported as corrupt")
	# meta 槽位不符
	var mismatch: Dictionary = payload.duplicate(true)
	mismatch["meta"]["slot"] = "manual_3"
	_write_text(auto_file, JSON.stringify(mismatch))
	_check(str(SaveSystem.read_slot(dir, "manual_1")["error"]) == "save:corrupt", "meta.slot mismatch is rejected as corrupt")
	# 世界校验失败：负资源
	var neg: Dictionary = payload.duplicate(true)
	neg["world"]["stats"]["lingye"] = -5
	_write_text(auto_file, JSON.stringify(neg))
	var cr: Dictionary = SaveSystem.load_world(dir, "manual_1")
	_check(not bool(cr["ok"]) and str(cr["error"]) == "save:corrupt" and cr.get("world") == null, "sim validation failure rejected as corrupt without world")
	# 世界校验：未知建筑 kind / 非法弟子 / 丹炉未解锁配方 / 灵渠坏方向
	var bad_cases: Array = []
	var c1: Dictionary = payload.duplicate(true)
	c1["world"]["buildings"][0]["kind"] = "ufo"
	bad_cases.append(["unknown building kind", c1])
	var c2: Dictionary = payload.duplicate(true)
	c2["world"]["disciples"][0]["index"] = 1
	bad_cases.append(["disciple index mismatch", c2])
	var c3: Dictionary = payload.duplicate(true)
	c3["world"]["belts"][0]["dir_x"] = 0
	c3["world"]["belts"][0]["dir_y"] = 0
	bad_cases.append(["zero belt direction", c3])
	var c4: Dictionary = payload.duplicate(true)
	for b in c4["world"]["buildings"]:
		if b["kind"] == "danlu":
			b["recipe"] = "zhuji_dan"
	c4["world"]["sect_first_breakthrough_done"] = false
	c4["world"]["sect_first_reserved"] = false
	bad_cases.append(["locked pill recipe in save", c4])
	var c5: Dictionary = payload.duplicate(true)
	c5["world"].erase("tick")
	bad_cases.append(["missing tick", c5])
	var c6: Dictionary = payload.duplicate(true)
	c6["world"]["tick"] = "abc"
	bad_cases.append(["tick wrong type", c6])
	for case in bad_cases:
		_write_text(auto_file, JSON.stringify(case[1]))
		var rr: Dictionary = SaveSystem.read_slot(dir, "manual_1")
		_check(not bool(rr["ok"]) and not bool(rr["empty"]) and str(rr["error"]) == "save:corrupt", "rejects corrupt world (%s)" % str(case[0]))
	# 合法存档的验证分支不误杀
	_check(bool(SaveSystem.read_slot(dir, "manual_2")["ok"]), "valid manual slot still ok after corruption probes")
	# 删除
	_check(SaveSystem.delete_slot(dir, "manual_2") == true and not FileAccess.file_exists(SaveSystem.slot_path(dir, "manual_2")), "delete_slot removes manual save")
	_check(SaveSystem.delete_slot(dir, "manual_2") == true, "delete_slot on missing slot is idempotent")
	_check(SaveSystem.delete_slot(dir, "manual_x") == false, "delete_slot rejects unknown slot")
	# 渲染分层排序：同底边物品先于建筑；底边更高的物体后画；同底边同层按 x 升序、order 升序
	var a := {"kind": "item", "bottom_y": 100.0, "layer": 0, "x": 50.0, "order": 1}
	var b := {"kind": "building", "bottom_y": 100.0, "layer": 1, "x": 10.0, "order": 2}
	_check(ViewScript.drawable_before(a, b) == true and ViewScript.drawable_before(b, a) == false, "same bottom_y: item(0) before building(1)")
	var c := {"kind": "building", "bottom_y": 120.0, "layer": 1, "x": 0.0, "order": 0}
	_check(ViewScript.drawable_before(b, c) == true and ViewScript.drawable_before(c, b) == false, "higher bottom_y draws after lower bottom_y")
	var d1 := {"kind": "building", "bottom_y": 120.0, "layer": 1, "x": 5.0, "order": 0}
	var d2 := {"kind": "building", "bottom_y": 120.0, "layer": 1, "x": 9.0, "order": 0}
	_check(ViewScript.drawable_before(d1, d2) == true and ViewScript.drawable_before(d2, d1) == false, "same bottom_y and layer: smaller x draws first")


# ---------------------------------------------------------------------
# main 集成：菜单按钮可用性、自动存档节拍、手动存读档、坏档不覆盖当前世界
# ---------------------------------------------------------------------
func _spawn_main(settings_name: String) -> Node:
	var packed: PackedScene = load(MAIN_SCENE)
	if packed == null:
		_check(false, "T11 main scene loads")
		return null
	var scene: Node = packed.instantiate()
	scene.art_base_dir = "res://art"
	scene.settings_path_override = _abs(BASE.path_join(settings_name))
	scene.save_dir_override = SAVE_DIR
	tree_ref.root.add_child(scene)
	return scene


func _free_scene(scene: Node) -> void:
	if scene == null:
		return
	if scene.get_parent() != null:
		scene.get_parent().remove_child(scene)
	scene.free()


func _action_buttons(row_card: Control) -> Array:
	var box: VBoxContainer = row_card.get_child(0)
	var action_row: HBoxContainer = box.get_child(2)
	return action_row.get_children()


func _test_main_save_flow() -> void:
	var dir_abs := _abs(SAVE_DIR)
	if DirAccess.dir_exists_absolute(dir_abs):
		_rm_tree(dir_abs)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var scene := _spawn_main("settings_main.json")
	if scene == null:
		return
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.MENU and scene.world == null, "T11 boots to menu without world")
	_check(not scene.main_menu._btn_continue.visible and scene.main_menu._btn_load.visible, "fresh save directory hides Continue (no auto save) but keeps Load visible for inspecting empty slots")
	_check(scene.settings_store.autosave_minutes() == 5 and is_equal_approx(scene.settings_store.autosave_seconds(), 300.0), "main uses default 5-minute autosave")
	# 开始新局：清旧自动档，初始无自动档
	scene.main_menu.start_requested.emit()
	scene.paused = true
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PLAYING and scene.world != null, "start enters PLAYING")
	_check(not FileAccess.file_exists(SaveSystem.slot_path(_abs(SAVE_DIR), "auto")), "starting a new game clears old auto slot until first save")
	# 计时：299 秒不触发，满 300 秒触发一次并更新自动档
	scene._tick_autosave(299.0)
	_check(scene.autosave_count == 0 and not FileAccess.file_exists(SaveSystem.slot_path(_abs(SAVE_DIR), "auto")), "299 s does not trigger default 5-minute autosave")
	scene.world.place_building("lingtian", Vector2i(30, 16))
	scene._tick_autosave(1.0)
	_check(scene.autosave_count == 1 and FileAccess.file_exists(SaveSystem.slot_path(_abs(SAVE_DIR), "auto")), "300 s triggers autosave exactly at threshold")
	_check(scene.hud._toast.text == Loc.t("toast.auto_saved") and scene.hud._toast.visible, "autosave shows explicit feedback toast")
	var saved: Dictionary = SaveSystem.read_slot(_abs(SAVE_DIR), "auto")
	_check(bool(saved["ok"]) and saved["meta"]["tick"] == scene.world.elapsed_ticks and int(saved["meta"]["buildings"]) == scene.world.buildings.size(), "timer autosave captures current world")
	# 计时器独立于模拟暂停/速度：再次累计 300 秒才保存
	scene._tick_autosave(150.0)
	_check(scene.autosave_count == 1, "150 s after last autosave does not save early")
	scene.speed = 3
	scene._tick_autosave(150.0)
	_check(scene.autosave_count == 2, "second 300 s real-time window triggers another autosave regardless of speed")
	# 改设置到最低 1 分钟：60 秒触发；中途改值不丢已累计
	scene.settings_store.set_value("save.autosave_interval", 1)
	_check(scene.settings_store.autosave_seconds() == 60.0 and scene.settings_store.autosave_minutes() == 1, "settings allow 1-minute autosave")
	scene._autosave_elapsed = 0.0
	scene._tick_autosave(59.0)
	_check(scene.autosave_count == 2, "1-minute setting: 59 s no save")
	scene._tick_autosave(1.0)
	_check(scene.autosave_count == 3, "1-minute setting: 60 s saves")
	scene.settings_store.set_value("save.autosave_interval", 2)
	scene._autosave_elapsed = 0.0
	scene._tick_autosave(119.0)
	_check(scene.autosave_count == 3, "2-minute setting: 119 s no save")
	scene._tick_autosave(1.0)
	_check(scene.autosave_count == 4, "2-minute setting: 120 s saves")
	# 暂停/菜单期间不计时；打开暂停立即写自动档；继续后重新计时
	scene.world.place_building("lingtian", Vector2i(32, 16))
	scene._open_pause_menu()
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PAUSED and scene.pause_menu.visible and scene.pause_menu._btn_save.visible and scene.pause_menu._btn_load.visible, "pause menu exposes manual save and load")
	var paused_meta: Dictionary = SaveSystem.read_slot(_abs(SAVE_DIR), "auto")["meta"]
	_check(int(paused_meta["tick"]) == scene.world.elapsed_ticks and int(paused_meta["buildings"]) == scene.world.buildings.size(), "opening pause immediately writes fresh auto save")
	var count_at_pause: int = scene.autosave_count
	scene._tick_autosave(999.0)
	_check(scene.autosave_count == count_at_pause, "autosave timer does not tick while PAUSED")
	# 暂停 → 手动存档面板：auto 不可手写；空手动档有保存按钮；坏档明确标注
	scene.pause_menu.save_requested.emit()
	await tree_ref.process_frame
	var panel = scene.save_slots_panel
	_check(panel.visible and not scene.pause_menu.visible and panel.get_mode() == "save" and panel._rows.size() == 4, "pause save opens slot panel in save mode with four slots")
	_check(panel._title_label.text == Loc.t("save.panel.title.save") and panel._btn_back.text == Loc.t("save.panel.back"), "save panel chrome localized")
	var rows: Array = panel._rows_box.get_children()
	var auto_actions: Array = _action_buttons(rows[0])
	_check(auto_actions.size() == 1 and auto_actions[0] is Label and auto_actions[0].text == Loc.t("save.note.auto_managed"), "auto slot in save mode has no clickable button, only managed note")
	_check(panel._rows[0]["meta"].is_empty() == false and str(panel._rows[0]["meta"]["slot"]) == "auto", "auto slot lists valid meta")
	var m1_actions: Array = _action_buttons(rows[1])
	_check(m1_actions.size() == 1 and m1_actions[0] is Button and m1_actions[0].text == Loc.t("save.action.save_here"), "empty manual slot in save mode offers only a real save button")
	# 手动写 auto 被拒；手动写 manual_2 成功
	_check(scene.save_manual_slot("auto") == false and scene.save_manual_slot("manual_x") == false, "auto/unknown slot cannot be manually written")
	rows[2].get_child(0).get_child(2).get_child(0).pressed.emit()
	_check(FileAccess.file_exists(SaveSystem.slot_path(_abs(SAVE_DIR), "manual_2")) and bool(SaveSystem.read_slot(_abs(SAVE_DIR), "manual_2")["ok"]), "pressing manual_2 save button writes valid save")
	_check(panel._rows.size() == 4 and SaveSystem.slot_status(panel._rows[2]) == "ok", "save panel refreshes slot status after manual save")
	_check(SaveSystem.slot_status(panel._rows[1]) == "empty" and SaveSystem.slot_status(panel._rows[3]) == "empty", "other manual slots remain empty")
	# 保存后再改世界，然后从面板关闭回暂停
	var manual_sig: String = scene.world.state_signature()
	var manual_tick: int = scene.world.elapsed_ticks
	scene.world.place_building("lingtian", Vector2i(34, 16))
	_check(bool(SaveSystem.read_slot(_abs(SAVE_DIR), "manual_2")["ok"]), "manual_2 remains valid")
	panel.closed.emit()
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PAUSED and scene.pause_menu.visible and not panel.visible, "closing save panel returns to pause, still frozen")
	_check(SaveSystem.load_world(_abs(SAVE_DIR), "manual_2")["world"].state_signature() == manual_sig, "manual save froze the exact pre-mutation state")
	# 写坏 manual_1 与不兼容 manual_3
	var manual1_abs := SaveSystem.slot_path(_abs(SAVE_DIR), "manual_1")
	_write_text(manual1_abs, "{not a save")
	var valid_payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.slot_path(_abs(SAVE_DIR), "manual_2")))
	var future: Dictionary = valid_payload.duplicate(true)
	future["format_version"] = SaveSystem.FORMAT_VERSION + 1
	_write_text(SaveSystem.slot_path(_abs(SAVE_DIR), "manual_3"), JSON.stringify(future))
	# 读档面板
	scene.pause_menu.load_requested.emit()
	await tree_ref.process_frame
	_check(panel.visible and panel.get_mode() == "load" and not scene.pause_menu.visible, "pause load opens panel in load mode")
	rows = panel._rows_box.get_children()
	_check(_action_buttons(rows[0]).size() == 1 and _action_buttons(rows[0])[0] is Button and _action_buttons(rows[0])[0].text == Loc.t("save.action.load"), "valid auto slot offers load button")
	var r1box: VBoxContainer = rows[1].get_child(0)
	var r1_detail: Label = r1box.get_child(1)
	var r1_actions: Array = _action_buttons(rows[1])
	_check(r1_detail.text == Loc.t("save.state.corrupt") and r1_actions.size() == 1 and r1_actions[0] is Label and r1_actions[0].text == Loc.t("save.note.cannot_use"), "corrupt manual_1 clearly labeled, no clickable load button")
	var r3box: VBoxContainer = rows[3].get_child(0)
	var r3_detail: Label = r3box.get_child(1)
	_check(r3_detail.text == Loc.t("save.state.unsupported_version"), "future-version manual_3 clearly labeled unsupported_version")
	_check(_action_buttons(rows[3]).size() == 1 and _action_buttons(rows[3])[0] is Label, "unsupported slot has no clickable load button")
	# 读坏档：拒绝且保持 PAUSED、世界不变、面板仍开
	var before_sig: String = scene.world.state_signature()
	panel.load_requested.emit("manual_1")
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PAUSED and scene.world.state_signature() == before_sig and panel.visible and scene.last_save_error == "save:corrupt", "corrupt load refused; current world preserved; panel stays open")
	panel.load_requested.emit("manual_3")
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PAUSED and scene.world.state_signature() == before_sig and scene.last_save_error == "save:unsupported_version", "unsupported-version load refused with explicit error")
	# 读好档 manual_2：回到 PLAYING，世界=手动存的快照，工具/选择/暂停状态清空
	scene.tool_id = "belt"
	scene.selected = scene.world.buildings[0]
	scene.paused = true
	var manual_meta: Dictionary = SaveSystem.read_slot(_abs(SAVE_DIR), "manual_2")["meta"]
	var manual_buildings: int = int(manual_meta["buildings"])
	panel.load_requested.emit("manual_2")
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PLAYING and scene.hud.visible and scene.view.visible and not panel.visible and not scene.pause_menu.visible, "loading valid manual slot resumes PLAYING and closes panels")
	_check(scene.world.elapsed_ticks == manual_tick and scene.world.state_signature() == manual_sig, "loaded manual world matches saved snapshot")
	_check(scene.tool_id == "" and scene.selected == null and scene.view.tool_id == "" and scene.paused == false and scene.speed == 1 and scene._autosave_elapsed < 0.5 and scene.last_save_error == "", "load clears transient tool/selection/pause state and resets autosave clock")
	_check(scene.world.buildings.size() == manual_buildings, "loaded world has pre-mutation building count")
	scene.settings_store.set_value("save.autosave_interval", 1)
	_check(scene.is_world_interactive(), "after load gameplay is interactive")
	scene._tick_autosave(60.0)
	_check(scene.autosave_count == count_at_pause + 1, "autosave clock runs again after load (1-minute setting)")
	# 从暂停退出到主菜单：自动保存并回菜单；Continue 可见读取最新自动档，载入后等于离开时状态
	scene.paused = false
	scene.world.place_building("lingtian", Vector2i(36, 16))
	var left_sig: String = scene.world.state_signature()
	scene._open_pause_menu()
	var old_world = scene.world
	scene.pause_menu.main_menu_requested.emit()
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.MENU and scene.world == null and not scene.hud.visible and not scene.view.visible and scene.main_menu.visible, "return to menu releases world and shows menu")
	_check(scene.main_menu._btn_continue.visible and scene.main_menu._btn_load.visible, "menu shows Continue and Load once valid auto + slots exist")
	var auto_after_menu: Dictionary = SaveSystem.load_world(_abs(SAVE_DIR), "auto")
	_check(bool(auto_after_menu["ok"]) and auto_after_menu["world"].state_signature() == left_sig, "returning to menu writes fresh auto save of current world")
	scene.main_menu.continue_requested.emit()
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PLAYING and scene.world != null and scene.world != old_world and scene.world.state_signature() == left_sig, "Continue button loads auto slot back into PLAYING")
	_check(scene.hud.visible and scene.view.visible and scene.hud._title_label.text == Loc.t("game.title"), "Continue restores gameplay HUD and view")
	# 开始新局清旧自动档
	scene._open_pause_menu()
	scene.pause_menu.main_menu_requested.emit()
	await tree_ref.process_frame
	scene.main_menu.start_requested.emit()
	_check(scene.flow == scene.Flow.PLAYING and not FileAccess.file_exists(SaveSystem.slot_path(_abs(SAVE_DIR), "auto")), "new game clears old auto save")
	scene.paused = true
	# 主菜单读档面板：从菜单读取 manual_2
	scene._open_pause_menu()
	scene.pause_menu.main_menu_requested.emit()
	await tree_ref.process_frame
	scene.main_menu.load_requested.emit()
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.MENU and panel.visible and panel.get_mode() == "load" and not scene.main_menu.visible, "menu load opens read panel over menu")
	# 制造坏自动档：手动机读档面板中 auto 标损坏且不显示读取按钮
	_write_text(SaveSystem.slot_path(_abs(SAVE_DIR), "auto"), "{definitely broken")
	panel.refresh_list()
	rows = panel._rows_box.get_children()
	var a_detail: Label = rows[0].get_child(0).get_child(1)
	_check(a_detail.text == Loc.t("save.state.corrupt") and _action_buttons(rows[0]).size() == 1 and _action_buttons(rows[0])[0] is Label, "corrupt auto slot explicitly marked corrupt, no load button")
	panel.load_requested.emit("auto")
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.MENU and scene.world == null and scene.last_save_error == "save:corrupt" and panel.visible, "corrupt auto load from menu stays MENU with explicit error")
	panel.load_requested.emit("manual_2")
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PLAYING and scene.world != null and scene.world.state_signature() == manual_sig and not panel.visible, "loading manual slot from main menu enters PLAYING")
	# 回到菜单：损坏的自动档使 Continue 隐藏，但 Load 可见（可进去看坏档原因）
	scene._enter_main_menu()
	await tree_ref.process_frame
	_check(not scene.main_menu._btn_continue.visible and scene.main_menu._btn_load.visible, "corrupt auto hides Continue, keeps Load for inspecting explicit slot status")
	scene._handle_key(InputEventKey.new())
	# ESC 关闭读档面板回菜单
	scene.main_menu.load_requested.emit()
	await tree_ref.process_frame
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	scene._handle_key(esc)
	await tree_ref.process_frame
	_check(not panel.visible and scene.flow == scene.Flow.MENU and scene.main_menu.visible, "Esc closes slot panel back to main menu")
	_free_scene(scene)
	await tree_ref.process_frame


func _dir_has_entry_prefix(dir_abs: String, prefix: String) -> bool:
	var d := DirAccess.open(dir_abs)
	if d == null:
		return false
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if n.begins_with(prefix):
			d.list_dir_end()
			return true
		n = d.get_next()
	d.list_dir_end()
	return false


## 方案 A 回归：存档目录回退与探测、设置回退/恢复主路径、位置标注、退出二次确认、错误码。
func _test_fallback_resilience() -> void:
	print("-- fallback resilience (directories / settings / exit confirms) --")
	var root := _abs("user://test_save_fallback")
	if DirAccess.dir_exists_absolute(root):
		_rm_tree(root)
	DirAccess.make_dir_recursive_absolute(root)
	var blocker_file := root.path_join("blocker")
	_write_text(blocker_file, "not a directory")
	var bad_dir := blocker_file.path_join("saves")
	var bad_dir2 := blocker_file.path_join("saves2")
	var fallback_dir := root.path_join("fallback").path_join("saves")
	var world = _make_world(3)

	# ---- SaveSystem: probe/resolve/write/read/delete ----
	_check(SaveSystem.default_save_dirs().size() >= 2 and str(SaveSystem.default_save_dirs()[0]) == SaveSystem.DEFAULT_DIR, "fallback: default save dirs start with user://saves")
	var probe_bad: Dictionary = SaveSystem.probe_dir(bad_dir)
	_check(not bool(probe_bad.get("ok", false)) and int(probe_bad.get("err_code", 0)) != OK, "fallback: probe reports error code for non-directory blocker path")
	var probe_good: Dictionary = SaveSystem.probe_dir(fallback_dir)
	_check(bool(probe_good.get("ok", false)) and DirAccess.dir_exists_absolute(fallback_dir) and not _dir_has_entry_prefix(fallback_dir, ".iv_save_probe_"), "fallback: probe creates directory, cleans probe file, and succeeds")
	var save_res: Dictionary = SaveSystem.save_world(fallback_dir, "auto", world)
	var read_res: Dictionary = SaveSystem.read_slot(fallback_dir, "auto")
	_check(bool(save_res.get("ok", false)) and bool(read_res.get("ok", false)) and int(read_res["meta"]["tick"]) == 3, "fallback: world saves and reads back from absolute fallback directory")
	var resolve_bad_good: Dictionary = SaveSystem.resolve_dir([bad_dir, fallback_dir])
	_check(bool(resolve_bad_good.get("ok", false)) and str(resolve_bad_good.get("dir", "")) == fallback_dir and bool(resolve_bad_good.get("using_fallback", false)) and bool(resolve_bad_good.get("has_saves", false)), "fallback: resolver picks writable fallback containing valid save when primary is blocked")
	var primary_empty := root.path_join("primary_empty").path_join("saves")
	DirAccess.make_dir_recursive_absolute(primary_empty)
	var resolve_migrate: Dictionary = SaveSystem.resolve_dir([primary_empty, fallback_dir])
	_check(bool(resolve_migrate.get("ok", false)) and str(resolve_migrate.get("dir", "")) == fallback_dir and bool(resolve_migrate.get("using_fallback", true)), "fallback: existing valid fallback saves win over an empty writable primary")
	var resolve_all_bad: Dictionary = SaveSystem.resolve_dir([bad_dir, bad_dir2])
	_check(not bool(resolve_all_bad.get("ok", true)) and not bool(resolve_all_bad.get("writable", true)) and int(resolve_all_bad.get("err_code", 0)) != OK, "fallback: resolver reports failure and error code when all candidates are unwritable")
	var bad_save: Dictionary = SaveSystem.save_world(bad_dir, "manual_1", world)
	_check(not bool(bad_save.get("ok", true)) and int(bad_save.get("err_code", 0)) != OK, "fallback: failed world save returns concrete write error code")
	SaveSystem.delete_slot(fallback_dir, "auto")
	var resolve_empty_fb: Dictionary = SaveSystem.resolve_dir([primary_empty, fallback_dir])
	_check(str(resolve_empty_fb.get("dir", "")) == primary_empty and not bool(resolve_empty_fb.get("using_fallback", true)) and bool(resolve_empty_fb.get("ok", false)), "fallback: empty writable primary is chosen when fallback has no valid saves")

	# ---- SettingsStore: fallback write/read, newer-wins, recovery to primary, both-fail ----
	var s_block := blocker_file.path_join("settings.json")
	var s_fb := root.path_join("fallback").path_join("settings.json")
	var store = SettingsStore.new(s_block, s_fb)
	_check(store.set_value("controls.pan_speed", "fast") == true and store.using_fallback and store.active_path == s_fb and store.last_write_error == OK and FileAccess.file_exists(s_fb), "fallback: settings persist to fallback when primary is blocked and mark using_fallback")
	var store_reload = SettingsStore.new(s_block, s_fb)
	_check(store_reload.load_warning == "" and store_reload.using_fallback and store_reload.pan_multiplier() == SettingsStore.pan_factor("fast"), "fallback: fresh store reads settings back from fallback")
	# 主路径文件旧、回退文件更新：应按修改时间读回退；之后主路径可写时迁回。
	var primary_file := root.path_join("settings_primary").path_join("settings.json")
	var fallback_file2 := root.path_join("settings_fb2").path_join("settings.json")
	var primary_store = SettingsStore.new(primary_file)
	primary_store.set_value("controls.pan_speed", "slow")
	var fb_store = SettingsStore.new(fallback_file2)
	fb_store.set_value("controls.pan_speed", "fast")
	OS.delay_msec(1100)
	fb_store.set_value("save.autosave_interval", 2)
	var newer_store = SettingsStore.new(primary_file, fallback_file2)
	_check(newer_store.using_fallback and newer_store.pan_multiplier() == SettingsStore.pan_factor("fast") and newer_store.autosave_minutes() == 2, "fallback: newer valid fallback file is read over stale primary")
	newer_store.set_value("controls.pan_speed", "standard")
	var primary_raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(primary_file))
	_check(not newer_store.using_fallback and newer_store.active_path == primary_file and newer_store.last_write_error == OK and primary_raw["values"]["controls.pan_speed"] == "standard" and primary_raw["values"]["save.autosave_interval"] == 2, "fallback: once primary is writable again settings migrate back to canonical path")
	var both_store = SettingsStore.new(s_block, blocker_file.path_join("settings_b.json"))
	_check(both_store.set_value("controls.pan_speed", "fast") == true and both_store.get_string("controls.pan_speed") == "fast" and both_store.last_write_error != OK and both_store.load_warning == "settings:write_failed", "fallback: both settings paths blocked keeps in-memory change and reports write failure state")

	# ---- Main scene 1: real fallback save flow + UI location + successful quit ----
	var main_root := root.path_join("main")
	var main_bad := blocker_file.path_join("main_saves")
	var main_good := main_root.path_join("fallback").path_join("saves")
	var main_settings := main_root.path_join("fallback").path_join("settings.json")
	var packed: PackedScene = load(MAIN_SCENE)
	if packed == null:
		_check(false, "fallback: main scene loads")
		return
	var calls := {"quit": 0}
	var scene: Node = packed.instantiate()
	scene.art_base_dir = "res://art"
	scene.settings_path_override = main_settings
	scene.save_dir_candidates = [main_bad, main_good]
	scene.quit_sink = func() -> void: calls["quit"] = int(calls["quit"]) + 1
	tree_ref.root.add_child(scene)
	await tree_ref.process_frame
	_check(scene.active_save_dir == main_good and scene._is_fallback_save_dir() and scene._save_dir() == main_good, "fallback main: boot selects writable fallback candidate without override")
	scene.main_menu.start_requested.emit()
	scene.paused = true
	await tree_ref.process_frame
	scene.world.place_building("lingtian", Vector2i(30, 16))
	scene.settings_store.set_value("display.ui_scale", "125")
	await tree_ref.process_frame
	await tree_ref.process_frame
	scene._tick_autosave(300.0)
	var fb_auto: Dictionary = SaveSystem.read_slot(main_good, "auto")
	_check(scene.autosave_count == 1 and bool(fb_auto.get("ok", false)) and int(fb_auto["meta"]["buildings"]) == scene.world.buildings.size() and FileAccess.file_exists(main_good.path_join("auto.json")), "fallback main: timer autosave writes real valid file to fallback dir")
	scene._open_pause_menu()
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PAUSED and scene.pause_menu.visible and scene.pause_menu._notice_text == "", "fallback main: opening pause saves to fallback and shows no failure notice")
	scene._open_save_panel_save()
	await tree_ref.process_frame
	await tree_ref.process_frame
	var panel = scene.save_slots_panel
	var shown_dir: String = panel._location_display_path(main_good)
	var expected_location: String = Loc.tf("save.panel.location_fallback", [shown_dir])
	_check(panel.visible and panel._using_fallback and panel._location_label.visible and panel._location_label.text == expected_location and panel._location_label.text.contains("备用"), "fallback main: save panel labels the actual fallback directory (%s)" % panel._location_label.text)
	var bounds := Rect2(Vector2.ZERO, scene.get_viewport().get_visible_rect().size)
	var panel_rect: Rect2 = _first_panel(panel).get_global_rect()
	_check(_rect_inside(panel_rect, bounds) and _rect_inside(panel._location_label.get_global_rect(), panel_rect), "fallback main: panel with fallback location label fits viewport at 125%% (%s vs %s)" % [str(panel_rect), str(bounds)])
	var rows: Array = panel._rows_box.get_children()
	var actions: Array = _action_buttons(rows[1])
	_check(actions.size() == 1 and actions[0] is Button, "fallback main: manual save action remains clickable in fallback dir")
	if actions.size() == 1 and actions[0] is Button:
		actions[0].pressed.emit()
		await tree_ref.process_frame
		var fb_manual: Dictionary = SaveSystem.read_slot(main_good, "manual_1")
		_check(bool(fb_manual.get("ok", false)) and FileAccess.file_exists(main_good.path_join("manual_1.json")) and panel._status_label.text == Loc.t("save.panel.saved"), "fallback main: manual save actually writes valid manual_1 into fallback dir")
	panel.closed.emit()
	await tree_ref.process_frame
	scene.pause_menu.quit_requested.emit()
	await tree_ref.process_frame
	_check(int(calls["quit"]) == 1 and scene._quitting and bool(SaveSystem.read_slot(main_good, "auto").get("ok", false)), "fallback main: quit after successful auto save reaches quit sink")
	_free_scene(scene)
	await tree_ref.process_frame

	# ---- Main scene 2: failing exit/second confirmation/cancel/return/quit ----
	var calls2 := {"quit": 0}
	var scene2: Node = packed.instantiate()
	scene2.art_base_dir = "res://art"
	scene2.settings_path_override = root.path_join("fail_settings.json")
	scene2.save_dir_override = main_bad
	scene2.quit_sink = func() -> void: calls2["quit"] = int(calls2["quit"]) + 1
	tree_ref.root.add_child(scene2)
	await tree_ref.process_frame
	scene2.main_menu.start_requested.emit()
	scene2.paused = true
	await tree_ref.process_frame
	scene2._open_pause_menu()
	await tree_ref.process_frame
	_check(scene2.flow == scene2.Flow.PAUSED and scene2.last_save_err_code != 0 and scene2.pause_menu._notice_text == scene2._save_failed_text() and scene2.pause_menu._notice_text.contains(str(scene2.last_save_err_code)), "fallback failure: pause save failure shows error-code notice")
	# 关窗首次失败：暂停界面进入二次确认；取消后重置“二次关窗”状态。
	scene2._on_window_close_requested()
	_check(not scene2._quitting and int(calls2["quit"]) == 0 and scene2._close_quit_warned and scene2.pause_menu._pending_confirm == "force_quit" and scene2.pause_menu._confirm_box.visible, "fallback failure: first window close with failing save asks force-quit confirm in pause")
	scene2.pause_menu._on_confirm_cancel()
	_check(not scene2._close_quit_warned and not scene2.pause_menu.has_pending_confirm() and scene2.world != null and int(calls2["quit"]) == 0, "fallback failure: cancelling force confirm keeps game/progress intact and resets close warning")
	# 返回主菜单失败 → 二次确认（默认焦点取消）→ 取消不丢当前局。
	scene2.pause_menu._on_return_pressed()
	scene2.pause_menu._on_confirm_yes()
	await tree_ref.process_frame
	_check(scene2.flow == scene2.Flow.PAUSED and scene2.world != null and scene2.pause_menu._pending_confirm == "force_menu" and scene2.pause_menu._confirm_box.visible and scene2.pause_menu._confirm_label.text == Loc.tf("pause.confirm.force_return", [scene2.last_save_err_code]) and scene2.pause_menu._btn_confirm_yes.text == Loc.t("pause.confirm.force_return_yes"), "fallback failure: return-to-menu save failure asks force-return confirm with error code")
	scene2.pause_menu._on_confirm_cancel()
	_check(scene2.flow == scene2.Flow.PAUSED and scene2.world != null and not scene2._quitting and not scene2.pause_menu.has_pending_confirm(), "fallback failure: cancelling force-return keeps PAUSED and world")
	# 确认不保存返回 → 回主菜单、不真退出。
	scene2.pause_menu._on_return_pressed()
	scene2.pause_menu._on_confirm_yes()
	await tree_ref.process_frame
	scene2.pause_menu._on_confirm_yes()
	await tree_ref.process_frame
	_check(scene2.flow == scene2.Flow.MENU and scene2.world == null and scene2.main_menu.visible and not scene2.pause_menu.visible and int(calls2["quit"]) == 0, "fallback failure: confirmed force-return goes to main menu without quitting")
	# 新开一局后退出失败 → 二次确认 → 确认不保存退出 → 调 quit_sink。
	scene2.main_menu.start_requested.emit()
	scene2.paused = true
	await tree_ref.process_frame
	scene2._open_pause_menu()
	await tree_ref.process_frame
	scene2.pause_menu._on_quit_pressed()
	scene2.pause_menu._on_confirm_yes()
	await tree_ref.process_frame
	_check(scene2.flow == scene2.Flow.PAUSED and scene2.world != null and scene2.pause_menu._pending_confirm == "force_quit" and scene2.pause_menu._confirm_label.text == Loc.tf("pause.confirm.force_quit", [scene2.last_save_err_code]) and int(calls2["quit"]) == 0, "fallback failure: quit after failed save asks force-quit confirm with error code")
	scene2.pause_menu._on_confirm_yes()
	await tree_ref.process_frame
	_check(int(calls2["quit"]) == 1 and scene2._quitting, "fallback failure: confirmed force-quit calls quit sink exactly once")
	_free_scene(scene2)
	await tree_ref.process_frame

	# ---- Main scene 3: settings write failure visible + window close PLAYING ----
	var calls3 := {"quit": 0}
	var scene3: Node = packed.instantiate()
	scene3.art_base_dir = "res://art"
	scene3.settings_path_override = s_block
	scene3.save_dir_override = main_bad
	scene3.quit_sink = func() -> void: calls3["quit"] = int(calls3["quit"]) + 1
	tree_ref.root.add_child(scene3)
	await tree_ref.process_frame
	scene3._open_settings_from_menu()
	await tree_ref.process_frame
	scene3.settings_panel._on_choice_pressed("controls.pan_speed", "fast")
	_check(scene3.settings_store.get_string("controls.pan_speed") == "fast" and scene3.settings_panel._status_label.text == Loc.t("settings.write_failed") and scene3.settings_panel._status_label.get_theme_color("font_color") == UITheme.COL_DANGER, "fallback failure: settings apply in memory but show danger write-failure status when persistence fails")
	scene3.settings_panel._on_defaults_pressed()
	_check(scene3.settings_store.get_string("controls.pan_speed") == "standard" and scene3.settings_panel._status_label.text == Loc.t("settings.write_failed") and scene3.settings_panel._status_label.get_theme_color("font_color") == UITheme.COL_DANGER, "fallback failure: restore-defaults keeps danger write-failure status when persistence fails")
	scene3.settings_panel.closed.emit()
	await tree_ref.process_frame
	scene3.main_menu.start_requested.emit()
	scene3.paused = true
	await tree_ref.process_frame
	scene3._on_window_close_requested()
	await tree_ref.process_frame
	_check(not scene3._quitting and int(calls3["quit"]) == 0 and scene3.world != null and scene3._close_quit_warned and scene3.hud._toast.visible and scene3.hud._toast.text == scene3._save_failed_text() and scene3.hud._toast.text.contains(str(scene3.last_save_err_code)), "fallback failure: window close while playing with failing save stays in game and toasts error code")
	scene3._on_window_close_requested()
	await tree_ref.process_frame
	_check(int(calls3["quit"]) == 1 and scene3._quitting, "fallback failure: second window close after warning force-quits via sink")
	_free_scene(scene3)
	await tree_ref.process_frame


func _first_panel(node: Node) -> PanelContainer:
	if node is PanelContainer:
		return node as PanelContainer
	for child in node.get_children():
		var found: PanelContainer = _first_panel(child)
		if found != null:
			return found
	return null


func _rect_inside(inner: Rect2, outer: Rect2, tol: float = 0.75) -> bool:
	return inner.position.x >= outer.position.x - tol and inner.position.y >= outer.position.y - tol \
		and inner.end.x <= outer.end.x + tol and inner.end.y <= outer.end.y + tol


## R1 回归：125% 界面缩放边界、手动存档失败/成功可见反馈、关窗保存失败拦截、成功保存清除告警。
func _test_bugfix_regressions() -> void:
	_cleanup()
	var scene := _spawn_main("settings_fixes.json")
	if scene == null:
		return
	await tree_ref.process_frame
	var bounds := Rect2(Vector2.ZERO, scene.get_viewport().get_visible_rect().size)
	scene.settings_store.set_value("display.ui_scale", "125")
	await tree_ref.process_frame
	await tree_ref.process_frame
	_check(is_equal_approx(scene.settings_store.ui_scale_factor(), 1.0) and is_equal_approx(scene.hud.ui_scale_factor(), 1.0), "R1 new 125% UI scale applies factor 1.0 to menus and HUD immediately")
	_check(is_equal_approx(scene.hud._root.scale.x, 1.0), "R1 HUD root scales to 1.0 at new 125% (old 100% visual baseline)")
	var menu_rect: Rect2 = _first_panel(scene.main_menu).get_global_rect()
	_check(_rect_inside(menu_rect, bounds), "R1 main menu panel fits 640x360 viewport at 125%% (%s)" % str(menu_rect))
	scene._open_settings_from_menu()
	await tree_ref.process_frame
	await tree_ref.process_frame
	var settings_rect: Rect2 = _first_panel(scene.settings_panel).get_global_rect()
	_check(_rect_inside(settings_rect, bounds), "R1 settings panel fits at 125%% including bottom border (%s vs %s)" % [str(settings_rect), str(bounds)])
	scene.settings_panel.closed.emit()
	await tree_ref.process_frame
	scene.main_menu.start_requested.emit()
	scene.paused = true
	await tree_ref.process_frame
	scene._open_pause_menu()
	await tree_ref.process_frame
	scene.pause_menu._ask_confirm("menu")
	await tree_ref.process_frame
	await tree_ref.process_frame
	var pause_rect: Rect2 = _first_panel(scene.pause_menu).get_global_rect()
	_check(_rect_inside(pause_rect, bounds), "R1 pause confirm panel fits at 125%% (%s)" % str(pause_rect))
	_check(scene.pause_menu._btn_confirm_yes.visible and scene.pause_menu._btn_confirm_cancel.visible and not scene.pause_menu._btn_resume.visible, "R1 pause confirm shows only its two choices")
	scene.pause_menu.reset_confirm()
	scene._open_save_panel_save()
	await tree_ref.process_frame
	await tree_ref.process_frame
	var scaled_panel = scene.save_slots_panel
	var scaled_rect: Rect2 = _first_panel(scaled_panel).get_global_rect()
	_check(_rect_inside(scaled_rect, bounds), "R1 save panel fits 640x360 at 125%% including bottom border and location row (%s vs %s)" % [str(scaled_rect), str(bounds)])
	_check(scaled_panel._location_label.visible and scaled_panel._location_label.text != "" and _rect_inside(scaled_panel._location_label.get_global_rect(), scaled_rect), "R1 save panel location label is visible and inside panel at 125%")
	scaled_panel.closed.emit()
	await tree_ref.process_frame
	# 自动档文件此时已存在；把保存“目录”指向这个普通文件，确保任何手动/自动写入稳定失败。
	var invalid_dir: String = SAVE_DIR + "/auto.json"
	_check(FileAccess.file_exists(_abs(invalid_dir)), "R1 invalid-dir fixture: auto slot is a regular file")
	scene.save_dir_override = invalid_dir
	scene._on_window_close_requested()
	var expected_fail_text: String = scene._save_failed_text()
	_check(not scene._quitting and scene.world != null and scene._close_quit_warned and scene.pause_menu._notice_text == expected_fail_text and expected_fail_text.contains(str(scene.last_save_err_code)) and scene.last_save_err_code > 0, "R1 window close with failing save stays in game and shows visible failure notice with error code")
	_check(scene.pause_menu._pending_confirm == "force_quit" and scene.pause_menu._confirm_box.visible, "R1 failed close asks a second confirmation before discarding unsaved progress")
	scene._open_save_panel_save()
	await tree_ref.process_frame
	var panel = scene.save_slots_panel
	_check(panel.visible and panel.get_mode() == "save" and panel._rows.size() == 4, "R1 save panel opens even when save directory is unwritable")
	var bad_rows: Array = panel._rows_box.get_children()
	var bad_actions: Array = _action_buttons(bad_rows[1])
	_check(bad_actions.size() == 1 and bad_actions[0] is Button, "R1 unwritable dir still lists manual slots for feedback")
	if bad_actions.size() == 1 and bad_actions[0] is Button:
		bad_actions[0].pressed.emit()
		await tree_ref.process_frame
		_check(scene.flow == scene.Flow.PAUSED and scene.world != null and scene.last_save_error != "" and panel.visible, "R1 failed manual save keeps game frozen, world intact and panel open")
		var expected_manual_fail: String = scene._manual_save_failed_text()
		_check(panel._status_label.text == expected_manual_fail and expected_manual_fail.contains(str(scene.last_save_err_code)) and scene.last_save_err_code > 0 and panel._status_color == UITheme.COL_DANGER, "R1 failed manual save shows danger feedback with error code instead of doing nothing")
	# 恢复可写目录：手动档真正落盘，给出成功反馈，并清除关窗告警标记。
	scene.save_dir_override = SAVE_DIR
	panel.closed.emit()
	await tree_ref.process_frame
	scene.pause_menu.save_requested.emit()
	await tree_ref.process_frame
	panel = scene.save_slots_panel
	var good_rows: Array = panel._rows_box.get_children()
	var good_actions: Array = _action_buttons(good_rows[1])
	_check(good_actions.size() == 1 and good_actions[0] is Button, "R1 writable dir lists manual_1 save button")
	if good_actions.size() == 1 and good_actions[0] is Button:
		good_actions[0].pressed.emit()
		await tree_ref.process_frame
		var manual_abs := SaveSystem.slot_path(_abs(SAVE_DIR), "manual_1")
		_check(FileAccess.file_exists(manual_abs) and bool(SaveSystem.read_slot(_abs(SAVE_DIR), "manual_1")["ok"]), "R1 manual save click actually writes valid save")
		_check(panel._status_label.text == Loc.t("save.panel.saved") and panel._status_color == UITheme.COL_GOLD, "R1 manual save success shows confirmation feedback")
		_check(scene.last_save_error == "" and not scene._close_quit_warned, "R1 successful manual save clears prior failure/warning state")
		_check(SaveSystem.slot_status(panel._rows[1]) == "ok", "R1 successful manual save refreshes slot list to valid state")
	# 读档失败也必须给可见反馈。
	panel.set_status_message("")
	panel.load_requested.emit("missing_slot")
	await tree_ref.process_frame
	_check(panel.visible and scene.flow == scene.Flow.PAUSED and panel._status_label.text == Loc.t("save.panel.load_failed"), "R1 rejected load keeps panel open and displays failure feedback")
	_free_scene(scene)
	await tree_ref.process_frame
