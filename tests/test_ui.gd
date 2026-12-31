extends RefCounted
## M2-A 主流程集成：真实 Main + SimWorld + HUD，只注入 _tmp 下的存档与设置路径。

const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")

const TEST_DIR := "res://_tmp/m2_test_ui"
const SETTINGS_PATH := "res://_tmp/m2_test_ui_settings.json"

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _key(code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	return ev


func _remove_file(abs_path: String) -> void:
	if FileAccess.file_exists(abs_path):
		DirAccess.remove_absolute(abs_path)


func _cleanup_fixture() -> void:
	for slot in SaveSystem.ALL_SLOTS:
		_remove_file(ProjectSettings.globalize_path(SaveSystem.slot_path(TEST_DIR, slot)))
	_remove_file(ProjectSettings.globalize_path(SETTINGS_PATH))


func run_all(tree: SceneTree) -> int:
	_cleanup_fixture()
	Loc.reset_missing()
	var m = MainScript.new()
	m.save_dir_override = TEST_DIR
	m.settings_path_override = SETTINGS_PATH
	tree.root.add_child(m)
	await _run_main(tree, m)
	m.queue_free()
	await tree.process_frame
	_cleanup_fixture()
	return failed


func _run_main(tree: SceneTree, m) -> void:
	_check(m.flow == MainScript.Flow.MENU, "boot lands on main menu")
	_check(m.world == null and m.hud != null and m.view != null, "menu has no hidden live world")
	_check(m.art != null and m.art.is_ready() and m.hud._codex_panel.visible == false, "M2-A art pack and HUD are ready")
	_check(m.start_new_game(false), "new game starts")
	var w = m.world
	_check(w != null and w.elapsed_ticks == 0, "new world is fresh at tick zero")
	_check(m.flow == MainScript.Flow.PLAYING and m.hud.visible and m.view.visible, "gameplay layers shown")
	_check(m.camera.position == Defs.CAMERA_HOME * Defs.TILE and m.camera.zoom == Vector2.ONE, "camera opens on the first objective beside the handbook")
	var opening_vp: Vector2 = m.get_viewport().get_visible_rect().size
	var first_target_x: float = opening_vp.x * 0.5 + ((Defs.LINGYAN_A_ORIGIN.x + 1.0) * Defs.TILE - m.camera.position.x) * m.camera.zoom.x
	_check(first_target_x > m.hud._guide_book.get_global_rect().end.x + 8.0, "first objective landmark stays visible beside the open handbook (landmark centre x %.1f, book right %.1f)" % [first_target_x, m.hud._guide_book.get_global_rect().end.x])
	_check(m.camera.limit_right == 1024 and m.camera.limit_bottom == 768, "camera bounds cover 64x48 tiles")
	_check(w.casket_count() == 6 and w.zhuji_stock == 1, "new game starts with six caskets and one founding pill")
	var kinds: Array = []
	for b in w.buildings:
		kinds.append(b.kind)
	_check(kinds == ["lingyan_a", "lingyan_b", "quanyan", "qingya_field", "chiyang_field", "xuanyin_field", "zixia_field"], "seven fixed landmarks and wild fields seeded at new origins: " + str(kinds))
	_check(m.hud._casket_label.text == "凡阶营造匣 ×6" and m.hud._hint_label.text == Loc.t("hint.lingqi"), "HUD announces caskets and first useful hint")
	for tid in ["belt", "julingzhen", "danlu", "xiulian"]:
		_check(m.hud._tool_buttons[tid].visible, "starter tool visible: " + tid)
	_check(not m.hud._tool_buttons["julingshi"].visible, "julingshi tool hidden before first breakthrough")
	_check(m.hud._tool_buttons.size() == 9 and m.hud._tool_buttons.has("wendaotai") and not m.hud._tool_buttons["wendaotai"].visible and not m.hud._tool_buttons[Defs.TIANGONG_KIND].visible and not m.hud._tool_buttons[Defs.QINGYA_PLOT_KIND].visible and not m.hud._tool_buttons[Defs.CHIYANG_PLOT_KIND].visible and not m.hud._tool_buttons.has("lingtian"), "toolbar reserves nine tools; wendao and wuxing facilities stay hidden until unlocked")
	m._on_left_click_tile(Defs.LINGYAN_B_ORIGIN)
	_check(m.selected == null and m.hud._toast.text == Loc.t("toast.realm_fog.locked_foundation"), "fogged second eye cannot be selected before first breakthrough and explains why: selected [%s], toast [%s]" % [str(m.selected), m.hud._toast.text])
	m.selected = w.building_at(Defs.LINGYAN_B_ORIGIN)
	m._refresh_hud()
	_check(m.hud._status_label.text == Loc.t("hud.desc.lingyan_b_sleeping"), "dormant second eye explains its unlock condition: got [%s]" % m.hud._status_label.text)
	m.selected = null
	m._refresh_hud()
	await _check_production_guidance(tree, m, w)

	# Keyboard tools, placement and single-building selection.
	m._handle_key(_key(KEY_2))
	_check(m.tool_id == "julingzhen", "key 2 selects julingzhen")
	m._on_left_click_tile(Vector2i(30, 22))
	_check(w.has_building_kind("julingzhen") and w.casket_count() == 5, "UI click spends one casket on a real julingzhen")
	m._refresh_hud()
	_check(m.hud._casket_label.text == "凡阶营造匣 ×5", "casket counter follows spending")
	m._handle_key(_key(KEY_0))
	_check(m.tool_id == "", "key 0 clears placement tool")
	m._on_left_click_tile(Vector2i(31, 23))
	m._refresh_hud()
	var machine = w.building_at(Vector2i(30, 22))
	_check(m.selected == machine and m.hud._sel_panel.visible, "clicking any footprint tile selects the building")
	_check(m.hud._sel_title.text == Defs.building_name("julingzhen"), "selection title uses building name")
	_check(m.hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and m.hud._detail_label.text.contains(Defs.recipe_name("lingye")), "idle machine explains its state and product in separate lines: got [%s]" % m.hud._status_label.text)
	_check(m.hud._detail_label.text.contains(Defs.item_name("qi")) and m.hud._detail_label.text.contains("2"), "machine detail lists two qi per lingye")
	_check(m._demolish_single_tile(Vector2i(30, 22)), "demolish removes the whole two-by-two building")
	_check(w.casket_count() == 6 and not w.has_building_kind("julingzhen"), "demolishing returns exactly one casket for a two-by-two building")
	m._refresh_hud()

	# Build the danlu and cultivation room through the actual player flow.
	m._handle_key(_key(KEY_3))
	_check(m.tool_id == "danlu", "key 3 selects danlu (new mapping)")
	m._on_left_click_tile(Vector2i(30, 22))
	_check(w.has_building_kind("danlu") and w.casket_count() == 5, "danlu placed through UI")
	m._handle_key(_key(KEY_4))
	_check(m.tool_id == "xiulian", "key 4 selects xiulian")
	m._on_left_click_tile(Vector2i(28, 24))
	var room = w.building_at(Vector2i(28, 24))
	_check(room != null and room.kind == "xiulian" and m.selected == room and w.casket_count() == 4, "placing cultivation room keeps it selected and charges one casket")
	m._refresh_hud()
	_check(m.hud._sel_title.text == Defs.building_name("xiulian"), "room selection title")
	_check(m.hud._leave_button.visible == false and not m.hud._assign_buttons[0].disabled, "empty room offers assignments to Qi-refining disciples")
	m._on_hud_assign(0)
	m._refresh_hud()
	_check(room.occupant == 0 and w.disciples[0].assigned_room == room, "HUD assignment enters the room")
	_check(m.hud._disciple_labels[0].text.contains(Loc.t("hud.status.in_room")), "disciple roster shows in-room marker")
	_check(m.hud._leave_button.visible, "leave action offered while occupied")
	_check(m.hud._assign_buttons[0].disabled and m.hud._assign_buttons[1].disabled, "other assignments disabled while room occupied")
	_check(m._compute_hint().contains(Loc.t("hint.room_empty")) == false and not m._compute_hint().is_empty(), "contextual hint advances with real state")

	# Machine recipe selection is visible and gated by first breakthrough.
	m._set_tool("")
	m._on_left_click_tile(Vector2i(30, 22))
	m._refresh_hud()
	var danlu = w.building_at(Vector2i(30, 22))
	_check(m.selected == danlu and m.hud._sel_title.text == Defs.building_name("danlu"), "danlu selected for recipe controls")
	_check(danlu.recipe_id == "" and m.hud._status_label.text == Loc.t("hud.desc.recipe_unselected") and m.hud._advice_label.text == Loc.t("hud.advice.recipe_unselected") and m.hud._recipe_label.text == Loc.t("hud.desc.recipe_none"), "a newly built furnace opens without a recipe and explains that it needs a manual choice")
	_check(m.hud._recipe_buttons[0].visible and m.hud._recipe_buttons[0].disabled == false and not m.hud._recipe_buttons[1].visible and not m.hud._recipe_buttons[0].text.contains(Loc.t("hud.recipe.current_mark")), "only qi-gathering pill is offered before first breakthrough, with no recipe preselected")
	m._on_hud_recipe("juqi_dan")
	m._refresh_hud()
	_check(danlu.recipe_id == "juqi_dan" and m.hud._recipe_buttons[0].text.contains(Loc.t("hud.recipe.current_mark")) and m.hud._recipe_label.text == Loc.tf("hud.desc.recipe_now", [Defs.recipe_name("juqi_dan")]), "manual HUD choice sets the actual furnace recipe and marks it current")
	var qi_detail: String = m.hud._detail_label.text
	_check(qi_detail.contains(Loc.tf("hud.desc.input_part", [Defs.item_name("lingye"), 0, 1])) and qi_detail.contains(Loc.tf("hud.desc.output_part", [Defs.item_name("juqi_dan"), 0, 1, 0])), "selected recipe lists its real ingredients and pill output")
	m._on_hud_recipe("zhuji_dan")
	_check(danlu.recipe_id == "juqi_dan", "locked foundation recipe cannot be selected")
	m._on_hud_recipe("lingye")
	_check(danlu.recipe_id == "juqi_dan", "non-danlu recipe is rejected by UI handler")

	# First breakthrough via actual world mechanics, then player skips animation.
	var first = w.disciples[0]
	first.cultivation = 90
	first.buffer_level = 1
	first.progress_ticks = Defs.days_to_ticks(Defs.SERVE_PERIOD_DAYS) - 1
	first.phase = "serving"
	var ticks_before: int = w.elapsed_ticks
	w.step_tick()
	_check(w.elapsed_ticks == ticks_before + 1 and first.phase == "breaking" and first.breakthrough_stage == "charge", "full cultivation enters breakthrough charge stage")
	_check(w.zhuji_stock == 0 and int(w.stats["zhuji_dan_crafted"]) == 0, "first breakthrough consumes the founder pill, not a crafted pill")
	_check(w.casket_count() == 4 and w.pending_cards.is_empty(), "no reward is granted before the breakthrough settles")
	m._drain_events()
	m._refresh_hud()
	_check(m.hud._bt_banner.visible and m.hud._bt_banner.text.contains(Defs.disciple_name(0)), "breakthrough banner names the disciple")
	_check(m._compute_hint() == Loc.tf("hint.breakthrough_active", [Defs.disciple_name(0), Defs.realm_name(str(Defs.cultivation_rule(first.realm_tier)["next_realm"]))]), "hint prioritizes active breakthrough and names its target realm")
	_check(not m._demolish_single_tile(Vector2i(28, 24)) and w.has_building_kind("xiulian"), "room cannot be demolished during breakthrough")
	m._set_tool("")
	m.hud._on_banner_pressed()
	_check(first.phase == "idle" and first.realm == "zhuji" and first.realm_tier == 1, "banner signal skips animation and settles realm")
	_check(room.occupant == -1 and first.assigned_room == null, "settled disciple vacates the room")
	_check(w.casket_count() == 10 and w.zhuji_stock == 0, "first settlement adds six caskets only")
	_check(not m.hud._bt_banner.visible and m.hud._tool_buttons["julingshi"].visible, "banner hides and julingshi tool appears after first breakthrough")
	_check(m.hud._casket_label.text == "凡阶营造匣 ×10", "HUD reflects the six-casket first-breakthrough gift")
	_check(w.pending_cards.size() == 1 and str(w.pending_cards[0]["type"]) == "first_breakthrough", "first unlock card queued")
	await _check_cards_and_codex(m, w)
	await _check_second_breakthrough(m, w, room)
	await _check_post_unlock_controls_and_descriptions(m, w, danlu)
	await _check_first_jindan_ui(m, w)

	# Save/load through the real pause and manual slot flow, still in the isolated folder.
	m._cancel_mouse_mode()
	m._refresh_hud()
	var snapshot_caskets: int = w.casket_count()
	var snapshot_buildings: int = w.buildings.size()
	_check(m.save_manual_slot("manual_1"), "manual_1 saves through Main")
	_check(str(SaveSystem.read_slot(TEST_DIR, "manual_1")["meta"]["slot"]) == "manual_1", "manual save lands in injected slot")
	_check(not m.save_manual_slot("auto") and not m.save_manual_slot("manual_9"), "manual saver refuses auto and unknown slots")
	var auto_path: String = ProjectSettings.globalize_path(SaveSystem.slot_path(TEST_DIR, "auto"))
	m._open_pause_menu()
	_check(m.flow == MainScript.Flow.PAUSED and not m.hud.visible and not m.view.visible, "pause menu hides gameplay without forcing a save")
	_check(not FileAccess.file_exists(auto_path), "merely opening the pause menu does not write an autosave")
	m._open_settings_from_pause()
	_check(m._settings_open and m.settings_panel.visible and not FileAccess.file_exists(auto_path), "opening settings from pause does not autosave")
	m._on_settings_closed()
	_check(m.flow == MainScript.Flow.PAUSED and m.pause_menu.visible and not FileAccess.file_exists(auto_path), "returning from settings to pause still does not autosave")
	m._resume_from_pause()
	_check(m.flow == MainScript.Flow.PLAYING and m.hud.visible and m.view.visible, "resume restores gameplay")
	var threshold: float = m.settings_store.autosave_seconds()
	m._tick_autosave(threshold * 0.5)
	_check(not FileAccess.file_exists(auto_path) and m.autosave_count == 0, "timed autosave waits until the configured real-time interval elapses")
	m._tick_autosave(threshold * 0.5 + 0.01)
	var timed_auto: Dictionary = SaveSystem.read_slot(TEST_DIR, "auto")
	_check(bool(timed_auto.get("ok", false)) and m.autosave_count == 1 and int(timed_auto["meta"]["tick"]) == m.world.elapsed_ticks, "the periodic autosave writes a valid v2 snapshot at the current progress")
	_check(m._demolish_single_tile(Vector2i(28, 24)) and not w.has_building_kind("xiulian") and w.casket_count() == snapshot_caskets + 1, "post-snapshot change is visible at runtime")
	var old_world = w
	m._open_pause_menu()
	_check(m.load_game_slot("manual_1"), "pause-menu load accepts valid manual_1")
	w = m.world
	_check(w != old_world and m.flow == MainScript.Flow.PLAYING, "load replaces world and returns to gameplay")
	_check(w.has_building_kind("xiulian") and w.buildings.size() == snapshot_buildings and w.casket_count() == snapshot_caskets, "load restores pre-demolition valley and caskets")
	_check(w.vein_awake == false and int(w.stats["second_breakthroughs"]) == 1 and w.pending_cards.is_empty(), "load restores honor and already-acknowledged cards: awake [%s], second [%s], cards [%s]" % [str(w.vein_awake), str(w.stats.get("second_breakthroughs")), str(w.pending_cards)])
	_check(m.camera.position == Defs.CAMERA_HOME * Defs.TILE and m.hud.visible and m.view.visible, "loaded game gets fresh camera and visible HUD")
	m.hud._on_codex_pressed()
	_check(m.hud.is_codex_open() and m.hud._codex_seal.visible and m.hud._codex_seal.text == Loc.t("hud.codex.seal"), "双璧 seal survives save/load in codex header")
	m._handle_key(_key(KEY_ESCAPE))
	_check(not m.hud.is_codex_open() and m.flow == MainScript.Flow.PLAYING, "Esc closes codex without opening pause")
	_check(Loc.missing_keys().is_empty(), "no localized key was missing while playing: " + str(Loc.missing_keys()))
	await _check_books_zoom_and_saves(tree, m, w)


func _check_books_zoom_and_saves(tree: SceneTree, m, w) -> void:
	var hud = m.hud
	m._cancel_mouse_mode()
	m.selected = null
	hud.reset_transient_state()
	m._refresh_hud()
	await tree.process_frame
	await tree.process_frame

	# Two named books and the casket readout share an entrance shelf, each in an outlined HUD button box.
	_check(hud._book_bar.visible and hud._guide_toggle.visible and hud._codex_button.visible and hud._casket_panel.visible, "both book entrances and the casket resource stay visible")
	_check(hud._guide_toggle.text == "掌门手札" and hud._codex_button.text == "宗门志" and hud._casket_label.text.begins_with("凡阶营造匣"), "entrance labels use the new names without replacing the casket resource")
	_check(hud._guide_toggle.get_parent() == hud._codex_button.get_parent() and hud._casket_panel.get_parent() == hud._book_bar, "the two entrance buttons and casket chip share one top shelf")
	_check(hud._guide_expanded and not hud.is_codex_open() and hud._guide_content.is_visible_in_tree(), "reset opens the handbook by default and keeps the chronicle closed")
	_check(hud._guide_book.position.y > hud._book_bar.position.y and is_equal_approx(hud._guide_panel.position.x, 8.0), "expanded handbook hangs from the top-left shelf origin with its own page panel")
	var expected_page_x: float = roundf((hud._root.size.x - hud._codex_panel.size.x) * 0.5)
	_check(hud.is_codex_open() == false and hud._codex_panel.position.x > 8.0 and is_equal_approx(hud._codex_panel.position.x, expected_page_x) and hud._codex_panel.size.x == 560.0 and hud._codex_panel.size.y == 280.0 and hud._guide_book.size.x < hud._codex_panel.size.x, "chronicle keeps its enlarged centered page, separate from the narrow handbook: guide %.1f at x %.1f, codex %.1fx%.1f at x %.1f of %.1f" % [hud._guide_book.size.x, hud._guide_book.global_position.x, hud._codex_panel.size.x, hud._codex_panel.size.y, hud._codex_panel.position.x, hud._root.size.x])
	_check(is_equal_approx(hud._guide_book.size.x, 254.0) and is_equal_approx(hud._guide_scroll.position.x, 8.0) and is_equal_approx(hud._guide_scroll.size.x, 238.0), "expanded handbook preserves the earlier 254px outer / 238px text width inside its page margins")
	_check(hud._guide_panel.get_theme_stylebox("panel") is StyleBoxEmpty and hud._guide_book.get_theme_stylebox("panel").bg_color.a > 0.35, "only the outer shelf layout is transparent; the expanded handbook keeps its own readable page surface")
	for tab in [hud._guide_toggle, hud._codex_button, hud._overview_button]:
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var box := tab.get_theme_stylebox(state) as StyleBoxFlat
			_check(box != null and box.bg_color.a > 0.35 and box.border_width_left >= 1 and box.border_width_top >= 1 and box.border_color.a > 0.35, "%s entry keeps a filled, outlined button box in %s state, matching the speed controls" % [tab.name, state])
	var casket_box := hud._casket_panel.get_theme_stylebox("panel") as StyleBoxFlat
	_check(casket_box != null and casket_box.bg_color.a > 0.35 and casket_box.border_width_left >= 1 and casket_box.border_width_bottom >= 1 and casket_box.border_color.a >= 0.35 and hud._casket_panel.size.y >= 24.0, "the independent casket readout sits in a matching filled, outlined box instead of floating plain text")

	# Clicking a book opens only that book; clicking it again or Esc leaves only the entrances.
	hud._guide_toggle.pressed.emit()
	_check(not hud._guide_expanded and not hud._guide_content.is_visible_in_tree() and not hud._guide_scroll.visible, "second click on handbook fully collapses the whole body")
	var collapsed_height: float = hud._guide_panel.size.y
	_check(hud._book_bar.visible and hud._guide_toggle.visible and hud._codex_button.visible and hud._casket_panel.visible and collapsed_height <= 48.0, "collapsed handbook has no hint, progress, disciple or key placeholders; only shelf remains (height %.1f)" % collapsed_height)
	_check(not hud._guide_toggle.button_pressed and hud._sel_panel.visible == false, "collapsed tab is released and selection panel stays hidden")
	hud._guide_toggle.pressed.emit()
	_check(hud._guide_expanded and hud._guide_content.is_visible_in_tree() and not hud.is_codex_open(), "a further click reopens the handbook")
	hud._codex_button.pressed.emit()
	_check(hud.is_codex_open() and not hud._guide_expanded and not hud._guide_content.is_visible_in_tree() and hud._book_bar.visible and hud._casket_panel.visible, "opening chronicle automatically folds handbook but keeps both entries and casket chip")
	hud._guide_toggle.pressed.emit()
	_check(hud._guide_expanded and not hud.is_codex_open() and hud._guide_toggle.button_pressed and not hud._codex_button.button_pressed, "opening handbook closes chronicle; only one expanded body exists")
	hud._codex_button.pressed.emit()
	hud._codex_button.pressed.emit()
	_check(not hud.is_codex_open() and not hud._guide_expanded and hud._book_bar.visible and hud._casket_panel.visible, "clicking the open chronicle again leaves only the entry shelf")
	hud._guide_toggle.pressed.emit()
	m._handle_key(_key(KEY_ESCAPE))
	_check(not hud._guide_expanded and not hud.is_codex_open() and m.flow == MainScript.Flow.PLAYING, "Esc closes an open handbook without pausing")
	_check(hud._book_bar.visible and hud._guide_toggle.visible and hud._codex_button.visible and hud._casket_panel.visible, "Esc leaves both entrances and independent casket chip available")
	# A new goal must never reopen a folded handbook.
	hud._guide_seen_key = "previous"
	hud._guide_goal_id = "previous"
	m._refresh_hud()
	_check(not hud._guide_expanded and not hud._guide_content.is_visible_in_tree() and hud._casket_label.text.begins_with("凡阶营造匣"), "refresh or a newly reached goal does not force the handbook open")

	# Wheel routing: open books claim the whole viewport; overview and folded books return the map.
	hud.reset_transient_state()
	m._refresh_hud()
	await tree.process_frame
	_check(hud.is_map_wheel_blocked(Vector2(610.0, 330.0)), "open handbook blocks map zoom even when pointer is outside its page")
	hud._guide_toggle.pressed.emit()
	_check(not hud.is_map_wheel_blocked(Vector2(610.0, 330.0)), "folded books release map wheel zoom outside panels")
	hud._on_codex_pressed()
	_check(hud.is_codex_open() and hud.is_map_wheel_blocked(Vector2(620.0, 20.0)) and hud.is_map_wheel_blocked(Vector2(10.0, 250.0)), "open chronicle blocks map zoom across the entire play area")
	_check(hud._codex_scroll.mouse_filter == Control.MOUSE_FILTER_STOP and hud._codex_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO and hud._codex_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "chronicle scroll viewport consumes wheel input and only scrolls vertically")
	_check(hud._codex_body.get_parent() == hud._codex_scroll, "chronicle body is the scroll container's direct content, not a static label")
	hud._on_codex_pressed()
	# Make handbook content genuinely overflow, then verify it gains a bounded vertical viewport.
	m.set_process(false)
	hud.reset_transient_state()
	hud._guide_hint = "手札长文滚动校验。".repeat(260)
	hud._hint_label.text = hud._guide_hint
	hud._guide_detail.text = "详细说明。".repeat(260)
	hud._sync_book_controls()
	hud._queue_guide_scroll_fit()
	await tree.process_frame
	await tree.process_frame
	_check(hud.is_scrollable_guide(), "overflowing handbook becomes scrollable instead of spilling past the viewport: hint %s content %s scroll %s" % [str(hud._hint_label.size), str(hud._guide_content.get_combined_minimum_size()), str(hud._guide_scroll.size)])
	_check(hud._guide_scroll.size.y <= hud._root.size.y - 55.0 and hud._guide_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO and hud._guide_scroll.mouse_filter == Control.MOUSE_FILTER_STOP, "handbook scroll height stays inside the available window height and handles wheel input")
	hud._guide_scroll.scroll_vertical = 90
	_check(hud._guide_scroll.scroll_vertical > 0 and hud.is_map_wheel_blocked(Vector2(610.0, 330.0)), "scrolling handbook moves long content inside its viewport and still prevents map zoom behind the open book")
	var default_ui_scale: float = hud.ui_scale_factor()
	var scaled_vp: Vector2 = m.get_viewport().get_visible_rect().size
	for scale_percent in [75, 90, 100, 110, 125]:
		hud.set_ui_scale(float(scale_percent) / 100.0 * 0.8)
		await tree.process_frame
		await tree.process_frame
		var page_bottom: float = hud._guide_book.get_global_rect().end.y
		var toolbar_top: float = hud._toolbar.get_global_rect().position.y
		_check(hud.is_scrollable_guide() and page_bottom <= toolbar_top - 7.0, "%d%% UI scale keeps the long handbook scrollable above the build bar (page bottom %.1f, toolbar top %.1f)" % [scale_percent, page_bottom, toolbar_top])
		if scale_percent == 125:
			var target_screen_x: float = scaled_vp.x * 0.5 + ((Defs.LINGYAN_A_ORIGIN.x + 1.0) * Defs.TILE - m.camera.position.x) * m.camera.zoom.x
			_check(target_screen_x > hud._guide_book.get_global_rect().end.x + 8.0, "largest UI scale still leaves the first objective landmark beside the handbook (landmark centre x %.1f, book right %.1f)" % [target_screen_x, hud._guide_book.get_global_rect().end.x])
	hud.set_ui_scale(default_ui_scale)
	await tree.process_frame
	await tree.process_frame
	m.set_process(true)
	m._refresh_hud()
	await tree.process_frame

	# Continuous cursor-anchored zoom, dynamic fit, and F/H controls.
	m.reset_view()
	var fit_expected: float = minf(tree.root.get_visible_rect().size.x / 1024.0, tree.root.get_visible_rect().size.y / 768.0)
	_check(is_equal_approx(m._fit_zoom(), fit_expected) and fit_expected <= Defs.ZOOM_MAX, "fit zoom derives continuously from current viewport and 1024x768 valley")
	_check(is_equal_approx(m.camera.zoom.x, 1.0) and m.camera.position.is_equal_approx(Defs.CAMERA_HOME * Defs.TILE), "H/reset returns to the opening view at 1x when 1x is allowed")
	hud._guide_toggle.pressed.emit()
	var pivot := Vector2(410.0, 215.0)
	var before_world: Vector2 = m.camera.position + (pivot - tree.root.get_visible_rect().size * 0.5) / m.camera.zoom.x
	m._zoom_by(1.0, pivot)
	var expected_z: float = minf(Defs.ZOOM_MAX, fit_expected)
	expected_z = clampf(1.0 * Defs.ZOOM_WHEEL_FACTOR, minf(fit_expected, Defs.ZOOM_MAX), Defs.ZOOM_MAX)
	var after_world: Vector2 = m.camera.position + (pivot - tree.root.get_visible_rect().size * 0.5) / m.camera.zoom.x
	_check(is_equal_approx(m.camera.zoom.x, expected_z) and not is_equal_approx(m.camera.zoom.x, 1.5), "one wheel step uses a continuous factor rather than a discrete 1.5 step")
	_check(before_world.distance_to(after_world) < 0.01, "zoom keeps the world point beneath the pointer anchored")
	var prev_z: float = m.camera.zoom.x
	var distinct_steps: Array = []
	for i in range(4):
		m._zoom_by(1.0, pivot)
		distinct_steps.append(m.camera.zoom.x)
		_check(m.camera.zoom.x > prev_z and m.camera.zoom.x <= Defs.ZOOM_MAX + 0.0001, "wheel zoom advances smoothly within [fit, 3x]: %.6f" % m.camera.zoom.x)
		prev_z = m.camera.zoom.x
	_check(distinct_steps[3] > 2.0 and distinct_steps[3] < 3.0 and distinct_steps[2] > 1.7 and distinct_steps[2] < 1.8, "intermediate magnifications exist between the old fixed 2x and 3x stops: " + str(distinct_steps))
	for i in range(60):
		m._zoom_by(-1.0, pivot)
	_check(is_equal_approx(m.camera.zoom.x, clampf(fit_expected, minf(fit_expected, Defs.ZOOM_MAX), Defs.ZOOM_MAX)), "zoom out stops at the viewport-dependent whole-valley fit")
	for i in range(80):
		m._zoom_by(1.0, pivot)
	_check(is_equal_approx(m.camera.zoom.x, Defs.ZOOM_MAX), "zoom in is capped at 3x")
	m._handle_key(_key(KEY_H))
	_check(is_equal_approx(m.camera.zoom.x, 1.0) and m.camera.position.is_equal_approx(Defs.CAMERA_HOME * Defs.TILE), "H restores the neutral opening view at 1x")

	# F overview: unobstructed map with only entries kept; exit restores prior zoom, position, and page state.
	m._zoom_by(3.0, pivot)
	m.camera.position = Vector2(650.0, 420.0)
	m._clamp_camera()
	var saved_z: float = m.camera.zoom.x
	var saved_pos: Vector2 = m.camera.position
	hud._on_codex_pressed()
	_check(hud.is_codex_open(), "chronicle open before entering overview")
	var ticks_before: int = w.elapsed_ticks
	var caskets_before: int = w.casket_count()
	m._handle_key(_key(KEY_F))
	_check(m.is_overview_active() and is_equal_approx(m.camera.zoom.x, m._fit_zoom()) and m.camera.zoom.x < 1.0, "F fits the complete valley using the continuous viewport fit")
	var view_half: Vector2 = tree.root.get_visible_rect().size * 0.5 / m.camera.zoom.x
	_check(view_half.x >= 512.0 - 0.01 and view_half.y >= 384.0 - 0.01 and m.camera.position.is_equal_approx(Vector2(512.0, 384.0)), "overview shows the entire 1024x768 map centred, with spare width when the aspect differs")
	_check(hud._book_bar.visible and hud._book_bar.is_visible_in_tree() and hud._guide_toggle.visible and hud._codex_button.visible and hud._casket_panel.visible, "overview keeps only book entrances and independent casket resource")
	_check(not hud.is_codex_open() and not hud._guide_content.is_visible_in_tree() and not hud._sel_panel.visible and not hud._speed_bar.visible and not hud._toolbar.visible and not hud._bt_banner.visible and not hud._card_panel.visible, "overview temporarily folds all nonessential overlays covering the valley")
	_check(hud._overview_button.text == Loc.t("hud.zoom.restore") and hud._overview_button.is_visible_in_tree(), "the overview control stays available as the return action")
	_check(w.elapsed_ticks == ticks_before and w.casket_count() == caskets_before and not m._pan_dragging, "opening overview changes presentation only, never world progress or resources")
	_check(hud.is_map_wheel_blocked(Vector2(320.0, 180.0)) == false, "overview leaves map area open to wheel zoom")
	m._handle_key(_key(KEY_F))
	_check(not m.is_overview_active() and is_equal_approx(m.camera.zoom.x, saved_z) and m.camera.position.is_equal_approx(saved_pos), "second F restores the pre-overview magnification and camera position")
	_check(hud.is_codex_open() and hud._speed_bar.visible and hud._toolbar.visible and hud._overview_button.text == Loc.t("hud.zoom.overview"), "leaving overview restores the page that was open and normal HUD controls")
	hud._on_codex_pressed()
	hud._guide_toggle.pressed.emit()
	hud._guide_toggle.pressed.emit()
	hud._overview_button.pressed.emit()
	_check(m.is_overview_active(), "the visible overview button toggles the same mode as F")
	hud._codex_button.pressed.emit()
	_check(not m.is_overview_active() and hud.is_codex_open() and not hud._guide_expanded, "clicking a book from overview returns to play and opens that book directly")
	hud._on_codex_pressed()
	hud._guide_toggle.pressed.emit()
	_check(hud._guide_expanded and not hud._codex_panel.visible and hud._speed_bar.visible, "normal book switching resumes after overview exit")
	m._toggle_overview()
	m._zoom_by(1.0, Vector2(320.0, 180.0))
	_check(not m.is_overview_active() and m.camera.zoom.x > m._fit_zoom() and m.camera.zoom.x <= Defs.ZOOM_MAX and hud._speed_bar.visible, "wheel zoom from overview leaves overview and restores normal overlays")
	m._handle_key(_key(KEY_H))
	_check(Loc.missing_keys().is_empty(), "all book, zoom and overview copy resolves: " + str(Loc.missing_keys()))

	await _check_manual_save_actions(m)
	m.set_process(false)
	_check_autosave_triggers(m)


func _buttons_under(node: Node) -> Array:
	var out: Array = []
	if node is Button:
		out.append(node)
	for child in node.get_children():
		out.append_array(_buttons_under(child))
	return out


func _button_titled(node: Node, title: String) -> Button:
	for button in _buttons_under(node):
		if button.text == title:
			return button
	return null


func _write_fixture(slot: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_DIR))
	var abs_path: String = ProjectSettings.globalize_path(SaveSystem.slot_path(TEST_DIR, slot))
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	_check(f != null, "isolated fixture can be written: " + slot)
	if f != null:
		f.store_string(text)
		f.close()


func _check_manual_save_actions(m) -> void:
	var panel = m.save_slots_panel
	var delete_text: String = Loc.t("save.action.delete")
	var overwrite_text: String = Loc.t("save.action.overwrite_current")
	_write_fixture("manual_2", "{ 这不是有效存档")
	_write_fixture("manual_3", JSON.stringify({"format": "kaishan_save", "format_version": 99, "meta": {"slot": "manual_3"}, "world": {}}))
	m._open_pause_menu()
	m._open_save_panel_load_pause()
	_check(panel.visible and panel.get_mode() == "load" and panel._rows.size() == 4, "load panel lists auto and three manual slots from the isolated folder")
	_check(panel._rows[0]["ok"] and panel._rows[1]["ok"] and not panel._rows[2]["ok"] and not panel._rows[3]["ok"], "valid, corrupt and future-version fixtures are distinguished")
	_check(str(panel._rows[2]["error"]) == "save:corrupt" and str(panel._rows[3]["error"]) == "save:unsupported_version", "fixture errors are reported by the actual save reader")
	var rows: Array = panel._rows_box.get_children()
	_check(_buttons_under(rows[0]).size() == 1 and _button_titled(rows[0], Loc.t("save.action.load")) != null and _button_titled(rows[0], delete_text) == null and _button_titled(rows[0], overwrite_text) == null, "healthy auto slot offers only load, with no ordinary delete or overwrite action")
	var manual1_buttons: Array = _buttons_under(rows[1])
	_check(manual1_buttons.size() == 2 and _button_titled(rows[1], Loc.t("save.action.load")) != null and _button_titled(rows[1], delete_text) != null, "healthy manual slot offers load and explicit delete")
	for idx in [2, 3]:
		var bad_row: Control = rows[idx]
		_check(_buttons_under(bad_row).size() == 2 and _button_titled(bad_row, Loc.t("save.action.load")) == null and _button_titled(bad_row, delete_text) != null and _button_titled(bad_row, overwrite_text) != null, "unreadable manual slot offers only delete and overwrite-current, never load: row %d" % idx)
	var raw_texts: Array = []
	for row in rows:
		var stack: Array = [row]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if node is Label:
				raw_texts.append(node.text)
			for sub in node.get_children():
				stack.append(sub)
	var joined: String = "\n".join(raw_texts)
	_check(joined.contains(Loc.t("save.state.corrupt")) and joined.contains(Loc.t("save.state.unsupported_version")) and joined.contains(Loc.t("save.note.error_auto")) == false, "rows explain corrupt and old-version states instead of disguising them as empty")
	_check(not joined.contains(" · "), "save metadata separators use plain Chinese punctuation")

	# Delete a corrupt manual slot: only the explicit confirmation removes it.
	var corrupt_path: String = SaveSystem.slot_path(TEST_DIR, "manual_2")
	_button_titled(panel._rows_box.get_child(2), delete_text).pressed.emit()
	_check(panel.is_confirm_open() and panel._confirm_title.text == Loc.t("save.confirm.delete.title") and panel._confirm_body.text == Loc.tf("save.confirm.delete.body", [panel._slot_name("manual_2")]), "delete opens a named destructive confirmation")
	_check(panel._confirm_cancel.has_focus() and not panel._confirm_ok.has_focus() and panel._confirm_ok.text == Loc.t("save.confirm.delete.ok"), "confirmation defaults focus to cancel while confirm is explicitly labelled")
	_check(FileAccess.file_exists(corrupt_path) and not bool(SaveSystem.read_slot(TEST_DIR, "manual_2")["empty"]), "opening confirmation alone leaves corrupt file untouched")
	m._handle_key(_key(KEY_ESCAPE))
	_check(panel.visible and not panel.is_confirm_open() and FileAccess.file_exists(corrupt_path), "Esc inside confirmation only cancels it; panel and file remain")
	_check(not m.hud.visible and m.flow == MainScript.Flow.PAUSED, "save dialog still overlays paused gameplay after cancel")
	_button_titled(panel._rows_box.get_child(2), delete_text).pressed.emit()
	panel._confirm_cancel.pressed.emit()
	_check(not panel.is_confirm_open() and FileAccess.file_exists(corrupt_path) and panel._confirm_action == "" and panel._confirm_slot == "", "cancel button aborts deletion and clears pending target")
	_button_titled(panel._rows_box.get_child(2), delete_text).pressed.emit()
	panel._confirm_ok.pressed.emit()
	_check(not FileAccess.file_exists(corrupt_path) and bool(SaveSystem.read_slot(TEST_DIR, "manual_2")["empty"]) and panel._rows[2]["empty"], "explicit red confirm deletes the corrupt manual slot and refreshes list")
	_check(panel._status_label.text == Loc.t("save.panel.deleted") and not panel.is_confirm_open(), "successful deletion reports completed action and closes confirmation")
	_check(FileAccess.file_exists(SaveSystem.slot_path(TEST_DIR, "auto")) and FileAccess.file_exists(SaveSystem.slot_path(TEST_DIR, "manual_1")), "deleting one manual slot leaves auto and other manual slots intact")

	# Overwrite an old-version manual slot only after the stronger warning is accepted.
	var old_path: String = SaveSystem.slot_path(TEST_DIR, "manual_3")
	_button_titled(panel._rows_box.get_child(3), overwrite_text).pressed.emit()
	_check(panel.is_confirm_open() and panel._confirm_title.text == Loc.t("save.confirm.overwrite.title") and panel._confirm_body.text.contains(panel._slot_name("manual_3")) and panel._confirm_body.text.contains("不可恢复"), "overwriting an unreadable slot warns that it cannot be read and its old contents cannot be recovered")
	_check(panel._confirm_cancel.has_focus() and panel._confirm_ok.text == Loc.t("save.confirm.overwrite.ok"), "old-slot overwrite also defaults to cancel")
	_check(str(SaveSystem.read_slot(TEST_DIR, "manual_3")["error"]) == "save:unsupported_version", "confirmation alone does not touch the old slot")
	panel._confirm_ok.pressed.emit()
	var overwritten: Dictionary = SaveSystem.read_slot(TEST_DIR, "manual_3")
	_check(panel.visible and not panel.is_confirm_open() and bool(overwritten["ok"]) and int(overwritten["meta"]["tick"]) == m.world.elapsed_ticks, "confirmed overwrite writes current valid progress and refreshes the same manual slot")
	_check(panel._rows[3]["ok"] and panel._status_label.text == Loc.t("save.panel.saved"), "panel reports old manual slot now readable in the current version")
	var current_world = m.world

	# Same protections for a corrupt slot, then prove old and healthy manual slots can both be deleted.
	_write_fixture("manual_2", "{ broken again")
	panel.refresh_list()
	_button_titled(panel._rows_box.get_child(2), overwrite_text).pressed.emit()
	panel._confirm_ok.pressed.emit()
	_check(bool(SaveSystem.read_slot(TEST_DIR, "manual_2")["ok"]) and panel._rows[2]["ok"] and m.world == current_world and m.flow == MainScript.Flow.PAUSED, "confirmed overwrite rescues a corrupt manual slot without replacing or resuming the live world")
	_write_fixture("manual_3", JSON.stringify({"format": "kaishan_save", "format_version": 99, "meta": {"slot": "manual_3"}, "world": {}}))
	panel.set_status_message("")
	panel.refresh_list()
	_button_titled(panel._rows_box.get_child(3), delete_text).pressed.emit()
	panel._confirm_ok.pressed.emit()
	_check(panel._rows[3]["empty"] and bool(SaveSystem.read_slot(TEST_DIR, "manual_3")["empty"]), "old-version manual slot can also be explicitly deleted")
	_button_titled(panel._rows_box.get_child(1), delete_text).pressed.emit()
	panel._confirm_ok.pressed.emit()
	_check(panel._rows[1]["empty"] and bool(SaveSystem.read_slot(TEST_DIR, "manual_1")["empty"]), "healthy manual slot can be explicitly deleted after confirmation")
	_check(bool(SaveSystem.read_slot(TEST_DIR, "auto")["ok"]) and panel._rows[0]["ok"], "auto slot remains valid and undeleted throughout manual maintenance")

	# Save mode: auto still cannot be deleted, readable manual slots can be overwritten or deleted, empty ones saved.
	panel.open_mode("save")
	rows = panel._rows_box.get_children()
	_check(panel.get_mode() == "save" and panel._rows[0]["ok"] and _button_titled(rows[0], delete_text) == null and _buttons_under(rows[0]).is_empty(), "save mode keeps auto managed, with no ordinary delete or manual overwrite button")
	_check(_button_titled(rows[1], Loc.t("save.action.save_here")) != null and _button_titled(rows[1], delete_text) == null, "empty save-mode manual slot offers only save-here")
	_check(_button_titled(rows[2], Loc.t("save.action.overwrite")) != null and _button_titled(rows[2], delete_text) != null, "valid manual slot in save mode offers overwrite-save and delete")
	_button_titled(rows[2], delete_text).pressed.emit()
	_check(panel.is_confirm_open() and panel._confirm_cancel.has_focus(), "save mode uses the same cancel-first deletion confirmation")
	panel._confirm_ok.pressed.emit()
	_check(panel._rows[2]["empty"] and bool(SaveSystem.read_slot(TEST_DIR, "manual_2")["empty"]) and panel._rows[0]["ok"], "save mode deletes only chosen manual slot, never automatic backup")
	panel._confirm_ok.pressed.emit()
	_check(not panel.is_confirm_open(), "pressing the hidden confirmation target again is harmless")
	panel.open_mode("load")
	_check(panel.get_mode() == "load" and not panel.is_confirm_open(), "reopening the list dismisses stale confirmation state")
	m._on_save_panel_closed()
	m._resume_from_pause()
	_check(m.flow == MainScript.Flow.PLAYING and not panel.visible and m.hud.visible, "closing save dialog resumes gameplay normally")


func _auto_tick() -> int:
	return int(SaveSystem.read_slot(TEST_DIR, "auto").get("meta", {}).get("tick", -1))


func _check_autosave_triggers(m) -> void:
	# Timer, return to main menu and quitting are the only automatic save routes.
	var saved_before: int = _auto_tick()
	var count_before: int = m.autosave_count
	m._open_pause_menu()
	m._tick_autosave(9999.0)
	_check(_auto_tick() == saved_before, "pausing stops the real-time timer from writing")
	m._open_save_panel_save()
	var save_panel = m.save_slots_panel
	_check(save_panel.visible and save_panel.get_mode() == "save" and _auto_tick() == saved_before, "opening manual-save menu does not touch the automatic slot")
	m._on_save_panel_closed()
	m._open_save_panel_load_pause()
	_check(save_panel.visible and _auto_tick() == saved_before, "opening load menu does not touch the automatic slot")
	m._on_save_panel_closed()
	m._resume_from_pause()
	m._open_pause_menu()
	m._open_settings_from_pause()
	_check(m._settings_open and m.world != null and _auto_tick() == saved_before, "settings opened while paused do not autosave")
	m._on_settings_closed()
	m._resume_from_pause()
	_check(m.autosave_count == count_before, "opening menus never counts as a timed autosave")

	# Returning through the pause menu saves the latest state before releasing the world.
	m.world.step_tick()
	var return_tick: int = m.world.elapsed_ticks
	m._open_pause_menu()
	m._on_confirm_return_to_menu()
	_check(m.flow == MainScript.Flow.MENU and m.world == null and m.main_menu.visible, "confirmed return releases the world and shows the main menu")
	_check(_auto_tick() == return_tick and m.autosave_count == count_before, "returning to main menu autosaves immediately without charging the timer")

	# Continue that snapshot, advance, then quit: the exit snapshot is the newer progress.
	m._continue_from_auto()
	_check(m.flow == MainScript.Flow.PLAYING and m.world != null and m.world.elapsed_ticks == return_tick, "continue restores the return-to-menu autosave")
	m.world.step_tick()
	var quit_tick: int = m.world.elapsed_ticks
	var sink_state: Dictionary = {"count": 0}
	m.quit_sink = func() -> void: sink_state["count"] = int(sink_state["count"]) + 1
	m._open_pause_menu()
	m._quit_game()
	_check(int(sink_state["count"]) == 1 and _auto_tick() == quit_tick, "quitting through the game saves the latest progress before closing")

	# Native window close is the other exit path and gets the same treatment.
	m._quitting = false
	m.world.step_tick()
	var close_tick: int = m.world.elapsed_ticks
	m._on_window_close_requested()
	_check(int(sink_state["count"]) == 2 and _auto_tick() == close_tick, "window close saves the latest progress before closing")
	m.quit_sink = Callable()


func _check_cards_and_codex(m, w) -> void:
	var hud = m.hud
	_check(hud._card_panel.visible and hud._card_title.text == Loc.tf("card.first.title", [Defs.disciple_name(0)]), "first reward card uses breakthrough title")
	var first_body: String = hud._card_body.text
	for key in ["card.first.line.recipe", "card.first.line.building", "card.first.line.landmark", "card.first.line.casket"]:
		_check(first_body.contains(Loc.t(key)), "first card shows " + key)
	_check(first_body.contains("筑基丹") and first_body.contains("聚灵石阵") and first_body.contains("灵眼·乙") and first_body.contains("×6"), "first card concretely names pill, building, landmark and six caskets")
	hud._on_codex_pressed()
	_check(hud.is_codex_open() and hud._codex_tab == "disciples", "codex opens on disciple register")
	_check(hud._codex_seal.visible == false, "no 双璧 seal before second disciple breaks through")
	_check(not hud._codex_body.text.contains(Loc.t("hud.codex.honor.title")), "no honor heading before it is earned")
	_check(hud._codex_body.text.contains(Defs.disciple_name(0)) and hud._codex_body.text.contains(Defs.realm_name("zhuji")) and hud._codex_body.text.contains(Defs.disciple_name(1)), "register lists both disciples and new realm")
	hud._on_codex_tab_pressed("items")
	var item_total: int = Defs.ITEMS.size()
	var head_zero: String = Loc.tf("hud.codex.items.head", [0, item_total])
	_check(hud._codex_body.text.begins_with(head_zero), "codex opens with 0 of all registered items discovered")
	for item_id in Defs.ITEMS:
		_check(hud._codex_body.text.contains(Defs.item_name(str(item_id))), "codex lists " + str(item_id))
		_check(hud._codex_body.text.contains(Loc.t("hud.codex.items.unknown")), "undiscovered item uses unknown label")
	w.stats["qingya_cao"] = 1
	w.stats["chiyang_hua"] = 2
	m._refresh_hud()
	_check(hud._codex_body.text.begins_with(Loc.tf("hud.codex.items.head", [2, item_total])), "codex discovery count updates from real cumulative stats")
	_check(hud._codex_body.text.contains(Loc.tf("hud.codex.items.known", [Defs.item_name("qingya_cao"), 1])), "discovered herb shows its count")
	_check(hud._codex_body.text.contains(Loc.tf("hud.codex.items.source", [Defs.building_name("qingya_field")])), "discovery records the herb's fixed field source")
	_check(hud._codex_body.text.contains(Loc.t("hud.codex.items.raw")), "discovered raw herb explicitly needs no furnace recipe")
	_check(hud._codex_body.text.contains(Loc.tf("hud.codex.items.use", [Loc.t("hud.codex.items.use.qingya_cao")])), "discovered herb lists its real uses")
	w.stats["juqi_dan"] = maxi(1, int(w.stats.get("juqi_dan", 0)))
	m._refresh_hud()
	_check(hud._codex_body.text.contains(Loc.tf("hud.codex.items.recipe", [Defs.recipe_name("juqi_dan"), "灵液×1 + 青芽草×1 → 聚气丹×1（6 天）"])), "discovered pill derives its recipe name and formula from simulation data")
	_check(hud._codex_body.text.contains(Loc.t("hud.codex.items.use.juqi_dan")), "discovered pill explains how disciples consume it")
	_check(not hud._codex_body.text.contains(Loc.t("hud.codex.items.use.zhuji_dan")), "undiscovered pill does not leak its usage details")
	hud._on_codex_tab_pressed("vein")
	var vein_head: String = Loc.t("hud.codex.vein.head")
	var vein_well: String = Loc.t("hud.codex.vein.well")
	_check(hud._codex_body.text.begins_with(vein_head) and vein_well.contains("%s") and vein_well.contains("%d"), "vein tab starts with the well status")
	_check(hud._codex_body.text.contains("0") and hud._codex_body.text.contains("20"), "vein tab shows progress toward twenty spirit stones")
	_check(hud._codex_body.text.contains(Loc.t("hud.codex.vein.bonus")) and hud._codex_body.text.contains("+25%") and hud._codex_body.text.contains("1.6"), "vein tab explains global extractor bonus only")
	hud._on_codex_tab_pressed("disciples")
	m._handle_key(_key(KEY_ESCAPE))
	_check(not hud.is_codex_open() and m.flow == MainScript.Flow.PLAYING, "Esc closes codex, not pause")
	# Mouse hover pauses the three-second dismissal timer.
	hud._on_card_mouse_entered()
	hud._card_timer = 2.0
	hud._process(5.0)
	_check(w.pending_cards.size() == 1 and hud._card_panel.visible, "hovering the unlock card prevents expiry")
	hud._on_card_mouse_exited()
	hud._process(2.1)
	_check(w.pending_cards.is_empty() and not hud._card_panel.visible, "leaving the card resumes the timer and acknowledges it")
	_check(w.casket_count() == 10, "acknowledging the card does not double-grant caskets")
	hud._on_codex_pressed()
	_check(hud._codex_seal.visible == false, "closing card without second breakthrough still shows no honor")
	hud.close_codex()


func _check_second_breakthrough(m, w, room) -> void:
	var hud = m.hud
	# First disciple is now Zhuji; the player selects the vacated room for the second.
	m._set_tool("")
	m._on_left_click_tile(Vector2i(28, 24))
	m._refresh_hud()
	_check(m.selected == room and hud._leave_button.visible == false, "vacated room can be selected for another disciple")
	_check(not hud._assign_buttons[0].disabled and not hud._assign_buttons[0].text.contains(Loc.t("hud.assign.reason.ascended")), "Zhuji disciple is offered a cultivation seat for the new realm")
	_check(w.assign_disciple(0, room) and w.unassign_disciple(0), "domain accepts assigning a Zhuji disciple to continue toward Jindan")
	_check(not hud._assign_buttons[1].disabled, "Qi-refining second disciple can be assigned")
	m._on_hud_assign(1)
	m._refresh_hud()
	_check(room.occupant == 1 and w.disciples[1].assigned_room == room, "second disciple enters the vacated cultivation room")
	var second = w.disciples[1]
	second.cultivation = 90
	second.buffer_level = 1
	second.progress_ticks = Defs.days_to_ticks(Defs.SERVE_PERIOD_DAYS) - 1
	second.phase = "serving"
	room.input_buf["zhuji_dan"] = 1
	m._refresh_hud()
	_check(hud._sel_title.text == Defs.building_name("xiulian"), "selected occupied room title")
	_check(hud._detail_label.text.contains(Defs.disciple_name(1)), "room detail names its current occupant")
	var before_full: int = second.cultivation
	second.cultivation = Defs.CULTIVATION_CAP
	m._refresh_hud()
	_check(hud._detail_label.text.contains(Loc.tf("hud.desc.breakthrough_buffer", [Defs.item_name("zhuji_dan"), 1, Defs.PILL_CAP])), "full Qi-refining room detail shows its prepared breakthrough pill")
	second.cultivation = before_full
	m._refresh_hud()
	# One real domain tick: dose -> full cultivation -> consume room pill -> breaking.
	w.step_tick()
	_check(second.phase == "breaking" and second.breakthrough_stage == "charge", "second full-cultivation disciple enters breakthrough")
	_check(int(room.input_buf.get("zhuji_dan", 0)) == 0 and w.zhuji_stock == 0 and int(w.stats["zhuji_dan_consumed"]) == 2, "second breakthrough consumes the pill prepared in the room, not founder stock")
	_check(int(w.stats["zhuji_dan_crafted"]) == 0 and w.casket_count() == 10, "simulation fixture still has no crafted pill and no premature second reward")
	m._drain_events()
	m._refresh_hud()
	_check(hud._bt_banner.visible and hud._bt_banner.text.contains(Defs.disciple_name(1)), "second charge stage banner names 砚舟")
	_check(not m._demolish_single_tile(Vector2i(28, 24)) and room.occupant == 1, "occupied breaking room is protected in UI as well")
	hud._on_banner_pressed()
	_check(second.realm == "zhuji" and second.phase == "idle" and room.occupant == -1, "second breakthrough settles and frees room")
	_check(int(w.stats["second_breakthroughs"]) == 1, "second settlement records honor evidence")
	_check(w.casket_count() == 10 and w.zhuji_stock == 0, "second reward is honorary: no casket or pill production bonus")
	_check(w.pending_cards.size() == 1 and str(w.pending_cards[0]["type"]) == "second_breakthrough", "second settlement queues one distinct reward card")
	_check(hud._card_panel.visible and hud._card_title.text == Loc.t("card.second.title") and hud._card_title.text == "双璧同辉，问道台开启", "second reward announces the twin-jade honor and the wendao unlock")
	_check(hud._card_body.text.contains(Loc.t("card.second.line.honor")) and hud._card_body.text.contains("宗门雅号：双璧"), "second card carries the honor line with Chinese punctuation")
	_check(hud._card_body.text == "\n".join([Loc.t("card.second.line.honor"), Loc.t("card.second.line.wendao"), Loc.t("card.second.line.guide"), Loc.t("card.second.lore")]), "second card explains the unlock, placement and guidance rule, then closes with one short lore sentence")
	_check(not hud._hint_label.text.contains("双璧") and not hud._title_label.text.contains("双璧"), "honor is not permanently pinned to the hand book")
	hud._on_card_confirm_pressed()
	_check(w.pending_cards.is_empty() and not hud._card_panel.visible, "confirm button acknowledges the second card through Main")
	_check(int(w.stats["second_breakthroughs"]) == 1, "acknowledging card does not grant a second honor")
	hud._on_codex_pressed()
	_check(hud.is_codex_open() and hud._codex_seal.visible and hud._codex_seal.text == "双璧", "codex title header carries the permanent 双璧 seal")
	_check(hud._codex_body.text.contains(Loc.t("hud.codex.honor.title")) and hud._codex_body.text.contains(Loc.t("hud.codex.honor.lore")), "earned honor recorded in register")
	_check(hud._codex_body.text.count("双璧") >= 1, "honor text is present after unlocking")
	_check(hud._sel_title.text != "双璧" and not hud._title_label.text.contains("双璧"), "honor is not attached to a disciple or persistent title bar")
	hud.close_codex()
	for i in range(30):
		w.step_tick()
	w.drain_events()
	m._refresh_hud()
	hud._on_codex_pressed()
	_check(hud._codex_seal.visible and hud._codex_seal.text == "双璧", "honor seal remains after time passes")
	hud.close_codex()
	_check(not w.guide_done.has("sect"), "G10 waits for all prior objectives including the well, not just both breakthroughs")


func _check_post_unlock_controls_and_descriptions(m, w, danlu) -> void:
	var hud = m.hud
	m._cancel_mouse_mode()
	m._refresh_hud()
	_check(m.hud._tool_buttons["julingshi"].visible and w.can_build("julingshi"), "first breakthrough permanently unlocks julingshi")
	m._handle_key(_key(KEY_5))
	_check(m.tool_id == "julingshi", "key 5 selects newly unlocked julingshi")
	m._handle_key(_key(KEY_0))
	# After the first breakthrough both pill recipes are offered; switching is an explicit player action.
	m._on_left_click_tile(Vector2i(30, 22))
	m._refresh_hud()
	_check(m.selected == danlu and hud._recipe_buttons[0].visible and hud._recipe_buttons[1].visible and hud._recipe_buttons[0].disabled == false and hud._recipe_buttons[1].disabled == false, "unlocked idle danlu offers both pill recipes for manual selection")
	m._on_hud_recipe("zhuji_dan")
	m._refresh_hud()
	_check(danlu.recipe_id == "zhuji_dan" and hud._recipe_buttons[1].text == Loc.t("hud.recipe.zhuji_dan") + Loc.t("hud.recipe.current_mark") and not hud._recipe_buttons[0].text.contains(Loc.t("hud.recipe.current_mark")), "player can select the foundation recipe after first breakthrough and it is marked current")
	_check(hud._recipe_label.text == Loc.tf("hud.desc.recipe_now", [Defs.recipe_name("zhuji_dan")]), "recipe label follows the selection")
	# A different manual choice before opening updates the actual order; while crafting every switch is locked.
	_check(hud._recipe_note.visible == false, "an idle furnace with a chosen recipe shows no pending-selection warning")
	m._on_hud_recipe("juqi_dan")
	m._refresh_hud()
	_check(danlu.recipe_id == "juqi_dan" and hud._recipe_label.text == Loc.tf("hud.desc.recipe_now", [Defs.recipe_name("juqi_dan")]), "an idle furnace can be switched back to qi-gathering before any ingredients are committed")
	danlu.active_recipe_id = "juqi_dan"
	danlu.crafting = true
	danlu.progress_ticks = 30
	m._refresh_hud()
	var qi_running_text: String = Loc.t("hud.recipe.juqi_dan") + Loc.t("hud.recipe.current_mark") + Loc.t("hud.recipe.crafting_mark")
	_check(hud._recipe_buttons[0].text == qi_running_text and hud._recipe_buttons[0].disabled and hud._recipe_buttons[1].disabled, "the running recipe carries both current and crafting marks while all switch buttons are disabled")
	_check(hud._recipe_note.visible and hud._recipe_note.text == Loc.t("hud.desc.recipe") and hud._recipe_buttons[0].tooltip_text == Loc.t("hud.recipe.crafting_lock") and hud._recipe_buttons[1].tooltip_text == Loc.t("hud.recipe.switch_lock"), "all buttons explain the in-furnace lock and distinguish the running recipe from another recipe")
	_check(hud._status_label.text == Loc.tf("hud.desc.state_crafting", [50]), "machine readout uses the running recipe progress")
	var detail: String = hud._detail_label.text
	_check(detail.contains(Defs.item_name("juqi_dan")) and detail.contains(Defs.item_name("qingya_cao")) and detail.contains(Defs.item_name("lingye")) and not detail.contains(Defs.item_name("chiyang_hua")), "in-progress inspector lists only the committed qi-gathering order")
	m._on_hud_recipe("zhuji_dan")
	m._refresh_hud()
	_check(danlu.recipe_id == "juqi_dan" and danlu.active_recipe_id == "juqi_dan" and danlu.input_buf.get("lingye", 0) == 0 and hud._toast.text == Loc.t("toast.danlu_recipe_locked"), "a real HUD switch attempt during crafting is rejected with a clear locked toast and keeps the running order")
	danlu.crafting = false
	danlu.active_recipe_id = ""
	danlu.progress_ticks = 0
	m._refresh_hud()
	_check(hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and hud._detail_label.text.contains(Defs.recipe_name("juqi_dan")) and not hud._recipe_buttons[0].disabled and not hud._recipe_buttons[1].disabled, "after collecting the furnace returns to waiting for materials on its actual chosen recipe with switches enabled again")
	m._on_hud_recipe("zhuji_dan")
	m._refresh_hud()
	_check(danlu.recipe_id == "zhuji_dan" and hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and hud._detail_label.text.contains(Defs.recipe_name("zhuji_dan")), "idle danlu reports waiting for materials and lists the newly chosen foundation product once")
	# All fixed and player-building descriptions resolve, including wild fields.
	for b in w.buildings:
		m.selected = b
		m._refresh_hud()
		_check(hud._sel_panel.visible and hud._sel_title.text == Defs.building_name(b.kind), "description panel for " + str(b.kind))
		_check(not hud._status_label.text.is_empty() and not hud._status_label.text.begins_with("hud."), "status is localized for " + str(b.kind))
		_check(not hud._detail_label.text.contains("hud.desc.") and not hud._detail_label.text.contains("%d"), "detail placeholders resolved for " + str(b.kind))
		if b.kind == "lingyan_b":
			_check(hud._status_label.text == Loc.tf("hud.desc.source_progress", [int(100.0 * float(b.progress_ticks) / float(Defs.days_to_ticks(Defs.LINGYAN_PERIOD_DAYS))), Defs.item_name("qi"), int(b.output_buf.get("qi", 0))]), "awakened second eye reports progress after first breakthrough: got [%s]" % hud._status_label.text)
		elif b.kind == "qingya_field":
			_check(hud._status_label.text.contains(Defs.item_name("qingya_cao")), "wild herb field readout names 青芽草: got [%s]" % hud._status_label.text)
			_check(hud._status_label.text.contains("%") and hud._detail_label.text.contains(Loc.tf("hud.desc.wild_buffer", [Defs.item_name("qingya_cao"), int(b.output_buf.get("qingya_cao", 0)), Defs.OUTPUT_BUFFER_CAP])), "wild field readout shows growth percentage and output cap: state [%s], detail [%s]" % [hud._status_label.text, hud._detail_label.text])
			_check(hud._detail_label.text.contains(Loc.tf("hud.desc.wild_total", [Defs.item_name("qingya_cao"), int(b.total_produced.get("qingya_cao", 0))])), "wild field readout records cumulative output")
		elif b.kind == "chiyang_field":
			_check(hud._status_label.text.contains(Defs.item_name("chiyang_hua")), "wild flower field readout names 赤阳花: got [%s]" % hud._status_label.text)
			_check(hud._detail_label.text.contains(Loc.tf("hud.desc.wild_buffer", [Defs.item_name("chiyang_hua"), int(b.output_buf.get("chiyang_hua", 0)), Defs.OUTPUT_BUFFER_CAP])), "wild flower bed shows its own buffer and cap")
		elif b.kind == "quanyan":
			_check(hud._detail_label.text.contains(Loc.tf("hud.desc.vein", [0, 20])) and hud._detail_label.text.contains(Loc.tf("hud.desc.vein_remaining", [20, 20])), "dormant quanyan readout keeps vein progress and remaining lingshi")
		elif b.kind == "danlu":
			_check(hud._recipe_buttons[1].visible and hud._recipe_buttons[1].text.contains(Loc.t("hud.recipe.current_mark")), "selected danlu keeps preselect marker across selection changes")
	m.selected = null
	m._refresh_hud()
	# Fixed landmarks and wild fields are protected; belt costs and refunds nothing.
	m._on_left_click_tile(Defs.LINGYAN_B_ORIGIN)
	_check(m.selected == w.building_at(Defs.LINGYAN_B_ORIGIN) and m.selected.kind == "lingyan_b", "awakened second eye can be inspected after first breakthrough")
	for tile in [Defs.LINGYAN_A_ORIGIN, Defs.LINGYAN_B_ORIGIN, Defs.QINGYA_FIELD_ORIGIN, Defs.CHIYANG_FIELD_ORIGIN, Defs.VEIN_ORIGIN, Defs.XUANYIN_FIELD_ORIGIN, Defs.ZIXIA_FIELD_ORIGIN]:
		var before_count: int = w.buildings.size()
		var before_caskets: int = w.casket_count()
		_check(not m._demolish_single_tile(tile), "fixed landmark/wild field cannot be demolished at " + str(tile))
		_check(w.buildings.size() == before_count and w.casket_count() == before_caskets, "protected landmark attempt changes nothing at " + str(tile))
	m._handle_key(_key(KEY_1))
	_check(m.tool_id == "belt", "key 1 selects belt")
	m._on_left_click_tile(Vector2i(19, 21))
	_check(w.belts.has(Vector2i(19, 21)) and w.casket_count() == 10, "placing a belt tile costs no casket")
	m._cancel_mouse_mode()
	_check(m._demolish_single_tile(Vector2i(19, 21)) and not w.belts.has(Vector2i(19, 21)), "belt tile can be removed through UI")
	_check(w.casket_count() == 10, "removing belt refunds nothing")
	# One whole-player building demolish via the UI still uses the refund contract.
	var before_remove: int = w.casket_count()
	_check(m._demolish_single_tile(Vector2i(30, 22)) and not w.has_building_kind("danlu"), "player danlu can be demolished by clicking its origin")
	_check(w.casket_count() == before_remove + 1, "danlu demolish refunds one casket")
	m._refresh_hud()
	_check(hud._casket_label.text == Loc.tf("hud.caskets", [before_remove + 1]), "HUD updates after demolition refund")


func _check_first_jindan_ui(m, w) -> void:
	var hud = m.hud
	var view = m.view
	m.set_process(false)
	m.selected = null
	hud.reset_transient_state()
	m._refresh_hud()
	var names: Dictionary = {"peiyuan_dan": "培元丹", "ningjin_dan": "凝金丹", "xuanyin_shen": "玄阴参", "zixia_zhi": "紫霞芝"}
	for item_id in names:
		_check(m.art.items.has(item_id) and m.art.items[item_id] != null, "M3 art provides item icon: " + str(item_id))
	for kind in ["xuanyin_field", "zixia_field"]:
		_check(m.art.structures.has(kind) and m.art.structures[kind] != null, "M3 art provides garden structure: " + str(kind))
	var xuanyin = w.building_at(Defs.XUANYIN_FIELD_ORIGIN)
	var zixia = w.building_at(Defs.ZIXIA_FIELD_ORIGIN)
	_check(xuanyin != null and xuanyin.kind == "xuanyin_field" and zixia != null and zixia.kind == "zixia_field", "real first breakthrough introduces both fixed rare gardens")
	if xuanyin != null:
		_check(view._building_art_id(xuanyin) == "xuanyin_field" and m.art.structures.has(view._building_art_id(xuanyin)), "view resolves the new xuanyin garden sprite without aliasing to another building")
		m.selected = xuanyin
		m._refresh_hud()
		_check(hud._sel_title.text == Defs.building_name("xuanyin_field") and hud._status_label.text == Loc.tf("hud.desc.wild_progress", [mini(100, int(100.0 * float(xuanyin.progress_ticks) / float(Defs.days_to_ticks(Defs.RARE_FIELD_PERIOD_DAYS)))), Defs.item_name("xuanyin_shen"), int(xuanyin.output_buf.get("xuanyin_shen", 0))]), "xuanyin garden inspector shows its own growth percentage, product and stock")
		_check(hud._detail_label.text == "\n".join([Loc.tf("hud.desc.wild_buffer", [Defs.item_name("xuanyin_shen"), int(xuanyin.output_buf.get("xuanyin_shen", 0)), Defs.OUTPUT_BUFFER_CAP]), Loc.tf("hud.desc.wild_total", [Defs.item_name("xuanyin_shen"), int(xuanyin.total_produced.get("xuanyin_shen", 0))])]), "xuanyin garden detail names the cold ginseng rather than a shared placeholder")
	if zixia != null:
		_check(view._building_art_id(zixia) == "zixia_field" and m.art.structures.has(view._building_art_id(zixia)), "view resolves the new zixia garden sprite without aliasing to another building")
		m.selected = zixia
		m._refresh_hud()
		_check(hud._sel_title.text == Defs.building_name("zixia_field") and hud._status_label.text.contains(Defs.item_name("zixia_zhi")) and hud._detail_label.text.contains(Loc.tf("hud.desc.wild_buffer", [Defs.item_name("zixia_zhi"), int(zixia.output_buf.get("zixia_zhi", 0)), Defs.OUTPUT_BUFFER_CAP])), "zixia garden inspector reports its own product, growth and stock")

	# Build the late-game furnace through the real toolbar and inspect all four recipes.
	m.selected = null
	var caskets_before: int = w.casket_count()
	m._handle_key(_key(KEY_3))
	_check(m.tool_id == "danlu", "danlu tool still works after first breakthrough")
	m._on_left_click_tile(Vector2i(30, 22))
	m._handle_key(_key(KEY_0))
	var furnace = w.building_at(Vector2i(30, 22))
	_check(furnace != null and furnace.kind == "danlu" and w.casket_count() == caskets_before - 1, "UI builds a real second-era furnace and charges one casket")
	if furnace == null:
		m.set_process(true)
		return
	m._on_left_click_tile(Vector2i(30, 22))
	m._refresh_hud()
	var order: Array = ["juqi_dan", "zhuji_dan", "peiyuan_dan", "ningjin_dan"]
	_check(m.selected == furnace and hud._recipe_buttons.size() == 4 and w.available_recipes(furnace) == order, "selected furnace offers all four recipes in stable order")
	_check(furnace.recipe_id == "" and hud._recipe_label.text == Loc.t("hud.desc.recipe_none") and hud._status_label.text == Loc.t("hud.desc.recipe_unselected"), "the newly built late-game furnace starts with no recipe selected")
	for i in range(order.size()):
		var expected_label: String = Loc.t("hud.recipe." + str(order[i]))
		_check(hud._recipe_buttons[i].visible and not hud._recipe_buttons[i].disabled and hud._recipe_buttons[i].text == expected_label, "recipe button %d is visible, enabled and localized as an unchosen option for %s" % [i, str(order[i])])
	for button in hud._recipe_buttons:
		_check(not button.text.contains(Loc.t("hud.recipe.current_mark")) and button.get_combined_minimum_size().x <= hud._sel_scroll.size.x + 0.5, "no recipe is preselected and each full action-style label fits the dock")

	# The four full formulas must wrap inside the fixed right dock at every supported UI scale.
	var default_scale: float = hud.ui_scale_factor()
	for scale_percent in [75, 90, 100, 110, 125]:
		hud.set_ui_scale(float(scale_percent) / 100.0 * 0.8)
		await m.get_tree().process_frame
		await m.get_tree().process_frame
		var root_rect: Rect2 = hud._root.get_global_rect()
		var scroll_rect: Rect2 = hud._sel_scroll.get_global_rect()
		var panel_min: Vector2 = hud._sel_panel.get_combined_minimum_size()
		var toolbar_top: float = hud._toolbar.get_global_rect().position.y
		_check(panel_min.x <= hud._sel_scroll.size.x + 0.5 and hud._sel_panel.get_global_rect().end.x <= root_rect.end.x + 0.5 and scroll_rect.end.x <= root_rect.end.x + 0.5, "%d%% UI keeps the furnace inspector inside the right dock without horizontal overflow (panel min %.1f, scroll width %.1f, panel right %.1f, viewport right %.1f)" % [scale_percent, panel_min.x, hud._sel_scroll.size.x, hud._sel_panel.get_global_rect().end.x, root_rect.end.x])
		var all_wrapped: bool = true
		var all_inside: bool = true
		for button in hud._recipe_buttons:
			all_wrapped = all_wrapped and button.visible and button.autowrap_mode != TextServer.AUTOWRAP_OFF and button.get_combined_minimum_size().x <= hud._sel_scroll.size.x + 0.5 and button.get_global_rect().size.y >= 24.0 * hud.ui_scale_factor() - 0.5
			all_inside = all_inside and button.get_global_rect().end.x <= scroll_rect.end.x + 0.5 and button.get_global_rect().end.x <= root_rect.end.x + 0.5
		_check(all_wrapped, "%d%% UI wraps every full recipe label inside the available width and keeps a readable button height" % scale_percent)
		_check(all_inside, "%d%% UI keeps every visible recipe button's right edge inside the inspector and viewport" % scale_percent)
		_check(scroll_rect.end.y <= toolbar_top + 0.5, "%d%% UI clips a tall furnace inspector above the build bar so it can scroll vertically (scroll bottom %.1f, toolbar top %.1f)" % [scale_percent, scroll_rect.end.y, toolbar_top])
	hud.set_ui_scale(default_scale)
	await m.get_tree().process_frame
	await m.get_tree().process_frame
	m._refresh_hud()

	m._on_hud_recipe("peiyuan_dan")
	m._refresh_hud()
	_check(furnace.recipe_id == "peiyuan_dan" and hud._recipe_label.text == Loc.tf("hud.desc.recipe_now", [Defs.recipe_name("peiyuan_dan")]), "choosing peiyuan updates the live furnace and recipe label")
	_check(hud._recipe_buttons[2].text == Loc.t("hud.recipe.peiyuan_dan") + Loc.t("hud.recipe.current_mark") and not hud._recipe_buttons[0].text.contains(Loc.t("hud.recipe.current_mark")), "peiyuan button gains the sole current marker")
	_check(hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and hud._detail_label.text.contains(Defs.recipe_name("peiyuan_dan")) and not hud._status_label.text.contains("炼丹"), "idle furnace reports waiting for materials; peiyuan formula appears only in the detail")
	var peiyuan_detail: String = "\n".join([
		Loc.tf("hud.desc.product", [Defs.recipe_name("peiyuan_dan")]),
		Loc.tf("hud.desc.input_part", ["青芽草", 0, 1]),
		Loc.tf("hud.desc.input_part", ["赤阳花", 0, 1]),
		Loc.tf("hud.desc.input_part", ["灵液", 0, 2]),
		Loc.tf("hud.desc.output_part", ["培元丹", 0, 1, 0]),
		Loc.tf("hud.desc.storage_ring_items", [w.storage_ring.used_slots(), w.storage_ring.capacity_slots()]),
	])
	_check(hud._detail_label.text == peiyuan_detail, "peiyuan inspector lists its recipe, exactly three ingredients and one-pill output, then the storage ring")
	var peiyuan_lacks := PackedStringArray()
	for need in [["青芽草", 1], ["赤阳花", 1], ["灵液", 2]]:
		peiyuan_lacks.append(Loc.tf("hud.advice.missing_item", [str(need[0]), int(need[1])]))
	var peiyuan_missing: String = Loc.tf("hud.advice.machine_missing", ["、".join(peiyuan_lacks)])
	_check(hud._advice_panel.visible and hud._advice_label.text == peiyuan_missing and peiyuan_missing.contains("青芽草还差 1 份") and peiyuan_missing.contains("灵液还差 2 份"), "live guidance lists all three peiyuan shortfalls with the right amounts")
	furnace.input_buf["qingya_cao"] = 1
	furnace.input_buf["chiyang_hua"] = 1
	furnace.input_buf["lingye"] = 2
	m._refresh_hud()
	_check(hud._advice_label.text == Loc.t("hud.advice.machine_ready") and hud._advice_panel.visible, "exact peiyuan ingredients switch the live reminder to ready")
	var peiyuan_before: int = int(w.stats.get("peiyuan_dan_crafted", 0))
	for _i in range(80):
		w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(int(furnace.output_buf.get("peiyuan_dan", 0)) == 1 and int(w.stats["peiyuan_dan_crafted"]) == peiyuan_before + 1, "real furnace completes one peiyuan on tick 80")
	_check(int(furnace.input_buf["qingya_cao"]) == 0 and int(furnace.input_buf["chiyang_hua"]) == 0 and int(furnace.input_buf["lingye"]) == 0, "one peiyuan batch consumes just one qingya, one chiyang and two liquid")
	_check(hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and hud._advice_panel.visible and hud._advice_label.text == peiyuan_missing, "after collecting one peiyuan the idle inspector reports waiting for the next batch")
	_check(hud._detail_label.text.contains(Loc.tf("hud.desc.output_part", ["培元丹", 1, 1, peiyuan_before + 1])), "peiyuan detail shows current stock and cumulative output")

	m._on_hud_recipe("ningjin_dan")
	m._refresh_hud()
	_check(furnace.recipe_id == "ningjin_dan" and hud._recipe_label.text == Loc.tf("hud.desc.recipe_now", [Defs.recipe_name("ningjin_dan")]), "player can switch the live furnace to ningjin after first breakthrough")
	_check(hud._recipe_buttons[3].text == Loc.t("hud.recipe.ningjin_dan") + Loc.t("hud.recipe.current_mark") and not hud._recipe_buttons[2].text.contains(Loc.t("hud.recipe.current_mark")), "ningjin button is marked current and peiyuan no longer is")
	_check(hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and hud._detail_label.text.contains(Defs.recipe_name("ningjin_dan")), "idle furnace reports waiting for materials and lists its selected ningjin formula in the detail")
	var ningjin_detail: String = "\n".join([
		Loc.tf("hud.desc.product", [Defs.recipe_name("ningjin_dan")]),
		Loc.tf("hud.desc.input_part", ["赤阳花", 0, 2]),
		Loc.tf("hud.desc.input_part", ["玄阴参", 0, 1]),
		Loc.tf("hud.desc.input_part", ["紫霞芝", 0, 1]),
		Loc.tf("hud.desc.input_part", ["灵液", 0, 4]),
		Loc.tf("hud.desc.output_part", ["凝金丹", 0, 1, 0]),
		Loc.tf("hud.desc.storage_ring_items", [w.storage_ring.used_slots(), w.storage_ring.capacity_slots()]),
	])
	_check(hud._detail_label.text == ningjin_detail, "ningjin inspector lists four ingredients with exact required amounts, then the storage ring")
	var ningjin_lacks := PackedStringArray()
	for need in [["赤阳花", 2], ["玄阴参", 1], ["紫霞芝", 1], ["灵液", 4]]:
		ningjin_lacks.append(Loc.tf("hud.advice.missing_item", [str(need[0]), int(need[1])]))
	var ningjin_missing: String = Loc.tf("hud.advice.machine_missing", ["、".join(ningjin_lacks)])
	_check(hud._advice_panel.visible and hud._advice_label.text == ningjin_missing and ningjin_missing.contains("玄阴参还差 1 份") and ningjin_missing.contains("紫霞芝还差 1 份"), "live guidance names both new rare herbs and the other two shortages")
	furnace.input_buf["chiyang_hua"] = 2
	furnace.input_buf["xuanyin_shen"] = 1
	furnace.input_buf["zixia_zhi"] = 1
	furnace.input_buf["lingye"] = 4
	m._refresh_hud()
	_check(hud._advice_label.text == Loc.t("hud.advice.machine_ready") and hud._advice_panel.visible, "exact ningjin ingredients switch the live reminder to ready")
	var ningjin_before: int = int(w.stats.get("ningjin_dan_crafted", 0))
	for _i in range(159):
		w.step_tick()
	_check(int(furnace.output_buf.get("ningjin_dan", 0)) == 0 and furnace.crafting and furnace.progress_ticks == 159, "ningjin is still refining at tick 159")
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(int(furnace.output_buf.get("ningjin_dan", 0)) == 1 and int(w.stats["ningjin_dan_crafted"]) == ningjin_before + 1 and not furnace.crafting, "real furnace completes one ningjin on tick 160")
	_check(int(furnace.input_buf["chiyang_hua"]) == 0 and int(furnace.input_buf["xuanyin_shen"]) == 0 and int(furnace.input_buf["zixia_zhi"]) == 0 and int(furnace.input_buf["lingye"]) == 0, "one ningjin batch consumes exactly two chiyang, one each rare herb and four liquid")
	_check(int(furnace.output_buf.get("peiyuan_dan", 0)) == 1, "refining ningjin does not consume already finished peiyuan stock")
	furnace.output_buf["ningjin_dan"] = Defs.OUTPUT_BUFFER_CAP
	furnace.input_buf["chiyang_hua"] = 2
	furnace.input_buf["xuanyin_shen"] = 1
	furnace.input_buf["zixia_zhi"] = 1
	furnace.input_buf["lingye"] = 4
	m._refresh_hud()
	var jam: String = Loc.tf("hud.advice.machine_output_full", ["凝金丹", Defs.OUTPUT_BUFFER_CAP, Defs.OUTPUT_BUFFER_CAP])
	_check(hud._advice_panel.visible and hud._advice_label.text == jam and jam.contains("4/4"), "full ningjin output blocks the next batch and names the finished pills causing the jam")
	furnace.output_buf["ningjin_dan"] = 1
	for iid in ["chiyang_hua", "xuanyin_shen", "zixia_zhi", "lingye"]:
		furnace.input_buf[iid] = 0

	# Assign the foundation disciple through the real inspector and observe feeding and progress.
	var room = w.building_at(Vector2i(28, 24))
	var first = w.disciples[0]
	var second = w.disciples[1]
	_check(room != null and room.kind == "xiulian" and room.occupant == -1, "existing room is vacant before M3 interface checks")
	if room == null:
		m.set_process(true)
		return
	for iid in room.input_buf.keys():
		room.input_buf[iid] = 0
	for d in [first, second]:
		d.phase = "idle"
		d.cultivation = 0
		d.buffer_level = 0
		d.progress_ticks = 0
		d.waiting_for_pill = false
	m._on_left_click_tile(Vector2i(28, 24))
	m._refresh_hud()
	_check(m.selected == room and hud._advice_panel.visible and hud._advice_label.text == Loc.t("hud.advice.cultivation_vacant"), "vacant M3-era room asks for a disciple who still has a cultivation path")
	_check(not hud._assign_buttons[0].disabled and not hud._assign_buttons[1].disabled and not hud._assign_buttons[0].text.contains(Loc.t("hud.assign.reason.ascended")) and not hud._assign_buttons[1].text.contains(Loc.t("hud.assign.reason.ascended")), "both foundation-stage disciples can be assigned again")
	m._on_hud_assign(0)
	m._refresh_hud()
	_check(room.occupant == 0 and first.assigned_room == room and first.realm_tier == 1 and first.realm == "zhuji", "UI lets the foundation disciple re-enter a room")
	_check(hud._status_label.text == Loc.tf("hud.desc.cultivation_value", ["筑基", 0, 300]), "foundation inspector reports 0/300 rather than the qi-refining cap")
	var first_line: String = "，".join([Loc.tf("hud.disciple_line", [Defs.disciple_name(0), Defs.disciple_spirit_root(0)]), Loc.tf("hud.status.cultivation_realm", ["筑基", 0, 300]), Loc.t("hud.status.in_room")])
	_check(hud._disciple_labels[0].text == first_line and hud._disciple_labels[0].text.contains("修为 0/300"), "handbook roster shows the real foundation cultivation cap and room marker")
	var foundation_rule: String = Loc.tf("hud.desc.realm_rule", [8, "培元丹", 25, 300, "凝金丹"])
	_check(hud._detail_label.text.contains(foundation_rule) and foundation_rule.contains("每 8 天服 1 颗培元丹") and foundation_rule.contains("修为 +25") and foundation_rule.contains("破境需凝金丹×1"), "room detail explains peiyuan cadence, gain, cap and ningjin breakthrough requirement")
	_check(hud._detail_label.text.contains(Loc.tf("hud.desc.daily_buffer", ["聚气丹", 0, Defs.PILL_BUFFER_CAP])) and hud._detail_label.text.contains(Loc.tf("hud.desc.peiyuan_buffer", ["培元丹", 0, Defs.PILL_BUFFER_CAP])) and hud._detail_label.text.contains(Loc.tf("hud.desc.ningjin_buffer", ["凝金丹", 0, Defs.PILL_CAP])), "room detail keeps qi and peiyuan five-slot buffers separate from the single ningjin slot")
	_check(hud._advice_panel.visible and hud._advice_label.text == Loc.tf("hud.advice.cultivation_needs_daily", ["培元丹", "培元丹"]), "serving-age room without peiyuan asks for the right daily pill")
	_check(is_equal_approx(view._cultivation_frac(room), 0.0) and view._status_short(room) == Loc.tf("view.cultivation_ratio", [0, 300]), "map progress uses the foundation cap and shows 0/300")
	room.input_buf["peiyuan_dan"] = 2
	m._refresh_hud()
	_check(hud._advice_panel.visible and hud._advice_label.text == Loc.tf("hud.advice.cultivation_daily_waiting", [2, "培元丹"]), "two peiyuan waiting inside are reported as waiting, not missing")
	_check(hud._detail_label.text.contains(Loc.tf("hud.desc.daily_intake", [0, 5, 2])), "inspector shows peiyuan waiting inside before it enters the daily buffer")
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(first.phase == "serving" and first.buffer_level == 1 and int(room.input_buf.get("peiyuan_dan", 0)) == 1 and first.cultivation == 0, "real tick moves one peiyuan into the buffer and starts serving without instantly granting progress")
	_check(not hud._advice_panel.visible and hud._detail_label.text.contains(Loc.tf("hud.desc.daily_intake", [1, 5, 1])), "actively serving disciple hides the alarm and shows one buffered plus one waiting peiyuan")
	_check(hud._disciple_labels[0].text == first_line and view._status_short(room) == Loc.tf("view.cultivation_ratio", [0, 300]), "roster and map stay at 0/300 until the eight-second service period completes")

	# Fast-forward the fixture to the last pill, then use real ticks for waiting, charge, burst and settlement.
	first.cultivation = 275
	first.buffer_level = 1
	first.progress_ticks = Defs.days_to_ticks(float(Defs.cultivation_rule(1)["serve_period_days"])) - 1
	first.phase = "serving"
	room.input_buf["peiyuan_dan"] = 0
	m._refresh_hud()
	_check(hud._status_label.text == Loc.tf("hud.desc.cultivation_value", ["筑基", 275, 300]) and hud._detail_label.text.contains(Loc.tf("hud.desc.daily_intake", [1, 5, 0])), "near-complete foundation inspector shows 275/300 and the last buffered peiyuan")
	_check(is_equal_approx(view._cultivation_frac(room), 275.0 / 300.0) and view._status_short(room) == Loc.tf("view.cultivation_ratio", [275, 300]), "map progress normalizes 275 by 300, not by the qi-refining cap")
	var peiyuan_served_before: int = int(w.stats["peiyuan_dan_consumed"])
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(first.cultivation == 300 and first.buffer_level == 0 and first.phase == "idle" and first.waiting_for_pill, "last peiyuan adds exactly 25, reaches 300 and waits when no ningjin is present")
	_check(int(w.stats["peiyuan_dan_consumed"]) == peiyuan_served_before + 1 and int(w.stats["ningjin_dan_consumed"]) == 0, "foundation service counts only the peiyuan actually swallowed; no ningjin is consumed yet")
	_check(hud._status_label.text == Loc.tf("hud.desc.cultivation_full_pill", ["凝金丹"]) and hud._advice_panel.visible and hud._advice_label.text == Loc.tf("hud.advice.cultivation_needs_breakthrough", ["凝金丹", "凝金丹"]), "full foundation cultivation reports missing ningjin in both state and actionable guidance")
	_check(hud._detail_label.text.contains(Loc.tf("hud.desc.breakthrough_buffer", ["凝金丹", 0, 1])) and not hud._detail_label.text.contains(Loc.t("hud.desc.daily_intake").split("%")[0]), "full-cultivation detail shows the empty special slot and drops the completed daily intake line")
	_check(m._compute_hint() == Loc.tf("hint.waiting_pill", [Defs.disciple_name(0), "凝金丹"]), "handbook hint names the disciple waiting for ningjin rather than the old foundation pill")
	_check(hud._disciple_labels[0].text == first_line.replace("修为 0/300", "修为 300/300") + "，" + Loc.t("hud.status.needs_pill"), "roster marks the full cultivation as waiting for a pill")
	_check(view._status_short(room) == Loc.t("view.status.waiting_pill") and is_equal_approx(view._cultivation_frac(room), 1.0), "map status says waiting for pill with a full progress bar")
	room.input_buf["ningjin_dan"] = 1
	m._refresh_hud()
	_check(hud._advice_panel.visible and hud._advice_label.text == Loc.tf("hud.advice.cultivation_breakthrough_ready", ["凝金丹"]) and hud._detail_label.text.contains(Loc.tf("hud.desc.breakthrough_buffer", ["凝金丹", 1, 1])), "delivered ningjin turns the alarm into readiness and fills the visible special slot")
	var caskets_full: int = w.casket_count()
	var seconds_full: int = int(w.stats["second_breakthroughs"])
	var jindan_before: int = int(w.stats["jindan_breakthroughs"])
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(first.phase == "breaking" and first.breakthrough_stage == "charge" and first.breakthrough_ticks == 0 and not first.waiting_for_pill, "next tick consumes room ningjin and begins the gold-core breakthrough charge")
	_check(int(w.stats["ningjin_dan_consumed"]) == 1 and int(room.input_buf.get("ningjin_dan", 0)) == 0 and int(w.stats["peiyuan_dan_consumed"]) == peiyuan_served_before + 1, "ningjin is consumed once as the breakthrough pill, not as daily peiyuan")
	_check(hud._bt_banner.visible and hud._bt_banner.text == Loc.tf("hud.banner.charge", [Defs.disciple_name(0), "金丹"]), "breakthrough banner names the disciple and the gold-core destination during charge")
	_check(m._compute_hint() == Loc.tf("hint.breakthrough_active", [Defs.disciple_name(0), "金丹"]), "context hint prioritizes active gold-core breakthrough")
	_check(hud._status_label.text == Loc.t("hud.status.breaking") and not hud._advice_panel.visible and not hud._detail_label.text.contains(foundation_rule), "breaking inspector replaces routine advice and cadence with the breakthrough state")
	_check(not hud._building_actions.visible and not hud._leave_button.is_visible_in_tree(), "breakthrough hides disabled assignment controls and the unavailable leave action")
	_check(hud._disciple_labels[0].text == "，".join([Loc.tf("hud.disciple_line", [Defs.disciple_name(0), Defs.disciple_spirit_root(0)]), Loc.t("hud.status.breaking"), Loc.t("hud.status.in_room")]), "roster marks the disciple as breaking through in the room")
	for _i in range(15):
		w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(first.breakthrough_ticks == 15 and first.breakthrough_stage == "charge" and hud._bt_banner.text == Loc.tf("hud.banner.charge", [Defs.disciple_name(0), "金丹"]), "gold-core breakthrough remains in charge through tick 15")
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(first.breakthrough_ticks == 16 and first.breakthrough_stage == "burst" and hud._bt_banner.visible and hud._bt_banner.text == Loc.tf("hud.banner.burst", [Defs.disciple_name(0), "金丹"]), "same breakthrough presentation enters burst at tick 16 with the gold-core name")
	_check(view._status_short(room) == Loc.t("view.status.breaking") and m._compute_hint() == Loc.tf("hint.breakthrough_active", [Defs.disciple_name(0), "金丹"]), "map label and hint still report breakout while the burst is playing")
	for _i in range(24):
		w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(first.realm_tier == 2 and first.realm == "jindan" and first.phase == "idle" and first.cultivation == 0 and first.buffer_level == 0 and not first.waiting_for_pill, "natural 40-tick breakthrough settles as an idle gold-core disciple with cleared cultivation state")
	_check(room.occupant == -1 and first.assigned_room == null and not room.crafting, "settled gold-core disciple leaves the room and frees it for a younger disciple")
	_check(int(w.stats["jindan_breakthroughs"]) == jindan_before + 1 and w.casket_count() == caskets_full and int(w.stats["second_breakthroughs"]) == seconds_full and w.pending_cards.is_empty(), "gold-core settlement adds a gold-core record only: no duplicate dual-jade honor, caskets or reward card")
	var gold_toast: String = Loc.tf("toast.jindan_reached_expanded", [Defs.disciple_name(0)])
	_check(hud._toast.text == gold_toast and hud._toast.text.contains("结丹礼成") and hud._toast.text.contains("64×48") and not hud._bt_banner.visible, "gold-core completion closes the banner and shows the dedicated whole-map reveal toast")
	_check(hud._advice_panel.visible and hud._advice_label.text == Loc.t("hud.advice.cultivation_vacant") and hud._status_label.text == Loc.t("hud.desc.state_vacant") and hud._building_actions.visible and not hud._leave_button.visible, "vacant room after gold-core settlement is labelled vacant, restores assignment controls and asks for an assignable disciple")
	var gold_identity: String = Loc.tf("hud.disciple.identity", [w.disciple_name_at(0), w.disciple_root_at(0), Defs.realm_name(str(first.realm)), Loc.t("hud.disciple.state.idle")])
	_check(hud._assign_buttons[0].disabled and hud._assign_buttons[0].text == Loc.tf("hud.assign_button", [gold_identity]) + Loc.t("hud.assign.reason.ascended") and gold_identity.contains("金丹") and gold_identity.contains("木灵根") and not hud._assign_buttons[1].disabled, "gold-core disciple is shown with identity and finished-path reason while the foundation disciple remains eligible")
	_check(hud._actions_note.visible and hud._actions_note.text == Loc.t("hud.actions_note.ascended") and not hud._leave_button.visible, "inspector explains why only the gold-core disciple cannot enter again")
	_check(view._status_short(room) == Loc.t("view.status.empty") and is_equal_approx(view._cultivation_frac(room), 0.0), "map returns the vacated room to empty and zero progress")
	_check(hud._disciple_labels[0].text == "，".join([Loc.tf("hud.disciple_line", [Defs.disciple_name(0), Defs.disciple_spirit_root(0)]), Loc.tf("hud.status.realm_done", ["金丹"])]) and not hud._disciple_labels[0].text.contains(Loc.t("hud.status.in_room")), "roster shows the gold-core disciple as realm-complete and out of the room")
	m._on_hud_assign(0)
	m._refresh_hud()
	_check(room.occupant == -1 and first.assigned_room == null, "even a direct handler call cannot put a gold-core disciple back into cultivation")
	m._on_hud_assign(1)
	m._refresh_hud()
	_check(room.occupant == 1 and second.assigned_room == room and second.realm_tier == 1, "second foundation disciple enters through the same room UI")
	_check(hud._assign_buttons[0].disabled and hud._assign_buttons[1].disabled and hud._assign_buttons[1].text.contains(Loc.t("hud.assign.reason.room_occupied")), "occupied room disables both buttons, one for finished realm and one for occupancy")
	_check(hud._actions_note.visible and hud._actions_note.text == Loc.t("hud.actions_note.room_occupied") and hud._leave_button.visible, "occupied room shows occupancy guidance and offers the leave action")
	_check(hud._status_label.text == Loc.tf("hud.desc.cultivation_value", ["筑基", 0, 300]) and hud._detail_label.text.contains(Loc.tf("hud.desc.occupant_line", [Defs.disciple_name(1), Defs.disciple_spirit_root(1), "筑基"])), "second foundation disciple gets the correct 0/300 room readout")
	_check(hud._disciple_labels[1].text == "，".join([Loc.tf("hud.disciple_line", [Defs.disciple_name(1), Defs.disciple_spirit_root(1)]), Loc.tf("hud.status.cultivation_realm", ["筑基", 0, 300]), Loc.t("hud.status.in_room")]), "second disciple appears at foundation stage in the handbook")
	_check(hud._advice_panel.visible and hud._advice_label.text == Loc.tf("hud.advice.cultivation_needs_daily", ["培元丹", "培元丹"]), "newly occupied foundation room asks for peiyuan for the second disciple too")
	_check(not hud._recipe_buttons[0].visible and not hud._recipe_buttons[1].visible and not hud._recipe_buttons[2].visible and not hud._recipe_buttons[3].visible and not hud._recipe_label.visible, "leaving the furnace hides recipe-only controls in the room inspector")

	# Chronicle: completed realm, continuing foundation progress, new products and formulas.
	hud._on_codex_pressed()
	hud._on_codex_tab_pressed("disciples")
	var codex_first: String = Loc.tf("hud.codex.disciple.head", [Defs.disciple_name(0), Defs.disciple_spirit_root(0), "金丹"]) + "\n  " + Loc.tf("hud.codex.disciple.realm_done", ["金丹"])
	var codex_second: String = Loc.tf("hud.codex.disciple.head", [Defs.disciple_name(1), Defs.disciple_spirit_root(1), "筑基"]) + "\n  " + Loc.tf("hud.codex.disciple.progress", [0, 300, "培元丹", 0, 5, "凝金丹", 0, 1]) + "\n  " + Loc.tf("hud.codex.disciple.room", ["修炼室"])
	_check(hud.is_codex_open() and hud._codex_body.text.contains(codex_first) and codex_first.contains("金丹（道途待后续开放）"), "chronicle marks the gold-core disciple as current-path complete instead of showing a qi-refining bar")
	_check(hud._codex_body.text.contains(codex_second) and codex_second.contains("修为 0 / 300") and codex_second.contains("培元丹缓冲 0 / 5") and codex_second.contains("凝金丹备药 0 / 1"), "chronicle records the second disciple's real foundation progress, daily buffer and special slot")
	for iid in ["xuanyin_shen", "zixia_zhi"]:
		w.stats[iid] = maxi(1, int(w.stats.get(iid, 0)))
	hud._on_codex_tab_pressed("items")
	var known_total: int = 0
	for iid in Defs.ITEMS:
		if int(w.stats.get(str(iid), 0)) > 0:
			known_total += 1
	var items_body: String = hud._codex_body.text
	_check(items_body.contains(Loc.tf("hud.codex.items.head", [known_total, 11])) and items_body.contains("11"), "chronicle counts all eleven items dynamically after the M3 additions")
	var peiyuan_formula: String = "青芽草×1 + 赤阳花×1 + 灵液×2 → 培元丹×1（8 天）"
	var ningjin_formula: String = "赤阳花×2 + 玄阴参×1 + 紫霞芝×1 + 灵液×4 → 凝金丹×1（16 天）"
	_check(hud._recipe_formula("peiyuan_dan") == peiyuan_formula and hud._recipe_formula("ningjin_dan") == ningjin_formula, "codex formula renderer spells both new recipes with their exact eight- and sixteen-second periods")
	for entry in [["peiyuan_dan", "peiyuan_formula"], ["ningjin_dan", "ningjin_formula"]]:
		var iid: String = str(entry[0])
		var item_count: int = int(w.stats.get(iid, 0))
		var source_line: String = "  " + Loc.tf("hud.codex.items.source", [Defs.building_name("danlu")])
		var use_line: String = "  " + Loc.tf("hud.codex.items.use", [Loc.t("hud.codex.items.use." + iid)])
		var formula_text: String = peiyuan_formula if iid == "peiyuan_dan" else ningjin_formula
		_check(items_body.contains("· " + Loc.tf("hud.codex.items.known", [names[iid], item_count])) and item_count > 0, "chronicle lists discovered pill with cumulative output: " + iid)
		_check(items_body.contains(source_line) and items_body.contains(use_line) and not Loc.t("hud.codex.items.use." + iid).begins_with("hud."), "chronicle resolves furnace source and a dedicated use for " + iid)
		_check(items_body.contains("  " + Loc.tf("hud.codex.items.recipe", [Defs.recipe_name(iid), formula_text])), "chronicle shows the localized new formula for " + iid)
	for entry in [["xuanyin_shen", "xuanyin_field"], ["zixia_zhi", "zixia_field"]]:
		var iid: String = str(entry[0])
		var source_line: String = "  " + Loc.tf("hud.codex.items.source", [Defs.building_name(str(entry[1]))])
		var raw_line: String = "  " + Loc.t("hud.codex.items.raw")
		_check(items_body.contains("· " + Loc.tf("hud.codex.items.known", [names[iid], int(w.stats[iid])])) and items_body.contains(source_line) and items_body.contains(raw_line) and not items_body.contains("丹方：" + names[iid]), "chronicle identifies new herb with its garden and raw-material treatment: " + iid)
	hud._on_codex_close_pressed()
	m._refresh_hud()
	m._on_hud_unassign()
	m._refresh_hud()
	_check(room.occupant == -1 and second.assigned_room == null and second.phase == "idle", "leave action safely returns the second disciple to idle")
	hud.reset_transient_state()
	m.selected = null
	m._refresh_hud()

	# A separate completed-foundation sample exercises all four new handbook milestones without altering real progress.
	var sample = SimWorld.new()
	for key in ["qi_belt_flow", "lingye", "qingya_cao", "juqi_dan", "room_assigned", "cultivation_peak", "zhuji_dan_crafted", "second_breakthroughs"]:
		sample.stats[key] = 100
	sample.vein_awake = true
	sample.sect_first_breakthrough_done = true
	sample._unlock_m3_fields()
	var sample_room = sample.place_building("xiulian", Vector2i(28, 24))
	sample.assign_disciple(0, sample_room)
	var sample_d = sample.disciples[0]
	sample_d.realm_tier = 1
	sample_d.realm = "zhuji"
	sample_d.cultivation = 50
	sample_d.buffer_level = 2
	sample_d.phase = "serving"
	sample.stats["peiyuan_dan_consumed"] = 0
	sample._sync_guides()
	_check(sample.guide_done.has("sect") and sample.current_guide().get("id", "") == "peiyuan_dan", "completed ten-goal prologue advances to the first M3 handbook milestone")
	m.world = sample
	hud.reset_transient_state()
	m.selected = null
	hud.refresh(sample, null, m._compute_hint(), "", 1)
	_check(hud._guide_goal_id == "peiyuan_dan" and hud._guide_title.text == Loc.tf("guide.title_line", [Loc.t("guide.peiyuan_dan.title")]), "handbook renders the new peiyuan crafting objective")
	_check(hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]) and is_equal_approx(hud._guide_bar.max_value, 1.0) and is_equal_approx(hud._guide_bar.value, 0.0) and hud._hint_label.text == Loc.t("guide.peiyuan_dan.desc"), "peiyuan objective starts at 0/1 with its own instructions")
	sample.stats["peiyuan_dan_crafted"] = 1
	sample._sync_guides()
	hud.refresh(sample, null, m._compute_hint(), "", 1)
	_check(hud._guide_goal_id == "peiyuan_cultivation" and hud._guide_title.text == Loc.tf("guide.title_line", [Loc.t("guide.peiyuan_cultivation.title")]) and hud._guide_detail.text == Loc.tf("guide.progress", [0, 12]), "first crafted peiyuan advances the handbook to foundation cultivation at 0/12")
	sample.stats["peiyuan_dan_consumed"] = 11
	hud.refresh(sample, null, m._compute_hint(), "", 1)
	_check(hud._guide_goal_id == "peiyuan_cultivation" and hud._guide_detail.text == Loc.tf("guide.progress", [11, 12]) and is_equal_approx(hud._guide_bar.max_value, 12.0) and is_equal_approx(hud._guide_bar.value, 11.0), "handbook progress counts individual swallowed peiyuan toward twelve")
	var expected_progress_hint: String = Loc.tf("hint.peiyuan_progress", [Defs.disciple_name(0), 50, 300, 2, 5])
	_check(hud._hint_label.text == expected_progress_hint and expected_progress_hint.contains("修为 50/300") and expected_progress_hint.contains("缓冲 2/5"), "active foundation service uses the dedicated peiyuan progress hint with live cultivation and buffer")
	sample.stats["peiyuan_dan_consumed"] = 12
	sample._sync_guides()
	hud.refresh(sample, null, m._compute_hint(), "", 1)
	_check(hud._guide_goal_id == "ningjin_dan" and hud._guide_title.text == Loc.tf("guide.title_line", [Loc.t("guide.ningjin_dan.title")]) and hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]) and hud._hint_label.text == Loc.t("guide.ningjin_dan.desc"), "twelve peiyuan advance to the ningjin crafting milestone with its four-ingredient instructions")
	sample.stats["ningjin_dan_crafted"] = 1
	sample._sync_guides()
	hud.refresh(sample, null, m._compute_hint(), "", 1)
	_check(hud._guide_goal_id == "jindan" and hud._guide_title.text == Loc.tf("guide.title_line", [Loc.t("guide.jindan.title")]) and hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]) and hud._hint_label.text == Loc.t("guide.jindan.desc"), "crafted ningjin advances to the gold-core goal with breakthrough instructions")
	sample.stats["jindan_breakthroughs"] = 1
	sample._sync_guides()
	hud.refresh(sample, null, m._compute_hint(), "", 1)
	_check(sample.current_guide().get("id", "") == "wendao_built" and hud._guide_goal_id == "wendao_built" and hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]) and hud._hint_label.text == Loc.t("guide.wendao_built.desc"), "finished gold-core prologue advances to building the wendao terrace")
	sample.guide_done.append("wendao_built")
	sample.stats["wendao_built"] = 1
	sample._sync_guides()
	hud.refresh(sample, null, m._compute_hint(), "", 1)
	_check(sample.current_guide().get("id", "") == "wendao_recruited" and hud._guide_goal_id == "wendao_recruited" and hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]) and hud._hint_label.text == Loc.t("hint.wendao_rebuild"), "building the terrace advances to welcoming the first new disciple, with a rebuild hint while no terrace stands")
	sample.stats["wendao_recruited"] = 1
	sample._sync_guides()
	hud.refresh(sample, null, m._compute_hint(), "", 1)
	_check(sample.current_guide().get("id", "") == "lingpu_built" and hud._guide_goal_id == "lingpu_built" and hud._hint_label.text == Loc.t("hint.lingpu_built"), "finishing both wendao objectives advances the handbook to the wuxing first objective")
	m.world = w
	hud.reset_transient_state()
	m.selected = null
	m._refresh_hud()
	m.set_process(true)


func _check_production_guidance(tree: SceneTree, m, w) -> void:
	var hud = m.hud
	m.set_process(false)
	hud.reset_transient_state()
	m._handle_key(_key(KEY_1))
	m._refresh_hud()
	await tree.process_frame
	await tree.process_frame
	_check(m.tool_id == "belt" and hud._belt_guide_panel.visible and hud._belt_guide_panel.is_visible_in_tree(), "choosing the belt tool reveals a persistent on-screen placement guide")
	_check(hud._belt_guide_title.text == Loc.t("hud.belt_guide.title"), "placement guide has its localized title")
	var guide_rows: Array = hud._belt_guide_body.text.split("\n", false)
	_check(guide_rows.size() == 3 and guide_rows[0] == "· " + Loc.t("hud.belt_guide.drag") and guide_rows[1] == "· " + Loc.t("hud.belt_guide.tap") and guide_rows[2] == "· " + Loc.t("hud.belt_guide.flow"), "guide lists drag routing, tap orientation and separate output-channel rules")
	var belt_box := hud._belt_guide_panel.get_theme_stylebox("panel") as StyleBoxFlat
	_check(belt_box != null and belt_box.bg_color.a > 0.5 and belt_box.border_width_left >= 1 and belt_box.border_color.a > 0.5 and hud._belt_guide_panel.mouse_filter == Control.MOUSE_FILTER_STOP, "placement guide uses a filled bordered card and claims pointer input over its surface")
	var belt_rect: Rect2 = hud._belt_guide_panel.get_global_rect()
	_check(belt_rect.position.x > hud._guide_book.get_global_rect().end.x and belt_rect.end.y < hud._toolbar.get_global_rect().position.y, "placement guide sits between the open handbook and bottom toolbar without covering either")
	_check(hud._toolbar.visible and hud._guide_expanded and hud._guide_content.is_visible_in_tree(), "belt guidance keeps the handbook, objective text and build bar available together")
	_check(hud.is_map_wheel_blocked(belt_rect.get_center()), "wheel over the placement guide does not zoom the map underneath")
	m._handle_key(_key(KEY_0))
	m._refresh_hud()
	_check(not hud._belt_guide_panel.visible, "leaving belt mode hides the placement guide")
	m._handle_key(_key(KEY_1))
	m.selected = w.building_at(Defs.LINGYAN_A_ORIGIN)
	m._refresh_hud()
	_check(hud._sel_panel.visible and not hud._belt_guide_panel.visible, "selecting a building switches from belt teaching to that building's inspector")
	m.selected = null
	m.selected = w.building_at(Defs.LINGYAN_B_ORIGIN)
	m._refresh_hud()
	_check(hud._advice_panel.visible and hud._advice_panel.is_visible_in_tree() and hud._advice_title.text == Loc.t("hud.advice.title"), "inspector shows a separate localized operation-advice block for a dormant landmark")
	_check(hud._advice_label.text == Loc.t("hud.advice.source_dormant") and hud._status_label.text == Loc.t("hud.desc.lingyan_b_sleeping"), "dormant-eye advice explains waking the vein while preserving the original status readout")
	var advice_box := hud._advice_panel.get_theme_stylebox("panel") as StyleBoxFlat
	_check(advice_box != null and advice_box.bg_color.a > 0.5 and advice_box.border_width_left >= 1 and advice_box.border_color.a > 0.5 and hud._advice_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE, "advice is legible on an inset colored card and does not steal inspector scrolling")
	m.selected = w.building_at(Defs.VEIN_ORIGIN)
	m._refresh_hud()
	_check(hud._advice_panel.visible and hud._advice_label.text == Loc.tf("hud.advice.vein_needs_lingshi", [20]) and hud._advice_label.text.contains("20") and not hud._advice_label.text.contains("%d"), "spirit-spring advice substitutes the real remaining gem count")
	m.selected = w.building_at(Defs.LINGYAN_A_ORIGIN)
	m._refresh_hud()
	_check(not hud._advice_panel.visible and hud._advice_label.text.is_empty(), "healthy producer shows no redundant alarm card")
	var herb = w.building_at(Defs.QINGYA_FIELD_ORIGIN)
	var original_output: Dictionary = herb.output_buf.duplicate(true)
	herb.output_buf["qingya_cao"] = Defs.OUTPUT_BUFFER_CAP
	m.selected = herb
	m._refresh_hud()
	var full_message: String = Loc.tf("hud.advice.output_full", [Defs.item_name("qingya_cao"), Defs.OUTPUT_BUFFER_CAP, Defs.OUTPUT_BUFFER_CAP])
	_check(hud._advice_panel.visible and hud._advice_label.text == full_message and hud._advice_label.text.contains("4/4"), "full herb bed explains what is stockpiled and how to open an outbound channel")
	herb.output_buf = original_output
	m._refresh_hud()
	_check(not hud._advice_panel.visible, "clearing the play-state stall removes the advice without touching the original detail")
	m.selected = null
	hud.reset_transient_state()
	m._refresh_hud()
	m.set_process(true)

	# Formatting-only scenarios stay off the live save and never advance simulation.
	var sample = SimWorld.new()
	var furnace = sample.place_building("danlu", Vector2i(30, 22))
	var liquid_lack: String = Loc.tf("hud.advice.missing_item", [Defs.item_name("lingye"), 1])
	var herb_lack: String = Loc.tf("hud.advice.missing_item", [Defs.item_name("qingya_cao"), 1])
	var missing_line: String = Loc.tf("hud.advice.machine_missing", [liquid_lack + "、" + herb_lack])
	_check(furnace.recipe_id == "" and hud._format_advice(sample, furnace) == Loc.t("hud.advice.recipe_unselected") and furnace.input_buf.is_empty() == false and int(furnace.input_buf.get("lingye", 0)) == 0, "a new empty furnace asks for manual recipe selection instead of reporting missing ingredients")
	_check(sample.set_danlu_recipe(furnace, "juqi_dan") and furnace.recipe_id == "juqi_dan" and hud._format_advice(sample, furnace) == missing_line and missing_line.contains(Defs.item_name("lingye")) and missing_line.contains(Defs.item_name("qingya_cao")), "furnace advice localizes both missing ingredients and their shortfalls after a recipe is chosen")
	furnace.input_buf["lingye"] = 1
	furnace.input_buf["qingya_cao"] = 1
	_check(hud._format_advice(sample, furnace) == Loc.t("hud.advice.machine_ready"), "ready furnace states the next step without urgency")
	furnace.output_buf["juqi_dan"] = Defs.OUTPUT_BUFFER_CAP
	var jam_line: String = Loc.tf("hud.advice.machine_output_full", [Defs.item_name("juqi_dan"), Defs.OUTPUT_BUFFER_CAP, Defs.OUTPUT_BUFFER_CAP])
	_check(hud._format_advice(sample, furnace) == jam_line and jam_line.contains("4/4"), "finished-pill backlog names the item and shows stored versus allowed quantity")
	furnace.input_buf["lingye"] = 0
	_check(hud._format_advice(sample, furnace) == Loc.tf("hud.advice.machine_missing", [liquid_lack]) + "\n" + jam_line, "a furnace missing one input while its output is blocked reports both actionable problems")
	var sample_room = sample.place_building("xiulian", Vector2i(29, 24))
	_check(hud._format_advice(sample, sample_room) == Loc.t("hud.advice.cultivation_vacant"), "empty cultivation room asks for an assigned disciple")
	sample.assign_disciple(0, sample_room)
	_check(hud._format_advice(sample, sample_room) == Loc.t("hud.advice.cultivation_needs_juqi"), "assigned disciple without a pill explains which supply is missing")
	sample_room.input_buf["juqi_dan"] = 2
	_check(hud._format_advice(sample, sample_room) == Loc.tf("hud.advice.cultivation_pills_waiting", [2]), "pills already delivered are reported as waiting rather than missing")
	sample_room.input_buf["juqi_dan"] = 0
	sample.disciples[0].cultivation = Defs.CULTIVATION_CAP
	_check(hud._format_advice(sample, sample_room) == Loc.t("hud.advice.cultivation_zhuji_ready"), "completed cultivation with the founding pill available confirms readiness instead of asking for a crafted pill")
	sample.zhuji_stock = 0
	_check(hud._format_advice(sample, sample_room) == Loc.t("hud.advice.cultivation_needs_zhuji"), "missing breakthrough pill is named when neither stock nor room supply exists")
	sample.sect_first_breakthrough_done = true
	_check(hud._format_advice(sample, sample_room) == Loc.t("hud.advice.cultivation_needs_zhuji"), "post-unlock disciple at the pinnacle is told to supply a foundation pill")
	sample_room.input_buf["zhuji_dan"] = 1
	_check(hud._format_advice(sample, sample_room) == Loc.t("hud.advice.cultivation_zhuji_ready"), "delivered foundation pill turns the request into a readiness confirmation")
	Loc.reset_missing()
