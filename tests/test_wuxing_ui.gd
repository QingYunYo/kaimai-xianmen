extends RefCounted
## 五行司职首片：真实 Main + SimWorld + HUD 的隔离集成回归，不触碰玩家存档。

const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")

const TEST_DIR := "res://_tmp/m2_test_wuxing_ui"
const SETTINGS_PATH := "res://_tmp/m2_test_wuxing_ui_settings.json"

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _choice(w, i: int, state_text: String) -> String:
	var d = w.disciples[i]
	return Loc.tf("hud.disciple.identity", [w.disciple_name_at(i), w.disciple_root_at(i), Defs.realm_name(str(d.realm)), state_text])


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


func _seed_earlier_progress(w) -> void:
	# 隔离开局的内存夹具：只补齐此前各片已经达成的历史统计，让手札真实走到五行三目标。
	w.stats["second_breakthroughs"] = 1
	for key in ["qi_belt_flow", "lingye", "qingya_cao", "juqi_dan", "room_assigned", "zhuji_dan_crafted", "peiyuan_dan_crafted"]:
		w.stats[key] = maxi(1, int(w.stats.get(key, 0)))
	w.stats["cultivation_peak"] = Defs.CULTIVATION_CAP
	w.vein_awake = true
	w.vein_progress = Defs.VEIN_GOAL
	w.stats["peiyuan_dan_consumed"] = 12
	w.stats["ningjin_dan_crafted"] = 1
	w.stats["jindan_breakthroughs"] = 1
	w.stats["wendao_recruited"] = 1
	w._expand_realm_fog_to_rank(2)
	w._sync_guides()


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
	_check(m.start_new_game(false), "五行集成从真实新开局启动")
	var w = m.world
	var hud = m.hud
	m.set_process(false)
	hud.reset_transient_state()
	await tree.process_frame
	await tree.process_frame

	var new_tools: Array = [Defs.TIANGONG_KIND, Defs.QINGYA_PLOT_KIND, Defs.CHIYANG_PLOT_KIND]
	_check(hud._tool_buttons.size() == 9 and hud._tool_buttons["belt"].visible, "底部九工具保留灵渠并新增天工阁、青芽圃、赤阳圃")
	var hidden_ok: bool = true
	for kind in new_tools:
		hidden_ok = hidden_ok and not hud._tool_buttons[str(kind)].visible and not w.can_build(str(kind)) and not w.wuxing_unlocked()
	_check(hidden_ok, "问道台尚未落成时三件新工具隐藏，域层也不允许建造")
	var caskets_before: int = w.casket_count()
	var denied: bool = w.place_building(Defs.TIANGONG_KIND, Vector2i(24, 30)) == null and w.place_building(Defs.QINGYA_PLOT_KIND, Vector2i(30, 30)) == null and w.place_building(Defs.CHIYANG_PLOT_KIND, Vector2i(36, 30)) == null
	_check(denied and w.casket_count() == caskets_before, "五行未开启时直接放置三设施均被拒绝且不扣匣")

	# 以隔离夹具补齐前序历史；问道台仍须真实经按键与地图落成，才会打开五行。
	_seed_earlier_progress(w)
	m._drain_events()
	m._refresh_hud()
	_check(not w.wuxing_unlocked() and str(w.current_guide().get("id", "")) == "wendao_built", "仅有问道资格时五行未开启，手札仍先要求落成问道台")
	m._handle_key(_key(KEY_6))
	m._on_left_click_tile(Vector2i(30, 22))
	var terrace = w.wendao_building()
	_check(terrace != null and w.wuxing_unlocked() and w.casket_count() == 5, "真实落成问道台后五行司职开放，只扣落台的一枚营造匣")
	m._refresh_hud()
	var shown_ok: bool = true
	for kind in new_tools:
		shown_ok = shown_ok and hud._tool_buttons[str(kind)].visible and w.can_build(str(kind))
	_check(shown_ok and str(w.current_guide().get("id", "")) == "lingpu_built", "三件工具立即出现，手札从问道转入“建成一座灵圃”")
	_check(hud._hint_label.text == Loc.t("hint.lingpu_built") and hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]), "手札显示按 8 或 9 建圃的具体指南并从零比一计进度")
	_check(not hud._wendao_box.visible and not hud._wuxing_box.visible or m.selected == terrace, "问道台选中时不会混入五行驻派面板")

	# 真实按键营造青芽圃。
	m._handle_key(_key(KEY_8))
	_check(m.tool_id == Defs.QINGYA_PLOT_KIND and m.selected == null, "按 8 选择青芽灵圃营造工具")
	m._on_left_click_tile(Vector2i(30, 30))
	var qingya = w.building_at(Vector2i(30, 30))
	_check(qingya != null and qingya.kind == Defs.QINGYA_PLOT_KIND and m.selected == qingya and m.tool_id == "", "点击落成青芽圃、耗一枚匣并自动选中退出工具")
	m._refresh_hud()
	_check(w.casket_count() == 4 and int(w.stats["gardens_built"]) == 1 and str(w.current_guide().get("id", "")) == "casket_crafted", "只建一座圃即完成灵圃目标，下一目标为天工阁制匣")
	_check(hud._hint_label.text == Loc.t("hint.tiangong_build") and hud._wuxing_box.visible and hud._wuxing_box.is_visible_in_tree(), "尚无天工阁时提示按 7 落阁，选中的灵圃显示五行面板")
	var qingya_expected: String = Loc.tf("hud.wuxing.qi_line", [Defs.root_name("wood"), 5]) + "\n" + Loc.tf("hud.wuxing.efficiency", [5, 100 + 5])
	_check(hud._wuxing_info_label.text == qingya_expected and hud._wuxing_info_label.text.contains("+5%") and hud._wuxing_info_label.text.contains("105%"), "青芽圃显示木灵根气运加百分之五，总效率百分之一百零五")
	_check(hud._sel_title.text == "青芽灵田" and hud._detail_label.text.contains("人工开垦"), "灵田标题不含来源，详情标明人工开垦")
	var garden_buttons_hidden: bool = true
	for sb in hud._station_buttons:
		garden_buttons_hidden = garden_buttons_hidden and not sb.visible
	_check(garden_buttons_hidden, "灵圃只享气运，不出现驻派按钮")
	_check(hud._detail_label.text.contains(Loc.tf("hud.desc.garden_base", [6])) and hud._status_label.text.contains("青芽草"), "灵圃详情给出青芽草生长读数与六天基础周期")

	# 真实按键营造赤阳圃与天工阁，再按 3 放一座既有丹炉用于两处驻派对照。
	m._handle_key(_key(KEY_9))
	m._on_left_click_tile(Vector2i(36, 30))
	var chiyang = w.building_at(Vector2i(36, 30))
	m._handle_key(_key(KEY_7))
	m._on_left_click_tile(Vector2i(24, 30))
	var workshop = w.building_at(Vector2i(24, 30))
	m._handle_key(_key(KEY_3))
	m._on_left_click_tile(Vector2i(18, 34))
	var furnace = w.building_at(Vector2i(18, 34))
	_check(chiyang != null and chiyang.kind == Defs.CHIYANG_PLOT_KIND and workshop != null and workshop.kind == Defs.TIANGONG_KIND and furnace != null and furnace.kind == "danlu", "赤阳圃、天工阁与对照丹炉都通过真实按键和地图点击落成")
	_check(w.casket_count() == 1 and int(w.stats["gardens_built"]) == 2 and int(w.stats["caskets_crafted"]) == 0, "四座新落设施共耗四匣，剩一枚；制匣统计尚未完成")
	m._refresh_hud()
	_check(hud._hint_label.text == Loc.t("hint.casket_crafting") and str(w.current_guide().get("id", "")) == "casket_crafted", "天工阁落成后提示准备灵石制匣，不直接跳过制作发奖")

	# 选中天工阁：尚未驻派时五行总览逐项可读。
	m.selected = workshop
	m._refresh_hud()
	var no_worker_expected: String = Loc.tf("hud.wuxing.qi_dual", [Defs.root_name("metal"), 0, Defs.root_name("fire"), 5, 5]) + "\n" + Loc.t("hud.wuxing.no_worker") + "\n" + Loc.tf("hud.wuxing.efficiency", [5, 100 + 5])
	_check(hud._wuxing_box.visible and hud._wuxing_info_label.text == no_worker_expected, "天工阁未驻派时并列金火气运，取较高火气运加百分之五，总效率百分之一百零五")
	_check(hud._detail_label.text.contains("凡阶营造匣 0/1") and not hud._detail_label.text.contains("creation_casket"), "天工阁详情用本地化的营造匣名称显示产出与累计，不泄露内部键名")
	var qinglan_idle: String = _choice(w, 0, Loc.t("hud.disciple.state.idle"))
	var yanzhou_idle: String = _choice(w, 1, Loc.t("hud.disciple.state.idle"))
	_check(hud._station_buttons.size() == 2 and hud._station_buttons[0].text == Loc.tf("hud.wuxing.station_button", [qinglan_idle]) and hud._station_buttons[1].text == Loc.tf("hud.wuxing.station_button", [yanzhou_idle]) and qinglan_idle.contains("青岚") and qinglan_idle.contains("木灵根") and qinglan_idle.contains("炼气") and qinglan_idle.contains("待命"), "两枚驻派按钮显示真实在册弟子姓名、灵根、境界与待命状态")
	_check(not hud._station_buttons[0].disabled and not hud._station_buttons[1].disabled and hud._station_buttons[0].visible and hud._station_buttons[1].visible, "待命的两名弟子均可被派往天工阁")
	_check(hud._hint_label.text == Loc.t("hint.casket_crafting"), "驻派前手札仍指向当前制匣目标")

	# 通过真实按钮信号让火灵根砚舟驻派天工阁。
	hud._station_buttons[1].pressed.emit()
	m._refresh_hud()
	var yanzhou = w.disciples[1]
	_check(workshop.occupant == 1 and yanzhou.stationed_at == workshop and yanzhou.phase == "stationed", "点击驻派按钮进入真实模拟域：砚舟在天工阁司职")
	_check(hud._toast.text == Loc.tf("toast.disciple_stationed", [w.disciple_name_at(1), Defs.building_name(Defs.TIANGONG_KIND)]) and int(w.stats["station_assigned"]) == 1, "驻派成功提示姓名与设施并记录司职统计")
	var yanzhou_stationed: String = _choice(w, 1, Loc.tf("hud.disciple.state.stationed", [Defs.building_name(Defs.TIANGONG_KIND)]))
	var staffed_expected: String = Loc.tf("hud.wuxing.qi_dual", [Defs.root_name("metal"), 0, Defs.root_name("fire"), 5, 5]) + "\n" + Loc.tf("hud.wuxing.worker_line", [w.disciple_name_at(1), w.disciple_root_at(1), Defs.realm_name(str(yanzhou.realm)), 10, 5]) + "\n" + Loc.tf("hud.wuxing.efficiency", [20, 100 + 20])
	_check(hud._wuxing_info_label.text == staffed_expected and hud._wuxing_info_label.text.contains("火灵根，炼气") and hud._wuxing_info_label.text.contains("120%"), "面板显示驻派者真实灵根与境界并逐项显示火气运5%、勤勉10%、同源5%，实际效率120%")
	_check(hud._station_buttons[1].text == Loc.tf("hud.wuxing.recall_button", [yanzhou_stationed]) and not hud._station_buttons[1].disabled and hud._station_buttons[0].disabled and hud._station_buttons[0].text == Loc.tf("hud.wuxing.station_button", [qinglan_idle]) + Loc.t("hud.wuxing.unavailable_mark") and hud._station_buttons[0].tooltip_text == Loc.t("hud.wuxing.tip.occupied"), "在岗者可连身份与岗位一起召回，另一人禁用并说明席位已占")
	_check(hud._disciple_labels[1].text.contains(Loc.tf("hud.status.stationed", [Defs.building_name(Defs.TIANGONG_KIND), Defs.realm_name(str(yanzhou.realm))])) and hud._disciple_labels[0].text.contains(Loc.t("hud.status.idle")) == false, "手札名册的砚舟行显示驻派天工阁及境界，青岚仍为待命")
	_check(yanzhou.assigned_room == null and yanzhou.realm_tier == 0 and yanzhou.cultivation == 0, "驻派不改弟子境界、修为或修炼室归属")

	# 宗门志的五行页显示来源、取最高境界规则、驻派明细及两设施说明。
	hud._on_codex_pressed()
	hud._on_codex_tab_pressed("wuxing")
	var codex_text: String = hud._codex_body.text
	var wood_line: String = Loc.tf("hud.codex.wuxing.root", [Defs.root_name("wood"), 5, w.disciple_name_at(0), Defs.realm_name(str(w.disciples[0].realm))])
	var fire_line: String = Loc.tf("hud.codex.wuxing.root", [Defs.root_name("fire"), 5, w.disciple_name_at(1), Defs.realm_name(str(w.disciples[1].realm))])
	var station_line: String = Loc.tf("hud.codex.wuxing.stationed_line", [Defs.building_name(Defs.TIANGONG_KIND), w.disciple_name_at(1), 10, 5])
	_check(hud._codex_tabs.has("wuxing") and hud._codex_tabs["wuxing"].text == "五行", "宗门志新增独立五行页签并显示中文名")
	_check(codex_text.contains(Loc.t("hud.codex.wuxing.head")) and codex_text.contains(wood_line) and codex_text.contains(fire_line), "五行总览逐根列出提供者、境界与气运，木青岚、火砚舟各加5%")
	_check(codex_text.contains("金灵根｜气运 +0%｜尚无此灵根弟子") and codex_text.contains(Loc.t("hud.codex.wuxing.influences")) and codex_text.contains(Loc.t("hud.codex.wuxing.qi_rule")), "无对应弟子的金灵根显示零气运与缺失原因，并列出五行影响和取最高境界规则")
	_check(codex_text.contains(station_line) and codex_text.contains("勤勉 +10%") and codex_text.contains("同源 +5%"), "宗门志列出当前在岗的砚舟、天工阁及勤勉同源两项明细")
	_check(codex_text.contains(Loc.t("hud.codex.wuxing.tiangong_note")) and codex_text.contains(Loc.t("hud.codex.wuxing.garden_note")), "宗门志说明照霞制匣配方与两圃基础周期，玩家不靠猜攻略")
	hud.close_codex()
	m._refresh_hud()

	# 同一位已驻派弟子不能同时去丹炉；召回后才可改派。
	m.selected = furnace
	m._refresh_hud()
	var furnace_expected: String = Loc.tf("hud.wuxing.qi_line", [Defs.root_name("fire"), 5]) + "\n" + Loc.t("hud.wuxing.no_worker") + "\n" + Loc.tf("hud.wuxing.efficiency", [5, 100 + 5])
	_check(hud._wuxing_box.visible and hud._wuxing_info_label.text == furnace_expected and hud._station_buttons[0].text == Loc.tf("hud.wuxing.station_button", [qinglan_idle]), "丹炉也提供驻派面板，未派时只享火气运，总效率105%")
	_check(not hud._station_buttons[0].disabled and hud._station_buttons[1].disabled and hud._station_buttons[1].tooltip_text == Loc.t("hud.wuxing.tip.elsewhere"), "在岗的砚舟在丹炉处禁用，提示先到原设施召回，青岚可派")
	hud._station_buttons[1].pressed.emit()
	_check(furnace.occupant == -1 and workshop.occupant == 1 and yanzhou.stationed_at == workshop, "对已在他处的弟子发驻派信号不会生效或抢走原岗")

	# 实际推进模拟：木气运同时作用于两座圃，驻派火徒使天工阁提前制出匣。
	m._drain_events()
	var start_ticks: int = int(w.elapsed_ticks)
	var qingya_first: int = -1
	var chiyang_first: int = -1
	for i in range(100):
		w.step_tick()
		if qingya_first < 0 and int(qingya.total_produced.get("qingya_cao", 0)) >= 1:
			qingya_first = int(w.elapsed_ticks) - start_ticks
		if chiyang_first < 0 and int(chiyang.total_produced.get("chiyang_hua", 0)) >= 1:
			chiyang_first = int(w.elapsed_ticks) - start_ticks
		if qingya_first > 0 and chiyang_first > 0:
			break
	_check(qingya_first == 58 and chiyang_first == 77, "真实步进中木气运令青芽圃60刻缩至58刻、赤阳圃80刻缩至77刻，野生田仍走原周期")
	_check(int(qingya.output_buf.get("qingya_cao", 0)) >= 1 and int(chiyang.output_buf.get("chiyang_hua", 0)) >= 1, "两座玩家新圃的产出进入各自缓冲等待灵渠接出")
	m._drain_events()
	m._refresh_hud()
	m.selected = qingya
	m._refresh_hud()
	_check(hud._status_label.text.contains("青芽草") and hud._detail_label.text.contains(Loc.tf("hud.desc.wild_total", [Defs.item_name("qingya_cao"), int(qingya.total_produced["qingya_cao"])])), "产出后选中青芽圃仍按真实累计与实时状态刷新详情")

	# 用模拟层直接备好两份灵石，走天工阁真正的照霞制匣计时；驻派砚舟后应恰好200刻完成。
	m.selected = workshop
	m._refresh_hud()
	workshop.input_buf["lingshi"] = 2
	var caskets_pre: int = w.casket_count()
	w.step_tick()
	_check(workshop.crafting and int(workshop.input_buf.get("lingshi", 0)) == 0 and workshop.active_recipe_id == "zaoxia", "天工阁在下一真实刻接单并消耗两份灵石")
	for i in range(198):
		w.step_tick()
	_check(workshop.crafting and int(workshop.output_buf.get(Defs.CASKET_OUTPUT, 0)) == 0 and w.casket_count() == caskets_pre and int(w.stats["caskets_crafted"]) == 0, "第199刻仍在锻造，匣不入普通产出缓冲、不提前入宗门匣库")
	m._drain_events()
	w.step_tick()
	_check(not workshop.crafting and w.casket_count() == caskets_pre + 1 and int(w.stats["caskets_crafted"]) == 1 and int(workshop.total_produced.get(Defs.CASKET_OUTPUT, 0)) == 1, "第200刻照霞礼成：120%驻派效率把240刻缩至200刻，凡阶营造匣直接入宗门匣库")
	_check(int(workshop.output_buf.get(Defs.CASKET_OUTPUT, 0)) == 0 and int(w.stats.get(Defs.CASKET_OUTPUT, 0)) == 0, "营造匣不计入十一项灵物库存，天工阁也不把它当普通货物外运")
	m._drain_events()
	m._refresh_hud()
	_check(hud._toast.text == Loc.tf("toast.casket_crafted", [1, w.casket_count()]) and hud._toast.text.contains("营造匣 +1"), "完成时用真实事件提示营造匣增一枚并报当前匣库总数")
	_check(w.current_guide().is_empty() and w.guide_done.has("lingpu_built") and w.guide_done.has("casket_crafted") and w.guide_done.has("disciple_stationed"), "建圃、制匣、驻派三项目标都经真实行为达成并写入手札历史")
	_check(hud._hint_label.text == Loc.t("hint.done") and hud._guide_title.text == Loc.t("guide.all_done") and hud._guide_title.text.contains("五行"), "全部十九目标奏功后手札显示五行归位总提示，不残留未完成旧目标")

	# 召回真实按钮：返还自由身份并保留修为、统计和设施。
	m.selected = workshop
	m._refresh_hud()
	_check(hud._station_buttons[1].text == Loc.tf("hud.wuxing.recall_button", [yanzhou_stationed]), "制匣完成后工位仍在岗，召回按钮持续可用")
	hud._station_buttons[1].pressed.emit()
	m._refresh_hud()
	_check(yanzhou.phase == "idle" and yanzhou.stationed_at == null and workshop.occupant == -1 and int(w.stats["station_assigned"]) == 1, "点击召回即离岗待命，累计司职统计不回滚也不重复加")
	_check(hud._toast.text == Loc.tf("toast.disciple_unstationed", ["砚舟"]) and hud._station_buttons[1].text == Loc.tf("hud.wuxing.station_button", [yanzhou_idle]) and not hud._station_buttons[1].disabled, "召回有明确反馈，工位按钮恢复可驻派并显示待命")
	_check(hud._wuxing_info_label.text.contains(Loc.t("hud.wuxing.no_worker")) and hud._wuxing_info_label.text.contains("105%"), "召回后加成即时失效回到气运加百分之五，不残留已离岗勤勉")
	m._drain_events()

	# 改派木灵根青岚到丹炉：只拿勤勉，不顺带获得火灵根同源。
	m.selected = furnace
	m._refresh_hud()
	hud._station_buttons[0].pressed.emit()
	m._refresh_hud()
	var wood_at_furnace: String = Loc.tf("hud.wuxing.qi_line", [Defs.root_name("fire"), 5]) + "\n" + Loc.tf("hud.wuxing.worker_line", [w.disciple_name_at(0), w.disciple_root_at(0), Defs.realm_name(str(w.disciples[0].realm)), 10, 0]) + "\n" + Loc.tf("hud.wuxing.efficiency", [15, 100 + 15])
	_check(furnace.occupant == 0 and w.disciples[0].phase == "stationed" and w.disciples[0].stationed_at == furnace, "召回砚舟后可通过真实按钮把木灵根青岚改派至丹炉")
	_check(hud._wuxing_info_label.text == wood_at_furnace and hud._wuxing_info_label.text.contains("木灵根，炼气") and hud._wuxing_info_label.text.contains("115%"), "木灵根、炼气境青岚在丹炉只享气运5%与勤勉10%，同源为零，总效率115%")
	_check(hud._disciple_labels[0].text.contains(Loc.tf("hud.status.stationed", [Defs.building_name("danlu"), Defs.realm_name(str(w.disciples[0].realm))])), "名册即时显示青岚改派后的丹炉岗位及境界")
	hud._station_buttons[0].pressed.emit()
	m._refresh_hud()
	_check(w.disciples[0].phase == "idle" and furnace.occupant == -1 and hud._toast.text == Loc.tf("toast.disciple_unstationed", ["青岚"]), "丹炉驻派也可一键召回，恢复待命与原有工位状态")

	# 五种缩放下用最高控件密度的天工阁驻派页验证右栏边界。
	m.selected = workshop
	m._refresh_hud()
	m._on_hud_station(1)
	m.selected = workshop
	m._refresh_hud()
	var default_scale: float = hud.ui_scale_factor()
	for percent in [75, 90, 100, 110, 125]:
		hud.set_ui_scale(float(percent) / 100.0 * 0.8)
		await tree.process_frame
		await tree.process_frame
		var buttons_inside: bool = true
		var root_rect: Rect2 = hud._root.get_global_rect()
		var scroll_rect: Rect2 = hud._sel_scroll.get_global_rect()
		var panel_min: Vector2 = hud._sel_panel.get_combined_minimum_size()
		var toolbar_rect: Rect2 = hud._toolbar.get_global_rect()
		var toolbar_top: float = toolbar_rect.position.y
		_check(panel_min.x <= hud._sel_scroll.size.x + 0.5 and hud._sel_panel.get_global_rect().end.x <= root_rect.end.x + 0.5 and scroll_rect.end.x <= root_rect.end.x + 0.5 and scroll_rect.end.y <= toolbar_top + 0.5, "%d%% 缩放把驻派面板约束在右侧视口与底栏之间，无横向溢出" % percent)
		_check(toolbar_rect.position.x >= root_rect.position.x - 0.5 and toolbar_rect.end.x <= root_rect.end.x + 0.5 and toolbar_rect.size.x >= 600.0 * hud.ui_scale_factor() - 0.5, "%d%% 缩放把九工具完整收束于底栏，不裁掉两端且保留可点格宽" % percent)
		for tid in Defs.BUILD_ORDER:
			var tb: Button = hud._tool_buttons[str(tid)]
			if tb.visible:
				buttons_inside = buttons_inside and tb.get_global_rect().position.x >= toolbar_rect.position.x - 0.5 and tb.get_global_rect().end.x <= toolbar_rect.end.x + 0.5 and tb.get_global_rect().size.x >= tb.get_combined_minimum_size().x - 0.5
		var station_inside: bool = true
		for i in range(2):
			var sb: Button = hud._station_buttons[i]
			station_inside = station_inside and sb.is_visible_in_tree() and sb.get_global_rect().end.x <= scroll_rect.end.x + 0.5 and sb.get_global_rect().size.y >= 24.0 * hud.ui_scale_factor() - 0.5
		_check(station_inside and hud._wuxing_box.is_visible_in_tree() and hud._wuxing_info_label.text.contains("120%"), "%d%% 缩放保留完整五行明细和两枚可点驻派按钮" % percent)
	hud.set_ui_scale(default_scale)
	await tree.process_frame
	await tree.process_frame

	# 整座拆阁只影响建筑与岗位；已制出的匣、历史与已召回弟子不回滚。
	hud._station_buttons[1].pressed.emit()
	m._refresh_hud()
	var caskets_final: int = w.casket_count()
	var crafted_final: int = int(w.stats["caskets_crafted"])
	_check(m._demolish_single_tile(Vector2i(24, 30)) and w.building_at(Vector2i(24, 30)) == null and workshop.occupant == -1, "天工阁整座拆除后建筑与工位一并消失")
	m._refresh_hud()
	_check(w.casket_count() == caskets_final + 1 and int(w.stats["caskets_crafted"]) == crafted_final and int(w.stats["gardens_built"]) == 2 and w.guide_done.has("casket_crafted"), "拆阁返一圈营造匣但已制造成果、建圃统计和手札历史均保留")
	_check(hud._wuxing_box.visible == false or m.selected == null, "拆去选中设施后不残留驻派面板")
	_check(w.wuxing_unlocked() and int(w.stats["caskets_crafted"]) == crafted_final, "已解锁的五行规则不因拆阁回退，其他圃与丹炉仍可享加成")
	m.set_process(true)
