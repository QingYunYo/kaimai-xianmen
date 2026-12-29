extends RefCounted
## 0.36 野生灵田迁植 UI 专项：真实 Main+HUD 的只读面板、起出返草、待重种栏、重种/换位循环、拒绝反馈与多缩放布局。

const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")

const TEST_DIR := "res://_tmp/m2_test_transplant_ui"
const SETTINGS_PATH := "res://_tmp/m2_test_transplant_ui_settings.json"
const START := Rect2i(22, 14, 20, 20)
const MID := Rect2i(12, 8, 40, 32)
const WHOLE := Rect2i(0, 0, 64, 48)
const QK := "qingya_field"
const CK := "chiyang_field"
const EPS := 0.6
const PENDING_ACTIVE_COLOR := Color(1.0, 0.86, 0.55)
const PENDING_IDLE_COLOR := Color(1.0, 1.0, 1.0)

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


func _frames(tree: SceneTree, n: int = 2) -> void:
	for i in n:
		await tree.process_frame


func _fresh(tree: SceneTree, m, pct: float = 100.0) -> void:
	if m.flow == MainScript.Flow.PAUSED:
		m._resume_from_pause()
	var ok: bool = m.start_new_game(false)
	if not ok:
		_check(false, "fixture starts a fresh new game")
	m.hud.set_ui_scale(pct / 100.0 * 0.8)
	m.set_process(false)
	m.view.set_process(false)
	await _frames(tree, 2)
	m._refresh_hud()
	await _frames(tree, 1)


func _footprint(origin: Vector2i, size: int = 2) -> Array:
	var cells: Array = []
	for dy in range(size):
		for dx in range(size):
			cells.append(origin + Vector2i(dx, dy))
	return cells


func _visible_buttons(node: Node, out: Array = []) -> Array:
	if node is Control and not (node as Control).is_visible_in_tree():
		return out
	if node is BaseButton:
		out.append(node)
	for c in node.get_children():
		_visible_buttons(c, out)
	return out


func _any_button_text_has(buttons: Array, needles: Array) -> bool:
	for b in buttons:
		for n in needles:
			if str((b as Button).text).contains(str(n)):
				return true
	return false


func _find_site(w, rect: Rect2i, size: int = 2, avoid: Array = []) -> Vector2i:
	for y in range(rect.position.y, rect.end.y - size + 1):
		for x in range(rect.position.x, rect.end.x - size + 1):
			var origin := Vector2i(x, y)
			var ok: bool = true
			for dy in range(-1, size + 1):
				for dx in range(-1, size + 1):
					var c := origin + Vector2i(dx, dy)
					if avoid.has(c) or w.occupied.has(c) or w.belts.has(c):
						ok = false
			for dy in range(size):
				for dx in range(size):
					var c := origin + Vector2i(dx, dy)
					if not w.in_bounds(c) or w.is_terrain_blocked(c) or w.is_realm_fogged(c) or w.occupied.has(c) or w.belts.has(c):
						ok = false
			if ok:
				return origin
	return Vector2i(-1, -1)


func _find_overlap_origin(w, rect: Rect2i, size: int = 2) -> Vector2i:
	for y in range(rect.position.y, rect.end.y - size + 1):
		for x in range(rect.position.x, rect.end.x - size + 1):
			var o := Vector2i(x, y)
			if w.is_terrain_blocked(o) or w.is_realm_fogged(o) or w.occupied.has(o) or w.belts.has(o) or w.building_at(o) != null:
				continue
			if w.sow_transplant_block_reason(QK, o) == "occupied":
				return o
	return Vector2i(-1, -1)


func _find_terrain_origin(w, rect: Rect2i, size: int = 2) -> Vector2i:
	for y in range(rect.position.y, rect.end.y - size + 1):
		for x in range(rect.position.x, rect.end.x - size + 1):
			var o := Vector2i(x, y)
			if w.is_terrain_blocked(o) or w.is_realm_fogged(o) or w.occupied.has(o) or w.belts.has(o) or w.building_at(o) != null:
				continue
			if w.sow_transplant_block_reason(QK, o) == "terrain":
				return o
	return Vector2i(-1, -1)


func _find_fog_spot(w) -> Vector2i:
	for y in range(Defs.MAP_SIZE.y):
		for x in range(Defs.MAP_SIZE.x):
			var c := Vector2i(x, y)
			if w.is_realm_fogged(c) and not w.is_terrain_blocked(c):
				return c
	return Vector2i(-1, -1)


func _find_belt_spot(w) -> Vector2i:
	for y in range(START.position.y, START.end.y):
		for x in range(START.position.x, START.end.x):
			var c := Vector2i(x, y)
			if w.can_place_belt(c) and not w.belts.has(c) and not w.occupied.has(c) and not w.is_realm_fogged(c):
				return c
	return Vector2i(-1, -1)


func _pending_text(kind: String, stock: int) -> String:
	return Loc.tf("hud.wild.pending_button", [Defs.building_name(kind), stock, Defs.TRANSPLANT_PLANT_COST])


func _sowed_text(kind: String) -> String:
	var item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[kind])
	return Loc.tf("toast.wild_field_sowed", [Defs.TRANSPLANT_PLANT_COST, Defs.item_name(item), Defs.building_name(kind)])


func _uprooted_text(kind: String, returned: int) -> String:
	var item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[kind])
	return Loc.tf("toast.wild_field_uprooted", [Defs.building_name(kind), Defs.item_name(item), returned])


func _check_rect_inside(outer: Rect2, inner: Rect2, eps: float, msg: String) -> void:
	var ok: bool = inner.position.x >= outer.position.x - eps and inner.position.y >= outer.position.y - eps and inner.end.x <= outer.end.x + eps and inner.end.y <= outer.end.y + eps
	_check(ok, "%s (inner=%s outer=%s)" % [msg, str(inner), str(outer)])


func _check_button_readable(btn: Button, factor: float, title: String) -> void:
	_check(btn.is_visible_in_tree() and btn.text.strip_edges() != "", "%s: button visible with non-empty text" % title)
	_check(not btn.clip_text, "%s: button does not clip its label" % title)
	var rect: Rect2 = btn.get_global_rect()
	var min_local: Vector2 = btn.get_combined_minimum_size()
	var min_global: Vector2 = min_local * factor
	_check(rect.size.x >= min_global.x - EPS and rect.size.y >= min_global.y - EPS, "%s: text fits button rect=%s min=%s x scale=%.2f" % [title, str(rect.size), str(min_local), factor])


func _check_label_readable(label: Label, factor: float, title: String) -> void:
	_check(label.is_visible_in_tree() and label.text.strip_edges() != "", "%s: note visible with non-empty text" % title)
	_check(label.autowrap_mode != TextServer.AUTOWRAP_OFF and not label.clip_text, "%s: note wraps without clipping" % title)
	var rect: Rect2 = label.get_global_rect()
	var min_local: Vector2 = label.get_combined_minimum_size()
	var min_global: Vector2 = min_local * factor
	_check(rect.size.x >= min_global.x - EPS and rect.size.y >= min_global.y - EPS, "%s: wrapped note height/width fits rect=%s min=%s x scale=%.2f" % [title, str(rect.size), str(min_local), factor])


func run_all(tree: SceneTree) -> int:
	_cleanup_fixture()
	Loc.reset_missing()
	var m = load("res://scenes/main.tscn").instantiate()
	m.save_dir_override = TEST_DIR
	m.settings_path_override = SETTINGS_PATH
	tree.root.add_child(m)
	m.start_new_game(false)
	m.set_process(false)
	m.view.set_process(false)
	await _frames(tree, 2)
	await _test_initial_select_and_uproot(tree, m)
	await _test_cancel_and_resume_paths(tree, m)
	await _test_sow_relocation_and_production(tree, m)
	await _test_relocation_cycle_and_refunds(tree, m)
	await _test_rejections(tree, m)
	await _test_site_and_other_building_feedback(tree, m)
	await _test_initial_readonly_and_non_initial(tree, m)
	await _test_layout_scales(tree, m)
	m.queue_free()
	await tree.process_frame
	_cleanup_fixture()
	return failed


# ---------------------------------------------------------------------------
# (1) 普通新局、初始只读面板、真实按钮起出、待重种栏与 toast
# ---------------------------------------------------------------------------
func _test_initial_select_and_uproot(tree: SceneTree, m) -> void:
	await _fresh(tree, m)
	var w = m.world
	var hud = m.hud
	var q_item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[QK])
	# 普通新局：不显示迁植待重种工具栏/按钮/说明
	_check(w.pending_transplant_kinds().is_empty(), "fresh game has no pending transplant kinds")
	_check(not hud._transplant_toolbar.visible and not hud._transplant_toolbar.is_visible_in_tree(), "fresh game hides pending toolbar")
	_check(not hud._transplant_buttons[QK].is_visible_in_tree() and not hud._transplant_buttons[CK].is_visible_in_tree(), "fresh game hides every pending button")
	_check(not hud._wild_box.is_visible_in_tree() and not hud._wild_action_button.is_visible_in_tree(), "fresh game without selection hides readonly wild box/button")
	var field = w.building_at(Defs.QINGYA_FIELD_ORIGIN)
	_check(field != null and str(field.kind) == QK and w.is_original_wild_field(field) and not bool(field.transplanted), "initial qingya field exists as original wild field")
	# 选中初始田
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 3)
	_check(m.selected == field, "left click selects the initial qingya field")
	_check(hud._wild_box.is_visible_in_tree() and hud._wild_action_button.is_visible_in_tree() and hud._wild_note.is_visible_in_tree(), "selecting initial field shows readonly note and action button")
	_check(hud._wild_action_button.text == Loc.tf("hud.wild.uproot_button", [Defs.FIELD_UPROOT_RETURN]), "initial field button reads 起出并备种（回收 6 株）")
	_check(hud._wild_note.text == Loc.tf("hud.desc.wild_initial", [Defs.FIELD_UPROOT_RETURN, Defs.item_name(q_item), Defs.TRANSPLANT_PLANT_COST]), "initial field note explains 6 base return, buffer carry and no partial-growth cash-in")
	_check(hud._wild_note.text.contains("初始野生田") and hud._wild_note.text.contains("不折现"), "initial note is the readonly explanation for initial fields")
	_check(not hud._wild_action_button.disabled, "initial uproot button is enabled")
	var sel_btns: Array = _visible_buttons(hud._sel_panel)
	_check(sel_btns.size() == 1 and sel_btns[0] == hud._wild_action_button, "initial wild selection exposes only the transplant action button")
	_check(not hud._rotation_box.is_visible_in_tree() and not hud._building_actions.is_visible_in_tree(), "wild selection shows no old rotation/demolish/sell action rows")
	_check(not _any_button_text_has(sel_btns, ["售卖", "出售", "拆除", "换向", "旋转"]), "wild selection has no old sell/demolish/rotate button text")
	_check(not m._demolish_mode and m.tool_id == "" and m.transplant_kind == "", "just selecting the initial field enters no build/demolish/transplant mode")
	# 设置成长中进度与已收缓冲，真实按按钮
	field.progress_ticks = 37
	field.output_buf[q_item] = 2
	var stock0: int = w.storage_ring.count(q_item)
	var items0: Dictionary = w.storage_ring.items.duplicate(true)
	var buildings0: int = w.buildings.size()
	var occupied0: int = w.occupied.size()
	_check(stock0 == 0, "fresh ring starts without qingya herbs")
	_check(hud._wild_action_button.pressed.get_connections().size() >= 1, "uproot button is wired to a real pressed handler")
	hud._wild_action_button.pressed.emit()
	await _frames(tree, 2)
	# 田从 buildings/occupied 消失
	_check(not w.buildings.has(field) and w.buildings.size() == buildings0 - 1, "real button press removes the initial field from buildings")
	for c in _footprint(Defs.QINGYA_FIELD_ORIGIN):
		_check(not w.occupied.has(c) and w.building_at(c) == null, "uproot frees occupied cell %s" % str(c))
	_check(w.occupied.size() == occupied0 - 4, "uproot frees exactly the 2x2 occupied cells")
	# 库存同草 +6，另带上已收缓冲 2（半轮进度不折现）
	var items1: Dictionary = w.storage_ring.items.duplicate(true)
	var items_expect: Dictionary = items0.duplicate(true)
	items_expect[q_item] = 8
	_check(w.storage_ring.count(q_item) == stock0 + 8, "uproot adds 6 base herbs plus 2 buffered herbs to ring (0 -> 8)")
	_check(items1 == items_expect, "uproot changes only the same-kind herb stock by +8")
	# pending 数组、模式、选中清空
	_check(w.pending_transplant_kinds() == [QK], "uproot records a pending transplant quota for qingya")
	_check(m.transplant_kind == QK and m.view.transplant_kind == QK, "uproot automatically enters transplant mode for qingya")
	_check(m.selected == null and not hud._wild_box.is_visible_in_tree(), "uproot clears selection and hides the wild selection box")
	_check(m.tool_id == "" and not m._demolish_mode, "uproot mode uses no build tool or demolish mode")
	# HUD 待重种按钮/工具栏/提示
	_check(hud._transplant_toolbar.is_visible_in_tree() and hud._transplant_buttons[QK].is_visible_in_tree(), "pending toolbar and qingya button appear after uproot")
	_check(not hud._transplant_buttons[CK].is_visible_in_tree(), "chiyang pending button stays hidden while only qingya is pending")
	var pb: Button = hud._transplant_buttons[QK]
	_check(pb.text == _pending_text(QK, 8), "pending button shows live ring count and 4-cost (戒内 8 株，耗 4)")
	_check(pb.tooltip_text == Loc.tf("hud.wild.pending_tip", [Defs.item_name(q_item), Defs.TRANSPLANT_PLANT_COST]), "pending button tooltip explains replanting uses ring herbs and no casket")
	_check(hud._transplant_active_kind == QK and pb.modulate.is_equal_approx(PENDING_ACTIVE_COLOR), "active pending button is highlighted while its mode is armed")
	_check(pb.pressed.get_connections().size() >= 1, "pending button is wired to a real resume handler")
	_check(hud._hint_label.text == Loc.tf("hint.transplant_site", [Defs.building_name(QK), Defs.TRANSPLANT_PLANT_COST]), "hint explains left-click sowing, right-click cancel and toolbar resume")
	# 真实 toast
	_check(hud._toast.visible and hud._toast.is_visible_in_tree(), "uproot shows a visible toast")
	_check(hud._toast.text == _uprooted_text(QK, 8), "uproot toast reports 青芽草×8 returned incl. buffer")
	_check(hud._toast.modulate.a > 0.99, "uproot toast is fully opaque")


# ---------------------------------------------------------------------------
# (3a) 取消/右键/Esc/工具/拆除切换清除迁植模式，待重种名额保留
# ---------------------------------------------------------------------------
func _test_cancel_and_resume_paths(tree: SceneTree, m) -> void:
	await _fresh(tree, m)
	var w = m.world
	var hud = m.hud
	var q_item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[QK])
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 1)
	hud._wild_action_button.pressed.emit()
	await _frames(tree, 2)
	_check(m.transplant_kind == QK and w.storage_ring.count(q_item) == 6 and w.pending_transplant_kinds() == [QK], "cancel fixture: uproot gives 6 herbs, one pending quota and armed mode")
	# 右键取消
	m._handle_right_click()
	m._refresh_hud()
	await _frames(tree, 1)
	_check(m.transplant_kind == "" and m.view.transplant_kind == "", "right click clears transplant mode on Main and view")
	_check(m.selected == null and m.tool_id == "" and not m._demolish_mode, "right click leaves selection/tool/demolish empty")
	_check(w.pending_transplant_kinds() == [QK] and w.storage_ring.count(q_item) == 6 and not w.has_building_kind(QK), "right click keeps pending quota and stock without rebuilding the field")
	_check(hud._transplant_toolbar.is_visible_in_tree() and hud._transplant_buttons[QK].is_visible_in_tree(), "right click keeps pending toolbar available")
	# 从待重种按钮恢复
	hud._transplant_buttons[QK].pressed.emit()
	await _frames(tree, 2)
	m._refresh_hud()
	_check(m.transplant_kind == QK and m.view.transplant_kind == QK and m.selected == null and m.tool_id == "", "pending button re-enters transplant mode with no stale selection")
	_check(hud._transplant_buttons[QK].modulate.is_equal_approx(PENDING_ACTIVE_COLOR), "re-entered pending button is highlighted again")
	_check(hud._hint_label.text == Loc.tf("hint.transplant_site", [Defs.building_name(QK), Defs.TRANSPLANT_PLANT_COST]), "resumed mode restores transplant hint")
	# Esc：手札展开时第一下只收手札，第二下只取消选地且不暂停
	_check(hud._guide_expanded, "fresh game starts with handbook expanded (layered Esc precondition)")
	var esc: InputEventKey = _key(KEY_ESCAPE)
	m._handle_key(esc)
	m._refresh_hud()
	await _frames(tree, 2)
	_check(not hud._guide_expanded, "first Esc while handbook expanded collapses the handbook")
	_check(m.flow == MainScript.Flow.PLAYING and m.transplant_kind == QK and m.view.transplant_kind == QK, "first Esc only closes handbook: still playing and transplant mode stays armed")
	_check(not m.pause_menu.visible and hud.visible, "first Esc does not open pause menu or hide HUD")
	m._handle_key(esc)
	m._refresh_hud()
	await _frames(tree, 2)
	_check(m.transplant_kind == "" and m.view.transplant_kind == "", "second Esc cancels transplant mode")
	_check(m.flow == MainScript.Flow.PLAYING and not m.pause_menu.visible and hud.visible and m.view.visible, "Esc cancelling transplant mode does NOT pause the game")
	_check(m.selected == null and not m._demolish_mode, "Esc cancel leaves nothing selected and no demolish mode")
	_check(w.pending_transplant_kinds() == [QK] and w.storage_ring.count(q_item) == 6 and not w.has_building_kind(QK), "Esc cancel keeps pending quota, stock and empty site")
	_check(hud._transplant_toolbar.is_visible_in_tree() and not hud._transplant_buttons[QK].modulate.is_equal_approx(PENDING_ACTIVE_COLOR), "after Esc cancel pending bar remains but highlight is off")
	# 手札已收起时：单次 Esc 直接取消且不暂停
	hud._transplant_buttons[QK].pressed.emit()
	await _frames(tree, 2)
	_check(m.transplant_kind == QK and m.flow == MainScript.Flow.PLAYING, "pending button resumes again with handbook closed")
	m._handle_key(esc)
	m._refresh_hud()
	await _frames(tree, 2)
	_check(m.transplant_kind == "" and m.view.transplant_kind == "", "single Esc with handbook closed cancels transplant mode immediately")
	_check(m.flow == MainScript.Flow.PLAYING and not m.pause_menu.visible and hud.visible and m.view.visible, "single Esc cancel with handbook closed stays in PLAYING without pause menu")
	# 数字热键切工具清除迁植模式
	hud._transplant_buttons[QK].pressed.emit()
	await _frames(tree, 2)
	_check(m.transplant_kind == QK, "resumed before tool hotkey")
	m._handle_key(_key(KEY_3))
	m._refresh_hud()
	await _frames(tree, 2)
	_check(m.tool_id == "danlu", "KEY_3 selects the danlu build tool")
	_check(m.transplant_kind == "" and m.view.transplant_kind == "", "tool hotkey switch clears transplant mode on Main and view")
	_check(m.selected == null and not m._demolish_mode and w.storage_ring.count(q_item) == 6 and w.pending_transplant_kinds() == [QK], "tool hotkey switch keeps stock/pending and no selection")
	m._handle_right_click()
	m._refresh_hud()
	await _frames(tree, 1)
	_check(m.tool_id == "" and m.transplant_kind == "", "right click exits the tool before next resume")
	# HUD 工具栏按钮切工具清除迁植模式
	hud._transplant_buttons[QK].pressed.emit()
	await _frames(tree, 2)
	_check(m.transplant_kind == QK, "resumed before HUD tool button")
	var belt_btn: Button = hud._tool_buttons["belt"]
	_check(belt_btn.is_visible_in_tree() and belt_btn.pressed.get_connections().size() >= 1, "belt tool button is visible and wired in HUD")
	belt_btn.pressed.emit()
	m._refresh_hud()
	await _frames(tree, 2)
	_check(m.tool_id == "belt", "HUD tool button selects the belt tool")
	_check(m.transplant_kind == "" and m.view.transplant_kind == "" and m.selected == null, "HUD tool button switch clears transplant mode and selection")
	_check(w.pending_transplant_kinds() == [QK] and w.storage_ring.count(q_item) == 6 and not w.has_building_kind(QK), "HUD tool button switch leaves pending/stock/site untouched")
	m._handle_right_click()
	m._refresh_hud()
	await _frames(tree, 1)
	# 退格拆除模式切换清除迁植模式
	hud._transplant_buttons[QK].pressed.emit()
	await _frames(tree, 2)
	_check(m.transplant_kind == QK, "resumed before demolish toggle")
	var back: InputEventKey = _key(KEY_BACKSPACE)
	m._handle_key(back)
	m._refresh_hud()
	await _frames(tree, 2)
	_check(m._demolish_mode and m.transplant_kind == "" and m.view.transplant_kind == "", "toggling demolish mode on clears transplant mode")
	_check(m.selected == null and w.pending_transplant_kinds() == [QK] and w.storage_ring.count(q_item) == 6 and not w.has_building_kind(QK), "demolish toggle keeps pending/stock and creates no field")
	m._handle_key(back)
	m._refresh_hud()
	await _frames(tree, 2)
	_check(not m._demolish_mode and m.transplant_kind == "", "toggling demolish mode back off keeps transplant mode cleared")
	# 取消后待重种按钮仍能恢复
	hud._transplant_buttons[QK].pressed.emit()
	await _frames(tree, 2)
	_check(m.transplant_kind == QK and m.view.transplant_kind == QK, "pending button still resumes after tool/demolish cancels")
	m._handle_right_click()
	m._refresh_hud()
	await _frames(tree, 1)
	_check(m.transplant_kind == "" and hud._transplant_toolbar.is_visible_in_tree() and hud._transplant_buttons[QK].is_visible_in_tree(), "right click cancel leaves the pending toolbar visible")


# ---------------------------------------------------------------------------
# (2) 合法空地种成迁植田：扣 4、余 2 留戒、状态/文案/toast、正常生长与产物
# ---------------------------------------------------------------------------
func _test_sow_relocation_and_production(tree: SceneTree, m) -> void:
	await _fresh(tree, m)
	var w = m.world
	var hud = m.hud
	var q_item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[QK])
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 1)
	hud._wild_action_button.pressed.emit()
	await _frames(tree, 2)
	_check(w.storage_ring.count(q_item) == 6 and m.transplant_kind == QK, "sow fixture: uproot returns 6 and arms mode")
	var site: Vector2i = _find_site(w, START, 2, _footprint(Defs.QINGYA_FIELD_ORIGIN))
	_check(site.x >= 0 and site != Defs.QINGYA_FIELD_ORIGIN, "fixture finds a legal 2x2 revealed empty site away from the old field")
	var buildings_before: int = w.buildings.size()
	var occupied_before: int = w.occupied.size()
	var items_before: Dictionary = w.storage_ring.items.duplicate(true)
	hud._toast.text = ""
	hud._toast.visible = false
	m._on_left_click_tile(site)
	m._refresh_hud()
	await _frames(tree, 3)
	var nf = w.building_at(site)
	_check(nf != null and str(nf.kind) == QK, "clicking a legal 2x2 empty site plants a qingya field at that origin")
	_check(nf != null and bool(nf.transplanted) and w.is_transplanted_wild_field(nf) and not w.is_original_wild_field(nf), "new field is flagged transplanted, not original")
	if nf != null:
		_check(nf.origin == site, "new field origin equals the clicked site")
		for c in _footprint(site):
			_check(w.occupied.get(c) == nf, "new field owns footprint cell %s in occupied" % str(c))
		_check(nf.progress_ticks == 0 and int(nf.output_buf.get(q_item, -1)) == 0 and int(nf.total_produced.get(q_item, -1)) == 0, "new field starts at zero progress, zero buffer and zero total produced")
	_check(w.buildings.has(nf) and w.buildings.size() == buildings_before + 1, "sowing adds exactly one building to buildings")
	_check(w.occupied.size() == occupied_before + 4, "sowing occupies exactly four footprint cells")
	_check(w.building_at(Defs.QINGYA_FIELD_ORIGIN) == null, "old qingya origin stays empty after relocating")
	for c in _footprint(Defs.QINGYA_FIELD_ORIGIN):
		_check(not w.occupied.has(c), "old qingya cell %s stays free after relocating" % str(c))
	_check(w.storage_ring.count(q_item) == 2, "sow deducts exactly 4 herbs and leaves the remaining 2 in ring")
	var items_expect: Dictionary = items_before.duplicate(true)
	items_expect[q_item] = 2
	_check(w.storage_ring.items == items_expect, "sowing deducts only 4 qingya herbs and touches nothing else in ring")
	_check(m.transplant_kind == "" and m.view.transplant_kind == "", "successful sow exits transplant mode on Main and view")
	_check(m.selected == nf, "newly sown field becomes selected")
	_check(w.pending_transplant_kinds().is_empty(), "pending quota is consumed once the kind is planted again")
	_check(not hud._transplant_toolbar.is_visible_in_tree() and not hud._transplant_buttons[QK].is_visible_in_tree(), "pending toolbar/button disappear after successful sow")
	_check(hud._toast.visible and hud._toast.is_visible_in_tree(), "successful sow shows a visible toast")
	_check(hud._toast.text == _sowed_text(QK), "sow toast reports 4 herbs, qingya and restart-from-zero")
	_check(hud._wild_box.is_visible_in_tree() and hud._wild_action_button.is_visible_in_tree() and hud._wild_note.is_visible_in_tree(), "relocated field selection shows the wild panel")
	_check(hud._wild_action_button.text == Loc.tf("hud.wild.relocate_button", [Defs.TRANSPLANT_PLANT_COST]), "relocated field button reads 起出换位（回收 4 株）")
	_check(hud._wild_note.text == Loc.tf("hud.desc.wild_transplanted", [Defs.item_name(q_item), Defs.TRANSPLANT_PLANT_COST, Defs.TRANSPLANT_PLANT_COST]), "relocated note explains base 4 return incl. buffer and 4-cost restart")
	var sel_btns: Array = _visible_buttons(hud._sel_panel)
	_check(sel_btns.size() == 1 and sel_btns[0] == hud._wild_action_button, "relocated selection exposes only the relocate button")
	_check(not hud._rotation_box.is_visible_in_tree() and not hud._building_actions.is_visible_in_tree(), "relocated selection shows no old rotation/demolish/sell rows")
	_check(hud._hint_label.text != Loc.tf("hint.transplant_site", [Defs.building_name(QK), Defs.TRANSPLANT_PLANT_COST]), "transplant site-picking hint is cleared after sow")
	# 迁植田正常生长与产物
	_check(nf != null and w.is_building_revealed(nf), "new transplanted field is revealed for growth")
	var period: int = Defs.days_to_ticks(float(Defs.BUILDING_KINDS[QK]["period_days"]))
	_check(period == 60, "qingya field growth period is 60 ticks (6 days)")
	for i in range(period - 1):
		w.step_tick()
	_check(nf.progress_ticks == period - 1 and int(nf.output_buf.get(q_item, 0)) == 0 and int(nf.total_produced.get(q_item, 0)) == 0, "after 59 ticks new field has 59 progress and no output yet")
	_check(w.storage_ring.count(q_item) == 2, "field production stays in field buffer, not directly in ring")
	w.step_tick()
	_check(nf.progress_ticks == 0 and int(nf.output_buf.get(q_item, -1)) == 1 and int(nf.total_produced.get(q_item, -1)) == 1, "60th tick rolls over, produces 1 qingya_cao into buffer and resets progress")
	for i in range(period):
		w.step_tick()
	_check(int(nf.output_buf.get(q_item, -1)) == 2 and int(nf.total_produced.get(q_item, -1)) == 2, "new field keeps producing normally on the next cycle (buffer 2)")
	_check(w.storage_ring.count(q_item) == 2, "auto-produced herbs remain in buffer until relocated with the field")


# ---------------------------------------------------------------------------
# (3b) 迁植田真实循环换位：返 4（带缓冲/不带半轮），连续换位 A->B->C
# ---------------------------------------------------------------------------
func _test_relocation_cycle_and_refunds(tree: SceneTree, m) -> void:
	await _fresh(tree, m)
	var w = m.world
	var hud = m.hud
	var q_item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[QK])
	var original = w.building_at(Defs.QINGYA_FIELD_ORIGIN)
	var buildings0: int = w.buildings.size()
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 1)
	hud._wild_action_button.pressed.emit()
	await _frames(tree, 2)
	var old_fp_q: Array = _footprint(Defs.QINGYA_FIELD_ORIGIN)
	var site_a: Vector2i = _find_site(w, START, 2, old_fp_q)
	_check(site_a.x >= 0, "cycle fixture finds legal site A")
	hud._toast.text = ""
	hud._toast.visible = false
	m._on_left_click_tile(site_a)
	await _frames(tree, 2)
	var fa = w.building_at(site_a)
	_check(fa != null and bool(fa.transplanted) and w.storage_ring.count(q_item) == 2 and m.selected == fa, "cycle: sowing site A leaves 2 herbs and selects the transplanted field")
	_check(hud._wild_action_button.is_visible_in_tree() and hud._wild_action_button.text == Loc.tf("hud.wild.relocate_button", [Defs.TRANSPLANT_PLANT_COST]), "cycle: field A selected shows 起出换位（回收 4 株）")
	for i in range(60):
		w.step_tick()
	_check(fa.progress_ticks == 0 and int(fa.output_buf.get(q_item, 0)) == 1, "cycle: field A has 1 buffered herb after 60 ticks")
	# 首次换位：返 4 + 缓冲 1 = 5
	hud._toast.text = ""
	hud._toast.visible = false
	hud._wild_action_button.pressed.emit()
	await _frames(tree, 2)
	_check(not w.buildings.has(fa) and w.buildings.size() == buildings0 - 1 and w.building_at(site_a) == null, "cycle: relocating field A removes it from buildings, leaving initial count minus the uprooted original (%d -> %d)" % [buildings0, w.buildings.size()])
	for c in _footprint(site_a):
		_check(not w.occupied.has(c), "cycle: relocating field A frees occupied cell %s" % str(c))
	_check(w.storage_ring.count(q_item) == 7, "cycle: relocating field A refunds base 4 + buffered 1 (ring 2 -> 7)")
	_check(w.pending_transplant_kinds() == [QK] and not w.has_building_kind(QK), "cycle: relocating field A records one pending quota and leaves no qingya field on map")
	_check(m.transplant_kind == QK and m.view.transplant_kind == QK and m.selected == null, "cycle: relocate automatically re-arms transplant mode and clears selection")
	_check(hud._toast.visible and hud._toast.text == _uprooted_text(QK, 5), "cycle: relocate toast reports 5 herbs returned incl. 1 buffer")
	_check(hud._transplant_toolbar.is_visible_in_tree() and hud._transplant_buttons[QK].is_visible_in_tree(), "cycle: pending toolbar/button appear after relocate")
	_check(hud._transplant_buttons[QK].text == _pending_text(QK, 7), "cycle: pending button live count shows 7 herbs in ring")
	_check(hud._transplant_buttons[QK].modulate.is_equal_approx(PENDING_ACTIVE_COLOR), "cycle: pending button highlighted while relocate mode armed")
	# 第二次种下 B
	var avoid_b: Array = _footprint(site_a) + old_fp_q
	var site_b: Vector2i = _find_site(w, START, 2, avoid_b)
	_check(site_b.x >= 0 and site_b != site_a, "cycle fixture finds legal site B different from A and old origin")
	hud._toast.text = ""
	hud._toast.visible = false
	m._on_left_click_tile(site_b)
	await _frames(tree, 2)
	var fb = w.building_at(site_b)
	_check(fb != null and bool(fb.transplanted) and fb.progress_ticks == 0 and int(fb.output_buf.get(q_item, -1)) == 0, "cycle: site B becomes a fresh transplanted field with zero progress/buffer")
	_check(w.storage_ring.count(q_item) == 3 and m.selected == fb and m.transplant_kind == "" and m.view.transplant_kind == "", "cycle: sowing B costs 4 (7 -> 3), selects B and leaves mode")
	_check(not w.buildings.has(fa) and not hud._transplant_toolbar.is_visible_in_tree(), "cycle: field A is gone and pending toolbar hides")
	_check(hud._wild_action_button.text == Loc.tf("hud.wild.relocate_button", [Defs.TRANSPLANT_PLANT_COST]), "cycle: field B selected shows relocate button")
	# 59 tick 半轮进度不折现：只返 4
	for i in range(59):
		w.step_tick()
	_check(fb.progress_ticks == 59 and int(fb.output_buf.get(q_item, 0)) == 0, "cycle: field B at 59 ticks has partial progress but zero buffered output")
	hud._toast.text = ""
	hud._toast.visible = false
	hud._wild_action_button.pressed.emit()
	await _frames(tree, 2)
	_check(not w.buildings.has(fb) and w.building_at(site_b) == null, "cycle: relocating field B removes it from map")
	_check(w.storage_ring.count(q_item) == 7, "cycle: relocating field B refunds only base 4; 59 ticks partial progress is not cashed (3 -> 7)")
	_check(hud._toast.visible and hud._toast.text == _uprooted_text(QK, 4), "cycle: relocate toast reports exactly 4 herbs, no growth cash-in")
	_check(w.pending_transplant_kinds() == [QK] and m.transplant_kind == QK and m.selected == null, "cycle: second relocate re-arms mode with one pending quota")
	_check(hud._transplant_buttons[QK].text == _pending_text(QK, 7), "cycle: pending button count refreshed to 7")
	# 第三次种下 C，证明可继续换位
	var avoid_c: Array = _footprint(site_b) + _footprint(site_a) + old_fp_q
	var site_c: Vector2i = _find_site(w, START, 2, avoid_c)
	_check(site_c.x >= 0 and site_c != site_b and site_c != site_a, "cycle fixture finds legal site C")
	hud._toast.text = ""
	hud._toast.visible = false
	m._on_left_click_tile(site_c)
	await _frames(tree, 2)
	var fc = w.building_at(site_c)
	_check(fc != null and bool(fc.transplanted) and fc.progress_ticks == 0 and int(fc.output_buf.get(q_item, -1)) == 0, "cycle: site C becomes another fresh transplanted field")
	_check(w.storage_ring.count(q_item) == 3 and m.selected == fc and m.transplant_kind == "", "cycle: sowing C costs 4 (7 -> 3) and selects C; relocation loop continues")
	_check(hud._toast.visible and hud._toast.text == _sowed_text(QK), "cycle: third sow shows the sow toast")
	_check(not w.buildings.has(original) and not w.buildings.has(fa) and not w.buildings.has(fb) and w.has_building_kind(QK), "cycle: only field C remains as qingya; original and A/B are gone")
	for c in old_fp_q + _footprint(site_a) + _footprint(site_b):
		_check(not w.occupied.has(c), "cycle: old cell %s remains free after repeated relocation" % str(c))
	for c in _footprint(site_c):
		_check(w.occupied.get(c) == fc, "cycle: field C owns occupied cell %s" % str(c))
	_check(not hud._transplant_toolbar.is_visible_in_tree() and hud._wild_action_button.is_visible_in_tree(), "cycle: pending toolbar hides and relocated C panel shows")


# ---------------------------------------------------------------------------
# (4) 库存不足 4、满戒回收被拒绝：不改变田/库存，UI 不进入种回
# ---------------------------------------------------------------------------
func _test_rejections(tree: SceneTree, m) -> void:
	var q_item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[QK])
	var c_item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[CK])
	# --- 满戒：初始田起出被拒绝 ---
	await _fresh(tree, m)
	var w = m.world
	var hud = m.hud
	var field = w.building_at(Defs.QINGYA_FIELD_ORIGIN)
	field.progress_ticks = 23
	w.storage_ring.items = {"zhuji_dan": 2500}
	_check(w.storage_ring.used_slots() == 25 and w.storage_ring.free_slots() == 0, "fixture fills all 25 ring slots with storable pills")
	var items_before: Dictionary = w.storage_ring.items.duplicate(true)
	var buildings_before: int = w.buildings.size()
	var occupied_before: int = w.occupied.size()
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 2)
	_check(m.selected == field and hud._wild_action_button.is_visible_in_tree() and hud._wild_action_button.text == Loc.tf("hud.wild.uproot_button", [Defs.FIELD_UPROOT_RETURN]), "full ring: initial field still selectable with uproot button")
	hud._toast.text = ""
	hud._toast.visible = false
	hud._wild_action_button.pressed.emit()
	m._refresh_hud()
	await _frames(tree, 2)
	_check(hud._toast.visible and hud._toast.is_visible_in_tree() and hud._toast.text == Loc.t("toast.wild_uproot_ring_full"), "full ring: refused uproot shows ring-full toast")
	_check(w.buildings.has(field) and w.buildings.size() == buildings_before, "full ring: refused uproot keeps field in buildings")
	_check(w.occupied.size() == occupied_before, "full ring: refused uproot keeps occupied count unchanged")
	for c in _footprint(Defs.QINGYA_FIELD_ORIGIN):
		_check(w.occupied.get(c) == field, "full ring: refused uproot keeps cell %s occupied by the field" % str(c))
	_check(w.storage_ring.items == items_before and w.storage_ring.count(q_item) == 0, "full ring: refused uproot changes no ring item")
	_check(field.progress_ticks == 23 and int(field.output_buf.get(q_item, 0)) == 0, "full ring: refused uproot preserves growth progress and buffer")
	_check(m.transplant_kind == "" and m.view.transplant_kind == "" and m.selected == field, "full ring: refusal does not enter transplant mode; selection stays on field")
	_check(w.pending_transplant_kinds().is_empty() and not hud._transplant_toolbar.is_visible_in_tree(), "full ring: refusal creates no pending quota and no pending toolbar")
	_check(hud._wild_box.is_visible_in_tree() and hud._wild_action_button.text == Loc.tf("hud.wild.uproot_button", [Defs.FIELD_UPROOT_RETURN]), "full ring: wild panel still offers the initial uproot action")
	# --- 库存不足 4：待重种按钮不能进入种回 ---
	await _fresh(tree, m)
	w = m.world
	hud = m.hud
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 1)
	hud._wild_action_button.pressed.emit()
	await _frames(tree, 2)
	_check(w.storage_ring.count(q_item) == 6 and m.transplant_kind == QK and w.pending_transplant_kinds() == [QK], "need-herbs fixture: uproot yields 6 herbs, pending quota and armed mode")
	m._handle_right_click()
	m._refresh_hud()
	await _frames(tree, 1)
	w.storage_ring.items[q_item] = 3
	m._refresh_hud()
	await _frames(tree, 3)
	var pb: Button = hud._transplant_buttons[QK]
	_check(pb.is_visible_in_tree() and hud._transplant_toolbar.is_visible_in_tree(), "stock<4: pending toolbar stays visible while a kind awaits replanting")
	_check(pb.text == _pending_text(QK, 3), "stock<4: pending button reflects only 3 herbs in ring")
	hud._toast.text = ""
	hud._toast.visible = false
	pb.pressed.emit()
	m._refresh_hud()
	await _frames(tree, 3)
	_check(hud._toast.visible and hud._toast.text == Loc.tf("toast.wild_sow_need_herbs", [Defs.item_name(q_item), Defs.TRANSPLANT_PLANT_COST]), "stock<4: pending button refusal explains herb shortfall in toast")
	_check(m.transplant_kind == "" and m.view.transplant_kind == "", "stock<4: UI does not enter replant mode from pending button")
	_check(w.storage_ring.count(q_item) == 3 and w.pending_transplant_kinds() == [QK] and not w.has_building_kind(QK) and w.building_at(Defs.QINGYA_FIELD_ORIGIN) == null, "stock<4: refusal keeps 3 herbs, pending quota and empty map")
	_check(pb.is_visible_in_tree() and not pb.modulate.is_equal_approx(PENDING_ACTIVE_COLOR), "stock<4: pending button stays listed but not highlighted as armed")
	buildings_before = w.buildings.size()
	var site: Vector2i = _find_site(w, START, 2, _footprint(Defs.QINGYA_FIELD_ORIGIN))
	m._on_left_click_tile(site)
	m._refresh_hud()
	await _frames(tree, 3)
	_check(w.building_at(site) == null and w.buildings.size() == buildings_before and w.storage_ring.count(q_item) == 3 and m.transplant_kind == "", "stock<4: clicking a legal site after refusal plants nothing and deducts nothing")
	_check(pb.is_visible_in_tree() and w.pending_transplant_kinds() == [QK], "stock<4: pending toolbar still present after refused site click")
	# --- 已选地模式中库存被耗到不足 4：点合法格被拒绝 ---
	await _fresh(tree, m)
	w = m.world
	hud = m.hud
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 1)
	hud._wild_action_button.pressed.emit()
	await _frames(tree, 2)
	_check(m.transplant_kind == QK and w.storage_ring.count(q_item) == 6, "armed fixture: uproot arms mode with 6 herbs")
	w.storage_ring.items[q_item] = 2
	m._refresh_hud()
	await _frames(tree, 2)
	_check(hud._transplant_buttons[QK].text == _pending_text(QK, 2), "armed fixture: pending button live text updates to 2 herbs")
	site = _find_site(w, START, 2, _footprint(Defs.QINGYA_FIELD_ORIGIN))
	buildings_before = w.buildings.size()
	hud._toast.text = ""
	hud._toast.visible = false
	m._on_left_click_tile(site)
	m._refresh_hud()
	await _frames(tree, 3)
	_check(w.building_at(site) == null and w.buildings.size() == buildings_before and w.storage_ring.count(q_item) == 2, "stock<4 while selecting: legal site click plants nothing and keeps 2 herbs")
	_check(hud._toast.visible and hud._toast.text == Loc.tf("toast.wild_sow_need_herbs", [Defs.item_name(q_item), Defs.TRANSPLANT_PLANT_COST]), "stock<4 while selecting: refused placement explains herb shortfall in toast")
	_check(m.transplant_kind == QK and m.view.transplant_kind == QK and w.pending_transplant_kinds() == [QK], "stock<4 while selecting: armed mode and pending quota remain for later")
	w.storage_ring.items[q_item] = 5
	m._refresh_hud()
	await _frames(tree, 2)
	m._on_left_click_tile(site)
	await _frames(tree, 3)
	var nf = w.building_at(site)
	_check(nf != null and bool(nf.transplanted) and w.storage_ring.count(q_item) == 1 and m.transplant_kind == "", "stock restored >= 4: same pending mode completes sowing and deducts exactly 4 (5 -> 1)")
	# --- 满戒：迁植田换位被拒绝 ---
	await _fresh(tree, m)
	w = m.world
	hud = m.hud
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 1)
	hud._wild_action_button.pressed.emit()
	await _frames(tree, 2)
	site = _find_site(w, START, 2, _footprint(Defs.QINGYA_FIELD_ORIGIN))
	m._on_left_click_tile(site)
	await _frames(tree, 2)
	nf = w.building_at(site)
	_check(nf != null and bool(nf.transplanted) and m.selected == nf and w.storage_ring.count(q_item) == 2, "relocated full-ring fixture: transplanted field sown and selected")
	nf.progress_ticks = 30
	w.storage_ring.items = {"zhuji_dan": 2500}
	m._refresh_hud()
	await _frames(tree, 3)
	_check(w.storage_ring.free_slots() == 0, "relocated full-ring fixture: ring has zero free slots")
	_check(hud._wild_action_button.is_visible_in_tree() and hud._wild_action_button.text == Loc.tf("hud.wild.relocate_button", [Defs.TRANSPLANT_PLANT_COST]), "relocated full ring: relocate button shown on selected transplanted field")
	items_before = w.storage_ring.items.duplicate(true)
	buildings_before = w.buildings.size()
	occupied_before = w.occupied.size()
	hud._toast.text = ""
	hud._toast.visible = false
	hud._wild_action_button.pressed.emit()
	m._refresh_hud()
	await _frames(tree, 3)
	_check(hud._toast.visible and hud._toast.text == Loc.t("toast.wild_uproot_ring_full"), "relocated full ring: refused relocate shows ring-full toast")
	_check(w.buildings.has(nf) and w.building_at(site) == nf and w.buildings.size() == buildings_before, "relocated full ring: refused relocate keeps transplanted field in buildings")
	_check(w.occupied.size() == occupied_before, "relocated full ring: refused relocate keeps occupied count")
	for c in _footprint(site):
		_check(w.occupied.get(c) == nf, "relocated full ring: refused relocate keeps occupied cell %s" % str(c))
	_check(nf.progress_ticks == 30 and w.storage_ring.items == items_before and w.storage_ring.count(q_item) == 0, "relocated full ring: refusal preserves progress and ring stock")
	_check(m.transplant_kind == "" and m.view.transplant_kind == "" and m.selected == nf, "relocated full ring: refusal enters no mode and keeps selection")
	_check(w.pending_transplant_kinds().is_empty() and not hud._transplant_toolbar.is_visible_in_tree(), "relocated full ring: refusal creates no pending quota/toolbar")
	_check(hud._wild_box.is_visible_in_tree() and hud._wild_action_button.text == Loc.tf("hud.wild.relocate_button", [Defs.TRANSPLANT_PLANT_COST]), "relocated full ring: panel still offers relocate button")
	_check(w.has_building_kind(CK) and w.storage_ring.count(c_item) == 0, "relocated full ring: unrelated chiyang field and stock untouched")


# ---------------------------------------------------------------------------
# (3c) 选中其他建筑、雾、灵渠占格、建筑足迹占格、地形足迹：不扣不出错并给 toast
# ---------------------------------------------------------------------------
func _test_site_and_other_building_feedback(tree: SceneTree, m) -> void:
	await _fresh(tree, m)
	var w = m.world
	var hud = m.hud
	var q_item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[QK])
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 1)
	hud._wild_action_button.pressed.emit()
	await _frames(tree, 2)
	_check(m.transplant_kind == QK and w.storage_ring.count(q_item) == 6 and w.pending_transplant_kinds() == [QK], "site-feedback fixture: armed mode, 6 herbs, one pending quota")
	var site: Vector2i = _find_site(w, START, 2, _footprint(Defs.QINGYA_FIELD_ORIGIN))
	var buildings_before: int = w.buildings.size()
	var occupied_before: int = w.occupied.size()
	# --- 墨雾格 ---
	var fog_spot: Vector2i = _find_fog_spot(w)
	_check(fog_spot.x >= 0 and w.is_realm_fogged(fog_spot) and not w.is_terrain_blocked(fog_spot), "fixture finds a visible-to-input fogged cell")
	hud._toast.text = ""
	hud._toast.visible = false
	m._on_left_click_tile(fog_spot)
	m._refresh_hud()
	await _frames(tree, 2)
	_check(hud._toast.visible and hud._toast.is_visible_in_tree() and hud._toast.text == m._fog_hint() and hud._toast.text.contains("墨雾"), "fog click during transplant shows the fog hint toast")
	_check(m.transplant_kind == QK and m.view.transplant_kind == QK and w.storage_ring.count(q_item) == 6, "fog click keeps transplant mode and stock unchanged")
	_check(w.buildings.size() == buildings_before and w.occupied.size() == occupied_before and w.building_at(site) == null and w.pending_transplant_kinds() == [QK], "fog click creates no field, changes no map/occupied and keeps pending quota")
	_check(m.selected == null, "fog click clears selection")
	# --- 地形足迹（如开放区域存在） ---
	w._expand_realm_fog_to_rank(1)
	var terrain_spot: Vector2i = _find_terrain_origin(w, MID)
	if terrain_spot.x < 0:
		w._expand_realm_fog_to_rank(2)
		terrain_spot = _find_terrain_origin(w, WHOLE)
	_check(terrain_spot.x >= 0, "fixture finds a revealed passable origin whose 2x2 footprint hits terrain")
	if terrain_spot.x >= 0:
		m._refresh_hud()
		await _frames(tree, 2)
		hud._toast.text = ""
		hud._toast.visible = false
		m._on_left_click_tile(terrain_spot)
		m._refresh_hud()
		await _frames(tree, 2)
		_check(hud._toast.visible and hud._toast.text == Loc.t("toast.wild_sow_terrain"), "terrain footprint click during transplant shows terrain toast")
		_check(m.transplant_kind == QK and m.view.transplant_kind == QK and w.storage_ring.count(q_item) == 6, "terrain footprint click keeps mode and 6 herbs")
		_check(w.buildings.size() == buildings_before and w.occupied.size() == occupied_before and w.building_at(terrain_spot) == null and w.pending_transplant_kinds() == [QK], "terrain footprint click plants nothing and keeps pending quota")
	# --- 灵渠占格 ---
	var belt_cell: Vector2i = _find_belt_spot(w)
	_check(belt_cell.x >= 0 and w.place_belt(belt_cell, Vector2i.RIGHT), "fixture places a real belt on a visible free cell")
	_check(w.belts.has(belt_cell) and w.storage_ring.count(q_item) == 6 and w.occupied.size() == occupied_before, "belt fixture occupies a belt cell without touching ring herbs or occupied buildings")
	hud._toast.text = ""
	hud._toast.visible = false
	m._on_left_click_tile(belt_cell)
	m._refresh_hud()
	await _frames(tree, 2)
	_check(hud._toast.visible and hud._toast.is_visible_in_tree() and hud._toast.text == Loc.t("toast.wild_sow_occupied"), "belt cell click during transplant shows occupied toast")
	_check(m.transplant_kind == QK and m.view.transplant_kind == QK and w.storage_ring.count(q_item) == 6, "belt cell click keeps mode and 6 herbs")
	_check(w.belts.has(belt_cell) and w.building_at(belt_cell) == null and w.buildings.size() == buildings_before and w.occupied.size() == occupied_before and w.building_at(site) == null and w.pending_transplant_kinds() == [QK], "belt cell click plants nothing, keeps belt and pending quota")
	w.remove_belt(belt_cell)
	_check(not w.belts.has(belt_cell), "belt fixture cleaned up before footprint test")
	# --- 2x2 足迹压到既有建筑/占格 ---
	var overlap: Vector2i = _find_overlap_origin(w, START, 2)
	_check(overlap.x >= 0 and w.building_at(overlap) == null and w.sow_transplant_block_reason(QK, overlap) == "occupied", "fixture finds an empty origin whose 2x2 footprint overlaps an existing building")
	hud._toast.text = ""
	hud._toast.visible = false
	m._on_left_click_tile(overlap)
	m._refresh_hud()
	await _frames(tree, 2)
	_check(hud._toast.visible and hud._toast.text == Loc.t("toast.wild_sow_occupied"), "occupied-footprint click shows occupied toast")
	_check(m.transplant_kind == QK and m.view.transplant_kind == QK and w.storage_ring.count(q_item) == 6, "occupied-footprint click keeps mode and 6 herbs")
	_check(w.building_at(overlap) == null and w.buildings.size() == buildings_before and w.occupied.size() == occupied_before and w.building_at(site) == null and w.pending_transplant_kinds() == [QK], "occupied-footprint click plants nothing and keeps pending quota")
	# --- 迁植模式点其他建筑：不改变选中/不扣/保持模式/toast ---
	var lingyan = w.building_at(Defs.LINGYAN_A_ORIGIN)
	var items_before: Dictionary = w.storage_ring.items.duplicate(true)
	hud._toast.text = ""
	hud._toast.visible = false
	m._on_left_click_tile(Defs.LINGYAN_A_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 3)
	_check(lingyan != null and m.selected == null, "clicking another building during transplant does not change selection (stays unselected)")
	_check(hud._toast.visible and hud._toast.is_visible_in_tree() and hud._toast.text == Loc.t("toast.wild_sow_occupied"), "clicking another building during transplant gives the occupied toast instead of failing silently")
	_check(m.transplant_kind == QK and m.view.transplant_kind == QK, "clicking another building keeps transplant mode armed")
	_check(w.storage_ring.items == items_before and w.storage_ring.count(q_item) == 6, "clicking another building deducts nothing from ring")
	_check(w.buildings.size() == buildings_before and w.occupied.size() == occupied_before and w.building_at(site) == null and w.building_at(Defs.LINGYAN_A_ORIGIN) == lingyan, "clicking another building builds/removes nothing and leaves that building in place")
	_check(not hud._wild_box.is_visible_in_tree() and not _visible_buttons(hud._sel_panel).has(hud._wild_action_button), "clicking another building shows no wild panel or transplant action button")
	_check(_visible_buttons(hud._sel_panel).is_empty(), "clicking another building does not switch the selection panel to the other building")
	_check(w.pending_transplant_kinds() == [QK] and hud._transplant_toolbar.is_visible_in_tree(), "pending quota and pending toolbar survive other-building click")
	_check(hud._hint_label.text == Loc.tf("hint.transplant_site", [Defs.building_name(QK), Defs.TRANSPLANT_PLANT_COST]), "hint still explains choosing a transplant site after the rejected other-building click")
	# 拒绝之后仍能在下一个合法格完成种下
	hud._toast.text = ""
	hud._toast.visible = false
	m._on_left_click_tile(site)
	await _frames(tree, 3)
	var nf = w.building_at(site)
	_check(nf != null and bool(nf.transplanted) and w.storage_ring.count(q_item) == 2 and m.transplant_kind == "" and m.selected == nf, "after all rejected clicks the still-armed mode completes on the next legal site (6 -> 2)")
	_check(hud._toast.visible and hud._toast.text == _sowed_text(QK) and not hud._transplant_toolbar.is_visible_in_tree(), "completion after rejections shows sow toast and hides pending toolbar")


# ---------------------------------------------------------------------------
# 初始只读说明不被无关操作影响；非初始固定药圃（玄阴参圃/紫霞芝圃）不出现迁植按钮
# ---------------------------------------------------------------------------
func _test_initial_readonly_and_non_initial(tree: SceneTree, m) -> void:
	await _fresh(tree, m)
	var w = m.world
	var hud = m.hud
	var f_q = w.building_at(Defs.QINGYA_FIELD_ORIGIN)
	var f_c = w.building_at(Defs.CHIYANG_FIELD_ORIGIN)
	var items_snapshot: Dictionary = w.storage_ring.items.duplicate(true)
	var q_item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[QK])
	var c_item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[CK])
	var note_q: String = Loc.tf("hud.desc.wild_initial", [Defs.FIELD_UPROOT_RETURN, Defs.item_name(q_item), Defs.TRANSPLANT_PLANT_COST])
	var note_c: String = Loc.tf("hud.desc.wild_initial", [Defs.FIELD_UPROOT_RETURN, Defs.item_name(c_item), Defs.TRANSPLANT_PLANT_COST])
	var uproot_text: String = Loc.tf("hud.wild.uproot_button", [Defs.FIELD_UPROOT_RETURN])
	_check(f_q != null and f_c != null and w.is_original_wild_field(f_q) and w.is_original_wild_field(f_c), "both initial wild fields exist as originals in fresh game")
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 3)
	_check(m.selected == f_q and hud._wild_note.text == note_q and hud._wild_action_button.text == uproot_text, "initial qingya readonly note and button text are exact")
	_check(hud._wild_action_button.pressed.get_connections().size() >= 1 and hud._wild_note.text.contains("初始野生田") and hud._wild_note.text.contains("6 株青芽草"), "initial note names 6 qingya herbs and readonly initial-field semantics")
	# 无关操作：右键、切工具、选其他建筑
	m._handle_right_click()
	m._refresh_hud()
	await _frames(tree, 1)
	_check(not hud._wild_box.is_visible_in_tree() and m.selected == null, "deselect hides wild box and clears selection")
	hud._tool_buttons["belt"].pressed.emit()
	m._refresh_hud()
	await _frames(tree, 1)
	_check(m.tool_id == "belt", "unrelated tool switch selects belt for the readonly test")
	m._handle_right_click()
	m._refresh_hud()
	await _frames(tree, 1)
	m._on_left_click_tile(Defs.LINGYAN_A_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 2)
	_check(m.selected != null and str(m.selected.kind) == "lingyan_a", "unrelated building can be selected normally")
	_check(not hud._wild_box.is_visible_in_tree() and not _visible_buttons(hud._sel_panel).has(hud._wild_action_button), "unrelated building panel has no wild readonly box or transplant button")
	# 赤阳田自己的初始说明
	m._on_left_click_tile(Defs.CHIYANG_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 3)
	_check(m.selected == f_c and hud._wild_box.is_visible_in_tree(), "initial chiyang field is selectable with wild panel")
	_check(hud._wild_action_button.text == uproot_text, "initial chiyang field shows 起出并备种（回收 6 株）")
	_check(hud._wild_note.text == note_c and note_c != note_q and note_c.contains("赤阳花"), "initial chiyang readonly note names 赤阳花 and 6 herbs")
	# 回到青芽田：说明未被无关操作改变
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 3)
	_check(m.selected == f_q and hud._wild_note.text == note_q and hud._wild_action_button.text == uproot_text, "qingya initial readonly note/button are unchanged after unrelated selections and tool switch")
	_check(hud._wild_note.text.contains("不折现") and hud._wild_note.text.contains("耗 4 株同草另址重种"), "qingya note still states no partial-growth cash-in and 4-herb relocation cost")
	_check(w.buildings.has(f_q) and w.buildings.has(f_c) and f_q.progress_ticks == 0 and not bool(f_q.transplanted) and not bool(f_c.transplanted), "readonly browsing leaves initial fields untouched and growing from zero")
	_check(w.storage_ring.items == items_snapshot and w.pending_transplant_kinds().is_empty() and not hud._transplant_toolbar.is_visible_in_tree(), "readonly browsing changes no stock, creates no pending quota/toolbar")
	# 非初始固定药圃：玄阴参圃、紫霞芝圃
	await _fresh(tree, m)
	w = m.world
	hud = m.hud
	f_q = w.building_at(Defs.QINGYA_FIELD_ORIGIN)
	w._expand_realm_fog_to_rank(1)
	m._refresh_hud()
	await _frames(tree, 3)
	var ring_before_noninitial: Dictionary = w.storage_ring.items.duplicate(true)
	for spec in [[Defs.XUANYIN_FIELD_ORIGIN, "xuanyin_field"], [Defs.ZIXIA_FIELD_ORIGIN, "zixia_field"]]:
		var origin: Vector2i = spec[0]
		var kind: String = str(spec[1])
		var fb = w.building_at(origin)
		_check(fb != null and str(fb.kind) == kind, "%s fixed field exists after middle-ring reveal" % kind)
		_check(fb != null and not w.is_building_locked(fb), "%s fixed field is revealed and unlocked for selection after middle-ring reveal" % kind)
		m._on_left_click_tile(origin)
		m._refresh_hud()
		await _frames(tree, 3)
		_check(m.selected == fb, "%s fixed field can be selected normally" % kind)
		_check(w.wild_field_action_at(origin) == "", "%s is not treated as a transplantable wild field" % kind)
		_check(not hud._wild_box.is_visible_in_tree() and not hud._wild_action_button.is_visible_in_tree(), "%s selection shows no readonly wild box or uproot/relocate button" % kind)
		var btns: Array = _visible_buttons(hud._sel_panel)
		_check(not btns.has(hud._wild_action_button), "%s selection has no wild action button under selection panel" % kind)
		_check(not _any_button_text_has(btns, ["起出", "重种", "换位"]), "%s selection exposes no transplant wording on any button" % kind)
		_check(not hud._transplant_toolbar.is_visible_in_tree() and w.pending_transplant_kinds().is_empty(), "%s selection creates no pending toolbar/quota" % kind)
		_check(not hud._wild_note.is_visible_in_tree() or hud._wild_note.text == "", "%s selection shows no stale wild readonly note" % kind)
		_check(w.buildings.has(fb) and w.storage_ring.items == ring_before_noninitial and w.pending_transplant_kinds().is_empty(), "%s selection changes no building, stock or pending state" % kind)
	# 非初始药圃之后选初始田：说明仍正确
	m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
	m._refresh_hud()
	await _frames(tree, 3)
	_check(m.selected == f_q and hud._wild_box.is_visible_in_tree() and hud._wild_note.text == note_q and hud._wild_action_button.text == uproot_text, "initial qingya readonly note/button remain correct after browsing non-initial fields")


# ---------------------------------------------------------------------------
# 布局：75/90/100/110/125% 下无溢出、不与底栏/待重种栏重叠、文字可见
# ---------------------------------------------------------------------------
func _test_layout_scales(tree: SceneTree, m) -> void:
	for pct in [75, 90, 100, 110, 125]:
		var prefix: String = "[%d%%]" % pct
		await _fresh(tree, m, float(pct))
		var w = m.world
		var hud = m.hud
		var factor: float = hud.ui_scale_factor()
		_check(abs(factor - float(pct) / 100.0 * 0.8) < 0.001, "%s HUD ui scale factor follows percent x 0.8 (got %.3f)" % [prefix, factor])
		var vp_rect: Rect2 = hud.get_viewport().get_visible_rect()
		var root: Rect2 = hud._root.get_global_rect()
		_check(abs(root.position.x) <= EPS and abs(root.position.y) <= EPS and abs(root.size.x - vp_rect.size.x) <= EPS and abs(root.size.y - vp_rect.size.y) <= EPS, "%s HUD root fills viewport %s (root=%s)" % [prefix, str(vp_rect), str(root)])
		var bar: Rect2 = hud._toolbar.get_global_rect()
		_check(hud._toolbar.is_visible_in_tree(), "%s bottom build toolbar is visible at fresh game" % prefix)
		_check_rect_inside(root, bar, EPS, "%s bottom toolbar inside viewport" % prefix)
		# --- 初始田只读面板 ---
		m._on_left_click_tile(Defs.QINGYA_FIELD_ORIGIN)
		m._refresh_hud()
		await _frames(tree, 4)
		_check(hud._wild_box.is_visible_in_tree() and hud._wild_action_button.is_visible_in_tree() and hud._wild_note.is_visible_in_tree(), "%s initial wild readonly panel is visible" % prefix)
		var sel: Rect2 = hud._sel_scroll.get_global_rect()
		var guide: Rect2 = hud._guide_panel.get_global_rect()
		_check_rect_inside(root, sel, EPS, "%s initial selection panel inside viewport" % prefix)
		_check_rect_inside(root, hud._wild_box.get_global_rect(), EPS, "%s initial wild box inside viewport" % prefix)
		_check_rect_inside(sel, hud._wild_action_button.get_global_rect(), EPS, "%s initial uproot button inside selection scroll viewport" % prefix)
		_check_rect_inside(sel, hud._wild_note.get_global_rect(), EPS, "%s initial readonly note inside selection scroll viewport" % prefix)
		_check_button_readable(hud._wild_action_button, factor, "%s initial uproot button" % prefix)
		_check_label_readable(hud._wild_note, factor, "%s initial readonly note" % prefix)
		_check(hud._wild_action_button.text == Loc.tf("hud.wild.uproot_button", [Defs.FIELD_UPROOT_RETURN]), "%s initial uproot button keeps full text" % prefix)
		_check(sel.end.y <= bar.position.y - 0.5, "%s initial selection panel bottom %.1f stays above bottom toolbar top %.1f" % [prefix, sel.end.y, bar.position.y])
		_check(not sel.intersects(bar), "%s initial selection panel does not overlap bottom toolbar" % prefix)
		_check(not sel.intersects(guide), "%s initial selection panel does not overlap handbook" % prefix)
		# --- 起出青芽田 → 右键取消 → 选赤阳田起出 → 两枚待重种按钮 ---
		hud._wild_action_button.pressed.emit()
		await _frames(tree, 3)
		_check(m.transplant_kind == QK and w.pending_transplant_kinds() == [QK], "%s uproot qingya arms mode and pending quota" % prefix)
		m._handle_right_click()
		m._refresh_hud()
		await _frames(tree, 2)
		_check(m.transplant_kind == "" and hud._transplant_toolbar.is_visible_in_tree() and hud._transplant_buttons[QK].is_visible_in_tree(), "%s cancel keeps one-button pending toolbar visible" % prefix)
		m._on_left_click_tile(Defs.CHIYANG_FIELD_ORIGIN)
		m._refresh_hud()
		await _frames(tree, 4)
		_check(m.selected != null and str(m.selected.kind) == CK and hud._wild_action_button.is_visible_in_tree() and hud._wild_action_button.text == Loc.tf("hud.wild.uproot_button", [Defs.FIELD_UPROOT_RETURN]), "%s chiyang initial field selectable with its own uproot button" % prefix)
		_check(hud._wild_note.is_visible_in_tree() and hud._wild_note.text == Loc.tf("hud.desc.wild_initial", [Defs.FIELD_UPROOT_RETURN, Defs.item_name(str(Defs.TRANSPLANT_FIELD_ITEMS[CK])), Defs.TRANSPLANT_PLANT_COST]), "%s chiyang readonly note matches its herb" % prefix)
		_check_button_readable(hud._wild_action_button, factor, "%s chiyang uproot button" % prefix)
		_check_label_readable(hud._wild_note, factor, "%s chiyang readonly note" % prefix)
		hud._wild_action_button.pressed.emit()
		await _frames(tree, 3)
		_check(m.transplant_kind == CK and w.pending_transplant_kinds().size() == 2 and w.storage_ring.count("qingya_cao") == 6 and w.storage_ring.count("chiyang_hua") == 6, "%s both initial fields uprooted: two pending kinds and 6+6 herbs" % prefix)
		m._handle_right_click()
		m._refresh_hud()
		await _frames(tree, 4)
		_check(hud._transplant_toolbar.is_visible_in_tree() and hud._transplant_buttons[QK].is_visible_in_tree() and hud._transplant_buttons[CK].is_visible_in_tree(), "%s pending toolbar shows both pending buttons" % prefix)
		bar = hud._toolbar.get_global_rect()
		guide = hud._guide_panel.get_global_rect()
		var trans: Rect2 = hud._transplant_toolbar.get_global_rect()
		_check_rect_inside(root, trans, EPS, "%s two-button pending toolbar inside viewport" % prefix)
		_check(trans.end.y <= bar.position.y - 0.5, "%s pending toolbar bottom %.1f leaves a gap above bottom toolbar top %.1f" % [prefix, trans.end.y, bar.position.y])
		_check(not trans.intersects(bar), "%s pending toolbar does not overlap bottom toolbar" % prefix)
		_check(not trans.intersects(guide), "%s pending toolbar does not overlap handbook" % prefix)
		var prev_right: float = -1.0e9
		for kind in [QK, CK]:
			var pb: Button = hud._transplant_buttons[kind]
			var item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[kind])
			var stock: int = w.storage_ring.count(item)
			_check(pb.is_visible_in_tree(), "%s pending button %s is visible" % [prefix, kind])
			_check(pb.text == _pending_text(kind, stock), "%s pending button %s shows live full text (got: %s)" % [prefix, kind, pb.text])
			_check(pb.tooltip_text == Loc.tf("hud.wild.pending_tip", [Defs.item_name(item), Defs.TRANSPLANT_PLANT_COST]), "%s pending button %s has full tooltip" % [prefix, kind])
			_check_button_readable(pb, factor, "%s pending button %s" % [prefix, kind])
			var r: Rect2 = pb.get_global_rect()
			_check_rect_inside(trans.grow(EPS), r, EPS, "%s pending button %s inside pending toolbar" % [prefix, kind])
			_check_rect_inside(root, r, EPS, "%s pending button %s inside viewport" % [prefix, kind])
			_check(r.position.x >= prev_right - EPS, "%s pending button %s does not overlap previous button horizontally" % [prefix, kind])
			_check(r.end.y <= bar.position.y - 0.5, "%s pending button %s stays above bottom toolbar" % [prefix, kind])
			prev_right = r.end.x
		# --- 待重种栏恢复青芽田 → 种到合法空地：选中迁植田与剩余待重种栏同屏 ---
		hud._transplant_buttons[QK].pressed.emit()
		await _frames(tree, 3)
		_check(m.transplant_kind == QK and m.view.transplant_kind == QK and m.selected == null, "%s pending qingya button resumes armed mode" % prefix)
		var site: Vector2i = _find_site(w, START, 2, _footprint(Defs.QINGYA_FIELD_ORIGIN) + _footprint(Defs.CHIYANG_FIELD_ORIGIN))
		_check(site.x >= 0, "%s fixture finds legal relocation site" % prefix)
		hud._toast.text = ""
		hud._toast.visible = false
		m._on_left_click_tile(site)
		await _frames(tree, 5)
		var nf = w.building_at(site)
		_check(nf != null and bool(nf.transplanted) and m.selected == nf and m.transplant_kind == "" and w.storage_ring.count("qingya_cao") == 2, "%s legal site click sows transplanted field and deducts 4 (6 -> 2)" % prefix)
		_check(hud._toast.visible and hud._toast.text == _sowed_text(QK), "%s sow toast still visible with full text" % prefix)
		_check(hud._transplant_toolbar.is_visible_in_tree() and not hud._transplant_buttons[QK].is_visible_in_tree() and hud._transplant_buttons[CK].is_visible_in_tree(), "%s pending toolbar keeps only chiyang after qingya replanted" % prefix)
		_check(hud._wild_box.is_visible_in_tree() and hud._wild_action_button.is_visible_in_tree() and hud._wild_note.is_visible_in_tree(), "%s relocated qingya field readonly panel visible beside remaining pending bar" % prefix)
		_check(hud._wild_action_button.text == Loc.tf("hud.wild.relocate_button", [Defs.TRANSPLANT_PLANT_COST]), "%s relocated field button shows 起出换位（回收 4 株） at this scale" % prefix)
		_check(hud._wild_note.text == Loc.tf("hud.desc.wild_transplanted", [Defs.item_name("qingya_cao"), Defs.TRANSPLANT_PLANT_COST, Defs.TRANSPLANT_PLANT_COST]), "%s relocated field note wraps full text at this scale" % prefix)
		var sel2: Rect2 = hud._sel_scroll.get_global_rect()
		var trans2: Rect2 = hud._transplant_toolbar.get_global_rect()
		var bar2: Rect2 = hud._toolbar.get_global_rect()
		var guide2: Rect2 = hud._guide_panel.get_global_rect()
		var toast2: Rect2 = hud._toast.get_global_rect()
		_check_rect_inside(root, toast2, EPS, "%s sow receipt stays inside viewport beside both panels" % prefix)
		_check(not toast2.intersects(sel2), "%s sow receipt does not cover the newly selected field status or action" % prefix)
		_check(not hud._guide_book.is_visible_in_tree() or not toast2.intersects(hud._guide_book.get_global_rect()), "%s sow receipt does not cover the open handbook" % prefix)
		_check(hud._detail_label.text == "\n".join([Loc.tf("hud.desc.wild_buffer", [Defs.item_name("qingya_cao"), int(nf.output_buf.get("qingya_cao", 0)), Defs.OUTPUT_BUFFER_CAP]), Loc.tf("hud.desc.wild_total", [Defs.item_name("qingya_cao"), int(nf.total_produced.get("qingya_cao", 0))]), Loc.t("hud.desc.wild_rule")]), "%s field inspector shows status, buffer, total and wild rule once; action explanation stays below the button" % prefix)
		_check_rect_inside(root, sel2, EPS, "%s relocated selection panel inside viewport" % prefix)
		_check_rect_inside(root, hud._wild_box.get_global_rect(), EPS, "%s relocated wild box inside viewport" % prefix)
		_check_rect_inside(sel2, hud._wild_action_button.get_global_rect(), EPS, "%s relocated button inside selection scroll viewport" % prefix)
		_check_rect_inside(sel2, hud._wild_note.get_global_rect(), EPS, "%s relocated note inside selection scroll viewport" % prefix)
		_check_button_readable(hud._wild_action_button, factor, "%s relocated button" % prefix)
		_check_label_readable(hud._wild_note, factor, "%s relocated note" % prefix)
		_check_rect_inside(root, trans2, EPS, "%s remaining pending toolbar inside viewport" % prefix)
		_check(sel2.end.y <= trans2.position.y - 0.5, "%s relocated selection panel bottom %.1f stays above pending toolbar top %.1f" % [prefix, sel2.end.y, trans2.position.y])
		_check(not sel2.intersects(trans2), "%s relocated selection panel does not overlap remaining pending toolbar" % prefix)
		_check(not sel2.intersects(guide2), "%s relocated selection panel does not overlap handbook" % prefix)
		_check(not trans2.intersects(guide2), "%s remaining pending toolbar does not overlap handbook" % prefix)
		_check(sel2.end.y <= bar2.position.y - 0.5 and trans2.end.y <= bar2.position.y - 0.5, "%s relocated panel and pending bar both stay above bottom toolbar" % prefix)
		_check_rect_inside(root, bar2, EPS, "%s bottom toolbar inside viewport after relocation" % prefix)
		_check(not sel2.intersects(bar2) and not trans2.intersects(bar2), "%s relocated panel and pending bar do not overlap bottom toolbar" % prefix)
		_check(hud._toast.visible and hud._toast.text == _sowed_text(QK), "%s sow toast persists through layout checks" % prefix)
		m._handle_right_click()
		m._refresh_hud()
		await _frames(tree, 1)
	m.hud.set_ui_scale(0.8)
