extends Control
## 存档 / 读档面板：展示自动档 + 3 个手动档的真实状态；空档、坏档、不兼容版本都明确标注，
## 不把损坏档伪装成空档，也不显示“看起来能点却不可用”的按钮。流程与读写由 main.gd 执行。

signal closed()
signal load_requested(slot: String)
signal save_requested(slot: String)

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")

var save_dir: String = SaveSystem.DEFAULT_DIR
var _using_fallback: bool = false
var _mode: String = "load"   # "load" | "save"
var _built: bool = false
var _title_label: Label
var _hint_label: Label
var _location_label: Label
var _rows_box: VBoxContainer
var _btn_back: Button
var _rows: Array = []
var _status_label: Label
var _status_text: String = ""
var _status_color: Color = UITheme.COL_TEXT_DIM
var _confirm_layer: ColorRect
var _confirm_title: Label
var _confirm_body: Label
var _confirm_ok: Button
var _confirm_cancel: Button
var _confirm_action: String = ""
var _confirm_slot: String = ""


func _ready() -> void:
	theme = UITheme.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	if _built:
		return
	_built = true
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.066, 0.075, 0.985)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	# 基准视口是 640×360：125% 界面缩放时可用逻辑区域仅 512×288，面板与滚动区不能越界。
	panel.custom_minimum_size = Vector2(480, 272)
	panel.add_theme_stylebox_override("panel", UITheme.make_backdrop_style())
	center.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	panel.add_child(root)
	_title_label = UITheme.make_title_label("", 20)
	root.add_child(_title_label)
	_hint_label = UITheme.make_hint_label("")
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_hint_label)
	_location_label = UITheme.make_hint_label("")
	_location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_location_label.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	root.add_child(_location_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# 位置提示占用一行：滚动区略收，保证 125% 缩放下整块面板（含边框）仍在 288 逻辑高度内。
	scroll.custom_minimum_size = Vector2(0, 108)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 5)
	scroll.add_child(_rows_box)
	_status_label = UITheme.make_hint_label("")
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.custom_minimum_size = Vector2(0, 15)
	_status_label.add_theme_color_override("font_color", _status_color)
	root.add_child(_status_label)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(footer)
	_btn_back = UITheme.make_menu_button("", 150.0, 30.0)
	_btn_back.pressed.connect(func() -> void: closed.emit())
	footer.add_child(_btn_back)
	_build_confirmation()
	refresh_texts()


func _build_confirmation() -> void:
	_confirm_layer = ColorRect.new()
	_confirm_layer.name = "SaveConfirmation"
	_confirm_layer.color = Color(0.015, 0.03, 0.035, 0.82)
	_confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_layer.visible = false
	add_child(_confirm_layer)
	var centered := CenterContainer.new()
	centered.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_layer.add_child(centered)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 142)
	card.add_theme_stylebox_override("panel", UITheme.make_backdrop_style())
	centered.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	_confirm_title = UITheme.make_title_label("", 17)
	box.add_child(_confirm_title)
	_confirm_body = UITheme.make_hint_label("")
	_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_body.custom_minimum_size = Vector2(320, 44)
	_confirm_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_confirm_body)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	box.add_child(actions)
	_confirm_cancel = UITheme.make_menu_button("", 112, 28)
	_confirm_cancel.pressed.connect(cancel_confirmation)
	actions.add_child(_confirm_cancel)
	_confirm_ok = UITheme.make_menu_button("", 126, 28)
	_confirm_ok.add_theme_color_override("font_color", UITheme.COL_DANGER)
	_confirm_ok.add_theme_color_override("font_hover_color", Color(1.0, 0.72, 0.62))
	_confirm_ok.add_theme_color_override("font_focus_color", Color(1.0, 0.72, 0.62))
	_confirm_ok.add_theme_color_override("font_pressed_color", Color(1.0, 0.72, 0.62))
	_confirm_ok.pressed.connect(_on_confirmation_accepted)
	actions.add_child(_confirm_ok)


func is_confirm_open() -> bool:
	return _confirm_layer != null and _confirm_layer.visible


## Esc 只撤回确认框；返回 true 表示已消费，不关闭整个存档面板。
func cancel_confirmation() -> bool:
	if not is_confirm_open():
		return false
	_confirm_layer.visible = false
	_confirm_action = ""
	_confirm_slot = ""
	_btn_back.grab_focus()
	return true


func _ask_confirmation(slot: String, action: String) -> void:
	if not SaveSystem.MANUAL_SLOTS.has(slot) or (action != "delete" and action != "overwrite"):
		return
	_confirm_action = action
	_confirm_slot = slot
	if action == "delete":
		_confirm_title.text = Loc.t("save.confirm.delete.title")
		_confirm_body.text = Loc.tf("save.confirm.delete.body", [_slot_name(slot)])
		_confirm_ok.text = Loc.t("save.confirm.delete.ok")
	else:
		_confirm_title.text = Loc.t("save.confirm.overwrite.title")
		_confirm_body.text = Loc.tf("save.confirm.overwrite.body", [_slot_name(slot)])
		_confirm_ok.text = Loc.t("save.confirm.overwrite.ok")
	_confirm_cancel.text = Loc.t("save.confirm." + ("overwrite" if action == "overwrite" else "delete") + ".cancel")
	_confirm_layer.visible = true
	_confirm_cancel.grab_focus()


func _on_confirmation_accepted() -> void:
	if not is_confirm_open() or _confirm_action == "":
		return
	var action: String = _confirm_action
	var slot: String = _confirm_slot
	_confirm_layer.visible = false
	_confirm_action = ""
	_confirm_slot = ""
	if action == "overwrite":
		save_requested.emit(slot)
		return
	if not SaveSystem.MANUAL_SLOTS.has(slot):
		return
	if SaveSystem.delete_slot(save_dir, slot):
		refresh_list()
		set_status_message(Loc.t("save.panel.deleted"), UITheme.COL_GOLD)
		_btn_back.grab_focus()
	else:
		set_status_message(Loc.t("save.panel.delete_failed"), UITheme.COL_DANGER)
		_btn_back.grab_focus()


func open_mode(mode: String, dir: String = "") -> void:
	_mode = "save" if mode == "save" else "load"
	if dir != "":
		save_dir = dir
	if not _built:
		_build()
	if is_confirm_open():
		cancel_confirmation()
	_status_text = ""
	if _status_label != null:
		_status_label.text = ""
	refresh_texts()
	refresh_list()


## 由 main 注入当前真正生效的存档目录（含是否处于本地/导出回退），让玩家知道档存在哪。
func set_save_location(dir: String, using_fallback: bool = false) -> void:
	save_dir = dir
	_using_fallback = using_fallback
	_apply_location_text()


func _location_display_path(dir: String) -> String:
	if dir.begins_with("user://") or dir.begins_with("res://"):
		return ProjectSettings.globalize_path(dir)
	return dir


func _apply_location_text() -> void:
	if _location_label == null:
		return
	var shown: String = _location_display_path(save_dir)
	if _using_fallback:
		_location_label.text = Loc.tf("save.panel.location_fallback", [shown])
	else:
		_location_label.text = Loc.tf("save.panel.location", [shown])
	_location_label.tooltip_text = _location_label.text


## 保存/读取结果反馈：槽位列表下方的固定一行，不因刷新列表被清掉。
func set_status_message(text: String, color: Color = UITheme.COL_TEXT_DIM) -> void:
	_status_text = text
	_status_color = color
	if _status_label != null:
		_status_label.text = _status_text
		_status_label.add_theme_color_override("font_color", _status_color)


func get_mode() -> String:
	return _mode


func refresh_texts() -> void:
	if not _built:
		return
	if _mode == "save":
		_title_label.text = Loc.t("save.panel.title.save")
		_hint_label.text = Loc.t("save.panel.hint.save")
	else:
		_title_label.text = Loc.t("save.panel.title.load")
		_hint_label.text = Loc.t("save.panel.hint.load")
	_btn_back.text = Loc.t("save.panel.back")
	_apply_location_text()
	if _status_label != null:
		_status_label.text = _status_text
		_status_label.add_theme_color_override("font_color", _status_color)
	refresh_list()


func _slot_name(slot: String) -> String:
	if slot == SaveSystem.AUTO_SLOT:
		return Loc.t("save.slot.auto")
	return Loc.tf("save.slot.manual", [SaveSystem.MANUAL_SLOTS.find(slot) + 1])


func _meta_text(meta: Dictionary) -> String:
	# 旧档只记录 play_seconds；现实一秒即游戏一天，数值无需重算，直接按游戏历天数读取。
	var days: int = int(meta.get("play_days", meta.get("play_seconds", 0)))
	var time_text: String = Loc.tf("save.meta.play_days", [days])
	var status: String = Loc.t("save.meta.first_done") if bool(meta.get("first_breakthrough", false)) else Loc.t("save.meta.first_not_yet")
	var parts: Array = []
	for d in meta.get("disciples", []):
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var idx: int = int(d.get("index", 0))
		parts.append("%s %s %d/%d" % [
			Defs.disciple_name(idx), Defs.realm_name(str(d.get("realm", "lianqi"))),
			int(d.get("cultivation", 0)), Defs.CULTIVATION_CAP,
		])
	return Loc.tf("save.meta.line", [str(meta.get("saved_at_text", "—")), time_text, status, "，".join(parts)])


func refresh_list() -> void:
	if not _built:
		return
	for child in _rows_box.get_children():
		_rows_box.remove_child(child)
		child.queue_free()
	_rows.clear()
	var infos: Array = SaveSystem.list_slots(save_dir)
	for info in infos:
		_rows_box.add_child(_build_row(info))
		_rows.append(info)


func _build_row(info: Dictionary) -> Control:
	var slot: String = str(info["slot"])
	var kind: String = str(info["kind"])
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(1.0, Color(0.20, 0.30, 0.32, 0.9), 7.0, 5.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	var name_label := Label.new()
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text = _slot_name(slot) + "（" + Loc.t("save.tag.auto" if kind == "auto" else "save.tag.manual") + "）"
	head.add_child(name_label)
	var detail := UITheme.make_hint_label("")
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(0, 0)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(detail)
	var action_row := HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(action_row)
	var status: String = SaveSystem.slot_status(info)
	if status == "ok":
		detail.text = _meta_text(info["meta"])
		if kind == "auto":
			if _mode == "load":
				var btn_load := UITheme.make_menu_button(Loc.t("save.action.load"), 112.0, 26.0)
				btn_load.pressed.connect(func() -> void: _request(slot, "load"))
				action_row.add_child(btn_load)
			else:
				var auto_note := _make_note_label(Loc.t("save.note.auto_managed"))
				action_row.add_child(auto_note)
		elif _mode == "load":
			var btn_delete_ok := _make_delete_button(slot)
			action_row.add_child(btn_delete_ok)
			var btn_load_m := UITheme.make_menu_button(Loc.t("save.action.load"), 112.0, 26.0)
			btn_load_m.pressed.connect(func() -> void: _request(slot, "load"))
			action_row.add_child(btn_load_m)
		else:
			var btn_delete_save := _make_delete_button(slot)
			action_row.add_child(btn_delete_save)
			var btn_save := UITheme.make_menu_button(Loc.t("save.action.overwrite" if bool(info["exists"]) else "save.action.save_here"), 138.0, 26.0)
			btn_save.pressed.connect(func() -> void: _request(slot, "save"))
			action_row.add_child(btn_save)
	elif status == "empty":
		detail.text = Loc.t("save.state.empty")
		if _mode == "save" and kind == "manual":
			var btn_new := UITheme.make_menu_button(Loc.t("save.action.save_here"), 138.0, 26.0)
			btn_new.pressed.connect(func() -> void: _request(slot, "save"))
			action_row.add_child(btn_new)
	else:
		var err_code: String = str(info.get("error", "save:corrupt"))
		if err_code == "save:unsupported_version":
			detail.text = Loc.t("save.state.unsupported_version")
		else:
			detail.text = Loc.t("save.state.corrupt")
		detail.add_theme_color_override("font_color", UITheme.COL_GOLD)
		if kind == "manual":
			action_row.add_child(_make_delete_button(slot))
			var btn_rescue := UITheme.make_menu_button(Loc.t("save.action.overwrite_current"), 150.0, 26.0)
			btn_rescue.pressed.connect(func() -> void: _ask_confirmation(slot, "overwrite"))
			action_row.add_child(btn_rescue)
		else:
			action_row.add_child(_make_note_label(Loc.t("save.note.error_auto")))
	return card


func _make_delete_button(slot: String) -> Button:
	var button := UITheme.make_menu_button(Loc.t("save.action.delete"), 112.0, 26.0)
	button.add_theme_color_override("font_color", UITheme.COL_DANGER)
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.72, 0.62))
	button.add_theme_color_override("font_focus_color", Color(1.0, 0.72, 0.62))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.72, 0.62))
	button.pressed.connect(func() -> void: _ask_confirmation(slot, "delete"))
	return button


func _make_note_label(text: String) -> Label:
	# 说明/拒绝原因在操作列里保持单行完整显示；自动换行只能用于槽位详情，否则会被 HBox 挤成竖排单字。
	var label := UITheme.make_hint_label(text)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _request(slot: String, action: String) -> void:
	if action == "load":
		load_requested.emit(slot)
	else:
		save_requested.emit(slot)


func focus_default() -> void:
	if _built:
		_btn_back.grab_focus()
