extends PanelContainer
## 储物戒玉简：五乘五可视格，每格一类物品的一堆；点亮可用的格子逐份送回炉前。

signal return_requested(item_id: String)
signal closed()

const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")

const GRID_SIDE := 5
const ITEM_ICON_DIR := "res://art/inkvein_v1/sprites/items/"
const CASKET_ICON_PATH := "res://assets/ui/storage/casket_of_creation.png"

var _world = null
var _selected = null
var _title: Label
var _used_label: Label
var _close_button: Button
var _target_label: Label
var _hint_label: Label
var _rule_label: Label
var _grid: GridContainer
var _slots: Array[Button] = []
var _slot_items: Array[String] = []
var _slot_amounts: Array[int] = []
var _item_buttons: Dictionary = {}
var _textures: Dictionary = {}


func _init() -> void:
	name = "StorageRingPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	custom_minimum_size = Vector2(272.0, 0.0)
	var sb := UITheme.make_flat(Color(0.032, 0.074, 0.086, 0.985), UITheme.COL_GOLD, 1, 6, 10.0, 6.0)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 8
	add_theme_stylebox_override("panel", sb)
	_build()


func _build() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	box.add_child(header)
	_title = Label.new()
	_title.name = "RingTitle"
	_title.add_theme_font_size_override("font_size", 16)
	_title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	header.add_child(_title)
	_used_label = Label.new()
	_used_label.name = "RingUsage"
	_used_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_used_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_used_label.add_theme_font_size_override("font_size", 11)
	_used_label.add_theme_color_override("font_color", UITheme.COL_ACCENT)
	header.add_child(_used_label)
	_close_button = Button.new()
	_close_button.name = "RingClose"
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.custom_minimum_size = Vector2(42.0, 20.0)
	_close_button.add_theme_font_size_override("font_size", 10)
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.pressed.connect(_on_close_pressed)
	header.add_child(_close_button)
	var rule := Panel.new()
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.add_theme_stylebox_override("panel", UITheme.make_flat(Color(0.56, 0.47, 0.30, 0.45), UITheme.COL_BORDER, 0, 0, 0.0, 0.0))
	box.add_child(rule)
	_target_label = Label.new()
	_target_label.name = "RingTarget"
	_target_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_target_label.custom_minimum_size = Vector2(248.0, 0.0)
	_target_label.add_theme_font_size_override("font_size", 10)
	_target_label.add_theme_color_override("font_color", Color(0.88, 0.82, 0.65))
	box.add_child(_target_label)
	_grid = GridContainer.new()
	_grid.name = "RingGrid"
	_grid.columns = GRID_SIDE
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.add_theme_constant_override("h_separation", 2)
	_grid.add_theme_constant_override("v_separation", 2)
	box.add_child(_grid)
	for slot_index in range(GRID_SIDE * GRID_SIDE):
		_grid.add_child(_make_slot(slot_index))
	_hint_label = Label.new()
	_hint_label.name = "RingHint"
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(248.0, 0.0)
	_hint_label.add_theme_font_size_override("font_size", 10)
	_hint_label.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
	box.add_child(_hint_label)
	_rule_label = Label.new()
	_rule_label.name = "RingRule"
	_rule_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rule_label.custom_minimum_size = Vector2(248.0, 0.0)
	_rule_label.add_theme_font_size_override("font_size", 10)
	_rule_label.add_theme_color_override("font_color", Color(0.62, 0.71, 0.67))
	box.add_child(_rule_label)


func _make_slot(slot_index: int) -> Button:
	var btn := Button.new()
	btn.name = "RingSlot_%d" % slot_index
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(28.0, 28.0)
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_stylebox_override("normal", UITheme.make_flat(Color(0.075, 0.17, 0.176, 1.0), UITheme.COL_ACCENT, 1, 3, 0.0, 0.0))
	btn.add_theme_stylebox_override("hover", UITheme.make_flat(Color(0.095, 0.215, 0.205, 1.0), UITheme.COL_GOLD, 1, 3, 0.0, 0.0))
	btn.add_theme_stylebox_override("pressed", UITheme.make_flat(Color(0.09, 0.18, 0.16, 1.0), UITheme.COL_GOLD, 2, 3, 0.0, 0.0))
	btn.add_theme_stylebox_override("disabled", UITheme.make_flat(Color(0.043, 0.092, 0.104, 1.0), Color(0.26, 0.33, 0.31, 1.0), 1, 3, 0.0, 0.0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_disabled_color", Color(0.34, 0.48, 0.46, 0.62))
	btn.pressed.connect(_on_slot_pressed.bind(slot_index))
	var icon := TextureRect.new()
	icon.name = "ItemIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.anchor_left = 0.5
	icon.anchor_top = 0.5
	icon.anchor_right = 0.5
	icon.anchor_bottom = 0.5
	icon.offset_left = -12.0
	icon.offset_top = -12.0
	icon.offset_right = 12.0
	icon.offset_bottom = 12.0
	btn.add_child(icon)
	var amount := Label.new()
	amount.name = "StackCount"
	amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	amount.anchor_left = 1.0
	amount.anchor_top = 1.0
	amount.anchor_right = 1.0
	amount.anchor_bottom = 1.0
	amount.offset_left = -31.0
	amount.offset_top = -15.0
	amount.offset_right = -2.0
	amount.offset_bottom = -1.0
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	amount.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	amount.add_theme_font_size_override("font_size", 9)
	amount.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72, 1.0))
	amount.add_theme_color_override("font_outline_color", Color(0.025, 0.052, 0.06, 1.0))
	amount.add_theme_constant_override("outline_size", 3)
	btn.add_child(amount)
	_slots.append(btn)
	return btn


func _icon_texture(item_id: String) -> Texture2D:
	if _textures.has(item_id):
		return _textures[item_id]
	var asset: String = CASKET_ICON_PATH if item_id == Defs.CASKET_OUTPUT else ITEM_ICON_DIR + item_id + ".png"
	var path: String = ProjectSettings.globalize_path(asset)
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	var tex := ImageTexture.create_from_image(img)
	_textures[item_id] = tex
	return tex


func refresh(w, selected = null) -> void:
	_world = w
	_selected = selected
	_title.text = Loc.t("hud.ring.title")
	_close_button.text = Loc.t("hud.ring.close")
	var ring = w.storage_ring if w != null else null
	var used: int = ring.used_slots() if ring != null else 0
	var capacity: int = ring.capacity_slots() if ring != null else Defs.STORAGE_RING_SLOTS
	var pending_refund: int = int(w.pending_wendao_refund) if w != null else 0
	_used_label.tooltip_text = Loc.tf("hud.ring.pending_refund", [pending_refund]) if pending_refund > 0 else ""
	if w != null and int(w.pending_caskets) > 0:
		_used_label.text = Loc.tf("hud.ring.used_pending", [used, capacity, int(w.pending_caskets)])
	elif pending_refund > 0:
		_used_label.text = Loc.tf("hud.ring.used_pending_refund", [used, capacity, pending_refund])
	else:
		_used_label.text = Loc.tf("hud.ring.used", [used, capacity])
	_rule_label.text = Loc.t("hud.ring.rule")
	_slot_items.clear()
	_slot_amounts.clear()
	_item_buttons.clear()
	if ring != null:
		var stack_items: Array = [Defs.CASKET_OUTPUT]
		stack_items.append_array(Defs.ITEMS.keys())
		for item in stack_items:
			var remaining: int = ring.count(str(item))
			while remaining > 0:
				var chunk: int = mini(remaining, Defs.STORAGE_STACK_CAP)
				_slot_items.append(str(item))
				_slot_amounts.append(chunk)
				remaining -= chunk
	var target_valid: bool = w != null and selected != null and w.buildings.has(selected) and Defs.RING_RETURN_KINDS.has(str(selected.kind))
	var target_needs_recipe: bool = target_valid and str(selected.kind) == "danlu" and str(selected.recipe_id) == ""
	if target_valid and not target_needs_recipe:
		var rid: String = str(selected.active_recipe_id) if selected.crafting else str(selected.recipe_id)
		_target_label.text = Loc.tf("hud.ring.target_ready", [Defs.building_name(str(selected.kind)), Defs.recipe_name(rid)])
		_target_label.add_theme_color_override("font_color", Color(0.88, 0.82, 0.65))
	elif target_needs_recipe:
		_target_label.text = Loc.tf("hud.ring.target_unselected", [Defs.building_name(str(selected.kind))])
		_target_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	else:
		_target_label.text = Loc.t("hud.ring.target_none")
		_target_label.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
	if used == 0 and ring != null:
		_hint_label.text = Loc.t("hud.ring.hint_empty")
	elif ring == null or not target_valid:
		_hint_label.text = Loc.t("hud.ring.hint_none")
	elif target_needs_recipe:
		_hint_label.text = Loc.t("hud.ring.hint_unselected")
	else:
		_hint_label.text = Loc.t("hud.ring.hint_ready")
	for slot_index in range(_slots.size()):
		var btn: Button = _slots[slot_index]
		var icon: TextureRect = btn.get_node("ItemIcon")
		var amount_label: Label = btn.get_node("StackCount")
		if slot_index >= _slot_items.size():
			btn.text = "◇"
			btn.disabled = true
			btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
			btn.tooltip_text = ""
			btn.remove_meta("item_id")
			icon.texture = null
			icon.visible = false
			amount_label.visible = false
			continue
		var item_id: String = _slot_items[slot_index]
		var stack_count: int = _slot_amounts[slot_index]
		btn.text = ""
		icon.texture = _icon_texture(item_id)
		icon.modulate = Color(1.0, 1.0, 1.0, 1.0)
		icon.visible = true
		amount_label.text = "×%d" % stack_count
		amount_label.visible = true
		btn.set_meta("item_id", item_id)
		var item_label: String = Defs.item_name(item_id)
		if item_id == Defs.CASKET_OUTPUT:
			btn.disabled = true
			btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
			btn.tooltip_text = Loc.tf("hud.ring.slot_casket", [item_label, stack_count])
			continue
		var reason: String = w.ring_return_block_reason(selected, item_id) if w != null else "invalid_target"
		var can_send: bool = reason == ""
		btn.disabled = not can_send
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_send else Control.CURSOR_ARROW
		icon.modulate = Color(1.0, 1.0, 1.0, 1.0 if can_send else 0.46)
		amount_label.modulate = Color(1.0, 1.0, 1.0, 1.0 if can_send else 0.55)
		if can_send:
			btn.tooltip_text = Loc.tf("hud.ring.slot_ready", [item_label, stack_count])
		else:
			btn.tooltip_text = Loc.tf("hud.ring.slot_blocked", [item_label, stack_count, Loc.t("hud.ring.reason." + reason)])
		if can_send:
			if not _item_buttons.has(item_id):
				_item_buttons[item_id] = []
			_item_buttons[item_id].append(btn)


func _on_slot_pressed(slot_index: int) -> void:
	if _world == null or slot_index < 0 or slot_index >= _slot_items.size():
		return
	var item_id: String = _slot_items[slot_index]
	if _world.ring_return_block_reason(_selected, item_id) != "":
		return
	return_requested.emit(item_id)


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
