extends RefCounted
## 修炼室自动轮值：真实 HUD 控件、Main 信号接通、突破即时换人与缩放布局。

const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")

const TEST_DIR := "res://_tmp/cultivation_rotation_ui"
const SETTINGS_PATH := "res://_tmp/cultivation_rotation_ui_settings.json"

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
	var dir_abs: String = ProjectSettings.globalize_path(TEST_DIR)
	if DirAccess.dir_exists_absolute(dir_abs) and DirAccess.get_files_at(dir_abs).is_empty() and DirAccess.get_directories_at(dir_abs).is_empty():
		DirAccess.remove_absolute(dir_abs)


func _append_recruit(w, profile_id: String, spirit_root: String) -> SimWorld.Disciple:
	var d = SimWorld.Disciple.new()
	d.index = w.disciples.size()
	d.profile_id = profile_id
	d.spirit_root = spirit_root
	d.recruited = true
	d.realm_tier = 0
	d.realm = "lianqi"
	d.phase = "idle"
	w.disciples.append(d)
	return d


func _last_toast(m) -> String:
	return str(m.hud._toast.text) if m.hud != null and m.hud._toast != null else ""


func _test_layout(hud, tree: SceneTree) -> void:
	await tree.process_frame
	var old_scale: float = hud._root.scale.x
	for factor in [0.6, 0.72, 0.8, 0.88, 1.0]:
		hud.set_ui_scale(factor)
		await tree.process_frame
		await tree.process_frame
		await tree.process_frame
		var box_rect: Rect2 = hud._rotation_box.get_global_rect()
		var dock_rect: Rect2 = hud._sel_scroll.get_global_rect()
		var root_rect: Rect2 = hud._root.get_global_rect()
		var pct: float = factor * 125.0
		_check(hud._rotation_box.visible and box_rect.size.x > 0.0 and box_rect.position.x >= dock_rect.position.x - 0.5 and box_rect.end.x <= dock_rect.end.x + 0.5, "缩放%.0f%%：轮值控件横向完整落在可滚动的选中文档内" % pct)
		_check(box_rect.position.x >= root_rect.position.x - 0.5 and box_rect.end.x <= root_rect.end.x + 0.5 and dock_rect.end.y <= root_rect.end.y + 0.5, "缩放%.0f%%：轮值控件及右侧面板均不超出逻辑视口" % pct)
		var targets_ok: bool = true
		for tier in hud._rotation_target_buttons:
			var tr: Rect2 = hud._rotation_target_buttons[tier].get_global_rect()
			if tr.size.x < 1.0 or tr.position.x < box_rect.position.x - 0.5 or tr.end.x > box_rect.end.x + 0.5:
				targets_ok = false
		_check(targets_ok and hud._rotation_toggle.get_global_rect().size.x >= 1.0, "缩放%.0f%%：两枚目标按钮并排完整可见，主切换按钮保留有效宽度" % pct)
	hud.set_ui_scale(old_scale)
	await tree.process_frame


func _run_main(tree: SceneTree, m) -> void:
	_check(m.start_new_game(false), "自动轮值界面从真实新开局取证")
	var w = m.world
	var hud = m.hud
	m.set_process(false)
	hud.reset_transient_state()
	await tree.process_frame
	await tree.process_frame
	var founder = w.disciples[0]
	var second = w.disciples[1]
	founder.realm_tier = 1
	founder.realm = "zhuji"
	w.sect_first_breakthrough_done = true
	w._unlock_m3_fields()
	# 模拟问道台已招募的两位炼气弟子，供界面验证排序与连续接班。
	var first_new = _append_recruit(w, "zhiwei", "water")
	var next_new = _append_recruit(w, "yunxiu", "wood")
	m._refresh_hud()
	m._handle_key(_key(KEY_4))
	_check(m.tool_id == "xiulian", "按 4 选择修炼室")
	m._on_left_click_tile(Vector2i(28, 24))
	var room = w.building_at(Vector2i(28, 24))
	m._refresh_hud()
	_check(room != null and room.kind == "xiulian" and m.selected == room and not w.rotation_unlocked(), "真实地图点击落成并选中修炼室；二次筑基前双璧轮值未解锁")
	_check(hud._assign_buttons.size() >= 4 and hud._assign_buttons[2].visible and hud._assign_buttons[3].visible and str(hud._assign_buttons[2].text).contains(w.disciple_name_at(2)) and str(hud._assign_buttons[3].text).contains(w.disciple_name_at(3)), "四名在册弟子的真实名册按钮均已刷新，包括两位新徒")
	_check(hud._rotation_box.visible and hud._rotation_title.text == Loc.t("hud.rotation.title") and hud._rotation_info.text == Loc.t("hud.rotation.info_locked"), "选中修炼室即显示自动轮值区及解锁条件，不把未解锁能力伪装可用")
	_check(not hud._rotation_targets.visible and not hud._rotation_toggle.visible and not hud._rotation_note.visible and room.rotation_tier == -1 and not room.rotation_enabled, "未解锁时目标、开关与脚注不显示，房间保持未配置")
	m.selected = w.buildings[0]
	m._refresh_hud()
	_check(not hud._rotation_box.visible, "选中非修炼室时轮值区收起")
	m.selected = room
	m._refresh_hud()
	_check(hud._rotation_box.visible and not hud._rotation_targets.visible, "切回修炼室重新看到对应轮值状态")

	# 二破仍由真实修炼、服丹、破境结算驱动；解锁后同一间房即时出现控件。
	hud._assign_buttons[1].pressed.emit()
	m._refresh_hud()
	_check(room.occupant == 1 and second.assigned_room == room, "从真实 HUD 指派第二位弟子入室")
	second.cultivation = 90
	second.buffer_level = 1
	second.progress_ticks = Defs.days_to_ticks(Defs.SERVE_PERIOD_DAYS) - 1
	second.phase = "serving"
	room.input_buf["zhuji_dan"] = 1
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(second.phase == "breaking" and not w.rotation_unlocked() and not hud._rotation_targets.visible, "第二位弟子破境演出中尚未解锁轮值")
	hud._on_banner_pressed()
	m._drain_events()
	m._refresh_hud()
	_check(second.realm_tier == 1 and second.realm == "zhuji" and w.rotation_unlocked() and w.stats["second_breakthroughs"] == 1, "破境真实结算让第二位弟子晋入筑基并解锁双璧轮值")
	if hud._card_panel.visible:
		hud._on_card_confirm_pressed()
		m._drain_events()
		m._refresh_hud()
	_check(hud._rotation_box.visible and hud._rotation_targets.visible and hud._rotation_toggle.visible and hud._rotation_note.visible, "解锁后当前选中修炼室立即出现目标选择、主开关与规则脚注")
	_check(hud._rotation_info.text == Loc.t("hud.rotation.info_unselected") and hud._rotation_toggle.disabled and hud._rotation_toggle.text == Loc.t("hud.rotation.choose_first"), "未选目标时显示空状态，主开关禁用并直说先选目标")
	_check(hud._rotation_target_buttons[0].text == "炼气境" and hud._rotation_target_buttons[1].text == "筑基境" and hud._rotation_target_buttons[0].disabled == false and hud._rotation_target_buttons[1].disabled == false, "解锁后提供可点的炼气境、筑基境两个目标，而非仅靠颜色表达")
	_check(hud._rotation_note.text == Loc.t("hud.rotation.note") and hud._rotation_note.text.contains("手动召回") and hud._rotation_note.text.contains("派驻") and hud._rotation_note.text.contains("保留目标"), "规则脚注说明手动召回、保留目标与派驻不参与")

	# 选境界只记下暂停的意图；再点主开关才启用并按名册立即补位。
	hud._rotation_target_buttons[0].pressed.emit()
	m._refresh_hud()
	_check(room.rotation_tier == 0 and not room.rotation_enabled and room.occupant == -1, "先点炼气境只记目标，不绕过主开关或擅自开工")
	_check(hud._rotation_target_buttons[0].text.contains("✓") and not hud._rotation_target_buttons[1].text.contains("✓"), "已选目标带文字勾记，不只靠金色区分")
	_check(hud._rotation_info.text == Loc.tf("hud.rotation.info_paused", ["炼气境"]) and not hud._rotation_toggle.disabled and hud._rotation_toggle.text == Loc.t("hud.rotation.start"), "选好目标但未开启时明确显示已暂停与可开启按钮")
	hud._rotation_toggle.pressed.emit()
	m._refresh_hud()
	_check(room.rotation_enabled and room.rotation_tier == 0 and room.occupant == first_new.index and first_new.assigned_room == room and first_new.phase == "idle", "点开启后按名册补入首位空闲炼气弟子，不误选新徒之外的弟子")
	_check(hud._rotation_info.text == Loc.tf("hud.rotation.info_active", [w.disciple_name_at(2), "炼气", "炼气境"]) and hud._rotation_toggle.text == Loc.t("hud.rotation.pause"), "在室时显示真名、当前境界、下一次目标与暂停入口")
	_check(_last_toast(m) == Loc.tf("toast.rotation_assigned", [w.disciple_name_at(2), "炼气"]) and hud._toast.visible, "实际入室事件经 Main 转成带真名与境界的可见回执")

	# 轮值中切换目标不逐出正在修炼的炼气弟子。
	hud._rotation_target_buttons[1].pressed.emit()
	m._refresh_hud()
	_check(room.rotation_enabled and room.rotation_tier == 1 and room.occupant == first_new.index and first_new.phase == "idle", "轮值中改选筑基境只更新下一目标，不逐出在室炼气弟子")
	_check(hud._rotation_info.text.contains("筑基境") and hud._rotation_target_buttons[1].text.contains("✓") and not hud._rotation_target_buttons[0].text.contains("✓"), "改选后界面立即显示筑基目标，旧目标不再标勾")
	hud._rotation_target_buttons[0].pressed.emit()
	m._refresh_hud()
	_check(room.rotation_enabled and room.rotation_tier == 0 and room.occupant == first_new.index, "切回炼气境同样保留原在室者")

	# 首名炼气弟子突破离室即换下一位，不等下一次手动操作。
	first_new.phase = "breaking"
	var changed: bool = w.skip_breakthrough(first_new.index)
	m._drain_events()
	m._refresh_hud()
	_check(changed and first_new.realm_tier == 1 and first_new.realm == "zhuji" and first_new.assigned_room == null, "首位轮值弟子真实破境结算晋入筑基并离室")
	_check(room.rotation_enabled and room.rotation_tier == 0 and room.occupant == next_new.index and next_new.assigned_room == room and next_new.phase == "idle", "同一结算中自动补入下一位空闲炼气弟子，仍朝炼气目标轮值")
	_check(hud._rotation_info.text == Loc.tf("hud.rotation.info_active", [w.disciple_name_at(next_new.index), "炼气", "炼气境"]), "界面即时刷新为下一位在室弟子的真名与境界")
	_check(_last_toast(m) == Loc.tf("toast.rotation_assigned", [w.disciple_name_at(next_new.index), "炼气"]) and hud._toast.visible, "自动换人的回执指明接班者，不误报上一位在室")
	_check(first_new.recruited and next_new.recruited, "两位轮值弟子均为在册新徒夹具")

	# 暂停/恢复都可逆，在室者不被暂停或恢复操作逐出。
	hud._rotation_toggle.pressed.emit()
	m._refresh_hud()
	_check(not room.rotation_enabled and room.rotation_tier == 0 and room.occupant == next_new.index and next_new.assigned_room == room, "点暂停只关闭自动补位，在室弟子继续保留")
	_check(hud._rotation_info.text == Loc.tf("hud.rotation.info_paused", ["炼气境"]) and hud._rotation_toggle.text == Loc.t("hud.rotation.start") and hud._rotation_target_buttons[0].text.contains("✓"), "暂停后清楚保留并显示炼气境目标，可随时续开")
	var toast_before: String = _last_toast(m)
	hud._rotation_toggle.pressed.emit()
	m._refresh_hud()
	_check(room.rotation_enabled and room.occupant == next_new.index and next_new.phase == "idle" and _last_toast(m) == toast_before, "在室时续开不会多派或重复发入室回执")
	_check(hud._rotation_info.text == Loc.tf("hud.rotation.info_active", [w.disciple_name_at(next_new.index), "炼气", "炼气境"]) and hud._rotation_toggle.text == Loc.t("hud.rotation.pause"), "续开后恢复轮值状态说明")

	# 手动召回暂停并保留目标；跨刻不偷跑，一键续开仍从合格者补起。
	hud._leave_button.pressed.emit()
	m._refresh_hud()
	_check(not room.rotation_enabled and room.rotation_tier == 0 and room.occupant == -1 and next_new.assigned_room == null and next_new.phase == "idle", "HUD 手动召回清空在室者、暂停轮值并保留炼气目标")
	_check(hud._rotation_info.text == Loc.tf("hud.rotation.info_paused", ["炼气境"]) and not hud._rotation_toggle.disabled and hud._rotation_toggle.text == Loc.t("hud.rotation.start"), "召回后界面仍显示暂停且可直接续开，无需重选境界")
	for i in range(3):
		w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(room.occupant == -1 and next_new.assigned_room == null and not room.rotation_enabled, "手动召回后暂停状态跨多个真实刻也不会自动补人")
	hud._rotation_toggle.pressed.emit()
	m._drain_events()
	m._refresh_hud()
	_check(room.rotation_enabled and room.occupant == next_new.index and next_new.assigned_room == room, "暂停后一键续开沿用保留的炼气目标并立即按名册补位")
	_check(_last_toast(m) == Loc.tf("toast.rotation_assigned", [w.disciple_name_at(next_new.index), "炼气"]), "续开重新入室同样有清晰回执")

	# 破境演出时不能手动派人或召回，但可暂停/调整轮值，面板不消失。
	next_new.phase = "breaking"
	m._refresh_hud()
	_check(not hud._building_actions.visible and hud._rotation_box.visible and hud._rotation_toggle.visible and not hud._rotation_toggle.disabled, "弟子破境演出中隐藏会冲突的手动安排/召回，却保留可操作的轮值暂停与目标控件")
	hud._rotation_toggle.pressed.emit()
	m._refresh_hud()
	_check(not room.rotation_enabled and room.rotation_tier == 0 and room.occupant == next_new.index and hud._rotation_box.visible, "破境演出中也能暂停轮值，当前弟子不被逐出且面板不消失")
	hud._rotation_toggle.pressed.emit()
	m._refresh_hud()
	_check(room.rotation_enabled and room.rotation_tier == 0 and room.occupant == next_new.index and hud._rotation_box.visible, "破境演出中也可续开，仍只标记待命不另派")
	next_new.phase = "idle"
	m._refresh_hud()
	await _test_layout(hud, tree)
	_check(hud._rotation_box.visible and room.occupant == next_new.index and room.rotation_enabled and hud._rotation_info.text == Loc.tf("hud.rotation.info_active", [w.disciple_name_at(next_new.index), "炼气", "炼气境"]), "缩放取证后仍选中同一室，轮值状态与界面一致")
	_check(Loc.missing_keys().is_empty(), "自动轮值新增界面与回执的文案键全部本地化")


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
