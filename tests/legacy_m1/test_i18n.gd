extends RefCounted
## 本地化与提示状态回归测试：
## - CSV 完整性、代码/数据 key 覆盖、占位符一致性、缺失 key 回退、运行时切换语言；
## - HUD 静态/动态文案随 locale 刷新、窗口标题刷新；
## - 掌门手札提示在“进料中 / 炼丹中 / 缺料 / 错线 / 已通 / 破境中 / 已完成”之间正确分流。

const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const SettingsStore := preload("res://scripts/app/settings_store.gd")

const MAIN_SCENE := "res://scenes/main.tscn"
const TRANSLATION_CSV := "res://i18n/text.csv"
const CODE_FILES := [
	"res://scripts/sim/game_defs.gd",
	"res://scripts/sim/sim_world.gd",
	"res://scripts/render/game_view.gd",
	"res://scripts/ui/hud.gd",
	"res://scripts/main.gd",
	"res://scripts/ui/ui_theme.gd",
	"res://scripts/ui/settings_panel.gd",
	"res://scripts/ui/main_menu.gd",
	"res://scripts/ui/pause_menu.gd",
	"res://scripts/ui/save_slots_panel.gd",
	"res://scripts/ui/art_error_screen.gd",
]

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func run_all(tree: SceneTree) -> int:
	print("== T6 i18n ==")
	_test_translation_layer()
	_test_csv_and_key_coverage()
	_test_missing_fallback_and_format()
	var test_tr := _make_en_test_translation()
	TranslationServer.add_translation(test_tr)
	Loc.set_locale("en")
	_test_english_overrides()
	Loc.set_locale("zh_CN")
	await _test_scene_hud_and_hints(tree)
	TranslationServer.remove_translation(test_tr)
	Loc.set_locale("zh_CN")
	_check(Loc.get_locale() == "zh_CN" and Loc.t("game.title") == "开脉仙门 · 墨青灵脉", "T6 locale restored to zh_CN after removing test translation")
	return failed


# ---------------------------------------------------------------------
# 访问层基础
# ---------------------------------------------------------------------
func _test_translation_layer() -> void:
	_check(Loc.available_locales().has("zh_CN"), "T6 zh_CN column loaded")
	_check(Loc.default_locale() == "zh_CN", "T6 default locale is zh_CN")
	_check(Loc.get_locale() == "zh_CN", "T6 active locale is zh_CN (got '%s')" % Loc.get_locale())
	_check(Loc.t("game.title") == "开脉仙门 · 墨青灵脉", "T6 game.title translates to Chinese title")
	_check(Defs.item_name("lingye") == "灵液" and Defs.item_short("qi") == "气", "T6 item localized accessors")
	_check(Defs.recipe_name("juqi_dan") == "炼聚气丹", "T6 recipe localized accessor")
	_check(Defs.building_name("danlu") == "丹炉" and Defs.building_short("lingyan_a") == "灵眼·甲", "T6 building localized accessors")
	_check(Defs.building_desc("julingzhen") == "聚灵气为灵液：灵气×2 → 灵液×1（4 秒）", "T6 building desc localized accessor")
	_check(Defs.disciple_name(0) == "青岚" and Defs.disciple_spirit_root(1) == "火灵根", "T6 disciple localized accessors")
	_check(Defs.realm_name("zhuji") == "筑基", "T6 realm localized accessor")
	_check(Defs.tool_label("belt") == "灵渠" and Defs.tool_label("julingzhen") == "聚灵阵", "T6 tool_label localized")
	_check(Loc.tf("hud.toolbar.button", [1, Defs.tool_label("belt")]) == "1 灵渠", "T6 tf formats integer+string placeholders")
	_check(Loc.tf("hud.assign_button", [Defs.disciple_name(0)]) == "安排 青岚 入驻", "T6 tf formats assign button")
	_check(Loc.tf("hud.desc.state_crafting", [42]) == "状态：炼制/生长中 42%", "T6 %% escapes to a literal percent")
	_check(Loc.tf("hud.desc.state_crafting", [99]) == "状态：炼制/生长中 99%", "T6 percent formatting does not hit missing keys")


# ---------------------------------------------------------------------
# CSV 完整性与 key 覆盖
# ---------------------------------------------------------------------
func _test_csv_and_key_coverage() -> void:
	var file := FileAccess.open(TRANSLATION_CSV, FileAccess.READ)
	_check(file != null, "T6 CSV opens")
	if file == null:
		return
	var header: PackedStringArray = file.get_csv_line()
	_check(header.size() >= 2 and header[0] == "keys", "T6 CSV header starts with keys")
	var locales: Array[String] = []
	for c in range(1, header.size()):
		locales.append(header[c].strip_edges())
	_check(locales.has("zh_CN"), "T6 CSV has zh_CN column")
	var rows: Dictionary = {}       # key -> Array[String]（按列）
	var duplicates: Array[String] = []
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() == 0:
			continue
		var key: String = row[0].strip_edges()
		if key == "":
			continue
		if rows.has(key):
			duplicates.append(key)
		var values: Array[String] = []
		for c in range(1, row.size()):
			values.append(row[c])
		rows[key] = values
	file.close()
	_check(duplicates.is_empty(), "T6 no duplicate keys in CSV (%s)" % str(duplicates))
	var empty_zh: Array[String] = []
	var bad_placeholders: Array[String] = []
	for key in rows:
		var values: Array = rows[key]
		var zh_col: int = header.find("zh_CN") - 1
		if zh_col < 0 or zh_col >= values.size() or str(values[zh_col]).strip_edges() == "":
			empty_zh.append(str(key))
		var sig: String = ""
		for c in range(values.size()):
			var text: String = str(values[c])
			if text == "":
				continue
			var cur: String = _placeholder_signature(text)
			if sig == "":
				sig = cur
			elif sig != cur:
				bad_placeholders.append("%s(%s)" % [str(key), str(header[c + 1])])
	_check(empty_zh.is_empty(), "T6 every key has non-empty zh_CN (%s)" % str(empty_zh))
	_check(bad_placeholders.is_empty(), "T6 placeholders consistent across locales (%s)" % str(bad_placeholders))

	# 代码中 Loc.t / Loc.tf 的字面量 key + 数据文件中的 *_key 字段
	var used: Dictionary = {}
	var key_re := RegEx.new()
	key_re.compile("Loc\\.(?:t|tf)\\(\\s*\"([a-z0-9_.]+)\"")
	for path in CODE_FILES:
		var f := FileAccess.open(path, FileAccess.READ)
		_check(f != null, "T6 source readable: " + path)
		if f == null:
			continue
		var src: String = f.get_as_text()
		f.close()
		for m in key_re.search_all(src):
			used[m.get_string(1)] = true
	for item_id in Defs.ITEMS:
		_add_key(used, Defs.ITEMS[item_id].get("name_key", ""))
		_add_key(used, Defs.ITEMS[item_id].get("short_key", ""))
	for recipe_id in Defs.RECIPES:
		_add_key(used, Defs.RECIPES[recipe_id].get("name_key", ""))
	for kind in Defs.BUILDING_KINDS:
		for field in ["name_key", "short_key", "desc_key"]:
			_add_key(used, Defs.BUILDING_KINDS[kind].get(field, ""))
	for d in Defs.DISCIPLE_DEFS:
		_add_key(used, d.get("name_key", ""))
		_add_key(used, d.get("spirit_root_key", ""))
	_add_key(used, Defs.TITLE_KEY)
	for problem in ["qi_route", "julingzhen", "lingtian", "danlu", "lingcao_route", "lingye_route", "xiulian", "juqi_route", "belt_full"]:
		var hint_key: String = Loc.t("__missing__")
		var source: String = FileAccess.get_file_as_string("res://scripts/main.gd")
		var map_line: String = source.substr(source.find("var keys: Dictionary ="), 400)
		var m := RegEx.new()
		m.compile("\"" + problem + "\": \"([a-z0-9_.]+)\"")
		var hit = m.search(map_line)
		_check(hit != null, "T6 hint mapping present: " + problem)
		if hit != null:
			_add_key(used, hit.get_string(1))
	used["hud.keys_help.line1"] = true
	used["hud.keys_help.line2"] = true
	used["hud.keys_help.line3"] = true
	# 设置界面与 HUD 的动态 key 族（代码里用拼接或来自 SCHEMA，不是 Loc.t("literal")）。
	for group in SettingsStore.GROUP_ORDER:
		used["settings.group." + str(group)] = true
	for entry in SettingsStore.SCHEMA:
		_add_key(used, entry.get("label_key", ""))
		_add_key(used, entry.get("hint_key", ""))
		for choice in entry.get("choices", []):
			_add_key(used, choice.get("label_key", ""))
	for key in [
		"hud.recipe.current_mark", "hud.recipe.crafting_mark", "hud.recipe.locked_mark", "hud.recipe.locked_note",
		"hud.actions_note.room_occupied", "hud.actions_note.elsewhere",
		"hud.assign.reason.room_occupied", "hud.assign.reason.elsewhere",
		"error.reason.pack_missing", "error.reason.pack_invalid", "error.reason.terrain_invalid",
		"error.reason.asset_invalid", "error.reason.unknown",
	]:
		used[key] = true
	for g in Defs.GUIDE:
		used["guide." + str(g["id"]) + ".title"] = true
		used["guide." + str(g["id"]) + ".desc"] = true
	# 境界名由 Defs.realm_name(realm) 动态拼 key，这里显式登记所有合法 realm。
	used["realm.lianqi"] = true
	used["realm.zhuji"] = true
	var missing_in_csv: Array[String] = []
	for key in used:
		if not rows.has(str(key)):
			missing_in_csv.append(str(key))
	_check(missing_in_csv.is_empty(), "T6 every used key exists in CSV (%s)" % str(missing_in_csv))
	var unused_in_code: Array[String] = []
	for key in rows:
		if not used.has(str(key)):
			unused_in_code.append(str(key))
	_check(unused_in_code.is_empty(), "T6 every CSV key is referenced (%s)" % str(unused_in_code))


func _placeholder_signature(text: String) -> String:
	var re := RegEx.new()
	re.compile("%[sd%]")
	var out := PackedStringArray()
	for m in re.search_all(text):
		var tok: String = m.get_string()
		if tok != "%%":
			out.append(tok)
	out.sort()
	return ",".join(out)


func _add_key(used: Dictionary, key) -> void:
	if key != null and str(key) != "":
		used[str(key)] = true


# ---------------------------------------------------------------------
# 缺失 key 回退与格式化
# ---------------------------------------------------------------------
func _test_missing_fallback_and_format() -> void:
	Loc.reset_missing()
	var missing_key: String = "test.no_such_key"
	_check(Loc.t(missing_key) == missing_key, "T6 missing key returns key itself")
	_check(Loc.missing_keys().has(missing_key), "T6 missing key recorded once")
	_check(Loc.tf("hud.desc.occupant_line", ["青岚", "木灵根", "炼气"]) == "入驻：青岚（木灵根 · 炼气）", "T6 occupant line formats three placeholders")


func _make_en_test_translation() -> Translation:
	var tr := Translation.new()
	tr.locale = "en"
	var messages: Dictionary = {
		"game.title": "Open Meridian Sect",
		"item.qi.name": "Qi",
		"tool.belt": "Spirit Channel",
		"hud.keys_help.line1": "KEYS-L1",
		"hud.keys_help.line2": "KEYS-L2",
		"hud.keys_help.line3": "KEYS-L3",
		"hud.speed.pause": "Pause",
		"hud.speed.resume": "Resume",
		"hud.speed.1": "1x",
		"hud.speed.2": "2x",
		"hud.speed.3": "3x",
		"hud.toolbar.button": "%d %s",
		"hud.assign_button": "Assign %s",
		"hud.leave_button": "Leave",
		"hud.disciple_line": "%s (%s)",
		"hud.status.breaking": "BREAKING",
		"hud.status.zhuji": "ZHUJI",
		"hud.status.cultivation": "Cultivation %d/%d",
		"hud.status.in_room": "IN-ROOM",
		"hud.status.needs_pill": "NEEDS-PILL",
		"hint.done": "DONE-EN",
	}
	for k in messages:
		tr.add_message(StringName(k), StringName(messages[k]))
	return tr


func _test_english_overrides() -> void:
	_check(Loc.get_locale() == "en", "T6 set_locale(en) switches active locale")
	_check(Loc.t("game.title") == "Open Meridian Sect", "T6 en override game.title")
	_check(Defs.item_name("qi") == "Qi", "T6 Defs accessor follows active locale")
	_check(Loc.t("item.lingye.name") == "灵液", "T6 missing en key falls back to zh_CN")
	_check(Loc.t("hud.status.zhuji") == "ZHUJI" and Loc.t("hud.leave_button") == "Leave", "T6 other en overrides active")
	_check(Loc.t("nope.missing.en") == "nope.missing.en", "T6 key absent from both locales returns key under en")


func _test_scene_hud_and_hints(tree: SceneTree) -> void:
	var packed: PackedScene = load(MAIN_SCENE)
	_check(packed != null, "T6 main scene loads")
	if packed == null:
		return
	var scene: Node = packed.instantiate()
	tree.root.add_child(scene)
	await tree.process_frame
	_check(scene.flow == scene.Flow.MENU, "T6 main scene boots into main menu")
	_check(scene.start_new_game(true), "T6 start_new_game(demo) succeeds with real art pack")
	scene.paused = true
	scene._accum = 0.0
	var w = scene.world
	scene._refresh_hud()

	# 提示分流：刚铺好线但还未产出时，不应误报“产线检查”
	_check(scene._compute_hint() == Loc.t("hint.danlu_connected"), "T6 hint: connected demo reports danlu ready, got: %s" % scene._compute_hint())
	_check(scene._compute_hint() != Loc.t("hint.check.belt"), "T6 hint: connected demo does not falsely report belt-check")
	var q = w.disciples[0]
	var old_qi = int(q.serve_ticks)
	q.assigned_room = null
	w.assign_disciple(0, w.building_at(Vector2i(25, 15)))
	_check(w.disciples[0].serve_ticks == old_qi, "T6 reassigning disciple does not reset pill cooldown")
	_check(scene._has_delivery_route("lingyan_a", "julingzhen"), "T6 route: lingyan_a -> julingzhen detected")
	_check(scene._has_delivery_route("julingzhen", "danlu"), "T6 route: julingzhen -> danlu detected")
	_check(scene._has_delivery_route("lingtian", "danlu"), "T6 route: lingtian -> danlu detected")

	var guard: int = 0
	while int(w.stats.get("lingye", 0)) == 0 and guard < 300:
		w.step_tick()
		guard += 1
	_check(int(w.stats.get("lingye", 0)) > 0, "T6 demo produced first lingye within 30s")
	_check(scene._compute_hint() == Loc.t("hint.danlu_connected"), "T6 hint: first lingye out -> danlu connected/waiting, got: %s" % scene._compute_hint())

	var danlu = null
	for b in w.buildings:
		if b.kind == "danlu":
			danlu = b
	_check(danlu != null, "T6 danlu exists in demo")
	guard = 0
	while (danlu == null or not danlu.crafting) and guard < 200:
		w.step_tick()
		guard += 1
	_check(danlu != null and danlu.crafting, "T6 danlu starts crafting")
	_check(scene._compute_hint() == Loc.t("hint.danlu_crafting"), "T6 hint: danlu crafting state, got: %s" % scene._compute_hint())

	guard = 0
	while int(w.stats.get("juqi_dan", 0)) == 0 and guard < 200:
		w.step_tick()
		guard += 1
	_check(scene._compute_hint() == Loc.t("hint.production_ok"), "T6 hint: production ok after first pill, got: %s" % scene._compute_hint())

	var d0 = w.disciples[0]
	guard = 0
	while d0.breakthrough_state == 0 and not w.sect_first_breakthrough_done and guard < 2500:
		w.step_tick()
		guard += 1
	_check(d0.breakthrough_state != 0, "T6 qinglan starts breakthrough")
	_check(scene._compute_hint() == Loc.tf("hint.breakthrough_active", [Defs.disciple_name(0)]), "T6 hint: breakthrough active, got: %s" % scene._compute_hint())
	guard = 0
	while not w.sect_first_breakthrough_done and guard < 120:
		w.step_tick()
		guard += 1
	_check(w.sect_first_breakthrough_done, "T6 qinglan settles breakthrough")
	_check(scene._compute_hint() == Loc.t("guide.quanyan.title"), "T6 hint: done after first breakthrough, got: %s" % scene._compute_hint())

	# HUD 在 zh_CN 下的静态文案
	scene.paused = false
	scene._refresh_hud()
	_check(scene.hud._title_label.text == Loc.t("game.title"), "T6 HUD zh_CN title")
	_check(scene.hud._keys_label.text.begins_with("数字键建造") and scene.hud._keys_label.text.contains("P 暂停") and scene.hud._keys_label.text.contains("中键拖动") and scene.hud._keys_label.text.contains("H 归位") and scene.hud._keys_label.text.contains("暗格已封印"), "T6 HUD zh_CN keys help: %s" % scene.hud._keys_label.text)
	_check(scene.hud._tool_buttons["belt"].text == "1 灵渠", "T6 HUD zh_CN belt button")
	_check(scene.hud._pause_button.text == "暂停", "T6 HUD zh_CN pause button")

	# 运行时切到 en：HUD 静态/动态、提示与窗口标题都在不重启的情况下刷新
	w.vein_awake = true
	Loc.set_locale("en")
	scene._refresh_hud()
	_check(scene.hud._title_label.text == "Open Meridian Sect", "T6 HUD en title after hot switch")
	_check(scene.hud._keys_label.text == "KEYS-L1\nKEYS-L2\nKEYS-L3", "T6 HUD en keys help after hot switch")
	_check(scene.hud._tool_buttons["belt"].text == "1 Spirit Channel", "T6 HUD en belt button + localized tool label")
	_check(scene.hud._tool_buttons["julingzhen"].text == "2 聚灵阵", "T6 HUD en missing translation falls back to zh_CN")
	_check(scene.hud._pause_button.text == "Pause", "T6 HUD en pause button")
	_check(scene.hud._assign_buttons[0].text == "Assign 青岚", "T6 HUD en assign button mixes en pattern + zh_CN fallback name")
	_check(scene.hud._leave_button.text == "Leave", "T6 HUD en leave button")
	_check(scene.hud._hint_label.text == "DONE-EN", "T6 HUD en hint refreshed via main recompute")
	_check(tree.root.title == "Open Meridian Sect", "T6 window title follows locale switch")
	scene.paused = true
	scene._refresh_hud()
	_check(scene.hud._pause_button.text == "Resume", "T6 HUD en paused state shows Resume")
	scene.paused = false
	Loc.set_locale("zh_CN")
	scene._refresh_hud()
	_check(scene.hud._title_label.text == "开脉仙门 · 墨青灵脉", "T6 HUD returns to zh_CN title")
	_check(scene.hud._keys_label.text.begins_with("数字键建造") and scene.hud._keys_label.text.contains("P 暂停") and scene.hud._keys_label.text.contains("中键拖动") and scene.hud._keys_label.text.contains("H 归位") and scene.hud._keys_label.text.contains("暗格已封印"), "T6 HUD returns to zh_CN keys help: %s" % scene.hud._keys_label.text)
	_check(scene.hud._leave_button.text == "让弟子离开", "T6 HUD returns to zh_CN leave button")
	_check(scene.hud._pause_button.text == "暂停", "T6 HUD returns to zh_CN pause button")
	_check(tree.root.title == "开脉仙门 · 墨青灵脉", "T6 window title returns to zh_CN")
	w.vein_awake = false
	_check(scene._compute_hint() == Loc.t("guide.quanyan.title"), "T6 hint returns to zh_CN after locale reset")

	# 错线：灵眼右侧灵渠被转向，无路径可达 → 应明确报告产线检查
	scene._setup_demo()
	scene.paused = true
	scene._accum = 0.0
	w = scene.world
	w.place_belt(Vector2i(10, 15), Vector2i.UP)
	_check(not scene._has_delivery_route("lingyan_a", "julingzhen"), "T6 broken belt route is detected")
	_check(scene._compute_hint() == Loc.t("hint.check.belt"), "T6 hint: broken lingyan->julingzhen reports belt-check, got: %s" % scene._compute_hint())

	# 缺灵草：灵田到丹炉的灵渠被拆 → 灵液路线仍在，应提示缺灵草
	scene._setup_demo()
	scene.paused = true
	scene._accum = 0.0
	w = scene.world
	w.remove_belt(Vector2i(19, 13))
	w.remove_belt(Vector2i(19, 14))
	guard = 0
	while int(w.stats.get("lingye", 0)) == 0 and guard < 300:
		w.step_tick()
		guard += 1
	_check(scene._compute_hint() == Loc.t("hint.missing_lingcao"), "T6 hint: lingye supply only reports missing lingcao, got: %s" % scene._compute_hint())

	# 缺灵液：聚灵阵到丹炉的灵渠被拆 → 灵草路线仍在，应提示缺灵液
	scene._setup_demo()
	scene.paused = true
	scene._accum = 0.0
	w = scene.world
	w.remove_belt(Vector2i(18, 15))
	guard = 0
	while int(w.stats.get("lingye", 0)) == 0 and guard < 300:
		w.step_tick()
		guard += 1
	_check(scene._compute_hint() == Loc.t("hint.missing_lingye"), "T6 hint: lingcao supply only reports missing lingye, got: %s" % scene._compute_hint())

	await _test_panel_and_guide(tree, scene)
	tree.root.remove_child(scene)
	scene.free()


func _panel_layout(hud, scene) -> void:
	scene._refresh_hud()


func _test_panel_and_guide(tree: SceneTree, scene) -> void:
	print("== T7 building panels and compact guide ==")
	var initial_world = scene.world
	var initial_disciples: Array = initial_world.disciples.duplicate()
	var initial_rooms: Dictionary = {}
	for i in range(initial_disciples.size()):
		initial_rooms[i] = initial_disciples[i].assigned_room
	initial_world._guide_done = {
		"lingqi": true, "lingye": true, "lingcao": true, "juqi_dan": true, "room": true,
		"cultivation": true, "zhuji_dan": true, "second": true, "quanyan": true, "sect": true,
	}
	scene.selected = null
	_panel_layout(scene.hud, scene)
	await tree.process_frame
	var completed_guide: Rect2 = scene.hud._guide_panel.get_global_rect()
	_check(not scene.hud._guide_toggle.is_visible_in_tree(), "T7 guide toggle is hidden without an active goal")
	_check(not scene.hud._guide_extra.is_visible_in_tree() and not scene.hud._guide_compact.is_visible_in_tree(), "T7 completed guide shows no empty detail or bar")
	_check(completed_guide.end.y < 100.0 and completed_guide.size.y < 90.0, "T7 completed guide shrinks instead of keeping an empty block (%s / h=%.1f)" % [completed_guide.end.y, completed_guide.size.y])
	_check(scene.hud._hint_label.is_visible_in_tree() and scene.hud._hint_label.text == scene._compute_hint(), "T7 completed guide still displays the actual next hint")
	for i in range(initial_disciples.size()):
		initial_disciples[i].assigned_room = initial_rooms[i]
	initial_world._guide_done = {}
	_panel_layout(scene.hud, scene)
	await tree.process_frame
	_check(scene.hud._guide_extra.is_visible_in_tree(), "T7 guide details return when an active goal is available")
	scene._setup_demo()
	scene.paused = true
	var w = scene.world
	var hud = scene.hud
	_panel_layout(hud, scene)
	await tree.process_frame
	_check(hud._guide_extra.is_visible_in_tree(), "T7 guide details are shown when there is a next action")
	var full_guide: Rect2 = hud._guide_panel.get_global_rect()
	_check(not hud.is_guide_collapsed(), "T7 guide starts expanded")
	_check(full_guide.size.y > 120.0 and hud._guide_toggle.is_visible_in_tree(), "T7 full guide is available when starting a production chain")
	_check(hud._guide_toggle.text == "收起手札", "T7 guide button clearly names its action")
	hud._guide_toggle.pressed.emit()
	_panel_layout(hud, scene)
	await tree.process_frame
	_panel_layout(hud, scene)
	await tree.process_frame
	var small_guide: Rect2 = hud._guide_panel.get_global_rect()
	_check(hud.is_guide_collapsed() and small_guide.size.y < full_guide.size.y and small_guide.size.x == full_guide.size.x, "T7 toggling hides extra content without horizontal shift")
	_check(hud._guide_toggle.text == "展开手札" and hud._guide_compact.text == scene._compute_hint() and hud._guide_compact.is_visible_in_tree(), "T7 compact guide preserves the actionable hint")
	_check(not hud._guide_extra.is_visible_in_tree() and hud._keys_label.is_visible_in_tree() == false, "T7 collapsed guide does not retain the expanded details")
	_check(not hud._guide_compact_content.is_visible_in_tree() and hud._guide_compact.get_global_rect().end.y <= small_guide.end.y, "T7 absent next objective adds no empty placeholder")
	# 模拟继续运行和新目标，不改变折叠选择。
	var ticks: int = 0
	while not w.stats.has("lingye") and ticks < 300:
		w.step_tick()
		ticks += 1
	scene._refresh_hud()
	await tree.process_frame
	_check(w.stats.has("lingye") and hud.is_guide_collapsed(), "T7 refreshing on simulation does not reopen guide")
	_check(w.place_belt(Vector2i(13, 15), Vector2i.RIGHT) == false, "T7 occupied floor remains protected while guide is collapsed")
	_check(w.place_belt(Vector2i(10, 13), Vector2i.RIGHT) == true and w.belts.has(Vector2i(10, 13)), "T7 map cell under folded guide can be edited")
	scene._refresh_hud()
	await tree.process_frame
	# 这里模拟期间已产出灵液并进入下一目标（lingcao），因此折叠态允许显示新目标行；
	# 关键是地图操作后仍然保持折叠，不自动展开详情。
	_check(hud.is_guide_collapsed() and not hud._guide_extra.is_visible_in_tree() and hud._guide_compact.is_visible_in_tree() and hud._guide_compact.text == scene._compute_hint(), "T7 belt placement keeps guide compact and collapsed")
	# 地图交互应位于 HUD 之后；折叠区不保留透明输入屏障。
	_check(hud._guide_compact.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud._guide_extra.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud._guide_compact_content.mouse_filter == Control.MOUSE_FILTER_IGNORE, "T7 compact content never blocks pointer input")
	# 新的目标出现后保留当前展开/折叠状态，并显示折叠状态下的待办。
	scene._setup_demo()
	w = scene.world
	scene.paused = true
	scene._refresh_hud()
	_check(hud.is_guide_collapsed() and hud._guide_compact_content.is_visible_in_tree(), "T7 a new goal preserves collapsed guide and reveals its compact goal")
	_check(hud._guide_compact_content.get_child(0).text == hud._guide_title.text, "T7 compact goal follows the active guide")
	_check(hud._guide_compact.text == scene._compute_hint(), "T7 compact hint follows the active simulation state")
	hud._guide_toggle.pressed.emit()
	_check(not hud.is_guide_collapsed() and hud._guide_extra.is_visible_in_tree() and not hud._guide_compact.is_visible_in_tree(), "T7 expanding restores detailed guide")
	hud._guide_toggle.pressed.emit()
	_check(hud.is_guide_collapsed() and not hud._guide_extra.is_visible_in_tree(), "T7 can fold the guide again")
	# 每个地图建筑的状态栏只占所需高度，不展示本类建筑不会使用的操作。
	var base_room = w.building_at(Vector2i(25, 15))
	var extra_room = w.place_building("xiulian", Vector2i(27, 19))
	w.unassign_disciple(0)
	_check(extra_room != null and extra_room.occupant == -1 and extra_room != base_room, "T7 fixture for an empty cultivation room")
	for b in w.buildings:
		scene.selected = b
		scene._refresh_hud()
		await tree.process_frame
		await tree.process_frame
		await tree.process_frame
		var panel: Rect2 = hud._sel_panel.get_global_rect()
		var scroll: ScrollContainer = hud._sel_panel.get_parent()
		var actions: VBoxContainer = hud._building_actions
		_check(panel.size.y < 165.0, "T7 no generic tall empty dock for %s (%s)" % [b.kind, panel.size.y])
		_check(absf(scroll.get_global_rect().size.y - panel.size.y) <= 1.0, "T7 building scroll wraps content height only for %s (%s vs %s)" % [b.kind, str(scroll.get_global_rect()), str(panel)])
		_check(not scroll.get_v_scroll_bar().visible, "T7 ordinary status fits without scrollbar for %s" % b.kind)
		_check(hud._detail_label.text.find("%") == -1 and hud._status_label.text.find("%s") == -1, "T7 no unformatted placeholders for %s" % b.kind)
		if b.kind == "xiulian":
			_check(actions.is_visible_in_tree() and hud._assign_buttons[0].is_visible_in_tree() and hud._assign_buttons[1].is_visible_in_tree(), "T7 cultivation room exposes its assign actions")
			_check(hud._leave_button.is_visible_in_tree() == (b.occupant != -1), "T7 leave button only shown when the room has an occupant")
			_check(not hud._actions_note.visible, "T7 unoccupied room with free disciples shows no disabled-reason note")
			var label: String = "入驻：青岚（木灵根 · 炼气）" if b.occupant == 0 else "入驻：空（点下方按钮安排弟子）"
			_check(hud._detail_label.text.contains(label), "T7 cultivation room shows a complete occupant row")
			_check(not hud._recipe_label.is_visible_in_tree() and not hud._recipe_buttons[0].is_visible_in_tree() and not hud._recipe_buttons[1].is_visible_in_tree(), "T7 room does not reserve recipe controls")
		elif b.kind == "danlu":
			_check(not actions.is_visible_in_tree(), "T7 furnace has no empty assign block")
			_check(hud._recipe_label.is_visible_in_tree() and hud._recipe_buttons[0].is_visible_in_tree() and not hud._recipe_buttons[1].is_visible_in_tree(), "T7 furnace only offers currently unlocked recipe")
		else:
			_check(not actions.is_visible_in_tree() and not hud._recipe_label.is_visible_in_tree() and not hud._recipe_buttons[0].is_visible_in_tree(), "T7 %s does not reserve unrelated actions" % b.kind)
	# 面板下方空白不再被旧的全高透明 ScrollContainer 吃掉：点在滚动容器底边下方的透明区域，
	# GUI hover 必须是 null（事件会继续走 _unhandled_input 给地图），且该点不在 panel/scroll 矩形内。
	var base_room_for_hit = w.building_at(Vector2i(25, 15))
	scene.selected = base_room_for_hit
	scene._refresh_hud()
	for _i in range(3):
		await tree.process_frame
	var hit_scroll_rect: Rect2 = hud._sel_scroll.get_global_rect()
	var hit_panel_rect: Rect2 = hud._sel_panel.get_global_rect()
	var hit_bounds := Rect2(Vector2.ZERO, scene.get_viewport().get_visible_rect().size)
	var blank_point := Vector2(hit_scroll_rect.position.x + hit_scroll_rect.size.x * 0.5, minf(hit_bounds.end.y - 12.0, hit_scroll_rect.end.y + 16.0))
	_check(blank_point.y > hit_scroll_rect.end.y and not hit_scroll_rect.has_point(blank_point) and not hit_panel_rect.has_point(blank_point), "T7 fixture point is in blank dock area below selected panel (%s vs %s)" % [str(blank_point), str(hit_scroll_rect)])
	var hover_ev := InputEventMouseMotion.new()
	hover_ev.position = blank_point
	hover_ev.global_position = blank_point
	Input.parse_input_event(hover_ev)
	await tree.process_frame
	await tree.process_frame
	var hovered: Control = scene.get_viewport().gui_get_hovered_control()
	_check(hovered == null, "T7 blank area below selected panel does not capture pointer hover (got %s)" % (str(hovered.get_path()) if hovered != null else "null"))
	var blocker: Control = _first_ui_blocker(hud._root, blank_point)
	_check(blocker == null, "T7 no visible HUD control covers blank area below selected panel (blocker=%s)" % (str(blocker.get_path()) if blocker != null else "null"))
	# 只有内容超过可用高度才出现滚动条，且容器被夹在 dock 高度内（普通状态不预留空白）。
	var sel_vbox: VBoxContainer = hud._sel_panel.get_child(0)
	var tall_spacer := Control.new()
	tall_spacer.custom_minimum_size = Vector2(0.0, 600.0)
	sel_vbox.add_child(tall_spacer)
	for _i in range(3):
		await tree.process_frame
	for _i in range(3):
		await tree.process_frame
	var hud_consts: Dictionary = hud.get_script().get_script_constant_map()
	var max_scroll_height: float = maxf(0.0, hud._root.size.y - float(hud_consts["SEL_DOCK_TOP"]) - float(hud_consts["SEL_DOCK_BOTTOM_MARGIN"]))
	_check(hud._sel_scroll.size.y <= max_scroll_height + 1.0 and hud._sel_scroll.size.y < hud._sel_panel.get_combined_minimum_size().y, "T7 overflow panel is clamped to dock height (%s <= %s)" % [str(hud._sel_scroll.size.y), str(max_scroll_height)])
	_check(hud._sel_scroll.get_v_scroll_bar().visible, "T7 overflow content gets a vertical scrollbar")
	tall_spacer.queue_free()
	scene._refresh_hud()
	for _i in range(3):
		await tree.process_frame
	for _i in range(3):
		await tree.process_frame
	_check(absf(hud._sel_scroll.get_global_rect().size.y - hud._sel_panel.get_global_rect().size.y) <= 1.0, "T7 fit returns to panel height after overflow content disappears")
	scene.selected = null
	scene._refresh_hud()
	await tree.process_frame
	_check(not hud._sel_panel.is_visible_in_tree(), "T7 deselect closes building panel")
	scene._setup_demo()
	w = scene.world
	scene.paused = true
	scene._refresh_hud()
	_check(hud.is_guide_collapsed() and hud._guide_compact_content.is_visible_in_tree() and not hud._guide_extra.is_visible_in_tree(), "T7 a new goal preserves collapsed guide and reveals its compact goal")
	var compact: Rect2 = hud._guide_panel.get_global_rect()
	_check(compact.size.y < full_guide.size.y, "T7 new goal does not force-expand the panel")


## 返回鼠标过滤非 IGNORE、且在 pt 处占位的 HUD Control（用于证明透明空白区不再阻挡地图操作）。
func _first_ui_blocker(node: Control, pt: Vector2) -> Control:
	if not node.is_visible_in_tree() or node.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		return null
	if node.get_global_rect().has_point(pt):
		return node
	for child in node.get_children():
		if child is Control:
			var hit: Control = _first_ui_blocker(child as Control, pt)
			if hit != null:
				return hit
	return null
