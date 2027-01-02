extends SceneTree

const Defs := preload("res://scripts/sim/game_defs.gd")
# Input.parse_input_event does not move the Windows pointer polled by Main.
class ProbeMain extends "res://scripts/main.gd":
	var pointer := Vector2.ZERO

	func _mouse_tile() -> Vector2i:
		return Vector2i(((view.get_global_transform_with_canvas().affine_inverse() * pointer) / Defs.TILE).floor())

var main
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	print("OK " if ok else "FAIL ", root.size, " ", message)
	if not ok:
		failures += 1

func _settle() -> void:
	for i in 4:
		await process_frame

func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e)
	await _settle()

func _mouse(point: Vector2, button := MOUSE_BUTTON_NONE, down := false) -> void:
	main.pointer = point
	var e: InputEventMouse
	if button == MOUSE_BUTTON_NONE:
		e = InputEventMouseMotion.new()
	else:
		e = InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
	e.position = root.get_final_transform() * point
	e.global_position = e.position
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(e)
	await _settle()

func _tile(t: Vector2i) -> Vector2:
	return main.view.get_global_transform_with_canvas() * ((Vector2(t) + Vector2.ONE * 0.5) * Defs.TILE)

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	_check(img.get_size() == root.size and img.save_png("res://_tmp/smart-%d-%s.png" % [root.size.x, label]) == OK, label)

func _run() -> void:
	main = ProbeMain.new()
	main.settings_path_override = "res://_tmp/window039/settings.json"
	main.save_dir_override = "res://_tmp/window039/saves"
	root.add_child(main)
	for size in [Vector2i(1280,720), Vector2i(640,360)]:
		root.size = size
		_check(main.start_new_game(false), "new game")
		await _settle()
		await _key(KEY_1)
		_check(main.belt_dir == Vector2i.RIGHT and main.belt_shape == "straight", "new game resets belt")
		var hud = main.hud
		var panel: Control = hud._belt_guide_panel
		var rect := panel.get_global_rect()
		_check(root.size == size and panel.is_visible_in_tree() and root.get_visible_rect().encloses(rect) and rect.end.y <= hud._toolbar.get_global_rect().position.y, "guide %s" % rect)
		for shape in ["left", "right", "straight"]:
			var btn: Button = hud._belt_shape_buttons[shape]
			var p := btn.get_global_transform_with_canvas() * (btn.size / 2)
			await _mouse(p)
			await _mouse(p, MOUSE_BUTTON_LEFT, true)
			await _mouse(p, MOUSE_BUTTON_LEFT)
			_check(btn.button_pressed and main.belt_shape == shape and rect.encloses(btn.get_global_rect()), shape)
		var start := Vector2i(32,19)
		var bend := start + Vector2i.DOWN
		var end := bend + Vector2i.LEFT * 2
		await _mouse(_tile(start))
		var before: Vector2i = main.belt_dir
		await _key(KEY_R)
		_check(main.belt_dir == Defs.rotate_dir_cw(before) and main._hover_tile == start, "R pending %s -> %s" % [before, main.belt_dir])
		for i in 3:
			if main.belt_dir != Vector2i.DOWN:
				await _key(KEY_R)
		main.world.place_building("julingzhen", Vector2i(33, 19))
		var furnace = main.world.place_building("danlu", Vector2i(28, 19))
		main.world.set_danlu_recipe(furnace, "juqi_dan")
		await _mouse(_tile(start), MOUSE_BUTTON_LEFT, true)
		await _mouse(_tile(bend), MOUSE_BUTTON_NONE, true)
		await _mouse(_tile(end), MOUSE_BUTTON_NONE, true)
		_check(main._belt_route.tiles.size() == 4 and main._belt_route.ports.get(Vector2i(29, 20)) == "target" and not main.world.belts.has(bend), "preview before release")
		_check(main._belt_route.ports.get(Vector2i(33, 19)) == "source", "source preview")
		await _shot("preview")
		await _mouse(_tile(end), MOUSE_BUTTON_LEFT)
		var belts = main.world.belts
		_check(belts.has(start) and belts.has(bend) and belts.has(end) and belts[bend].dir == Vector2i.LEFT and belts[bend].shape == Defs.belt_shape_for(Vector2i.UP, Vector2i.LEFT) and not main._dragging_belt, "drag %s" % [belts.keys()])
		await _shot("bend")
		var default_scale: float = hud.ui_scale_factor()
		hud.set_ui_scale(1.0)
		await _settle()
		var large := panel.get_global_rect()
		_check(root.get_visible_rect().encloses(large) and large.end.y <= hud._toolbar.get_global_rect().position.y, "125% guide " + str(large))
		await _shot("large")
		hud.set_ui_scale(default_scale)
		await _settle()
		await _mouse(_tile(bend))
		await _key(KEY_R)
		_check(belts.has(bend) and belts[bend].dir == Vector2i.UP, "R placed")
		await _mouse(_tile(bend), MOUSE_BUTTON_RIGHT, true)
		await _mouse(_tile(bend), MOUSE_BUTTON_RIGHT)
		_check(main.tool_id != "belt" and not panel.visible, "cancel")
	print("window039 failures: ", failures)
	quit(1 if failures else 0)
