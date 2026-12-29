extends RefCounted
## 储物戒入口：25格可视库存、逐份送回炉前，以及实际品阶命名。

const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")
const StorageRingScript := preload("res://scripts/sim/storage_ring.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")

const TEST_DIR := "res://_tmp/storage_access_ui"
const SETTINGS_PATH := "res://_tmp/storage_access_ui_settings.json"
# 炼气开放区 START 内的空闲地块（避开灵眼·甲与青芽圃）。
const FURNACE_TILE := Vector2i(30, 26)
const WORKSHOP_TILE := Vector2i(34, 26)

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


func _count(haystack: String, needle: String) -> int:
	return haystack.count(needle)


func _last_toast(m) -> String:
	return str(m.hud._toast.text) if m.hud != null and m.hud._toast != null else ""


func _test_ring_model() -> void:
	var ring = StorageRingScript.new()
	_check(ring.used_slots() == 0 and ring.free_slots() == 25, "基础储物戒为25格")
	_check(ring.add("qi", 101) and ring.count("qi") == 101 and ring.used_slots() == 2, "同物超一造就占两格")
	_check(ring.add("lingye", 1) and ring.used_slots() == 3, "不同类另占一格")
	_check(ring.take_one("lingye") and ring.count("lingye") == 0 and ring.used_slots() == 2, "取走最后一份后释放整格")
	_check(ring.take_one("qi") and ring.count("qi") == 100 and ring.used_slots() == 1, "取回只扣一份；余量仍满一格")
	_check(not ring.take_one("lingye") and not ring.take_one("not_an_item") and ring.count("qi") == 100, "空堆或未知物品取回失败且不改变余量")
	_check(not ring.add("qi", 0) and not ring.add("qi", -1) and ring.count("qi") == 100, "零或负数入库被拒绝")
	_check(not ring.add_many({"qi": 1, "lingshi": 0}) and ring.count("qi") == 100 and ring.count("lingshi") == 0, "批量入库整笔校验，不部分写入")
	_check(not ring.add("qi", 2401) and ring.count("qi") == 100, "要新增25格却仅余24格时拒绝")
	var full = StorageRingScript.new()
	_check(full.add("qi", 2500) and full.used_slots() == 25 and full.free_slots() == 0, "2500份恰好铺满25格")
	_check(not full.add("lingye", 1) and not full.can_add("qi", 1), "满戒不能挤入新一类或新增同物堆格")
	_check(full.take_one("qi") and full.count("qi") == 2499 and full.used_slots() == 25, "满堆减一不改变格数")
	var copy = StorageRingScript.new()
	_check(copy.restore(ring.to_save()) and copy.count("qi") == 100 and copy.used_slots() == 1, "取回后的余量按原堆恢复")


func _test_sim_returns() -> void:
	var w = SimWorld.new()
	_set_caskets(w, 8)
	w.sect_first_breakthrough_done = true
	w._unlock_m3_fields()
	w.stats.wendao_built = 1
	var furnace = w.place_building("danlu", FURNACE_TILE)
	var workshop = w.place_building(Defs.TIANGONG_KIND, WORKSHOP_TILE)
	_check(furnace != null and workshop != null and furnace.recipe_id == "" and workshop.recipe_id == "zaoxia", "丹炉初建空方，天工阁已有凡阶营造匣配方")
	_check(w.storage_ring.add_many({"lingye": 3, "qingya_cao": 1, "lingshi": 3, "qi": 2}), "夹具把待送原料放入隔离世界的储物戒")
	_check(w.ring_return_block_reason(null, "lingye") == "invalid_target" and w.ring_return_block_reason(furnace, "unknown") == "unknown_item", "无目标或未知物品有明确拒绝原因")
	_check(w.ring_return_block_reason(furnace, "lingshi") == "recipe_unselected", "丹炉未选方时即便库存有料也不能送进炉前")
	_check(not w.return_ring_item(furnace, "lingshi") and w.storage_ring.count("lingshi") == 3 and int(furnace.input_buf.get("lingshi", 0)) == 0, "空方送回拒绝且库存、炉前逐项不变")
	_check(w.set_danlu_recipe(furnace, "juqi_dan"), "丹炉手选炼制聚气丹")
	_check(w.ring_return_block_reason(furnace, "lingshi") == "not_accepted" and w.ring_return_block_reason(furnace, "qi") == "not_accepted", "已选方也不收灵石或灵气")
	_check(w.storage_ring.add("juqi_dan", 1) and w.ring_return_block_reason(furnace, "juqi_dan") == "not_accepted", "丹成品虽可见于库存，却不在当前方原料清单，不能作为原料送回")
	_check(w.ring_return_block_reason(furnace, "lingye") == "" and w.ring_return_block_reason(furnace, "qingya_cao") == "", "当前方需要的两类回收料可送回")
	_check(w.return_ring_item(furnace, "lingye") and w.storage_ring.count("lingye") == 2 and int(furnace.input_buf["lingye"]) == 1 and furnace.crafting == false, "送回一份只从戒指扣一份进炉前，不直接开炼")
	var ev: Dictionary = w.events[w.events.size() - 1]
	_check(str(ev.get("type", "")) == "ring_item_returned" and str(ev.get("item", "")) == "lingye" and str(ev.get("kind", "")) == "danlu" and int(ev.get("held", 0)) == 1 and ev.get("origin", Vector2i.ZERO) == furnace.origin, "送回事件指明原料、炉型、位置和炉前现量")
	_check(w.return_ring_item(furnace, "qingya_cao") and w.storage_ring.count("qingya_cao") == 0 and int(furnace.input_buf["qingya_cao"]) == 1 and _count(str(w.events[w.events.size() - 1].get("type", "")), "ring_item_returned") == 1, "另一种已选方原料可继续手动送回")
	_check(w.ring_return_block_reason(furnace, "qingya_cao") == "empty" and not w.return_ring_item(furnace, "qingya_cao"), "送完后空堆拒绝且不再产生事件")
	w.step_tick()
	_check(furnace.crafting and furnace.active_recipe_id == "juqi_dan" and int(furnace.input_buf["lingye"]) == 0 and w.storage_ring.count("lingye") == 2, "实际开炉后按丹方消耗炉前原料，只动炉前，不自动补齐或多扣戒指")
	for i in range(59):
		w.step_tick()
	_check(not furnace.crafting and int(furnace.output_buf.get("juqi_dan", 0)) == 1, "手动送料的两类原料照常炼成一枚聚气丹")
	_check(w.ring_return_block_reason(workshop, "lingshi") == "" and w.ring_return_block_reason(workshop, "lingye") == "not_accepted", "天工阁只接受带品阶营造匣配方所需的灵石")
	_check(w.return_ring_item(workshop, "lingshi") and w.return_ring_item(workshop, "lingshi"), "天工阁可逐份送回两份灵石")
	_check(w.storage_ring.count("lingshi") == 1 and int(workshop.input_buf["lingshi"]) == 2 and not workshop.crafting, "每次只送一份，达两份仍等真实开炉刻")
	var wallet_before: int = int(w.casket_count())
	w.step_tick()
	_check(workshop.crafting and workshop.active_recipe_id == "zaoxia" and int(workshop.input_buf["lingshi"]) == 0 and w.storage_ring.count("lingshi") == 1, "天工阁手动送料后确实开工，第三枚灵石仍留在戒中")
	for i in range(239):
		w.step_tick()
	_check(not workshop.crafting and int(w.casket_count()) == wallet_before + 1 and w.storage_ring.count("lingshi") == 1 and int(workshop.input_buf["lingshi"]) == 0, "凡阶营造匣炼成后直接入匣库，不把未送回的库存吞进炉里")
	_check(w.storage_ring.add("lingshi", 10) and w.storage_ring.count("lingshi") == 11, "夹具补料以验证炉前上限，不改规则")
	for i in range(4):
		_check(w.return_ring_item(workshop, "lingshi"), "剩余灵石可继续逐份送")
	_check(int(workshop.input_buf["lingshi"]) == 4 and w.ring_return_block_reason(workshop, "lingshi") == "input_full" and not w.return_ring_item(workshop, "lingshi") and int(workshop.input_buf["lingshi"]) == 4 and w.storage_ring.count("lingshi") == 7, "炉前同类原料满4份后拒绝第五份，库存保持原数")
	w.step_tick()
	_check(workshop.crafting and int(workshop.input_buf["lingshi"]) == 2 and w.storage_ring.count("lingshi") == 7 and w.ring_return_block_reason(workshop, "lingshi") == "", "炉前满四后开工只扣本炉两份；戒中剩余料仍可继续补入以衔接下一炉")
	var saved: Dictionary = w.to_save_dict()
	var restored = SimWorld.new()
	_check(restored.restore_from_save_dict(saved), "含炉前手送原料与在炼天工阁的存档可恢复")
	_check(restored.storage_ring.count("lingye") == 2 and restored.storage_ring.count("qi") == 2 and restored.storage_ring.count("lingshi") == 7 and restored.storage_ring.count("juqi_dan") == 1 and restored.storage_ring.used_slots() == 5, "读档后尚未送回的原料与营造匣仍按五格保留")


func _slot_state(panel, index: int) -> String:
	if index < 0 or index >= panel._slots.size():
		return "missing"
	return str(panel._slots[index].get_meta("item_id", "empty"))


func _test_ring_layout(hud, tree: SceneTree) -> void:
	var old_size: Vector2 = hud._root.size
	for factor in [0.6, 0.72, 0.8, 0.88, 1.0]:
		hud._root.size = Vector2(640.0, 360.0) / factor
		hud._layout_toolbar()
		hud._layout_ring_panel()
		hud._ring_panel.reset_size()
		await tree.process_frame
		var ring_rect: Rect2 = hud._ring_panel.get_global_rect()
		var tool_rect: Rect2 = hud._toolbar.get_global_rect()
		var root_rect: Rect2 = hud._root.get_global_rect()
		_check(is_equal_approx(hud._root.size.x, 640.0 / factor) and ring_rect.position.x >= root_rect.position.x - 0.5 and ring_rect.end.x <= root_rect.end.x + 0.5, "缩放%.0f%%：玉简横向完整处于逻辑视口内" % (factor * 125.0))
		_check(ring_rect.end.y <= tool_rect.position.y + 0.5 and tool_rect.end.y <= root_rect.end.y + 0.5, "缩放%.0f%%：玉简不压住底部工具栏" % (factor * 125.0))
	hud._root.size = old_size
	hud._layout_toolbar()
	hud._layout_ring_panel()


func _run_main(tree: SceneTree, m) -> void:
	_check(m.start_new_game(false), "储物戒可访问性从真实新开局取证")
	var w = m.world
	var hud = m.hud
	m.set_process(false)
	hud.reset_transient_state()
	await tree.process_frame
	await tree.process_frame
	m._refresh_hud()
	_check(hud._ring_button != null and hud._ring_button.visible and hud._ring_button.text == "储物戒 1/25", "开局顶栏显示储物戒真实容量，初始六枚营造匣占一格")
	_check(not hud._ring_button.tooltip_text.is_empty() and not hud.is_ring_panel_open(), "入口有用途提示，初始不遮挡场景")
	_check(Defs.recipe_name("zaoxia") == "凡阶营造匣" and not Defs.recipe_name("zaoxia").contains("炼制") and Defs.item_name("creation_casket") == "凡阶营造匣", "珍宝配方采用实际品阶名，与物品同名且不带动作前缀")
	hud._ring_button.pressed.emit()
	_check(hud.is_ring_panel_open() and hud._ring_panel._slots.size() == 25 and hud._ring_panel._grid.columns == 5, "真实顶栏按钮打开5×5的25格玉简")
	_check(hud._ring_panel._used_label.text == "已用 1/25 格" and hud._ring_panel._hint_label.text == Loc.t("hud.ring.hint_none"), "开局只显示营造匣真实占格与选中目标提示")
	var casket_slot: Button = hud._ring_panel._slots[0]
	_check(_slot_state(hud._ring_panel, 0) == Defs.CASKET_OUTPUT and hud._ring_panel._slot_amounts[0] == 6 and casket_slot.disabled and casket_slot.get_node("ItemIcon").texture != null and casket_slot.get_node("StackCount").text == "×6" and casket_slot.tooltip_text == Loc.tf("hud.ring.slot_casket", ["凡阶营造匣", 6]), "初始六枚营造匣以真实图标和堆叠数展示，不伪装成可送回原料")
	_check(not hud._ring_panel._item_buttons.has(Defs.CASKET_OUTPUT), "营造匣留在戒内用于建造，不是可逐份送进炉前的原料")
	var empty_slots: bool = true
	for idx in range(1, 25):
		if not hud._ring_panel._slots[idx].disabled or hud._ring_panel._slots[idx].text != "◇" or not hud._ring_panel._slots[idx].tooltip_text.is_empty():
			empty_slots = false
	_check(empty_slots, "其余24格都是不可点的空位，不伪装成已有物品")
	_check(hud._ring_panel._target_label.text == Loc.t("hud.ring.target_none"), "无选中时仍可查库存，但明确提示没有送回目标")
	_check(Loc.t("hud.ring.rule").contains("营造匣也在此处") and Loc.t("hud.ring.rule").contains("建造自动扣1枚") and Loc.t("hud.ring.rule").contains("满格时新匣暂存"), "玉简直接说明营造匣入戒、建造扣除和满格暂存边界")
	hud._ring_button.pressed.emit()
	_check(not hud.is_ring_panel_open(), "再次点击顶栏入口可合上，不需要猜快捷键")

	m._handle_key(_key(KEY_3))
	m._on_left_click_tile(FURNACE_TILE)
	m._on_left_click_tile(FURNACE_TILE)
	var furnace = w.building_at(FURNACE_TILE)
	_check(furnace != null and furnace.kind == "danlu" and furnace.recipe_id == "" and m.selected == furnace, "真实地图操作新建并选中无默认丹方的丹炉")
	_check(w.storage_ring.add_many({"qi": 101, "lingye": 2, "qingya_cao": 1, "chiyang_hua": 1, "lingshi": 2, "juqi_dan": 1}), "测试库存含跨堆灵气与五种药材、丹丸和灵石")
	m._refresh_hud()
	_check(hud._ring_button.text == "储物戒 8/25", "加入多堆物品后顶栏实时显示含营造匣的八格")
	hud._ring_button.pressed.emit()
	var panel = hud._ring_panel
	_check(panel.visible and panel._used_label.text == "已用 8/25 格", "打开玉简读到实时占格")
	_check(_slot_state(panel, 0) == Defs.CASKET_OUTPUT and panel._slot_amounts[0] == 5 and _slot_state(panel, 1) == "qi" and panel._slot_amounts[1] == 100 and panel._slot_amounts[2] == 1 and _slot_state(panel, 3) == "lingye" and _slot_state(panel, 5) == "chiyang_hua" and _slot_state(panel, 6) == "juqi_dan" and _slot_state(panel, 7) == "lingshi" and panel._slot_amounts[7] == 2, "营造匣居首并反映建炉后的余量，101份灵气按上限拆两格，其余各占一格")
	_check(panel._slots[1].get_node("ItemIcon").texture != null and panel._slots[1].get_node("ItemIcon").visible and panel._slots[1].get_node("StackCount").text == "×100" and panel._slots[1].get_node("StackCount").visible, "非空格显示真实物品图标与右下角堆叠数量")
	_check(_slot_state(panel, 9) == "empty" and panel._slots[9].text == "◇" and panel._slots[9].get_node("ItemIcon").texture == null and not panel._slots[9].get_node("StackCount").visible, "第九格以后保留清楚的暗色空位")
	_check(panel._item_buttons.is_empty() and panel._slots[1].disabled and panel._target_label.text.contains("丹炉") and panel._target_label.text.contains("尚未选方"), "选中丹炉后若尚未选方，清楚提示先选方，亮起的可送原料格为空")
	_check(panel._slots[1].tooltip_text.contains("丹炉尚未选择丹方") and panel._slots[1].get_node("ItemIcon").modulate.a < 0.6, "未选方时不可点的原料格有明确原因并降亮显示")

	hud._recipe_buttons[0].pressed.emit()
	_check(furnace.recipe_id == "juqi_dan" and panel.visible and panel._target_label.text == Loc.tf("hud.ring.target_ready", ["丹炉", Defs.recipe_name("juqi_dan")]), "通过真实丹方按钮选择炼制聚气丹，打开的储物戒立即更新送回目标")
	_check(panel._slot_items.size() == 8 and panel._item_buttons.size() == 2 and panel._item_buttons.has("lingye") and panel._item_buttons.has("qingya_cao") and not panel._item_buttons.has(Defs.CASKET_OUTPUT), "仅当前丹方所需的灵液与青芽草两格点亮，营造匣不参与逐份送回，其他原料仍灰显")
	_check(panel._slots[3].tooltip_text.contains("点击送回一份") and panel._slots[1].tooltip_text.contains("不是当前方需要的原料") and panel._slots[6].tooltip_text.contains("不是当前方需要的原料") and panel._slots[8].disabled and not panel._slots[0].get_node("ItemIcon").modulate.a < 0.6, "可送格与不可送格分别说明；丹丸不可送回，营造匣始终明亮")
	panel._item_buttons["lingye"][0].pressed.emit()
	_check(w.storage_ring.count("lingye") == 1 and int(furnace.input_buf["lingye"]) == 1 and _last_toast(m) == Loc.tf("toast.ring_item_returned", ["灵液", "丹炉", 1, 4]), "点灵液图标一次，戒指减一份、炉前加一份，并用日志确认接收位置和现量")
	_check(panel.visible and panel._slot_amounts[3] == 1 and panel._used_label.text == "已用 8/25 格" and panel._slots[3].disabled == false, "堆叠只少一份不改变占格，送完前格子仍亮")
	panel._item_buttons["lingye"][0].pressed.emit()
	_check(w.storage_ring.count("lingye") == 0 and int(furnace.input_buf["lingye"]) == 2 and panel._used_label.text == "已用 7/25 格" and panel._slot_items.size() == 7 and _slot_state(panel, 3) == "qingya_cao" and _slot_state(panel, 7) == "empty" and _slot_state(panel, 0) == Defs.CASKET_OUTPUT, "取尽灵液后整格清空，后面库存前移、用量同步减一且戒内营造匣保留")
	_check(_last_toast(m) == Loc.tf("toast.ring_item_returned", ["灵液", "丹炉", 2, 4]) and not panel._item_buttons.has("lingye"), "第二份灵液入炉后回执现量二，灵液不再出现在可点格")
	panel._item_buttons["qingya_cao"][0].pressed.emit()
	_check(int(furnace.input_buf["lingye"]) == 2 and int(furnace.input_buf["qingya_cao"]) == 1 and w.storage_ring.count("qingya_cao") == 0 and not furnace.crafting, "送齐一类与另一类各到炉前，等待下一真实刻才自动开炉")
	_check(hud._status_label.text == Loc.t("hud.desc.state_machine_ready") and hud._status_label.text == "状态：空闲，原料齐备待开工", "炉况只报告齐料待开工，不与配方名重复")
	var detail: String = hud._detail_label.text
	_check(_count(detail, "炼制配方：") == 1 and _count(detail, "炼制配方：炼制聚气丹") == 1 and not hud._status_label.text.contains("配方"), "丹炉详情首行只出现一次炼制配方：炼制聚气丹，状态没有第二份同名配方或动作叠词")
	_check(detail.contains("聚气丹 0/1") and detail.contains("储物戒："), "同一详情仍具原料与产出说明，并让戒指余量有上下文")

	w.step_tick()
	m._refresh_hud()
	_check(furnace.crafting and furnace.active_recipe_id == "juqi_dan" and panel.visible and panel._target_label.text == Loc.tf("hud.ring.target_ready", ["丹炉", Defs.recipe_name("juqi_dan")]) and panel._slots[2].disabled, "手动送料后真实开炉，炉况实时入在炼且目标只说明正在炼的方；不产出的库存变灰")
	_check(hud._status_label.text.contains("炼制或生长中") and not hud._status_label.text.contains("炼制配方") and _count(hud._detail_label.text, "炼制配方：") == 1, "在炼仅显示进度，不出现重复配方行")
	for i in range(59):
		w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(not furnace.crafting and int(furnace.output_buf.get("juqi_dan", 0)) == 1 and panel.visible, "聚气丹在六十刻炼成，打开的面板不会自行消失")
	_check(hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and not hud._status_label.text.contains("配方") and _count(hud._detail_label.text, "炼制配方：") == 1, "炼成后空闲只说明等待原料，配方仍仅在详情出现一次")

	w.stats.wendao_built = 1
	m._refresh_hud()
	m._handle_key(_key(KEY_7))
	m._on_left_click_tile(WORKSHOP_TILE)
	var workshop = w.building_at(WORKSHOP_TILE)
	m._refresh_hud()
	_check(workshop != null and workshop.kind == Defs.TIANGONG_KIND and panel.visible and panel._target_label.text == Loc.tf("hud.ring.target_ready", ["天工阁", "凡阶营造匣"]), "用实际地图快捷键落成天工阁，已开玉简立刻显示配方：凡阶营造匣")
	_check(panel._item_buttons.size() == 1 and panel._item_buttons.has("lingshi") and panel._item_buttons["lingshi"][0].tooltip_text.contains("灵石 ×2"), "天工阁只点亮可用的灵石堆，并显示点击可送回一份")
	panel._item_buttons["lingshi"][0].pressed.emit()
	_check(int(workshop.input_buf["lingshi"]) == 1 and w.storage_ring.count("lingshi") == 1 and _last_toast(m) == Loc.tf("toast.ring_item_returned", ["灵石", "天工阁", 1, 4]), "点一次只将一份灵石送到天工阁炉前，日志写明品类、设施、一之四")
	panel._item_buttons["lingshi"][0].pressed.emit()
	_check(int(workshop.input_buf["lingshi"]) == 2 and w.storage_ring.count("lingshi") == 0 and not workshop.crafting and _last_toast(m) == Loc.tf("toast.ring_item_returned", ["灵石", "天工阁", 2, 4]), "第二份灵石到炉前恰好满足凡阶营造匣配方，未点前不提前开炼")
	_check(hud._status_label.text == Loc.t("hud.desc.state_machine_ready") and _count(hud._detail_label.text, "凡阶营造匣") >= 1 and not hud._status_label.text.contains("凡阶营造匣"), "天工阁状态不重复显示配方或品阶名称")
	_check(_count(hud._detail_label.text, "炼制配方：") == 1 and hud._detail_label.text.contains("炼制配方：凡阶营造匣") and not hud._detail_label.text.contains("炼制凡阶营造匣") and not hud._detail_label.text.contains("炼制配方：炼制"), "天工阁只出现一行“炼制配方：凡阶营造匣”，没有‘炼制炼制’或动作名和物品名各一行")
	_check(hud._ring_button.text == "储物戒 5/25" and panel._used_label.text == "已用 5/25 格", "已送走的灵石从戒指和顶栏释放整格，营造匣与其余库存共保留五格")
	var wallet_before: int = int(w.casket_count())
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(workshop.crafting and int(workshop.input_buf["lingshi"]) == 0 and w.storage_ring.count("lingshi") == 0 and hud._status_label.text.contains("炼制或生长中") and _count(hud._detail_label.text, "炼制配方：") == 1, "天工阁开工后只扣炉前两份，戒中仅余的其他物品原样保留，状态不重复配方")
	for i in range(239):
		w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(not workshop.crafting and int(w.casket_count()) == wallet_before + 1 and _last_toast(m) == Loc.tf("toast.casket_crafted", [1, int(w.casket_count())]) and _last_toast(m).contains("已入储物戒") and _last_toast(m).contains("现有 %d 枚" % int(w.casket_count())) and _slot_state(panel, 0) == Defs.CASKET_OUTPUT and panel._used_label.text == "已用 5/25 格", "凡阶营造匣礼成直接叠入戒内已有堆，回执报真实数量且不另占一格")
	_check(hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and not hud._status_label.text.contains("配方") and _count(hud._detail_label.text, "炼制配方：凡阶营造匣") == 1, "出完一炉后状态报告等待原料，详情中凡阶营造匣配方仍只一行")
	_check(panel.visible and panel._item_buttons.is_empty() and not panel._slot_items.is_empty(), "炼完后天工阁不再接受灵石以外当前方所需料，戒中物品仍能浏览但不能误送")

	panel._close_button.pressed.emit()
	_check(not panel.visible and not hud._ring_button.button_pressed, "玉简合上按钮真实关闭并复位顶栏高亮")
	hud._on_codex_pressed()
	_check(hud.is_codex_open(), "宗门志仍可从顶栏打开")
	hud._ring_button.pressed.emit()
	_check(hud.is_ring_panel_open() and not hud.is_codex_open(), "打开储物戒时自动合上宗门志，两层不叠在一起")
	hud._ring_button.pressed.emit()
	hud.toggle_guide()
	_check(hud._guide_expanded and not hud.is_ring_panel_open(), "展开手札时自动合上储物戒")
	hud._ring_button.pressed.emit()
	hud._on_overview_pressed()
	_check(not hud.is_ring_panel_open(), "打开总览时自动合上储物戒")
	hud._on_overview_pressed()
	hud._ring_button.pressed.emit()
	_check(hud.is_ring_panel_open(), "回到场景仍可直接从顶栏再开")
	await _test_ring_layout(hud, tree)
	_check(hud.is_ring_panel_open() and panel._slots.size() == 25 and panel._used_label.text == "已用 5/25 格" and panel._slot_amounts[0] == w.casket_count(), "五档缩放重排后玉简仍打开，格子、营造匣数量和用量未丢")
	hud._ring_button.pressed.emit()
	_check(not hud.is_ring_panel_open() and hud._ring_button.text == "储物戒 5/25" and panel._target_label.text == Loc.t("hud.ring.target_none"), "总览收起鼠标模式后，玉简保留真实库存但不再声称仍选中天工阁")
	m._on_left_click_tile(WORKSHOP_TILE)
	m._refresh_hud()
	_check(m.selected == workshop, "回到场景可直接再次点选仍在原位的天工阁")
	hud._ring_button.pressed.emit()
	_check(hud.is_ring_panel_open() and panel._target_label.text == Loc.tf("hud.ring.target_ready", ["天工阁", "凡阶营造匣"]), "重新打开玉简即读到点名后的送回目标与实际品阶")
	hud._ring_button.pressed.emit()
	_check(not hud.is_ring_panel_open() and hud._ring_button.text == "储物戒 5/25" and panel._target_label.text.contains("天工阁") and panel._target_label.text.contains("凡阶营造匣"), "关闭再读仍保留真实库存和最后生产目标，名称正确")
	_check(Loc.missing_keys().is_empty(), "本轮新增界面与日志用到的文案键全部有本地化")


func run_all(tree: SceneTree) -> int:
	_cleanup_fixture()
	Loc.reset_missing()
	_test_ring_model()
	_test_sim_returns()
	var m = MainScript.new()
	m.save_dir_override = TEST_DIR
	m.settings_path_override = SETTINGS_PATH
	tree.root.add_child(m)
	await _run_main(tree, m)
	m.queue_free()
	await tree.process_frame
	_cleanup_fixture()
	return failed

func _set_caskets(w, amount: int) -> void:
	if amount > 0:
		w.storage_ring.items[Defs.CASKET_OUTPUT] = amount
	else:
		w.storage_ring.items.erase(Defs.CASKET_OUTPUT)
