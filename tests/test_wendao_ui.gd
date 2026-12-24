extends RefCounted
## 问道台真实 Main + SimWorld + HUD 集成回归；仅操作隔离测试存档路径。

const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")

const TEST_DIR := "res://_tmp/m2_test_wendao_ui"
const SETTINGS_PATH := "res://_tmp/m2_test_wendao_ui_settings.json"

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
	_check(m.start_new_game(false), "问道集成从真实新开局启动")
	var w = m.world
	var hud = m.hud
	m.set_process(false)
	hud.reset_transient_state()
	await tree.process_frame
	await tree.process_frame
	_check(hud._tool_buttons.size() == 9 and hud._tool_buttons.has("wendaotai") and not hud._tool_buttons[Defs.TIANGONG_KIND].visible and not hud._tool_buttons[Defs.QINGYA_PLOT_KIND].visible and hud._tool_buttons["belt"].visible, "初始九工具仅显示已解锁项，隐藏问道及五行三工具，聚灵阵未被漏判")
	_check(not hud._tool_buttons["wendaotai"].visible and not w.can_build(Defs.WENDAO_KIND), "二次筑基前问道台工具隐藏且域层拒绝建造")
	_check(w.casket_count() == 6 and w.place_building(Defs.WENDAO_KIND, Vector2i(30, 22)) == null and w.casket_count() == 6 and w.wendao_building() == null, "未解锁时落台不生效也不扣凡阶营造匣")

	# 真实修炼室与 HUD 指派把第二位弟子推到筑基，再自然结算发卡。
	var first = w.disciples[0]
	var second = w.disciples[1]
	first.realm_tier = 1
	first.realm = "zhuji"
	w.sect_first_breakthrough_done = true
	m._refresh_hud()
	_check(not hud._tool_buttons["wendaotai"].visible and w.stats["second_breakthroughs"] == 0, "首位弟子筑基本身不解锁问道台")
	m._handle_key(_key(KEY_4))
	_check(m.tool_id == "xiulian", "按 4 选择修炼室")
	m._on_left_click_tile(Vector2i(28, 24))
	var room = w.building_at(Vector2i(28, 24))
	_check(room != null and room.kind == "xiulian" and m.selected == room and w.casket_count() == 5, "通过真实地图点击落成修炼室并耗一枚营造匣")
	m._on_hud_assign(1)
	m._refresh_hud()
	_check(room.occupant == 1 and second.assigned_room == room, "从 HUD 把第二位弟子指引入室")
	second.cultivation = 90
	second.buffer_level = 1
	second.progress_ticks = Defs.days_to_ticks(Defs.SERVE_PERIOD_DAYS) - 1
	second.phase = "serving"
	room.input_buf["zhuji_dan"] = 1
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(second.phase == "breaking" and int(w.stats["second_breakthroughs"]) == 0, "第二位弟子真实服丹后进入破境演出，此时尚未发奖")
	hud._on_banner_pressed()
	m._drain_events()
	m._refresh_hud()
	_check(second.realm_tier == 1 and second.realm == "zhuji" and w.stats["second_breakthroughs"] == 1 and w.wendao_unlocked(), "破境结算后第二位弟子筑基并开启测灵招募资格")
	_check(w.casket_count() == 5 and w.zhuji_stock == 1, "解锁问道台不额外赠匣也不赠丹：原有创派筑基丹仍在")
	_check(hud._tool_buttons["wendaotai"].visible and w.can_build(Defs.WENDAO_KIND), "二破后底部真实工具按钮出现问道台")
	_check(w.pending_cards.size() == 1 and str(w.pending_cards[0]["type"]) == "second_breakthrough", "二次筑基只发一张双璧问道卡")
	var expected_body: String = "\n".join([Loc.t("card.second.line.honor"), Loc.t("card.second.line.wendao"), Loc.t("card.second.line.guide"), Loc.t("card.second.lore")])
	_check(hud._card_panel.visible and hud._card_title.text == Loc.t("card.second.title") and hud._card_title.text == "双璧同辉，问道台开启", "二破卡标题、术语与奖励同屏准确呈现")
	_check(hud._card_body.text == expected_body and expected_body.contains("建筑解锁：问道台") and expected_body.contains("30 天") and expected_body.contains("凡阶营造匣×1") and expected_body.contains("拆除返还营造匣×1") and expected_body.length() < 180, "二破卡四行说明测灵周期、入门名额、营造匣消耗、寄存定向与整座拆除返还")
	hud._on_card_confirm_pressed()
	m._drain_events()
	m._refresh_hud()
	_check(w.pending_cards.is_empty() and not hud._card_panel.visible and w.stats["second_breakthroughs"] == 1, "确认双璧卡后不丢弃问道资格也不重发荣誉")
	hud._on_codex_pressed()
	_check(hud.is_codex_open() and hud._codex_seal.visible and hud._codex_seal.text == "双璧" and hud._codex_body.text.contains(Loc.t("hud.codex.honor.title")) and hud._codex_body.text.contains(Loc.t("hud.codex.honor.lore")), "二破后宗门志的既有双璧印与荣誉条目仍可查阅，原两名弟子档案保留")
	hud.close_codex()

	# 补齐既有十一段手札的历史统计，使界面走到真正新增的第 11、12 段。
	first.realm_tier = 2
	first.realm = "jindan"
	for key in ["qi_belt_flow", "lingye", "qingya_cao", "juqi_dan", "room_assigned", "cultivation_peak", "zhuji_dan_crafted", "peiyuan_dan_crafted"]:
		w.stats[key] = maxi(1, int(w.stats.get(key, 0)))
	w.vein_awake = true
	w.vein_progress = Defs.VEIN_GOAL
	w.stats["peiyuan_dan_consumed"] = 12
	w.stats["ningjin_dan_crafted"] = 1
	w.stats["jindan_breakthroughs"] = 1
	w._sync_guides()
	m._refresh_hud()
	_check(str(w.current_guide().get("id", "")) == "wendao_built" and hud._guide_goal_id == "wendao_built", "原有手札完结后进入问道新目标“落成问道台”")
	_check(hud._guide_title.text == Loc.tf("guide.title_line", [Loc.t("guide.wendao_built.title")]) and hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]) and hud._hint_label.text == Loc.t("guide.wendao_built.desc"), "落成目标从 0/1 起步并显示按 6 落台的指南")
	_check(hud._hint_label.text.contains("2×2") and hud._hint_label.text.contains("凡阶营造匣×1") and hud._hint_label.text.contains("第一位候补"), "落台提示准确写出两乘两占格、耗匣与即时测灵")

	# 真实键盘选择并落台；右侧成为唯一的问道面板。
	m._handle_key(_key(KEY_6))
	_check(m.tool_id == Defs.WENDAO_KIND and m.selected == null, "按 6 选择问道台营造工具")
	m._on_left_click_tile(Vector2i(30, 22))
	var terrace = w.wendao_building()
	_check(terrace != null and terrace.kind == Defs.WENDAO_KIND and m.selected == terrace and m.tool_id == "", "地图点击落成问道台、自动选中并退出营造工具")
	m._refresh_hud()
	_check(w.casket_count() == 4 and int(w.stats["wendao_built"]) == 1 and hud._toast.text == Loc.t("toast.wendao_built"), "落台真实消耗一枚营造匣并显示带候补结果的落成提示")
	_check(not hud._tool_buttons["wendaotai"].visible and not w.can_build(Defs.WENDAO_KIND) and w.place_building(Defs.WENDAO_KIND, Vector2i(34, 22)) == null and w.casket_count() == 4, "已有问道台时工具不再提供且域层拒绝第二座、不重复耗匣")
	_check(hud._sel_panel.visible and hud._wendao_box.visible and hud._wendao_box.is_visible_in_tree(), "选中问道台显示专属测灵面板")
	_check(str(w.current_guide().get("id", "")) == "wendao_recruited" and hud._guide_goal_id == "wendao_recruited" and hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]), "落台即完成第一段并推进到“结缘首位新弟子”0/1")

	var candidate_name: String = w.wendao_candidate_name()
	var candidate_root_id: String = w.wendao_candidate_root()
	var candidate_root: String = Defs.root_name(candidate_root_id)
	var candidate_cult: int = int(w.wendao_candidate.get("cultivation", -1))
	_check(not w.wendao_candidate.is_empty() and Defs.WENDAO_ROOTS.has(candidate_root_id) and candidate_name != "" and candidate_cult >= 0 and candidate_cult <= 30, "落成当刻生成一位候补：五灵根之一，入门修为在零至三十")
	var expected_candidate: String = Loc.tf("hud.wendao.candidate_name", [candidate_name]) + "\n" + Loc.tf("hud.wendao.candidate_detail", [candidate_root, candidate_cult, Defs.WENDAO_CULTIVATION_MAX])
	_check(hud._wendao_candidate_label.text == expected_candidate and hud._wendao_candidate_label.text.contains(candidate_name) and hud._wendao_candidate_label.text.contains(candidate_root), "右栏显示真实候补姓名、灵根和入门修为")
	_check(not hud._recruit_button.disabled and hud._recruit_button.text == "招收入门" and hud._recruit_button.tooltip_text == "", "炼气名额有余时招收入门按钮可用")
	_check(hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [0, 4]) and hud._wendao_target_label.text == Loc.t("hud.wendao.target_empty") and hud._wendao_note.text == Loc.t("hud.wendao.note"), "无灵石时寄存零枚、显示先寄存再引荐，并常显一经寄出不可更改规则")
	var root_names: Array = ["metal", "wood", "water", "fire", "earth"]
	var all_disabled: bool = true
	var roots_localized: bool = true
	for rid in root_names:
		var rb: Button = hud._wendao_target_buttons[str(rid)]
		all_disabled = all_disabled and rb.visible and rb.disabled and rb.tooltip_text == Loc.t("hud.wendao.tip.no_stones")
		roots_localized = roots_localized and rb.text == Loc.t(["金灵根", "木灵根", "水灵根", "火灵根", "土灵根"][root_names.find(rid)])
	_check(hud._wendao_target_buttons.size() == 5 and all_disabled and roots_localized, "五个灵根按钮按金木水火土本地化，无灵石时全部禁用并解释先引荐灵石")
	_check(hud._status_label.text == Loc.t("hud.desc.wendao_candidate") and hud._detail_label.text.contains(Loc.tf("hud.desc.wendao_next", [30])) and hud._detail_label.text.contains(Loc.tf("hud.desc.wendao_capacity", [0, 8])) and hud._detail_label.text.contains(Loc.tf("hud.desc.wendao_rule", [30])), "机器详情给出下一轮三十天、炼气名额零比八和周期规则")
	_check(hud._advice_label.text == Loc.tf("hud.advice.wendao_candidate", [candidate_name, candidate_root, 0, 8]) and hud._hint_label.text == Loc.tf("hint.wendao_candidate", [candidate_name, candidate_root, candidate_cult, 30]), "顾问与手札动态点名同一位候补、灵根、修为及可用炼气名额")
	_check(hud._disciple_labels.size() == 2 and w.disciples.size() == 2, "候补在招收入门前不进入名册、不占名额")

	# 先验证整座拆除退款与重建提醒，再以同一路径重建。
	_check(m._demolish_single_tile(Vector2i(30, 22)) and m.selected == null and w.wendao_building() == null and w.casket_count() == 5, "退格拆整座问道台一次返还凡阶营造匣一枚并清空选中")
	m._refresh_hud()
	_check(hud._toast.text == Loc.t("toast.wendao_demolished") and not hud._wendao_box.visible and hud._tool_buttons["wendaotai"].visible and int(w.stats["wendao_built"]) == 1, "拆除后提示退款、隐藏专属面板并恢复可重建工具，历史建成次数不回收")
	_check(w.current_guide().get("id", "") == "wendao_recruited" and hud._hint_label.text == Loc.t("hint.wendao_rebuild") and hud._hint_label.text.contains("按 6"), "拆台后未结缘目标保留，主提示改为按 6 重建才能继续招募")
	m._handle_key(_key(KEY_6))
	m._on_left_click_tile(Vector2i(30, 22))
	terrace = w.wendao_building()
	m._refresh_hud()
	_check(terrace != null and m.selected == terrace and w.casket_count() == 4 and int(w.stats["wendao_built"]) == 2 and not w.wendao_candidate.is_empty(), "重建耗一枚匣、累计建成两次，并立即测得新的第一位候补")
	candidate_name = w.wendao_candidate_name()
	candidate_root_id = w.wendao_candidate_root()
	candidate_root = Defs.root_name(candidate_root_id)
	candidate_cult = int(w.wendao_candidate.get("cultivation", -1))
	_check(hud._recruit_button.text == "招收入门" and not hud._recruit_button.disabled and hud._hint_label.text == Loc.tf("hint.wendao_candidate", [candidate_name, candidate_root, candidate_cult, 30]), "重建后按钮与手札即时反映新候补")

	# 真实点击「招收入门」信号进入 Main，再进入模拟域。
	var first_candidate: Dictionary = w.wendao_candidate.duplicate(true)
	hud._recruit_button.pressed.emit()
	_check(w.disciples.size() == 3 and int(w.stats["wendao_recruited"]) == 1 and w.wendao_candidate.is_empty(), "按下招收按钮后名册真实新增第三人，候补位清空且只计次一次")
	var newcomer = w.disciples[2]
	_check(newcomer.recruited and newcomer.realm_tier == 0 and newcomer.realm == "lianqi" and newcomer.spirit_root == str(first_candidate["spirit_root"]) and newcomer.profile_id == str(first_candidate["profile_id"]) and newcomer.cultivation == int(first_candidate["cultivation"]) and newcomer.assigned_room == null, "新弟子身份、灵根、修为与测灵结果一致，自炼气起步且未占用修炼室")
	_check(w.disciple_name_at(2) == candidate_name and w.disciple_root_at(2) == candidate_root, "名册按新弟子的真实档案显示姓名与灵根")
	_check(hud._toast.text == Loc.tf("toast.wendao_recruited", [candidate_name, candidate_root]) and hud._toast.text.contains("自炼气起步"), "招收成功提示新徒姓名、灵根与炼气起点")
	_check(hud._disciple_labels.size() == 3 and hud._disciple_labels[2].visible and hud._disciple_labels[2].text.contains(candidate_name) and hud._disciple_labels[2].text.contains(Defs.root_name(candidate_root_id)), "左侧名册即时增加新徒条目")
	m.selected = room
	m._refresh_hud()
	var candidate_choice: String = Loc.tf("hud.disciple.identity", [candidate_name, candidate_root, Defs.realm_name("lianqi"), Loc.t("hud.disciple.state.idle")])
	_check(hud._assign_buttons.size() == 3 and hud._assign_buttons[2].text == Loc.tf("hud.assign_button", [candidate_choice]) and not hud._assign_buttons[2].disabled and hud._assign_buttons[2].visible, "修炼室新出现的第三枚指派按钮即时显示新徒真名、灵根、境界与待命状态并可安排入驻")
	m.selected = terrace
	m._refresh_hud()
	_check(hud._wendao_candidate_label.text.contains(Loc.t("hud.wendao.candidate_none")) and hud._recruit_button.disabled and hud._recruit_button.text == "招收入门" and hud._recruit_button.tooltip_text == Loc.t("hud.wendao.tip.no_candidate"), "招收后候补等待下一轮，按钮禁用并解释当前无候补")
	_check(hud._status_label.text == Loc.t("hud.desc.wendao_waiting") and hud._advice_label.text == Loc.t("hud.advice.wendao_needs_stones") and hud._detail_label.text.contains(Loc.tf("hud.desc.wendao_capacity", [1, 8])), "空候补时显示暂候测灵、已有一名炼气弟子，并引导先炼灵石")
	_check(w.current_guide().get("id", "") == "lingpu_built" and hud._guide_goal_id == "lingpu_built" and hud._hint_label.text == Loc.t("hint.lingpu_built"), "首位新徒入门后手札接续五行首目标，并提示建灵圃")
	_check(int(w.stats["wendao_recruited"]) == 1 and w.disciples.size() == 3 and hud._recruit_button.disabled, "重复触发禁用招收不会复制弟子或重复计次")
	hud._on_codex_pressed()
	hud._on_codex_tab_pressed("disciples")
	var expected_new_head: String = Loc.tf("hud.codex.disciple.head", [candidate_name, candidate_root, Defs.realm_name("lianqi")])
	_check(hud._codex_body.text.count("\n\n") >= 3 and hud._codex_body.text.contains(expected_new_head) and hud._codex_body.text.contains(Loc.t("hud.codex.disciple.idle")) and hud._codex_seal.visible, "弟子志真实记录新徒的姓名、灵根、炼气境界、待命状态，并保留双璧印")
	hud.close_codex()

	# 寄存灵石到账后，五种定向按钮解锁；真实点击火灵根只耗一枚。
	w.wendao_stones = 1
	m._refresh_hud()
	_check(hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [1, 4]) and hud._wendao_target_label.text == Loc.t("hud.wendao.target_ready"), "寄存一枚灵石后显示可择一种灵根，耗一枚")
	var all_ready: bool = true
	for rid in root_names:
		var ready_btn: Button = hud._wendao_target_buttons[str(rid)]
		all_ready = all_ready and not ready_btn.disabled and ready_btn.modulate == Color(1.0, 1.0, 1.0) and ready_btn.tooltip_text == Loc.tf("hud.wendao.tip.target_set", [Defs.root_name(str(rid))]) and ready_btn.tooltip_text.contains("×1")
	_check(all_ready, "五灵根按钮全部启用，逐枚提示耗一枚寄存灵石使下一轮必得该灵根")
	_check(hud._advice_label.text == Loc.tf("hud.advice.wendao_target_ready", [1, 1]), "问道顾问说明已有寄存灵石可定向并提示余下保留")
	hud._wendao_target_buttons["fire"].pressed.emit()
	_check(w.wendao_stones == 0 and w.wendao_guaranteed_root == "fire" and int(w.stats["wendao_targets_set"]) == 1 and hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [0, 4]), "点击火灵根后寄存扣一枚，域层锁定火属性保底并计次")
	_check(hud._toast.text == Loc.tf("toast.wendao_target_set", ["火灵根"]) and hud._wendao_target_label.text == Loc.tf("hud.wendao.target_locked", ["火灵根"]) and hud._advice_label.text == Loc.tf("hud.advice.wendao_target_active", ["火灵根"]), "定向后提示、金色锁定标题与顾问说明一致指向下一轮必得火灵根")
	var locked_ui: bool = true
	for rid in root_names:
		var locked_btn: Button = hud._wendao_target_buttons[str(rid)]
		locked_ui = locked_ui and locked_btn.disabled
		if str(rid) == "fire":
			locked_ui = locked_ui and locked_btn.modulate == Color(1.0, 0.86, 0.55) and locked_btn.tooltip_text == Loc.t("hud.wendao.tip.target_current")
		else:
			locked_ui = locked_ui and locked_btn.modulate == Color(1.0, 1.0, 1.0) and locked_btn.tooltip_text == Loc.t("hud.wendao.tip.target_locked")
	_check(locked_ui, "仅当前火灵根金色标记；其余四根禁用并说明本轮锁定，不可改选")
	var toast_before: String = hud._toast.text
	hud._wendao_target_buttons["water"].pressed.emit()
	_check(w.wendao_stones == 0 and w.wendao_guaranteed_root == "fire" and int(w.stats["wendao_targets_set"]) == 1 and hud._toast.text == toast_before, "锁定期误触其他灵根信号也不会改选、退款或重复计次")

	# 真实走满三十天：候补按寄存时的定向出现；再招一人后继续循环至满员。
	var ticks: int = 0
	while w.wendao_candidate.is_empty() and ticks < Defs.wendao_period_ticks():
		w.step_tick()
		ticks += 1
	m._drain_events()
	m._refresh_hud()
	_check(ticks == Defs.wendao_period_ticks() and not w.wendao_candidate.is_empty() and w.wendao_candidate_root() == "fire" and w.wendao_guaranteed_root == "" and w.wendao_stones == 0, "寄存定向在满三十天的下一轮兑现为火灵根，保底清空而寄存不再扣")
	candidate_name = w.wendao_candidate_name()
	candidate_root = Defs.root_name(w.wendao_candidate_root())
	candidate_cult = int(w.wendao_candidate.get("cultivation", 0))
	_check(hud._wendao_candidate_label.text.contains(candidate_name) and hud._wendao_candidate_label.text.contains("火灵根") and hud._advice_label.text == Loc.tf("hud.advice.wendao_candidate", [candidate_name, "火灵根", 1, 8]) and hud._wendao_target_label.text == Loc.t("hud.wendao.target_empty"), "兑现后右栏显示火灵根新候补、一名炼气弟子在册，定向栏回到尚未定向")
	hud._recruit_button.pressed.emit()
	_check(w.disciples.size() == 4 and w.disciples[3].spirit_root == "fire" and w.disciples[3].profile_id != newcomer.profile_id and int(w.stats["wendao_recruited"]) == 2 and w.disciple_count_at_tier(0) == 2, "第二位新徒必为火灵根且身份不重复，名册与炼气在册数真实增长")

	var recruit_checks_ok: bool = true
	var profiles: Array = []
	for d in w.disciples:
		if d.recruited:
			profiles.append(d.profile_id)
	var safety: int = 0
	while w.disciple_count_at_tier(0) < w.disciple_capacity_for_tier(0) and safety < 12:
		var waited: int = 0
		while w.wendao_candidate.is_empty() and waited < Defs.wendao_period_ticks():
			w.step_tick()
			waited += 1
		if w.wendao_candidate.is_empty():
			break
		var before_size: int = w.disciples.size()
		var before_recruits: int = int(w.stats["wendao_recruited"])
		var expected_pid: String = str(w.wendao_candidate.get("profile_id", ""))
		var expected_root: String = w.wendao_candidate_root()
		var expected_cult: int = int(w.wendao_candidate.get("cultivation", -1))
		var expected_name: String = w.wendao_candidate_name()
		hud._recruit_button.pressed.emit()
		var added = w.disciples[before_size] if w.disciples.size() > before_size else null
		recruit_checks_ok = recruit_checks_ok and added != null and added.recruited and added.realm_tier == 0 and added.realm == "lianqi" and added.profile_id == expected_pid and added.spirit_root == expected_root and added.cultivation == expected_cult and added.assigned_room == null and Defs.WENDAO_ROOTS.has(expected_root) and expected_cult >= 0 and expected_cult <= 30 and int(w.stats["wendao_recruited"]) == before_recruits + 1 and w.wendao_candidate.is_empty() and hud._toast.text == Loc.tf("toast.wendao_recruited", [expected_name, Defs.root_name(expected_root)]) and hud._recruit_button.disabled
		safety += 1
	var seen_profiles: Dictionary = {}
	for i in range(2, w.disciples.size()):
		seen_profiles[str(w.disciples[i].profile_id)] = true
	_check(recruit_checks_ok and safety == 6 and w.disciple_count_at_tier(0) == 8 and w.disciple_count_at_tier(0) == w.disciple_capacity_for_tier(0) and w.disciples.size() == 10 and int(w.stats["wendao_recruited"]) == 8, "后续六轮均经真实招收按钮入门：八名新徒全为炼气、零至三十修为，原两位高阶仍在，满员八比八")
	_check(seen_profiles.size() == 8 and profile_checks_unique(seen_profiles, w), "八位新徒身份全部唯一，原两位弟子的名册不被替换")

	ticks = 0
	while w.wendao_candidate.is_empty() and ticks < Defs.wendao_period_ticks():
		w.step_tick()
		ticks += 1
	m._drain_events()
	m._refresh_hud()
	candidate_name = w.wendao_candidate_name()
	candidate_root = Defs.root_name(w.wendao_candidate_root())
	candidate_cult = int(w.wendao_candidate.get("cultivation", 0))
	_check(w.disciple_count_at_tier(0) == 8 and not w.wendao_candidate.is_empty() and hud._status_label.text == Loc.t("hud.desc.wendao_full") and hud._recruit_button.disabled and hud._recruit_button.text == Loc.t("hud.wendao.recruit") + Loc.t("hud.wendao.full_mark") and hud._recruit_button.tooltip_text == Loc.t("hud.wendao.tip.full"), "名额八满时仍有新候补正常更新，但招收按钮标为名额已满、禁用并说明先让炼气弟子筑基")
	_check(hud._advice_label.text == Loc.tf("hud.advice.wendao_full", [8, 8]) and hud._detail_label.text.contains(Loc.tf("hud.desc.wendao_capacity", [8, 8])), "满员时右侧详情和顾问一致说明八名炼气占满八席，不谎报缺料")
	hud._on_recruit_pressed()
	_check(w.disciples.size() == 10 and int(w.stats["wendao_recruited"]) == 8 and not w.wendao_candidate.is_empty(), "满员误触招收不增加第九名炼气弟子、不清空原候补")
	_check(w.current_guide().get("id", "") == "lingpu_built" and hud._hint_label.text == Loc.t("hint.lingpu_built") and w.disciples.size() == 10, "满员与招募都不跳过后续灵圃目标，仍可继续扩建产线")
	m.selected = room
	m._refresh_hud()
	var all_assign_named: bool = hud._assign_buttons.size() == 10 and hud._assign_buttons[0].disabled and not hud._assign_buttons[1].disabled
	for i in range(2, w.disciples.size()):
		var named_button: Button = hud._assign_buttons[i]
		var named_choice: String = Loc.tf("hud.disciple.identity", [w.disciple_name_at(i), w.disciple_root_at(i), Defs.realm_name(str(w.disciples[i].realm)), Loc.t("hud.disciple.state.idle")])
		all_assign_named = all_assign_named and named_button.visible and not named_button.disabled and named_button.text == Loc.tf("hud.assign_button", [named_choice])
	_check(all_assign_named, "满员后修炼室十枚指派按钮全部按真实名册显示姓名与可安排状态，不残留序号或漏刷新")
	m.selected = terrace
	m._refresh_hud()

	# 五种缩放下的真实容器边界，含两列灵根按钮与滚动区的右缘。
	var default_scale: float = hud.ui_scale_factor()
	for scale_percent in [75, 90, 100, 110, 125]:
		hud.set_ui_scale(float(scale_percent) / 100.0 * 0.8)
		await tree.process_frame
		await tree.process_frame
		var root_rect: Rect2 = hud._root.get_global_rect()
		var scroll_rect: Rect2 = hud._sel_scroll.get_global_rect()
		var panel_min: Vector2 = hud._sel_panel.get_combined_minimum_size()
		var toolbar_top: float = hud._toolbar.get_global_rect().position.y
		_check(panel_min.x <= hud._sel_scroll.size.x + 0.5 and hud._sel_panel.get_global_rect().end.x <= root_rect.end.x + 0.5 and scroll_rect.end.x <= root_rect.end.x + 0.5 and scroll_rect.end.y <= toolbar_top + 0.5, "%d%% 界面把问道面板约束在右侧视口与底栏之间，无横向溢出" % scale_percent)
		var buttons_inside: bool = true
		var buttons_sized: bool = true
		for rid in root_names:
			var rb: Button = hud._wendao_target_buttons[str(rid)]
			buttons_inside = buttons_inside and rb.is_visible_in_tree() and rb.get_global_rect().end.x <= scroll_rect.end.x + 0.5 and rb.get_global_rect().end.x <= root_rect.end.x + 0.5
			buttons_sized = buttons_sized and rb.get_global_rect().size.x >= 32.0 * hud.ui_scale_factor() and rb.get_global_rect().size.y >= 24.0 * hud.ui_scale_factor() - 0.5
		_check(buttons_inside and hud._wendao_box.is_visible_in_tree() and hud._sel_panel.get_global_rect().end.x <= scroll_rect.end.x + hud._sel_scroll.scroll_horizontal + 1.0, "%d%% 界面完整容纳五灵根按钮与候补面板，按钮可点宽度不缩成不可读细条" % scale_percent)
		_check(buttons_sized, "%d%% 界面两列灵根按钮仍保持可用触控尺寸" % scale_percent)
	hud.set_ui_scale(default_scale)
	await tree.process_frame
	await tree.process_frame

	# 最终整座拆走：无台时真实工具回归、原数据保留，旧双璧与已招弟子不回滚。
	m._refresh_hud()
	_check(m._demolish_single_tile(Vector2i(31, 23)) and w.wendao_building() == null and w.casket_count() == 5 and w.disciples.size() == 10 and w.wendao_stones == 0, "点占地内任一格均可整座拆台，返还一枚营造匣而不清空灵石或弟子")
	m._refresh_hud()
	_check(w.disciple_count_at_tier(0) == 8 and int(w.stats["wendao_targets_set"]) == 1 and int(w.stats["wendao_recruited"]) == 8 and hud._toast.text == Loc.t("toast.wendao_demolished"), "拆台后既成弟子、寄存记录与荣誉统计均保留，只停止后续测灵")
	_check(hud._tool_buttons["wendaotai"].visible and w.can_build(Defs.WENDAO_KIND) and hud._hint_label.text == Loc.t("hint.lingpu_built") and not hud._wendao_box.visible, "拆台后工具再次可选，手札保留未完成的灵圃目标，问道面板隐藏")
	m.set_process(true)


func profile_checks_unique(seen_profiles: Dictionary, w) -> bool:
	for i in range(w.disciples.size()):
		var d = w.disciples[i]
		if i < 2:
			if d.recruited or d.profile_id != str(Defs.DISCIPLE_DEFS[i]["id"]):
				return false
		else:
			if not d.recruited or not seen_profiles.has(str(d.profile_id)) or str(d.profile_id) == "qinglan" or str(d.profile_id) == "yanzhou":
				return false
	return true
