extends RefCounted

const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")

const TEST_DIR := "res://_tmp/m2_test_transplant_ui"
const SETTINGS_PATH := "res://_tmp/m2_test_transplant_ui_settings.json"
const QK := "qingya_field"
const CK := "chiyang_field"
const ORIGINS := {
	QK: Defs.QINGYA_FIELD_ORIGIN,
	CK: Defs.CHIYANG_FIELD_ORIGIN,
	"xuanyin_field": Defs.XUANYIN_FIELD_ORIGIN,
	"zixia_field": Defs.ZIXIA_FIELD_ORIGIN,
}
const ACTIVE_COLOR := Color(1.0, 0.86, 0.55)
const EPS := 0.6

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


func _key(code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	return ev


func _refresh(tree: SceneTree, m) -> void:
	m._refresh_hud()
	for i in 3:
		await tree.process_frame


func _fresh(tree: SceneTree, m, pct: int = 100) -> void:
	_check(m.start_new_game(false), "fixture starts a fresh new game")
	m.hud.set_ui_scale(pct / 100.0 * 0.8)
	m.set_process(false)
	m.view.set_process(false)
	await _refresh(tree, m)


func _site(w, reason: String = "") -> Vector2i:
	for y in range(Defs.MAP_SIZE.y - 1):
		for x in range(Defs.MAP_SIZE.x - 1):
			var cell := Vector2i(x, y)
			if w.is_realm_fogged(cell) or w.is_terrain_blocked(cell) or w.occupied.has(cell) or w.belts.has(cell):
				continue
			if reason == "":
				var clear := true
				for part in w.footprint_cells(QK, cell):
					if w.is_realm_fogged(part) or w.is_terrain_blocked(part) or w.occupied.has(part) or w.belts.has(part):
						clear = false
				if clear:
					return cell
			elif w.sow_transplant_block_reason(QK, cell) == reason:
				return cell
	_check(false, "fixture finds site with reason '%s'" % reason)
	return Vector2i(-1, -1)


func _check_mode(m, kind: String) -> void:
	_check(m.transplant_kind == kind and m.view.transplant_kind == kind, "Main and view agree on planting mode '%s'" % kind)
	_check(m.hud._transplant_toolbar.is_visible_in_tree() == (kind != ""), "variety bar follows planting mode '%s'" % kind)
	if kind == "":
		return
	_check(m.selected == null and m.tool_id == "" and not m._demolish_mode, "planting clears selection and competing tools")
	_check(m.hud._hint_label.text == Loc.tf("hint.transplant_site", [Defs.building_name(kind), 4]), "planting hint matches %s" % kind)
	for k in Defs.PLANT_KINDS:
		var btn: Button = m.hud._transplant_buttons[k]
		var item: String = Defs.TRANSPLANT_FIELD_ITEMS[k]
		var stock: int = m.world.storage_ring.count(item)
		_check(btn.is_visible_in_tree() and not btn.disabled, "%s selectable even with empty stock" % k)
		_check(btn.modulate.is_equal_approx(ACTIVE_COLOR) == (k == kind), "only selected variety highlighted: %s" % k)
		_check(btn.text == Loc.tf("hud.wild.pending_button", [Defs.item_name(item), stock, 4]), "%s shows live stock %d and cost 4" % [k, stock])


func run_all(tree: SceneTree) -> int:
	_cleanup_fixture()
	Loc.reset_missing()
	var m = load("res://scenes/main.tscn").instantiate()
	m.save_dir_override = TEST_DIR
	m.settings_path_override = SETTINGS_PATH
	tree.root.add_child(m)
	await tree.process_frame
	for test in [_test_picker, _test_cancel, _test_fields, _test_continuous_planting, _test_blocked_sites, _test_layout]:
		_check(await test.call(tree, m) == true, "%s completed" % str(test))
	m.queue_free()
	await tree.process_frame
	_cleanup_fixture()
	return failed


func _test_picker(tree: SceneTree, m) -> bool:
	await _fresh(tree, m)
	var hud = m.hud
	var w = m.world
	_check(Defs.PLANT_KINDS == ORIGINS.keys() and hud._transplant_buttons.size() == 4, "four native varieties in cycle order")
	_check_mode(m, "")
	_check(hud.plant_button.is_visible_in_tree() and not hud.plant_button.disabled, "bottom planting button available from start")
	var requests: Array = []
	var capture := func(kind: String): requests.append(kind)
	hud.transplant_resume_requested.connect(capture)
	hud.plant_button.pressed.emit()
	await _refresh(tree, m)
	_check(requests == [Defs.PLANT_KINDS[0]], "bottom button requests first variety exactly once")
	_check_mode(m, QK)
	for i in range(1, 5):
		m._handle_key(_key(KEY_R))
		await _refresh(tree, m)
		_check_mode(m, Defs.PLANT_KINDS[i % 4])
	for kind in [CK, "zixia_field", "xuanyin_field", QK]:
		requests.clear()
		hud._transplant_buttons[kind].pressed.emit()
		await _refresh(tree, m)
		_check(requests == [kind], "variety button requests %s" % kind)
		_check_mode(m, kind)
	hud.transplant_resume_requested.disconnect(capture)
	var site := _site(w)
	w.storage_ring.items = {"qingya_cao": 3, "chiyang_hua": 12}
	var before: Dictionary = w.storage_ring.items.duplicate()
	var count: int = w.buildings.size()
	m._on_left_click_tile(site)
	await _refresh(tree, m)
	_check(hud._toast.is_visible_in_tree() and hud._toast.text == Loc.tf("toast.wild_sow_need_herbs", [Defs.item_name("qingya_cao"), 4]), "placement explains shortfall, not variety selection")
	_check(w.storage_ring.items == before and w.buildings.size() == count, "other herbs cannot pay for planting")
	_check_mode(m, QK)
	return true


func _test_cancel(tree: SceneTree, m) -> bool:
	await _fresh(tree, m)
	var hud = m.hud
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	await _refresh(tree, m)
	hud._wild_action_button.pressed.emit()
	await _refresh(tree, m)
	_check_mode(m, QK)
	m._handle_right_click()
	await _refresh(tree, m)
	_check_mode(m, "")
	_check(m.selected == null and m.tool_id == "" and not m._demolish_mode, "right click returns to neutral mode")
	hud.plant_button.pressed.emit()
	_check(hud._guide_expanded, "handbook initially open")
	m._handle_key(_key(KEY_ESCAPE))
	await _refresh(tree, m)
	_check(not hud._guide_expanded, "first Esc closes handbook")
	_check_mode(m, QK)
	m._handle_key(_key(KEY_ESCAPE))
	await _refresh(tree, m)
	_check_mode(m, "")
	_check(m.flow == MainScript.Flow.PLAYING and not m.pause_menu.visible, "second Esc cancels planting without pausing")
	for action in [KEY_3, KEY_BACKSPACE, KEY_ESCAPE, KEY_NONE]:
		hud.plant_button.pressed.emit()
		await _refresh(tree, m)
		_check_mode(m, QK)
		if action == KEY_NONE:
			hud._tool_buttons["belt"].pressed.emit()
			_check(m.tool_id == "belt", "HUD build tool replaces planting")
		else:
			m._handle_key(_key(action))
			_check(m.flow == MainScript.Flow.PLAYING and m._demolish_mode == (action == KEY_BACKSPACE), "hotkey leaves game playing with expected demolish state")
			_check(m.tool_id == ("danlu" if action == KEY_3 else ""), "hotkey selects expected tool")
		await _refresh(tree, m)
		_check_mode(m, "")
		m._handle_right_click()
	_check(m.world.storage_ring.count("qingya_cao") == 6 and m.world.building_at(Defs.QINGYA_FIELD_ORIGIN) == null, "cancel and tool switches preserve stock and empty site")
	return true


func _test_fields(tree: SceneTree, m) -> bool:
	await _fresh(tree, m)
	var w = m.world
	var hud = m.hud
	w._expand_realm_fog_to_rank(1)
	w.stats["wendao_built"] = 1
	var fields: Dictionary = ORIGINS.duplicate()
	for garden in ["qingya_lingpu", "chiyang_lingpu"]:
		var origin := _site(w)
		_check(w.place_building(garden, origin) != null, "build %s fixture" % garden)
		fields[garden] = origin
	for kind in fields:
		var origin: Vector2i = fields[kind]
		var item: String = Defs.BUILDING_KINDS[kind]["output"]
		var base := 6 if ORIGINS.has(kind) else 4
		var field = w.building_at(origin)
		_check(field != null and field.kind == kind, "%s exists" % kind)
		field.progress_ticks = 37
		field.output_buf[item] = 2
		m._on_left_click_tile(origin)
		await _refresh(tree, m)
		_check(m.selected == field and hud._wild_action_button.is_visible_in_tree() and not hud._wild_action_button.disabled, "%s offers removal" % kind)
		_check(hud._wild_action_button.text == Loc.tf("hud.wild.uproot_button", [base]), "%s shows base refund %d" % [kind, base])
		_check(not hud._rotation_box.is_visible_in_tree() and not hud._building_actions.is_visible_in_tree(), "%s hides unrelated actions" % kind)
		var count: int = w.buildings.size()
		var occupied: int = w.occupied.size()
		var stock: int = w.storage_ring.count(item)
		hud._wild_action_button.pressed.emit()
		await _refresh(tree, m)
		_check(not w.buildings.has(field) and w.buildings.size() == count - 1 and w.occupied.size() == occupied - 4, "%s removes exactly one 2x2 field" % kind)
		for offset in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			_check(w.building_at(origin + offset) == null, "%s frees %s" % [kind, offset])
		_check(w.storage_ring.count(item) == stock + base + 2, "%s refunds base plus buffer but not partial progress" % kind)
		_check(hud._toast.is_visible_in_tree() and hud._toast.text.contains(str(base + 2)) and hud._toast.text.contains(Defs.item_name(item)), "%s receipt includes buffered herbs" % kind)
		_check_mode(m, Defs.ITEMS[item]["source"])
		m._handle_right_click()
	m._on_left_click_tile(Defs.LINGYAN_A_ORIGIN)
	await _refresh(tree, m)
	_check(m.selected == w.building_at(Defs.LINGYAN_A_ORIGIN) and not hud._wild_box.is_visible_in_tree(), "unrelated building has no stale removal action")
	return true


func _test_continuous_planting(tree: SceneTree, m) -> bool:
	await _fresh(tree, m)
	var w = m.world
	var hud = m.hud
	var original = w.building_at(Defs.QINGYA_FIELD_ORIGIN)
	var count: int = w.buildings.size()
	var occupied: int = w.occupied.size()
	w.storage_ring.items = {"qingya_cao": 8, "chiyang_hua": 5}
	hud.plant_button.pressed.emit()
	var last: Vector2i
	for i in range(2):
		last = _site(w)
		m._on_left_click_tile(last)
		await _refresh(tree, m)
		var field = w.building_at(last)
		_check(field != null and field.kind == QK and field.transplanted and field.origin == last, "sow another field without removing original")
		_check(field.progress_ticks == 0 and field.output_buf["qingya_cao"] == 0 and field.total_produced["qingya_cao"] == 0, "new field starts empty")
		_check(w.storage_ring.count("qingya_cao") == 4 - 4 * i and w.storage_ring.count("chiyang_hua") == 5, "each sow costs exactly four matching herbs")
		_check(hud._toast.is_visible_in_tree() and hud._toast.text == Loc.tf("toast.wild_field_sowed", [4, Defs.item_name("qingya_cao"), Defs.building_name(QK)]), "sowing receipt")
		_check_mode(m, QK)
	_check(w.buildings.size() == count + 2 and w.occupied.size() == occupied + 8 and w.building_at(Defs.QINGYA_FIELD_ORIGIN) == original, "two new fields coexist with original")
	m._handle_right_click()
	m._on_left_click_tile(last)
	await _refresh(tree, m)
	var nf = w.building_at(last)
	_check(m.selected == nf and hud._wild_action_button.text == Loc.tf("hud.wild.uproot_button", [4]), "replanted field offers four-herb refund")
	for i in 59:
		w.step_tick()
	_check(nf.progress_ticks == 59 and nf.output_buf["qingya_cao"] == 0, "no premature output")
	w.step_tick()
	_check(nf.progress_ticks == 0 and nf.output_buf["qingya_cao"] == 1 and nf.total_produced["qingya_cao"] == 1, "normal production at tick 60")
	w.storage_ring.items = {"zhuji_dan": 2500}
	hud._wild_action_button.pressed.emit()
	await _refresh(tree, m)
	_check(hud._toast.text == Loc.t("toast.wild_uproot_ring_full") and m.selected == nf, "full ring refuses removal and preserves selection")
	_check(w.building_at(last) == nf and nf.output_buf["qingya_cao"] == 1 and w.storage_ring.items == {"zhuji_dan": 2500}, "full ring preserves field, buffer and inventory")
	_check_mode(m, "")
	w.storage_ring.items = {}
	hud._wild_action_button.pressed.emit()
	await _refresh(tree, m)
	_check(w.building_at(last) == null and w.storage_ring.count("qingya_cao") == 5, "replanted field refunds four plus one buffered herb")
	_check_mode(m, QK)
	m._on_left_click_tile(last)
	await _refresh(tree, m)
	_check(w.building_at(last) != null and w.building_at(last) != nf and w.storage_ring.count("qingya_cao") == 1, "sow again on released site")
	_check_mode(m, QK)
	return true


func _test_blocked_sites(tree: SceneTree, m) -> bool:
	await _fresh(tree, m)
	var w = m.world
	var hud = m.hud
	w.storage_ring.items = {"qingya_cao": 4}
	hud.plant_button.pressed.emit()
	var buildings: Array = w.buildings.duplicate()
	var occupied: Dictionary = w.occupied.duplicate()
	var fog := Defs.XUANYIN_FIELD_ORIGIN
	_check(w.is_realm_fogged(fog), "rare field starts in fog")
	m._on_left_click_tile(fog)
	await _refresh(tree, m)
	_check(hud._toast.text == m._fog_hint(), "fog feedback")
	_check_mode(m, QK)
	w._expand_realm_fog_to_rank(2)
	var belt := _site(w)
	_check(w.place_belt(belt, Vector2i.RIGHT), "place belt fixture")
	for tile in [belt, Defs.LINGYAN_A_ORIGIN, _site(w, "occupied"), _site(w, "terrain")]:
		hud._toast.visible = false
		var reason: String = w.sow_transplant_block_reason(QK, tile)
		m._on_left_click_tile(tile)
		await _refresh(tree, m)
		_check(hud._toast.is_visible_in_tree() and hud._toast.text == Loc.t("toast.wild_sow_" + reason), "blocked footprint feedback: %s" % reason)
		_check(w.buildings == buildings and w.occupied == occupied and w.belts.has(belt) and w.storage_ring.count("qingya_cao") == 4, "blocked click leaves map and herbs untouched")
		_check_mode(m, QK)
	w.remove_belt(belt)
	m._on_left_click_tile(belt)
	await _refresh(tree, m)
	_check(w.building_at(belt) != null and w.storage_ring.count("qingya_cao") == 0, "legal placement succeeds after rejection")
	_check_mode(m, QK)
	return true


func _test_layout(tree: SceneTree, m) -> bool:
	var old_size := tree.root.size
	for config in [[old_size, 75], [old_size, 90], [old_size, 100], [old_size, 110], [old_size, 125], [Vector2i(640, 360), 125]]:
		tree.root.size = config[0]
		var pct: int = config[1]
		await _fresh(tree, m, pct)
		var hud = m.hud
		var root: Rect2 = hud.get_viewport().get_visible_rect().grow(EPS)
		var bar: Rect2 = hud._toolbar.get_global_rect()
		var label := "%s %d%%" % [root.size, pct]
		_check(root.encloses(bar) and bar.grow(EPS).encloses(hud.plant_button.get_global_rect()), label + " planting entry fits bottom toolbar")
		m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
		await _refresh(tree, m)
		var sel: Rect2 = hud._sel_scroll.get_global_rect()
		_check(root.encloses(sel) and not sel.intersects(bar), label + " field panel above bottom toolbar")
		_check(hud._wild_note.is_visible_in_tree() and not hud._wild_note.clip_text and hud._wild_note.autowrap_mode != TextServer.AUTOWRAP_OFF, label + " removal note wraps")
		_check(sel.grow(EPS).encloses(hud._wild_action_button.get_global_rect()), label + " removal action fits panel")
		hud._wild_action_button.pressed.emit()
		await _refresh(tree, m)
		var picker: Rect2 = hud._transplant_toolbar.get_global_rect()
		_check(root.encloses(picker) and not picker.intersects(bar), label + " planting bar visible above bottom toolbar")
		_check(hud.plant_button.text == "灵田", label + " 灵田入口")
		_check(not picker.intersects(hud._guide_panel.get_global_rect()), label + " planting bar %s avoids handbook %s" % [picker, hud._guide_panel.get_global_rect()])
		var rects: Array[Rect2] = []
		for kind in Defs.PLANT_KINDS:
			var btn: Button = hud._transplant_buttons[kind]
			var rect := btn.get_global_rect()
			_check(btn.is_visible_in_tree() and not btn.clip_text and btn.size.x + EPS >= btn.get_combined_minimum_size().x, label + " readable " + kind)
			_check(picker.grow(EPS).encloses(rect) and root.encloses(rect), label + " button fits " + kind)
			for other in rects:
				_check(not other.intersects(rect), label + " no overlapping varieties")
			rects.append(rect)
	tree.root.size = old_size
	m.hud.set_ui_scale(0.8)
	return true
