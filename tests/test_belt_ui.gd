extends RefCounted
## 灵渠三形：真实 Main/HUD 的三按钮、待铺状态、R 转向、拖拽成弯、尾格对机与布局。

const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")

const TEST_DIR := "res://_tmp/belt_flow_ui"
const SETTINGS_PATH := "res://_tmp/belt_flow_ui_settings.json"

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


func _expected_state(shape: String, dir: Vector2i) -> String:
	var dir_name: String = "right"
	if dir == Vector2i.DOWN:
		dir_name = "down"
	elif dir == Vector2i.LEFT:
		dir_name = "left"
	elif dir == Vector2i.UP:
		dir_name = "up"
	return Loc.tf("hud.belt_guide.state", [Loc.t("hud.belt_guide.shape." + shape), Loc.t("hud.belt_guide.dir." + dir_name)])


func _check_hud_state(m, shape: String, dir: Vector2i, label: String) -> void:
	var hud = m.hud
	_check(m.belt_shape == shape and m.belt_dir == dir, "%s：Main 待铺状态为 %s/%s" % [label, shape, str(dir)])
	_check(hud._belt_shape == shape and hud._belt_state_label.text == _expected_state(shape, dir), "%s：HUD 文字即时同步为所选砖形与出口方向" % label)
	var active_ok: bool = true
	for key in Defs.BELT_SHAPES:
		var btn: Button = hud._belt_shape_buttons.get(key, null)
		if btn == null or btn.button_pressed != (key == shape):
			active_ok = false
	_check(active_ok, "%s：三按钮中仅当前砖形处于按下态，键盘与按钮选择互相同步" % label)


func _layout_pressure(tree: SceneTree, hud) -> void:
	var default_scale: float = hud.ui_scale_factor()
	for factor in [0.6, 0.72, 0.8, 0.88, 1.0]:
		hud.set_ui_scale(factor)
		for i in range(3):
			await tree.process_frame
		var root_rect: Rect2 = hud._root.get_global_rect()
		var panel_rect: Rect2 = hud._belt_guide_panel.get_global_rect()
		var toolbar_top: float = hud._toolbar.get_global_rect().position.y
		_check(hud._belt_guide_panel.visible and panel_rect.size.x > 0.0 and panel_rect.size.y > 0.0, "缩放%.0f%%：灵渠指导面板可见且保有有效尺寸" % (factor * 125.0))
		_check(panel_rect.position.x >= root_rect.position.x - 0.5 and panel_rect.end.x <= root_rect.end.x + 0.5 and panel_rect.end.y <= toolbar_top + 0.5, "缩放%.0f%%：含三形按钮的指导面板完整落在逻辑视口与底栏之间" % (factor * 125.0))
		var buttons_ok: bool = true
		for key in Defs.BELT_SHAPES:
			var btn: Button = hud._belt_shape_buttons[key]
			var r: Rect2 = btn.get_global_rect()
			if not btn.is_visible_in_tree() or r.size.x < 1.0 or r.size.y < 1.0 or r.position.x < panel_rect.position.x - 0.5 or r.end.x > panel_rect.end.x + 0.5 or r.position.y < panel_rect.position.y - 0.5 or r.end.y > panel_rect.end.y + 0.5:
				buttons_ok = false
		_check(buttons_ok, "缩放%.0f%%：直行、左弯、右弯三枚按钮均完整落在面板内" % (factor * 125.0))
		var state_rect: Rect2 = hud._belt_state_label.get_global_rect()
		_check(hud._belt_state_label.visible and state_rect.size.x > 0.0 and state_rect.size.y > 0.0 and state_rect.position.x >= panel_rect.position.x - 0.5 and state_rect.end.x <= panel_rect.end.x + 0.5 and state_rect.end.y <= panel_rect.end.y + 0.5, "缩放%.0f%%：当前砖形与方向说明完整落在面板内" % (factor * 125.0))
	hud.set_ui_scale(default_scale)
	for i in range(3):
		await tree.process_frame


func _run_main(tree: SceneTree, m) -> void:
	_check(m.start_new_game(false), "灵渠交互界面从真实新局取证")
	var w = m.world
	var hud = m.hud
	m.set_process(false)
	m.view.set_process(false)
	await tree.process_frame
	hud.reset_transient_state()
	w.realm_fog_revealed = Rect2i(0, 0, Defs.MAP_SIZE.x, Defs.MAP_SIZE.y)
	var machine = w.place_building("julingzhen", Vector2i(33, 19))
	_check(machine != null, "测试场景在 (33,19) 布置真实聚灵石阵供尾格自动对机")
	m._refresh_hud()
	await tree.process_frame
	await tree.process_frame

	m._handle_key(_key(KEY_1))
	m._hover_tile = Vector2i(-1, -1)
	if m.view != null:
		m.view.hover_tile = Vector2i(-1, -1)
	m._refresh_hud()
	for i in range(3):
		await tree.process_frame

	_check(m.tool_id == "belt" and hud._belt_guide_panel.visible and hud._belt_guide_panel.is_visible_in_tree(), "选灵渠工具后显示带三形控件的真实指导面板")
	_check(hud._belt_shape_buttons.size() == 3 and hud._belt_shape_buttons.has("straight") and hud._belt_shape_buttons.has("left") and hud._belt_shape_buttons.has("right"), "HUD 提供直行、左弯、右弯三枚独立按钮")
	var labels_ok: bool = true
	for key in Defs.BELT_SHAPES:
		var btn: Button = hud._belt_shape_buttons[key]
		if btn.text != Loc.t("hud.belt_guide.shape." + key) or not btn.visible or not btn.toggle_mode:
			labels_ok = false
	_check(labels_ok, "三枚按钮使用本地化文字并可表达按下态，不只靠颜色")
	_check_hud_state(m, "straight", Vector2i.RIGHT, "初始进入灵渠工具")

	hud._belt_shape_buttons["left"].pressed.emit()
	m._refresh_hud()
	_check_hud_state(m, "left", Vector2i.RIGHT, "点击左弯按钮")
	_check(w.belts.is_empty(), "只切换待铺形状不会凭空改变地图")

	m._hover_tile = Vector2i(-1, -1)
	m.view.hover_tile = Vector2i(-1, -1)
	m._handle_key(_key(KEY_R))
	_check_hud_state(m, "left", Vector2i.DOWN, "R 旋转待铺出口")
	_check(w.belts.is_empty(), "无悬停灵渠时 R 只旋转待铺砖，不施工也不改已有网络")

	var tap := Vector2i(34, 22)
	m._on_left_click_tile(tap)
	_check(w.belts.is_empty(), "按下空地不施工")
	_check(m._belt_route.tiles.has(tap) and m._belt_route.tiles[tap].shape == "left" and m._belt_route.tiles[tap].dir == Vector2i.DOWN, "单格预览采用 HUD/R 选定的左弯与向下方向")
	m._end_belt_drag()
	var tapped = w.belts.get(tap)
	_check(tapped != null and tapped.shape == "left" and tapped.dir == Vector2i.DOWN, "单击松手后按预览落砖")

	hud._belt_shape_buttons["straight"].pressed.emit()
	m._refresh_hud()
	m._hover_tile = Vector2i(-1, -1)
	m.view.hover_tile = Vector2i(-1, -1)
	m._handle_key(_key(KEY_R))
	m._handle_key(_key(KEY_R))
	_check_hud_state(m, "straight", Vector2i.UP, "再选直行并用 R 转到向上")

	# 从 (32,22) 向上拖到机器左侧 (32,19)；尾格到达时自动弯向右边机器。
	var anchor_tile := Vector2i(32, 22)
	m._on_left_click_tile(anchor_tile)
	_check(not w.belts.has(anchor_tile), "起点仅预览")
	var anchor = m._belt_route.tiles.get(anchor_tile)
	_check(anchor != null and anchor.shape == "straight" and anchor.dir == Vector2i.UP and m._dragging_belt, "向上直行作为拖拽起点")
	var drag_ok: bool = true
	for tile in [Vector2i(32, 21), Vector2i(32, 20), Vector2i(32, 19)]:
		if not m._drag_belt_to_tile(tile):
			drag_ok = false
	_check(drag_ok, "拖拽可以连续沿空地上行")
	if drag_ok:
		_check(w.belts.size() == 1 and w.belts.has(tap), "拖动不写入真实地图")
		for y in range(20, 23):
			var straight = m._belt_route.tiles.get(Vector2i(32, y))
			_check(straight != null and straight.shape == "straight" and straight.dir == Vector2i.UP, "预览起点及中段保持向上直行 y=%d" % y)
		var bend_shape: String = Defs.belt_shape_for(Vector2i.DOWN, Vector2i.RIGHT)
		var tail = m._belt_route.tiles[Vector2i(32, 19)]
		_check(tail.dir == Vector2i.RIGHT and tail.shape == bend_shape and tail.shape != "straight", "尾格到机器左侧自动从向上行弯向右边机器，不要求玩家先选弯砖")

		# 继续向上拖离机器：原尾格重算为直行，新尾格继续向上。
		var continued: bool = m._drag_belt_to_tile(Vector2i(32, 18))
		_check(continued, "尾格对机后仍可继续向上拖离")
		if continued:
			var passed_tail = m._belt_route.tiles[Vector2i(32, 19)]
			var new_tail = m._belt_route.tiles[Vector2i(32, 18)]
			_check(passed_tail.dir == Vector2i.UP and passed_tail.shape == "straight", "继续拖离后原自动弯砖重算为向上直行，不遗留错误出口")
			_check(new_tail.dir == Vector2i.UP and new_tail.shape == "straight", "离开机器后的新尾格恢复所选向上直行")
		m._end_belt_drag()

		# 选已有灵渠再拖出：从已有砖的形状/方向反推入口，而不是重新从默认直行开始。
		m._on_left_click_tile(Vector2i(32, 18))
		_check(m._dragging_belt and Defs.belt_entry_dir(w.belts[Vector2i(32, 18)].dir, w.belts[Vector2i(32, 18)].shape) == Vector2i.DOWN, "点击已有灵渠进入拖拽时从它自身反推入口边")
		var extended: bool = m._drag_belt_to_tile(Vector2i(33, 18))
		_check(extended, "已有向上直渠可向右拖出下一格")
		_check(w.belts[Vector2i(32, 18)].dir == Vector2i.UP and not w.belts.has(Vector2i(33, 18)), "旧渠续拖松手前不改变原出口、不新建尾砖")
		m._end_belt_drag()
		if extended:
			var turn = w.belts[Vector2i(32, 18)]
			var auto_tail = w.belts[Vector2i(33, 18)]
			_check(turn.dir == Vector2i.RIGHT and turn.shape == Defs.belt_shape_for(Vector2i.DOWN, Vector2i.RIGHT), "从已有渠向右拖出时，原格按“下入右出”自动成弯")
			_check(auto_tail.dir == Vector2i.DOWN and auto_tail.shape == Defs.belt_shape_for(Vector2i.LEFT, Vector2i.DOWN), "新尾格位于机器正上方时自动弯向下贴机，入口随行进方向为左")

		# R 悬停已有灵渠：只整体顺时针转该格并保留形状，不改待铺方向或邻格。
		m._hover_tile = Vector2i(32, 18)
		if m.view != null:
			m.view.hover_tile = Vector2i(-1, -1)
		var before_dir: Vector2i = w.belts[Vector2i(32, 18)].dir
		var before_shape: String = w.belts[Vector2i(32, 18)].shape
		var neighbor_before: Vector2i = w.belts[Vector2i(33, 18)].dir
		m._handle_key(_key(KEY_R))
		var rotated = w.belts[Vector2i(32, 18)]
		_check(rotated.dir == Defs.rotate_dir_cw(before_dir) and rotated.shape == before_shape and w.belts[Vector2i(33, 18)].dir == neighbor_before, "悬停已有灵渠按 R 只顺时针转该格并保留其砖形，不改邻格")
		_check(m.belt_dir == Vector2i.UP, "旋转已有灵渠不改变待铺出口方向")
		m._hover_tile = Vector2i(-1, -1)

	_check_drag_controls(m)
	_check_ports(m)
	await _layout_pressure(tree, hud)
	_check(m.tool_id == "belt" and hud._belt_guide_panel.visible and hud._belt_guide_panel.is_visible_in_tree(), "布局压力取证后仍保留灵渠工具与指导面板")


func _check_drag_controls(m) -> void:
	var belts: Dictionary = m.world.belts
	var start := Vector2i(31, 22)
	var old := Vector2i(32, 21)
	var count := belts.size()
	_check(belts.has(old), "上行拖铺提交后中段存在")
	if not belts.has(old):
		return
	belts[old].item = "qi"
	belts[old].steps = 2
	m._on_left_click_tile(old)
	m._end_belt_drag()
	_check(belts[old].dir == Vector2i.UP and belts[old].shape == "straight" and belts[old].item == "qi" and belts[old].steps == 2, "单击旧砖保留原砖与在途货物")

	m._on_left_click_tile(start)
	m._drag_belt_to_tile(Vector2i(33, 21))
	var path: Array = m._belt_route.path
	_check(path.size() == 4 and path.front() == start and path.back() == Vector2i(33, 21), "斜向快拖按曼哈顿距离补齐起终点之间的格子")
	for i in range(1, path.size()):
		_check(path[i].distance_squared_to(path[i - 1]) == 1, "斜向补格后相邻两砖共边")
	m._drag_belt_to_tile(start)
	_check(m._belt_route.tiles.is_empty(), "回退至空地起点后不留预览砖")
	m._end_belt_drag()
	_check(belts.size() == count and not belts.has(start), "回退后松手不视作单击施工")

	m._on_left_click_tile(start)
	m._drag_belt_to_tile(Vector2i(31, 19))
	_check(m._belt_route.tiles.has(Vector2i(31, 21)) and m._belt_route.tiles.has(Vector2i(31, 20)), "快速直拖逐格补齐空地")
	m._drag_belt_to_tile(Vector2i(31, 21))
	_check(m._belt_route.tiles.size() == 2 and not m._belt_route.tiles.has(Vector2i(31, 20)), "部分回退截去末段")
	m._drag_belt_to_tile(Vector2i(33, 21))
	_check(m._belt_route.tiles.has(old) and m._belt_route.tiles[old].dir == Vector2i.RIGHT and belts[old].dir == Vector2i.UP, "横穿带货旧渠仅预览新出口")
	m._hover_tile = old
	m._handle_key(_key(KEY_R))
	_check(belts[old].dir == Vector2i.UP and m.belt_dir == Vector2i.UP and m._belt_route.tiles.has(old) and m._belt_route.tiles[old].dir == Vector2i.RIGHT, "拖中 R 不旋转旧砖、待铺砖或预览")
	m._hover_tile = Vector2i(-1, -1)
	m._handle_right_click()
	_check(not m._dragging_belt and m._belt_route.tiles.is_empty(), "右键取消并清空预览")
	m._end_belt_drag()
	_check(belts.size() == count and belts[old].dir == Vector2i.UP and belts[old].item == "qi" and belts[old].steps == 2, "取消后再松手不施工，货物与进度不变")
	if m.tool_id != "belt":
		m._handle_key(_key(KEY_1))
	m._on_left_click_tile(Vector2i(31, 21))
	m._drag_belt_to_tile(Vector2i(33, 21))
	m._end_belt_drag()
	_check(belts[old].dir == Vector2i.RIGHT and belts[old].shape == "straight" and belts[old].item == "qi" and belts[old].steps == 2, "提交覆盖带货旧渠只改走向，不丢货或重置进度")


func _check_ports(m) -> void:
	var w = m.world
	var source := Vector2i(33, 19)
	var target := Vector2i(29, 19)
	var furnace = w.place_building("danlu", Vector2i(28, 19))
	_check(furnace != null and w.set_danlu_recipe(furnace, "juqi_dan"), "布置目标丹炉并选择聚气丹")
	m._on_left_click_tile(source + Vector2i.LEFT)
	m._drag_belt_to_tile(target)
	var ports: Dictionary = m._belt_route.ports
	_check(ports.get(source) == "source" and ports.get(target) == "target", "预览标记起点建筑出料口与终点建筑进料口")
	_check(m._belt_route.tiles.size() == 3 and not m._belt_route.tiles.has(source) and not m._belt_route.tiles.has(target), "建筑格不铺砖")
	m._end_belt_drag()
	var first = w.belts.get(Vector2i(32, 19))
	var last = w.belts.get(Vector2i(30, 19))
	_check(first != null and Defs.belt_entry_dir(first.dir, first.shape) == Vector2i.RIGHT and last != null and last.dir == Vector2i.LEFT, "提交后首砖入口贴聚灵阵、尾砖出口指向丹炉")
	_check(not w.belts.has(source) and not w.belts.has(target), "提交不覆盖建筑")


func run_all(tree: SceneTree) -> int:
	_cleanup_fixture()
	Loc.reset_missing()
	var m = MainScript.new()
	m.save_dir_override = TEST_DIR
	m.settings_path_override = SETTINGS_PATH
	tree.root.add_child(m)
	await _run_main(tree, m)
	m.belt_shape = "left"
	_check(m.start_new_game(false) and m.belt_shape == "straight" and m.belt_dir == Vector2i.RIGHT, "新局恢复直行向右，不继承上一局的铺渠设置")
	_check(Loc.missing_keys().is_empty(), "灵渠三形交互与说明无缺失文案键：" + str(Loc.missing_keys()))
	m.queue_free()
	await tree.process_frame
	_cleanup_fixture()
	return failed
