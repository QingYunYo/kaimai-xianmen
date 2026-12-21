extends SceneTree
const Defs := preload("res://scripts/sim/game_defs.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")
## 开发期视觉验证：加载主场景并运行若干帧后，把根视口截图存为 PNG 并退出。
## 用法（窗口模式）：
##   godot --path <项目> --fixed-fps 60 --script res://tests/capture_main.gd -- \
##       [--shot-frames=150] [--shot-out=F:/.../shot.png] \
##       [--shot-page=menu|menu-clean|settings|settings-bottom|settings-art|game|pause|pause-settings|pause-confirm-return|pause-confirm-quit|slots-load|slots-load-bottom|slots-save] \
##       [--shot-ticks=N] [--shot-select-room] [--shot-collapse-guide] \
##       [--shot-new] [--shot-cam=X,Y] [--shot-zoom=Z] [--shot-freeze] [--shot-corrupt=manual_1] \
##       [--shot-window=1280x720] [--shot-ui-scale=125]
## 默认停在主菜单（带一组隔离的演示存档，因此 Continue/Load 可见）；--shot-page=menu-clean 是不带存档的初始菜单。
## --shot-page=game/pause/pause-settings 会用 demo 布局开局；slots-load 从主菜单读档面板取景；slots-save 从暂停进入存档面板。
## --shot-ticks=N 在截图前把 demo 模拟快进 N 刻并冻结；--shot-select-room 选中修炼室展示右侧详情。
## --shot-collapse-guide 收起左上掌门手札，用于检查紧凑态版面。
## --shot-new 让 game/pause 系列走真实新开局（默认新布局，不用 demo 布局）。
## --shot-corrupt=manual_1 在演示存档里故意写坏该手动槽，用于检查坏档标注与无读取按钮。
## 所有读写都被隔离在工作区 _tmp/capture_art_test 下，不碰玩家存档与设置。

const TEST_ROOT := "res://_tmp/capture_art_test"

var _target_frames: int = 30
var _out_path: String = "user://shot.png"
var _page: String = "menu"
var _fast_ticks: int = 0
var _select_room: bool = false
var _collapse_guide: bool = false
var _new_game: bool = false
var _freeze: bool = false
var _has_cam: bool = false
var _cam_pos: Vector2 = Vector2.ZERO
var _zoom_override: float = 0.0
var _corrupt_slot: String = ""
var _window_size: Vector2i = Vector2i.ZERO
var _ui_scale_percent: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-frames="):
			_target_frames = maxi(1, int(a.substr(14)))
		elif a.begins_with("--shot-out="):
			_out_path = a.substr(11)
		elif a.begins_with("--shot-page="):
			_page = a.substr(12)
		elif a.begins_with("--shot-ticks="):
			_fast_ticks = maxi(0, int(a.substr(13)))
		elif a == "--shot-select-room":
			_select_room = true
		elif a == "--shot-collapse-guide":
			_collapse_guide = true
		elif a == "--shot-new":
			_new_game = true
		elif a == "--shot-freeze":
			_freeze = true
		elif a.begins_with("--shot-corrupt="):
			_corrupt_slot = a.substr(15)
		elif a.begins_with("--shot-cam="):
			var parts: PackedStringArray = a.substr(11).split(",")
			if parts.size() == 2 and parts[0].is_valid_float() and parts[1].is_valid_float():
				_has_cam = true
				_cam_pos = Vector2(float(parts[0]), float(parts[1]))
		elif a.begins_with("--shot-zoom="):
			var txt: String = a.substr(12)
			if txt.is_valid_float():
				_zoom_override = float(txt)
		elif a.begins_with("--shot-window="):
			var wh: PackedStringArray = a.substr(14).split("x")
			if wh.size() == 2 and wh[0].is_valid_int() and wh[1].is_valid_int():
				_window_size = Vector2i(maxi(640, int(wh[0])), maxi(360, int(wh[1])))
		elif a.begins_with("--shot-ui-scale="):
			var scale_txt: String = a.substr(16)
			if scale_txt.is_valid_int():
				_ui_scale_percent = clampi(int(scale_txt), 75, 125)
	_run.call_deferred()


func _rm_tree(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		var child := path.path_join(n)
		if d.current_is_dir():
			if n != "." and n != "..":
				_rm_tree(child)
		else:
			DirAccess.remove_absolute(child)
		n = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)


func _clean_test_root() -> void:
	var abs_root := ProjectSettings.globalize_path(TEST_ROOT)
	if DirAccess.dir_exists_absolute(abs_root):
		_rm_tree(abs_root)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_ROOT.path_join("saves")))


## 生成用于视觉验证的隔离演示存档：auto=48 秒、manual_2=14 秒、manual_1/3=空；可选写坏一个手动槽。
func _seed_saves(scene: Node) -> void:
	scene.start_new_game(true)
	scene.set_process(false)
	var w = scene.world
	for i in range(140):
		w.step_tick()
	scene._refresh_hud()
	SaveSystem.save_world(scene._save_dir(), "manual_2", w)
	for i in range(340):
		w.step_tick()
	scene._refresh_hud()
	SaveSystem.save_world(scene._save_dir(), "auto", w)
	if _corrupt_slot != "" and SaveSystem.slot_kind(_corrupt_slot) == "manual":
		var f := FileAccess.open(SaveSystem.slot_path(scene._save_dir(), _corrupt_slot), FileAccess.WRITE)
		if f != null:
			f.store_string("{broken save - capture fixture")
			f.close()
	scene._enter_main_menu()
	await process_frame


func _seed_game_for_slots(scene: Node) -> void:
	scene.start_new_game(true)
	scene.set_process(false)
	for i in range(300):
		scene.world.step_tick()
	scene._refresh_hud()
	scene._open_pause_menu()
	await process_frame
	if _corrupt_slot != "" and SaveSystem.slot_kind(_corrupt_slot) == "manual":
		var f := FileAccess.open(SaveSystem.slot_path(scene._save_dir(), _corrupt_slot), FileAccess.WRITE)
		if f != null:
			f.store_string("{broken save - capture fixture")
			f.close()


func _first_scroll(node: Node) -> ScrollContainer:
	if node is ScrollContainer:
		return node as ScrollContainer
	for child in node.get_children():
		var found: ScrollContainer = _first_scroll(child)
		if found != null:
			return found
	return null


func _run() -> void:
	_clean_test_root()
	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		push_error("capture_main: cannot load res://scenes/main.tscn")
		quit(2)
		return
	var scene: Node = packed.instantiate()
	scene.art_base_dir = "res://art"
	scene.settings_path_override = ProjectSettings.globalize_path(TEST_ROOT.path_join("settings.json"))
	scene.save_dir_override = TEST_ROOT.path_join("saves")
	root.add_child(scene)
	await process_frame
	if _window_size.x > 0:
		root.size = _window_size
		await process_frame
	if _ui_scale_percent > 0:
		scene.settings_store.set_value("display.ui_scale", str(_ui_scale_percent))
		await process_frame
	# 主菜单默认带演示存档；menu-clean 是真正的空目录首启菜单。
	if _page == "menu":
		await _seed_saves(scene)
	elif _page == "menu-clean":
		scene._enter_main_menu()
		await process_frame
	elif _page == "settings" or _page == "settings-bottom" or _page == "settings-art":
		scene._open_settings_from_menu()
		await process_frame
	elif _page == "slots-load" or _page == "slots-load-bottom":
		await _seed_saves(scene)
		scene._open_save_panel_load_menu()
		await process_frame
	elif _page == "slots-save":
		await _seed_saves(scene)
		await _seed_game_for_slots(scene)
		scene.pause_menu.save_requested.emit()
		await process_frame
	elif _page == "pause":
		if not _new_game:
			scene.start_new_game(true)
			scene.set_process(false)
			for i in range(_fast_ticks):
				scene.world.step_tick()
			scene._refresh_hud()
			scene._open_pause_menu()
		else:
			scene.start_new_game(false)
			scene._open_pause_menu()
		await process_frame
	elif _page == "pause-settings":
		scene.start_new_game(not _new_game)
		scene._open_pause_menu()
		scene._open_settings_from_pause()
		await process_frame
	elif _page == "pause-confirm-return" or _page == "pause-confirm-quit":
		if not _new_game:
			scene.start_new_game(true)
			scene.set_process(false)
			for i in range(_fast_ticks):
				scene.world.step_tick()
			scene._refresh_hud()
		else:
			scene.start_new_game(false)
		scene._open_pause_menu()
		scene.pause_menu._ask_confirm("menu" if _page == "pause-confirm-return" else "quit")
		await process_frame
	elif _page == "game":
		if scene.flow == scene.Flow.MENU:
			scene.start_new_game(not _new_game)
		await process_frame
	elif _page == "load-in-pause":
		if scene.flow == scene.Flow.MENU:
			scene.start_new_game(true)
		scene._open_pause_menu()
		scene.pause_menu.load_requested.emit()
		await process_frame
	elif _fast_ticks > 0 or _select_room or _collapse_guide or _new_game:
		if scene.world == null:
			scene.start_new_game(not _new_game)
	if _fast_ticks > 0 and _page in ["game", "pause-settings", "load-in-pause"]:
		scene.paused = true
		scene._accum = 0.0
		for i in range(_fast_ticks):
			scene.world.step_tick()
		scene._refresh_hud()
	if _select_room:
		for b in scene.world.buildings:
			if b.kind == "xiulian":
				scene.selected = b
				break
		if scene.selected != null:
			scene.view.selected = scene.selected
			scene.set_process(false)
			scene._refresh_hud()
	if _collapse_guide:
		scene.set_process(false)
		if not scene.hud.is_guide_collapsed():
			scene.hud.toggle_guide()
		scene._refresh_hud()
	if scene.camera != null and (_has_cam or _zoom_override > 0.0):
		if _has_cam:
			scene.camera.position = _cam_pos
		if _zoom_override > 0.0:
			var z: float = clampf(_zoom_override, 1.0, 3.0)
			scene.camera.zoom = Vector2(z, z)
		scene._clamp_camera()
	if _freeze:
		scene._refresh_hud()
		scene.set_process(false)
	if _page == "settings-bottom" or _page == "settings-art" or _page == "slots-load-bottom":
		var scroll_target: Control = scene.settings_panel if _page == "settings-bottom" else scene.save_slots_panel
		if _page == "settings-art":
			scroll_target = scene.settings_panel
		var sc: ScrollContainer = _first_scroll(scroll_target)
		if sc != null:
			await process_frame
			if _page == "settings-art":
				# 让窗口、美术包与界面缩放三组设置同时出现在取景范围内。
				sc.scroll_vertical = 300
			else:
				sc.scroll_vertical = 100000
	for i in range(_target_frames):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		push_error("capture_main: root texture is null")
		quit(3)
		return
	DirAccess.make_dir_recursive_absolute(_out_path.get_base_dir())
	var err: int = img.save_png(_out_path)
	if err != OK:
		push_error("capture_main: save_png failed (%d) for %s" % [err, _out_path])
		quit(4)
		return
	print("CAPTURE_OK ", _out_path, " size=", img.get_size())
	quit(0)
