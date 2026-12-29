extends RefCounted
## 游戏历法：现实 1 秒 = 游戏 1 天；配置以天标定，内部刻只负责精确步进。

const Defs := preload("res://scripts/sim/game_defs.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")
const SaveSlotsPanel := preload("res://scripts/ui/save_slots_panel.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const Loc := preload("res://scripts/i18n.gd")

const TEST_DIR := "res://_tmp/calendar_probe"
var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func run_all(_tree: SceneTree) -> int:
	_test_base_calendar()
	_test_canonical_day_data()
	_test_world_and_ui_days()
	_test_save_metadata()
	_test_player_facing_copy()
	_test_real_time_controls_stay_real()
	return failed


func _test_base_calendar() -> void:
	_check(is_equal_approx(Defs.REAL_SECONDS_PER_DAY, 1.0), "1 现实秒对应 1 游戏天")
	_check(Defs.TICKS_PER_DAY == 10 and is_equal_approx(Defs.TICK * float(Defs.TICKS_PER_DAY), Defs.REAL_SECONDS_PER_DAY), "10 个内部步进恰为 1 游戏天")
	var days: Array[float] = [0.0, 0.1, 0.5, 1.0, 1.5, 2.0, 2.5, 4.0, 6.0, 8.0, 10.0, 12.0, 16.0, 24.0, 30.0]
	for day in days:
		_check(is_equal_approx(Defs.ticks_to_days(float(Defs.days_to_ticks(day))), day), "天与内部步进往返无漂移: %.1f" % day)
	_check(Defs.days_to_ticks(1.5) == 15 and Defs.days_to_ticks(2.5) == 25 and Defs.days_to_ticks(30.0) == 300, "半天用整数步进精确表达")
	_check(is_equal_approx(Defs.ticks_to_days(1.0), 0.1) and is_equal_approx(Defs.ticks_to_days(299.0), 29.9), "余量可直接换算为小数天")


func _test_canonical_day_data() -> void:
	var expected_recipes := {"lingye": 4, "juqi_dan": 6, "zhuji_dan": 12, "lingshi": 8, "peiyuan_dan": 8, "ningjin_dan": 16, "zaoxia": 24}
	for rid in expected_recipes:
		var rec: Dictionary = Defs.RECIPES[rid]
		_check(int(rec["period_days"]) == int(expected_recipes[rid]) and not rec.has("period_ticks"), "丹方以天标定工期: " + str(rid))
		_check(Defs.recipe_period_ticks(rec) == Defs.days_to_ticks(float(expected_recipes[rid])), "丹方内部步进由天换算: " + str(rid))
	var expected_buildings := {"lingyan_a": 2.0, "lingyan_b": 2.0, "qingya_lingpu": 6, "chiyang_lingpu": 8, "qingya_field": 6, "chiyang_field": 8, "xuanyin_field": 12, "zixia_field": 12}
	for kind in expected_buildings:
		var def: Dictionary = Defs.BUILDING_KINDS[kind]
		_check(is_equal_approx(float(def["period_days"]), float(expected_buildings[kind])) and not def.has("period_ticks") and not def.has("period"), "产出与灵田周期以天标定: " + str(kind))
	_check(Defs.RARE_FIELD_PERIOD_DAYS == 12 and Defs.LINGYAN_PERIOD_DAYS == 2.0 and Defs.VEIN_WAKE_DAYS == 2.5, "稀有药圃、灵眼与灵泉苏醒均使用天")
	_check(Defs.WENDAO_PERIOD_DAYS == 30 and Defs.WENDAO_UNLOCK == "second_breakthrough", "问道台每 30 天测灵，解锁条件不变")
	_check(Defs.SERVE_PERIOD_DAYS == 10 and Defs.BREAKTHROUGH_CHARGE_DAYS == 1.5 and Defs.BREAKTHROUGH_BURST_DAYS == 2.5, "服丹与破境演出节奏使用天标定")
	_check(int(Defs.CULTIVATION_RULES[0]["serve_period_days"]) == 10 and int(Defs.CULTIVATION_RULES[1]["serve_period_days"]) == 8, "炼气每 10 天、筑基每 8 天服丹")
	_check(not Defs.CULTIVATION_RULES[0].has("serve_period") and not Defs.CULTIVATION_RULES[1].has("serve_period"), "修炼规则不再混存无单位的周期数")
	_check(Defs.source_ticks(Defs.LINGYAN_PERIOD_DAYS) == 20 and Defs.source_ticks(Defs.LINGYAN_PERIOD_DAYS, true) == 16, "灵眼 2 天与灵泉加速后 1.6 天的实际节奏不变")
	_check(Defs.wendao_period_ticks() == 300 and Defs.days_to_ticks(Defs.VEIN_WAKE_DAYS) == 25, "问道台 30 天与灵泉苏醒 2.5 天的实际节奏不变")


func _test_world_and_ui_days() -> void:
	var w = SimWorld.new()
	_check(w.elapsed_days() == 0.0, "新局从第 0 天起算")
	for i in range(25):
		w.step_tick()
	_check(w.elapsed_ticks == 25 and is_equal_approx(w.elapsed_days(), 2.5), "25 个内部步进等于游戏历 2.5 天")
	for i in range(75):
		w.step_tick()
	_check(w.elapsed_ticks == 100 and is_equal_approx(w.elapsed_days(), 10.0), "100 个内部步进等于游戏历 10 天")
	w.stats.second_breakthroughs = 1
	var hall = w.place_building("wendaotai", Vector2i(28, 24))
	_check(hall != null and w.wendao_cycle_started, "问道台夹具在炼气开放区落成并开始测灵周期")
	if hall != null:
		_check(is_equal_approx(w.wendao_days_left(), 30.0), "问道台落成时显示余 30 天")
		w.wendao_phase_ticks = 7
		_check(is_equal_approx(w.wendao_days_left(), 29.3), "测灵倒计时按游戏天换算余量")
		w.wendao_phase_ticks = 299
		_check(is_equal_approx(w.wendao_days_left(), 0.1), "测灵前一内部步进显示余 0.1 天")
		w.wendao_phase_ticks = 300
		_check(w.wendao_days_left() == 0.0, "满周期后倒计时为零")
		w.remove_building_at(hall.origin)
		_check(w.wendao_days_left() == 0.0, "拆台后不显示倒计时")
	var hud = HudScript.new()
	_check(hud._recipe_formula("juqi_dan") == "灵液×1 + 青芽草×1 → 聚气丹×1（6 天）", "丹方公式由数据生成天数")
	_check(hud._recipe_formula("zaoxia") == "灵石×2 → 凡阶营造匣×1（24 天）", "天工阁公式也使用天")
	hud.free()


func _test_save_metadata() -> void:
	var dir_abs: String = ProjectSettings.globalize_path(TEST_DIR)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var w = SimWorld.new()
	w.elapsed_ticks = 25
	var saved: Dictionary = SaveSystem.save_world(TEST_DIR, "manual_1", w, 1700000000)
	_check(bool(saved.get("ok", false)), "隔离历法夹具成功写入手动档")
	var meta: Dictionary = saved.get("meta", {})
	_check(meta.has("play_days") and int(meta["play_days"]) == 2 and not meta.has("play_seconds"), "新存档元数据只写整日进度 play_days")
	var loaded: Dictionary = SaveSystem.read_slot(TEST_DIR, "manual_1")
	_check(bool(loaded.get("ok", false)) and int((loaded.get("meta", {}) as Dictionary).get("play_days", -1)) == 2, "新历法元数据随存档完整读回")
	var path: String = ProjectSettings.globalize_path(SaveSystem.slot_path(TEST_DIR, "manual_1"))
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if DirAccess.dir_exists_absolute(dir_abs):
		DirAccess.remove_absolute(dir_abs)
	var panel = SaveSlotsPanel.new()
	var suffix: Dictionary = {"saved_at_text": "2026-12-24 19:00", "first_breakthrough": false, "disciples": []}
	var modern: Dictionary = suffix.duplicate()
	modern["play_days"] = 12
	var modern_text: String = panel._meta_text(modern)
	_check(modern_text.contains("游戏历 12 天") and not modern_text.contains("00:") and not modern_text.contains("秒"), "读档列表以整日显示新档游戏历")
	var legacy: Dictionary = suffix.duplicate()
	legacy["play_seconds"] = 3661
	var legacy_text: String = panel._meta_text(legacy)
	_check(legacy_text.contains("游戏历 3661 天") and not legacy_text.contains("秒"), "旧档 play_seconds 按现实秒对应天数兼容显示且不重算存档")
	var mixed: Dictionary = suffix.duplicate()
	mixed["play_days"] = 9
	mixed["play_seconds"] = 123
	_check(panel._meta_text(mixed).contains("游戏历 9 天"), "兼容档同时存在两字段时优先新 play_days")
	_check(Loc.t("save.meta.play_days") == "%d 天" and Loc.t("save.meta.line").contains("游戏历 %s"), "存档游戏历文案统一用天")
	panel.free()


func _test_player_facing_copy() -> void:
	var texts: Dictionary = Loc.texts("zh_CN")
	var old_unit := RegEx.new()
	old_unit.compile("[0-9%d%.]+\\s*(?:秒|刻|息)|下一息|三息|游戏时长|刻后|刻产|刻造|刻一")
	var leftovers: Array[String] = []
	for key in texts:
		var value: String = str(texts[key])
		if old_unit.search(value) != null:
			leftovers.append(str(key))
	_check(leftovers.is_empty(), "除真实时间设置外，所有可见文案不再混用秒、刻、息、时长: " + str(leftovers))
	var expected_phrases := {
		"building.lingyan_a.desc": "每 2 天",
		"building.julingzhen.desc": "（4 天）",
		"building.xiulian.desc": "炼气每 10 天服 1 颗聚气丹",
		"building.lingyan_b.desc": "每 2 天",
		"building.julingshi.desc": "（8 天）",
		"building.qingya_field.desc": "每 6 天",
		"building.chiyang_field.desc": "每 8 天",
		"building.xuanyin_field.desc": "每 12 天",
		"building.zixia_field.desc": "每 12 天",
		"building.wendaotai.desc": "每 30 天",
		"building.tiangong_ge.desc": "经 24 天",
		"building.qingya_lingpu.desc": "每 6 天",
		"building.chiyang_lingpu.desc": "每 8 天",
		"hud.desc.realm_rule": "每 %d 天",
		"hud.desc.wendao_next": "%d 天后",
		"hud.desc.wendao_rule": "每 %d 天",
		"hud.desc.garden_base": "每 %d 天一株",
		"hud.codex.vein.bonus": "每 2 天的汲取周期缩短为 1.6 天",
		"hud.codex.wuxing.tiangong_note": "基础 24 天",
		"hud.codex.wuxing.garden_note": "每 6 天",
		"card.second.line.wendao": "每 30 天",
		"hud.caskets_hint_pending": "会自动收入",
	}
	for key in expected_phrases:
		_check(texts.has(key) and str(texts[key]).contains(str(expected_phrases[key])), "可见历法统一为天: " + str(key))
	for key in ["hud.advice.machine_ready", "hud.advice.cultivation_pills_waiting", "hud.advice.cultivation_zhuji_ready", "hud.advice.cultivation_daily_waiting", "hud.advice.cultivation_breakthrough_ready", "toast.danlu_recipe_selected", "hud.caskets_hint_pending"]:
		_check(texts.has(key) and not str(texts[key]).contains("下一息"), "自动衔接提示不混用旧息制: " + str(key))
	_check(str(texts.get("card.auto_hint", "")) == "稍后自动收入宗门志", "纯界面收起提示不借用游戏历法单位")
	_check(str(texts.get("guide.casket_crafted.desc", "")).contains("24 天后得凡阶营造匣×1") and str(texts.get("hint.casket_crafting", "")).contains("基础 24 天"), "天工阁的引导与提示同为 24 天")


func _test_real_time_controls_stay_real() -> void:
	var texts: Dictionary = Loc.texts("zh_CN")
	_check(str(texts.get("settings.save.autosave_interval.hint", "")).contains("按真实时间计时") and str(texts.get("settings.save.autosave_interval.hint", "")).contains("分钟"), "自动存档间隔仍按现实时间分钟设置，不随游戏历法加速")
	_check(str(texts.get("pause.note", "")).contains("此刻静了下来"), "暂停说明的自然措辞不误改成历法单位")
	_check(SimWorld.new().elapsed_days() == 0.0, "真实时间控制与游戏历法互不污染")
