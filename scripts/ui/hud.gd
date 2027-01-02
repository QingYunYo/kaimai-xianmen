extends CanvasLayer
## HUD：左上角是同级的「掌门手札」「宗门志」两册入口与独立营造匣位；正文只在入口下展开。
## 右上速度、底部建造栏、右侧选中面板、突破卡与提示条各司其职。

signal tool_selected(tool_id: String)
signal belt_shape_selected(shape: String)
signal speed_selected(speed: int)
signal skip_requested()
signal assign_requested(disciple_index: int)
signal unassign_requested()
signal recipe_requested(recipe_id: String)
signal station_requested(disciple_index: int)
signal rotation_requested(enabled: bool, tier: int)
signal card_acknowledged(card_id: String)
signal overview_requested()
signal overview_exit_requested()
signal ring_return_requested(item_id: String)
signal wild_field_action_requested(kind: String, origin: Vector2i, action: String)
signal transplant_resume_requested(kind: String)

const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const ProductionAdvisor := preload("res://scripts/sim/production_advisor.gd")
const StorageRingPanel := preload("res://scripts/ui/storage_ring_panel.gd")
const DANLU_RECIPE_ORDER := ["juqi_dan", "zhuji_dan", "peiyuan_dan", "ningjin_dan"]

var world = null
var _root: Control
var _title_label: Label
var _keys_label: Label
var _hint_label: Label
var _disciple_labels: Array = []
var _tool_buttons: Dictionary = {}
var _speed_buttons: Dictionary = {}
var _pause_button: Button = null
var _overview_button: Button = null
var _ring_button: Button = null
var _ring_panel = null
var _ring_selected = null
var _speed_bar: HBoxContainer = null
var _toolbar: HBoxContainer = null
var _overview_active: bool = false
var _overview_return_guide: bool = true
var _overview_return_codex: bool = false
var _sel_scroll: ScrollContainer
var _sel_panel: PanelContainer
var _sel_title: Label
var _assign_buttons: Array = []
var _leave_button: Button
var _bt_banner: Button
var _toast: Label
var _toast_timer: float = 0.0
var _locale_cache: String = ""
var _speed_state: int = 1
var _guide_title: Label
var _guide_detail: Label
var _guide_bar: ProgressBar
var _guide_panel: PanelContainer
var _guide_book: PanelContainer
var _guide_scroll: ScrollContainer
var _guide_fit_queued: bool = false
var _guide_toggle: Button
var _guide_compact: Label
var _guide_content: VBoxContainer
var _guide_extra: VBoxContainer
var _guide_compact_content: VBoxContainer
var _recipe_label: Label
var _recipe_note: Label
var _recipe_buttons: Array = []
var _status_label: Label
var _detail_label: Label
var _advice_panel: PanelContainer
var _advice_title: Label
var _advice_label: Label
var _belt_guide_panel: PanelContainer
var _belt_guide_title: Label
var _belt_guide_body: Label
var _belt_shape_buttons: Dictionary = {}
var _belt_state_label: Label
var _belt_shape: String = "straight"
var _belt_dir: Vector2i = Vector2i.RIGHT
var _recipe_hint: Label
var _building_actions: VBoxContainer
var _actions_note: Label
var _wendao_box: VBoxContainer
var _wendao_candidate_label: Label
var _wendao_stones_label: Label
var _wendao_note: Label
var _wild_box: VBoxContainer
var _wild_action_button: Button
var _wild_note: Label
var plant_button: Button
var _transplant_toolbar: HBoxContainer
var _transplant_buttons: Dictionary = {}
var _transplant_active_kind: String = ""
var _rotation_box: VBoxContainer
var _rotation_title: Label
var _rotation_targets: HBoxContainer
var _rotation_info: Label
var _rotation_toggle: Button
var _rotation_note: Label
var _rotation_target_buttons: Dictionary = {}
var _wuxing_box: VBoxContainer
var _wuxing_info_label: Label
var _station_buttons: Array = []
var _guide_expanded: bool = true
var _guide_hint: String = ""
var _guide_goal: String = ""
var _guide_goal_id: String = ""
var _guide_seen_key: String = ""
var _guide_goal_pending: bool = false
const GUIDE_EXPANDED_WIDTH := 254.0
const GUIDE_BOOK_PAD_H := 8.0
const GUIDE_BOOK_PAD_V := 12.0
const GUIDE_TOOLBAR_GAP := 8.0
const CODEX_MAX_SIZE := Vector2(560.0, 280.0)
const CODEX_SIDE_MARGIN := 16.0
const CODEX_TOP := 46.0
const CODEX_BOTTOM_MARGIN := 40.0
const SEL_DOCK_LEFT := -232.0
const SEL_DOCK_RIGHT := -8.0
const SEL_DOCK_TOP := 42.0
const SEL_DOCK_BOTTOM_MARGIN := 92.0
const TOAST_MAX_WIDTH := 420.0
const TOAST_TOP_OFFSET := 42.0
const TOAST_EDGE_MARGIN := 12.0
var _mode_panel: PanelContainer
var _mode_label: Label
var _casket_label: Label
var _codex_button: Button
var _codex_panel: PanelContainer
var _codex_title: Label
var _codex_seal: Label
var _codex_body: Label
var _codex_close: Button
var _codex_scroll: ScrollContainer
var _codex_tabs: Dictionary = {}
var _codex_tab: String = "disciples"
var _book_bar: HBoxContainer
var _casket_panel: PanelContainer
var _card_panel: PanelContainer
var _card_title: Label
var _card_body: Label
var _card_hint: Label
var _card_button: Button
var _card_id: String = ""
var _card_timer: float = 0.0
var _card_hovered: bool = false
var _ui_scale: float = 1.0
var _built: bool = false
var _sel_fit_queued: bool = false


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.name = "HudRoot"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _make_theme()
	add_child(_root)
	# 注意：set_anchors_preset 会保留当前矩形（初始为 0×0）导致 offsets 变成 -640/-360；
	# 必须用 set_anchors_and_offsets_preset 把四边 offsets 一起清零。
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top_left()
	_build_speed()
	_build_toolbar()
	_build_selection_panel()
	_build_banner()
	_build_mode_banner()
	_build_codex()
	_build_ring_panel()
	_build_card()
	_build_toast()
	_built = true
	get_viewport().size_changed.connect(_apply_ui_scale)
	_apply_ui_scale()
	_apply_static_texts()
	set_process(true)


func _make_theme() -> Theme:
	return UITheme.make_theme()


## 界面缩放只改 UI 根节点与 HUD 自身，不改变相机 zoom 与地图像素密度。
func set_ui_scale(factor: float) -> void:
	_ui_scale = clampf(factor, 0.5, 2.0)
	_apply_ui_scale()


func _apply_ui_scale() -> void:
	if _root == null:
		return
	_root.anchor_left = 0.0
	_root.anchor_top = 0.0
	_root.anchor_right = 0.0
	_root.anchor_bottom = 0.0
	_root.position = Vector2.ZERO
	_root.scale = Vector2(_ui_scale, _ui_scale)
	_root.size = get_viewport().get_visible_rect().size / _ui_scale
	_layout_toolbar()
	_layout_codex_page()
	_layout_ring_panel()
	_layout_toast()
	_sel_fit_queued = false
	_queue_sel_scroll_fit()
	_queue_guide_scroll_fit()


func ui_scale_factor() -> float:
	return _ui_scale


func _queue_guide_scroll_fit() -> void:
	if _guide_fit_queued:
		return
	_guide_fit_queued = true
	_fit_guide_scroll.call_deferred()


func _fit_guide_scroll() -> void:
	_guide_fit_queued = false
	if _guide_scroll == null or _guide_content == null:
		return
	var max_height: float = maxf(40.0, _root.size.y - 56.0)
	if _toolbar != null and _toolbar.visible:
		var toolbar_top: float = _toolbar.get_global_rect().position.y
		if _transplant_toolbar != null and _transplant_toolbar.visible:
			toolbar_top = minf(toolbar_top, _transplant_toolbar.get_global_rect().position.y)
		var book_top: float = _guide_book.get_global_rect().position.y
		var above_toolbar: float = (toolbar_top - GUIDE_TOOLBAR_GAP - book_top) / _ui_scale - GUIDE_BOOK_PAD_V * 2.0
		max_height = minf(max_height, maxf(40.0, above_toolbar))
	var content_height: float = _guide_content.get_combined_minimum_size().y
	var target: float = clampf(content_height, 0.0, max_height)
	if not is_equal_approx(_guide_scroll.custom_minimum_size.y, target):
		_guide_scroll.custom_minimum_size.y = target


func is_scrollable_guide() -> bool:
	return _guide_scroll != null and _guide_scroll.is_visible_in_tree() and _guide_content.get_combined_minimum_size().y > _guide_scroll.size.y + 0.5


## 滚动容器只占内容所需高度；内容超过屏幕内可用高度时，才夹到 dock 底部并启用滚动。
## 延迟到容器完成本轮最小尺寸计算后再量高度，并在最小尺寸变化时重排，避免截断文字或残留空白。
func _queue_sel_scroll_fit() -> void:
	if _sel_fit_queued:
		return
	_sel_fit_queued = true
	_fit_sel_scroll.call_deferred()


func _fit_sel_scroll() -> void:
	_sel_fit_queued = false
	if _sel_scroll == null or _sel_panel == null:
		return
	if not _sel_scroll.is_visible_in_tree() or not _sel_panel.is_visible_in_tree():
		return
	var max_height: float = maxf(0.0, _root.size.y - SEL_DOCK_TOP - SEL_DOCK_BOTTOM_MARGIN)
	var content_height: float = _sel_panel.get_combined_minimum_size().y
	var target_height: float = clampf(content_height, 0.0, max_height)
	if not is_equal_approx(_sel_scroll.custom_minimum_size.y, target_height):
		_sel_scroll.custom_minimum_size.y = target_height


## 切换/读取世界时清空上一局的已见目标、提示条与拆除提示，不把旧局业务状态带进新局。
## 新局和读档都从手札展开开始；全图只收起视觉，不改动世界与流程。
func reset_transient_state() -> void:
	world = null
	_guide_hint = ""
	_guide_goal = ""
	_guide_goal_id = ""
	_guide_seen_key = ""
	_guide_goal_pending = false
	_toast_timer = 0.0
	if _toast != null:
		_toast.visible = false
		_toast.text = ""
	_card_id = ""
	_card_timer = 0.0
	if _card_panel != null:
		_card_panel.visible = false
	if _codex_panel != null:
		_codex_panel.visible = false
	if _ring_panel != null:
		_ring_panel.visible = false
	_overview_active = false
	_guide_expanded = true
	set_demolish_mode(false)
	if _built:
		_apply_static_texts()
		_sync_book_controls()


func set_demolish_mode(active: bool) -> void:
	if _mode_panel != null:
		_mode_panel.visible = active
	if _mode_label != null:
		_mode_label.text = Loc.t("hud.demolish.banner")


# ---------------------------------------------------------------------
# 左上：手札
# ---------------------------------------------------------------------
func _build_top_left() -> void:
	# 入口与右上倍率栏共用有底色和描边的小按钮；外层无底板，展开的手札仍是独立书页。
	# 手札书页不随入口行（含量词较长的营造匣位）一起被撑宽。
	var panel := PanelContainer.new()
	_guide_panel = panel
	panel.minimum_size_changed.connect(panel.reset_size)
	panel.position = Vector2(8.0, 8.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_root.add_child(panel)
	var shelf := VBoxContainer.new()
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shelf.add_theme_constant_override("separation", 5)
	panel.add_child(shelf)

	_book_bar = HBoxContainer.new()
	_book_bar.name = "BookShelf"
	_book_bar.add_theme_constant_override("separation", 4)
	shelf.add_child(_book_bar)
	_guide_toggle = _make_book_tab("GuideToggle")
	_guide_toggle.pressed.connect(toggle_guide)
	_book_bar.add_child(_guide_toggle)
	_codex_button = _make_book_tab("CodexButton")
	_codex_button.pressed.connect(_on_codex_pressed)
	_book_bar.add_child(_codex_button)
	_overview_button = _make_book_tab("OverviewButton", false)
	_overview_button.custom_minimum_size = Vector2(38.0, 24.0)
	_overview_button.add_theme_font_size_override("font_size", 11)
	_overview_button.pressed.connect(_on_overview_pressed)
	_book_bar.add_child(_overview_button)
	_ring_button = _make_book_tab("StorageRingButton", false)
	_ring_button.pressed.connect(_on_ring_pressed)
	_book_bar.add_child(_ring_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_book_bar.add_child(spacer)
	_casket_panel = PanelContainer.new()
	_casket_panel.name = "CasketCounter"
	_casket_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_casket_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_casket_panel.custom_minimum_size = Vector2(0.0, 24.0)
	_casket_panel.add_theme_stylebox_override("panel", UITheme.make_flat(UITheme.COL_PANEL_HIGH, UITheme.COL_BORDER, 1, 3, 6.0, 3.0))
	_book_bar.add_child(_casket_panel)
	_casket_label = Label.new()
	_casket_label.add_theme_font_size_override("font_size", 11)
	_casket_label.add_theme_color_override("font_color", Defs.COL_GOLD)
	_casket_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_casket_label.tooltip_text = Loc.t("hud.caskets_hint")
	_casket_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_casket_panel.add_child(_casket_label)

	_guide_book = PanelContainer.new()
	_guide_book.name = "GuideBook"
	_guide_book.custom_minimum_size = Vector2(GUIDE_EXPANDED_WIDTH, 0.0)
	_guide_book.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_guide_book.mouse_filter = Control.MOUSE_FILTER_STOP
	_guide_book.add_theme_stylebox_override("panel", UITheme.make_panel_style(1.0, UITheme.COL_BORDER, GUIDE_BOOK_PAD_H, GUIDE_BOOK_PAD_V))
	_guide_book.visible = false
	shelf.add_child(_guide_book)
	_guide_scroll = ScrollContainer.new()
	_guide_scroll.name = "GuideScroll"
	_guide_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_guide_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_guide_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guide_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_guide_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_guide_scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_guide_book.add_child(_guide_scroll)
	_guide_content = VBoxContainer.new()
	_guide_content.name = "GuideContent"
	_guide_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guide_content.add_theme_constant_override("separation", 3)
	_guide_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide_content.minimum_size_changed.connect(_queue_guide_scroll_fit)
	_guide_scroll.add_child(_guide_content)
	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 12)
	_title_label.add_theme_color_override("font_color", Defs.COL_GOLD)
	_guide_content.add_child(_title_label)
	_hint_label = Label.new()
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(238.0, 0.0)
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", Defs.COL_TEXT)
	_guide_content.add_child(_hint_label)

	_guide_extra = VBoxContainer.new()
	_guide_extra.name = "GuideExtra"
	_guide_extra.add_theme_constant_override("separation", 3)
	_guide_extra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide_content.add_child(_guide_extra)
	var secondary := VBoxContainer.new()
	secondary.name = "GuideSecondary"
	secondary.add_theme_constant_override("separation", 3)
	secondary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide_extra.add_child(secondary)
	_guide_title = Label.new()
	_guide_title.add_theme_font_size_override("font_size", 12)
	_guide_title.add_theme_color_override("font_color", Defs.COL_OK)
	secondary.add_child(_guide_title)
	_guide_detail = Label.new()
	_guide_detail.add_theme_font_size_override("font_size", 11)
	_guide_detail.add_theme_color_override("font_color", Defs.COL_TEXT_DIM)
	secondary.add_child(_guide_detail)
	_guide_bar = ProgressBar.new()
	_guide_bar.custom_minimum_size = Vector2(238, 9)
	_guide_bar.show_percentage = false
	_guide_bar.max_value = 1
	_guide_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	secondary.add_child(_guide_bar)
	secondary.add_child(HSeparator.new())
	_recipe_hint = Label.new()
	_recipe_hint.name = "RecipeHint"
	_recipe_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_recipe_hint.custom_minimum_size = Vector2(238.0, 0.0)
	_recipe_hint.add_theme_font_size_override("font_size", 11)
	_recipe_hint.add_theme_color_override("font_color", Defs.COL_TEXT_DIM)
	_recipe_hint.visible = true
	secondary.add_child(_recipe_hint)
	for i in range(Defs.DISCIPLE_DEFS.size()):
		var lab := Label.new()
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lab.custom_minimum_size = Vector2(238.0, 0.0)
		lab.add_theme_font_size_override("font_size", 11)
		lab.add_theme_color_override("font_color", Defs.COL_TEXT_DIM)
		secondary.add_child(lab)
		_disciple_labels.append(lab)
	_keys_label = Label.new()
	_keys_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_keys_label.custom_minimum_size = Vector2(238.0, 0.0)
	_keys_label.add_theme_font_size_override("font_size", 10)
	_keys_label.add_theme_color_override("font_color", Color(Defs.COL_TEXT_DIM, 0.85))
	secondary.add_child(_keys_label)
	_sync_book_controls()


func _make_book_tab(node_name: String, toggle_mode: bool = true) -> Button:
	var tab := Button.new()
	tab.name = node_name
	tab.focus_mode = Control.FOCUS_NONE
	tab.toggle_mode = toggle_mode
	tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tab.custom_minimum_size = Vector2(80.0, 24.0)
	tab.add_theme_font_size_override("font_size", 12)
	return tab


# ---------------------------------------------------------------------
# 右上：速度
# ---------------------------------------------------------------------
func _build_speed() -> void:
	var hbox := HBoxContainer.new()
	_speed_bar = hbox
	_root.add_child(hbox)
	hbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hbox.offset_left = -228.0
	hbox.offset_right = -8.0
	hbox.offset_top = 8.0
	hbox.offset_bottom = 34.0
	hbox.alignment = BoxContainer.ALIGNMENT_END
	hbox.add_theme_constant_override("separation", 3)
	var specs := [
		[0, Loc.t("hud.speed.pause")],
		[1, Loc.t("hud.speed.1")],
		[2, Loc.t("hud.speed.2")],
		[3, Loc.t("hud.speed.3")],
	]
	for spec in specs:
		var btn := Button.new()
		btn.text = str(spec[1])
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(28.0, 24.0)
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(_on_speed_pressed.bind(int(spec[0])))
		hbox.add_child(btn)
		if int(spec[0]) == 0:
			_pause_button = btn
		else:
			_speed_buttons[int(spec[0])] = btn


# ---------------------------------------------------------------------
# 底部：建造栏
# ---------------------------------------------------------------------
func _build_toolbar() -> void:
	var hbox := HBoxContainer.new()
	_toolbar = hbox
	_root.add_child(hbox)
	hbox.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hbox.offset_top = -40.0
	hbox.offset_bottom = -8.0
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 3)
	for tid in Defs.BUILD_ORDER:
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_tool_pressed.bind(str(tid)))
		hbox.add_child(btn)
		_tool_buttons[str(tid)] = btn
	plant_button = Button.new()
	plant_button.name = "PlantButton"
	plant_button.focus_mode = Control.FOCUS_NONE
	plant_button.add_theme_font_size_override("font_size", 10)
	plant_button.pressed.connect(_on_transplant_resume_pressed.bind(Defs.PLANT_KINDS[0]))
	hbox.add_child(plant_button)
	_transplant_toolbar = HBoxContainer.new()
	_transplant_toolbar.name = "TransplantBar"
	_root.add_child(_transplant_toolbar)
	_transplant_toolbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_transplant_toolbar.offset_left = -240.0
	_transplant_toolbar.offset_right = 240.0
	_transplant_toolbar.offset_top = -69.0
	_transplant_toolbar.offset_bottom = -43.0
	_transplant_toolbar.alignment = BoxContainer.ALIGNMENT_CENTER
	_transplant_toolbar.add_theme_constant_override("separation", 4)
	_transplant_toolbar.visible = false
	for kind in Defs.PLANT_KINDS:
		var tb := Button.new()
		tb.name = "Transplant_" + str(kind)
		tb.focus_mode = Control.FOCUS_NONE
		tb.custom_minimum_size = Vector2(117.0, 24.0)
		tb.add_theme_font_size_override("font_size", 10)
		tb.pressed.connect(_on_transplant_resume_pressed.bind(str(kind)))
		_transplant_toolbar.add_child(tb)
		_transplant_buttons[str(kind)] = tb

	_layout_toolbar()


## 工具栏随可见工具数和界面缩放收束；格宽留足中文标签，不把两端工具裁出视口。
func _layout_toolbar() -> void:
	if _toolbar == null or _root == null:
		return
	var shown := 1
	for tb in _tool_buttons.values():
		if tb.visible:
			shown += 1
	var gap: float = 3.0
	var edge_margin: float = 8.0
	var usable: float = maxf(0.0, _root.size.x - edge_margin * 2.0 - gap * (shown - 1))
	var cell_width: float = floorf(clampf(usable / shown, 40.0, 71.0))
	var compact := cell_width < 56.0
	plant_button.custom_minimum_size = Vector2(cell_width, 28.0)
	for i in range(Defs.BUILD_ORDER.size()):
		var tid: String = Defs.BUILD_ORDER[i]
		var tb: Button = _tool_buttons[tid]
		var label: String = Defs.building_short(tid) if compact and tid != "belt" else Defs.tool_label(tid)
		tb.text = Loc.tf("hud.toolbar.button", [i + 1, label])
		tb.custom_minimum_size = plant_button.custom_minimum_size
		tb.add_theme_font_size_override("font_size", 9 if compact else 10)
	var content_width: float = cell_width * shown + gap * (shown - 1)
	var bar_width: float = maxf(content_width, minf(680.0, _root.size.x - edge_margin * 2.0))
	_toolbar.offset_left = -bar_width * 0.5
	_toolbar.offset_right = bar_width * 0.5


# ---------------------------------------------------------------------
# 右侧：选中面板
# ---------------------------------------------------------------------
func _build_selection_panel() -> void:
	var dock := VBoxContainer.new()
	dock.name = "BuildingDock"
	_root.add_child(dock)
	dock.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	dock.offset_left = SEL_DOCK_LEFT
	dock.offset_top = SEL_DOCK_TOP
	dock.offset_bottom = -SEL_DOCK_BOTTOM_MARGIN
	dock.offset_right = SEL_DOCK_RIGHT
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scroll := ScrollContainer.new()
	_sel_scroll = scroll
	scroll.name = "BuildingScroll"
	# 容器高度由 _fit_sel_scroll 夹到“内容高度 / 最多到 dock 底部”：
	# 只有内容真的放不下时才滚动，选中后面板下方的透明空白不再吃掉地图点击。
	scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	# 未选中建筑时整个滚动容器隐藏并忽略输入：右侧透明区域不再吃掉地图点击。
	scroll.visible = false
	scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	dock.add_child(scroll)
	_sel_panel = PanelContainer.new()
	_sel_panel.name = "BuildingInfo"
	_sel_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sel_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_sel_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(1.0, UITheme.COL_BORDER, 9.0, 8.0))
	_sel_panel.visible = false
	_sel_panel.minimum_size_changed.connect(_queue_sel_scroll_fit)
	scroll.add_child(_sel_panel)
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	vbox.add_theme_constant_override("separation", 3)
	_sel_panel.add_child(vbox)

	_sel_title = Label.new()
	_sel_title.add_theme_font_size_override("font_size", 13)
	_sel_title.add_theme_color_override("font_color", Defs.COL_GOLD)
	vbox.add_child(_sel_title)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", Defs.COL_GOLD)
	vbox.add_child(_status_label)
	_detail_label = Label.new()
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_label.custom_minimum_size = Vector2(200.0, 0.0)
	_detail_label.add_theme_font_size_override("font_size", 10)
	_detail_label.add_theme_color_override("font_color", Defs.COL_TEXT_DIM)
	vbox.add_child(_detail_label)

	_advice_panel = PanelContainer.new()
	_advice_panel.name = "OperationAdvice"
	_advice_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_advice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_advice_panel.add_theme_stylebox_override("panel", UITheme.make_flat(Color(0.07, 0.15, 0.16, 1.0), Color(0.44, 0.86, 0.80, 0.65), 1, 3, 6.0, 5.0))
	_advice_panel.visible = false
	vbox.add_child(_advice_panel)
	var advice_box := VBoxContainer.new()
	advice_box.add_theme_constant_override("separation", 2)
	_advice_panel.add_child(advice_box)
	_advice_title = Label.new()
	_advice_title.add_theme_font_size_override("font_size", 10)
	_advice_title.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	advice_box.add_child(_advice_title)
	_advice_label = Label.new()
	_advice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advice_label.custom_minimum_size = Vector2(190.0, 0.0)
	_advice_label.add_theme_font_size_override("font_size", 10)
	_advice_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	advice_box.add_child(_advice_label)

	vbox.add_child(HSeparator.new())
	_recipe_label = Label.new()
	_recipe_label.add_theme_font_size_override("font_size", 10)
	_recipe_label.add_theme_color_override("font_color", Defs.COL_TEXT_DIM)
	_recipe_label.visible = false
	vbox.add_child(_recipe_label)
	for rid in DANLU_RECIPE_ORDER:
		var rb := Button.new()
		rb.focus_mode = Control.FOCUS_NONE
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.custom_minimum_size = Vector2(0.0, 24.0)
		rb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rb.add_theme_font_size_override("font_size", 11)
		rb.pressed.connect(_on_recipe_pressed.bind(rid))
		_recipe_label.get_parent().add_child(rb)
		rb.visible = false
		_recipe_buttons.append(rb)
	_recipe_note = Label.new()
	_recipe_note.name = "RecipeNote"
	_recipe_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_recipe_note.custom_minimum_size = Vector2(190.0, 0.0)
	_recipe_note.add_theme_font_size_override("font_size", 10)
	_recipe_note.add_theme_color_override("font_color", Defs.COL_GOLD)
	_recipe_note.visible = false
	vbox.add_child(_recipe_note)

	_building_actions = VBoxContainer.new()
	_building_actions.name = "BuildingActions"
	_building_actions.add_theme_constant_override("separation", 3)
	_building_actions.visible = false
	vbox.add_child(_building_actions)
	for i in range(Defs.DISCIPLE_DEFS.size()):
		_append_assign_button(i)
	_actions_note = Label.new()
	_actions_note.name = "ActionsNote"
	_actions_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_actions_note.custom_minimum_size = Vector2(190.0, 0.0)
	_actions_note.add_theme_font_size_override("font_size", 10)
	_actions_note.add_theme_color_override("font_color", Defs.COL_GOLD)
	_actions_note.visible = false
	_building_actions.add_child(_actions_note)

	_leave_button = Button.new()
	_leave_button.focus_mode = Control.FOCUS_NONE
	_leave_button.custom_minimum_size = Vector2(190.0, 24.0)
	_leave_button.add_theme_font_size_override("font_size", 11)
	_leave_button.text = Loc.t("hud.leave_button")
	_leave_button.pressed.connect(_on_leave_pressed)
	_building_actions.add_child(_leave_button)

	_rotation_box = VBoxContainer.new()
	_rotation_box.name = "RotationActions"
	_rotation_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rotation_box.add_theme_constant_override("separation", 4)
	_rotation_box.visible = false
	vbox.add_child(_rotation_box)
	_rotation_title = Label.new()
	_rotation_title.add_theme_font_size_override("font_size", 11)
	_rotation_title.add_theme_color_override("font_color", Defs.COL_GOLD)
	_rotation_box.add_child(_rotation_title)
	_rotation_info = Label.new()
	_rotation_info.name = "RotationInfo"
	_rotation_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rotation_info.custom_minimum_size = Vector2(190.0, 0.0)
	_rotation_info.add_theme_font_size_override("font_size", 10)
	_rotation_info.add_theme_color_override("font_color", Defs.COL_TEXT)
	_rotation_box.add_child(_rotation_info)
	_rotation_targets = HBoxContainer.new()
	_rotation_targets.name = "RotationTargets"
	_rotation_targets.add_theme_constant_override("separation", 4)
	_rotation_box.add_child(_rotation_targets)
	for tier in [0, 1]:
		var rt := Button.new()
		rt.name = "RotationTarget%d" % int(tier)
		rt.focus_mode = Control.FOCUS_NONE
		rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rt.custom_minimum_size = Vector2(0.0, 24.0)
		rt.add_theme_font_size_override("font_size", 11)
		rt.pressed.connect(_on_rotation_target_pressed.bind(int(tier)))
		_rotation_targets.add_child(rt)
		_rotation_target_buttons[int(tier)] = rt
	_rotation_toggle = Button.new()
	_rotation_toggle.name = "RotationToggle"
	_rotation_toggle.focus_mode = Control.FOCUS_NONE
	_rotation_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rotation_toggle.custom_minimum_size = Vector2(0.0, 26.0)
	_rotation_toggle.add_theme_font_size_override("font_size", 11)
	_rotation_toggle.pressed.connect(_on_rotation_toggle_pressed)
	_rotation_box.add_child(_rotation_toggle)
	_rotation_note = Label.new()
	_rotation_note.name = "RotationNote"
	_rotation_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rotation_note.custom_minimum_size = Vector2(190.0, 0.0)
	_rotation_note.add_theme_font_size_override("font_size", 10)
	_rotation_note.add_theme_color_override("font_color", Defs.COL_TEXT_DIM)
	_rotation_box.add_child(_rotation_note)

	_wendao_box = VBoxContainer.new()
	_wendao_box.name = "WendaoActions"
	_wendao_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wendao_box.add_theme_constant_override("separation", 4)
	_wendao_box.visible = false
	vbox.add_child(_wendao_box)
	_wendao_candidate_label = Label.new()
	_wendao_candidate_label.name = "CandidateInfo"
	_wendao_candidate_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wendao_candidate_label.custom_minimum_size = Vector2(190.0, 0.0)
	_wendao_candidate_label.add_theme_font_size_override("font_size", 12)
	_wendao_candidate_label.add_theme_color_override("font_color", Defs.COL_GOLD)
	_wendao_box.add_child(_wendao_candidate_label)
	_wendao_box.add_child(HSeparator.new())
	_wendao_stones_label = Label.new()
	_wendao_stones_label.name = "StonesInfo"
	_wendao_stones_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wendao_stones_label.custom_minimum_size = Vector2(190.0, 0.0)
	_wendao_stones_label.add_theme_font_size_override("font_size", 11)
	_wendao_stones_label.add_theme_color_override("font_color", UITheme.COL_TEXT)
	_wendao_box.add_child(_wendao_stones_label)
	_wendao_note = Label.new()
	_wendao_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wendao_note.custom_minimum_size = Vector2(190.0, 0.0)
	_wendao_note.add_theme_font_size_override("font_size", 10)
	_wendao_note.add_theme_color_override("font_color", Defs.COL_TEXT_DIM)
	_wendao_note.text = Loc.t("hud.wendao.note")
	_wendao_box.add_child(_wendao_note)

	_wild_box = VBoxContainer.new()
	_wild_box.name = "WildFieldActions"
	_wild_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wild_box.add_theme_constant_override("separation", 4)
	_wild_box.visible = false
	vbox.add_child(_wild_box)
	_wild_action_button = Button.new()
	_wild_action_button.name = "WildActionButton"
	_wild_action_button.focus_mode = Control.FOCUS_NONE
	_wild_action_button.custom_minimum_size = Vector2(190.0, 26.0)
	_wild_action_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wild_action_button.add_theme_font_size_override("font_size", 11)
	_wild_action_button.pressed.connect(_on_wild_action_pressed)
	_wild_box.add_child(_wild_action_button)
	_wild_note = Label.new()
	_wild_note.name = "WildActionNote"
	_wild_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wild_note.custom_minimum_size = Vector2(190.0, 0.0)
	_wild_note.add_theme_font_size_override("font_size", 10)
	_wild_note.add_theme_color_override("font_color", Defs.COL_GOLD)
	_wild_box.add_child(_wild_note)

	_wuxing_box = VBoxContainer.new()
	_wuxing_box.name = "WuxingActions"
	_wuxing_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wuxing_box.add_theme_constant_override("separation", 4)
	_wuxing_box.visible = false
	vbox.add_child(_wuxing_box)
	_wuxing_info_label = Label.new()
	_wuxing_info_label.name = "WuxingInfo"
	_wuxing_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wuxing_info_label.custom_minimum_size = Vector2(190.0, 0.0)
	_wuxing_info_label.add_theme_font_size_override("font_size", 11)
	_wuxing_info_label.add_theme_color_override("font_color", Defs.COL_GOLD)
	_wuxing_box.add_child(_wuxing_info_label)

	_belt_guide_panel = PanelContainer.new()
	_belt_guide_panel.name = "BeltGuide"
	_belt_guide_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_belt_guide_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_belt_guide_panel.add_theme_stylebox_override("panel", UITheme.make_flat(Color(0.055, 0.126, 0.143, 1.0), UITheme.COL_ACCENT, 1, 4, 8.0, 7.0))
	_belt_guide_panel.visible = false
	dock.add_child(_belt_guide_panel)
	var guide_box := VBoxContainer.new()
	guide_box.add_theme_constant_override("separation", 4)
	_belt_guide_panel.add_child(guide_box)
	_belt_guide_title = Label.new()
	_belt_guide_title.add_theme_font_size_override("font_size", 13)
	_belt_guide_title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	guide_box.add_child(_belt_guide_title)
	_belt_guide_body = Label.new()
	_belt_guide_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_belt_guide_body.custom_minimum_size = Vector2(190.0, 0.0)
	_belt_guide_body.add_theme_font_size_override("font_size", 10)
	_belt_guide_body.add_theme_color_override("font_color", UITheme.COL_TEXT)
	_belt_guide_body.add_theme_constant_override("line_spacing", 2)
	guide_box.add_child(_belt_guide_body)
	var shape_row := HBoxContainer.new()
	shape_row.name = "BeltShapeRow"
	shape_row.add_theme_constant_override("separation", 4)
	guide_box.add_child(shape_row)
	for shape in Defs.BELT_SHAPES:
		var shape_btn := Button.new()
		shape_btn.name = "BeltShape_" + str(shape)
		shape_btn.focus_mode = Control.FOCUS_NONE
		shape_btn.toggle_mode = true
		shape_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shape_btn.custom_minimum_size = Vector2(0.0, 26.0)
		shape_btn.add_theme_font_size_override("font_size", 10)
		shape_btn.pressed.connect(_on_belt_shape_pressed.bind(str(shape)))
		shape_row.add_child(shape_btn)
		_belt_shape_buttons[str(shape)] = shape_btn
	_belt_state_label = Label.new()
	_belt_state_label.name = "BeltStateHint"
	_belt_state_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_belt_state_label.custom_minimum_size = Vector2(190.0, 0.0)
	_belt_state_label.add_theme_font_size_override("font_size", 10)
	_belt_state_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	guide_box.add_child(_belt_state_label)


# ---------------------------------------------------------------------
# 顶部提示条与底部破境横幅
# ---------------------------------------------------------------------
func _build_banner() -> void:
	_bt_banner = Button.new()
	_root.add_child(_bt_banner)
	_bt_banner.focus_mode = Control.FOCUS_NONE
	_bt_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bt_banner.offset_left = -224.0
	_bt_banner.offset_right = 224.0
	_bt_banner.offset_top = -76.0
	_bt_banner.offset_bottom = -48.0
	_bt_banner.add_theme_font_size_override("font_size", 12)
	_bt_banner.add_theme_color_override("font_color", Defs.COL_GOLD)
	_bt_banner.add_theme_color_override("font_hover_color", Defs.COL_GOLD)
	_bt_banner.add_theme_color_override("font_pressed_color", Defs.COL_GOLD)
	_bt_banner.visible = false
	_bt_banner.pressed.connect(_on_banner_pressed)

	_toast = Label.new()
	_root.add_child(_toast)
	_toast.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 18)
	_toast.add_theme_color_override("font_color", Defs.COL_GOLD)
	_toast.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.09, 0.95))
	_toast.add_theme_constant_override("outline_size", 4)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false


func _build_toast() -> void:
	# 提示条已在 _build_banner 内创建；此处仅确保不在最上层拦截输入。
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _build_codex() -> void:
	_codex_panel = PanelContainer.new()
	_codex_panel.name = "SectCodex"
	_root.add_child(_codex_panel)
	# 大书页居中于入口行与底部建造栏之间；具体尺寸随逻辑视口计算，125% 缩放下也不越界。
	_codex_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_codex_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(1.0, UITheme.COL_BORDER, 14.0, 12.0))
	_codex_panel.visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_codex_panel.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	box.add_child(header)
	_codex_title = Label.new()
	_codex_title.add_theme_font_size_override("font_size", 20)
	_codex_title.add_theme_color_override("font_color", Defs.COL_GOLD)
	header.add_child(_codex_title)
	_codex_seal = Label.new()
	_codex_seal.name = "HonorSeal"
	_codex_seal.add_theme_font_size_override("font_size", 12)
	_codex_seal.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
	_codex_seal.add_theme_stylebox_override("normal", UITheme.make_flat(Color(0.36, 0.12, 0.10, 0.95), Color(1.0, 0.62, 0.43), 1, 3, 7.0, 2.0))
	_codex_seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_codex_seal.visible = false
	header.add_child(_codex_seal)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_codex_close = Button.new()
	_codex_close.focus_mode = Control.FOCUS_NONE
	_codex_close.custom_minimum_size = Vector2(52.0, 24.0)
	_codex_close.add_theme_font_size_override("font_size", 11)
	_codex_close.pressed.connect(_on_codex_close_pressed)
	header.add_child(_codex_close)
	box.add_child(HSeparator.new())
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	box.add_child(tabs)
	for tid in ["disciples", "items", "vein", "wuxing"]:
		var tab := Button.new()
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size = Vector2(84.0, 26.0)
		tab.add_theme_font_size_override("font_size", 12)
		tab.pressed.connect(_on_codex_tab_pressed.bind(tid))
		tabs.add_child(tab)
		_codex_tabs[tid] = tab
	_codex_scroll = ScrollContainer.new()
	_codex_scroll.name = "CodexScroll"
	_codex_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_codex_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_codex_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_codex_scroll.follow_focus = true
	_codex_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_codex_scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	box.add_child(_codex_scroll)
	_codex_body = Label.new()
	_codex_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_codex_body.custom_minimum_size = Vector2(CODEX_MAX_SIZE.x - 40.0, 0.0)
	_codex_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_body.add_theme_font_size_override("font_size", 13)
	_codex_body.add_theme_color_override("font_color", Defs.COL_TEXT)
	_codex_body.add_theme_constant_override("line_spacing", 5)
	_codex_scroll.add_child(_codex_body)
	_layout_codex_page()


func _layout_codex_page() -> void:
	if _codex_panel == null or _root == null:
		return
	var available: Vector2 = _root.size - Vector2(CODEX_SIDE_MARGIN * 2.0, CODEX_TOP + CODEX_BOTTOM_MARGIN)
	var page_size: Vector2 = Vector2(
		minf(CODEX_MAX_SIZE.x, maxf(320.0, available.x)),
		minf(CODEX_MAX_SIZE.y, maxf(176.0, available.y))
	)
	_codex_panel.custom_minimum_size = page_size
	_codex_panel.size = page_size
	_codex_panel.position = Vector2(roundf((_root.size.x - page_size.x) * 0.5), CODEX_TOP)
	if _codex_body != null:
		_codex_body.custom_minimum_size.x = maxf(280.0, page_size.x - 40.0)


func _build_ring_panel() -> void:
	_ring_panel = StorageRingPanel.new()
	_root.add_child(_ring_panel)
	_ring_panel.return_requested.connect(_on_ring_panel_return_requested)
	_ring_panel.closed.connect(_on_ring_panel_closed)
	_layout_ring_panel()


func _layout_ring_panel() -> void:
	if _ring_panel == null or _root == null:
		return
	var dock_reserve: float = -SEL_DOCK_LEFT
	var usable_width: float = maxf(248.0, _root.size.x - dock_reserve)
	_ring_panel.position = Vector2(maxf(8.0, roundf((usable_width - _ring_panel.custom_minimum_size.x) * 0.5)), SEL_DOCK_TOP)


func _build_card() -> void:
	_card_panel = PanelContainer.new()
	_card_panel.name = "BreakthroughCard"
	_root.add_child(_card_panel)
	_card_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card_panel.offset_left = -220.0
	_card_panel.offset_right = 220.0
	_card_panel.offset_top = 96.0
	_card_panel.offset_bottom = 206.0
	_card_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_card_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(1.4, Defs.COL_GOLD, 16.0, 14.0))
	_card_panel.visible = false
	_card_panel.mouse_entered.connect(_on_card_mouse_entered)
	_card_panel.mouse_exited.connect(_on_card_mouse_exited)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	_card_panel.add_child(box)
	_card_title = Label.new()
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_title.add_theme_font_size_override("font_size", 19)
	_card_title.add_theme_color_override("font_color", Defs.COL_GOLD)
	box.add_child(_card_title)
	_card_body = Label.new()
	_card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_body.custom_minimum_size = Vector2(400.0, 0.0)
	_card_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_body.add_theme_font_size_override("font_size", 12)
	_card_body.add_theme_color_override("font_color", Defs.COL_TEXT)
	_card_body.add_theme_constant_override("line_spacing", 3)
	box.add_child(_card_body)
	_card_button = Button.new()
	_card_button.focus_mode = Control.FOCUS_NONE
	_card_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card_button.custom_minimum_size = Vector2(150.0, 26.0)
	_card_button.add_theme_font_size_override("font_size", 11)
	_card_button.pressed.connect(_on_card_confirm_pressed)
	box.add_child(_card_button)
	_card_hint = Label.new()
	_card_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_hint.add_theme_font_size_override("font_size", 10)
	_card_hint.add_theme_color_override("font_color", Defs.COL_TEXT_DIM)
	box.add_child(_card_hint)


func _build_mode_banner() -> void:
	_mode_panel = PanelContainer.new()
	_mode_panel.name = "DemolishBanner"
	_root.add_child(_mode_panel)
	_mode_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_mode_panel.offset_left = -186.0
	_mode_panel.offset_right = 186.0
	_mode_panel.offset_top = 8.0
	_mode_panel.offset_bottom = 34.0
	_mode_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_panel.add_theme_stylebox_override("panel", UITheme.make_flat(Color(0.20, 0.075, 0.065, 0.96), UITheme.COL_DANGER, 1, 4, 8.0, 4.0))
	_mode_panel.visible = false
	_mode_label = Label.new()
	_mode_label.name = "DemolishHint"
	_mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mode_label.add_theme_font_size_override("font_size", 12)
	_mode_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_mode_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_panel.add_child(_mode_label)


func _ensure_station_button(i: int) -> void:
	while _station_buttons.size() <= i:
		var idx: int = _station_buttons.size()
		var btn := Button.new()
		btn.name = "StationButton_%d" % idx
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 24.0)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(_on_station_pressed.bind(idx))
		_wuxing_box.add_child(btn)
		_station_buttons.append(btn)


func _wuxing_applies(b) -> bool:
	if b == null:
		return false
	var def: Dictionary = Defs.BUILDING_KINDS.get(str(b.kind), {})
	return bool(def.get("stationable", false)) or str(b.kind) in ["julingzhen", "julingshi", Defs.QINGYA_PLOT_KIND, Defs.CHIYANG_PLOT_KIND]


func _wuxing_detail_lines(w, b) -> PackedStringArray:
	var lines := PackedStringArray()
	var info: Dictionary = w.building_bonus_detail(b)
	var root_id: String = str(info["qi_root"])
	if bool(info["dual"]):
		lines.append(Loc.tf("hud.wuxing.qi_dual", [Defs.root_name("metal"), int(w.root_qi_percent("metal")), Defs.root_name("fire"), int(w.root_qi_percent("fire")), int(info["qi_percent"])]))
	elif root_id != "":
		lines.append(Loc.tf("hud.wuxing.qi_line", [Defs.root_name(root_id), int(info["qi_percent"])]))
	if int(info["stationed"]) >= 0:
		var d = w.disciples[int(info["stationed"])]
		lines.append(Loc.tf("hud.wuxing.worker_line", [w.disciple_name_at(d.index), w.disciple_root_at(d.index), Defs.realm_name(str(d.realm)), int(info["station_work"]), int(info["station_same"])]))
		lines.append(Loc.tf("hud.wuxing.efficiency", [int(info["total"]), 100 + int(info["total"])]))
	elif bool(Defs.BUILDING_KINDS[str(b.kind)].get("stationable", false)):
		lines.append(Loc.t("hud.wuxing.no_worker"))
		lines.append(Loc.tf("hud.wuxing.efficiency", [int(info["total"]), 100 + int(info["total"])]))
	else:
		lines.append(Loc.tf("hud.wuxing.efficiency", [int(info["total"]), 100 + int(info["total"])]))
	return lines


func _refresh_wuxing_panel(w, b) -> void:
	var info_lines: PackedStringArray = _wuxing_detail_lines(w, b)
	_wuxing_info_label.text = "\n".join(info_lines)
	var stationable: bool = bool(Defs.BUILDING_KINDS[str(b.kind)].get("stationable", false))
	for i in range(w.disciples.size()):
		_ensure_station_button(i)
	for i in range(_station_buttons.size()):
		var sb: Button = _station_buttons[i]
		if i >= w.disciples.size() or not stationable:
			sb.visible = false
			continue
		sb.visible = true
		var d = w.disciples[i]
		var who: String = w.disciple_name_at(i)
		var reason: String = ""
		var choice: String = _disciple_choice_label(w, i)
		if d.stationed_at == b and d.phase == "stationed":
			sb.text = Loc.tf("hud.wuxing.recall_button", [choice])
			sb.tooltip_text = Loc.tf("hud.wuxing.tip.recall", [who, Defs.building_name(str(b.kind))])
			sb.disabled = false
			sb.modulate = Color(1.0, 0.86, 0.55)
			continue
		sb.modulate = Color(1.0, 1.0, 1.0)
		if int(b.occupant) != -1:
			reason = "occupied"
		elif d.assigned_room != null:
			reason = "room"
		elif d.stationed_at != null:
			reason = "elsewhere"
		elif d.phase == "breaking":
			reason = "breaking"
		sb.disabled = reason != ""
		sb.text = Loc.tf("hud.wuxing.station_button", [choice])
		sb.tooltip_text = "" if reason == "" else Loc.t("hud.wuxing.tip." + reason)
		if reason != "":
			sb.text += Loc.t("hud.wuxing.unavailable_mark")


## 弟子选择入口始终带境界、灵根与当前去向，不靠颜色猜状态。
func _disciple_choice_label(w, i: int) -> String:
	var d = w.disciples[i]
	var state: String = Loc.t("hud.disciple.state.idle")
	if d.phase == "breaking":
		state = Loc.t("hud.status.breaking")
	elif d.stationed_at != null:
		state = Loc.tf("hud.disciple.state.stationed", [Defs.building_name(str(d.stationed_at.kind))])
	elif d.assigned_room != null:
		state = Loc.t("hud.disciple.state.cultivating")
	return Loc.tf("hud.disciple.identity", [w.disciple_name_at(i), w.disciple_root_at(i), Defs.realm_name(str(d.realm)), state])


func _append_assign_button(i: int) -> void:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0.0, 24.0)
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_size_override("font_size", 11)
	var who: String = _disciple_choice_label(world, i) if world != null and i < world.disciples.size() else Defs.disciple_name(i)
	btn.text = Loc.tf("hud.assign_button", [who])
	btn.pressed.connect(_on_assign_pressed.bind(i))
	if _actions_note != null and _actions_note.get_parent() == _building_actions:
		_building_actions.add_child(btn)
		_building_actions.move_child(btn, _actions_note.get_index())
	else:
		_building_actions.add_child(btn)
	_assign_buttons.append(btn)


func _append_disciple_label() -> void:
	var secondary: VBoxContainer = _guide_extra.get_node("GuideSecondary")
	var lab := Label.new()
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.custom_minimum_size = Vector2(238.0, 0.0)
	lab.add_theme_font_size_override("font_size", 11)
	lab.add_theme_color_override("font_color", Defs.COL_TEXT_DIM)
	secondary.add_child(lab)
	secondary.move_child(lab, _keys_label.get_index())
	_disciple_labels.append(lab)


## 静态控件文案：首次构建后与运行时切换语言时调用；动态文案由 refresh() 每帧刷新。
func _apply_static_texts() -> void:
	_locale_cache = Loc.get_locale()
	if _title_label != null:
		_title_label.text = Loc.t("game.title")
	if _keys_label != null:
		_keys_label.text = Loc.t("hud.keys_help.line1") + "\n" + Loc.t("hud.keys_help.line2") + "\n" + Loc.t("hud.keys_help.line3")
	plant_button.text = Loc.t("hud.toolbar.plant")
	plant_button.tooltip_text = Loc.t("hud.toolbar.plant_tip")
	_layout_toolbar()
	for i in range(_assign_buttons.size()):
		var ab: Button = _assign_buttons[i]
		var who: String = _disciple_choice_label(world, i) if world != null and i < world.disciples.size() else Defs.disciple_name(i)
		ab.text = Loc.tf("hud.assign_button", [who])
	for sb in _station_buttons:
		(sb as Button).text = Loc.t("hud.wuxing.station_button_unbound")
	if _leave_button != null:
		_leave_button.text = Loc.t("hud.leave_button")
	if _wendao_note != null:
		_wendao_note.text = Loc.t("hud.wendao.note")
	if _rotation_title != null:
		_rotation_title.text = Loc.t("hud.rotation.title")
		_rotation_note.text = Loc.t("hud.rotation.note")
	for tier in _rotation_target_buttons:
		_rotation_target_buttons[tier].text = Loc.t("hud.rotation.target.%d" % int(tier))
	if _recipe_label != null:
		_recipe_label.text = Loc.t("hud.desc.recipe")
	if _advice_title != null:
		_advice_title.text = Loc.t("hud.advice.title")
	if _belt_guide_panel != null:
		_belt_guide_title.text = Loc.t("hud.belt_guide.title")
		_belt_guide_body.text = "\n".join([
			"· " + Loc.t("hud.belt_guide.drag"),
			"· " + Loc.t("hud.belt_guide.tap"),
			"· " + Loc.t("hud.belt_guide.flow"),
		])
		for shape in _belt_shape_buttons:
			(_belt_shape_buttons[shape] as Button).text = Loc.t("hud.belt_guide.shape." + str(shape))
		_refresh_belt_controls()
	if _recipe_hint != null:
		_recipe_hint.text = Loc.t("hud.recipe.hint")
	for i in range(mini(_recipe_buttons.size(), DANLU_RECIPE_ORDER.size())):
		_recipe_buttons[i].text = Loc.t("hud.recipe." + DANLU_RECIPE_ORDER[i])
	if _pause_button != null:
		_pause_button.text = Loc.t("hud.speed.resume") if _speed_state == 0 else Loc.t("hud.speed.pause")
	if _overview_button != null:
		_overview_button.text = Loc.t("hud.zoom.restore" if _overview_active else "hud.zoom.overview")
		_overview_button.tooltip_text = Loc.t("hud.zoom.restore.tip" if _overview_active else "hud.zoom.overview.tip")
		_overview_button.modulate = Color(1.0, 0.86, 0.55) if _overview_active else Color(1.0, 1.0, 1.0)
	if _guide_toggle != null:
		_guide_toggle.tooltip_text = Loc.t("hud.book.guide.tip")
		_guide_toggle.text = Loc.t("hud.book.guide")
	if _mode_label != null:
		_mode_label.text = Loc.t("hud.demolish.banner")
	if _casket_label != null:
		_casket_label.tooltip_text = Loc.t("hud.caskets_hint")
		_casket_label.text = Loc.tf("hud.caskets", [world.casket_count() if world != null else 0])
		if world != null and int(world.pending_caskets) > 0:
			_casket_label.tooltip_text = Loc.tf("hud.caskets_hint_pending", [Loc.t("hud.caskets_hint"), int(world.pending_caskets)])
		if world != null and int(world.pending_wendao_refund) > 0:
			_casket_label.tooltip_text += "\n" + Loc.tf("hud.ring.pending_refund", [int(world.pending_wendao_refund)])
	if _ring_button != null:
		var ring_used: int = world.storage_ring.used_slots() if world != null else 0
		var ring_cap: int = world.storage_ring.capacity_slots() if world != null else Defs.STORAGE_RING_SLOTS
		_ring_button.text = Loc.tf("hud.ring.button", [ring_used, ring_cap])
		_ring_button.tooltip_text = Loc.t("hud.ring.tip")
	if _ring_panel != null and not _ring_panel.visible:
		_ring_panel._title.text = Loc.t("hud.ring.title")
		_ring_panel._close_button.text = Loc.t("hud.ring.close")
	if _codex_button != null:
		_codex_button.text = Loc.t("hud.book.codex")
		_codex_button.tooltip_text = Loc.t("hud.book.codex.tip")
	if _codex_title != null:
		_codex_title.text = Loc.t("hud.codex.title")
		_codex_seal.text = Loc.t("hud.codex.seal")
		_codex_close.text = Loc.t("hud.codex.close")
		_codex_body.add_theme_font_size_override("font_size", 13)
	for tid in _codex_tabs:
		_codex_tabs[tid].text = Loc.t("hud.codex.tab.%s" % str(tid))
	if _card_button != null:
		_card_button.text = Loc.t("card.dismiss")
		_card_hint.text = Loc.t("card.auto_hint")
	_sync_book_controls()


# ---------------------------------------------------------------------
# 对外接口
# ---------------------------------------------------------------------
func _layout_toast() -> void:
	if _toast == null or _root == null:
		return
	# 默认贴右上方且让开手札；两侧面板都开着时收拢到其间的地图上部，不盖住按钮或状态。
	var width: float = minf(TOAST_MAX_WIDTH, maxf(120.0, _root.size.x - TOAST_EDGE_MARGIN * 2.0))
	var right_offset: float = -TOAST_EDGE_MARGIN
	if _sel_panel != null and _sel_scroll != null and _sel_panel.is_visible_in_tree() and _sel_scroll.is_visible_in_tree():
		var root_left: float = _root.get_global_rect().position.x
		var sel_left: float = (_sel_scroll.get_global_rect().position.x - root_left) / _ui_scale
		var gap_width: float = sel_left - TOAST_EDGE_MARGIN * 2.0
		if _guide_book != null and _guide_book.is_visible_in_tree():
			var guide_right: float = (_guide_book.get_global_rect().end.x - root_left) / _ui_scale
			gap_width = sel_left - TOAST_EDGE_MARGIN - maxf(TOAST_EDGE_MARGIN, guide_right + TOAST_EDGE_MARGIN)
		if gap_width >= 120.0:
			width = minf(width, gap_width)
			right_offset = sel_left - TOAST_EDGE_MARGIN - _root.size.x
	_toast.offset_left = right_offset - width
	_toast.offset_right = right_offset
	_toast.offset_top = TOAST_TOP_OFFSET
	var font: Font = _toast.get_theme_font("font")
	var font_size: int = _toast.get_theme_font_size("font_size")
	var measured: Vector2 = font.get_multiline_string_size(_toast.text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size)
	var height: float = maxf(32.0, ceilf(measured.y) + 8.0)
	_toast.offset_bottom = TOAST_TOP_OFFSET + height


func show_toast(text: String) -> void:
	_toast.text = text
	_layout_toast()
	_toast.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_toast.visible = true
	_toast.move_to_front()
	_toast_timer = 3.0


## 掌门手札：再点一次完全合上，只留同级入口；打开时自动合上宗门志。
func toggle_guide() -> void:
	if _overview_active:
		overview_exit_requested.emit()
		_guide_expanded = true
		_codex_panel.visible = false
	else:
		_guide_expanded = not _guide_expanded
		if _guide_expanded:
			_codex_panel.visible = false
			close_ring_panel()
	_sync_book_controls()
	_layout_toast()


func _on_overview_pressed() -> void:
	close_ring_panel()
	overview_requested.emit()


## 全图模式只收起 HUD 浮层，不改动任何模拟、手札偏好或奖励状态；退出时恢复进入前的展开状态。
func set_overview_active(active: bool) -> void:
	if active == _overview_active:
		return
	if active:
		_overview_return_guide = _guide_expanded
		_overview_return_codex = is_codex_open()
		_overview_active = true
		_codex_panel.visible = false
		close_ring_panel()
	else:
		_overview_active = false
		_guide_expanded = _overview_return_guide
		_codex_panel.visible = _overview_return_codex
		if _codex_panel.visible and world != null:
			_refresh_codex(world)
	if _speed_bar != null:
		_speed_bar.visible = not _overview_active
	if _toolbar != null:
		_toolbar.visible = not _overview_active
	if _toast != null and _overview_active:
		_toast.visible = false
	if _overview_button != null:
		_overview_button.text = Loc.t("hud.zoom.restore" if _overview_active else "hud.zoom.overview")
		_overview_button.tooltip_text = Loc.t("hud.zoom.restore.tip" if _overview_active else "hud.zoom.overview.tip")
		_overview_button.modulate = Color(1.0, 0.86, 0.55) if _overview_active else Color(1.0, 1.0, 1.0)
	_sync_book_controls()


func is_guide_collapsed() -> bool:
	return not _guide_expanded or _overview_active


func _sync_book_controls() -> void:
	if _guide_panel == null:
		return
	if _guide_toggle != null:
		_guide_toggle.set_pressed_no_signal(_guide_expanded and not _overview_active)
		_guide_toggle.tooltip_text = Loc.t("hud.book.guide.tip")
	if _codex_button != null:
		_codex_button.set_pressed_no_signal(is_codex_open())
		_codex_button.tooltip_text = Loc.t("hud.book.codex.tip")
	if _ring_button != null:
		_ring_button.set_pressed_no_signal(is_ring_panel_open())
		_ring_button.modulate = Color(1.0, 0.86, 0.55) if is_ring_panel_open() else Color(1.0, 1.0, 1.0)
	var show_body: bool = _guide_expanded and not _overview_active and not _guide_hint.is_empty()
	if _guide_book != null:
		_guide_book.visible = show_body
	if _guide_scroll != null:
		_guide_scroll.visible = show_body
	if _guide_content != null:
		_guide_content.visible = show_body
	if _guide_extra != null:
		_guide_extra.visible = show_body and _guide_goal_id != ""
	if _guide_panel != null:
		_guide_panel.reset_size()
	if show_body:
		_queue_guide_scroll_fit()


## 收起态不保留提示条、进度或任何正文占位，仅保留入口与独立营造匣位。
func _update_guide_compact() -> void:
	if _guide_compact != null:
		_guide_compact.visible = false
	if _guide_compact_content != null:
		_guide_compact_content.visible = false


func _guide_context_key() -> String:
	if world == null or _guide_goal_id == "":
		return ""
	return "%s:%s" % [str(world.get_instance_id()), _guide_goal_id]


func refresh(w, sel, hint_text: String, current_tool: String, speed_state: int, transplant_kind: String = "", belt_shape: String = "straight", belt_dir: Vector2i = Vector2i.RIGHT) -> void:
	world = w
	_speed_state = speed_state
	_transplant_active_kind = transplant_kind
	_belt_shape = belt_shape
	_belt_dir = belt_dir
	if _locale_cache != Loc.get_locale():
		_apply_static_texts()
	_refresh_belt_controls()
	_guide_hint = hint_text
	_hint_label.text = hint_text
	var selection_visible: bool = w != null and sel != null and w.buildings.has(sel) and not is_codex_open() and not _overview_active
	_belt_guide_panel.visible = w != null and current_tool == "belt" and not selection_visible and not is_codex_open() and not _overview_active
	if w == null:
		_guide_goal_id = ""
		_guide_goal = ""
		_guide_goal_pending = false
		_guide_toggle.visible = true
		_guide_extra.visible = false
		_guide_content.visible = _guide_expanded and not _overview_active and _guide_hint != ""
		_update_guide_compact()
		_advice_panel.visible = false
		_sel_panel.visible = false
		_sel_scroll.visible = false
		_sel_scroll.custom_minimum_size.y = 0.0
		_sel_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_recipe_note.visible = false
		_actions_note.visible = false
		_building_actions.visible = false
		_wendao_box.visible = false
		_wild_box.visible = false
		_wuxing_box.visible = false
		_transplant_toolbar.visible = false
		_ring_selected = null
		if _ring_panel != null:
			_ring_panel.visible = false
		if _ring_button != null:
			_ring_button.text = Loc.tf("hud.ring.button", [0, Defs.STORAGE_RING_SLOTS])
		if _card_panel != null:
			_card_panel.visible = false
		_sync_book_controls()
		_layout_toast()
		return
	_casket_label.text = Loc.tf("hud.caskets", [w.casket_count()])
	_casket_label.tooltip_text = Loc.t("hud.caskets_hint")
	if int(w.pending_caskets) > 0:
		_casket_label.tooltip_text = Loc.tf("hud.caskets_hint_pending", [Loc.t("hud.caskets_hint"), int(w.pending_caskets)])
	if int(w.pending_wendao_refund) > 0:
		_casket_label.tooltip_text += "\n" + Loc.tf("hud.ring.pending_refund", [int(w.pending_wendao_refund)])
	_ring_button.text = Loc.tf("hud.ring.button", [w.storage_ring.used_slots(), w.storage_ring.capacity_slots()])
	_ring_selected = sel if sel != null and w.buildings.has(sel) else null
	if _ring_panel.visible:
		_ring_panel.refresh(w, _ring_selected)
		_ring_panel.reset_size()
		_layout_ring_panel()
	_refresh_card(w)
	if _codex_panel.visible:
		_refresh_codex(w)
	var secondary: VBoxContainer = _guide_extra.get_node("GuideSecondary")
	while _disciple_labels.size() < w.disciples.size():
		_append_disciple_label()
	for i in range(_disciple_labels.size()):
		if i >= w.disciples.size():
			_disciple_labels[i].visible = false
			continue
		_disciple_labels[i].visible = true
		var d = w.disciples[i]
		var parts := PackedStringArray()
		parts.append(Loc.tf("hud.disciple_line", [w.disciple_name_at(d.index), w.disciple_root_at(d.index)]))
		var rule: Dictionary = Defs.cultivation_rule(d.realm_tier)
		if d.phase == "breaking":
			parts.append(Loc.t("hud.status.breaking"))
		elif d.phase == "stationed" and d.stationed_at != null:
			parts.append(Loc.tf("hud.status.stationed", [Defs.building_name(str(d.stationed_at.kind)), Defs.realm_name(str(d.realm))]))
		elif rule.is_empty():
			parts.append(Loc.tf("hud.status.realm_done", [Defs.realm_name(d.realm)]))
		else:
			parts.append(Loc.tf("hud.status.cultivation_realm", [Defs.realm_name(d.realm), int(d.cultivation), int(rule["cap"])]))
		if d.assigned_room != null:
			parts.append(Loc.t("hud.status.in_room"))
		if d.waiting_for_pill:
			parts.append(Loc.t("hud.status.needs_pill"))
		_disciple_labels[i].text = "，".join(parts)

	var tools_changed := false
	for tid in _tool_buttons:
		var tb: Button = _tool_buttons[tid]
		var available: bool = w.can_build(str(tid))
		if tb.visible != available:
			tb.visible = available
			tools_changed = true
		tb.modulate = Color(1.0, 0.86, 0.55) if str(tid) == current_tool else Color(1.0, 1.0, 1.0)
	if tools_changed:
		_layout_toolbar()
	_refresh_transplant_bar(w)
	var g: Dictionary = w.current_guide()
	if g.is_empty():
		_guide_goal_id = ""
		_guide_goal = Loc.t("guide.all_done")
		_guide_title.text = Loc.t("guide.all_done")
		secondary.visible = false
		_recipe_hint.visible = false
		_guide_toggle.visible = true
		_guide_toggle.disabled = false
		_guide_extra.visible = false
		_guide_goal_pending = false
		_guide_seen_key = ""
	else:
		_guide_goal_id = str(g["id"])
		_guide_goal = Loc.tf("guide.title_line", [Loc.t(str(g["title"]))])
		_guide_title.text = Loc.tf("guide.title_line", [Loc.t(str(g["title"]))])
		_guide_detail.text = Loc.tf("guide.progress", [w.guide_progress(str(g["id"])), int(g["target"])])
		_guide_bar.max_value = int(g["target"])
		_guide_bar.value = w.guide_progress(str(g["id"]))
		secondary.visible = true
		_recipe_hint.visible = not w.can_build("julingshi")
		_guide_toggle.visible = true
		_guide_toggle.disabled = false
		_guide_extra.visible = _guide_expanded and not _overview_active and not _guide_hint.is_empty()
		var key: String = _guide_context_key()
		_guide_goal_pending = _guide_expanded and key != _guide_seen_key
		_guide_seen_key = key
	_sync_book_controls()

	var paused: bool = speed_state == 0
	if _pause_button != null:
		_pause_button.text = Loc.t("hud.speed.resume") if paused else Loc.t("hud.speed.pause")
		_pause_button.modulate = Color(1.0, 0.86, 0.55) if paused else Color(1.0, 1.0, 1.0)
	for sp in _speed_buttons:
		var sb: Button = _speed_buttons[sp]
		sb.modulate = Color(1.0, 0.86, 0.55) if (not paused and int(sp) == speed_state) else Color(1.0, 1.0, 1.0)

	var bt_d = null
	for d in w.disciples:
		if d.phase == "breaking":
			bt_d = d
			break
	if bt_d != null:
		var banner_prefix: String = "hud.banner." + ("charge" if bt_d.breakthrough_stage == "charge" else "burst")
		var next_realm: String = str(Defs.cultivation_rule(bt_d.realm_tier).get("next_realm", ""))
		_bt_banner.text = Loc.tf(banner_prefix, [w.disciple_name_at(bt_d.index), Defs.realm_name(next_realm)])
		_bt_banner.visible = not _overview_active
	else:
		_bt_banner.visible = false

	if sel == null or not w.buildings.has(sel) or is_codex_open() or _overview_active:
		_advice_panel.visible = false
		_sel_panel.visible = false
		_sel_scroll.visible = false
		_sel_scroll.custom_minimum_size.y = 0.0
		_sel_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_recipe_note.visible = false
		_actions_note.visible = false
		_building_actions.visible = false
		_rotation_box.visible = false
		_wendao_box.visible = false
		_wild_box.visible = false
		_wuxing_box.visible = false
		_layout_toast()
		return
	_sel_panel.visible = true
	_sel_scroll.visible = true
	_sel_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	var def = Defs.BUILDING_KINDS[sel.kind]
	_sel_title.text = Defs.building_name(sel.kind)
	var readout := _describe(sel, w)
	_status_label.text = str(readout["state"])
	_detail_label.text = "\n".join(readout["detail"])
	_status_label.add_theme_color_override("font_color", readout["color"])
	var advice_text: String = _format_advice(w, sel)
	_advice_label.text = advice_text
	_advice_panel.visible = advice_text != ""
	if sel.kind == "danlu":
		_recipe_label.visible = true
		_recipe_label.text = Loc.tf("hud.desc.recipe_now", [Defs.recipe_name(str(sel.recipe_id))]) if str(sel.recipe_id) != "" else Loc.t("hud.desc.recipe_none")
		var available: Array[String] = w.available_recipes(sel)
		for i in range(mini(_recipe_buttons.size(), DANLU_RECIPE_ORDER.size())):
			var rb: Button = _recipe_buttons[i]
			var rid: String = DANLU_RECIPE_ORDER[i]
			rb.visible = available.has(rid)
			if not rb.visible:
				continue
			var base_text: String = Loc.t("hud.recipe." + rid)
			if sel.recipe_id == rid:
				base_text += Loc.t("hud.recipe.current_mark")
			if sel.crafting and sel.active_recipe_id == rid:
				base_text += Loc.t("hud.recipe.crafting_mark")
			rb.disabled = false
			rb.text = base_text
			rb.tooltip_text = base_text
			if sel.crafting:
				rb.disabled = true
				rb.tooltip_text = Loc.t("hud.recipe.crafting_lock") if sel.active_recipe_id == rid else Loc.t("hud.recipe.switch_lock")
			elif w.danlu_recipe_block_reason(sel, rid) == "ring_full":
				rb.disabled = true
				rb.tooltip_text = Loc.t("hud.recipe.ring_full_lock")
		_recipe_note.visible = sel.crafting or str(sel.recipe_id) == ""
		_recipe_note.text = Loc.t("hud.desc.recipe") if sel.crafting else (Loc.t("hud.recipe.select_first") if str(sel.recipe_id) == "" else "")
	else:
		_recipe_label.visible = false
		_recipe_note.visible = false
		for rb in _recipe_buttons:
			rb.visible = false
	var is_room: bool = sel.kind == "xiulian"
	var room_breaking: bool = is_room and sel.occupant != -1 and w.disciples[sel.occupant].phase == "breaking"
	_building_actions.visible = is_room and not room_breaking
	var any_locked: bool = false
	var any_ascended: bool = false
	var any_stationed: bool = false
	while _assign_buttons.size() < w.disciples.size():
		_append_assign_button(_assign_buttons.size())
	var assign_count: int = _assign_buttons.size()
	for i in range(assign_count):
		var ab: Button = _assign_buttons[i]
		if i >= w.disciples.size():
			ab.visible = false
			continue
		ab.visible = true
		if is_room:
			var d = w.disciples[i]
			var reason: String = ""
			var no_cultivation_path: bool = Defs.cultivation_rule(d.realm_tier).is_empty()
			if sel.occupant != -1:
				reason = Loc.t("hud.assign.reason.room_occupied")
			elif d.stationed_at != null:
				any_stationed = true
				reason = Loc.t("hud.assign.reason.stationed")
			elif no_cultivation_path:
				reason = Loc.t("hud.assign.reason.ascended")
				any_ascended = true
			elif d.assigned_room != null:
				reason = Loc.t("hud.assign.reason.elsewhere")
			ab.disabled = reason != ""
			ab.text = Loc.tf("hud.assign_button", [_disciple_choice_label(w, i)]) + reason
			any_locked = any_locked or ab.disabled
			ab.tooltip_text = ""
			if sel.occupant != -1:
				ab.tooltip_text = Loc.t("hud.actions_note.room_occupied")
			elif d.stationed_at != null:
				ab.tooltip_text = Loc.t("hud.actions_note.stationed")
			elif no_cultivation_path:
				ab.tooltip_text = Loc.t("hud.actions_note.ascended")
			elif d.assigned_room != null:
				ab.tooltip_text = Loc.t("hud.actions_note.elsewhere")
	if is_room:
		_leave_button.visible = sel.occupant != -1
		_leave_button.disabled = false
		_leave_button.text = Loc.t("hud.leave_button")
		_actions_note.visible = any_locked
		if any_locked:
			if sel.occupant != -1:
				_actions_note.text = Loc.t("hud.actions_note.room_occupied")
			elif any_stationed:
				_actions_note.text = Loc.t("hud.actions_note.stationed")
			elif any_ascended:
				_actions_note.text = Loc.t("hud.actions_note.ascended")
			else:
				_actions_note.text = Loc.t("hud.actions_note.elsewhere")
	else:
		_actions_note.visible = false
	_rotation_box.visible = sel.kind == "xiulian"
	if _rotation_box.visible:
		_refresh_rotation_panel(w, sel)
	_wendao_box.visible = sel.kind == Defs.WENDAO_KIND
	if _wendao_box.visible:
		_refresh_wendao_panel(w, sel)
	_refresh_wild_field_panel(w, sel)
	_wuxing_box.visible = w.wuxing_unlocked() and _wuxing_applies(sel)
	if _wuxing_box.visible:
		_refresh_wuxing_panel(w, sel)
	_queue_sel_scroll_fit()
	_layout_toast()


func _refresh_transplant_bar(w) -> void:
	_transplant_toolbar.visible = not _transplant_active_kind.is_empty()
	plant_button.modulate = Color(1.0, 0.86, 0.55) if _transplant_toolbar.visible else Color.WHITE
	if not _transplant_toolbar.visible:
		return
	for kind in Defs.PLANT_KINDS:
		var tb: Button = _transplant_buttons[kind]
		var item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[kind])
		tb.text = Loc.tf("hud.wild.pending_button", [Defs.item_name(item), w.storage_ring.count(item), Defs.TRANSPLANT_PLANT_COST])
		tb.modulate = Color(1.0, 0.86, 0.55) if _transplant_active_kind == str(kind) else Color.WHITE
		tb.tooltip_text = Loc.tf("hud.wild.pending_tip", [Defs.item_name(item), Defs.TRANSPLANT_PLANT_COST])


func _refresh_wild_field_panel(w, sel) -> void:
	var action: String = w.wild_field_action_at(sel.origin)
	_wild_box.visible = action != ""
	if not _wild_box.visible:
		return
	var kind: String = str(sel.kind)
	var item: String = str(Defs.TRANSPLANT_FIELD_ITEMS[kind])
	var base_return: int = Defs.TRANSPLANT_PLANT_COST if action == "relocate" else Defs.FIELD_UPROOT_RETURN
	_wild_action_button.disabled = false
	_wild_action_button.modulate = Color(1.0, 0.86, 0.55)
	_wild_action_button.text = Loc.tf("hud.wild.uproot_button", [base_return])
	if action == "relocate":
		_wild_note.text = Loc.tf("hud.desc.wild_transplanted", [Defs.item_name(item), base_return, Defs.TRANSPLANT_PLANT_COST])
	else:
		_wild_note.text = Loc.tf("hud.desc.wild_initial", [base_return, Defs.item_name(item), Defs.TRANSPLANT_PLANT_COST])
	_wild_action_button.tooltip_text = _wild_note.text


func _on_wild_action_pressed() -> void:
	if world == null or _ring_selected == null:
		return
	var action: String = world.wild_field_action_at(_ring_selected.origin)
	if action == "":
		return
	wild_field_action_requested.emit(str(_ring_selected.kind), _ring_selected.origin, action)


func _on_transplant_resume_pressed(kind: String) -> void:
	transplant_resume_requested.emit(kind)


func _refresh_rotation_panel(w, sel) -> void:
	var unlocked: bool = w.rotation_unlocked()
	var enabled: bool = bool(sel.rotation_enabled)
	var chosen: int = int(sel.rotation_tier)
	var valid_target: bool = chosen == 0 or chosen == 1
	_rotation_targets.visible = unlocked
	_rotation_toggle.visible = unlocked
	_rotation_note.visible = unlocked
	_rotation_note.text = Loc.t("hud.rotation.note")
	if not unlocked:
		_rotation_info.text = Loc.t("hud.rotation.info_locked")
		_rotation_info.add_theme_color_override("font_color", Defs.COL_TEXT_DIM)
		return
	var target_text: String = Loc.t("hud.rotation.target.%d" % chosen) if valid_target else ""
	for tier in _rotation_target_buttons:
		var rt: Button = _rotation_target_buttons[tier]
		var active: bool = valid_target and int(tier) == chosen
		rt.disabled = false
		rt.text = Loc.t("hud.rotation.target.%d" % int(tier)) + (Loc.t("hud.rotation.chosen_mark") if active else "")
		rt.modulate = Color(1.0, 0.86, 0.55) if active else Color(1.0, 1.0, 1.0)
		rt.tooltip_text = Loc.t("hud.rotation.tip.target_current") if active and enabled else (Loc.t("hud.rotation.tip.target_paused") if active else Loc.t("hud.rotation.tip.target_pick"))
	if not valid_target:
		_rotation_info.text = Loc.t("hud.rotation.info_unselected")
		_rotation_info.add_theme_color_override("font_color", Defs.COL_GOLD)
	elif enabled:
		if int(sel.occupant) != -1:
			var d = w.disciples[int(sel.occupant)]
			_rotation_info.text = Loc.tf("hud.rotation.info_active", [w.disciple_name_at(d.index), Defs.realm_name(str(d.realm)), target_text])
			_rotation_info.add_theme_color_override("font_color", Defs.COL_OK)
		else:
			_rotation_info.text = Loc.tf("hud.rotation.info_waiting", [target_text])
			_rotation_info.add_theme_color_override("font_color", Defs.COL_GOLD)
	else:
		_rotation_info.text = Loc.tf("hud.rotation.info_paused", [target_text])
		_rotation_info.add_theme_color_override("font_color", Defs.COL_TEXT)
	_rotation_toggle.disabled = not enabled and not valid_target
	if enabled:
		_rotation_toggle.text = Loc.t("hud.rotation.pause")
		_rotation_toggle.tooltip_text = Loc.t("hud.rotation.tip.pause")
	else:
		_rotation_toggle.text = Loc.t("hud.rotation.start") if valid_target else Loc.t("hud.rotation.choose_first")
		_rotation_toggle.tooltip_text = Loc.tf("hud.rotation.tip.start", [target_text]) if valid_target else Loc.t("hud.rotation.tip.choose_first")
	_rotation_toggle.modulate = Color(1.0, 0.86, 0.55) if enabled else Color(1.0, 1.0, 1.0)


func _refresh_wendao_panel(w, _sel) -> void:
	if not w.wendao_candidate.is_empty():
		_wendao_candidate_label.text = Loc.tf("hud.wendao.candidate_name", [w.wendao_candidate_name()]) + "\n" + Loc.tf("hud.wendao.candidate_detail", [Defs.root_name(w.wendao_candidate_root()), int(w.wendao_candidate.get("cultivation", 0)), Defs.WENDAO_CULTIVATION_MAX])
	elif str(w.wendao_auto_status()) == "roster_exhausted":
		_wendao_candidate_label.text = Loc.t("hud.wendao.candidates_exhausted") + "\n" + Loc.t("hud.wendao.candidate_exhausted_detail")
	else:
		_wendao_candidate_label.text = Loc.t("hud.wendao.candidate_none") + "\n" + Loc.t("hud.wendao.candidate_none_detail")
	var stones: int = int(w.wendao_stones)
	_wendao_stones_label.text = Loc.tf("hud.wendao.stones", [stones, Defs.WENDAO_STONE_CAP])
	var supplied: bool = stones >= Defs.WENDAO_RECRUIT_COST
	_wendao_stones_label.add_theme_color_override("font_color", Defs.COL_OK if supplied else UITheme.COL_TEXT)
	_wendao_note.add_theme_color_override("font_color", Defs.COL_GOLD if str(w.wendao_auto_status()) == "quota_full" else Defs.COL_TEXT_DIM)


func _refresh_card(w) -> void:
	if w.pending_cards.is_empty():
		_card_id = ""
		_card_timer = 0.0
		_card_panel.visible = false
		return
	var card: Dictionary = w.pending_cards[0]
	var cid: String = str(card.get("id", ""))
	if cid != _card_id:
		_card_id = cid
		_card_timer = 3.0
	var kind: String = str(card.get("type", ""))
	if kind == "second_breakthrough":
		_card_title.text = Loc.t("card.second.title")
		_card_body.text = "\n".join([Loc.t("card.second.line.honor"), Loc.t("card.second.line.wendao"), Loc.t("card.second.line.guide"), Loc.t("card.second.lore")])
		_card_body.add_theme_color_override("font_color", Color(1.0, 0.9, 0.72))
	else:
		_card_title.text = Loc.tf("card.first.title", [w.disciple_name_at(int(card.get("disciple", 0)))])
		_card_body.text = "\n".join([Loc.t("card.first.line.recipe"), Loc.t("card.first.line.building"), Loc.t("card.first.line.landmark"), Loc.t("card.first.line.casket")])
		_card_body.add_theme_color_override("font_color", Defs.COL_TEXT)
	_card_button.text = Loc.t("card.dismiss")
	_card_hint.text = Loc.t("card.auto_hint")
	_card_panel.visible = not _overview_active
	_card_panel.reset_size()


func _honor_unlocked(w) -> bool:
	return int(w.stats.get("second_breakthroughs", 0)) >= 1


func _refresh_codex(w) -> void:
	_codex_title.text = Loc.t("hud.codex.title")
	_codex_seal.text = Loc.t("hud.codex.seal")
	_codex_seal.visible = _honor_unlocked(w)
	_codex_close.text = Loc.t("hud.codex.close")
	for tid in _codex_tabs:
		_codex_tabs[tid].modulate = Color(1.0, 0.86, 0.55) if str(tid) == _codex_tab else Color(1.0, 1.0, 1.0)
	var lines := PackedStringArray()
	if _codex_tab == "disciples":
		for d in w.disciples:
			lines.append(Loc.tf("hud.codex.disciple.head", [w.disciple_name_at(d.index), w.disciple_root_at(d.index), Defs.realm_name(d.realm)]))
			var rule: Dictionary = Defs.cultivation_rule(d.realm_tier)
			if d.phase == "breaking":
				lines.append("  " + Loc.t("hud.status.breaking"))
			elif d.phase == "stationed" and d.stationed_at != null:
				lines.append("  " + Loc.tf("hud.codex.disciple.stationed", [Defs.building_name(str(d.stationed_at.kind)), int(w.station_work_percent(d.index))]))
			elif rule.is_empty():
				lines.append("  " + Loc.tf("hud.codex.disciple.realm_done", [Defs.realm_name(d.realm)]))
			else:
				var buffer: int = int(d.buffer_level) if d.assigned_room != null else 0
				var special: String = str(rule["breakthrough_item"])
				var ready: int = int(d.assigned_room.input_buf.get(special, 0)) if d.assigned_room != null else 0
				lines.append("  " + Loc.tf("hud.codex.disciple.progress", [int(d.cultivation), int(rule["cap"]), Defs.item_name(str(rule["daily_item"])), buffer, Defs.PILL_BUFFER_CAP, Defs.item_name(special), ready, Defs.PILL_CAP]))
				if d.assigned_room != null:
					lines.append("  " + Loc.tf("hud.codex.disciple.room", [Defs.building_name("xiulian")]))
				else:
					lines.append("  " + Loc.t("hud.codex.disciple.idle"))
			lines.append("")
		if _honor_unlocked(w):
			lines.append(Loc.t("hud.codex.honor.title"))
			lines.append(Loc.t("hud.codex.honor.lore"))
		else:
			lines.append(Loc.t("hud.codex.honor.none"))
	elif _codex_tab == "items":
		var known: int = 0
		for item_id in Defs.ITEMS:
			if int(w.stats.get(str(item_id), 0)) > 0:
				known += 1
		lines.append(Loc.tf("hud.codex.items.head", [known, Defs.ITEMS.size()]))
		lines.append("")
		for item_id in Defs.ITEMS:
			var item_def: Dictionary = Defs.ITEMS[item_id]
			var count: int = int(w.stats.get(str(item_id), 0))
			if count <= 0:
				lines.append("· %s ── %s" % [Defs.item_name(str(item_id)), Loc.t("hud.codex.items.unknown")])
			else:
				lines.append("· " + Loc.tf("hud.codex.items.known", [Defs.item_name(str(item_id)), count]))
				lines.append("  " + Loc.tf("hud.codex.items.source", [Defs.building_name(str(item_def["source"]))]))
				var recipe_id: String = str(item_id)
				if Defs.RECIPES.has(recipe_id):
					lines.append("  " + Loc.tf("hud.codex.items.recipe", [Defs.recipe_name(recipe_id), _recipe_formula(recipe_id)]))
				else:
					lines.append("  " + Loc.t("hud.codex.items.raw"))
				lines.append("  " + Loc.tf("hud.codex.items.use", [Loc.t("hud.codex.items.use." + recipe_id)]))
	elif _codex_tab == "vein":
		lines.append(Loc.t("hud.codex.vein.head"))
		lines.append("")
		var state: String = Loc.t("hud.codex.vein.awake") if w.vein_awake else Loc.t("hud.codex.vein.sleeping")
		lines.append(Loc.tf("hud.codex.vein.well", [state, int(w.vein_progress), Defs.VEIN_GOAL]))
		lines.append("")
		lines.append(Loc.t("hud.codex.vein.bonus"))
		lines.append("")
		lines.append(Loc.t("hud.codex.vein.landmarks"))
		lines.append("")
		lines.append(Loc.t("hud.codex.vein.roots"))
	else:
		lines.append(Loc.t("hud.codex.wuxing.head"))
		lines.append("")
		for root_id in Defs.WENDAO_ROOTS:
			var provider: int = w.root_qi_provider_index(str(root_id))
			if provider >= 0:
				var pd = w.disciples[provider]
				lines.append(Loc.tf("hud.codex.wuxing.root", [Defs.root_name(str(root_id)), int(w.root_qi_percent(str(root_id))), w.disciple_name_at(provider), Defs.realm_name(str(pd.realm))]))
			else:
				lines.append(Loc.tf("hud.codex.wuxing.root_none", [Defs.root_name(str(root_id))]))
		lines.append("")
		lines.append(Loc.t("hud.codex.wuxing.influences"))
		lines.append(Loc.t("hud.codex.wuxing.qi_rule"))
		lines.append(Loc.t("hud.codex.wuxing.work_rule"))
		lines.append(Loc.t("hud.codex.wuxing.same_rule"))
		lines.append("")
		for b in w.buildings:
			if bool(Defs.BUILDING_KINDS[str(b.kind)].get("stationable", false)) and int(b.occupant) >= 0:
				var wd = w.disciples[int(b.occupant)]
				lines.append(Loc.tf("hud.codex.wuxing.stationed_line", [Defs.building_name(str(b.kind)), w.disciple_name_at(wd.index), int(w.station_work_percent(wd.index)), int(w.station_same_percent(wd.index, str(b.kind)))]))
		lines.append(Loc.t("hud.codex.wuxing.tiangong_note"))
		lines.append(Loc.t("hud.codex.wuxing.garden_note"))
	_codex_body.text = "\n".join(lines)


func _recipe_formula(recipe_id: String) -> String:
	var rec: Dictionary = Defs.RECIPES[recipe_id]
	var reactants: PackedStringArray = []
	for iid in rec["inputs"]:
		reactants.append("%s×%d" % [Defs.item_name(str(iid)), int(rec["inputs"][iid])])
	var products: PackedStringArray = []
	for oid in rec["outputs"]:
		products.append("%s×%d" % [Defs.item_name(str(oid)), int(rec["outputs"][oid])])
	var days: int = int(round(float(rec["period_days"])))
	return "%s → %s（%d 天）" % [" + ".join(reactants), " + ".join(products), days]


func is_codex_open() -> bool:
	return _codex_panel != null and _codex_panel.visible


func close_codex() -> void:
	if _codex_panel != null:
		_codex_panel.visible = false
	_sync_book_controls()


## 打开宗门志会收起手札正文，避免两册叠在同一块地图上；资源位始终独立留在入口栏。
func is_ring_panel_open() -> bool:
	return _ring_panel != null and _ring_panel.visible


func close_ring_panel() -> void:
	if _ring_panel != null:
		_ring_panel.visible = false
	_sync_book_controls()


func _on_ring_pressed() -> void:
	if _ring_panel == null or world == null:
		return
	if _overview_active:
		overview_exit_requested.emit()
	var opening: bool = not _ring_panel.visible
	if opening:
		_codex_panel.visible = false
		_guide_expanded = false
		_ring_panel.refresh(world, _ring_selected)
		_ring_panel.visible = true
		_ring_panel.reset_size()
		_layout_ring_panel()
	else:
		_ring_panel.visible = false
	_sync_book_controls()


func _on_ring_panel_closed() -> void:
	_sync_book_controls()


func _on_ring_panel_return_requested(item_id: String) -> void:
	ring_return_requested.emit(item_id)


func _on_codex_pressed() -> void:
	if _codex_panel == null:
		return
	close_ring_panel()
	var was_overview: bool = _overview_active
	if was_overview:
		overview_exit_requested.emit()
	var opening: bool = was_overview or not _codex_panel.visible
	_codex_panel.visible = opening
	if opening:
		_guide_expanded = false
		if _codex_scroll != null:
			_codex_scroll.scroll_vertical = 0
		if world != null:
			_refresh_codex(world)
	_sync_book_controls()


func _on_codex_close_pressed() -> void:
	close_codex()


## 再点当前册或按 Esc：两册都不保留展开正文，回到只有入口栏与资源位的状态。
func close_active_book() -> bool:
	if is_ring_panel_open():
		close_ring_panel()
		return true
	if is_codex_open():
		close_codex()
		return true
	if _guide_expanded:
		_guide_expanded = false
		_sync_book_controls()
		return true
	return false


## 展开任一册时整个游戏区都不响应地图滚轮；录内由 ScrollContainer 消费，到边界也不冒泡。
## 折叠后，悬停在可滚动的选中面板或奖励卡上同样不穿透到地图。
func is_map_wheel_blocked(viewport_pointer: Vector2 = Vector2(-1.0, -1.0)) -> bool:
	if is_codex_open() or is_ring_panel_open():
		return true
	var pointer: Vector2 = viewport_pointer
	if pointer.x < 0.0 or pointer.y < 0.0:
		pointer = get_viewport().get_mouse_position()
	if not _overview_active and _guide_expanded:
		return true
	if _sel_panel != null and _sel_panel.visible and _sel_panel.get_global_rect().has_point(pointer):
		return true
	if _belt_guide_panel != null and _belt_guide_panel.visible and _belt_guide_panel.get_global_rect().has_point(pointer):
		return true
	if _card_panel != null and _card_panel.visible and _card_panel.get_global_rect().has_point(pointer):
		return true
	return false


func is_scrollable_codex() -> bool:
	return is_codex_open() and _codex_scroll != null and _codex_body.get_combined_minimum_size().y > _codex_scroll.size.y


func _on_codex_tab_pressed(tid: String) -> void:
	_codex_tab = tid
	if world != null:
		_refresh_codex(world)


func _on_card_mouse_entered() -> void:
	_card_hovered = true


func _on_card_mouse_exited() -> void:
	_card_hovered = false


func _on_card_confirm_pressed() -> void:
	_ack_current_card()


func _ack_current_card() -> void:
	if _card_id == "":
		return
	var cid: String = _card_id
	_card_id = ""
	_card_timer = 0.0
	_card_panel.visible = false
	card_acknowledged.emit(cid)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.5:
			_toast.modulate = Color(1.0, 1.0, 1.0, clampf(_toast_timer / 0.5, 0.0, 1.0))
		if _toast_timer <= 0.0:
			_toast.visible = false
			_toast_timer = 0.0
	if _card_panel != null and _card_panel.visible and visible and not _card_hovered and not _overview_active:
		_card_timer -= delta
		if _card_timer <= 0.0:
			_ack_current_card()


# ---------------------------------------------------------------------
# 描述文字
# ---------------------------------------------------------------------
func _format_advice(w, b) -> String:
	if str(b.kind) == Defs.WENDAO_KIND:
		var count: int = w.disciple_count_at_tier(0)
		var cap: int = w.disciple_capacity_for_tier(0)
		var auto_status: String = str(w.wendao_auto_status())
		match auto_status:
			"roster_exhausted":
				return Loc.t("hud.advice.wendao_exhausted")
			"needs_stones":
				if count >= cap:
					return Loc.tf("hud.advice.wendao_full_unpaid", [count, cap, int(w.wendao_stones), Defs.WENDAO_RECRUIT_COST])
				return Loc.tf("hud.advice.wendao_needs_stones", [int(w.wendao_stones), Defs.WENDAO_RECRUIT_COST])
			"quota_full":
				if w.wendao_candidate.is_empty():
					return Loc.tf("hud.advice.wendao_full_waiting", [count, cap, int(ceil(w.wendao_days_left()))])
				return Loc.tf("hud.advice.wendao_full", [w.wendao_candidate_name(), Defs.root_name(w.wendao_candidate_root()), count, cap])
			"ready":
				return Loc.tf("hud.advice.wendao_ready", [w.wendao_candidate_name(), Defs.root_name(w.wendao_candidate_root()), Defs.WENDAO_RECRUIT_COST])
			"awaiting_candidate":
				return Loc.t("hud.advice.wendao_awaiting_candidate")
		return Loc.t("hud.advice.wendao_awaiting")
	var advice: Dictionary = ProductionAdvisor.diagnose(w, b)
	match str(advice.get("code", "")):
		"recipe_unselected":
			return Loc.t("hud.advice.recipe_unselected")
		"cultivation_quota_full":
			return Loc.tf("hud.advice.cultivation_quota_full", [Defs.realm_name(str(advice["next_realm"]))])
		"source_dormant":
			return Loc.t("hud.advice.source_dormant")
		"output_full":
			return Loc.tf("hud.advice.output_full", [Defs.item_name(str(advice["item"])), int(advice["have"]), int(advice["cap"])])
		"vein_needs_lingshi":
			return Loc.tf("hud.advice.vein_needs_lingshi", [int(advice["remaining"])])
		"vein_no_outflow":
			var no_out_key: String = "hud.advice.vein_no_outflow_full" if bool(advice.get("full", false)) else "hud.advice.vein_no_outflow"
			return Loc.tf(no_out_key, [Defs.item_name(str(advice["item"])), int(advice["have"]), int(advice["cap"])])
		"vein_output_full":
			return Loc.tf("hud.advice.vein_output_full", [Defs.item_name(str(advice["item"])), int(advice["have"]), int(advice["cap"])])
		"machine_ready":
			return Loc.t("hud.advice.machine_ready")
		"machine_ring_full":
			return Loc.t("hud.advice.machine_ring_full")
		"machine_idle":
			var parts := PackedStringArray()
			var missing: Array = advice.get("missing", [])
			if not missing.is_empty():
				var lack := PackedStringArray()
				for entry in missing:
					lack.append(Loc.tf("hud.advice.missing_item", [Defs.item_name(str(entry["item"])), int(entry["shortfall"])]))
				parts.append(Loc.tf("hud.advice.machine_missing", ["、".join(lack)]))
			for entry in advice.get("blocked", []):
				parts.append(Loc.tf("hud.advice.machine_output_full", [Defs.item_name(str(entry["item"])), int(entry["have"]), int(entry["cap"])]))
			return "\n".join(parts)
		"cultivation_vacant":
			return Loc.t("hud.advice.cultivation_vacant")
		"cultivation_needs_juqi":
			return Loc.t("hud.advice.cultivation_needs_juqi")
		"cultivation_pills_waiting":
			return Loc.tf("hud.advice.cultivation_pills_waiting", [int(advice["have"])])
		"cultivation_needs_zhuji":
			return Loc.t("hud.advice.cultivation_needs_zhuji")
		"cultivation_zhuji_ready":
			return Loc.t("hud.advice.cultivation_zhuji_ready")
		"cultivation_needs_daily":
			var daily_name: String = Defs.item_name(str(advice["item"]))
			return Loc.tf("hud.advice.cultivation_needs_daily", [daily_name, daily_name])
		"cultivation_daily_waiting":
			var daily_wait: String = Defs.item_name(str(advice["item"]))
			return Loc.tf("hud.advice.cultivation_daily_waiting", [int(advice["have"]), daily_wait])
		"cultivation_needs_breakthrough":
			var pill_name: String = Defs.item_name(str(advice["item"]))
			return Loc.tf("hud.advice.cultivation_needs_breakthrough", [pill_name, pill_name])
		"cultivation_breakthrough_ready":
			var ready_name: String = Defs.item_name(str(advice["item"]))
			return Loc.tf("hud.advice.cultivation_breakthrough_ready", [ready_name])
	return ""


func _describe(b, w) -> Dictionary:
	var def = Defs.BUILDING_KINDS[b.kind]
	var cat: String = str(def["category"])
	var lines := PackedStringArray()
	var status: String = Loc.t("hud.desc.state_idle")
	var color: Color = Defs.COL_TEXT_DIM
	if cat == "wendao":
		var lianqi_count: int = w.disciple_count_at_tier(0)
		var lianqi_cap: int = w.disciple_capacity_for_tier(0)
		var auto_status: String = str(w.wendao_auto_status())
		if auto_status != "roster_exhausted":
			lines.append(Loc.tf("hud.desc.wendao_next", [int(ceil(w.wendao_days_left()))]))
		lines.append(Loc.tf("hud.desc.wendao_capacity", [lianqi_count, lianqi_cap]))
		lines.append(Loc.tf("hud.desc.wendao_rule", [int(round(float(Defs.WENDAO_PERIOD_DAYS))), Defs.WENDAO_RECRUIT_COST]))
		match auto_status:
			"roster_exhausted":
				status = Loc.t("hud.desc.wendao_exhausted")
				color = Defs.COL_GOLD
			"needs_stones":
				status = Loc.t("hud.desc.wendao_needs_stones")
				color = Defs.COL_GOLD
			"quota_full":
				status = Loc.t("hud.desc.wendao_full")
				color = Defs.COL_GOLD
			"ready":
				status = Loc.t("hud.desc.wendao_ready")
				color = Defs.COL_OK
			"awaiting_candidate":
				status = Loc.t("hud.desc.wendao_awaiting_candidate")
				color = Defs.COL_OK
			_:
				status = Loc.t("hud.desc.wendao_waiting")
				color = Defs.COL_GOLD
	elif cat == "source":
		if b.kind == "lingyan_b" and not w.sect_first_breakthrough_done:
			status = Loc.t("hud.desc.lingyan_b_sleeping")
			color = Defs.COL_TEXT_DIM
		else:
			var period: int = Defs.source_ticks(float(def["period_days"]), w.vein_awake)
			var pct: int = int(100.0 * float(b.progress_ticks) / float(maxi(1, period)))
			status = Loc.tf("hud.desc.source_progress", [mini(pct, 100), Defs.item_name("qi"), int(b.output_buf.get("qi", 0))])
			color = Defs.COL_OK
	elif cat == "garden":
		var out_id: String = str(def["output"])
		var grow_period: int = Defs.days_to_ticks(float(def["period_days"]))
		var grow_pct: int = int(100.0 * float(b.progress_ticks) / float(maxi(1, grow_period)))
		status = Loc.tf("hud.desc.wild_progress", [mini(grow_pct, 100), Defs.item_name(out_id), int(b.output_buf.get(out_id, 0))])
		lines.append(Loc.tf("hud.desc.wild_buffer", [Defs.item_name(out_id), int(b.output_buf.get(out_id, 0)), Defs.OUTPUT_BUFFER_CAP]))
		lines.append(Loc.tf("hud.desc.wild_total", [Defs.item_name(out_id), int(b.total_produced.get(out_id, 0))]))
		lines.append(Loc.tf("hud.desc.garden_base", [int(round(float(def["period_days"])))]))
		color = Defs.COL_OK
	elif cat == "wild":
		var out_id: String = str(def["output"])
		var grow_period: int = Defs.days_to_ticks(float(def["period_days"]))
		var grow_pct: int = int(100.0 * float(b.progress_ticks) / float(maxi(1, grow_period)))
		status = Loc.tf("hud.desc.wild_progress", [mini(grow_pct, 100), Defs.item_name(out_id), int(b.output_buf.get(out_id, 0))])
		lines.append(Loc.tf("hud.desc.wild_buffer", [Defs.item_name(out_id), int(b.output_buf.get(out_id, 0)), Defs.OUTPUT_BUFFER_CAP]))
		lines.append(Loc.tf("hud.desc.wild_total", [Defs.item_name(out_id), int(b.total_produced.get(out_id, 0))]))
		lines.append(Loc.t("hud.desc.wild_rule"))
		color = Defs.COL_OK
	elif cat == "machine":
		var rid: String = str(b.active_recipe_id) if b.crafting and str(b.active_recipe_id) != "" else str(b.recipe_id)
		if not Defs.RECIPES.has(rid):
			rid = ""
		if rid == "":
			status = Loc.t("hud.desc.recipe_unselected")
			color = Defs.COL_GOLD
			lines.append(Loc.t(str(def.get("desc_key", ""))))
			lines.append(Loc.t("hud.desc.recipe_unselected_hint"))
		else:
			var recipe: Dictionary = Defs.RECIPES[rid]
			lines.append(Loc.tf("hud.desc.product", [Defs.recipe_name(rid)]))
			for item_id in recipe["inputs"]:
				lines.append(Loc.tf("hud.desc.input_part", [Defs.item_name(item_id), int(b.input_buf.get(item_id, 0)), int(recipe["inputs"][item_id])]))
			for out_id in recipe["outputs"]:
				lines.append(Loc.tf("hud.desc.output_part", [Defs.item_name(out_id), int(b.output_buf.get(out_id, 0)), int(recipe["outputs"][out_id]), int(b.total_produced.get(out_id, 0))]))
			var running: Dictionary = ProductionAdvisor.diagnose(w, b)
			var running_code: String = str(running.get("code", ""))
			if b.crafting:
				if running_code == "machine_ring_full":
					status = Loc.t("hud.desc.state_machine_ring_full")
					color = Defs.COL_GOLD
				else:
					var pct2: int = int(100.0 * float(b.progress_ticks) / float(maxi(1, Defs.recipe_period_ticks(recipe))))
					status = Loc.tf("hud.desc.state_crafting", [mini(pct2, 100)])
					color = Defs.COL_OK
			else:
				if running_code == "machine_ready":
					status = Loc.t("hud.desc.state_machine_ready")
					color = Defs.COL_OK
				elif running_code == "machine_idle":
					var lacks: bool = not (running.get("missing", []) as Array).is_empty()
					var blocked_out: bool = not (running.get("blocked", []) as Array).is_empty()
					if lacks and blocked_out:
						status = Loc.t("hud.desc.state_waiting_both")
						color = Defs.COL_GOLD
					elif lacks:
						status = Loc.t("hud.desc.state_waiting_materials")
						color = Defs.COL_GOLD
					else:
						status = Loc.t("hud.desc.state_waiting_output")
						color = Defs.COL_GOLD
				else:
					status = Loc.t("hud.desc.state_machine_idle")
					color = Defs.COL_TEXT_DIM
		if w.storage_ring.used_slots() == 0:
			lines.append(Loc.tf("hud.desc.storage_ring_empty", [w.storage_ring.used_slots(), w.storage_ring.capacity_slots()]))
		else:
			lines.append(Loc.tf("hud.desc.storage_ring_items", [w.storage_ring.used_slots(), w.storage_ring.capacity_slots()]))
	elif cat == "vein":
		var spring_item: String = str(def["output"])
		var spring_name: String = Defs.item_name(spring_item)
		var spring_period: int = Defs.days_to_ticks(float(def["period_days"]))
		var spring_days: int = int(round(float(def["period_days"])))
		var spring_cap: int = Defs.OUTPUT_BUFFER_CAP
		if not w.vein_awake:
			lines.append(Loc.tf("hud.desc.vein", [int(w.vein_progress), Defs.VEIN_GOAL]))
			lines.append(Loc.tf("hud.desc.vein_remaining", [maxi(0, Defs.VEIN_GOAL - int(w.vein_progress)), Defs.VEIN_GOAL]))
			lines.append(Loc.tf("hud.desc.vein_wake_rule", [spring_days]))
			status = Loc.t("hud.desc.vein_sleeping")
			color = Defs.COL_GOLD
		else:
			var spring_advice: Dictionary = ProductionAdvisor.diagnose(w, b)
			var spring_ticks: int = clampi(int(b.progress_ticks), 0, spring_period)
			var spring_pct: int = mini(100, int(100.0 * float(spring_ticks) / float(maxi(1, spring_period))))
			var spring_have: int = int(b.output_buf.get(spring_item, 0))
			var spring_full: bool = spring_have >= spring_cap
			lines.append(Loc.tf("hud.desc.vein_awake_rate", [spring_days, spring_name]))
			lines.append(Loc.tf("hud.desc.vein_rule", [spring_name]))
			if spring_full:
				lines.append(Loc.tf("hud.desc.vein_progress_full", [spring_pct]))
			else:
				lines.append(Loc.tf("hud.desc.vein_progress", [spring_pct]))
			lines.append(Loc.tf("hud.desc.vein_buffer", [spring_name, spring_have, spring_cap]))
			lines.append(Loc.tf("hud.desc.wild_total", [spring_name, int(b.total_produced.get(spring_item, 0))]))
			match str(spring_advice.get("code", "")):
				"vein_no_outflow":
					lines.append(Loc.t("hud.desc.vein_warn_no_outflow_full" if spring_full else "hud.desc.vein_warn_no_outflow"))
					status = Loc.t("hud.desc.vein_state_full" if spring_full else "hud.desc.vein_state_no_outflow")
					color = Defs.COL_GOLD
				"vein_output_full":
					lines.append(Loc.t("hud.desc.vein_warn_full"))
					status = Loc.t("hud.desc.vein_state_full")
					color = Defs.COL_GOLD
				_:
					status = Loc.tf("hud.desc.vein_state_producing", [spring_pct])
					color = Defs.COL_OK
	elif cat == "cultivation":
		lines.append(Loc.tf("hud.desc.daily_buffer", [Defs.item_name(Defs.PILL_ITEM), int(b.input_buf.get(Defs.PILL_ITEM, 0)), Defs.PILL_BUFFER_CAP]))
		if w.sect_first_breakthrough_done:
			lines.append(Loc.tf("hud.desc.peiyuan_buffer", [Defs.item_name(Defs.PEIYUAN_DAN), int(b.input_buf.get(Defs.PEIYUAN_DAN, 0)), Defs.PILL_BUFFER_CAP]))
			lines.append(Loc.tf("hud.desc.ningjin_buffer", [Defs.item_name(Defs.NINGJIN_DAN), int(b.input_buf.get(Defs.NINGJIN_DAN, 0)), Defs.PILL_CAP]))
		if b.occupant == -1:
			status = Loc.t("hud.desc.state_vacant")
			lines.append(Loc.t("hud.desc.occupant_empty"))
		else:
			var d = w.disciples[b.occupant]
			var rule: Dictionary = Defs.cultivation_rule(d.realm_tier)
			var dcap: int = int(rule.get("cap", 0))
			if d.phase == "breaking":
				status = Loc.t("hud.status.breaking")
				color = Defs.COL_GOLD
			elif rule.is_empty():
				status = Loc.tf("hud.status.realm_done", [Defs.realm_name(d.realm)])
				color = Defs.COL_GOLD
			elif d.cultivation >= int(rule["cap"]) and not w.has_breakthrough_slot(d.index):
				status = Loc.tf("hud.desc.cultivation_quota_full", [Defs.realm_name(str(rule["next_realm"]))])
				color = Defs.COL_GOLD
			elif d.waiting_for_pill:
				status = Loc.tf("hud.desc.cultivation_full_pill", [Defs.item_name(str(rule["breakthrough_item"]))])
				color = Defs.COL_GOLD
			else:
				status = Loc.tf("hud.desc.cultivation_value", [Defs.realm_name(d.realm), int(d.cultivation), dcap])
				color = Defs.COL_OK
			var realm_text: String = Defs.realm_name(str(d.realm))
			lines.append(Loc.tf("hud.desc.occupant_line", [w.disciple_name_at(d.index), w.disciple_root_at(d.index), realm_text]))
			if not rule.is_empty() and d.phase != "breaking":
				var daily: String = str(rule["daily_item"])
				var special: String = str(rule["breakthrough_item"])
				lines.append(Loc.tf("hud.desc.realm_rule", [int(round(float(rule["serve_period_days"]))), Defs.item_name(daily), int(rule["daily_gain"]), int(rule["cap"]), Defs.item_name(special)]))
				if int(d.buffer_level) > 0 or int(b.input_buf.get(daily, 0)) > 0:
					lines.append(Loc.tf("hud.desc.daily_intake", [int(d.buffer_level), Defs.PILL_BUFFER_CAP, int(b.input_buf.get(daily, 0))]))
				if d.cultivation >= int(rule["cap"]):
					lines.append(Loc.tf("hud.desc.breakthrough_buffer", [Defs.item_name(special), int(b.input_buf.get(special, 0)), Defs.PILL_CAP]))
	return {"state": status, "detail": lines, "color": color}


func _refresh_belt_controls() -> void:
	for shape in _belt_shape_buttons:
		var btn: Button = _belt_shape_buttons[shape]
		btn.set_pressed_no_signal(str(shape) == _belt_shape)
		btn.modulate = Color(1.0, 0.86, 0.55) if str(shape) == _belt_shape else Color(1.0, 1.0, 1.0)
	if _belt_state_label != null:
		var dir_name: String = "right"
		if _belt_dir == Vector2i.DOWN:
			dir_name = "down"
		elif _belt_dir == Vector2i.LEFT:
			dir_name = "left"
		elif _belt_dir == Vector2i.UP:
			dir_name = "up"
		_belt_state_label.text = Loc.tf("hud.belt_guide.state", [Loc.t("hud.belt_guide.shape." + _belt_shape), Loc.t("hud.belt_guide.dir." + dir_name)])


func _on_belt_shape_pressed(shape: String) -> void:
	belt_shape_selected.emit(shape)


func _on_tool_pressed(tid: String) -> void:
	tool_selected.emit(tid)


func _on_speed_pressed(s: int) -> void:
	speed_selected.emit(s)


func _on_banner_pressed() -> void:
	skip_requested.emit()


func _on_rotation_target_pressed(tier: int) -> void:
	if world == null or _rotation_selected_room() == null:
		return
	var room = _rotation_selected_room()
	rotation_requested.emit(bool(room.rotation_enabled), tier)


func _on_rotation_toggle_pressed() -> void:
	var room = _rotation_selected_room()
	if world == null or room == null or not world.rotation_unlocked():
		return
	if room.rotation_enabled:
		rotation_requested.emit(false, int(room.rotation_tier))
	elif int(room.rotation_tier) == 0 or int(room.rotation_tier) == 1:
		rotation_requested.emit(true, int(room.rotation_tier))


func _rotation_selected_room():
	if world == null or not world.buildings.has(_ring_selected):
		return null
	if str(_ring_selected.kind) != "xiulian":
		return null
	return _ring_selected


func _on_assign_pressed(i: int) -> void:
	assign_requested.emit(i)


func _on_leave_pressed() -> void:
	unassign_requested.emit()


func _on_recipe_pressed(recipe_id: String) -> void:
	recipe_requested.emit(recipe_id)


func _on_station_pressed(i: int) -> void:
	station_requested.emit(i)
