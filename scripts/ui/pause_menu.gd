extends Control
## 暂停菜单：继续 / 手动存档 / 读取存档 / 设置 / 返回主菜单 / 退出游戏。
## 返回主菜单或退出前自动保存自动档，并保留二次确认；手动档需要玩家明确选择槽位。
## 完整不透明背景 + STOP 输入，暂停时绝不会隔层操作地图。流程由 main.gd 接管。

signal resume_requested()
signal save_requested()
signal load_requested()
signal settings_requested()
signal main_menu_requested()
signal quit_requested()
signal force_exit_confirmed(kind: String)
signal confirm_cancelled()

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Loc := preload("res://scripts/i18n.gd")

var _title_label: Label
var _note_label: Label
var _btn_resume: Button
var _btn_save: Button
var _btn_load: Button
var _btn_settings: Button
var _btn_return: Button
var _btn_quit: Button
var _confirm_box: PanelContainer
var _confirm_label: Label
var _btn_confirm_yes: Button
var _btn_confirm_cancel: Button
var _pending_confirm: String = ""
var _force_err_code: int = 0
var _built: bool = false
var _notice_text: String = ""
var _main_buttons: Array = []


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
	bg.color = Color(0.035, 0.066, 0.075, 0.94)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	# 125% 界面缩放下逻辑可用高度 288：按钮 + 提示全部收进 272 高的面板，确认态隐藏主按钮防溢出。
	panel.custom_minimum_size = Vector2(372, 272)
	panel.add_theme_stylebox_override("panel", UITheme.make_backdrop_style())
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)

	_title_label = UITheme.make_title_label("", 22)
	box.add_child(_title_label)
	_note_label = UITheme.make_hint_label("")
	_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_note_label)

	_btn_resume = UITheme.make_menu_button("", 236.0, 26.0)
	_btn_resume.name = "BtnResume"
	_btn_resume.pressed.connect(func() -> void: resume_requested.emit())
	box.add_child(_btn_resume)
	_btn_save = UITheme.make_menu_button("", 236.0, 26.0)
	_btn_save.name = "BtnSave"
	_btn_save.pressed.connect(func() -> void: save_requested.emit())
	box.add_child(_btn_save)
	_btn_load = UITheme.make_menu_button("", 236.0, 26.0)
	_btn_load.name = "BtnLoad"
	_btn_load.pressed.connect(func() -> void: load_requested.emit())
	box.add_child(_btn_load)
	_btn_settings = UITheme.make_menu_button("", 236.0, 26.0)
	_btn_settings.name = "BtnSettings"
	_btn_settings.pressed.connect(func() -> void: settings_requested.emit())
	box.add_child(_btn_settings)
	_btn_return = UITheme.make_menu_button("", 236.0, 26.0)
	_btn_return.name = "BtnReturnToMenu"
	_btn_return.pressed.connect(_on_return_pressed)
	box.add_child(_btn_return)
	_btn_quit = UITheme.make_menu_button("", 236.0, 26.0)
	_btn_quit.name = "BtnQuit"
	_btn_quit.pressed.connect(_on_quit_pressed)
	box.add_child(_btn_quit)
	_main_buttons = [_btn_resume, _btn_save, _btn_load, _btn_settings, _btn_return, _btn_quit]

	_confirm_box = PanelContainer.new()
	_confirm_box.name = "ConfirmBox"
	_confirm_box.visible = false
	_confirm_box.add_theme_stylebox_override("panel", UITheme.make_panel_style(1.0, UITheme.COL_GOLD, 8.0, 7.0))
	box.add_child(_confirm_box)
	var confirm_v := VBoxContainer.new()
	confirm_v.add_theme_constant_override("separation", 5)
	_confirm_box.add_child(confirm_v)
	_confirm_label = UITheme.make_hint_label("")
	_confirm_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_label.custom_minimum_size = Vector2(300, 0)
	confirm_v.add_child(_confirm_label)
	var confirm_row := HBoxContainer.new()
	confirm_row.alignment = BoxContainer.ALIGNMENT_CENTER
	confirm_row.add_theme_constant_override("separation", 8)
	confirm_v.add_child(confirm_row)
	_btn_confirm_yes = UITheme.make_menu_button("", 130.0, 28.0)
	_btn_confirm_yes.name = "BtnConfirmYes"
	_btn_confirm_yes.pressed.connect(_on_confirm_yes)
	confirm_row.add_child(_btn_confirm_yes)
	_btn_confirm_cancel = UITheme.make_menu_button("", 110.0, 28.0)
	_btn_confirm_cancel.name = "BtnConfirmCancel"
	_btn_confirm_cancel.pressed.connect(_on_confirm_cancel)
	confirm_row.add_child(_btn_confirm_cancel)


func _set_main_buttons_disabled(disabled: bool) -> void:
	for btn in _main_buttons:
		btn.disabled = disabled
		btn.visible = not disabled


## 存档失败等必须让玩家看见的提示；显示在标题下方，文字过长时自动换行。
func set_notice(text: String) -> void:
	_notice_text = text
	if _built:
		_apply_note_text()


func _apply_note_text() -> void:
	_note_label.text = _notice_text if _notice_text != "" else Loc.t("pause.note")
	_note_label.add_theme_color_override("font_color", UITheme.COL_GOLD if _notice_text != "" else UITheme.COL_TEXT_DIM)


func _on_return_pressed() -> void:
	_ask_confirm("menu")


func _on_quit_pressed() -> void:
	_ask_confirm("quit")


func _ask_confirm(kind: String) -> void:
	_pending_confirm = kind
	_force_err_code = 0
	_confirm_box.visible = true
	_set_main_buttons_disabled(true)
	_apply_confirm_texts()
	_btn_confirm_cancel.grab_focus()


## 自动存档失败后的第二重确认：明确告知错误码，允许玩家选择“不保存退出/返回”或取消重试。
## kind 为 "menu" 或 "quit"；不会直接执行退出，最终动作仍由 main 的 force_exit_confirmed 接管。
func ask_force_confirm(kind: String, err_code: int) -> void:
	if kind != "menu" and kind != "quit":
		return
	_pending_confirm = "force_" + kind
	_force_err_code = err_code
	_confirm_box.visible = true
	_set_main_buttons_disabled(true)
	_apply_confirm_texts()
	# 默认焦点落在“取消”，避免误触丢失尚未保存的进度。
	_btn_confirm_cancel.grab_focus()


func _apply_confirm_texts() -> void:
	match _pending_confirm:
		"menu":
			_confirm_label.text = Loc.t("pause.confirm.return")
			_btn_confirm_yes.text = Loc.t("pause.confirm.yes")
		"quit":
			_confirm_label.text = Loc.t("pause.confirm.quit")
			_btn_confirm_yes.text = Loc.t("pause.confirm.yes")
		"force_menu":
			_confirm_label.text = Loc.tf("pause.confirm.force_return", [_force_err_code])
			_btn_confirm_yes.text = Loc.t("pause.confirm.force_return_yes")
		"force_quit":
			_confirm_label.text = Loc.tf("pause.confirm.force_quit", [_force_err_code])
			_btn_confirm_yes.text = Loc.t("pause.confirm.force_quit_yes")
		_:
			return
	_btn_confirm_cancel.text = Loc.t("pause.confirm.cancel")


func _on_confirm_yes() -> void:
	var kind := _pending_confirm
	reset_confirm()
	if kind == "menu":
		main_menu_requested.emit()
	elif kind == "quit":
		quit_requested.emit()
	elif kind == "force_menu":
		force_exit_confirmed.emit("menu")
	elif kind == "force_quit":
		force_exit_confirmed.emit("quit")


func _on_confirm_cancel() -> void:
	reset_confirm()
	confirm_cancelled.emit()


func reset_confirm() -> void:
	_pending_confirm = ""
	_force_err_code = 0
	if _built and is_instance_valid(_confirm_box):
		_confirm_box.visible = false
		_set_main_buttons_disabled(false)


func has_pending_confirm() -> bool:
	return _pending_confirm != ""


func refresh_texts() -> void:
	if not _built:
		return
	_title_label.text = Loc.t("pause.title")
	_apply_note_text()
	_btn_resume.text = Loc.t("pause.resume")
	_btn_save.text = Loc.t("pause.save")
	_btn_load.text = Loc.t("pause.load")
	_btn_settings.text = Loc.t("pause.settings")
	_btn_return.text = Loc.t("pause.return_menu")
	_btn_quit.text = Loc.t("pause.quit")
	if _pending_confirm != "":
		_apply_confirm_texts()


func focus_default() -> void:
	if _built:
		_btn_resume.grab_focus()
