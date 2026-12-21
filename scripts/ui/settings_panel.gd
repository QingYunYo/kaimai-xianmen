extends Control
## 设置面板：完全由 SettingsStore.SCHEMA 动态生成，新增设置项无需改本文件。
## 只发出 closed 信号；持久化、即时应用由 main 通过 store.changed 统一处理。
## 规则：每个可见选项都可点；当前屏幕放不下的窗口档位自动隐藏，若当前档位不可用则显示明确提示。

signal closed()

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const Loc := preload("res://scripts/i18n.gd")
const SettingsStore := preload("res://scripts/app/settings_store.gd")

var _store: RefCounted = null
var _rows: Array = []
var _built: bool = false
var _title: Label
var _subtitle: Label
var _scroll: ScrollContainer
var _rows_box: VBoxContainer
var _btn_back: Button
var _btn_defaults: Button
var _status_label: Label
var _confirm_label: Label = null
var _art_packs: Array = []
## 测试/小屏模拟注入：非零时以该可用区域判断窗口档位是否可见。
var screen_usable_override: Vector2i = Vector2i.ZERO


func _ready() -> void:
	theme = UITheme.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func bind(store: RefCounted) -> void:
	if _store != null and _store.changed.is_connected(_on_store_changed):
		_store.changed.disconnect(_on_store_changed)
		_store.reset_completed.disconnect(_on_store_reset)
	_store = store
	if _store != null:
		_store.changed.connect(_on_store_changed)
		_store.reset_completed.connect(_on_store_reset)
	if _built:
		_rebuild_rows()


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
	# 最坏情况 UI 缩放 125% 时可用逻辑区域仅 512×288，面板必须完整容纳边框、滚动区与底部按钮。
	panel.custom_minimum_size = Vector2(480, 270)
	panel.add_theme_stylebox_override("panel", UITheme.make_backdrop_style())
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	panel.add_child(root)

	_title = UITheme.make_title_label("", 20)
	root.add_child(_title)
	_subtitle = UITheme.make_hint_label("")
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_subtitle)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size = Vector2(0, 124)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	root.add_child(_scroll)

	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 8)
	_scroll.add_child(_rows_box)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)
	_btn_defaults = UITheme.make_menu_button("", 190.0, 32.0)
	_btn_defaults.pressed.connect(_on_defaults_pressed)
	footer.add_child(_btn_defaults)
	_btn_back = UITheme.make_menu_button("", 150.0, 32.0)
	_btn_back.pressed.connect(_on_back_pressed)
	footer.add_child(_btn_back)
	_status_label = UITheme.make_hint_label("")
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.custom_minimum_size = Vector2(0, 15)
	root.add_child(_status_label)
	_rebuild_rows()
	refresh_texts()


func _rebuild_rows() -> void:
	if not _built:
		return
	for child in _rows_box.get_children():
		_rows_box.remove_child(child)
		child.queue_free()
	_rows.clear()
	if _store == null:
		return
	for group_id in SettingsStore.GROUP_ORDER:
		var entries: Array = []
		for item in SettingsStore.SCHEMA:
			if str(item["group"]) == str(group_id):
				entries.append(item)
		if entries.is_empty():
			continue
		var group_label := Label.new()
		group_label.name = "Group_" + str(group_id)
		group_label.add_theme_font_size_override("font_size", 13)
		group_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
		group_label.set_meta("text_key", "settings.group." + str(group_id))
		_rows_box.add_child(group_label)
		for item in entries:
			_rows_box.add_child(_build_row(item))
	refresh_texts()
	_refresh_values()


func _build_row(entry: Dictionary) -> Control:
	var card := VBoxContainer.new()
	card.name = "Row_" + str(entry["key"]).replace(".", "_")
	card.add_theme_constant_override("separation", 3)
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", UITheme.COL_TEXT)
	title.set_meta("text_key", str(entry["label_key"]))
	card.add_child(title)
	var hint := UITheme.make_hint_label("")
	hint.set_meta("text_key", str(entry["hint_key"]))
	# 不固定宽度：由面板实际宽度决定换行，125% 时较窄也能完整显示。
	hint.custom_minimum_size = Vector2(0, 0)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(hint)
	var row_box := HBoxContainer.new()
	row_box.add_theme_constant_override("separation", 6)
	card.add_child(row_box)

	var group := ButtonGroup.new()
	var buttons: Array = []
	var choices: Array = entry["choices"]
	if str(entry["key"]) == "display.art_pack":
		choices = []
		for pack_info in _art_packs:
			choices.append({"value": str(pack_info["id"]), "label_key": "", "label_text": _pack_label(pack_info)})
	if choices.is_empty():
		var empty_hint := UITheme.make_hint_label(Loc.t("settings.art_pack.empty") if str(entry["key"]) == "display.art_pack" else "")
		empty_hint.set_meta("text_key", "settings.art_pack.empty")
		empty_hint.add_theme_color_override("font_color", UITheme.COL_GOLD)
		row_box.add_child(empty_hint)
	for choice in choices:
		var btn := Button.new()
		btn.toggle_mode = true
		btn.button_group = group
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.custom_minimum_size = Vector2(0, 26)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.set_meta("setting_key", str(entry["key"]))
		btn.set_meta("choice_value", choice["value"])
		if str(choice.get("label_key", "")) != "":
			btn.set_meta("text_key", str(choice["label_key"]))
		var captured_key := str(entry["key"])
		var captured_value: Variant = choice["value"]
		btn.pressed.connect(func() -> void: _on_choice_pressed(captured_key, captured_value))
		row_box.add_child(btn)
		buttons.append({"button": btn, "value": choice["value"], "label_key": str(choice.get("label_key", "")), "label_text": str(choice.get("label_text", ""))})
	var unavailable := UITheme.make_hint_label("")
	unavailable.add_theme_color_override("font_color", UITheme.COL_GOLD)
	unavailable.set_meta("text_key", "settings.unavailable.window_size")
	unavailable.visible = false
	card.add_child(unavailable)
	_rows.append({"entry": entry, "title": title, "hint": hint, "buttons": buttons, "unavailable": unavailable})
	return card


func _pack_label(pack_info: Dictionary) -> String:
	return str(pack_info.get("name", pack_info["id"]))


## 主菜单每次打开设置前注入最新发现的有效美术包；不重建当前存储值。
func set_art_packs(packs: Array) -> void:
	_art_packs = packs.duplicate(true)
	if _built:
		_rebuild_rows()


func set_status(text: String, color: Color = UITheme.COL_GOLD) -> void:
	if not _built:
		return
	_status_label.text = text
	_status_label.add_theme_color_override("font_color", color)


func _on_store_changed(_key: String, _value: Variant) -> void:
	_refresh_values()


func _on_store_reset() -> void:
	_refresh_values()
	if _built:
		set_status(Loc.t("settings.restored_defaults"), UITheme.COL_TEXT_DIM)


func _on_choice_pressed(key: String, value: Variant) -> void:
	if _store == null:
		return
	_status_label.text = ""
	_store.set_value(key, value)
	_refresh_values()
	_show_persistence_warning_if_any()


func _on_defaults_pressed() -> void:
	if _store == null:
		return
	_store.reset_to_defaults()
	set_status(Loc.t("settings.restored_defaults"), UITheme.COL_TEXT_DIM)
	_show_persistence_warning_if_any()


## 内存中的设置已生效，但主/回退文件都写不进去时必须明示，不让玩家误以为已保存。
func _show_persistence_warning_if_any() -> void:
	if _store == null:
		return
	if _store.load_warning == "settings:write_failed":
		set_status(Loc.t("settings.write_failed"), UITheme.COL_DANGER)


func _on_back_pressed() -> void:
	closed.emit()


func _usable_screen_size() -> Vector2i:
	if screen_usable_override.x > 0 and screen_usable_override.y > 0:
		return screen_usable_override
	if DisplayServer.get_name() == "headless":
		return Vector2i.ZERO
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	return usable.size


## 窗口档位可用性：超出当前屏幕可用区域的档位隐藏；其他设置全部可选。
func is_choice_available(key: String, value: Variant) -> bool:
	if key != "display.window_size":
		return true
	if str(value) == "auto":
		return true
	var usable := _usable_screen_size()
	if usable.x <= 0 or usable.y <= 0:
		return true
	var wanted := SettingsStore.parse_window_size(str(value))
	return wanted.x <= usable.x and wanted.y <= usable.y


func _refresh_values() -> void:
	if _store == null or not _built:
		return
	for row in _rows:
		var entry: Dictionary = row["entry"]
		var key := str(entry["key"])
		var current: Variant = _store.get_value(key)
		var selected_hidden := false
		for item in row["buttons"]:
			var available: bool = is_choice_available(key, item["value"])
			var btn: Button = item["button"]
			btn.visible = available
			if not available:
				btn.button_pressed = false
				if item["value"] == current:
					selected_hidden = true
				continue
			btn.set_pressed_no_signal(item["value"] == current)
		row["unavailable"].visible = key == "display.window_size" and selected_hidden
		# 隐藏当前选中档位时，让用户知道窗口实际被限制在可用区域内（而非空选中）。
		if row["unavailable"].visible:
			row["unavailable"].text = Loc.t("settings.unavailable.window_size")


func refresh_texts() -> void:
	if not _built:
		return
	_title.text = Loc.t("settings.title")
	_subtitle.text = Loc.t("settings.subtitle")
	_btn_defaults.text = Loc.t("settings.restore_defaults")
	_btn_back.text = Loc.t("settings.back")
	for node in _rows_box.find_children("*", "Label", true, false):
		if node.has_meta("text_key"):
			node.text = Loc.t(str(node.get_meta("text_key")))
	for row in _rows:
		for item in row["buttons"]:
			var btn: Button = item["button"]
			btn.text = Loc.t(item["label_key"]) if item["label_key"] != "" else item["label_text"]
			var entry: Dictionary = row["entry"]
			btn.tooltip_text = Loc.t(str(entry["hint_key"]))
	if _store != null:
		_refresh_values()


func focus_default() -> void:
	if not _built:
		return
	_btn_back.grab_focus()


func reset_status() -> void:
	if _built:
		_status_label.text = ""
