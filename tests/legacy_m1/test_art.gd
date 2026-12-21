extends RefCounted
## T8/T9：墨青灵脉单美术包严格加载 + 主菜单/暂停/设置/错误页流程回归。
## - 真实包加载：结构/灵渠/物品/地貌齐全、锚点、尺寸、名称；
## - 严格失败：缺文件/坏尺寸/坏地貌/坏清单/重复 id/坏路径 → 整包失败、资源清空、错误码可读；
## - 运行期切换：坏包不污染当前画面，修好后 reload 成功；
## - 主流程：MENU → PLAYING → PAUSED ↔ SETTINGS，菜单期间输入隔离、无世界操作；
## - 设置：SCHEMA 驱动行、每个可见选项可点、小屏隐藏放不下的窗口档位并明确提示、持久化/重置/坏文件回退；
## - 美术加载失败页：统一拦在菜单前、重试/F9 成功后回主菜单；游戏内 F9 坏包保留原画面并 toast。

const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const ArtLibrary := preload("res://scripts/render/art_library.gd")
const SettingsStore := preload("res://scripts/app/settings_store.gd")
const MAIN_SCENE := "res://scenes/main.tscn"
const PACK_SRC := "res://art/inkvein_v1"
const FIX_PATH := "user://test_art_fixture"

var passed: int = 0
var failed: int = 0
var tree_ref: SceneTree = null
var _fixture: String = ""


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func run_all(tree: SceneTree) -> int:
	print("== T8 art pack (strict, inkvein only) ==")
	tree_ref = tree
	_test_real_pack()
	_test_missing_base()
	await _test_strict_failures()
	await _test_runtime_switch_and_reload()
	print("== T9 menus, settings, pause, art-error flow ==")
	await _test_menu_and_settings_flow()
	await _test_ingame_reload_and_pause()
	await _test_art_error_boot_and_retry()
	await _test_map_lock_mask_and_navigation()
	_cleanup_fixture()
	return failed


# ---------------------------------------------------------------------
# 文件工具
# ---------------------------------------------------------------------
func _copy_tree(src: String, dst: String) -> void:
	DirAccess.make_dir_recursive_absolute(dst)
	var d := DirAccess.open(src)
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if not d.current_is_dir():
			DirAccess.copy_absolute(src.path_join(n), dst.path_join(n))
		elif n != "." and n != "..":
			_copy_tree(src.path_join(n), dst.path_join(n))
		n = d.get_next()
	d.list_dir_end()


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


func _read_text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func _write_text(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _read_json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _write_json(path: String, data: Variant) -> void:
	_write_text(path, JSON.stringify(data, "\t"))


func _src_abs() -> String:
	return ProjectSettings.globalize_path(PACK_SRC)


## 重建干净的 fixture：<FIX_PATH>/inkvein_v1 是有效墨青包副本。
func _reset_fixture() -> String:
	if _fixture != "":
		_rm_tree(_fixture)
	_fixture = ProjectSettings.globalize_path(FIX_PATH)
	DirAccess.make_dir_recursive_absolute(_fixture)
	_copy_tree(_src_abs(), _fixture.path_join("inkvein_v1"))
	return _fixture.path_join("inkvein_v1")


func _cleanup_fixture() -> void:
	var abs_path := ProjectSettings.globalize_path(FIX_PATH)
	if DirAccess.dir_exists_absolute(abs_path):
		_rm_tree(abs_path)
	_fixture = ""


func _manifest_entry(manifest: Dictionary, group: String, key_field: String, id_value: String) -> Dictionary:
	var arr: Variant = manifest.get("assets", {}).get(group, [])
	if typeof(arr) == TYPE_ARRAY:
		for entry in arr:
			if typeof(entry) == TYPE_DICTIONARY and str(entry.get(key_field, "")) == id_value:
				return entry
	return {}


func _copy_atlas_to(dir_path: String) -> void:
	var m: Variant = _read_json(_src_abs().path_join("pack.json"))
	var rel := str(m["assets"]["terrain"]["atlas"])
	DirAccess.copy_absolute(_src_abs().path_join(rel), dir_path.path_join(rel))


# ---------------------------------------------------------------------
# T8 真实包与严格失败
# ---------------------------------------------------------------------
func _test_real_pack() -> void:
	var a = ArtLibrary.new("res://art")
	_check(a.is_ready() and not a.load_failed and a.last_error == "", "T8 real pack loads cleanly (err '%s')" % a.last_error)
	_check(a.active_pack == "inkvein_v1" and a.pack_name.contains("墨青灵脉"), "T8 real pack identity is inkvein_v1 / 墨青灵脉")
	_check(a.issues.is_empty(), "T8 real pack has no issues (%s)" % str(a.issues))
	var req_struct: Array[String] = ArtLibrary.required_structure_ids()
	_check(a.structures.size() == req_struct.size(), "T8 real pack has every required structure (%d/%d)" % [a.structures.size(), req_struct.size()])
	for sid in req_struct:
		_check(a.structures.has(sid) and a.structure_anchors.has(sid) and typeof(a.structure_anchors[sid]) == TYPE_VECTOR2, "T8 structure texture + anchor: " + sid)
	_check(a.structures.has("danlu") and a.structures["danlu"].get_size() == Vector2(48, 56), "T8 danlu texture 48x56 loaded from pack")
	_check(a.structures.has("lingtian") and a.structures["lingtian"].get_size() == Vector2(24, 32), "T8 lingtian texture 24x32 loaded from pack")
	var req_belts: Array[String] = ArtLibrary.required_belt_dirs()
	for d in req_belts:
		_check(a.belts.has(d) and a.belt_images.has(d) and a.belt_images[d] is Image and a.belt_images[d].get_size() == Vector2i(16, 16), "T8 belt direction texture+image: " + d)
	var req_items: Array[String] = ArtLibrary.required_item_ids()
	_check(a.items.size() == req_items.size(), "T8 real pack has every item (%d)" % a.items.size())
	for iid in req_items:
		_check(a.items.has(iid) and a.items[iid].get_size() == Vector2(16, 16), "T8 item texture 16x16: " + iid)
	_check(a.terrain != null and a.terrain.get_size() == Vector2(768, 512), "T8 terrain atlas assembled 768x512")
	_check(a.belt_images["right"].get_pixel(0, 0).a == 0.0 or a.belt_images["right"].get_width() == 16, "T8 belt texture readable")


func _test_missing_base() -> void:
	var empty_base := ProjectSettings.globalize_path("user://test_art_missing_base")
	_rm_tree(empty_base)
	DirAccess.make_dir_recursive_absolute(empty_base)
	var b = ArtLibrary.new(empty_base)
	_check(not b.is_ready() and b.load_failed and b.active_pack == "", "T8 missing pack: not ready, failed, no active pack")
	_check(b.last_error == "pack:missing:inkvein_v1", "T8 missing pack error code (got '%s')" % b.last_error)
	_check(b.terrain == null and b.structures.is_empty() and b.items.is_empty() and b.belts.is_empty(), "T8 missing pack leaves no partial assets")
	_rm_tree(empty_base)


func _test_strict_failures() -> void:
	# 1) 缺建筑 PNG
	var dir := _reset_fixture()
	var m: Dictionary = _read_json(dir.path_join("pack.json"))
	var danlu_rel := str(_manifest_entry(m, "structures", "id", "danlu")["path"])
	DirAccess.remove_absolute(dir.path_join(danlu_rel))
	var a = ArtLibrary.new(_fixture)
	_check(not a.is_ready() and a.load_failed and a.active_pack == "", "T8 missing building PNG fails whole pack")
	_check(a.last_error == "asset:structures:danlu:missing", "T8 missing building error code (got '%s')" % a.last_error)
	_check(a.structures.is_empty() and a.items.is_empty() and a.terrain == null, "T8 failed load discards partial structures/items/terrain")

	# 2) 物品尺寸不对
	dir = _reset_fixture()
	m = _read_json(dir.path_join("pack.json"))
	var lingye_rel := str(_manifest_entry(m, "items", "id", "lingye")["path"])
	var im := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	im.fill(Color(1, 0, 0, 1))
	im.save_png(dir.path_join(lingye_rel))
	a = ArtLibrary.new(_fixture)
	_check(a.load_failed and a.last_error == "asset:items:lingye:bad_size:8x8", "T8 wrong-size item fails (got '%s')" % a.last_error)
	_check(a.items.is_empty() and a.terrain == null and a.structures.is_empty(), "T8 wrong-size item clears all assets")

	# 3) 地貌缺失
	dir = _reset_fixture()
	m = _read_json(dir.path_join("pack.json"))
	var atlas_rel := str(m["assets"]["terrain"]["atlas"])
	DirAccess.remove_absolute(dir.path_join(atlas_rel))
	a = ArtLibrary.new(_fixture)
	_check(a.load_failed and a.last_error == "terrain:atlas_missing", "T8 missing terrain atlas fails (got '%s')" % a.last_error)
	_check(a.terrain == null and a.structures.is_empty(), "T8 missing terrain clears assets")

	# 4) 地貌布局引用了不存在的图块索引
	dir = _reset_fixture()
	m = _read_json(dir.path_join("pack.json"))
	var layout_rel := str(m["assets"]["terrain"]["layout"])
	var layout: Dictionary = _read_json(dir.path_join(layout_rel))
	layout["grid"][0][0] = 999
	_write_json(dir.path_join(layout_rel), layout)
	a = ArtLibrary.new(_fixture)
	_check(a.load_failed and a.last_error == "terrain:bad_tile_index:0,0", "T8 bad layout tile index fails (got '%s')" % a.last_error)
	_check(a.terrain == null, "T8 bad layout leaves no terrain texture")

	# 5) 图集尺寸与清单不符
	dir = _reset_fixture()
	m = _read_json(dir.path_join("pack.json"))
	m["assets"]["terrain"]["atlas_size"] = [64, 32]
	_write_json(dir.path_join("pack.json"), m)
	a = ArtLibrary.new(_fixture)
	_check(a.load_failed and a.last_error == "terrain:atlas_bad_size", "T8 terrain atlas size mismatch fails (got '%s')" % a.last_error)

	# 6) 坏 schema / id 不符 / 非 JSON
	dir = _reset_fixture()
	m = _read_json(dir.path_join("pack.json"))
	m["schema"] = "other-schema"
	_write_json(dir.path_join("pack.json"), m)
	a = ArtLibrary.new(_fixture)
	_check(a.load_failed and a.last_error == "pack:bad_schema:inkvein_v1", "T8 bad manifest schema fails (got '%s')" % a.last_error)
	dir = _reset_fixture()
	m = _read_json(dir.path_join("pack.json"))
	m["pack_id"] = "classic"
	_write_json(dir.path_join("pack.json"), m)
	a = ArtLibrary.new(_fixture)
	_check(a.load_failed and a.last_error == "pack:id_mismatch:inkvein_v1", "T8 manifest id mismatch fails (got '%s')" % a.last_error)
	dir = _reset_fixture()
	_write_text(dir.path_join("pack.json"), "{ not valid json")
	a = ArtLibrary.new(_fixture)
	_check(a.load_failed and a.last_error == "pack:invalid_manifest:inkvein_v1", "T8 invalid manifest JSON fails (got '%s')" % a.last_error)
	_check(a.last_error != "" and a.issues.has(a.last_error), "T8 fatal code is included in issues")

	# 7) 重复建筑 id
	dir = _reset_fixture()
	m = _read_json(dir.path_join("pack.json"))
	var first: Dictionary = m["assets"]["structures"][0].duplicate(true)
	m["assets"]["structures"].append(first)
	_write_json(dir.path_join("pack.json"), m)
	a = ArtLibrary.new(_fixture)
	_check(a.load_failed and a.last_error == "asset:structures:lingyan_a:duplicate_id", "T8 duplicate structure id fails (got '%s')" % a.last_error)

	# 8) 清单路径逃逸 / 缺失素材数组
	dir = _reset_fixture()
	m = _read_json(dir.path_join("pack.json"))
	m["assets"]["structures"][0]["path"] = "../evil.png"
	_write_json(dir.path_join("pack.json"), m)
	a = ArtLibrary.new(_fixture)
	_check(a.load_failed and a.last_error == "asset:structures:lingyan_a:bad_path", "T8 path traversal in manifest rejected (got '%s')" % a.last_error)
	dir = _reset_fixture()
	m = _read_json(dir.path_join("pack.json"))
	m["assets"].erase("items")
	_write_json(dir.path_join("pack.json"), m)
	a = ArtLibrary.new(_fixture)
	_check(a.load_failed and a.last_error == "assets:items:not_array", "T8 missing items array fails (got '%s')" % a.last_error)
	_check(a.is_ready() == false and a.terrain == null, "T8 missing items array discards terrain too")

	# 9) 运行时切换另一个有效美术包：坏包失败保留旧画面，修复后切包成功；切回墨青包可用。
	dir = _reset_fixture()
	a = ArtLibrary.new(_fixture)
	_check(a.is_ready() and a.active_pack == "inkvein_v1", "T8 fixture copy loads cleanly")
	var alt := _fixture.path_join("alt_pack")
	_copy_tree(dir, alt)
	var alt_manifest: Dictionary = _read_json(alt.path_join("pack.json"))
	alt_manifest["pack_id"] = "alt_pack"
	alt_manifest["style"] = {"name": "Alt Pack / 测试包"}
	_write_json(alt.path_join("pack.json"), alt_manifest)
	DirAccess.remove_absolute(alt.path_join(atlas_rel))
	_check(a.switch_pack(alt) == false, "T8 switch to broken pack fails")
	_check(a.last_error == "terrain:atlas_missing", "T8 failed switch records error (got '%s')" % a.last_error)
	_check(a.active_pack == "inkvein_v1" and a.is_ready() and a.terrain != null and a.structures.size() == ArtLibrary.required_structure_ids().size(), "T8 failed switch preserves current pack visuals")
	var kept_terrain = a.terrain
	var kept_danlu = a.structures["danlu"]
	_copy_atlas_to(alt)
	_check(a.switch_pack(alt) == true, "T8 switch to repaired alt pack succeeds")
	_check(a.active_pack == "alt_pack" and a.last_error == "" and a.is_ready() and a.terrain != kept_terrain, "T8 successful switch replaces active pack and clears error")
	_check(a.structures["danlu"] != kept_danlu, "T8 successful switch replaces textures")
	_check(a.switch_pack(dir) == true and a.active_pack == "inkvein_v1", "T8 switch back to inkvein_v1 works")
	await tree_ref.process_frame


func _test_runtime_switch_and_reload() -> void:
	var dir := _reset_fixture()
	var a = ArtLibrary.new(_fixture)
	_check(a.is_ready() and a.active_pack == "inkvein_v1", "T8 reload fixture loads")
	var m: Dictionary = _read_json(dir.path_join("pack.json"))
	var atlas_rel := str(m["assets"]["terrain"]["atlas"])
	var old_terrain = a.terrain
	# 破坏当前目录后 reload_current：保留旧画面，只是加载失败
	DirAccess.remove_absolute(dir.path_join(atlas_rel))
	_check(a.reload_current() == false, "T8 reload_current fails on missing atlas")
	_check(a.last_error == "terrain:atlas_missing", "T8 reload failure exposes error (got '%s')" % a.last_error)
	_check(a.active_pack == "inkvein_v1" and a.terrain == old_terrain and a.is_ready() and a.structures.size() == ArtLibrary.required_structure_ids().size(), "T8 failed reload keeps old terrain/structures/ready")
	_check(a.issues.is_empty(), "T8 failed reload keeps old issues clean")
	_copy_atlas_to(dir)
	_check(a.reload_current() == true, "T8 reload_current succeeds after repair")
	_check(a.last_error == "" and a.terrain != old_terrain and a.terrain != null, "T8 successful reload swaps terrain and clears error")
	# 破坏后显式 load_active：整库失败并清空
	DirAccess.remove_absolute(dir.path_join(atlas_rel))
	_check(a.load_active() == false, "T8 load_active fails on broken pack")
	_check(a.load_failed and a.last_error == "terrain:atlas_missing" and a.active_pack == "" and a.terrain == null and a.structures.is_empty() and a.items.is_empty() and a.belts.is_empty(), "T8 failed load_active leaves library empty/unavailable")
	await tree_ref.process_frame


# ---------------------------------------------------------------------
# T9 主菜单 / 设置 / 暂停
# ---------------------------------------------------------------------
func _make_key(keycode: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	return ev


func _find_setting_button(panel, key: String, value: Variant) -> Button:
	for row in panel._rows:
		for item in row["buttons"]:
			if str(row["entry"]["key"]) == key and typeof(item["value"]) == typeof(value) and item["value"] == value:
				return item["button"]
	return null


## 复算 Camera2D 在 1× 下的合法夹取位置（默认视口 ≠ 1280×720 时中心会不同）。
func _expected_view_center() -> Vector2:
	var vp: Vector2 = tree_ref.root.get_visible_rect().size
	var half: Vector2 = vp * 0.5
	var map_px := Vector2(Defs.MAP_SIZE.x * Defs.TILE, Defs.MAP_SIZE.y * Defs.TILE)
	var pos := Vector2(320.0, 224.0)
	if map_px.x <= half.x * 2.0:
		pos.x = map_px.x * 0.5
	else:
		pos.x = clampf(pos.x, half.x, map_px.x - half.x)
	if map_px.y <= half.y * 2.0:
		pos.y = map_px.y * 0.5
	else:
		pos.y = clampf(pos.y, half.y, map_px.y - half.y)
	return pos


func _spawn_main(art_base: String = "res://art", settings_path: String = "") -> Node:
	var packed: PackedScene = load(MAIN_SCENE)
	if packed == null:
		_check(false, "T9 main scene loads")
		return null
	var scene: Node = packed.instantiate()
	scene.art_base_dir = art_base
	scene.settings_path_override = settings_path if settings_path != "" else ProjectSettings.globalize_path(FIX_PATH.path_join("menu_settings_test.json"))
	if scene.settings_path_override != "" and not scene.settings_path_override.begins_with("user://"):
		scene.settings_path_override = "user://test_art_fixture/menu_settings_test.json"
	tree_ref.root.add_child(scene)
	return scene


func _free_scene(scene: Node) -> void:
	if scene == null:
		return
	if scene.get_parent() != null:
		scene.get_parent().remove_child(scene)
	scene.free()


func _test_menu_and_settings_flow() -> void:
	_reset_fixture()
	var settings_abs := _fixture.path_join("settings_flow.json")
	var scene := _spawn_main("res://art", "user://test_art_fixture/settings_flow.json")
	if scene == null:
		return
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.MENU, "T9 boots into main menu")
	_check(scene.main_menu.visible and not scene.hud.visible and not scene.view.visible, "T9 menu shown; gameplay hidden")
	_check(not scene.pause_menu.visible and not scene.settings_panel.visible and not scene.art_error_screen.visible, "T9 only main menu visible at boot")
	_check(scene.world == null and not scene.is_world_interactive(), "T9 no world editable before starting")
	_check(not scene.can_interact_cell(Vector2i(8, 6)), "T9 no map cell interactive in menu")
	# 菜单期间输入全部隔离
	scene._handle_key(_make_key(KEY_1))
	scene._handle_key(_make_key(KEY_P))
	scene._handle_key(_make_key(KEY_ESCAPE))
	scene._handle_key(_make_key(KEY_SPACE))
	_check(scene.flow == scene.Flow.MENU and scene.tool_id == "" and scene.world == null, "T9 game keys ignored in main menu")
	_check(scene.hud._tool_buttons["belt"].text == Loc.tf("hud.toolbar.button", [1, Defs.tool_label("belt")]), "T9 toolbar exists behind menu")
	_check(scene.hud._title_label.text == Loc.t("game.title"), "T9 title text localized")

	# 从主菜单进设置
	scene.main_menu.settings_requested.emit()
	await tree_ref.process_frame
	var panel = scene.settings_panel
	_check(scene.flow == scene.Flow.MENU and scene._settings_open and panel.visible and not scene.main_menu.visible, "T9 main-menu settings opens panel over menu")
	_check(panel._rows.size() == SettingsStore.SCHEMA.size(), "T9 settings rows are SCHEMA-driven (%d/%d)" % [panel._rows.size(), SettingsStore.SCHEMA.size()])
	_check(panel._title.text == Loc.t("settings.title") and panel._btn_back.text == Loc.t("settings.back") and panel._btn_defaults.text == Loc.t("settings.restore_defaults"), "T9 settings chrome localized")
	# 每个可见选项可用：逐个按下控件并核对 store 值
	for row in panel._rows:
		var key := str(row["entry"]["key"])
		for item in row["buttons"]:
			var btn: Button = item["button"]
			_check(btn.text != "" and btn.visible, "T9 setting button visible with label: %s=%s" % [key, str(item["value"])])
			btn.pressed.emit()
			_check(scene.settings_store.get_value(key) == item["value"], "T9 pressing '%s'=%s updates store" % [key, str(item["value"])])
			_check(btn.button_pressed, "T9 pressed button reflects current value: %s=%s" % [key, str(item["value"])])
	# 选择一组非默认值并核对即时生效/落盘
	var b_fs := _find_setting_button(panel, "display.window_mode", "fullscreen")
	var b_1600 := _find_setting_button(panel, "display.window_size", "1600x900")
	var b_off := _find_setting_button(panel, "display.vsync", false)
	var b_fast := _find_setting_button(panel, "controls.pan_speed", "fast")
	_check(b_fs != null and b_1600 != null and b_off != null and b_fast != null, "T9 setting controls exist for persisted set")
	if b_fs != null:
		b_fs.pressed.emit()
		b_1600.pressed.emit()
		b_off.pressed.emit()
		b_fast.pressed.emit()
	var store = scene.settings_store
	_check(store.get_string("display.window_mode") == "fullscreen" and store.get_string("display.window_size") == "1600x900" and store.get_bool("display.vsync") == false and store.get_string("controls.pan_speed") == "fast", "T9 store holds chosen values")
	_check(is_equal_approx(store.pan_multiplier(), 1.5), "T9 pan speed fast multiplier applied")
	_check(FileAccess.file_exists(settings_abs), "T9 settings saved to JSON")
	var saved: Variant = _read_json(settings_abs)
	_check(typeof(saved) == TYPE_DICTIONARY and int(saved.get("schema_version", -1)) == SettingsStore.SCHEMA_VERSION and saved["values"]["display.window_size"] == "1600x900", "T9 persisted JSON schema+values correct")
	# 非法值拒绝
	_check(store.set_value("display.window_size", "9999x9999") == false and store.get_string("display.window_size") == "1600x900", "T9 invalid window size rejected without changing value")
	_check(store.set_value("nope.key", 1) == false, "T9 unknown setting rejected")
	# 新 store 重新读取
	var reloaded = SettingsStore.new(settings_abs)
	_check(reloaded.get_string("controls.pan_speed") == "fast" and reloaded.get_bool("display.vsync") == false and reloaded.load_warning == "", "T9 new store reloads persisted values cleanly")
	_check(reloaded.autosave_minutes() == 10 and typeof(reloaded.get_value("save.autosave_interval")) == TYPE_INT and reloaded.migrated_from_version == 0, "T9 v2 settings round-trip integer autosave option without migration")
	# 屏幕太小：放不下的窗口档位被隐藏，当前放不下的档位有明确提示
	panel.screen_usable_override = Vector2i(1280, 720)
	panel._refresh_values()
	var s1280 := _find_setting_button(panel, "display.window_size", "1280x720")
	var s1600 := _find_setting_button(panel, "display.window_size", "1600x900")
	var s1920 := _find_setting_button(panel, "display.window_size", "1920x1080")
	_check(s1280 != null and s1280.visible, "T9 1280x720 window option stays visible on 1280x720 screen")
	var sauto := _find_setting_button(panel, "display.window_size", "auto")
	_check(sauto != null and sauto.visible and panel.is_choice_available("display.window_size", "auto"), "T9 auto window size is always available regardless of screen size")
	_check(s1600 != null and s1920 != null and not s1600.visible and not s1920.visible, "T9 oversized window options hidden (not shown-but-unselectable)")
	_check(not panel.is_choice_available("display.window_size", "1920x1080"), "T9 availability API reports 1920x1080 unavailable")
	for row in panel._rows:
		if str(row["entry"]["key"]) == "display.window_size":
			_check(row["title"].is_visible_in_tree(), "T9 row title remains visible with unavailable notice")
			_check(row["unavailable"].visible and row["unavailable"].text == Loc.t("settings.unavailable.window_size"), "T9 unavailable current size shows explicit notice")
	# 把窗口尺寸选成可见的 1280x720：仅可见选项可操作，选中即合法
	s1280.pressed.emit()
	_check(store.get_string("display.window_size") == "1280x720" and s1280.button_pressed and not s1600.button_pressed, "T9 visible window choice is selectable and clears mismatch")
	panel.screen_usable_override = Vector2i.ZERO
	panel._refresh_values()
	_check(s1600.visible and s1920.visible, "T9 all window sizes visible when screen is unknown/large")
	# 默认恢复
	panel._btn_defaults.pressed.emit()
	_check(store.values == SettingsStore.defaults(), "T9 restore defaults resets every value")
	_check(store.get_string("display.window_mode") == "windowed" and store.get_string("display.window_size") == "1920x1080" and store.get_bool("display.vsync") == true and store.get_string("controls.pan_speed") == "standard" and store.autosave_minutes() == 5, "T9 restored defaults match SCHEMA")
	_check(is_equal_approx(store.pan_multiplier(), 1.0), "T9 pan multiplier restored")
	_check(panel._status_label.text == Loc.t("settings.restored_defaults"), "T9 restore gives explicit feedback")
	# 坏文件回退默认不崩溃
	_write_text(settings_abs, "{ broken settings")
	var bad_store = SettingsStore.new(settings_abs)
	_check(bad_store.load_warning == "settings:invalid_json" and bad_store.values == SettingsStore.defaults(), "T9 corrupt settings file falls back to defaults with warning")
	_write_json(settings_abs, {"schema_version": 99, "values": {"display.window_size": "1600x900"}})
	bad_store = SettingsStore.new(settings_abs)
	_check(bad_store.load_warning == "settings:unsupported_version" and bad_store.get_string("display.window_size") == "1920x1080" and bad_store.autosave_minutes() == 5, "T9 unsupported settings version ignored")
	# 返回主菜单
	panel._btn_back.pressed.emit()
	await tree_ref.process_frame
	_check(not scene._settings_open and scene.flow == scene.Flow.MENU and scene.main_menu.visible and not panel.visible, "T9 closing settings from menu returns to main menu")
	# 从菜单开始新局
	scene.main_menu.start_requested.emit()
	scene.paused = true
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PLAYING and scene.world != null, "T9 start from menu enters PLAYING with fresh world")
	_check(scene.hud.visible and scene.view.visible and not scene.main_menu.visible, "T9 gameplay visible after start, menu hidden")
	_check(scene.is_world_interactive() and scene.can_interact_cell(Vector2i(8, 6)), "T9 map cells interactive in PLAYING")
	_check(scene.world.buildings.size() == 3 and scene.world.has_building_kind("lingyan_a") and scene.world.has_building_kind("lingyan_b") and scene.world.has_building_kind("quanyan") and not scene.world.vein_awake, "T9 new game world is clean: only the three fixed landmarks (lingyan_a / dormant lingyan_b / dormant quanyan)")
	_check(scene.speed == 1 and scene.paused == true, "T9 new game starts at normal speed")
	_check(scene.hud._title_label.text == Loc.t("game.title"), "T9 in-game HUD title correct")
	# 主菜单设置只能在 MENU 打开
	scene._open_settings_from_menu()
	_check(not scene._settings_open and not panel.visible, "T9 menu settings blocked while PLAYING")
	scene._open_settings_from_pause()
	_check(not scene._settings_open and not panel.visible, "T9 pause settings blocked while PLAYING")
	# free
	_free_scene(scene)
	await tree_ref.process_frame


func _test_ingame_reload_and_pause() -> void:
	_reset_fixture()
	var dir := _fixture.path_join("inkvein_v1")
	var scene := _spawn_main(_fixture, "user://test_art_fixture/settings_ingame.json")
	if scene == null:
		return
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.MENU and scene.art.is_ready() and scene.art.active_pack == "inkvein_v1", "T9 fixture main boots to menu with fixture art")
	scene.main_menu.start_requested.emit()
	scene.paused = true
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PLAYING and scene.view.art == scene.art and scene.view._texture != null, "T9 fixture game renders real pack terrain")
	# 键盘工具/暂停
	scene._handle_key(_make_key(KEY_1))
	_check(scene.tool_id == "belt", "T9 key 1 selects belt in PLAYING")
	scene._handle_key(_make_key(KEY_ESCAPE))
	_check(scene.tool_id == "" and scene.flow == scene.Flow.PLAYING, "T9 Esc first clears tool, does not open pause")
	scene._handle_key(_make_key(KEY_P))
	_check(scene.flow == scene.Flow.PAUSED and scene.pause_menu.visible and not scene.hud.visible and not scene.view.visible, "T9 P opens pause menu and hides gameplay")
	_check(not scene.is_world_interactive() and not scene.can_interact_cell(Vector2i(8, 6)) and scene.tool_id == "", "T9 pause blocks world interaction")
	scene._handle_key(_make_key(KEY_1))
	scene._handle_key(_make_key(KEY_P))
	_check(scene.flow == scene.Flow.PAUSED and scene.tool_id == "", "T9 gameplay keys ignored while paused")
	# 暂停 → 设置 → 返回暂停
	scene.pause_menu.settings_requested.emit()
	await tree_ref.process_frame
	var panel = scene.settings_panel
	_check(scene.flow == scene.Flow.PAUSED and scene._settings_open and panel.visible and not scene.pause_menu.visible, "T9 pause settings shown while world remains frozen")
	_check(panel._title.text == Loc.t("settings.title"), "T9 pause settings panel localized")
	scene._handle_key(_make_key(KEY_ESCAPE))
	await tree_ref.process_frame
	_check(not scene._settings_open and scene.flow == scene.Flow.PAUSED and scene.pause_menu.visible and not panel.visible, "T9 closing pause settings returns to pause menu, still PAUSED")
	_check(scene.world != null and scene.view.visible == false, "T9 gameplay still hidden after settings closed to pause")
	scene._handle_key(_make_key(KEY_ESCAPE))
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PLAYING and not scene.pause_menu.visible and scene.hud.visible and scene.view.visible, "T9 Esc on pause resumes game")
	_check(scene.is_world_interactive(), "T9 world interactive again after resume")
	# 游戏内 F9 坏包：保留原画面，toast，错误页不出现
	var old_terrain = scene.view._texture
	var old_art_terrain = scene.art.terrain
	var atlas_rel := str(_read_json(dir.path_join("pack.json"))["assets"]["terrain"]["atlas"])
	DirAccess.remove_absolute(dir.path_join(atlas_rel))
	scene._handle_key(_make_key(KEY_F9))
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PLAYING and scene.hud.visible and not scene.art_error_screen.visible, "T9 F9 broken pack keeps game running, no error page")
	_check(scene.view._texture == old_terrain and scene.art.terrain == old_art_terrain and scene.art.is_ready(), "T9 F9 broken pack keeps previous art on screen")
	_check(scene.art.last_error == "terrain:atlas_missing", "T9 F9 broken pack records error code")
	_check(scene.hud._toast.text == Loc.t("toast.art_reload_failed"), "T9 F9 broken pack shows failure toast (got '%s')" % scene.hud._toast.text)
	_copy_atlas_to(dir)
	scene._handle_key(_make_key(KEY_F9))
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PLAYING and scene.art.last_error == "" and scene.art.is_ready(), "T9 F9 after repair reloads cleanly, stays PLAYING")
	_check(scene.view._texture != old_terrain and scene.view._texture != null, "T9 F9 successful reload swaps view texture")
	_check(scene.hud._toast.text == Loc.t("toast.art_reloaded"), "T9 F9 successful reload shows toast")
	# 暂停 → 返回主菜单 → 重新开始：新世界、干净的暂停/选择状态
	scene.tool_id = "belt"
	scene._handle_key(_make_key(KEY_P))
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PAUSED and scene.pause_menu.visible, "T9 pause opened before returning to menu")
	var old_world = scene.world
	scene.pause_menu.main_menu_requested.emit()
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.MENU and scene.main_menu.visible and not scene.hud.visible and not scene.view.visible and not scene.pause_menu.visible, "T9 returning to menu shows only main menu")
	_check(scene.tool_id == "" and scene.selected == null and not scene.is_world_interactive(), "T9 return to menu clears tool/selection and blocks world")
	_check(scene.pause_menu.visible == false and not scene._settings_open, "T9 pause/settings closed after return to menu")
	scene.main_menu.start_requested.emit()
	scene.paused = true
	_check(scene.world != null and scene.world != old_world and scene.world.buildings.size() == 3 and scene.world.elapsed_ticks == 0, "T9 starting again creates a clean new world")
	_check(scene.flow == scene.Flow.PLAYING and scene.is_world_interactive(), "T9 second start is interactive")
	# 暂停 → 恢复 → 回主菜单（手动验证 freeze）
	_free_scene(scene)
	await tree_ref.process_frame


func _test_art_error_boot_and_retry() -> void:
	var base_abs := ProjectSettings.globalize_path("user://test_art_error_base")
	_rm_tree(base_abs)
	DirAccess.make_dir_recursive_absolute(base_abs)
	var scene := _spawn_main(base_abs, "user://test_art_fixture/settings_error.json")
	if scene == null:
		return
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.ART_ERROR, "T9 missing real pack boots to dedicated ART_ERROR page")
	_check(scene.art_error_screen.visible and not scene.main_menu.visible and not scene.hud.visible and not scene.view.visible and not scene.pause_menu.visible and not scene.settings_panel.visible, "T9 ART_ERROR shows only error page")
	_check(not scene.art.is_ready() and scene.art.last_error == "pack:missing:inkvein_v1", "T9 error page has concrete failure reason")
	_check(scene.art_error_screen.error_code() == "pack:missing:inkvein_v1", "T9 error screen receives error code")
	_check(scene.art_error_screen._reason_label.text == Loc.t("error.reason.pack_missing") and scene.art_error_screen._detail_label.text == Loc.tf("error.detail", ["pack:missing:inkvein_v1"]), "T9 error page localized reason + concrete detail")
	_check(scene.art_error_screen._btn_retry.text == Loc.t("error.retry") and scene.art_error_screen._btn_quit.text == Loc.t("error.quit"), "T9 error page buttons localized")
	_check(scene.art_error_screen.localized_reason("asset:items:qi:missing") == Loc.t("error.reason.asset_invalid"), "T9 error reason maps asset failures")
	_check(scene.art_error_screen.localized_reason("terrain:atlas_missing") == Loc.t("error.reason.terrain_invalid"), "T9 error reason maps terrain failures")
	_check(scene.art_error_screen.localized_reason("pack:bad_schema:inkvein_v1") == Loc.t("error.reason.pack_invalid"), "T9 error reason maps manifest failures")
	_check(scene.art_error_screen.localized_reason("pack:unknown_failure") == Loc.t("error.reason.unknown"), "T9 error reason maps unknown failures")
	# 错误页期间不能开始游戏或偷偷交互
	scene._handle_key(_make_key(KEY_1))
	scene._handle_key(_make_key(KEY_P))
	scene._handle_key(_make_key(KEY_ESCAPE))
	_check(scene.flow == scene.Flow.ART_ERROR and scene.tool_id == "" and scene.world == null, "T9 game keys ignored on error page")
	_check(not scene.start_new_game(false), "T9 start_new_game refuses while art is unavailable")
	_check(scene.flow == scene.Flow.ART_ERROR and scene.art_error_screen.visible, "T9 failed start stays on error page")
	# 重试仍失败：留在错误页，不崩溃
	scene.art_error_screen.retry_requested.emit()
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.ART_ERROR and scene.art_error_screen.visible and not scene.art_error_screen._detail_label.text.is_empty(), "T9 retry with missing pack stays on error page")
	# 把有效墨青包放到 art 根下的子文件夹 inkvein_v1，按 F9 重试成功回主菜单
	_copy_tree(_src_abs(), base_abs.path_join("inkvein_v1"))
	scene._handle_key(_make_key(KEY_F9))
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.MENU and scene.main_menu.visible and not scene.art_error_screen.visible, "T9 F9 on error page with repaired pack enters main menu")
	_check(scene.art.is_ready() and scene.art.active_pack == "inkvein_v1" and scene.art.terrain != null, "T9 retry loads pack into ArtLibrary")
	_check(scene.art_error_screen.error_code() == "pack:missing:inkvein_v1", "T9 error screen retains last error for diagnostics")
	scene.main_menu.start_requested.emit()
	scene.paused = true
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PLAYING and scene.view.art == scene.art and scene.view._texture != null, "T9 repaired pack can start a visible game")
	_free_scene(scene)
	await tree_ref.process_frame
	_rm_tree(base_abs)


# ---------------------------------------------------------------------
# T10 不可用区遮罩/锁定与镜头导航
# ---------------------------------------------------------------------
func _test_map_lock_mask_and_navigation() -> void:
	print("== T10 blocked terrain / locked landmarks / navigation ==")
	_reset_fixture()
	var scene := _spawn_main("res://art", "user://test_art_fixture/map_lock_settings.json")
	if scene == null:
		return
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.MENU and not scene.can_interact_cell(Vector2i(20, 5)), "T10 menu blocks map interaction")
	_check(not scene.begin_pan_drag(Vector2(400.0, 300.0)), "T10 menu rejects pan drag")
	scene.start_new_game(false)
	await tree_ref.process_frame
	var w = scene.world
	var cam: Camera2D = scene.camera
	var view = scene.view
	_check(scene.flow == scene.Flow.PLAYING and scene.can_interact_cell(Vector2i(20, 5)), "T10 buildable interior cell interactive")
	for blocked in [Vector2i(0, 0), Vector2i(6, 0), Vector2i(40, 23)]:
		_check(not scene.can_interact_cell(blocked), "T10 blocked terrain cell not interactive: %s" % str(blocked))
	# 渲染层：生成永久暗色斜纹 + 锁标的遮罩纹理，可建格完全透明（不挡视线），可建格不被覆盖。
	_check(view._terrain_mask != null, "T10 terrain mask texture exists")
	if view._terrain_mask != null:
		var img: Image = view._terrain_mask.get_image()
		_check(img != null and img.get_size() == Vector2i(Defs.MAP_SIZE.x * Defs.TILE, Defs.MAP_SIZE.y * Defs.TILE), "T10 terrain mask covers full map at pixel size")
		if img != null:
			var corner_fill: Color = img.get_pixel(1, 0)
			var corner_hatch: Color = img.get_pixel(0, 0)
			var corner_lock: Color = img.get_pixel(8, 8)
			_check(corner_fill.a > 0.8 and corner_hatch.a > 0.5 and corner_hatch != corner_fill, "T10 blocked corner covered by dark fill and lighter hatch")
			_check(corner_lock.a > 0.8 and corner_lock != corner_fill and corner_lock != corner_hatch, "T10 blocked corner carries visible lock glyph pixels")
			_check(img.get_pixel(40 * 16 + 1, 23 * 16 + 0).a > 0.8, "T10 right-bottom rock cell covered")
			_check(img.get_pixel(20 * 16 + 8, 5 * 16 + 8).a == 0.0, "T10 buildable cell is not darkened or locked")
			_check(img.get_pixel(Defs.LINGYAN_A_ORIGIN.x * 16 + 8, Defs.LINGYAN_A_ORIGIN.y * 16 + 8).a == 0.0, "T10 unlocked landmark cell stays clear")
			# 全图 48×32 不变量：遮罩与可交互性必须与模拟层的 blocked 规则逐格一致，
			# 不允许出现“看得见却选不了”或“盖住了却能点”的格子。
			var mask_mismatch := 0
			var interact_mismatch := 0
			for cy in range(Defs.MAP_SIZE.y):
				for cx in range(Defs.MAP_SIZE.x):
					var cell := Vector2i(cx, cy)
					var blocked_here: bool = w.is_terrain_blocked(cell)
					var masked_here: bool = img.get_pixel(cx * Defs.TILE, cy * Defs.TILE).a > 0.5
					if masked_here != blocked_here:
						mask_mismatch += 1
					if scene.can_interact_cell(cell) == blocked_here:
						interact_mismatch += 1
			_check(mask_mismatch == 0, "T10 all 1536 cells: mask alpha iff terrain blocked")
			_check(interact_mismatch == 0, "T10 all 1536 cells: interactable iff not terrain blocked")
	# 左键点封印地标：不选中、不铺灵渠，给出解锁条件 toast。
	scene.selected = null
	scene._on_left_click_tile(Defs.LINGYAN_B_ORIGIN)
	_check(scene.selected == null and scene.hud._toast.text == Loc.t("toast.landmark_locked.lingyan_b") and scene.hud._toast.visible, "T10 locked lingyan_b click explains seal, selects nothing")
	scene._on_left_click_tile(Defs.VEIN_ORIGIN)
	_check(scene.selected == null and scene.hud._toast.text == Loc.t("toast.landmark_locked.quanyan"), "T10 locked quanyan click explains seal, selects nothing")
	scene._on_left_click_tile(Defs.LINGYAN_A_ORIGIN)
	_check(scene.selected == w.building_at(Defs.LINGYAN_A_ORIGIN), "T10 unlocked lingyan_a click selects normally")
	scene.selected = null
	# 灵渠工具：不能压到封印地标或岩地；可建格正常铺。
	scene._set_tool("belt")
	scene._on_left_click_tile(Defs.VEIN_ORIGIN)
	_check(scene.selected == null and not w.belts.has(Defs.VEIN_ORIGIN) and scene.hud._toast.text == Loc.t("toast.landmark_locked.quanyan"), "T10 belt tool cannot be placed on sealed landmark")
	scene._on_left_click_tile(Vector2i(40, 23))
	_check(not w.belts.has(Vector2i(40, 23)), "T10 belt tool cannot be placed on blocked rock terrain")
	scene.tool_id = ""
	# 右键不再拆除：只退出当前鼠标状态（建造工具/选中/拆除模式），回到默认选择与拖动。
	scene._set_tool("belt")
	scene._handle_right_click()
	_check(scene.tool_id == "" and scene.selected == null and not scene._dragging_belt and w.building_at(Defs.VEIN_ORIGIN) != null, "T10 right-click exits belt tool into neutral mouse mode without demolishing")
	_check(w.place_building("lingtian", Vector2i(30, 16)) != null, "T10 test lingtian placed")
	scene._handle_key(_make_key(KEY_BACKSPACE))
	_check(scene.is_demolish_mode() and scene.hud._mode_panel.visible and scene.hud._mode_label.text == Loc.t("hud.demolish.banner"), "T10 Backspace enters demolish mode with visible mode banner")
	scene._handle_demolish_press(Vector2i(30, 16))
	scene._handle_demolish_release()
	_check(w.building_at(Vector2i(30, 16)) == null and scene.is_demolish_mode(), "T10 left click demolishes a single building while staying in demolish mode")
	scene._handle_demolish_press(Defs.VEIN_ORIGIN)
	scene._handle_demolish_release()
	_check(w.building_at(Defs.VEIN_ORIGIN) != null, "T10 sealed landmark refuses demolish and stays intact")
	# 长按左键拖出矩形：只拆框内建筑/灵渠，框外保留；短按不进入框选。
	var box_a = w.place_building("lingtian", Vector2i(29, 18))
	var box_b = w.place_building("lingtian", Vector2i(31, 18))
	var box_keep = w.place_building("lingtian", Vector2i(33, 18))
	var belt_in: bool = w.place_belt(Vector2i(30, 18), Vector2i.RIGHT)
	var belt_out: bool = w.place_belt(Vector2i(32, 18), Vector2i.RIGHT)
	_check(box_a != null and box_b != null and box_keep != null and belt_in and belt_out, "T10 box-demolish fixtures placed")
	scene._handle_demolish_press(Vector2i(29, 18))
	scene._demolish_update_hold(0.10, Vector2i(31, 18))
	_check(scene._demolish_press_active and not scene._demolish_selecting, "T10 holding left button below threshold does not start box selection")
	scene._demolish_update_hold(0.30, Vector2i(31, 18))
	_check(scene._demolish_selecting and scene.view.demolish_box == Rect2i(29, 18, 3, 1), "T10 long hold draws inclusive 3x1 demolish box")
	scene._handle_demolish_release()
	_check(w.building_at(Vector2i(29, 18)) == null and w.building_at(Vector2i(31, 18)) == null and not w.belts.has(Vector2i(30, 18)), "T10 box release demolishes buildings and belt inside box")
	_check(w.building_at(Vector2i(33, 18)) != null and w.belts.has(Vector2i(32, 18)), "T10 box release keeps buildings and belt outside box")
	_check(not scene._demolish_press_active and not scene._demolish_selecting and scene.view.demolish_box == Rect2i() and scene.is_demolish_mode(), "T10 box release clears selection overlay but stays in demolish mode")
	scene._handle_right_click()
	_check(not scene.is_demolish_mode() and not scene.hud._mode_panel.visible and not scene.view.demolish_mode and scene.view.demolish_box == Rect2i(), "T10 right-click exits demolish mode and clears its visual state")
	# 首位筑基解锁：左键可选中泉眼与灵眼·乙。
	w.sect_first_breakthrough_done = true
	scene._on_left_click_tile(Defs.LINGYAN_B_ORIGIN)
	_check(scene.selected == w.building_at(Defs.LINGYAN_B_ORIGIN), "T10 breakthrough unlocks lingyan_b selection")
	scene._on_left_click_tile(Defs.VEIN_ORIGIN)
	_check(scene.selected == w.building_at(Defs.VEIN_ORIGIN), "T10 breakthrough unlocks quanyan selection")
	scene.selected = null
	# 暂停/设置期间输入隔离，返回游戏恢复；拖拽状态不泄漏。
	scene._open_pause_menu()
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PAUSED and not scene.can_interact_cell(Vector2i(20, 5)) and not scene.begin_pan_drag(Vector2(600.0, 400.0)), "T10 pause blocks cell interaction and pan drag")
	scene._resume_from_pause()
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PLAYING and scene.can_interact_cell(Vector2i(20, 5)), "T10 resume restores interaction")
	scene._open_pause_menu()
	await tree_ref.process_frame
	scene._open_settings_from_pause()
	await tree_ref.process_frame
	_check(scene.settings_panel.visible and not scene.pause_menu.visible and not scene.is_world_interactive() and not scene.begin_pan_drag(Vector2(600.0, 400.0)), "T10 settings from pause keeps gameplay input blocked")
	scene.settings_panel.closed.emit()
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PAUSED and scene.pause_menu.visible and not scene.settings_panel.visible and not scene.is_world_interactive(), "T10 closing settings returns to PAUSED (not directly to gameplay)")
	scene._resume_from_pause()
	await tree_ref.process_frame
	_check(scene.flow == scene.Flow.PLAYING, "T10 resumes again after settings closed")
	# 镜头：2× → 3× 以屏幕锚点 (800,300) 为不动点；世界坐标映射保持不变。
	var vp: Vector2 = scene.get_viewport().get_visible_rect().size
	scene._zoom_index = 2
	cam.zoom = Vector2(2.0, 2.0)
	cam.position = Vector2(384.0, 256.0)
	var anchor := Vector2(800.0, 300.0)
	var world_anchor: Vector2 = cam.position + (anchor - vp * 0.5) / cam.zoom.x
	scene._zoom_by(1, anchor)
	var screen_after: Vector2 = (world_anchor - cam.position) * cam.zoom.x + vp * 0.5
	_check(is_equal_approx(cam.zoom.x, 3.0), "T10 anchored zoom advances 2x -> 3x")
	_check(screen_after.distance_to(anchor) < 0.5, "T10 anchored zoom keeps point under cursor fixed (got %s expected %s)" % [str(screen_after), str(anchor)])
	# 缩放上下限与中心缩放可用。
	for i in range(4):
		scene._zoom_by(1, anchor)
	_check(is_equal_approx(cam.zoom.x, 3.0) and scene._zoom_index == 3, "T10 zoom clamps at max 3x")
	for i in range(8):
		scene._zoom_by(-1, anchor)
	_check(is_equal_approx(cam.zoom.x, 1.0) and scene._zoom_index == 0, "T10 zoom clamps at min 1x")
	var center := _expected_view_center()
	scene.reset_view()
	_check(is_equal_approx(cam.zoom.x, 1.0) and cam.position.distance_to(center) < 0.5, "T10 reset_view restores 1x and clamped center (got %s expected %s)" % [str(cam.position), str(center)])
	# 中键拖动（2x 时）：鼠标右移 40px、下移 20px → 镜头左移 20、上移 10 世界像素。
	scene._zoom_index = 2
	cam.zoom = Vector2(2.0, 2.0)
	cam.position = Vector2(384.0, 256.0)
	_check(scene.begin_pan_drag(Vector2(600.0, 400.0)), "T10 begin pan drag in gameplay")
	scene.update_pan_drag(Vector2(640.0, 420.0))
	_check(cam.position.distance_to(Vector2(364.0, 246.0)) < 0.5, "T10 pan follows drag delta divided by zoom (got %s)" % str(cam.position))
	scene.end_pan_drag()
	scene.update_pan_drag(Vector2(700.0, 460.0))
	_check(cam.position.distance_to(Vector2(364.0, 246.0)) < 0.5, "T10 pan stops after end_pan_drag")
	_check(scene.begin_pan_drag(Vector2(600.0, 400.0)), "T10 pan can restart")
	scene.reset_view()
	_check(cam.position.distance_to(center) < 0.5 and not scene._pan_dragging, "T10 reset_view also cancels active pan drag")
	# 键盘：H 归位恢复 1× 与地图中心。
	cam.zoom = Vector2(2.0, 2.0)
	cam.position = Vector2(384.0, 256.0)
	scene._handle_key(_make_key(KEY_H))
	_check(is_equal_approx(cam.zoom.x, 1.0) and cam.position.distance_to(center) < 0.5, "T10 H resets zoom and position")
	# 换包/F9 重载后遮罩仍然存在且未被清空。
	scene._reload_art()
	await tree_ref.process_frame
	_check(view._terrain_mask != null, "T10 reload keeps terrain mask rebuilt")
	_free_scene(scene)
	await tree_ref.process_frame
