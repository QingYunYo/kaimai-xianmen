extends RefCounted
## 问道台 0.33 自动结缘：真实 Main + SimWorld + HUD 集成回归；仅操作隔离测试存档路径。

const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")

const TEST_DIR := "res://_tmp/m2_test_wendao_auto_ui"
const SETTINGS_PATH := "res://_tmp/m2_test_wendao_auto_ui_settings.json"
const FEED_COUNT := 4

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


func _property_names(obj) -> Dictionary:
	var out: Dictionary = {}
	for p in obj.get_property_list():
		out[str(p["name"])] = true
	return out


func _contains_control(node: Node, want_button: bool) -> bool:
	for child in node.get_children():
		if want_button and child is BaseButton:
			return true
		if not want_button and child is GridContainer:
			return true
		if _contains_control(child, want_button):
			return true
	return false


func _events_of(events, type_name: String) -> Array:
	var out: Array = []
	for ev in events:
		if str(ev.get("type", "")) == type_name:
			out.append(ev)
	return out


func _candidate_label_text(w) -> String:
	return Loc.tf("hud.wendao.candidate_name", [w.wendao_candidate_name()]) + "\n" + Loc.tf("hud.wendao.candidate_detail", [Defs.root_name(w.wendao_candidate_root()), int(w.wendao_candidate.get("cultivation", 0)), Defs.WENDAO_CULTIVATION_MAX])


func _candidate_none_text() -> String:
	return Loc.t("hud.wendao.candidate_none") + "\n" + Loc.t("hud.wendao.candidate_none_detail")


func _candidate_exhausted_text() -> String:
	return Loc.t("hud.wendao.candidates_exhausted") + "\n" + Loc.t("hud.wendao.candidate_exhausted_detail")


func _expected_detail(w, with_next: bool) -> String:
	var lines := PackedStringArray()
	if with_next:
		lines.append(Loc.tf("hud.desc.wendao_next", [int(ceil(w.wendao_days_left()))]))
	lines.append(Loc.tf("hud.desc.wendao_capacity", [w.disciple_count_at_tier(0), w.disciple_capacity_for_tier(0)]))
	lines.append(Loc.tf("hud.desc.wendao_rule", [int(round(float(Defs.WENDAO_PERIOD_DAYS))), Defs.WENDAO_RECRUIT_COST]))
	return "\n".join(lines)


func _place_feed_belts(w, terrace, want: int) -> Array:
	var out: Array = []
	var dirs: Array[Vector2i] = [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]
	for cell in w.footprint_cells(terrace.kind, terrace.origin):
		for dir in dirs:
			if out.size() >= want:
				return out
			var n: Vector2i = cell + dir
			if out.has(n) or w.occupied.has(n) or w.belts.has(n) or not w.can_place_belt(n):
				continue
			# 朝台内指向占用格：未及被吸收的灵石不会沿相邻灵渠自行漂走。
			if w.place_belt(n, -dir):
				out.append(n)
	return out


func _load_feed(w, cells: Array, count: int) -> int:
	var loaded: int = 0
	for i in range(count):
		var belt = w.belts.get(cells[i], null)
		if belt != null:
			belt.item = "lingshi"
			belt.steps = 0
			belt.bonus_units = 0
			loaded += 1
	return loaded


func _empty_feed(w, cells: Array) -> bool:
	for tile in cells:
		var belt = w.belts.get(tile, null)
		if belt == null or belt.item != "":
			return false
	return true


## 主流程提示只在当前目标为 wendao_recruited 时走问道分支；首位自动入门后目标自然接续五行。
## 为核对后续状态的文案映射，探针期间仅临时把该目标置回未完成，刷新的是真实 Main/HUD，随后原样恢复。
func _enter_wendao_hint_scope(w) -> Dictionary:
	var saved: Dictionary = {
		"stat": int(w.stats.get("wendao_recruited", 0)),
		"done": w.guide_done.duplicate(),
	}
	w.stats["wendao_recruited"] = 0
	w.guide_done.erase("wendao_recruited")
	return saved


func _restore_hint_scope(w, saved: Dictionary) -> void:
	w.stats["wendao_recruited"] = int(saved["stat"])
	w.guide_done.clear()
	for id in saved["done"]:
		w.guide_done.append(str(id))


func run_all(tree: SceneTree) -> int:
	_cleanup_fixture()
	Loc.reset_missing()
	var m = MainScript.new()
	m.save_dir_override = TEST_DIR
	m.settings_path_override = SETTINGS_PATH
	tree.root.add_child(m)
	await _run_main(tree, m)
	_check(Loc.missing_keys().is_empty(), "问道台全流程不遗留缺失本地化键：%s" % str(Loc.missing_keys()))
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
	_check(hud._tool_buttons.size() == 9 and hud._tool_buttons.has("wendaotai") and not hud._tool_buttons[Defs.TIANGONG_KIND].visible and not hud._tool_buttons[Defs.QINGYA_PLOT_KIND].visible and hud._tool_buttons["belt"].visible, "初始九工具仅显示已解锁项，五行三工具尚未开放")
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
	_check(second.realm_tier == 1 and second.realm == "zhuji" and w.stats["second_breakthroughs"] == 1 and w.wendao_unlocked(), "破境结算后第二位弟子筑基并开启问道台资格")
	_check(w.casket_count() == 5 and w.zhuji_stock == 1, "解锁问道台不额外赠匣也不赠丹：原有创派筑基丹仍在")
	_check(hud._tool_buttons["wendaotai"].visible and w.can_build(Defs.WENDAO_KIND), "二破后底部真实工具按钮出现问道台")
	_check(w.pending_cards.size() == 1 and str(w.pending_cards[0]["type"]) == "second_breakthrough", "二次筑基只发一张双璧问道卡")
	var expected_card_body: String = "\n".join([Loc.t("card.second.line.honor"), Loc.t("card.second.line.wendao"), Loc.t("card.second.line.guide"), Loc.t("card.second.lore")])
	_check(hud._card_panel.visible and hud._card_title.text == Loc.t("card.second.title") and hud._card_title.text == "双璧同辉，问道台开启" and hud._card_body.text == expected_card_body, "二破卡标题、术语与新版自动结缘说明同屏准确呈现")
	_check(expected_card_body.contains("30 天") and expected_card_body.contains("自动结缘") and expected_card_body.contains("4 枚") and expected_card_body.contains("无须手动选择或定向"), "二破卡说明三十天问灵、四枚自动结缘、无手动选择或定向")
	hud._on_card_confirm_pressed()
	m._drain_events()
	m._refresh_hud()
	_check(w.pending_cards.is_empty() and not hud._card_panel.visible and w.stats["second_breakthroughs"] == 1, "确认双璧卡后不丢弃问道资格也不重发荣誉")

	# 补齐既有十一段手札的历史统计，使界面走到真正新增的问道两目标。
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
	var built_hint: String = Loc.t("guide.wendao_built.desc")
	_check(str(w.current_guide().get("id", "")) == "wendao_built" and hud._guide_goal_id == "wendao_built", "原有手札完结后进入问道新目标“落成问道台”")
	_check(hud._guide_title.text == Loc.tf("guide.title_line", [Loc.t("guide.wendao_built.title")]) and hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]) and hud._hint_label.text == built_hint and m._compute_hint() == built_hint, "落成目标从 0/1 起步，主提示准确显示按 6 落台的指南")
	_check(hud._hint_label.text.contains("2×2") and hud._hint_label.text.contains("凡阶营造匣×1"), "落台提示准确写出两乘两占格与耗匣")

	# 真实键盘选择并落台；右侧成为唯一、只读的问道面板。
	m._handle_key(_key(KEY_6))
	_check(m.tool_id == Defs.WENDAO_KIND and m.selected == null, "按 6 选择问道台营造工具")
	m._on_left_click_tile(Vector2i(30, 22))
	var terrace = w.wendao_building()
	_check(terrace != null and terrace.kind == Defs.WENDAO_KIND and m.selected == terrace and m.tool_id == "", "地图点击落成问道台、自动选中并退出营造工具")
	m._refresh_hud()
	_check(w.casket_count() == 4 and int(w.stats["wendao_built"]) == 1 and hud._toast.text == Loc.t("toast.wendao_built") and hud._toast.visible, "落台真实消耗一枚营造匣并显示带候补结果的落成提示")
	_check(not hud._tool_buttons["wendaotai"].visible and not w.can_build(Defs.WENDAO_KIND) and w.place_building(Defs.WENDAO_KIND, Vector2i(34, 22)) == null and w.casket_count() == 4, "已有问道台时工具不再提供且域层拒绝第二座、不重复耗匣")
	var terrace_count: int = 0
	for b in w.buildings:
		if b.kind == Defs.WENDAO_KIND:
			terrace_count += 1
	_check(terrace_count == 1 and w.wendao_building() == terrace and w.wendao_cycle_started, "全宗仅有一座问道台，落台即启动自动周期")
	var props: Dictionary = _property_names(hud)
	_check(not props.has("_recruit_button") and not props.has("_wendao_target_buttons") and not props.has("_wendao_target_label"), "HUD 已删除旧招募按钮、五灵根按钮表与定向标题成员")
	_check(not _contains_control(hud._wendao_box, true) and not _contains_control(hud._wendao_box, false), "只读问道面板不含任何按钮或灵根网格成员")
	_check(hud._sel_panel.visible and hud._wendao_box.visible and hud._wendao_box.is_visible_in_tree(), "选中问道台显示专属只读面板")
	_check(str(w.current_guide().get("id", "")) == "wendao_recruited" and w.guide_done.has("wendao_built") and hud._guide_goal_id == "wendao_recruited" and hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]), "落台即完成第一段并推进到“结缘首位新弟子”0/1")

	# 落成初态：needs_stones 0/4，候补为真实实名档案，名册尚未增加。
	var candidate_name: String = w.wendao_candidate_name()
	var candidate_root_id: String = w.wendao_candidate_root()
	var candidate_root: String = Defs.root_name(candidate_root_id)
	var candidate_cult: int = int(w.wendao_candidate.get("cultivation", -1))
	var candidate_pid: String = str(w.wendao_candidate.get("profile_id", ""))
	var first_candidate: Dictionary = w.wendao_candidate.duplicate(true)
	_check(not first_candidate.is_empty() and Defs.WENDAO_ROOTS.has(candidate_root_id) and candidate_cult >= 0 and candidate_cult <= 30 and candidate_pid != "" and candidate_name == Defs.recruit_name(candidate_pid), "落成当刻生成一位候补：姓名取自实际 Defs.recruit_name，灵根为金木水火土之一，修为零至三十")
	_check(w.wendao_auto_status() == "needs_stones" and int(w.wendao_stones) == 0, "台内无灵石时模型状态为 needs_stones")
	_check(hud._wendao_candidate_label.text == _candidate_label_text(w) and hud._wendao_candidate_label.text.contains(candidate_name) and hud._wendao_candidate_label.text.contains(candidate_root) and hud._wendao_candidate_label.text.contains(str(candidate_cult)) and hud._wendao_candidate_label.get_theme_color("font_color") == Defs.COL_GOLD, "候选 Label 显示实际姓名、灵根与入门修为，保持金色")
	_check(hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [0, 4]) and hud._wendao_stones_label.text.contains("0 / 4") and hud._wendao_stones_label.get_theme_color("font_color") == UITheme.COL_TEXT, "无灵石时显示寄存 0/4、告知满四自动结缘，未满保持常规文字色")
	var note_text: String = Loc.t("hud.wendao.note")
	_check(hud._wendao_note.text == note_text and note_text == "供奉仅收出口正对台位的相邻灵渠送来的灵石；不设招募定向或保底。" and hud._detail_label.text.contains("自动扣 4 枚灵石结缘，并重新计时"), "note 常显供奉仅由出口正对台位的相邻灵渠送达且无招募定向与保底，详情规则行说明满供奉的自动扣石与重新计时")
	_check(hud._wendao_note.get_theme_color("font_color") == Defs.COL_TEXT_DIM, "非满额时规则以暗色常显")
	_check(hud._detail_label.text == _expected_detail(w, true) and hud._detail_label.text.contains("30 天") and hud._detail_label.text.contains("自动扣 4 枚灵石"), "详情规则行单列每 30 天问灵、自动扣 4 枚结缘并重新计时")
	_check(hud._status_label.text == Loc.t("hud.desc.wendao_needs_stones") and hud._status_label.get_theme_color("font_color") == Defs.COL_GOLD, "needs_stones 状态显示供奉尚缺并用提示金色")
	var initial_advice: String = Loc.tf("hud.advice.wendao_needs_stones", [0, 4])
	_check(hud._advice_label.text == initial_advice and hud._advice_panel.visible and hud._advice_label.get_theme_color("font_color") == UITheme.COL_TEXT and initial_advice.contains("0 / 4 枚供奉尚不足"), "顾问建议准确说明 0/4 尚缺并引导聚灵石阵经相邻灵渠送入")
	var initial_hint: String = Loc.tf("hint.wendao_candidate", [candidate_name, candidate_root, candidate_cult, Defs.WENDAO_CULTIVATION_MAX, 0, 4])
	_check(hud._hint_label.text == initial_hint and m._compute_hint() == initial_hint and initial_hint.contains("无须点击"), "主流程 hints 精确匹配 _compute_hint：点名实际候补、修为与 0/4，并说明无须点击")
	_check(hud._disciple_labels.size() == 2 and w.disciples.size() == 2 and w.disciple_count_at_tier(0) == 0, "候补在自动结缘前不进入名册、不占炼气名额")

	# awaiting_candidate：候选为空且已寄存 4 枚、仍有名额。由于容量与耗资同为 4，正常 tick 会立即结缘，这里仅隔离探测 HUD 分支。
	w.wendao_candidate = {}
	w.wendao_stones = Defs.WENDAO_RECRUIT_COST
	w.wendao_phase_ticks = 0
	m._refresh_hud()
	_check(w.wendao_auto_status() == "awaiting_candidate" and hud._wendao_candidate_label.text == _candidate_none_text() and hud._wendao_candidate_label.get_theme_color("font_color") == Defs.COL_GOLD, "已备齐供奉但候选空窗时显示“尚未测灵”与下轮有新实名候补的说明")
	_check(hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [4, 4]) and hud._wendao_stones_label.get_theme_color("font_color") == Defs.COL_OK, "寄存达到四枚时灵石 Label 显示 4/4 并转为完成色")
	_check(hud._wendao_note.text == note_text and hud._wendao_note.get_theme_color("font_color") == Defs.COL_TEXT_DIM, "供奉已齐但非满额时规则仍保持暗色")
	_check(hud._status_label.text == Loc.t("hud.desc.wendao_awaiting_candidate") and hud._status_label.get_theme_color("font_color") == Defs.COL_OK, "awaiting_candidate 状态显示供奉已齐等候新候补并用完成色")
	var awaiting_advice: String = Loc.t("hud.advice.wendao_awaiting_candidate")
	_check(hud._advice_panel.visible and hud._advice_label.text == awaiting_advice and awaiting_advice.contains("下一轮问灵有候补到来后便会自动结缘"), "建议说明供奉已齐、新候补到来即自动结缘")
	var awaiting_hint: String = Loc.tf("hint.wendao_funded_waiting", [30, 4])
	_check(hud._detail_label.text == _expected_detail(w, true) and m._compute_hint() == awaiting_hint and hud._hint_label.text == awaiting_hint and awaiting_hint.contains("已备齐的 4 枚灵石自动结缘"), "awaiting_candidate 的主流程 hint 精确为已有供奉等新候补，约 30 天到来即自动结缘")
	w.wendao_candidate = first_candidate.duplicate(true)
	w.wendao_stones = 0
	w.wendao_phase_ticks = 0
	m._refresh_hud()
	_check(w.wendao_auto_status() == "needs_stones" and hud._wendao_candidate_label.text == _candidate_label_text(w) and hud._advice_label.text == initial_advice and hud._hint_label.text == initial_hint, "退出隔离探测后恢复真实候补与 unpaid 提示")

	# 真实相邻灵渠：先送一枚入库，再整座拆除验证营造匣与未花灵石的退款及候补/周期保留。
	var feed_cells: Array = _place_feed_belts(w, terrace, FEED_COUNT)
	_check(feed_cells.size() == FEED_COUNT and w.wendao_building() == terrace, "在台周真实落下四格相邻灵渠作为供石通道")
	_check(_load_feed(w, feed_cells, 1) == 1 and int(w.wendao_stones) == 0 and int(w.stats.get("wendao_stones_received", 0)) == 0, "灵石先在相邻灵渠上，尚未入库不计入寄存")
	w.step_tick()
	var stone_events: Array = _events_of(w.events, "wendao_stone_received")
	_check(int(w.wendao_stones) == 1 and int(w.stats["wendao_stones_received"]) == 1 and stone_events.size() == 1 and int(stone_events[0].get("stored", -1)) == 1 and stone_events[0].get("amount") == 1, "下一模拟刻道台从相邻灵渠真实吸收一枚入账并记录入库事件")
	_check(w.wendao_candidate == first_candidate and w.wendao_phase_ticks == 1 and int(w.stats["wendao_recruited"]) == 0 and w.disciples.size() == 2, "仅收到一枚不会招收或改动候补，周期正常走一刻")
	m._drain_events()
	m._refresh_hud()
	var one_hint: String = Loc.tf("hint.wendao_candidate", [candidate_name, candidate_root, candidate_cult, Defs.WENDAO_CULTIVATION_MAX, 1, 4])
	_check(w.wendao_auto_status() == "needs_stones" and hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [1, 4]) and hud._wendao_stones_label.get_theme_color("font_color") == UITheme.COL_TEXT and hud._wendao_note.get_theme_color("font_color") == Defs.COL_TEXT_DIM, "寄存 1/4 仍未达自动结缘门槛，灵石 Label 更新且继续保持常规色")
	_check(hud._advice_label.text == Loc.tf("hud.advice.wendao_needs_stones", [1, 4]) and hud._status_label.text == Loc.t("hud.desc.wendao_needs_stones") and hud._detail_label.text == _expected_detail(w, true), "寄存 1/4 时状态、详情与顾问同步更新为仍欠三枚")
	_check(hud._hint_label.text == one_hint and m._compute_hint() == one_hint, "寄存 1/4 时主流程 hint 显示台内已有 1/4 枚并继续引导送满")

	var ring_before: int = int(w.storage_ring.count("lingshi"))
	_check(m._demolish_single_tile(Vector2i(31, 23)) and m.selected == null and w.wendao_building() == null, "拆除问道台占地内任一格即整座拆除并清空选中")
	m._refresh_hud()
	var rebuild_hint: String = Loc.t("hint.wendao_rebuild")
	_check(w.casket_count() == 5 and int(w.storage_ring.count("lingshi")) == ring_before + 1, "拆台返还凡阶营造匣一枚并把未花的一枚寄存灵石退回储物戒")
	_check(w.wendao_stones == 0 and w.wendao_candidate == first_candidate and w.wendao_phase_ticks == 1 and int(w.stats["wendao_built"]) == 1 and int(w.stats["wendao_stones_received"]) == 1 and int(w.stats["wendao_recruited"]) == 0 and w.disciples.size() == 2, "拆台只清空台内保管灵石，保留候补、周期进度、既成统计与原弟子")
	_check(hud._toast.text == Loc.t("toast.wendao_demolished") and hud._toast.visible and hud._toast.text.contains("返还凡阶营造匣×1与台内未花的寄存灵石"), "拆除主流程 toast 明确返还营造匣与未花灵石")
	_check(not hud._wendao_box.visible and not hud._sel_panel.visible and not _contains_control(hud._wendao_box, true) and hud._tool_buttons["wendaotai"].visible and w.can_build(Defs.WENDAO_KIND), "拆台后隐藏只读面板、无新增操作控件，并恢复可重建工具")
	_check(str(w.current_guide().get("id", "")) == "wendao_recruited" and hud._guide_goal_id == "wendao_recruited" and hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]) and hud._hint_label.text == rebuild_hint and m._compute_hint() == rebuild_hint and rebuild_hint.contains("已测得的候补、轮换进度与下次问灵时间都会沿用"), "拆台后手札目标仍未完成，主流程 hint 精确提示按 6 重建且候补与周期沿用")

	# 同一路径重建，候补与周期原样续接，不重复测灵也不提前招募。
	m._handle_key(_key(KEY_6))
	_check(m.tool_id == Defs.WENDAO_KIND and m.selected == null, "拆台后按 6 仍可选择重建工具")
	m._on_left_click_tile(Vector2i(30, 22))
	terrace = w.wendao_building()
	m._refresh_hud()
	_check(terrace != null and m.selected == terrace and w.casket_count() == 4 and int(w.stats["wendao_built"]) == 2 and w.wendao_candidate == first_candidate and w.wendao_phase_ticks == 1 and w.wendao_stones == 0, "重建耗一枚匣、累计建成两次，候补与周期从原刻续接且台内无退款灵石回流")
	_check(hud._toast.text == Loc.t("toast.wendao_built") and not hud._tool_buttons["wendaotai"].visible and hud._wendao_box.visible and hud._wendao_candidate_label.text == _candidate_label_text(w), "重建 toast 与只读面板即时反映保留的同一候补，工具再次收起")
	_check(w.wendao_auto_status() == "needs_stones" and hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [0, 4]) and hud._advice_label.text == initial_advice and hud._hint_label.text == initial_hint and m._compute_hint() == initial_hint and str(w.current_guide().get("id", "")) == "wendao_recruited", "重建后寄存回到 0/4，建议与主提示回到 unpaid 的同一候补")
	await _check_layout(tree, hud, "落成候补初态")

	# 再次由真实灵渠逐枚送入：1/4、2/4、3/4 均只更新 unpaid 引导，不扣不招。
	_check(_load_feed(w, feed_cells, FEED_COUNT) == FEED_COUNT and _empty_feed(w, feed_cells) == false and int(w.wendao_stones) == 0, "重建后四格既有相邻灵渠各载一枚灵石待运")
	for i in range(1, FEED_COUNT):
		var received_before: int = int(w.stats["wendao_stones_received"])
		w.step_tick()
		var received_events: Array = _events_of(w.events, "wendao_stone_received")
		_check(int(w.wendao_stones) == i and int(w.stats["wendao_stones_received"]) == received_before + 1 and int(w.stats["wendao_stones_received"]) == i + 1 and received_events.size() == 1 and int(received_events[0].get("stored", -1)) == i, "第 %d 枚由相邻灵渠在下一模拟刻送达，寄存与累计入库同步为 %d" % [i, i])
		_check(w.wendao_candidate == first_candidate and w.wendao_phase_ticks == 1 + i and int(w.stats["wendao_recruited"]) == 0 and w.disciples.size() == 2, "寄存 %d/4 时仍未自动结缘：候补、名册与招募统计不变，周期继续走时" % i)
		m._drain_events()
		m._refresh_hud()
		var partial_advice: String = Loc.tf("hud.advice.wendao_needs_stones", [i, 4])
		var partial_hint: String = Loc.tf("hint.wendao_candidate", [candidate_name, candidate_root, candidate_cult, Defs.WENDAO_CULTIVATION_MAX, i, 4])
		_check(w.wendao_auto_status() == "needs_stones" and hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [i, 4]) and hud._wendao_stones_label.get_theme_color("font_color") == UITheme.COL_TEXT and hud._wendao_note.get_theme_color("font_color") == Defs.COL_TEXT_DIM, "寄存 %d/4：灵石 Label 与暗色规则如实刷新，尚不到完成色" % i)
		_check(hud._advice_label.text == partial_advice and partial_advice.contains("%d / 4 枚供奉尚不足" % i) and hud._status_label.text == Loc.t("hud.desc.wendao_needs_stones") and hud._detail_label.text == _expected_detail(w, true), "寄存 %d/4：顾问建议、状态与详情同步反映尚缺" % i)
		_check(hud._hint_label.text == partial_hint and m._compute_hint() == partial_hint and partial_hint.contains("台内已有灵石 %d / 4 枚" % i), "寄存 %d/4：主流程 hint 精确更新台内已有灵石数" % i)

	# 第四枚到达的同一个模拟刻：先入账到 4，再自动完成招收；不存在任何手动触发。
	var before_final_size: int = w.disciples.size()
	w.step_tick()
	var final_stone_events: Array = _events_of(w.events, "wendao_stone_received")
	var recruit_events: Array = _events_of(w.events, "wendao_recruited")
	var newcomer = w.disciples[before_final_size] if w.disciples.size() > before_final_size else null
	_check(final_stone_events.size() == 1 and int(final_stone_events[0].get("stored", -1)) == 4 and recruit_events.size() == 1, "第四枚送满的同一刻先记录入库 4/4，再恰好发出一个 wendao_recruited，无额外手动事件")
	_check(recruit_events.size() == 1 and recruit_events[0].get("disciple") == newcomer and int(recruit_events[0].get("disciple").index) == before_final_size and int(recruit_events[0].get("spent", -1)) == 4, "wendao_recruited 携带实际新弟子对象与 spent=4")
	_check(w.disciple_count_at_tier(0) == 1 and w.disciples.size() == 3 and int(w.stats["wendao_recruited"]) == 1 and int(w.stats["wendao_stones_received"]) == 5 and int(w.stats.get("wendao_targets_set", 0)) == 0, "自动招收后名册真实增至三人、炼气一人在册、招募统计一次，旧定向统计保持为零")
	_check(w.wendao_stones == 0 and w.wendao_candidate.is_empty() and w.wendao_phase_ticks == 0 and w.wendao_days_left() == 30.0, "自动结缘扣除台内四枚灵石、清空候补并把下一轮重置为完整三十天")
	_check(newcomer != null and newcomer.index == 2 and newcomer.recruited and newcomer.realm_tier == 0 and newcomer.realm == "lianqi" and newcomer.profile_id == candidate_pid and newcomer.spirit_root == candidate_root_id and newcomer.cultivation == candidate_cult and newcomer.assigned_room == null, "新弟子即实际候补档案：自炼气起步、身份灵根修为一致、未占修炼室")
	_check(w.disciple_name_at(2) == candidate_name and w.disciple_name_at(2) == Defs.recruit_name(candidate_pid) and w.disciple_root_at(2) == candidate_root, "名册查询返回新徒实际 Defs.recruit_name 与本地化灵根")
	m._drain_events()
	m._refresh_hud()
	var recruit_toast: String = Loc.tf("toast.wendao_recruited", [candidate_name, candidate_root, 4])
	_check(hud._toast.text == recruit_toast and hud._toast.visible and recruit_toast.contains(candidate_name) and recruit_toast.contains("（%s）" % candidate_root) and recruit_toast.contains("自动扣 4 枚灵石并重新计时") and hud._toast.get_global_rect().end.y <= hud._root.get_global_rect().end.y, "主流程 _drain_events 的真实 toast 写出新徒姓名、灵根与自动扣四枚并重置周期，回执完整落在 HUD 内")
	_check(hud._disciple_labels.size() == 3 and hud._disciple_labels[2].visible and hud._disciple_labels[2].text == Loc.tf("hud.disciple_line", [candidate_name, candidate_root]) + "，" + Loc.tf("hud.status.cultivation_realm", [Defs.realm_name("lianqi"), candidate_cult, int(Defs.cultivation_rule(0)["cap"])]) and hud._disciple_labels[2].text.contains(candidate_name) and hud._disciple_labels[2].text.contains(candidate_root), "左侧名册即时出现新徒条目，文字由实际姓名、灵根、炼气修为构成")
	_check(w.guide_done.has("wendao_built") and w.guide_done.has("wendao_recruited") and w.guide_progress("wendao_recruited") == 1 and str(w.current_guide().get("id", "")) == "lingpu_built", "手札两问道目标均由真实流程达成，自然接续五行首目标")
	_check(hud._guide_goal_id == "lingpu_built" and hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]) and hud._hint_label.text == m._compute_hint() and hud._hint_label.text == Loc.t("hint.lingpu_built"), "结缘后界面手札与主流程 hint 同步接续灵圃目标")
	var single_toast_rect: Rect2 = hud._toast.get_global_rect()
	hud.show_toast(recruit_toast.repeat(3))
	await tree.process_frame
	await tree.process_frame
	var wrapped_rect: Rect2 = hud._toast.get_global_rect()
	var toast_root: Rect2 = hud._root.get_global_rect()
	_check(hud._toast.autowrap_mode != TextServer.AUTOWRAP_OFF and wrapped_rect.size.y > single_toast_rect.size.y + 0.5 and wrapped_rect.position.x >= toast_root.position.x and wrapped_rect.end.x <= toast_root.end.x and wrapped_rect.position.y >= toast_root.position.y and wrapped_rect.end.y < toast_root.end.y, "较长实时回执自动换行并按实际行数向上增高，左右不越出 HUD，底部仍留在视口内")
	hud.show_toast(recruit_toast)
	await tree.process_frame
	await tree.process_frame
	_check(is_equal_approx(hud._toast.get_global_rect().size.y, single_toast_rect.size.y) and hud._toast.get_global_rect().end.y <= toast_root.end.y, "简洁的结缘单行回执收回标准高度并完整显示，不残留长回执的多余占位")

	# 自动结缘后的新候补空窗：无候补且 unpaid，仍属 needs_stones，不误报已备齐。
	_check(w.wendao_auto_status() == "needs_stones" and hud._wendao_candidate_label.text == _candidate_none_text() and hud._wendao_candidate_label.get_theme_color("font_color") == Defs.COL_GOLD, "自动结缘后候选空窗且供奉未备，面板显示下一轮将有新实名候补")
	_check(hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [0, 4]) and hud._wendao_stones_label.get_theme_color("font_color") == UITheme.COL_TEXT and hud._wendao_note.get_theme_color("font_color") == Defs.COL_TEXT_DIM, "新徒入门后灵石归零恢复常规文字色，规则仍为暗色常显")
	_check(hud._status_label.text == Loc.t("hud.desc.wendao_needs_stones") and hud._status_label.get_theme_color("font_color") == Defs.COL_GOLD and hud._advice_panel.visible and hud._advice_label.text == initial_advice, "空窗 unpaid 时状态与建议回到 needs_stones，说明候补与轮换照常")
	_check(hud._detail_label.text == _expected_detail(w, true) and hud._detail_label.text.contains("炼气弟子名额：1 / 8") and hud._detail_label.text.contains("下一轮问灵：约 30 天后"), "空窗详情给出新徒占一名炼气名额 1/8，下一轮仍约三十天后")

	# 真走到下一轮到期：299 刻仍未刷新，第 300 刻生出新的实际候补。
	var period: int = Defs.wendao_period_ticks()
	_check(period == 300, "问道台周期常量为三十天即三百模拟刻")
	for _i in range(period - 1):
		w.step_tick()
	_check(w.wendao_candidate.is_empty() and w.wendao_phase_ticks == period - 1 and w.wendao_stones == 0 and w.disciples.size() == 3 and int(w.stats["wendao_recruited"]) == 1 and w.wendao_days_left() > 0.0 and w.wendao_days_left() < 0.2, "空窗走满 299 刻仍未提前出现候补，余额约 0.1 天且无额外扣款或入门")
	m._drain_events()
	m._refresh_hud()
	_check(hud._wendao_candidate_label.text == _candidate_none_text() and hud._advice_label.text == initial_advice and hud._detail_label.text == _expected_detail(w, true) and hud._detail_label.text.contains("下一轮问灵：约 1 天后") and hud._status_label.text == Loc.t("hud.desc.wendao_needs_stones"), "到期前一刻面板仍显示空窗与 unpaid，详情倒数约一天")
	var window_scope: Dictionary = _enter_wendao_hint_scope(w)
	m._refresh_hud()
	var window_hint: String = Loc.tf("hint.wendao_no_candidate", [1, 4])
	_check(str(w.current_guide().get("id", "")) == "wendao_recruited" and m._compute_hint() == window_hint and hud._hint_label.text == window_hint and window_hint.contains("约 1 天后到来") and window_hint.contains("集齐 4 枚"), "未备齐的空窗在问道目标下主提示精确为约一天后问灵、可先备齐四枚供奉")
	_restore_hint_scope(w, window_scope)
	m._refresh_hud()
	_check(str(w.current_guide().get("id", "")) == "lingpu_built" and hud._hint_label.text == Loc.t("hint.lingpu_built"), "移除手札探针后恢复已自然推进的灵圃目标与对应提示")
	w.step_tick()
	var second_pid: String = str(w.wendao_candidate.get("profile_id", ""))
	var second_name: String = w.wendao_candidate_name()
	var second_root_id: String = w.wendao_candidate_root()
	var second_root: String = Defs.root_name(second_root_id)
	var second_cult: int = int(w.wendao_candidate.get("cultivation", -1))
	_check(w.wendao_phase_ticks == 0 and w.wendao_stones == 0 and int(w.stats["wendao_recruited"]) == 1 and w.disciples.size() == 3 and not w.wendao_candidate.is_empty() and second_pid != candidate_pid and Defs.WENDAO_ROOTS.has(second_root_id) and second_cult >= 0 and second_cult <= 30 and second_name == Defs.recruit_name(second_pid), "第 300 刻到期刷新出一位不同于已入门者的新候补，仍为五灵根、修为零至三十的实名档案，未因到期自动扣款")
	m._drain_events()
	m._refresh_hud()
	_check(w.wendao_auto_status() == "needs_stones" and hud._wendao_candidate_label.text == _candidate_label_text(w) and hud._wendao_candidate_label.text.contains(second_name) and hud._wendao_candidate_label.text.contains(second_root) and hud._wendao_candidate_label.text != _candidate_none_text() and hud._wendao_candidate_label.get_theme_color("font_color") == Defs.COL_GOLD, "到期后候选 Label 从空窗即时刷新为新候补的实际姓名、灵根、修为")
	_check(hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [0, 4]) and hud._advice_label.text == initial_advice and hud._advice_panel.visible and hud._detail_label.text == _expected_detail(w, true) and hud._detail_label.text.contains("下一轮问灵：约 30 天后") and hud._detail_label.text.contains("炼气弟子名额：1 / 8"), "新候补到来后寄存仍 0/4、建议回到 unpaid，详情把问灵倒数重置为三十天")
	var refreshed_hint: String = Loc.tf("hint.wendao_candidate", [second_name, second_root, second_cult, Defs.WENDAO_CULTIVATION_MAX, 0, 4])
	var refreshed_scope: Dictionary = _enter_wendao_hint_scope(w)
	m._refresh_hud()
	_check(m._compute_hint() == refreshed_hint and hud._hint_label.text == refreshed_hint and hud._guide_detail.text == Loc.tf("guide.progress", [0, 1]), "到期新候补若处于问道目标，主提示同步点名新姓名、灵根、修为与 0/4 供奉")
	_restore_hint_scope(w, refreshed_scope)
	m._refresh_hud()
	_check(str(w.current_guide().get("id", "")) == "lingpu_built" and hud._hint_label.text == m._compute_hint() and hud._hint_label.text == Loc.t("hint.lingpu_built"), "新候补刷新后正常流程提示仍精确匹配 _compute_hint")

	# 后续七位由真实计时与相邻灵渠逐轮自动入门，直至八名炼气满额。
	while int(w.stats["wendao_recruited"]) < 8:
		if w.wendao_candidate.is_empty():
			w.wendao_phase_ticks = period - 1
			w.step_tick()
		_check(not w.wendao_candidate.is_empty() and w.wendao_phase_ticks == 0 and w.wendao_stones == 0, "满额前第 %d 轮候补已到期就位且未提前扣款" % (int(w.stats["wendao_recruited"]) + 1))
		if w.wendao_candidate.is_empty():
			break
		var expected_pid: String = str(w.wendao_candidate.get("profile_id", ""))
		var expected_root_id: String = w.wendao_candidate_root()
		var expected_root: String = Defs.root_name(expected_root_id)
		var expected_name: String = w.wendao_candidate_name()
		var expected_cult: int = int(w.wendao_candidate.get("cultivation", -1))
		var size_before: int = w.disciples.size()
		var recruited_before: int = int(w.stats["wendao_recruited"])
		_check(_load_feed(w, feed_cells, FEED_COUNT) == FEED_COUNT, "第 %d 轮自动结缘前向四格相邻灵渠各载一枚灵石" % (recruited_before + 1))
		for _t in range(FEED_COUNT):
			w.step_tick()
		var round_events: Array = _events_of(w.events, "wendao_recruited")
		var added = w.disciples[size_before] if w.disciples.size() > size_before else null
		_check(_empty_feed(w, feed_cells) and round_events.size() == 1 and added != null and round_events[0].get("disciple") == added and int(round_events[0].get("spent", -1)) == 4, "第 %d 轮四枚送达即由模拟层自动发一次 wendao_recruited，spent=4、四格灵渠清空" % (recruited_before + 1))
		_check(w.wendao_stones == 0 and w.wendao_candidate.is_empty() and w.wendao_phase_ticks == 0 and int(w.stats["wendao_recruited"]) == recruited_before + 1 and w.disciples.size() == size_before + 1, "第 %d 轮结缘后扣清寄存、候补清空、周期归零、统计与名册各增一" % (recruited_before + 1))
		_check(added != null and added.recruited and added.realm_tier == 0 and added.realm == "lianqi" and added.profile_id == expected_pid and added.spirit_root == expected_root_id and added.cultivation == expected_cult and added.assigned_room == null and w.disciple_name_at(size_before) == expected_name and w.disciple_name_at(size_before) == Defs.recruit_name(expected_pid) and w.disciple_root_at(size_before) == expected_root, "第 %d 轮新徒与到期候补档案一致，自炼气起步、姓名取实际 Defs.recruit_name" % (recruited_before + 1))
		m._drain_events()
		m._refresh_hud()
		var round_toast: String = Loc.tf("toast.wendao_recruited", [expected_name, expected_root, 4])
		_check(hud._toast.text == round_toast and hud._toast.visible and hud._toast.text.contains(expected_name) and hud._toast.text.contains(expected_root) and hud._disciple_labels.size() == w.disciples.size() and hud._disciple_labels[size_before].visible and hud._disciple_labels[size_before].text.contains(expected_name) and hud._disciple_labels[size_before].text.contains(expected_root), "第 %d 轮主流程 toast 与名册同时显示实际新徒姓名与灵根" % (recruited_before + 1))
	m._drain_events()
	m._refresh_hud()

	# 八名炼气满额：到期仍有新候补，未付清时 HUD 顾问必须使用 full_unpaid，而主流程 hint 用 capacity_unpaid。
	w.wendao_phase_ticks = period - 1
	w.step_tick()
	var ninth_name: String = w.wendao_candidate_name()
	var ninth_root_id: String = w.wendao_candidate_root()
	var ninth_root: String = Defs.root_name(ninth_root_id)
	var ninth_pid: String = str(w.wendao_candidate.get("profile_id", ""))
	var ninth_cult: int = int(w.wendao_candidate.get("cultivation", -1))
	var ninth_candidate: Dictionary = w.wendao_candidate.duplicate(true)
	_check(int(w.stats["wendao_recruited"]) == 8 and w.disciple_count_at_tier(0) == 8 and w.disciple_capacity_for_tier(0) == 8 and w.disciples.size() == 10 and w.wendao_stones == 0 and w.wendao_phase_ticks == 0 and not w.wendao_candidate.is_empty() and ninth_name == Defs.recruit_name(ninth_pid) and Defs.WENDAO_ROOTS.has(ninth_root_id), "八名新徒全部自动入门后炼气八比八满额，新候补仍按期测出且不提前扣款")
	m._drain_events()
	m._refresh_hud()
	var full_unpaid_zero: String = Loc.tf("hud.advice.wendao_full_unpaid", [8, 8, 0, 4])
	_check(w.wendao_auto_status() == "needs_stones" and hud._status_label.text == Loc.t("hud.desc.wendao_needs_stones") and hud._status_label.get_theme_color("font_color") == Defs.COL_GOLD, "名额八满但寄存不足时状态优先级仍为 needs_stones，不提前报 quota_full")
	_check(hud._advice_panel.visible and hud._advice_label.text == full_unpaid_zero and full_unpaid_zero.contains("炼气名额已满（8 / 8）") and full_unpaid_zero.contains("台内仅 0 / 4 枚灵石") and full_unpaid_zero.contains("候补与寄存会保留"), "HUD 顾问在 needs_stones 且名额满时准确使用 hud.advice.wendao_full_unpaid，同时说明满额与仅有零枚")
	_check(hud._wendao_candidate_label.text == _candidate_label_text(w) and hud._wendao_candidate_label.get_theme_color("font_color") == Defs.COL_GOLD and hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [0, 4]) and hud._wendao_stones_label.get_theme_color("font_color") == UITheme.COL_TEXT and hud._wendao_note.text == note_text and hud._wendao_note.get_theme_color("font_color") == Defs.COL_TEXT_DIM, "满额欠费时面板保留实际候补、灵石 0/4 用常规色，规则因状态尚未到 quota_full 仍为暗色")
	_check(hud._detail_label.text == _expected_detail(w, true) and hud._detail_label.text.contains("炼气弟子名额：8 / 8") and hud._detail_label.text.contains("下一轮问灵：约 30 天后"), "满额欠费详情同时呈现 8/8 与完整三十天周期")
	_check(hud._hint_label.text == m._compute_hint() and hud._hint_label.text == Loc.t("hint.lingpu_built") and str(w.current_guide().get("id", "")) == "lingpu_built", "正常手札已接续灵圃，主提示与 _compute_hint 一致")
	var full_unpaid_scope: Dictionary = _enter_wendao_hint_scope(w)
	m._refresh_hud()
	var capacity_unpaid_zero: String = Loc.tf("hint.wendao_capacity_unpaid", [ninth_name, ninth_root, 8, 8, 0, 4])
	_check(m._compute_hint() == capacity_unpaid_zero and hud._hint_label.text == capacity_unpaid_zero and capacity_unpaid_zero.contains("名额已满（8 / 8）") and capacity_unpaid_zero.contains("灵石 0 / 4 枚会保留"), "主流程在 needs_stones 且名额满时精确使用 hint.wendao_capacity_unpaid，不误用旧 hint")
	_restore_hint_scope(w, full_unpaid_scope)
	m._refresh_hud()

	# 满额仍真实接收供奉至 4/4，但一刻都不提前招收或扣款。
	_check(_load_feed(w, feed_cells, FEED_COUNT) == FEED_COUNT, "满额欠费时四枚灵石已载上相邻灵渠待送入")
	for i in range(1, FEED_COUNT):
		w.step_tick()
		var full_events: Array = _events_of(w.events, "wendao_stone_received")
		var early_recruits: Array = _events_of(w.events, "wendao_recruited")
		_check(int(w.wendao_stones) == i and full_events.size() == 1 and int(full_events[0].get("stored", -1)) == i and early_recruits.is_empty() and w.wendao_candidate == ninth_candidate and w.disciples.size() == 10 and int(w.stats["wendao_recruited"]) == 8, "满额时第 %d 枚仍真实入库至 %d/4，但不招人、不发 wendao_recruited、候补不动" % [i, i])
		m._drain_events()
		m._refresh_hud()
		var unpaid_i: String = Loc.tf("hud.advice.wendao_full_unpaid", [8, 8, i, 4])
		_check(w.wendao_auto_status() == "needs_stones" and hud._advice_label.text == unpaid_i and hud._advice_label.text.contains("台内仅 %d / 4 枚灵石" % i) and hud._status_label.text == Loc.t("hud.desc.wendao_needs_stones") and hud._detail_label.text.contains("炼气弟子名额：8 / 8"), "满额且寄存 %d/4 时 HUD 顾问仍用 full_unpaid 并动态报已有 %d 枚，状态仍 needs_stones" % [i, i])
		_check(hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [i, 4]) and hud._wendao_stones_label.get_theme_color("font_color") == UITheme.COL_TEXT and hud._wendao_note.get_theme_color("font_color") == Defs.COL_TEXT_DIM, "满额欠费寄存 %d/4 灵石 Label 随枚数更新且未满完成色，规则仍暗色" % i)
	var full_unpaid_three_scope: Dictionary = _enter_wendao_hint_scope(w)
	m._refresh_hud()
	var capacity_unpaid_three: String = Loc.tf("hint.wendao_capacity_unpaid", [ninth_name, ninth_root, 8, 8, 3, 4])
	_check(m._compute_hint() == capacity_unpaid_three and hud._hint_label.text == capacity_unpaid_three and capacity_unpaid_three.contains("台内灵石 3 / 4 枚会保留"), "满额寄存 3/4 时主流程 hint 仍精确为 capacity_unpaid，说明三枚会保留、腾位后集齐即自动结缘")
	_restore_hint_scope(w, full_unpaid_three_scope)
	m._refresh_hud()
	w.step_tick()
	var full_events4: Array = _events_of(w.events, "wendao_stone_received")
	var no_recruit_yet: Array = _events_of(w.events, "wendao_recruited")
	_check(int(w.wendao_stones) == 4 and full_events4.size() == 1 and int(full_events4[0].get("stored", -1)) == 4 and no_recruit_yet.is_empty() and w.wendao_candidate == ninth_candidate and w.disciples.size() == 10 and int(w.stats["wendao_recruited"]) == 8 and w.wendao_phase_ticks == 4, "第四枚到账存满 4/4 的同一刻仍被满额挡住：不扣灵石、不清候补、不发事件，仅周期正常走时")
	m._drain_events()
	m._refresh_hud()
	var full_advice: String = Loc.tf("hud.advice.wendao_full", [ninth_name, ninth_root, 8, 8])
	_check(w.wendao_auto_status() == "quota_full" and hud._status_label.text == Loc.t("hud.desc.wendao_full") and hud._status_label.get_theme_color("font_color") == Defs.COL_GOLD, "已存四枚且炼气满额时状态优先级为 quota_full，金色提示名额已满候补与供奉暂存")
	_check(hud._wendao_candidate_label.text == _candidate_label_text(w) and hud._wendao_candidate_label.get_theme_color("font_color") == Defs.COL_GOLD and hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [4, 4]) and hud._wendao_stones_label.get_theme_color("font_color") == Defs.COL_OK, "quota_full 时仍展示实际候补为金色，灵石 4/4 用完成色")
	_check(hud._wendao_note.text == note_text and hud._wendao_note.get_theme_color("font_color") == Defs.COL_GOLD, "quota_full 时规则常显并转为提示金色，说明候补与灵石会保留")
	_check(hud._advice_panel.visible and hud._advice_label.text == full_advice and full_advice.contains("正在候缘，但炼气名额已满（8 / 8）") and full_advice.contains("灵石与候补会保留") and full_advice.contains("腾出名额后会自动结缘"), "HUD 顾问在 quota_full 时点名实际候补与灵根，说明八比八满额、灵石候补保留、腾位自动结缘")
	_check(hud._detail_label.text == _expected_detail(w, true) and hud._detail_label.text.contains("下一轮问灵：约 30 天后") and hud._detail_label.text.contains("炼气弟子名额：8 / 8") and hud._hint_label.text == m._compute_hint() and hud._hint_label.text == Loc.t("hint.lingpu_built"), "quota_full 详情继续显示满额、周期与自动扣四规则，正常流程提示与 _compute_hint 一致")
	var full_scope: Dictionary = _enter_wendao_hint_scope(w)
	m._refresh_hud()
	var capacity_hint: String = Loc.tf("hint.wendao_capacity", [ninth_name, ninth_root, 8, 8, 4, 4])
	_check(m._compute_hint() == capacity_hint and hud._hint_label.text == capacity_hint and capacity_hint.contains("台内寄存灵石 4 / 4 枚会保留"), "quota_full 且已存四枚时主流程 hint 精确为 capacity 分支，说明四枚会保留、腾位后自动结缘")
	_restore_hint_scope(w, full_scope)
	m._refresh_hud()
	await _check_layout(tree, hud, "满额寄存四枚")

	# 模型快进让一名炼气新徒筑基腾出一席：先自然到达 ready，再由下一模拟刻自动扣存石招收，不需新送石。
	var released_index: int = -1
	for i in range(w.disciples.size() - 1, -1, -1):
		if w.disciples[i].realm_tier == 0:
			released_index = i
			break
	_check(released_index >= 2 and w.disciples[released_index].recruited, "满额时选择一位真实在册的炼气新徒作为腾位对象")
	if released_index >= 2:
		w.disciples[released_index].realm_tier = 1
		w.disciples[released_index].realm = "zhuji"
	m._refresh_hud()
	var ready_advice: String = Loc.tf("hud.advice.wendao_ready", [ninth_name, ninth_root, 4])
	_check(w.disciple_count_at_tier(0) == 7 and w.disciple_capacity_for_tier(0) == 8 and w.wendao_stones == 4 and w.wendao_candidate == ninth_candidate and w.wendao_auto_status() == "ready", "一名炼气新徒晋筑基腾出席位后，空位 7/8、存石 4/4 与在座候补使模型自然进入 ready")
	_check(hud._status_label.text == Loc.t("hud.desc.wendao_ready") and hud._status_label.get_theme_color("font_color") == Defs.COL_OK and hud._wendao_candidate_label.text == _candidate_label_text(w) and hud._wendao_candidate_label.get_theme_color("font_color") == Defs.COL_GOLD, "ready 状态显示条件齐备正自动办理结缘并用完成色，候补仍为实际金色文字")
	_check(hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [4, 4]) and hud._wendao_stones_label.get_theme_color("font_color") == Defs.COL_OK and hud._wendao_note.text == note_text and hud._wendao_note.get_theme_color("font_color") == Defs.COL_TEXT_DIM, "ready 时灵石保持 4/4 完成色，规则恢复暗色常显")
	_check(hud._advice_panel.visible and hud._advice_label.text == ready_advice and ready_advice.contains("已就位，台内已备齐 4 枚灵石，正自动办理结缘") and hud._detail_label.text == _expected_detail(w, true) and hud._detail_label.text.contains("炼气弟子名额：7 / 8") and hud._hint_label.text == m._compute_hint() and hud._hint_label.text == Loc.t("hint.lingpu_built"), "ready 时顾问准确声明候补就位、四枚已备齐、正自动办理，详情显示 7/8 空位")
	var ready_scope: Dictionary = _enter_wendao_hint_scope(w)
	m._refresh_hud()
	var ready_hint: String = Loc.tf("hint.wendao_candidate", [ninth_name, ninth_root, ninth_cult, Defs.WENDAO_CULTIVATION_MAX, 4, 4])
	_check(m._compute_hint() == ready_hint and hud._hint_label.text == ready_hint and ready_hint.contains("台内已有灵石 4 / 4 枚") and ready_hint.contains("会自动结缘，无须点击"), "ready 时主流程 hint 点名候补并显示已有 4/4，说明会自动结缘无须点击")
	_restore_hint_scope(w, ready_scope)
	m._refresh_hud()
	var ready_size: int = w.disciples.size()
	w.step_tick()
	var ready_events: Array = _events_of(w.events, "wendao_recruited")
	var ninth_new = w.disciples[ready_size] if w.disciples.size() > ready_size else null
	_check(ready_events.size() == 1 and ready_events[0].get("disciple") == ninth_new and int(ready_events[0].get("spent", -1)) == 4 and _events_of(w.events, "wendao_stone_received").is_empty(), "腾位后的下一模拟刻无需新送石，直接以台内已存四枚完成第九位结缘并发出 spent=4 事件")
	_check(w.wendao_stones == 0 and w.wendao_candidate.is_empty() and w.wendao_phase_ticks == 0 and int(w.stats["wendao_recruited"]) == 9 and w.disciple_count_at_tier(0) == 8 and w.disciple_capacity_for_tier(0) == 8 and w.disciples.size() == ready_size + 1, "第九位结缘后扣清存石、清空候补、重新计时，炼气名额回到 8/8 满额")
	_check(ninth_new != null and ninth_new.recruited and ninth_new.realm_tier == 0 and ninth_new.realm == "lianqi" and ninth_new.profile_id == ninth_pid and ninth_new.spirit_root == ninth_root_id and ninth_new.cultivation == ninth_cult and ninth_new.assigned_room == null and w.disciple_name_at(ready_size) == ninth_name and w.disciple_root_at(ready_size) == ninth_root, "满额期间保留的候补在腾位后原样入册：身份灵根修为一致、仍自炼气起步")
	m._drain_events()
	m._refresh_hud()
	var ninth_toast: String = Loc.tf("toast.wendao_recruited", [ninth_name, ninth_root, 4])
	_check(hud._toast.text == ninth_toast and hud._toast.visible and hud._toast.text.contains(ninth_name) and hud._toast.text.contains(ninth_root) and hud._disciple_labels.size() == w.disciples.size() and hud._disciple_labels[ready_size].visible and hud._disciple_labels[ready_size].text.contains(ninth_name) and hud._disciple_labels[ready_size].text.contains(ninth_root), "腾位自动结缘的真实 toast 与左侧名册同步写出第九位新徒实际姓名与灵根")
	_check(w.guide_done.has("wendao_built") and w.guide_done.has("wendao_recruited") and int(w.guide_done.count("wendao_built")) == 1 and int(w.guide_done.count("wendao_recruited")) == 1 and int(w.stats["wendao_recruited"]) == 9 and int(w.stats["wendao_stones_received"]) == 37, "腾位自动结缘不重复推进手札，累计入库三十七枚（含拆台前已退款的一枚、八轮新供奉与满额期间寄存的四枚）、招募统计九人")

	# 其余三位同样各自腾席、到期、由真实相邻灵渠送满四枚自动入门，直至十二份档案全数结缘。
	while int(w.stats["wendao_recruited"]) < Defs.RECRUIT_NAMES.size():
		var freed_index: int = -1
		for i in range(w.disciples.size() - 1, -1, -1):
			if w.disciples[i].realm_tier == 0:
				freed_index = i
				break
		_check(freed_index >= 2 and w.disciples[freed_index].recruited and w.disciple_count_at_tier(0) == 8, "档案未尽前以模型快进让一名在册炼气新徒晋筑基腾出名额")
		if freed_index < 2:
			break
		w.disciples[freed_index].realm_tier = 1
		w.disciples[freed_index].realm = "zhuji"
		w.wendao_phase_ticks = period - 1
		w.step_tick()
		var late_round: int = int(w.stats["wendao_recruited"]) + 1
		var late_pid: String = str(w.wendao_candidate.get("profile_id", ""))
		var late_name: String = w.wendao_candidate_name()
		var late_root_id: String = w.wendao_candidate_root()
		var late_root: String = Defs.root_name(late_root_id)
		var late_cult: int = int(w.wendao_candidate.get("cultivation", -1))
		var late_size: int = w.disciples.size()
		_check(w.wendao_phase_ticks == 0 and w.wendao_stones == 0 and not w.wendao_candidate.is_empty() and late_pid != "" and late_name == Defs.recruit_name(late_pid) and w.wendao_auto_status() == "needs_stones", "第 %d 位候补在腾出席位后到期测出，实名取自 Defs.recruit_name，未付供奉仍为 needs_stones" % late_round)
		if w.wendao_candidate.is_empty():
			break
		_check(_load_feed(w, feed_cells, FEED_COUNT) == FEED_COUNT, "第 %d 位候补对应的四枚灵石载上相邻灵渠" % late_round)
		for _t in range(FEED_COUNT):
			w.step_tick()
		var late_events: Array = _events_of(w.events, "wendao_recruited")
		var late_added = w.disciples[late_size] if w.disciples.size() > late_size else null
		_check(late_events.size() == 1 and late_events[0].get("disciple") == late_added and int(late_events[0].get("spent", -1)) == 4 and _empty_feed(w, feed_cells), "第 %d 位在第四枚送达时自动发一次 wendao_recruited，spent=4 且灵渠清空" % late_round)
		_check(w.wendao_stones == 0 and w.wendao_candidate.is_empty() and w.wendao_phase_ticks == 0 and int(w.stats["wendao_recruited"]) == late_round and w.disciple_count_at_tier(0) == 8 and w.disciples.size() == late_size + 1, "第 %d 位结缘后扣清四枚、候补清空、周期归零，名册增至 %d 人且炼气占据 %d/8" % [late_round, late_size + 1, w.disciple_count_at_tier(0)])
		_check(late_added != null and late_added.recruited and late_added.realm_tier == 0 and late_added.realm == "lianqi" and late_added.profile_id == late_pid and late_added.spirit_root == late_root_id and late_added.cultivation == late_cult and late_added.assigned_room == null and w.disciple_name_at(late_size) == late_name and w.disciple_root_at(late_size) == late_root, "第 %d 位新徒身份、灵根、修为与到期候补一致，自炼气起步且有实际姓名与灵根" % late_round)
		m._drain_events()
		m._refresh_hud()
		var late_toast: String = Loc.tf("toast.wendao_recruited", [late_name, late_root, 4])
		_check(hud._toast.text == late_toast and hud._toast.visible and hud._disciple_labels.size() == w.disciples.size() and hud._disciple_labels[late_size].visible and hud._disciple_labels[late_size].text.contains(late_name) and hud._disciple_labels[late_size].text.contains(late_root), "第 %d 位的主流程 toast 与名册按 Loc 格式同步显示实际姓名、灵根" % late_round)

	# roster_exhausted：十二份实名档案全数结缘后的极限终态，由真实 HUD 刷新并核对保留余石。
	_check(int(w.stats["wendao_recruited"]) == 12 and w.disciples.size() == 14 and w.disciple_count_at_tier(0) == 8 and w.wendao_candidate.is_empty() and w.wendao_stones == 0 and w.wendao_phase_ticks == 0 and w._wendao_available_profile_ids().is_empty(), "极限快进走完十二轮：十四人名册、十二位新徒全部结缘、炼气八比八、候补空且无可用实名档案")
	var seen_profiles: Dictionary = {}
	var recruits_valid: bool = true
	var originals_valid: bool = w.disciples.size() == 14 and not w.disciples[0].recruited and not w.disciples[1].recruited and w.disciples[0].profile_id == str(Defs.DISCIPLE_DEFS[0]["id"]) and w.disciples[1].profile_id == str(Defs.DISCIPLE_DEFS[1]["id"])
	for i in range(2, w.disciples.size()):
		var d = w.disciples[i]
		var pid: String = str(d.profile_id)
		recruits_valid = recruits_valid and d.recruited and d.index == i and Defs.recruit_profile_ids().has(pid) and not seen_profiles.has(pid) and str(d.realm) in ["lianqi", "zhuji"] and d.assigned_room == null
		seen_profiles[pid] = true
	var all_profiles_covered: bool = true
	for pid in Defs.recruit_profile_ids():
		all_profiles_covered = all_profiles_covered and seen_profiles.has(str(pid))
	_check(recruits_valid and originals_valid and all_profiles_covered and seen_profiles.size() == 12, "十二位新徒身份全部唯一且恰好覆盖 Defs 的十二份实名档案，原清岚、砚舟档案不被替换")
	_check(w.wendao_auto_status() == "roster_exhausted" and hud._wendao_candidate_label.text == _candidate_exhausted_text() and hud._wendao_candidate_label.text.contains("十二份实名档案，皆已结缘") and hud._wendao_candidate_label.get_theme_color("font_color") == Defs.COL_GOLD, "档案耗尽时模型为 roster_exhausted，候选 Label 改为十二实名皆结缘、无新候补但保留弟子与灵石")
	_check(hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [0, 4]) and hud._wendao_stones_label.get_theme_color("font_color") == UITheme.COL_TEXT and hud._wendao_note.text == note_text and hud._wendao_note.get_theme_color("font_color") == Defs.COL_TEXT_DIM, "档案尽时仍明确显示寄存 0/4，规则继续暗色常显且未误标 quota_full")
	_check(hud._status_label.text == Loc.t("hud.desc.wendao_exhausted") and hud._status_label.get_theme_color("font_color") == Defs.COL_GOLD, "roster_exhausted 状态显示档案已尽、无缘再候并用提示金色")
	var exhausted_advice: String = Loc.t("hud.advice.wendao_exhausted")
	_check(hud._advice_panel.visible and hud._advice_label.text == exhausted_advice and exhausted_advice.contains("十二份实名档案均已结缘") and exhausted_advice.contains("不会再测出候补，也不会再扣灵石") and exhausted_advice.contains("拆除时随返还物退回储物戒"), "耗尽建议说明不再测候补或扣石，余石保留并在拆台时退回储物戒")
	_check(hud._detail_label.text == _expected_detail(w, false) and not hud._detail_label.text.contains("下一轮问灵") and hud._detail_label.text.contains("炼气弟子名额：8 / 8") and hud._detail_label.text.contains(Loc.tf("hud.desc.wendao_rule", [30, 4])) and hud._hint_label.text == m._compute_hint() and hud._hint_label.text == Loc.t("hint.lingpu_built"), "耗尽详情不再给下一轮倒数，仅列 8/8 名额与周期规则；正常灵圃提示仍匹配 _compute_hint")

	# 模型置入余石四枚：roster_exhausted 优先级高于已存满及满额，且真实 tick 不再扣石或招人。
	var exhausted_scope: Dictionary = _enter_wendao_hint_scope(w)
	w.wendao_stones = Defs.WENDAO_RECRUIT_COST
	m._refresh_hud()
	var exhausted_hint: String = Loc.t("hint.wendao_exhausted")
	_check(w.wendao_auto_status() == "roster_exhausted" and hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [4, 4]) and hud._wendao_stones_label.get_theme_color("font_color") == Defs.COL_OK, "档案已尽即使台内留有四枚，状态仍为 roster_exhausted，灵石 4/4 保持完成色")
	_check(hud._wendao_candidate_label.text == _candidate_exhausted_text() and hud._wendao_candidate_label.get_theme_color("font_color") == Defs.COL_GOLD and hud._wendao_note.text == note_text and hud._wendao_note.get_theme_color("font_color") == Defs.COL_TEXT_DIM and hud._status_label.text == Loc.t("hud.desc.wendao_exhausted") and hud._status_label.get_theme_color("font_color") == Defs.COL_GOLD and hud._advice_label.text == exhausted_advice and hud._detail_label.text == _expected_detail(w, false), "余石四枚时耗尽面板仍保留档案尽文案、完成色灵石、暗色规则、金色耗尽状态、原建议与无倒计时详情")
	_check(m._compute_hint() == exhausted_hint and hud._hint_label.text == exhausted_hint and exhausted_hint.contains("十二份实名档案均已结缘") and exhausted_hint.contains("不会再有候补或自动扣石") and exhausted_hint.contains("拆除问道台时返还"), "roster_exhausted 在问道目标下的主流程 hint 精确说明不再候补或扣石、余石拆台返还")
	w.step_tick()
	var exhausted_events: Array = _events_of(w.events, "wendao_recruited")
	_check(w.wendao_stones == 4 and w.wendao_candidate.is_empty() and w.disciples.size() == 14 and int(w.stats["wendao_recruited"]) == 0 and exhausted_events.is_empty() and w.wendao_phase_ticks == 1, "极限终态真实再走一模拟刻：四枚余石一分不扣、无新候补、无第十三位新徒、无 wendao_recruited（探针期间招募统计暂置零用于手札分支，周期仍走一刻）")
	m._drain_events()
	m._refresh_hud()
	_check(w.wendao_auto_status() == "roster_exhausted" and hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [4, 4]) and hud._wendao_candidate_label.text == _candidate_exhausted_text() and hud._advice_label.text == exhausted_advice and hud._hint_label.text == exhausted_hint and m._compute_hint() == exhausted_hint, "走时后再刷新 HUD，余石仍四枚且耗尽状态、建议、提示完整保留")
	await _check_layout(tree, hud, "十二档案耗尽留四枚")
	_restore_hint_scope(w, exhausted_scope)
	w.wendao_stones = 0
	m._refresh_hud()
	_check(int(w.stats["wendao_recruited"]) == 12 and w.disciples.size() == 14 and str(w.current_guide().get("id", "")) == "lingpu_built" and w.wendao_auto_status() == "roster_exhausted" and hud._hint_label.text == m._compute_hint() and hud._hint_label.text == Loc.t("hint.lingpu_built") and hud._wendao_stones_label.text == Loc.tf("hud.wendao.stones", [0, 4]), "移除探针并归零夹具余石后，招募统计与终态恢复，世界仍处耗尽终态且正常手札提示与真实主流程一致")
	m.set_process(true)


func _check_layout(tree: SceneTree, hud, state_label: String) -> void:
	var default_scale: float = hud.ui_scale_factor()
	for scale_percent in [75, 90, 100, 110, 125]:
		hud.set_ui_scale(float(scale_percent) / 100.0 * 0.8)
		await tree.process_frame
		await tree.process_frame
		await tree.process_frame
		var root_rect: Rect2 = hud._root.get_global_rect()
		var scroll_rect: Rect2 = hud._sel_scroll.get_global_rect()
		var panel_rect: Rect2 = hud._sel_panel.get_global_rect()
		var panel_min: Vector2 = hud._sel_panel.get_combined_minimum_size()
		var toolbar_top: float = hud._toolbar.get_global_rect().position.y
		var shown: bool = hud._sel_panel.is_visible_in_tree() and hud._sel_scroll.is_visible_in_tree() and hud._wendao_box.is_visible_in_tree() and hud._advice_panel.is_visible_in_tree()
		_check(shown and hud._wendao_box.get_child_count() == 4 and not _contains_control(hud._wendao_box, true) and not _contains_control(hud._wendao_box, false), "%s %d%% 只读面板、候选区、规则与建议同屏可见且仍无按钮或网格" % [state_label, scale_percent])
		_check(panel_min.x <= hud._sel_scroll.size.x + 0.5 and panel_rect.end.x <= root_rect.end.x + 0.5 and scroll_rect.end.x <= root_rect.end.x + 0.5 and scroll_rect.end.y <= toolbar_top + 0.5, "%s %d%% 右栏面板不横向撑破滚动视口或根视口，滚动区底缘不压底部工具栏" % [state_label, scale_percent])
		if scale_percent == 100:
			_check(not hud._sel_scroll.get_v_scroll_bar().visible and panel_rect.size.y + 0.5 >= panel_min.y * hud.ui_scale_factor() and panel_rect.end.y <= toolbar_top + 0.5, "%s 100%% 默认窗口下整块规则、建议、候补与灵石提示直接完整显示，无需纵向滚动" % state_label)
		_check(panel_rect.end.x <= scroll_rect.end.x + hud._sel_scroll.scroll_horizontal + 1.0 and hud._sel_scroll.scroll_horizontal == 0, "%s %d%% 面板右缘不越过滚动内容区且无横向滚动偏移" % [state_label, scale_percent])
		var labels: Array = [hud._wendao_candidate_label, hud._wendao_stones_label, hud._wendao_note, hud._status_label, hud._advice_label]
		var roles: Array = ["候选", "灵石", "规则note", "状态", "建议"]
		for idx in range(labels.size()):
			var label: Label = labels[idx]
			var rect: Rect2 = label.get_global_rect()
			var min_size: Vector2 = label.get_combined_minimum_size()
			# 全局矩形已乘 HUD 缩放，而内容最小尺寸是逻辑像素，统一换算后再比。
			var min_global: Vector2 = min_size * hud.ui_scale_factor()
			var line_count: int = label.get_line_count()
			var visible_lines: int = label.get_visible_line_count()
			var text_fits: bool = label.is_visible_in_tree() and not label.text.is_empty() and rect.size.x + 0.5 >= min_global.x and rect.size.y + 0.5 >= min_global.y and line_count > 0 and visible_lines == line_count
			var inside: bool = rect.position.x >= scroll_rect.position.x - 0.5 and rect.end.x <= scroll_rect.end.x + 0.5 and rect.position.y >= scroll_rect.position.y - 0.5 and rect.end.y <= scroll_rect.end.y + 0.5 and rect.position.x >= panel_rect.position.x - 0.5 and rect.end.x <= panel_rect.end.x + 0.5 and rect.position.y >= panel_rect.position.y - 0.5 and rect.end.y <= panel_rect.end.y + 0.5 and rect.end.x <= root_rect.end.x + 0.5 and rect.end.y <= toolbar_top + 0.5
			_check(text_fits and inside, "%s %d%% %s Label 无裁切且不越过右栏/滚动区（rect=%s min=%s×scale=%s lines=%d/%d scroll=%s panel=%s root=%s toolbar_y=%.1f）" % [state_label, scale_percent, roles[idx], str(rect), str(min_size), str(min_global), visible_lines, line_count, str(scroll_rect), str(panel_rect), str(root_rect), toolbar_top])
	hud.set_ui_scale(default_scale)
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame
