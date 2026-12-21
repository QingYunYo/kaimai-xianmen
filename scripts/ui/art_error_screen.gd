extends Control
## 美术包致命错误页（方案 3A）：墨青灵脉缺失/损坏时只停在此页，明确原因 + 重试(F9) + 退出。
## 绝不带着残缺素材进入游戏，也不保留任何经典/旧程序化外观。
## 只显示本地化原因 + 原始错误码（方便维护者定位），不向玩家抛堆栈。

signal retry_requested()
signal quit_requested()

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Loc := preload("res://scripts/i18n.gd")

var _error_code: String = ""
var _error_issues: Array = []
var _title_label: Label
var _subtitle_label: Label
var _reason_label: Label
var _detail_label: Label
var _hint_label: Label
var _btn_retry: Button
var _btn_quit: Button
var _built: bool = false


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

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(470, 286)
	panel.add_theme_stylebox_override("panel", UITheme.make_backdrop_style())
	panel.add_theme_stylebox_override("panel", _error_panel_style())
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	_title_label = UITheme.make_title_label("", 24)
	_title_label.add_theme_color_override("font_color", UITheme.COL_DANGER)
	box.add_child(_title_label)
	_subtitle_label = UITheme.make_hint_label("")
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.custom_minimum_size = Vector2(410, 0)
	box.add_child(_subtitle_label)
	_reason_label = UITheme.make_hint_label("")
	_reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason_label.add_theme_font_size_override("font_size", 13)
	_reason_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_reason_label.custom_minimum_size = Vector2(410, 0)
	box.add_child(_reason_label)
	_detail_label = UITheme.make_hint_label("")
	_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_label.custom_minimum_size = Vector2(410, 0)
	box.add_child(_detail_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_btn_retry = UITheme.make_menu_button("", 150.0, 32.0)
	_btn_retry.name = "BtnRetry"
	_btn_retry.pressed.connect(func() -> void: retry_requested.emit())
	row.add_child(_btn_retry)
	_btn_quit = UITheme.make_menu_button("", 130.0, 32.0)
	_btn_quit.name = "BtnQuit"
	_btn_quit.pressed.connect(func() -> void: quit_requested.emit())
	row.add_child(_btn_quit)

	_hint_label = UITheme.make_hint_label("")
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.custom_minimum_size = Vector2(410, 0)
	box.add_child(_hint_label)


func _error_panel_style() -> StyleBoxFlat:
	var sb := UITheme.make_backdrop_style()
	sb.border_color = UITheme.COL_DANGER
	return sb


func set_error(code: String, issues: Array = []) -> void:
	_error_code = code
	_error_issues = issues.duplicate()
	refresh_texts()


func error_code() -> String:
	return _error_code


func localized_reason(code: String) -> String:
	if code.begins_with("pack:missing:"):
		return Loc.t("error.reason.pack_missing")
	if code.begins_with("pack:invalid_manifest:") or code.begins_with("pack:bad_schema:") or code.begins_with("pack:id_mismatch:") or code.begins_with("pack:missing_assets:"):
		return Loc.t("error.reason.pack_invalid")
	if code.begins_with("terrain:"):
		return Loc.t("error.reason.terrain_invalid")
	if code.begins_with("asset:") or code.begins_with("assets:"):
		return Loc.t("error.reason.asset_invalid")
	return Loc.t("error.reason.unknown")


func refresh_texts() -> void:
	if not _built:
		return
	_title_label.text = Loc.t("error.title")
	_subtitle_label.text = Loc.t("error.subtitle")
	_reason_label.text = localized_reason(_error_code)
	var primary := _error_code
	if primary == "" and not _error_issues.is_empty():
		primary = str(_error_issues[0])
	_detail_label.text = Loc.tf("error.detail", [primary]) if primary != "" else ""
	_hint_label.text = Loc.t("error.retry_hint")
	_btn_retry.text = Loc.t("error.retry")
	_btn_quit.text = Loc.t("error.quit")


func focus_default() -> void:
	if _built:
		_btn_retry.grab_focus()
