extends Control
## 主菜单：继续游戏（仅自动档有效时显示）/ 开始新局 / 读取存档 / 设置 / 退出。
## 不显示“看起来能点却不可用”的按钮：无有效自动档时隐藏继续按钮，存档状态由 main 注入。
## 纯信号出口，流程切换由 main.gd 负责；本节点不持有世界状态。

signal start_requested()
signal continue_requested()
signal load_requested()
signal settings_requested()
signal quit_requested()

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Loc := preload("res://scripts/i18n.gd")

var _title_label: Label
var _tagline_label: Label
var _note_label: Label
var _btn_start: Button
var _btn_continue: Button
var _btn_load: Button
var _btn_settings: Button
var _btn_quit: Button
var _built: bool = false
var _has_auto: bool = false
var _has_any_slot: bool = false


func _ready() -> void:
	theme = UITheme.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	refresh_texts()


func _build() -> void:
	if _built:
		return
	_built = true
	var bg := ColorRect.new()
	bg.color = UITheme.COL_BG
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# 两道不经意的青铜色横纹，给纯色底一点卷册封面的层次。
	for y in [24.0, 36.0]:
		var stripe := ColorRect.new()
		stripe.color = Color(0.56, 0.47, 0.30, 0.35)
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe.set_anchors_preset(Control.PRESET_TOP_WIDE)
		stripe.offset_left = 40
		stripe.offset_right = -40
		stripe.offset_top = y
		stripe.offset_bottom = y + 1
		add_child(stripe)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	# 125% 界面缩放时逻辑高度 288，菜单面板需完整容纳所有按钮不裁切。
	panel.custom_minimum_size = Vector2(430, 282)
	panel.add_theme_stylebox_override("panel", UITheme.make_backdrop_style())
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)

	_title_label = UITheme.make_title_label("", 24)
	box.add_child(_title_label)
	_tagline_label = UITheme.make_hint_label("")
	_tagline_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tagline_label.add_theme_font_size_override("font_size", 11)
	box.add_child(_tagline_label)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	box.add_child(gap)

	var buttons := VBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 4)
	box.add_child(buttons)

	_btn_continue = UITheme.make_menu_button("", 236.0, 28.0)
	_btn_continue.name = "BtnContinue"
	_btn_continue.pressed.connect(func() -> void: continue_requested.emit())
	buttons.add_child(_btn_continue)
	_btn_start = UITheme.make_menu_button("", 236.0, 28.0)
	_btn_start.name = "BtnStart"
	_btn_start.pressed.connect(func() -> void: start_requested.emit())
	buttons.add_child(_btn_start)
	_btn_load = UITheme.make_menu_button("", 236.0, 28.0)
	_btn_load.name = "BtnLoad"
	_btn_load.pressed.connect(func() -> void: load_requested.emit())
	buttons.add_child(_btn_load)
	_btn_settings = UITheme.make_menu_button("", 236.0, 28.0)
	_btn_settings.name = "BtnSettings"
	_btn_settings.pressed.connect(func() -> void: settings_requested.emit())
	buttons.add_child(_btn_settings)
	_btn_quit = UITheme.make_menu_button("", 236.0, 28.0)
	_btn_quit.name = "BtnQuit"
	_btn_quit.pressed.connect(func() -> void: quit_requested.emit())
	buttons.add_child(_btn_quit)

	_note_label = UITheme.make_hint_label("")
	_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_note_label)


func refresh_texts() -> void:
	if not _built:
		return
	_title_label.text = Loc.t("game.title")
	_tagline_label.text = Loc.t("menu.tagline")
	_note_label.text = Loc.t("menu.note")
	_btn_start.text = Loc.t("menu.start")
	_btn_continue.text = Loc.t("menu.continue")
	_btn_load.text = Loc.t("menu.load")
	_btn_settings.text = Loc.t("menu.settings")
	_btn_quit.text = Loc.t("menu.quit")
	_btn_continue.visible = _has_auto
	# 读取存档始终位于“开始新游戏”下方；没有存档时打开空槽位列表并明确标注，不隐藏入口。
	_btn_load.visible = true


## 由 main 在进入/刷新主菜单时注入存档状态；未显示的动作直接隐藏，不留灰色假按钮。
func set_slots_available(has_auto: bool, has_any_slot: bool) -> void:
	_has_auto = has_auto
	_has_any_slot = has_any_slot
	refresh_texts()


func focus_default() -> void:
	if _built:
		if _has_auto:
			_btn_continue.grab_focus()
		else:
			_btn_start.grab_focus()
