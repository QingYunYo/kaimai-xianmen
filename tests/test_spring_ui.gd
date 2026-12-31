extends RefCounted
## 0.37 灵泉产液 UI 回归：真实 Main + SimWorld + HUD + ProductionAdvisor，只使用隔离存档与设置路径。

const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")
const ProductionAdvisor := preload("res://scripts/sim/production_advisor.gd")

const TEST_DIR := "res://_tmp/m2_test_spring_ui"
const SETTINGS_PATH := "res://_tmp/m2_test_spring_ui_settings.json"
const FEED := Vector2i(46, 29)
const OUT_A := Vector2i(49, 29)
const OUT_B := Vector2i(50, 29)
const CONSUMER := Vector2i(51, 29)

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _joined(lines: Array) -> String:
	return "\n".join(PackedStringArray(lines))


func _days() -> int:
	return int(round(float(Defs.BUILDING_KINDS["quanyan"]["period_days"])))


func _period() -> int:
	return Defs.days_to_ticks(float(Defs.BUILDING_KINDS["quanyan"]["period_days"]))


func _item() -> String:
	return Defs.item_name(str(Defs.BUILDING_KINDS["quanyan"]["output"]))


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


func _fx_since(m, from: int) -> Array:
	var arr: Array = m.view._fx
	var start: int = from if from >= 0 and from <= arr.size() else 0
	var texts: Array = []
	for i in range(start, arr.size()):
		texts.append(str((arr[i] as Dictionary).get("text", "")))
	return texts


func _step(w, m, n: int = 1) -> Array:
	var texts: Array = []
	for i in n:
		var from: int = m.view._fx.size()
		w.step_tick()
		m._drain_events()
		texts.append_array(_fx_since(m, from))
	return texts


func _snap(w, b) -> Dictionary:
	return {
		"tick": w.elapsed_ticks, "vein_progress": w.vein_progress, "awake": w.vein_awake,
		"progress": b.progress_ticks, "bonus": b.bonus_units, "buf": b.output_buf.duplicate(true),
		"total": b.total_produced.duplicate(true), "stats_lingshi": int(w.stats.get("lingshi", 0)),
	}


func _sleep_detail(w) -> String:
	var goal: int = Defs.VEIN_GOAL
	var p: int = int(w.vein_progress)
	return _joined([
		Loc.tf("hud.desc.vein", [p, goal]),
		Loc.tf("hud.desc.vein_remaining", [maxi(0, goal - p), goal]),
		Loc.tf("hud.desc.vein_wake_rule", [_days()]),
	])


func _awake_detail(mid: String, have: int, total: int, warn_key: String) -> String:
	var lines: Array = [
		Loc.tf("hud.desc.vein_awake_rate", [_days(), _item()]),
		Loc.tf("hud.desc.vein_rule", [_item()]),
		mid,
		Loc.tf("hud.desc.vein_buffer", [_item(), have, Defs.OUTPUT_BUFFER_CAP]),
		Loc.tf("hud.desc.wild_total", [_item(), total]),
	]
	if warn_key != "":
		lines.append(Loc.t(warn_key))
	return _joined(lines)


func _progress_line(ticks: int, have: int) -> String:
	var p: int = _period()
	if have >= Defs.OUTPUT_BUFFER_CAP:
		var pct_full: int = mini(100, int(100.0 * float(ticks) / float(maxi(1, p))))
		return Loc.tf("hud.desc.vein_progress_full", [pct_full])
	var pct: int = mini(100, int(100.0 * float(ticks) / float(maxi(1, p))))
	return Loc.tf("hud.desc.vein_progress", [pct])


func _producing_hint(ticks: int, have: int) -> String:
	var p: int = _period()
	var pct: int = mini(100, int(100.0 * float(ticks) / float(maxi(1, p))))
	return Loc.tf("hint.vein_producing", [pct, have, Defs.OUTPUT_BUFFER_CAP, _days()])


func _expect_awake_ui(m, w, spring, ticks: int, have: int, total: int, state: String, warn_key: String, advice_text: String, hint_text: String, color: Color, label: String) -> void:
	m.selected = spring
	m._hover_tile = Vector2i(-1, -1)
	m._refresh_hud()
	var hud = m.hud
	_check(hud._status_label.text == state, label + "：状态为当前醒后阶段")
	_check(hud._status_label.get_theme_color("font_color") == color, label + "：状态色正确")
	var expected: String = _awake_detail(_progress_line(ticks, have), have, total, warn_key)
	_check(hud._detail_label.text == expected, label + "：明细含产率/规则/进度/缓冲/累计产出/提示")
	_check(hud._advice_label.text == advice_text and hud._advice_panel.visible == (advice_text != ""), label + "：建议条按诊断显示或收起")
	_check(m._compute_hint() == hint_text and hud._hint_label.text == hint_text, label + "：选中提示区一致")


func _new_game(tree: SceneTree, m) -> void:
	_check(m.start_new_game(false), "隔离新局可从真实 Main 启动")
	m.set_process(false)
	m.view.set_process(false)
	await tree.process_frame
	m.hud.reset_transient_state()
	m._refresh_hud()
	await tree.process_frame


func run_all(tree: SceneTree) -> int:
	_cleanup_fixture()
	Loc.reset_missing()
	var m = MainScript.new()
	m.save_dir_override = TEST_DIR
	m.settings_path_override = SETTINGS_PATH
	tree.root.add_child(m)
	await _run_main(tree, m)
	_check(Loc.missing_keys().is_empty(), "全程无缺失文案键：" + str(Loc.missing_keys()))
	m.queue_free()
	await tree.process_frame
	_cleanup_fixture()
	return failed


func _run_main(tree: SceneTree, m) -> void:
	var hud = m.hud
	await _new_game(tree, m)
	var w = m.world
	w.realm_fog_revealed = Rect2i(0, 0, 64, 48)
	var spring = w.building_at(Defs.VEIN_ORIGIN)
	_check(spring != null and str(spring.kind) == "quanyan", "新局灵泉存在于真实世界")
	if spring == null:
		return
	await _phase_sleeping(tree, m, w, spring)
	await _phase_waking_and_production(tree, m, w, spring)
	await _phase_legacy(tree, m)
	m.set_process(true)


func _phase_sleeping(tree: SceneTree, m, w, spring) -> void:
	var hud = m.hud
	m.set_process(false)
	m.selected = spring
	m._hover_tile = Vector2i(-1, -1)
	m._refresh_hud()
	await tree.process_frame
	_check(not w.vein_awake and w.vein_progress == 0, "新局灵泉未醒")
	_check(hud._status_label.text == Loc.t("hud.desc.vein_sleeping"), "未醒选中灵泉显示沉睡状态")
	_check(hud._detail_label.text == _sleep_detail(w), "未醒明细保留地脉进度与产能预告")
	_check(hud._detail_label.text.contains("还差 20 份灵石"), "未醒明细显示还差 20 份灵石")
	var advice0: String = Loc.tf("hud.advice.vein_needs_lingshi", [20])
	_check(hud._advice_panel.visible and hud._advice_label.text == advice0, "未醒建议条显示还差 20 灵石")
	_check(hud._advice_label.text.contains("还差 20") and not hud._advice_label.text.contains("%d"), "未醒建议条无残留占位符")
	_check(hud._detail_label.text.contains("每 4 天凝成 1 份灵液") and hud._detail_label.text.contains("仅经入口正对灵泉的相邻灵渠外运") and hud._detail_label.text.contains("不享灵眼加速") and not hud._detail_label.text.contains("刻"), "未醒明细用天数说明产液规则，不暴露内部时刻")
	var before: Dictionary = _snap(w, spring)
	for i in 3:
		m._refresh_hud()
	await tree.process_frame
	_check(_snap(w, spring) == before, "未醒界面刷新严格只读，不推进模拟")

	w.vein_progress = 7
	m._refresh_hud()
	_check(hud._detail_label.text == _sleep_detail(w) and hud._advice_label.text == Loc.tf("hud.advice.vein_needs_lingshi", [13]), "未醒进度 7 时明细与建议条显示还差 13")
	w.vein_progress = 0
	m._refresh_hud()


func _phase_waking_and_production(tree: SceneTree, m, w, spring) -> void:
	var hud = m.hud
	var item: String = "lingye"
	var period: int = _period()
	var cap: int = Defs.OUTPUT_BUFFER_CAP
	m.set_process(false)
	_check(w.elapsed_ticks == 0 and not w.vein_awake, "产液阶段从真实新局 tick 0 开始")
	_check(w.place_belt(FEED, Vector2i.RIGHT), "灵泉西侧可放朝东的入向灵渠")
	if not w.belts.has(FEED):
		return

	# 真实模拟：灵石经入向灵渠送入，20 刻唤醒；唤醒本身不补发灵液或进度。
	var wake_texts: Array = []
	for i in 20:
		w.belts[FEED].item = "lingshi"
		wake_texts.append_array(_step(w, m, 1))
	_check(w.vein_awake and w.elapsed_ticks == 20 and w.vein_progress == Defs.VEIN_GOAL, "真实喂入 20 刻灵石后灵泉醒来")
	_check(w.vein_wake_ticks <= 1 and spring.progress_ticks == 0 and int(spring.output_buf.get(item, 0)) == 0 and int(spring.total_produced.get(item, 0)) == 0, "唤醒时不补发灵液、缓冲或凝成进度")
	_check(int(w.stats.get("lingshi", 0)) == 0 and w.storage_ring.count("lingye") == 0, "唤醒前投入灵石未被记成产出，灵液也不入戒")
	_check(hud._toast.text == Loc.t("toast.vein_awake") and hud._toast.visible, "唤醒提示浮字保留")
	_check(wake_texts.has(Loc.tf("toast.vein_absorbed", [Defs.VEIN_GOAL, Defs.VEIN_GOAL])), "灵石吸收过程仍显示浮字")
	_check(w.outflow_belt_count(spring) == 0, "只有入向渠时不计外运路线")

	var adv0: Dictionary = ProductionAdvisor.diagnose(w, spring)
	_check(str(adv0.get("code", "")) == "vein_no_outflow" and str(adv0.get("item", "")) == "lingye" and int(adv0.get("have", -1)) == 0 and int(adv0.get("cap", -1)) == cap and bool(adv0.get("full", true)) == false, "醒后无外运邻渠诊断为 vein_no_outflow（带 item/have/cap/full）")
	_expect_awake_ui(m, w, spring, 0, 0, 0, Loc.t("hud.desc.vein_state_no_outflow"), "hud.desc.vein_warn_no_outflow", Loc.tf("hud.advice.vein_no_outflow", [_item(), 0, cap]), Loc.tf("hint.vein_no_outflow", [0, cap]), Defs.COL_GOLD, "醒后 0 刻无外运")
	_check(hud._advice_label.text.contains("入向渠不算外运") and hud._detail_label.text.contains("不享灵眼 +25% 加速") and hud._detail_label.text.contains("不直接入戒"), "醒后无外运：建议条突出接线，明细保留外运与灵眼规则")
	_check(not hud._status_label.text.contains("未醒") and not hud._detail_label.text.contains("还差") and not hud._detail_label.text.contains("唤醒"), "醒后不再显示未醒/唤醒文案")
	var no_sleep_keys: bool = true
	for text in [hud._status_label.text, hud._detail_label.text, hud._advice_label.text, hud._hint_label.text]:
		no_sleep_keys = no_sleep_keys and not str(text).contains("hud.desc.") and not str(text).contains("hud.advice.") and not str(text).contains("hint.") and not str(text).contains("%d")
	_check(no_sleep_keys, "醒后 HUD 文案无缺失键或未替换占位符")

	# 悬停未选：提示区同样给出醒后状态；选中别的设施时不被泉水覆盖。
	m.selected = null
	m._hover_tile = Defs.VEIN_ORIGIN
	m._refresh_hud()
	_check(hud._sel_panel.visible == false and hud._advice_panel.visible == false and hud._hint_label.text == Loc.tf("hint.vein_no_outflow", [0, cap]), "悬停未选灵泉时提示区显示未接外运")
	var other = null
	for candidate in w.buildings:
		if candidate != spring:
			other = candidate
			break
	if other != null:
		m.selected = other
		m._hover_tile = Defs.VEIN_ORIGIN
		m._refresh_hud()
		var other_hint: String = m._compute_hint()
		_check(not other_hint.begins_with("灵泉尚未接通外运") and not other_hint.begins_with("灵泉凝液中") and not other_hint.begins_with("灵泉缓冲"), "选中其他设施时不把灵泉提示误当焦点")
	m.selected = spring
	m._hover_tile = Vector2i(-1, -1)
	m._refresh_hud()

	# 破境提醒仍优先于灵泉提示。
	var d0 = w.disciples[0]
	var old_phase: String = str(d0.phase)
	d0.phase = "breaking"
	m._refresh_hud()
	var next_realm: String = str(Defs.cultivation_rule(d0.realm_tier).get("next_realm", ""))
	_check(hud._hint_label.text == Loc.tf("hint.breakthrough_active", [w.disciple_name_at(d0.index), Defs.realm_name(next_realm)]), "破境提醒仍优先于灵泉醒后提示")
	d0.phase = old_phase
	m._refresh_hud()

	# 无外运但未满：照常凝成，缓冲累积到 4；浮字 +1 灵液，建议条持续提示接线。
	var fx1: Array = _step(w, m, 40)
	_check(w.elapsed_ticks == 60 and int(spring.total_produced.get(item, 0)) == 1 and int(spring.output_buf.get(item, 0)) == 1 and spring.progress_ticks == 0, "醒后第 40 刻凝出第一份灵液入缓冲（总 1 份/缓冲 1）")
	_check(fx1.has("+1 " + _item()), "产出时显示 +1 灵液浮字")
	_check(int(w.stats.get("lingye", 0)) == 1 and w.storage_ring.count(item) == 0 and w.storage_ring.count("lingye") == 0, "产出记入统计且不直接进储物戒")
	_expect_awake_ui(m, w, spring, 0, 1, 1, Loc.t("hud.desc.vein_state_no_outflow"), "hud.desc.vein_warn_no_outflow", Loc.tf("hud.advice.vein_no_outflow", [_item(), 1, cap]), Loc.tf("hint.vein_no_outflow", [1, cap]), Defs.COL_GOLD, "醒后 60 刻无外运 1/4")
	_check(ProductionAdvisor.diagnose(w, spring).get("code", "") == "vein_no_outflow" and int(ProductionAdvisor.diagnose(w, spring).get("have", -1)) == 1, "1/4 无外运仍诊断为 vein_no_outflow")

	fx1 = _step(w, m, 120)
	_check(w.elapsed_ticks == 180 and int(spring.total_produced.get(item, 0)) == 4 and int(spring.output_buf.get(item, 0)) == 4 and spring.progress_ticks == 0, "无外运时继续凝成直到 4 份缓冲上限")
	_check(fx1.has("+1 " + _item()), "后续产出继续显示浮字")
	var full: Dictionary = ProductionAdvisor.diagnose(w, spring)
	_check(str(full.get("code", "")) == "vein_no_outflow" and int(full.get("have", -1)) == 4 and int(full.get("cap", -1)) == cap and bool(full.get("full", false)) == true and str(full.get("item", "")) == "lingye", "无外运且缓冲满仍为 vein_no_outflow（full=true，have=cap=4）")
	_expect_awake_ui(m, w, spring, 0, 4, 4, Loc.t("hud.desc.vein_state_full"), "hud.desc.vein_warn_no_outflow_full", Loc.tf("hud.advice.vein_no_outflow_full", [_item(), 4, cap]), Loc.tf("hint.vein_no_outflow_full", [4, cap]), Defs.COL_GOLD, "无外运且满 4/4")
	_check(hud._detail_label.text.contains("已暂停产出新灵液") and hud._advice_label.text.contains("已暂停产出新灵液"), "无外运且满时明细与建议条都提示满/需接通外运")
	var before: Dictionary = _snap(w, spring)
	for i in 3:
		m._refresh_hud()
	await tree.process_frame
	_check(_snap(w, spring) == before, "醒后界面刷新严格只读，不改进度/缓冲/累计/统计")

	# 东侧邻格放一条朝西的入向渠：仍不算外运。
	_check(w.place_belt(OUT_A, Vector2i.LEFT), "灵泉东侧可放朝西的入向灵渠")
	_check(w.outflow_belt_count(spring) == 0, "东侧入向灵渠不计外运")
	_check(str(ProductionAdvisor.diagnose(w, spring).get("code", "")) == "vein_no_outflow" and bool(ProductionAdvisor.diagnose(w, spring).get("full", false)), "仅入向邻渠时仍诊断无外运且满")
	m._refresh_hud()
	_check(hud._advice_label.text == Loc.tf("hud.advice.vein_no_outflow_full", [_item(), 4, cap]) and hud._hint_label.text == Loc.tf("hint.vein_no_outflow_full", [4, cap]), "仅入向邻渠时建议条与提示区仍突出未接外运")

	# 把邻渠改为朝外并接到下一格：形成真实外运路线，诊断转为缓冲满。
	_check(w.place_belt(OUT_A, Vector2i.RIGHT) and w.place_belt(OUT_B, Vector2i.RIGHT), "灵渠改向朝外并延伸一格成功")
	_check(w.outflow_belt_count(spring) == 1, "朝外邻渠接通后计 1 条外运路线")
	var out_full: Dictionary = ProductionAdvisor.diagnose(w, spring)
	_check(str(out_full.get("code", "")) == "vein_output_full" and str(out_full.get("item", "")) == "lingye" and int(out_full.get("have", -1)) == 4 and int(out_full.get("cap", -1)) == cap, "有外运路线但缓冲满诊断为 vein_output_full")
	_expect_awake_ui(m, w, spring, 0, 4, 4, Loc.t("hud.desc.vein_state_full"), "hud.desc.vein_warn_full", Loc.tf("hud.advice.vein_output_full", [_item(), 4, cap]), Loc.tf("hint.vein_output_full", [4, cap]), Defs.COL_GOLD, "接通但满 4/4")
	_check(hud._advice_label.text.contains("腾出空位") and hud._advice_label.text.contains("下一设施") and hud._detail_label.text.contains("待外运腾位后继续"), "缓冲满且已有路线时改为提示疏通外运腾位")

	# 走 1 刻：外运推走 1 份，腾出空位后凝成恢复。
	var fx2: Array = _step(w, m, 1)
	_check(w.elapsed_ticks == 181 and spring.progress_ticks == 1 and int(spring.output_buf.get(item, 0)) == 3 and int(spring.total_produced.get(item, 0)) == 4, "接通外运 1 刻后缓冲 4→3、进度 0→1")
	_check(w.belts.has(OUT_A) and str(w.belts[OUT_A].item) == item, "第 1 份灵液经真实邻渠进入朝外灵渠")
	_check(not fx2.has("+1 " + _item()), "外送本身不伪造新产出浮字")
	var heal: Dictionary = ProductionAdvisor.diagnose(w, spring)
	_check(heal.is_empty(), "有外运路线且未满诊断返回空字典")
	var heal_pct: int = mini(100, int(100.0 * float(1) / float(period)))
	_expect_awake_ui(m, w, spring, 1, 3, 4, Loc.tf("hud.desc.vein_state_producing", [heal_pct]), "", "", _producing_hint(1, 3), Defs.COL_OK, "接通后恢复凝成 1/40 刻夹具进度 2%")
	_check(hud._advice_panel.visible == false and hud._advice_label.text == "" and hud._detail_label.text.contains(Loc.tf("hud.desc.vein_progress", [heal_pct])) and not hud._detail_label.text.contains("刻"), "恢复后建议条收起、明细只显示凝成百分比而不暴露剩余刻数")

	# 继续到 tick260：灵渠管线被占满，缓冲重新到 4 且满仓暂停产出。
	_step(w, m, 79)
	_check(w.elapsed_ticks == 260 and spring.progress_ticks == 0 and int(spring.output_buf.get(item, 0)) == 4 and int(spring.total_produced.get(item, 0)) == 6, "外运管线填满后缓冲再次到 4（累计 6）")
	_check(str(w.belts[OUT_A].item) == item and str(w.belts[OUT_B].item) == item, "两份灵液停留在真实灵渠中等待下一设施")
	_check(str(ProductionAdvisor.diagnose(w, spring).get("code", "")) == "vein_output_full", "再次满仓诊断为 vein_output_full")
	_expect_awake_ui(m, w, spring, 0, 4, 6, Loc.t("hud.desc.vein_state_full"), "hud.desc.vein_warn_full", Loc.tf("hud.advice.vein_output_full", [_item(), 4, cap]), Loc.tf("hint.vein_output_full", [4, cap]), Defs.COL_GOLD, "再次满仓 0/40")

	# 满仓后再等 80 刻（40 刻进度走满后一直停到 40）：不产出第 7 份。
	var fx3: Array = _step(w, m, 80)
	_check(w.elapsed_ticks == 340 and spring.progress_ticks == period and int(spring.output_buf.get(item, 0)) == 4 and int(spring.total_produced.get(item, 0)) == 6 and int(w.stats.get("lingye", 0)) == 6, "满仓暂停：进度走满 40 刻后不再产出新灵液")
	_check(not fx3.has("+1 " + _item()), "满仓暂停期间不显示新产出浮字")
	_expect_awake_ui(m, w, spring, period, 4, 6, Loc.t("hud.desc.vein_state_full"), "hud.desc.vein_warn_full", Loc.tf("hud.advice.vein_output_full", [_item(), 4, cap]), Loc.tf("hint.vein_output_full", [4, cap]), Defs.COL_GOLD, "满仓暂停 40/40 刻夹具进度 100%")
	_check(hud._detail_label.text.contains(Loc.tf("hud.desc.vein_progress_full", [100])) and hud._detail_label.text.contains("凝成进度：100%；缓冲已满，暂停产出新灵液") and not hud._detail_label.text.contains("刻") and hud._advice_label.text.contains("已暂停产出新灵液") and hud._hint_label.text.contains("已暂停产出新灵液"), "满仓暂停提示同时显示满百分比与暂停原因，不混用刻数")

	await _layout_pressure(tree, m, hud)

	# 放置真实聚灵室作为下一设施：它拉取管线里的灵液，灵泉因此恢复产出；灵液不入戒，最终经聚灵室炼成灵石。
	w.sect_first_breakthrough_done = true
	var js = w.place_building("julingshi", CONSUMER)
	_check(js != null and w.building_at(CONSUMER) == js and str(js.kind) == "julingshi", "断点东侧放置真实聚灵室成功")
	if js == null:
		return
	var ring_ok: bool = true
	var resumed: bool = false
	for i in 20:
		_step(w, m, 1)
		ring_ok = ring_ok and w.storage_ring.count(item) == 0
		if int(spring.total_produced.get(item, 0)) > 6:
			resumed = true
			break
	_check(resumed and int(spring.total_produced.get(item, 0)) == 7 and spring.progress_ticks == 0 and int(spring.output_buf.get(item, 0)) <= cap, "聚灵室拉走管线灵液、腾出空位后灵泉恢复产出第 7 份")
	_check(int(js.input_buf.get(item, 0)) > 0 or bool(js.crafting), "聚灵室从真实灵渠收到灵液并开始炼制")
	_check(ring_ok, "聚灵室拉取期间灵液不入储物戒")

	var fx4: Array = []
	var made: bool = false
	for i in 160:
		fx4.append_array(_step(w, m, 1))
		ring_ok = ring_ok and w.storage_ring.count(item) == 0
		if int(js.total_produced.get("lingshi", 0)) >= 1:
			made = true
			break
	_check(made and int(js.total_produced.get("lingshi", 0)) == 1 and int(w.stats.get("lingshi", 0)) == 1, "灵液仅经灵渠→聚灵室炼成 1 份灵石并记入产出统计")
	_check(ring_ok, "整段外运与炼制过程中灵液从未进入储物戒")
	_check(int(spring.total_produced.get(item, 0)) >= 8 and fx4.has("+1 " + _item()), "腾位期间灵泉继续出液并保留浮字")
	_check(fx4.has("+1 灵石"), "聚灵室炼成灵石时显示 +1 灵石浮字")
	m._refresh_hud()
	var have_now: int = int(spring.output_buf.get(item, 0))
	var total_now: int = int(spring.total_produced.get(item, 0))
	var ticks_now: int = clampi(int(spring.progress_ticks), 0, period)
	var now_diag: Dictionary = ProductionAdvisor.diagnose(w, spring)
	if now_diag.is_empty() and have_now < cap:
		var now_pct: int = mini(100, int(100.0 * float(ticks_now) / float(period)))
		_expect_awake_ui(m, w, spring, ticks_now, have_now, total_now, Loc.tf("hud.desc.vein_state_producing", [now_pct]), "", "", _producing_hint(ticks_now, have_now), Defs.COL_OK, "聚灵室运转时灵泉恢复常态产液")
		_check(hud._advice_panel.visible == false, "恢复常态后建议条保持收起")


func _layout_pressure(tree: SceneTree, m, hud) -> void:
	var default_scale: float = hud.ui_scale_factor()
	for percent in [75, 90, 100, 110, 125]:
		hud.set_ui_scale(float(percent) / 100.0 * 0.8)
		await tree.process_frame
		await tree.process_frame
		var root_rect: Rect2 = hud._root.get_global_rect()
		var scroll_rect: Rect2 = hud._sel_scroll.get_global_rect()
		var panel_min: Vector2 = hud._sel_panel.get_combined_minimum_size()
		var toolbar_top: float = hud._toolbar.get_global_rect().position.y
		var detail_rect: Rect2 = hud._detail_label.get_global_rect()
		var advice_rect: Rect2 = hud._advice_label.get_global_rect()
		_check(hud._status_label.text == Loc.t("hud.desc.vein_state_full"), "%d%%：满仓状态实时渲染用于布局压力" % percent)
		_check(panel_min.x <= hud._sel_scroll.size.x + 0.5 and hud._sel_panel.get_global_rect().end.x <= root_rect.end.x + 0.5 and scroll_rect.end.x <= root_rect.end.x + 0.5 and scroll_rect.end.y <= toolbar_top + 0.5, "%d%%：灵泉长明细把右栏面板约束在右侧视口与底栏之间，无横向溢出" % percent)
		_check(hud._detail_label.autowrap_mode != TextServer.AUTOWRAP_OFF and detail_rect.position.x >= scroll_rect.position.x - 0.5 and detail_rect.end.x <= scroll_rect.end.x + 0.5, "%d%%：右栏明细启用换行且不超出滚动视口" % percent)
		_check(hud._advice_panel.visible and hud._advice_label.autowrap_mode != TextServer.AUTOWRAP_OFF and advice_rect.position.x >= root_rect.position.x - 0.5 and advice_rect.end.x <= root_rect.end.x + 0.5, "%d%%：满仓建议条启用换行且限制在右侧面板内" % percent)
		_check(hud._hint_label.autowrap_mode != TextServer.AUTOWRAP_OFF and hud._hint_label.get_global_rect().end.x <= root_rect.end.x + 0.5, "%d%%：提示区醒后长文案换行且不溢出右缘" % percent)
	hud.set_ui_scale(default_scale)
	await tree.process_frame
	await tree.process_frame
	m._refresh_hud()


func _phase_legacy(tree: SceneTree, m) -> void:
	_cleanup_fixture()
	Loc.reset_missing()
	var hud = m.hud
	await _new_game(tree, m)
	var w0 = m.world
	w0.realm_fog_revealed = Rect2i(0, 0, 64, 48)
	var data: Dictionary = w0.to_save_dict()
	data["schema"] = SimWorld.TRANSPLANT_SCHEMA
	data["vein_awake"] = true
	data["vein_progress"] = Defs.VEIN_GOAL
	data["vein_wake_ticks"] = 17
	var stripped: bool = false
	for raw in data["buildings"]:
		if str(raw.get("kind", "")) == "quanyan":
			stripped = true
			for field in ["progress_ticks", "input_buf", "output_buf", "total_produced", "crafting", "active_recipe_id", "recipe_id"]:
				raw.erase(field)
	_check(stripped, "旧醒档夹具已剥去 schema13 才有的灵泉产液字段")

	var legacy = SimWorld.new()
	_check(legacy.restore_from_save_dict(data), "旧 schema12 已醒存档可被当前世界恢复")
	m.world = legacy
	m.view.world = legacy
	m.selected = null
	m._hover_tile = Vector2i(-1, -1)
	m._refresh_hud()
	var old_spring = legacy.building_at(Defs.VEIN_ORIGIN)
	_check(old_spring != null and legacy.vein_awake and legacy.vein_progress == Defs.VEIN_GOAL and legacy.vein_wake_ticks == 17, "旧醒档读取后仍为已醒阶段")
	if old_spring == null:
		return
	_check(old_spring.progress_ticks == 0 and int(old_spring.output_buf.get("lingye", -1)) == 0 and int(old_spring.total_produced.get("lingye", -1)) == 0, "旧醒档不补发灵液、缓冲与累计产出，从 0 刻起算")
	var period: int = _period()
	var cap: int = Defs.OUTPUT_BUFFER_CAP
	_expect_awake_ui(m, legacy, old_spring, 0, 0, 0, Loc.t("hud.desc.vein_state_no_outflow"), "hud.desc.vein_warn_no_outflow", Loc.tf("hud.advice.vein_no_outflow", [_item(), 0, cap]), Loc.tf("hint.vein_no_outflow", [0, cap]), Defs.COL_GOLD, "旧醒档直接加载")
	var sleep_texts: Array = [Loc.t("hud.desc.vein_sleeping"), Loc.t("hud.desc.vein"), Loc.t("hud.desc.vein_remaining"), Loc.t("toast.vein_awake")]
	var no_legacy_sleep: bool = true
	for text in [hud._status_label.text, hud._detail_label.text, hud._advice_label.text, hud._hint_label.text]:
		var s: String = str(text)
		no_legacy_sleep = no_legacy_sleep and not s.contains("灵石") and not s.contains("还差") and not s.contains("唤醒") and not s.contains("倒计时") and not s.contains("未醒") and not sleep_texts.has(s)
	_check(no_legacy_sleep and hud._status_label.text.begins_with("已苏醒") and hud._advice_panel.visible, "旧醒档界面不显示未醒/唤醒倒计时或灵石唤醒说明")
	m.selected = null
	m._hover_tile = Defs.VEIN_ORIGIN
	m._refresh_hud()
	_check(hud._hint_label.text == Loc.tf("hint.vein_no_outflow", [0, cap]) and not hud._hint_label.text.contains("灵石") and not hud._hint_label.text.contains("唤醒"), "旧醒档悬停未选也显示醒后产液提示而非唤醒进度")
	m.selected = old_spring
	m._hover_tile = Vector2i(-1, -1)

	var fx1: Array = _step(legacy, m, 39)
	_check(legacy.elapsed_ticks == 39 and old_spring.progress_ticks == 39 and int(old_spring.total_produced.get("lingye", 0)) == 0 and int(old_spring.output_buf.get("lingye", 0)) == 0 and not fx1.has("+1 灵液"), "旧醒档读取后从 0 起步：39 刻时进度 39/40、尚未产出")
	m._refresh_hud()
	var pct39: int = mini(100, int(100.0 * 39.0 / float(period)))
	_expect_awake_ui(m, legacy, old_spring, 39, 0, 0, Loc.t("hud.desc.vein_state_no_outflow"), "hud.desc.vein_warn_no_outflow", Loc.tf("hud.advice.vein_no_outflow", [_item(), 0, cap]), Loc.tf("hint.vein_no_outflow", [0, cap]), Defs.COL_GOLD, "旧醒档 39/40 刻夹具进度 97%")
	_check(pct39 == 97 and hud._detail_label.text.contains(Loc.tf("hud.desc.vein_progress", [pct39])) and hud._detail_label.text.contains("凝成进度：97%") and not hud._detail_label.text.contains("刻") and hud._advice_label.text.contains("入向渠不算外运"), "旧醒档 39/40 刻夹具显示 97% 进度且不暴露剩余刻数，因无外运路线持续突出接线提示")
	var fx2: Array = _step(legacy, m, 1)
	_check(legacy.elapsed_ticks == 40 and old_spring.progress_ticks == 0 and int(old_spring.output_buf.get("lingye", 0)) == 1 and int(old_spring.total_produced.get("lingye", 0)) == 1 and fx2.has("+1 灵液"), "旧醒档第 40 刻凝出第一份灵液入缓冲并显示浮字")
	_expect_awake_ui(m, legacy, old_spring, 0, 1, 1, Loc.t("hud.desc.vein_state_no_outflow"), "hud.desc.vein_warn_no_outflow", Loc.tf("hud.advice.vein_no_outflow", [_item(), 1, cap]), Loc.tf("hint.vein_no_outflow", [1, cap]), Defs.COL_GOLD, "旧醒档首份产出后仍无外运")
	_check(Loc.missing_keys().is_empty(), "旧醒档相关文案键齐全")
