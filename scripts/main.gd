extends Node
## 入口编排：主菜单 / 设置 / 暂停 / 美术致命错误页 → 输入 → SimWorld → 渲染 / HUD。
## 流程守卫：只有 PLAYING 且设置未打开时，地图才响应悬停/点击/拖动/平移；其余界面都有不透明遮罩。
## 美术包从 art/ 下发现（需通过完整校验），基础设置里切换；默认墨青灵脉（art/inkvein_v1/）。
## 启动失败停在错误页，F9 重试；游戏内切换/F9 失败保留旧画面，绝不退回程序化外观。

const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")
const ProductionAdvisor := preload("res://scripts/sim/production_advisor.gd")
const WorldScript := preload("res://scripts/sim/sim_world.gd")
const ViewScript := preload("res://scripts/render/game_view.gd")
const ArtLibrary := preload("res://scripts/render/art_library.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const SettingsStoreScript := preload("res://scripts/app/settings_store.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")
const MainMenuScene := preload("res://scenes/ui/main_menu.tscn")
const PauseMenuScene := preload("res://scenes/ui/pause_menu.tscn")
const SettingsPanelScene := preload("res://scenes/ui/settings_panel.tscn")
const SaveSlotsPanelScene := preload("res://scenes/ui/save_slots_panel.tscn")
const ArtErrorScreenScene := preload("res://scenes/ui/art_error_screen.tscn")
const UITheme := preload("res://scripts/ui/ui_theme.gd")

enum Flow { MENU, PLAYING, PAUSED, ART_ERROR }
const UI_LAYER := 30
## 拆除模式下按住左键超过该时长（秒）即进入框选；提前松手则只拆单个格。
const DEMOLISH_HOLD_TIME := 0.35

var world = null
var view = null
var hud = null
var art = null
var camera: Camera2D = null
## 测试可注入临时素材根目录；正常运行时读取项目内 art/，默认包为 <art_base_dir>/inkvein_v1。
var art_base_dir: String = "res://art"
## 测试可注入独立设置文件路径，避免污染真实 user://settings.json；留空使用默认路径。
var settings_path_override: String = ""
var settings_store: RefCounted = null
## 测试可注入独立存档目录；正常运行时使用 user://saves。
var save_dir_override: String = ""
## 测试/调试可注入候选目录；为空时使用 SaveSystem.default_save_dirs()。
var save_dir_candidates: Array = []
var active_save_dir: String = ""
var _save_using_fallback: bool = false
## 测试 seam：非空时用该 Callable 代替真实 get_tree().quit()，避免自动化测试结束进程。
var quit_sink: Callable = Callable()

var main_menu: Control = null
var pause_menu: Control = null
var settings_panel: Control = null
var save_slots_panel: Control = null
var art_error_screen: Control = null
var ui_layer: CanvasLayer = null
var flow: int = Flow.MENU
var _settings_context: int = Flow.MENU
var _settings_open: bool = false
var _save_panel_context: int = Flow.MENU
## 自动存档计时（真实秒）：仅在 PLAYING 且未打开设置时累计；默认阈值来自设置（5 分钟，最低 1 分钟）。
var _autosave_elapsed: float = 0.0
var autosave_count: int = 0
var last_save_error: String = ""
var last_save_err_code: int = 0
## 最近一次存档失败的完整细节（路径、错误码），只用于日志/诊断；界面只给可读结论。
var last_save_error_detail: String = ""
## 窗口关闭保存失败后，第一次拦截留在游戏内提示；第二次允许强制退出。
var _close_quit_warned: bool = false
var _quitting: bool = false
## 描述鼠标当前状态：拆除模式（退格开关）、框选起点/当前格。
var _demolish_mode: bool = false
var _demolish_selecting: bool = false
var _demolish_press_active: bool = false
var _demolish_hold_elapsed: float = 0.0
var _demolish_start_tile: Vector2i = Vector2i(-1, -1)
var _demolish_current_tile: Vector2i = Vector2i(-1, -1)
## 发现到的有效美术包（ArtLibrary.discover_packs 结果）。
var _available_art_packs: Array = []
var _active_art_pack: String = ""
## 所有菜单（含主菜单/暂停/设置/存档/美术错误页）缩放的外层容器；HUD 自行缩放。
var _ui_scale_root: Control = null
## 防止美术切换失败回滚设置值时，changed 信号递归重入。
var _applying_art_pack: bool = false

var tool_id: String = ""
var transplant_kind: String = ""
var selected = null
var paused: bool = false
var speed: int = 1
var _accum: float = 0.0
var _overview_active: bool = false
var _overview_return_zoom: float = 1.0
var _overview_return_position: Vector2 = Vector2.ZERO

var _dragging_belt: bool = false
var _drag_prev_tile: Vector2i = Vector2i(-1, -1)
var _last_placed_belt_tile: Vector2i = Vector2i(-1, -1)
var belt_shape: String = "straight"
var belt_dir: Vector2i = Vector2i.RIGHT
var _belt_drag_entry_dir: Vector2i = Vector2i.LEFT
var _belt_drag_anchor_pending: bool = false
var _hover_tile: Vector2i = Vector2i(-1, -1)
var _pan_dragging: bool = false
var _pan_last_mouse: Vector2 = Vector2.ZERO
var _started: bool = false
var _locale_cache: String = ""
var _unlocked_site: bool = false


func _ready() -> void:
	_locale_cache = Loc.get_locale()
	get_window().title = Loc.t("game.title")

	if settings_path_override != "":
		settings_store = SettingsStoreScript.new(settings_path_override)
	else:
		settings_store = SettingsStoreScript.new()
	settings_store.changed.connect(_on_setting_changed)
	_resolve_save_location()
	get_tree().auto_accept_quit = false
	if not _is_headless():
		_apply_window_settings()
		_apply_vsync_setting()

	# 菜单与错误页不持有世界：只有点「开始新局」/ --demo 才创建并注入渲染层。
	# 避免菜单背后存在一个“看得见却摸不到”的旧世界，返回主菜单时一并释放。
	world = null
	_available_art_packs = ArtLibrary.discover_packs(art_base_dir)
	_active_art_pack = _resolve_initial_art_pack()
	art = ArtLibrary.new(art_base_dir, false)
	art.load_pack(_art_pack_dir(_active_art_pack))
	view = ViewScript.new()
	view.world = world
	view.art = art
	view.visible = false
	add_child(view)

	camera = Camera2D.new()
	camera.name = "Camera2D"
	view.add_child(camera)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(Defs.MAP_SIZE.x * Defs.TILE)
	camera.limit_bottom = int(Defs.MAP_SIZE.y * Defs.TILE)
	camera.position = Defs.CAMERA_HOME * Defs.TILE
	camera.zoom = Vector2(1.0, 1.0)
	camera.make_current()

	hud = HudScript.new()
	add_child(hud)
	hud.tool_selected.connect(_on_hud_tool_selected)
	hud.belt_shape_selected.connect(_on_hud_belt_shape_selected)
	hud.speed_selected.connect(_on_hud_speed_selected)
	hud.skip_requested.connect(_skip_breakthroughs)
	hud.assign_requested.connect(_on_hud_assign)
	hud.unassign_requested.connect(_on_hud_unassign)
	hud.recipe_requested.connect(_on_hud_recipe)
	hud.station_requested.connect(_on_hud_station)
	hud.rotation_requested.connect(_on_hud_rotation)
	hud.ring_return_requested.connect(_on_hud_ring_return)
	hud.wild_field_action_requested.connect(_on_hud_wild_field_action)
	hud.transplant_resume_requested.connect(_on_hud_transplant_resume)
	hud.card_acknowledged.connect(_on_card_acknowledged)
	hud.overview_requested.connect(_toggle_overview)
	hud.overview_exit_requested.connect(_on_overview_exit_requested)
	hud.visible = false

	_build_menus()
	_apply_ui_scale()
	if not get_viewport().size_changed.is_connected(_apply_ui_scale):
		get_viewport().size_changed.connect(_apply_ui_scale)

	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--demo"):
		if art.is_ready():
			start_new_game(true)
		else:
			_enter_art_error()
	elif art.is_ready():
		_enter_main_menu()
	else:
		_enter_art_error()
	_started = true
	if not art.is_ready():
		push_warning("ArtLibrary: %s" % art.last_error)
	for issue in art.issues:
		push_warning("ArtLibrary: %s" % issue)


# ---------------------------------------------------------------------
# 设置：应用与持久化（由 SettingsStore 统一落盘）
# ---------------------------------------------------------------------
func _build_menus() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "MenuLayer"
	ui_layer.layer = UI_LAYER
	add_child(ui_layer)
	_ui_scale_root = Control.new()
	_ui_scale_root.name = "UiScaleRoot"
	_ui_scale_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(_ui_scale_root)

	main_menu = MainMenuScene.instantiate()
	_ui_scale_root.add_child(main_menu)
	main_menu.start_requested.connect(_on_menu_start)
	main_menu.continue_requested.connect(_continue_from_auto)
	main_menu.load_requested.connect(_open_save_panel_load_menu)
	main_menu.settings_requested.connect(_open_settings_from_menu)
	main_menu.quit_requested.connect(_quit_game)

	pause_menu = PauseMenuScene.instantiate()
	_ui_scale_root.add_child(pause_menu)
	pause_menu.resume_requested.connect(_resume_from_pause)
	pause_menu.save_requested.connect(_open_save_panel_save)
	pause_menu.load_requested.connect(_open_save_panel_load_pause)
	pause_menu.settings_requested.connect(_open_settings_from_pause)
	pause_menu.main_menu_requested.connect(_on_confirm_return_to_menu)
	pause_menu.quit_requested.connect(_quit_game)
	pause_menu.force_exit_confirmed.connect(_on_force_exit_confirmed)
	pause_menu.confirm_cancelled.connect(_on_pause_confirm_cancelled)

	settings_panel = SettingsPanelScene.instantiate()
	settings_panel.bind(settings_store)
	_ui_scale_root.add_child(settings_panel)
	settings_panel.closed.connect(_on_settings_closed)
	settings_panel.visible = false

	save_slots_panel = SaveSlotsPanelScene.instantiate()
	save_slots_panel.set_save_location(_save_dir(), _is_fallback_save_dir())
	_ui_scale_root.add_child(save_slots_panel)
	save_slots_panel.closed.connect(_on_save_panel_closed)
	save_slots_panel.load_requested.connect(_on_save_panel_load_requested)
	save_slots_panel.save_requested.connect(_on_save_panel_save_requested)
	save_slots_panel.visible = false

	art_error_screen = ArtErrorScreenScene.instantiate()
	_ui_scale_root.add_child(art_error_screen)
	art_error_screen.retry_requested.connect(_retry_art_load)
	art_error_screen.quit_requested.connect(_quit_game)
	art_error_screen.visible = false
	main_menu.visible = false
	pause_menu.visible = false
	_refresh_art_pack_choices()


# ---------------------------------------------------------------------
# 美术包选择 & 界面缩放
# ---------------------------------------------------------------------
func _art_pack_dir(pack_id: String) -> String:
	return str(art_base_dir).trim_suffix("/") + "/" + pack_id


func _find_art_pack(pack_id: String) -> Dictionary:
	for info in _available_art_packs:
		if str(info.get("id", "")) == pack_id:
			return info
	return {}


## 启动时：存的值若仍是有效包则沿用；否则退回默认墨青，再退到首个有效包；都无则保留默认 id 让错误页显示。
func _resolve_initial_art_pack() -> String:
	var wanted: String = settings_store.art_pack_id() if settings_store != null else SettingsStoreScript.DEFAULT_ART_PACK
	if not _find_art_pack(wanted).is_empty():
		return wanted
	var fallback: String = SettingsStoreScript.DEFAULT_ART_PACK
	if not _find_art_pack(fallback).is_empty():
		fallback = str(_find_art_pack(fallback)["id"])
	elif not _available_art_packs.is_empty():
		fallback = str(_available_art_packs[0]["id"])
	if settings_store != null and wanted != fallback:
		# 只在值变化时持久化；此时 art 尚未创建，_on_setting_changed 会忽略切换动作。
		settings_store.set_value("display.art_pack", fallback)
	return fallback


func _refresh_art_pack_choices() -> void:
	if settings_panel == null:
		return
	_available_art_packs = ArtLibrary.discover_packs(art_base_dir)
	settings_panel.set_art_packs(_available_art_packs)
	# 若当前存值不在列表（例如目录被移走），面板仍要能显示当前选择；补一个仅展示项。
	var wanted: String = settings_store.art_pack_id() if settings_store != null else _active_art_pack
	if _find_art_pack(wanted).is_empty() and wanted != "":
		var merged: Array = _available_art_packs.duplicate()
		merged.append({"id": wanted, "name": wanted, "path": "", "dir": wanted})
		settings_panel.set_art_packs(merged)


## 设置中选择美术包：成功才切换并保留；失败回滚设置值且画面/旧资源不动。
func _on_art_pack_setting_changed(pack_id: String) -> void:
	if art == null or not _started or flow == Flow.ART_ERROR or not art.is_ready():
		return
	if _applying_art_pack:
		return
	_applying_art_pack = true
	_refresh_art_pack_choices()
	if pack_id == _active_art_pack and art.is_ready():
		if settings_panel != null:
			settings_panel.set_status(Loc.t("settings.art_pack.current"), UITheme.COL_TEXT_DIM)
		_applying_art_pack = false
		return
	var info: Dictionary = _find_art_pack(pack_id)
	var switched: bool = false
	if not info.is_empty():
		switched = art.switch_pack(str(info["path"]))
	if switched and art.is_ready():
		_active_art_pack = pack_id
		_close_quit_warned = false
		if view != null:
			view.refresh_art()
		if settings_panel != null:
			settings_panel.set_status(Loc.tf("settings.art_pack.switched", [str(info.get("name", pack_id))]), UITheme.COL_GOLD)
	else:
		var detail: String = art.last_error if art.last_error != "" else "pack:load_failed"
		push_warning("ArtLibrary: switch failed (%s): %s" % [pack_id, detail])
		if settings_store != null and settings_store.art_pack_id() != _active_art_pack:
			# persist=false：不要因为一次失败切换把损坏偏好写入磁盘；内存值恢复为正在使用的包。
			settings_store.set_value("display.art_pack", _active_art_pack, false)
		if settings_panel != null:
			settings_panel.set_status(Loc.tf("settings.art_pack.failed", [pack_id]), UITheme.COL_DANGER)
	_applying_art_pack = false


func _apply_ui_scale() -> void:
	var factor: float = settings_store.ui_scale_factor() if settings_store != null else 1.0
	if _ui_scale_root != null:
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		_ui_scale_root.anchor_left = 0.0
		_ui_scale_root.anchor_top = 0.0
		_ui_scale_root.anchor_right = 0.0
		_ui_scale_root.anchor_bottom = 0.0
		_ui_scale_root.position = Vector2.ZERO
		_ui_scale_root.scale = Vector2(factor, factor)
		_ui_scale_root.size = vp_size / factor
	if hud != null:
		hud.set_ui_scale(factor)
	_sync_zoom_to_viewport()


# ---------------------------------------------------------------------
# 存档 / 自动存档：SaveSystem 负责磁盘与校验，main 只做节奏与流程切换
# ---------------------------------------------------------------------
func _save_dir() -> String:
	if save_dir_override != "":
		return save_dir_override
	if active_save_dir != "":
		return active_save_dir
	return SaveSystem.DEFAULT_DIR


## 启动时选定可写的存档目录：首个“可写且已有有效档”的候选优先，其次首个可写候选；
## 都不可写则记录主路径，后续每次写入都会显式失败并带错误码提示玩家。
func _resolve_save_location() -> void:
	if save_dir_override != "":
		active_save_dir = save_dir_override
		_save_using_fallback = false
		return
	var candidates: Array = save_dir_candidates.duplicate() if not save_dir_candidates.is_empty() else SaveSystem.default_save_dirs()
	var resolved: Dictionary = SaveSystem.resolve_dir(candidates)
	active_save_dir = str(resolved.get("dir", SaveSystem.DEFAULT_DIR))
	_save_using_fallback = bool(resolved.get("using_fallback", false))
	if not bool(resolved.get("ok", false)):
		push_warning("SaveSystem: no writable save directory (%s); writes will fail with explicit error codes" % str(resolved.get("diagnostics", [])))


func _is_fallback_save_dir() -> bool:
	if save_dir_override != "":
		return false
	return _save_using_fallback


func _refresh_save_panel_location() -> void:
	if save_slots_panel != null:
		save_slots_panel.set_save_location(_save_dir(), _is_fallback_save_dir())


func _refresh_main_menu_slots() -> void:
	if main_menu == null:
		return
	var infos: Array = SaveSystem.list_slots(_save_dir())
	var has_auto: bool = false
	var has_any: bool = false
	for info in infos:
		if bool(info.get("exists", false)):
			has_any = true
		if str(info["slot"]) == SaveSystem.AUTO_SLOT and SaveSystem.slot_status(info) == "ok":
			has_auto = true
	main_menu.set_slots_available(has_auto, has_any)


## 自动存档节拍（真实秒，独立于模拟速度）。默认阈值来自设置（5 分钟），设置可选 1/2/5/10 分钟。
func _tick_autosave(delta: float) -> void:
	if flow != Flow.PLAYING or _settings_open or world == null or settings_store == null:
		return
	if delta <= 0.0:
		return
	_autosave_elapsed += delta
	var threshold: float = settings_store.autosave_seconds()
	if _autosave_elapsed + 0.0001 < threshold:
		return
	_autosave_elapsed = 0.0
	if _write_auto_save("timer"):
		autosave_count += 1
		if hud != null and hud.visible:
			hud.show_toast(Loc.t("toast.auto_saved"))


## 统一的失败记账：保留错误码 + 可读日志细节，不把磁盘异常静默吞掉。
func _record_save_failure(res: Dictionary, reason: String, fallback: String = "save:write_failed") -> void:
	last_save_error = str(res.get("error", fallback))
	var target: String = str(res.get("path", ""))
	if target != "" and (target.begins_with("user://") or target.begins_with("res://")):
		target = ProjectSettings.globalize_path(target)
	var err_code: int = int(res.get("err_code", 0))
	last_save_err_code = err_code
	last_save_error_detail = "%s (%s, err=%d)" % [reason, target, err_code]
	push_warning("SaveSystem: %s failed: %s" % [reason, last_save_error_detail])


func _clear_save_error() -> void:
	last_save_error = ""
	last_save_error_detail = ""
	last_save_err_code = 0


func _save_failed_text() -> String:
	if last_save_err_code > 0:
		return Loc.tf("toast.save_failed_detail", [last_save_err_code])
	return Loc.t("toast.save_failed")


func _manual_save_failed_text() -> String:
	if last_save_err_code > 0:
		return Loc.tf("save.panel.save_failed_detail", [last_save_err_code])
	return Loc.t("save.panel.save_failed")


## 存档失败反馈：按当前可见界面选一个能看见的地方显示，绝不只写日志。
func _notify_save_failure() -> void:
	var msg: String = _save_failed_text()
	if save_slots_panel != null and save_slots_panel.visible:
		save_slots_panel.set_status_message(msg, UITheme.COL_DANGER)
	elif settings_panel != null and settings_panel.visible:
		settings_panel.set_status(msg, UITheme.COL_DANGER)
	elif pause_menu != null and pause_menu.visible:
		pause_menu.set_notice(msg)
	elif hud != null and hud.visible:
		hud.show_toast(msg)


func _reset_interaction_state() -> void:
	tool_id = ""
	transplant_kind = ""
	selected = null
	_dragging_belt = false
	_belt_drag_anchor_pending = false
	_drag_prev_tile = Vector2i(-1, -1)
	_last_placed_belt_tile = Vector2i(-1, -1)
	_hover_tile = Vector2i(-1, -1)
	_pan_dragging = false
	_demolish_mode = false
	_demolish_selecting = false
	_demolish_press_active = false
	_demolish_hold_elapsed = 0.0
	_demolish_start_tile = Vector2i(-1, -1)
	_demolish_current_tile = Vector2i(-1, -1)
	_overview_active = false
	if hud != null:
		hud.set_overview_active(false)
	if view != null:
		view.tool_id = ""
		view.transplant_kind = ""
		view.hover_tile = Vector2i(-1, -1)
		view.selected = null
		view.demolish_mode = false
		view.demolish_box = Rect2i()
	if hud != null:
		hud.reset_transient_state()


## 自动存档仅在定时、返回主菜单和退出游戏时触发；打开暂停菜单或设置不写盘。notify_ui=false 时由调用方在自己的界面展示失败。
func _write_auto_save(reason: String, notify_ui: bool = true) -> bool:
	if world == null or flow == Flow.MENU or flow == Flow.ART_ERROR:
		return false
	var res: Dictionary = SaveSystem.save_world(_save_dir(), SaveSystem.AUTO_SLOT, world)
	if bool(res.get("ok", false)):
		_clear_save_error()
		_close_quit_warned = false
		return true
	_record_save_failure(res, reason)
	if notify_ui:
		_notify_save_failure()
	return false


## 加载槽位；只允许从主菜单或暂停菜单调用。坏档/不兼容版本返回 false 且不动当前世界。
func load_game_slot(slot: String) -> bool:
	if flow != Flow.MENU and flow != Flow.PAUSED:
		return false
	if art == null or not art.is_ready():
		last_save_error = "save:art_not_ready"
		return false
	var res: Dictionary = SaveSystem.load_world(_save_dir(), slot)
	if not bool(res.get("ok", false)):
		last_save_error = str(res.get("error", "save:corrupt"))
		last_save_error_detail = "load (%s): %s" % [slot, last_save_error]
		return false
	_clear_save_error()
	_apply_loaded_world(res)
	return true


## 把已校验的存档世界注入运行时；清空工具/拖拽/特效等临时状态，回到 PLAYING。
func _apply_loaded_world(res: Dictionary) -> void:
	_hide_all_menus()
	_settings_open = false
	world = res["world"]
	view.world = world
	view.art = art
	view.visible = true
	hud.visible = true
	_reset_interaction_state()
	speed = 1
	paused = false
	_accum = 0.0
	reset_view()
	_unlocked_site = world.sect_first_breakthrough_done
	view.refresh_art()
	view.reset_camera_state()
	_drain_events()
	_autosave_elapsed = 0.0
	_close_quit_warned = false
	_clear_save_error()
	flow = Flow.PLAYING
	_refresh_hud()
	if int(world.pending_wendao_refund) > 0:
		hud.show_toast(Loc.tf("toast.wendao_refund_waiting", [int(world.pending_wendao_refund)]))


func _continue_from_auto() -> void:
	if flow != Flow.MENU:
		return
	if not load_game_slot(SaveSystem.AUTO_SLOT):
		_refresh_main_menu_slots()
		main_menu.refresh_texts()
		main_menu.focus_default()


## 手动写到指定手动槽位（只接受 manual_1..3）；自动槽不能手动写。
func save_manual_slot(slot: String) -> bool:
	if world == null or flow == Flow.MENU or flow == Flow.ART_ERROR:
		return false
	if SaveSystem.slot_kind(slot) != "manual":
		return false
	var res: Dictionary = SaveSystem.save_world(_save_dir(), slot, world)
	if bool(res.get("ok", false)):
		_clear_save_error()
		_close_quit_warned = false
		return true
	_record_save_failure(res, "manual")
	return false


func _open_save_panel_load_menu() -> void:
	if flow != Flow.MENU:
		return
	_save_panel_context = Flow.MENU
	main_menu.visible = false
	_refresh_save_panel_location()
	save_slots_panel.open_mode("load")
	save_slots_panel.visible = true
	save_slots_panel.focus_default()


func _open_save_panel_load_pause() -> void:
	if flow != Flow.PAUSED or world == null:
		return
	_save_panel_context = Flow.PAUSED
	pause_menu.visible = false
	_refresh_save_panel_location()
	save_slots_panel.open_mode("load")
	save_slots_panel.visible = true
	save_slots_panel.focus_default()


func _open_save_panel_save() -> void:
	if flow != Flow.PAUSED or world == null:
		return
	_save_panel_context = Flow.PAUSED
	pause_menu.visible = false
	_refresh_save_panel_location()
	save_slots_panel.open_mode("save")
	save_slots_panel.visible = true
	save_slots_panel.focus_default()


func _on_save_panel_closed() -> void:
	if save_slots_panel == null or not save_slots_panel.visible:
		return
	save_slots_panel.visible = false
	if _save_panel_context == Flow.MENU:
		flow = Flow.MENU
		main_menu.visible = true
		_refresh_main_menu_slots()
		main_menu.refresh_texts()
		main_menu.focus_default()
	else:
		flow = Flow.PAUSED
		pause_menu.reset_confirm()
		pause_menu.refresh_texts()
		pause_menu.visible = true
		pause_menu.focus_default()


func _on_save_panel_save_requested(slot: String) -> void:
	if flow != Flow.PAUSED or world == null:
		return
	if save_manual_slot(slot):
		save_slots_panel.refresh_list()
		save_slots_panel.set_status_message(Loc.t("save.panel.saved"), UITheme.COL_GOLD)
	else:
		save_slots_panel.set_status_message(_manual_save_failed_text(), UITheme.COL_DANGER)


func _on_save_panel_load_requested(slot: String) -> void:
	if _save_panel_context == Flow.MENU and flow != Flow.MENU:
		return
	if _save_panel_context == Flow.PAUSED and flow != Flow.PAUSED:
		return
	if load_game_slot(slot):
		return
	save_slots_panel.refresh_list()
	save_slots_panel.set_status_message(Loc.t("save.panel.load_failed"), UITheme.COL_DANGER)


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func _apply_all_settings() -> void:
	if settings_store == null:
		return
	if not _is_headless():
		_apply_window_settings()
		_apply_vsync_setting()


func _on_setting_changed(key: String, value: Variant) -> void:
	if key == "display.art_pack":
		_on_art_pack_setting_changed(str(value))
	elif key == "display.ui_scale":
		_apply_ui_scale()
	elif key.begins_with("display.") and not _is_headless():
		if key == "display.vsync":
			_apply_vsync_setting()
		elif key == "display.window_mode" or key == "display.window_size":
			_apply_window_settings()
	if key == "save.autosave_interval" and settings_store != null:
		# 频率调低后不要清空已累计时间，让下一次检查立刻按新阈值触发。
		_autosave_elapsed = minf(_autosave_elapsed, settings_store.autosave_seconds())


func _apply_vsync_setting() -> void:
	if _is_headless() or settings_store == null:
		return
	var mode: int = DisplayServer.VSYNC_ENABLED if settings_store.get_bool("display.vsync") else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(mode)


## 纯函数：解析“自动/1920x1080/1600x900/1280x720”并套用屏幕可用区域限制。auto 填满可用区。
static func resolve_window_size(size_value: String, usable: Vector2i) -> Vector2i:
	var has_usable: bool = usable.x > 0 and usable.y > 0
	var wanted: Vector2i
	if size_value == "auto":
		wanted = usable if has_usable else Vector2i(1920, 1080)
	else:
		wanted = SettingsStoreScript.parse_window_size(size_value)
		if has_usable:
			wanted = Vector2i(mini(wanted.x, usable.x), mini(wanted.y, usable.y))
	return Vector2i(maxi(wanted.x, 320), maxi(wanted.y, 180))


## 立即应用窗口模式/窗口尺寸。全屏使用无边框全屏（MODE_FULLSCREEN），不套用窗口尺寸；
## 窗口模式按档位设置大小并在当前屏幕可用区内居中，绝不超过可用区。
func _apply_window_settings() -> void:
	if _is_headless():
		return
	var win := get_window()
	if win == null:
		return
	var mode_value: String = settings_store.get_string("display.window_mode")
	if mode_value == "fullscreen":
		if win.mode != Window.MODE_FULLSCREEN and win.mode != Window.MODE_EXCLUSIVE_FULLSCREEN:
			win.mode = Window.MODE_FULLSCREEN
		return
	if win.mode != Window.MODE_WINDOWED:
		win.mode = Window.MODE_WINDOWED
	var usable_rect: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
	var wanted: Vector2i = resolve_window_size(settings_store.get_string("display.window_size"), usable_rect.size)
	win.size = wanted
	if usable_rect.size.x > 0 and usable_rect.size.y > 0:
		win.position = usable_rect.position + (usable_rect.size - wanted) / 2


# ---------------------------------------------------------------------
# 流程：主菜单 / 游戏 / 暂停 / 设置 / 美术错误页
# ---------------------------------------------------------------------
func _hide_gameplay() -> void:
	if hud != null:
		hud.visible = false
	if view != null:
		view.visible = false
		view.tool_id = ""
		view.transplant_kind = ""
		view.hover_tile = Vector2i(-1, -1)
		view.demolish_mode = false
		view.demolish_box = Rect2i()
	_dragging_belt = false
	_belt_drag_anchor_pending = false
	_drag_prev_tile = Vector2i(-1, -1)
	_hover_tile = Vector2i(-1, -1)
	_pan_dragging = false
	_demolish_selecting = false


func _hide_all_menus() -> void:
	for menu in [main_menu, pause_menu, settings_panel, save_slots_panel, art_error_screen]:
		if menu != null:
			menu.visible = false


func _enter_main_menu() -> void:
	flow = Flow.MENU
	_settings_open = false
	_hide_gameplay()
	_hide_all_menus()
	_reset_interaction_state()
	world = null
	view.world = null
	_unlocked_site = false
	paused = false
	_accum = 0.0
	_autosave_elapsed = 0.0
	_close_quit_warned = false
	_quitting = false
	main_menu.visible = true
	_refresh_main_menu_slots()
	main_menu.refresh_texts()
	main_menu.focus_default()


func _enter_art_error() -> void:
	flow = Flow.ART_ERROR
	_settings_open = false
	_hide_gameplay()
	_hide_all_menus()
	_reset_interaction_state()
	world = null
	view.world = null
	_close_quit_warned = false
	var code: String = "pack:unknown_failure"
	var issues: Array = []
	if art != null:
		code = art.last_error if art.last_error != "" else "pack:unknown_failure"
		issues = art.issues.duplicate()
	art_error_screen.set_error(code, issues)
	art_error_screen.refresh_texts()
	art_error_screen.visible = true
	art_error_screen.focus_default()


func _on_menu_start() -> void:
	start_new_game(false)


## 开始新局：清掉旧自动档（避免主菜单“继续”加载到旧局），重置世界、相机、工具与速度，进入 PLAYING。
func start_new_game(demo: bool = false) -> bool:
	if art == null or not art.is_ready():
		_enter_art_error()
		return false
	SaveSystem.delete_slot(_save_dir(), SaveSystem.AUTO_SLOT)
	flow = Flow.PLAYING
	_settings_open = false
	_hide_all_menus()
	world = WorldScript.new()
	view.world = world
	view.art = art
	view.visible = true
	hud.visible = true
	_reset_interaction_state()
	belt_shape = "straight"
	belt_dir = Vector2i.RIGHT
	speed = 1
	paused = false
	_accum = 0.0
	reset_view()
	_unlocked_site = false
	_autosave_elapsed = 0.0
	autosave_count = 0
	_close_quit_warned = false
	_clear_save_error()
	view.refresh_art()
	view.reset_camera_state()
	if demo:
		_setup_demo()
	_refresh_hud()
	return true


## --demo 启动参数：以三倍速直接进入新局，方便快速观察山谷与野生灵田的自然产出。
func _setup_demo() -> void:
	speed = 3
	paused = false
	_accum = 0.0
	_refresh_hud()


func _open_pause_menu() -> void:
	if flow != Flow.PLAYING or _settings_open:
		return
	_cancel_mouse_mode()
	flow = Flow.PAUSED
	_hide_gameplay()
	_hide_all_menus()
	pause_menu.reset_confirm()
	pause_menu.refresh_texts()
	pause_menu.visible = true
	pause_menu.set_notice("")
	pause_menu.focus_default()


func _resume_from_pause() -> void:
	if flow != Flow.PAUSED or _settings_open:
		return
	pause_menu.reset_confirm()
	pause_menu.set_notice("")
	pause_menu.visible = false
	flow = Flow.PLAYING
	hud.visible = true
	view.visible = true
	_hover_tile = Vector2i(-1, -1)
	view.hover_tile = Vector2i(-1, -1)
	_refresh_hud()


func _open_settings_from_menu() -> void:
	if flow != Flow.MENU:
		return
	_settings_context = Flow.MENU
	_settings_open = true
	main_menu.visible = false
	_refresh_art_pack_choices()
	settings_panel.reset_status()
	settings_panel.refresh_texts()
	settings_panel.visible = true
	settings_panel.focus_default()


func _open_settings_from_pause() -> void:
	if flow != Flow.PAUSED:
		return
	_settings_context = Flow.PAUSED
	_settings_open = true
	pause_menu.visible = false
	_refresh_art_pack_choices()
	settings_panel.reset_status()
	settings_panel.refresh_texts()
	settings_panel.visible = true
	settings_panel.focus_default()


func _on_settings_closed() -> void:
	if not _settings_open:
		return
	_settings_open = false
	settings_panel.visible = false
	settings_panel.reset_status()
	if _settings_context == Flow.MENU:
		_enter_main_menu()
	else:
		# 从暂停菜单进入设置：返回时仍停在暂停菜单，世界保持冻结。
		flow = Flow.PAUSED
		pause_menu.reset_confirm()
		pause_menu.refresh_texts()
		pause_menu.visible = true
		pause_menu.focus_default()


func _on_confirm_return_to_menu() -> void:
	pause_menu.reset_confirm()
	if not _write_auto_save("return_menu", false):
		_show_force_exit_confirm("menu")
		return
	pause_menu.visible = false
	_enter_main_menu()


## 保存失败后的二次确认：在暂停菜单内明确提示错误码，让玩家决定取消重试或“不保存退出/返回”。
func _show_force_exit_confirm(kind: String) -> void:
	if pause_menu != null and flow == Flow.PAUSED and pause_menu.visible:
		pause_menu.set_notice(_save_failed_text())
		pause_menu.ask_force_confirm(kind, last_save_err_code)
	else:
		_notify_save_failure()


func _finish_quit() -> void:
	_quitting = true
	if quit_sink.is_valid():
		quit_sink.call()
	else:
		get_tree().quit()


func _on_force_exit_confirmed(kind: String) -> void:
	if kind == "menu":
		if flow != Flow.PAUSED:
			return
		if pause_menu != null:
			pause_menu.reset_confirm()
			pause_menu.visible = false
		_enter_main_menu()
	elif kind == "quit":
		_finish_quit()


func _on_pause_confirm_cancelled() -> void:
	# 取消“不保存退出”后，下次关窗重新按“首次失败只警告”处理，避免一取消就被当成二次确认。
	_close_quit_warned = false


func _quit_game() -> void:
	if _quitting:
		return
	if world != null and flow != Flow.MENU and flow != Flow.ART_ERROR:
		if not _write_auto_save("quit", false):
			_show_force_exit_confirm("quit")
			return
	_finish_quit()


## 窗口 X / Alt+F4：Godot 默认直接退出不经过 _quit_game，这里统一拦截。
## 首次保存失败：留在游戏并提示（窗口不关）；用户看到提示后再次关闭才强制退出，避免静默丢档。
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_on_window_close_requested()


func _on_window_close_requested() -> void:
	if _quitting:
		return
	if world != null and flow != Flow.MENU and flow != Flow.ART_ERROR:
		if not _write_auto_save("window_close", false):
			if not _close_quit_warned:
				_close_quit_warned = true
				_show_force_exit_confirm("quit")
				return
	_finish_quit()


## 美术致命页 F9/重试：重新发现有效包并加载偏好包（无效则退回默认/首个）；成功回主菜单，失败留在错误页。
func _retry_art_load() -> bool:
	if art == null or flow != Flow.ART_ERROR:
		return false
	_available_art_packs = ArtLibrary.discover_packs(art_base_dir)
	var wanted: String = _resolve_initial_art_pack()
	if art.load_pack(_art_pack_dir(wanted)):
		_active_art_pack = wanted
		_refresh_art_pack_choices()
		view.refresh_art()
		_enter_main_menu()
		return true
	_enter_art_error()
	return false


# ---------------------------------------------------------------------
# 每帧更新
# ---------------------------------------------------------------------
func _process(delta: float) -> void:
	_sync_locale()
	if flow != Flow.PLAYING or _settings_open:
		return
	_tick_autosave(delta)
	if not paused:
		_accum += delta * float(speed)
		var guard: int = 0
		while _accum >= Defs.TICK and guard < 60:
			world.step_tick()
			_accum -= Defs.TICK
			guard += 1
		if guard >= 60:
			_accum = 0.0
	_drain_events()
	_handle_pan(delta)
	_handle_pan_drag()
	_handle_belt_drag()
	_process_demolish_hold(delta)
	_update_hover()
	_refresh_hud()


func _sync_locale() -> void:
	var loc: String = Loc.get_locale()
	if loc == _locale_cache:
		return
	_locale_cache = loc
	get_window().title = Loc.t("game.title")
	if main_menu != null:
		main_menu.refresh_texts()
	if pause_menu != null:
		pause_menu.refresh_texts()
	if settings_panel != null:
		settings_panel.refresh_texts()
	if save_slots_panel != null and save_slots_panel.visible:
		save_slots_panel.refresh_texts()
	if art_error_screen != null:
		art_error_screen.refresh_texts()


func _drain_events() -> void:
	if world == null:
		return
	var casket_notice: String = ""
	var fog_to_rank: int = -1
	for ev in world.drain_events():
		var t: String = str(ev.get("type", ""))
		if t == "realm_fog_cleared":
			fog_to_rank = int(ev.get("to_rank", -1))
			if view != null:
				view.begin_realm_fog_clear(ev.get("from_rect", []), ev.get("to_rect", []))
		elif t == "breakthrough_settled":
			var d = ev["disciple"]
			var tier: int = int(ev.get("realm_tier", d.realm_tier))
			hud.show_toast(Loc.tf("toast.breakthrough_settled", [world.disciple_name_at(d.index), Defs.realm_name(str(d.realm))]))
			if tier == 1:
				if bool(ev.get("first", false)):
					hud.show_toast(Loc.tf("toast.first_unlock", [world.disciple_name_at(d.index)]))
					_unlocked_site = true
				elif bool(ev.get("became_second", false)):
					hud.show_toast(Loc.t("toast.second_unlock"))
					_unlocked_site = true
			elif tier >= 2:
				var jindan_key: String = "toast.jindan_reached_expanded" if fog_to_rank >= 2 else "toast.jindan_reached"
				hud.show_toast(Loc.tf(jindan_key, [world.disciple_name_at(d.index)]))
		elif t == "wendao_unlocked":
			_unlocked_site = true
		elif t == "wendao_recruited":
			var recruit = ev.get("disciple")
			if recruit != null:
				hud.show_toast(Loc.tf("toast.wendao_recruited", [world.disciple_name_at(int(recruit.index)), world.disciple_root_at(int(recruit.index)), int(ev.get("spent", Defs.WENDAO_RECRUIT_COST))]))
		elif t == "wendao_refund_deposited":
			hud.show_toast(Loc.tf("toast.wendao_refund_deposited", [int(ev.get("amount", 0))]))
		elif t == "disciple_stationed":
			var station_index: int = int(ev.get("disciple", -1))
			if station_index >= 0 and station_index < world.disciples.size():
				var stationed = world.disciples[station_index]
				if stationed.stationed_at != null:
					hud.show_toast(Loc.tf("toast.disciple_stationed", [world.disciple_name_at(station_index), Defs.building_name(str(stationed.stationed_at.kind))]))
		elif t == "disciple_unstationed":
			var leave_index: int = int(ev.get("disciple", -1))
			if leave_index >= 0 and leave_index < world.disciples.size():
				hud.show_toast(Loc.tf("toast.disciple_unstationed", [world.disciple_name_at(leave_index)]))
		elif t == "rotation_assigned":
			var rot_index: int = int(ev.get("disciple", -1))
			if rot_index >= 0 and rot_index < world.disciples.size():
				hud.show_toast(Loc.tf("toast.rotation_assigned", [world.disciple_name_at(rot_index), Defs.realm_name(str(world.disciples[rot_index].realm))]))
		elif t == "casket_crafted":
			hud.show_toast(Loc.tf("toast.casket_crafted", [int(ev.get("amount", 1)), world.casket_count()]))
		elif t == "casket_reward_waiting":
			casket_notice = Loc.tf("toast.casket_reward_waiting", [int(ev.get("amount", 0))])
		elif t == "casket_reward_stored":
			var still_waiting: int = int(ev.get("remaining", 0))
			if still_waiting > 0:
				casket_notice = Loc.tf("toast.casket_reward_stored_partial", [int(ev.get("amount", 0)), world.casket_count(), still_waiting])
			else:
				casket_notice = Loc.tf("toast.casket_reward_stored", [int(ev.get("amount", 0)), world.casket_count()])
		elif t == "danlu_recipe_changed":
			var returned: Dictionary = ev.get("returned", {})
			var recipe_name: String = Defs.recipe_name(str(ev.get("recipe", "")))
			if returned.is_empty():
				hud.show_toast(Loc.tf("toast.danlu_recipe_selected", [recipe_name]))
			else:
				var returned_parts := PackedStringArray()
				for item in returned.keys():
					returned_parts.append("%s×%d" % [Defs.item_name(str(item)), int(returned[item])])
				hud.show_toast(Loc.tf("toast.danlu_recipe_returned", [recipe_name, "、".join(returned_parts), world.storage_ring.used_slots(), world.storage_ring.capacity_slots()]))
		elif t == "ring_item_returned":
			var sent_item: String = str(ev.get("item", ""))
			hud.show_toast(Loc.tf("toast.ring_item_returned", [Defs.item_name(sent_item), Defs.building_name(str(ev.get("kind", ""))), int(ev.get("held", 0)), Defs.INPUT_BUFFER_CAP]))
		elif t == "vein_awake":
			hud.show_toast(Loc.t("toast.vein_awake"))
		elif t == "produced":
			view._spawn_fx("produce", Vector2(ev["building"].origin) * Defs.TILE - Vector2(0, 4), "+%d %s" % [int(ev["amount"]), Defs.item_name(str(ev["item"]))])
		elif t == "vein_absorbed":
			view._spawn_fx("produce", Vector2(ev["origin"]) * Defs.TILE - Vector2(0, 4), Loc.tf("toast.vein_absorbed", [int(ev["progress"]), Defs.VEIN_GOAL]))
	if casket_notice != "":
		hud.show_toast(casket_notice)


func _on_card_acknowledged(card_id: String) -> void:
	if world == null:
		return
	if world.acknowledge_card(card_id):
		_refresh_hud()


func _refresh_hud() -> void:
	if world == null or hud == null:
		return
	if selected != null and not world.buildings.has(selected):
		selected = null
	_sync_locale()
	hud.refresh(world, selected, _compute_hint(), tool_id, 0 if paused else speed, transplant_kind, belt_shape, belt_dir)


## 游戏内 F9：墨青包重载到临时实例；失败保留旧画面并提示，不进入错误页、不碰其他美术包。
func _reload_art() -> bool:
	if art == null or hud == null:
		return false
	if art.reload_current():
		view.refresh_art()
		hud.show_toast(Loc.t("toast.art_reloaded"))
		return true
	hud.show_toast(Loc.t("toast.art_reload_failed"))
	push_warning("ArtLibrary: reload failed, keeping current visuals: %s" % art.last_error)
	return false


# ---------------------------------------------------------------------
# 最小下一步提示（掌门手札的提示文本）
# ---------------------------------------------------------------------
func _compute_hint() -> String:
	if world == null:
		return ""
	if transplant_kind != "":
		return Loc.tf("hint.transplant_site", [Defs.building_name(transplant_kind), Defs.TRANSPLANT_PLANT_COST])
	for d in world.disciples:
		if d.phase == "breaking":
			var next_realm: String = str(Defs.cultivation_rule(d.realm_tier).get("next_realm", ""))
			return Loc.tf("hint.breakthrough_active", [world.disciple_name_at(d.index), Defs.realm_name(next_realm)])
	for d in world.disciples:
		if d.waiting_for_pill:
			if d.realm_tier == 0 and not world.sect_first_breakthrough_done:
				return Loc.tf("hint.waiting_first_pill", [world.disciple_name_at(d.index)])
			var rule: Dictionary = Defs.cultivation_rule(d.realm_tier)
			return Loc.tf("hint.waiting_pill", [world.disciple_name_at(d.index), Defs.item_name(str(rule.get("breakthrough_item", "zhuji_dan")))])
	var seen_vein = _focused_spring()
	if seen_vein != null and world.vein_awake:
		return _spring_hint(seen_vein)
	var g: Dictionary = world.current_guide()
	if g.is_empty():
		return Loc.t("hint.done")
	var gid: String = str(g["id"])
	match gid:
		"lingqi":
			return Loc.t("hint.lingqi")
		"lingye":
			return Loc.t("hint.lingye")
		"lingcao":
			return Loc.t("hint.lingcao")
		"juqi_dan":
			return Loc.t("hint.juqi_dan")
		"room":
			return Loc.t("hint.room_empty")
		"cultivation":
			for d in world.disciples:
				if d.assigned_room != null and d.realm_tier == 0:
					if d.phase == "serving":
						return Loc.tf("hint.cultivating", [world.disciple_name_at(d.index), int(d.cultivation), Defs.CULTIVATION_CAP, int(d.buffer_level), Defs.PILL_BUFFER_CAP])
					return Loc.t("hint.room_waiting_cultivation")
			return Loc.t("hint.room_empty")
		"quanyan":
			if world.vein_awake:
				var spring = _spring_building()
				return _spring_hint(spring) if spring != null else Loc.t("hint.done")
			if not world.has_building_kind("julingshi"):
				return Loc.t("hint.quanyan_build")
			return Loc.tf("hint.quanyan_feed", [int(world.vein_progress), Defs.VEIN_GOAL])
		"zhuji_dan":
			return Loc.t("hint.zhuji_dan")
		"second":
			return Loc.t("hint.second")
		"sect":
			return Loc.t("hint.sect")
		"peiyuan_cultivation":
			for d in world.disciples:
				if d.assigned_room != null and d.realm_tier == 1 and d.phase == "serving":
					return Loc.tf("hint.peiyuan_progress", [world.disciple_name_at(d.index), int(d.cultivation), Defs.cultivation_cap(1), int(d.buffer_level), Defs.PILL_BUFFER_CAP])
		"lingpu_built":
			return Loc.t("hint.lingpu_built")
		"casket_crafted":
			if not world.has_building_kind(Defs.TIANGONG_KIND):
				return Loc.t("hint.tiangong_build")
			return Loc.t("hint.casket_crafting")
		"disciple_stationed":
			return Loc.t("hint.disciple_stationed")
		"wendao_recruited":
			if world.wendao_building() == null:
				return Loc.t("hint.wendao_rebuild")
			var days_left: int = int(ceil(world.wendao_days_left()))
			if str(world.wendao_auto_status()) == "roster_exhausted":
				return Loc.t("hint.wendao_exhausted")
			if world.wendao_candidate.is_empty():
				if str(world.wendao_auto_status()) == "awaiting_candidate":
					return Loc.tf("hint.wendao_funded_waiting", [days_left, Defs.WENDAO_RECRUIT_COST])
				return Loc.tf("hint.wendao_no_candidate", [days_left, Defs.WENDAO_RECRUIT_COST])
			var candidate_name: String = world.wendao_candidate_name()
			var candidate_root: String = Defs.root_name(world.wendao_candidate_root())
			var count: int = world.disciple_count_at_tier(0)
			var cap: int = world.disciple_capacity_for_tier(0)
			if count >= cap:
				if int(world.wendao_stones) >= Defs.WENDAO_RECRUIT_COST:
					return Loc.tf("hint.wendao_capacity", [candidate_name, candidate_root, count, cap, int(world.wendao_stones), Defs.WENDAO_RECRUIT_COST])
				return Loc.tf("hint.wendao_capacity_unpaid", [candidate_name, candidate_root, count, cap, int(world.wendao_stones), Defs.WENDAO_RECRUIT_COST])
			return Loc.tf("hint.wendao_candidate", [candidate_name, candidate_root, int(world.wendao_candidate.get("cultivation", 0)), Defs.WENDAO_CULTIVATION_MAX, int(world.wendao_stones), Defs.WENDAO_RECRUIT_COST])
	return Loc.t("guide.%s.desc" % gid)


func _spring_building():
	for b in world.buildings:
		if str(b.kind) == "quanyan":
			return b
	return null


## 选中的建筑优先；未选中时才看悬停格。
func _focused_spring():
	if selected != null and world.buildings.has(selected):
		return selected if str(selected.kind) == "quanyan" else null
	if _hover_tile.x >= 0 and _hover_tile.y >= 0:
		var hovered = world.building_at(_hover_tile)
		if hovered != null and str(hovered.kind) == "quanyan":
			return hovered
	return null


func _spring_hint(b) -> String:
	var def: Dictionary = Defs.BUILDING_KINDS["quanyan"]
	var period: int = Defs.days_to_ticks(float(def["period_days"]))
	var days: int = int(round(float(def["period_days"])))
	var item_id: String = str(def["output"])
	var cap: int = Defs.OUTPUT_BUFFER_CAP
	var have: int = int(b.output_buf.get(item_id, 0))
	var ticks: int = clampi(int(b.progress_ticks), 0, period)
	match str(ProductionAdvisor.diagnose(world, b).get("code", "")):
		"vein_no_outflow":
			return Loc.tf("hint.vein_no_outflow_full" if have >= cap else "hint.vein_no_outflow", [have, cap])
		"vein_output_full":
			return Loc.tf("hint.vein_output_full", [have, cap])
	var pct: int = mini(100, int(100.0 * float(ticks) / float(maxi(1, period))))
	return Loc.tf("hint.vein_producing", [pct, have, cap, days])


func _on_hud_recipe(recipe_id: String) -> void:
	if not is_world_interactive():
		return
	if selected == null or not world.buildings.has(selected) or selected.kind != "danlu":
		return
	if world.set_danlu_recipe(selected, recipe_id):
		_drain_events()
	else:
		var reason: String = world.danlu_recipe_block_reason(selected, recipe_id)
		if reason == "crafting":
			hud.show_toast(Loc.t("toast.danlu_recipe_locked"))
		elif reason == "ring_full":
			hud.show_toast(Loc.t("toast.danlu_recipe_ring_full"))
	_refresh_hud()


func _on_hud_ring_return(item_id: String) -> void:
	if not is_world_interactive():
		return
	if selected == null or not world.buildings.has(selected):
		_refresh_hud()
		return
	if world.return_ring_item(selected, item_id):
		_drain_events()
	_refresh_hud()


func _find_building(kind: String):
	for b in world.buildings:
		if b.kind == kind:
			return b
	return null


# ---------------------------------------------------------------------
# 统一可交互判定：看得见的选项卡才可操作；菜单/遮罩/不可用区域明确隔离
# ---------------------------------------------------------------------
func is_world_interactive() -> bool:
	return flow == Flow.PLAYING and not _settings_open


## 地图格是否可被玩家交互：必须处于游戏中、未被界面遮挡、在地图内且不是地貌障碍。
## 不可建造的暗格会被渲染层明确覆盖并加锁标，不可能出现“显示着却选不了”的灰区。
func can_interact_cell(tile: Vector2i) -> bool:
	return is_world_interactive() and world != null and world.in_bounds(tile) and not world.is_terrain_blocked(tile)


# ---------------------------------------------------------------------
# 玩家输入
# ---------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	_sync_locale()
	if event is InputEventKey:
		_handle_key(event as InputEventKey)
		return
	if not is_world_interactive():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _demolish_mode:
					_handle_demolish_press()
				else:
					_handle_left_click()
				get_viewport().set_input_as_handled()
			elif _demolish_mode and _demolish_press_active:
				_handle_demolish_release()
				get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_handle_right_click()
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if not hud.is_map_wheel_blocked(mb.position):
				_zoom_by(1, _mouse_zoom_anchor())
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if not hud.is_map_wheel_blocked(mb.position):
				_zoom_by(-1, _mouse_zoom_anchor())
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				begin_pan_drag(mb.position)
			else:
				end_pan_drag()
			get_viewport().set_input_as_handled()


func _handle_key(key: InputEventKey) -> void:
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_F9:
		if flow == Flow.ART_ERROR:
			_retry_art_load()
		elif flow == Flow.PLAYING and not _settings_open:
			_reload_art()
		get_viewport().set_input_as_handled()
		return
	if key.keycode == KEY_BACKSPACE:
		if is_world_interactive():
			_toggle_demolish_mode()
			get_viewport().set_input_as_handled()
		return
	if key.keycode == KEY_ESCAPE:
		if save_slots_panel != null and save_slots_panel.visible:
			if not save_slots_panel.cancel_confirmation():
				_on_save_panel_closed()
		elif _settings_open:
			_on_settings_closed()
		elif flow == Flow.PAUSED:
			if pause_menu.has_pending_confirm():
				pause_menu.reset_confirm()
			else:
				_resume_from_pause()
		elif flow == Flow.PLAYING:
			if hud.close_active_book():
				pass
			elif _demolish_mode or tool_id != "" or transplant_kind != "" or selected != null or _demolish_press_active:
				_cancel_mouse_mode()
			else:
				_open_pause_menu()
		get_viewport().set_input_as_handled()
		return
	if not is_world_interactive():
		return
	match key.keycode:
		KEY_1:
			_set_tool("belt")
		KEY_2:
			_set_tool("julingzhen")
		KEY_3:
			_set_tool("danlu")
		KEY_4:
			_set_tool("xiulian")
		KEY_5:
			if world.can_build("julingshi"):
				_set_tool("julingshi")
		KEY_6:
			if world.can_build(Defs.WENDAO_KIND):
				_set_tool(Defs.WENDAO_KIND)
		KEY_7:
			if world.can_build(Defs.TIANGONG_KIND):
				_set_tool(Defs.TIANGONG_KIND)
		KEY_8:
			if world.can_build(Defs.QINGYA_PLOT_KIND):
				_set_tool(Defs.QINGYA_PLOT_KIND)
		KEY_9:
			if world.can_build(Defs.CHIYANG_PLOT_KIND):
				_set_tool(Defs.CHIYANG_PLOT_KIND)
		KEY_0:
			_set_tool("")
			selected = null
		KEY_P:
			_open_pause_menu()
		KEY_SPACE:
			_skip_breakthroughs()
		KEY_F:
			_toggle_overview()
		KEY_R:
			if tool_id == "belt":
				_rotate_belt_action()
		KEY_H, KEY_HOME:
			reset_view()
		_:
			return
	get_viewport().set_input_as_handled()


func _set_tool(id: String) -> void:
	if not is_world_interactive():
		return
	if _demolish_mode:
		_exit_demolish_mode()
	tool_id = id
	transplant_kind = ""
	if view != null:
		view.transplant_kind = ""
	_end_belt_drag()
	if id != "":
		selected = null


func _handle_left_click() -> void:
	if not is_world_interactive():
		return
	_on_left_click_tile(_mouse_tile())


## 左键点击某地图格的完整语义；与鼠标解耦，便于回归测试锁定/解锁/障碍三种状态。
func _on_left_click_tile(tile: Vector2i) -> void:
	if not can_interact_cell(tile):
		return
	if world.is_realm_fogged(tile):
		selected = null
		hud.show_toast(_fog_hint())
		return
	var hb = world.building_at(tile)
	if hb != null and world.is_building_locked(hb):
		selected = null
		hud.show_toast(_locked_hint_for(str(hb.kind)))
		return
	if transplant_kind != "":
		if hb != null:
			hud.show_toast(Loc.t("toast.wild_sow_occupied"))
			return
		var sow_reason: String = world.sow_transplant_block_reason(transplant_kind, tile)
		if sow_reason != "":
			hud.show_toast(_transplant_block_text(transplant_kind, sow_reason))
			return
		var sowed = world.sow_transplanted_field(transplant_kind, tile)
		if sowed != null:
			var sowed_kind: String = transplant_kind
			transplant_kind = ""
			if view != null:
				view.transplant_kind = ""
				view._spawn_fx("tap", Vector2(tile) * Defs.TILE + Vector2(8, 8))
			selected = sowed
			hud.show_toast(Loc.tf("toast.wild_field_sowed", [Defs.TRANSPLANT_PLANT_COST, Defs.item_name(str(Defs.TRANSPLANT_FIELD_ITEMS[sowed_kind])), Defs.building_name(sowed_kind)]))
			_refresh_hud()
		return
	if tool_id == "":
		selected = hb
		return
	if tool_id == "belt":
		if hb != null:
			selected = hb
			return
		var existing = world.belts.get(tile, null)
		if existing != null:
			_last_placed_belt_tile = tile
			_belt_drag_entry_dir = Defs.belt_entry_dir(existing.dir, existing.shape)
			_belt_drag_anchor_pending = false
			_drag_prev_tile = tile
			_dragging_belt = true
			return
		if world.can_place_belt(tile) and world.place_belt(tile, belt_dir, belt_shape):
			view._spawn_fx("tap", Vector2(tile) * Defs.TILE + Vector2(8, 8))
			_last_placed_belt_tile = tile
			_belt_drag_entry_dir = Defs.belt_entry_dir(belt_dir, belt_shape)
			_belt_drag_anchor_pending = true
			_drag_prev_tile = tile
			_dragging_belt = true
		return
	if hb != null:
		selected = hb
		return
	if not world.can_build(tool_id):
		hud.show_toast(Loc.t("hint.locked_building"))
		return
	var placed = world.place_building(tool_id, tile)
	if placed != null:
		view._spawn_fx("tap", Vector2(tile) * Defs.TILE + Vector2(8, 8))
		if tool_id == Defs.WENDAO_KIND:
			tool_id = ""
			selected = placed
			hud.show_toast(Loc.t("toast.wendao_built"))
		elif tool_id in [Defs.TIANGONG_KIND, Defs.QINGYA_PLOT_KIND, Defs.CHIYANG_PLOT_KIND]:
			tool_id = ""
			selected = placed
		else:
			selected = placed if tool_id == "xiulian" else null


func _handle_right_click() -> void:
	if not is_world_interactive():
		return
	# 右键不再拆除：退出当前鼠标状态（建造工具 / 拆除模式 / 框选 / 拖拽 / 选中），回到默认选择与拖动。
	_cancel_mouse_mode()


## 回到默认鼠标状态：无工具、无选中、非拆除、不拖拽；镜头拖动仍由中键/方向键负责。
func _cancel_mouse_mode() -> void:
	_exit_demolish_mode()
	tool_id = ""
	transplant_kind = ""
	selected = null
	_dragging_belt = false
	_drag_prev_tile = Vector2i(-1, -1)
	_last_placed_belt_tile = Vector2i(-1, -1)
	_pan_dragging = false
	if view != null:
		view.tool_id = ""
		view.transplant_kind = ""
		view.selected = null


func is_demolish_mode() -> bool:
	return _demolish_mode


func is_demolish_selecting() -> bool:
	return _demolish_selecting


## 退格键：开关拆除模式。开启时强制清空建造工具/选中并显示顶部红色提示条。
func _toggle_demolish_mode() -> void:
	if not is_world_interactive():
		return
	if _demolish_mode:
		_exit_demolish_mode()
		if hud != null:
			hud.show_toast(Loc.t("toast.demolish_off"))
		return
	_demolish_mode = true
	_demolish_selecting = false
	_demolish_press_active = false
	_demolish_hold_elapsed = 0.0
	_demolish_start_tile = Vector2i(-1, -1)
	_demolish_current_tile = Vector2i(-1, -1)
	tool_id = ""
	transplant_kind = ""
	selected = null
	_dragging_belt = false
	_drag_prev_tile = Vector2i(-1, -1)
	_last_placed_belt_tile = Vector2i(-1, -1)
	if view != null:
		view.tool_id = ""
		view.transplant_kind = ""
		view.selected = null
		view.demolish_mode = true
		view.demolish_box = Rect2i()
	if hud != null:
		hud.set_demolish_mode(true)
		hud.show_toast(Loc.t("toast.demolish_on"))


func _exit_demolish_mode() -> void:
	_demolish_mode = false
	_demolish_selecting = false
	_demolish_press_active = false
	_demolish_hold_elapsed = 0.0
	_demolish_start_tile = Vector2i(-1, -1)
	_demolish_current_tile = Vector2i(-1, -1)
	if view != null:
		view.demolish_mode = false
		view.demolish_box = Rect2i()
	if hud != null:
		hud.set_demolish_mode(false)


func _clamp_tile_to_map(tile: Vector2i) -> Vector2i:
	return Vector2i(clampi(tile.x, 0, Defs.MAP_SIZE.x - 1), clampi(tile.y, 0, Defs.MAP_SIZE.y - 1))


func _demolish_begin(tile: Vector2i) -> void:
	_demolish_press_active = true
	_demolish_selecting = false
	_demolish_hold_elapsed = 0.0
	_demolish_start_tile = _clamp_tile_to_map(tile)
	_demolish_current_tile = _demolish_start_tile
	if view != null:
		view.demolish_box = Rect2i()


## 左键按下：从鼠标所在格开始计时；HUD 上的点击/拖动不会误拆地图。
func _handle_demolish_press(tile: Vector2i = Vector2i(-1, -1)) -> void:
	if not is_world_interactive() or not _demolish_mode:
		return
	if tile == Vector2i(-1, -1):
		if get_viewport().gui_get_hovered_control() != null:
			return
		tile = _mouse_tile()
	_demolish_begin(tile)


## 按住推进：超过阈值后进入框选，后续每一帧按当前鼠标格更新红框（越界时贴到地图边缘）。
func _demolish_update_hold(delta: float, tile: Vector2i) -> void:
	if not _demolish_press_active:
		return
	_demolish_hold_elapsed += maxf(delta, 0.0)
	_demolish_current_tile = _clamp_tile_to_map(tile)
	if not _demolish_selecting and _demolish_hold_elapsed >= DEMOLISH_HOLD_TIME:
		_demolish_selecting = true
	if _demolish_selecting and view != null:
		var lo: Vector2i = Vector2i(mini(_demolish_start_tile.x, _demolish_current_tile.x), mini(_demolish_start_tile.y, _demolish_current_tile.y))
		var hi: Vector2i = Vector2i(maxi(_demolish_start_tile.x, _demolish_current_tile.x), maxi(_demolish_start_tile.y, _demolish_current_tile.y))
		view.demolish_box = Rect2i(lo, hi - lo + Vector2i.ONE)


func _process_demolish_hold(delta: float) -> void:
	if not is_world_interactive() or not _demolish_mode or not _demolish_press_active:
		return
	# 松开事件可能被焦点切换/HUD 吃掉：每帧以真实按键状态兜底，绝不留下悬空红框。
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_demolish_finish()
		return
	_demolish_update_hold(delta, _mouse_tile())


func _handle_demolish_release() -> void:
	if not _demolish_mode or not _demolish_press_active:
		return
	_demolish_finish()


## 松开左键结算：短按拆单个格（建筑/灵渠）；长按框选拆掉矩形内所有可拆建筑与灵渠。
func _demolish_finish() -> int:
	if not _demolish_press_active:
		return 0
	var start_tile: Vector2i = _demolish_start_tile
	var was_selecting: bool = _demolish_selecting
	var box := Rect2i()
	if was_selecting:
		var lo: Vector2i = Vector2i(mini(start_tile.x, _demolish_current_tile.x), mini(start_tile.y, _demolish_current_tile.y))
		var hi: Vector2i = Vector2i(maxi(start_tile.x, _demolish_current_tile.x), maxi(start_tile.y, _demolish_current_tile.y))
		box = Rect2i(lo, hi - lo + Vector2i.ONE)
	_demolish_press_active = false
	_demolish_selecting = false
	_demolish_hold_elapsed = 0.0
	_demolish_start_tile = Vector2i(-1, -1)
	_demolish_current_tile = Vector2i(-1, -1)
	if view != null:
		view.demolish_box = Rect2i()
	if not is_world_interactive():
		return 0
	if was_selecting:
		return _demolish_box_delete(box)
	return 1 if _demolish_single_tile(start_tile) else 0


## 单击拆一格：建筑按整栋拆除（任一占地格都行），灵渠按格拆；固定地标/封锁地标不可拆。
func _demolish_single_tile(tile: Vector2i) -> bool:
	if not is_world_interactive() or world == null or not world.in_bounds(tile):
		return false
	var hb = world.building_at(tile)
	if hb != null:
		if world.wild_field_action_at(tile) != "":
			if hud != null:
				hud.show_toast(Loc.t("toast.wild_use_panel"))
			return false
		if world.is_building_locked(hb):
			if hud != null:
				hud.show_toast(_locked_hint_for(str(hb.kind)))
			return false
		if world.remove_building_at(tile):
			if view != null:
				view._spawn_fx("remove", Vector2(tile) * Defs.TILE + Vector2(8, 8))
			if selected == hb:
				selected = null
			if hud != null:
				if str(hb.kind) == Defs.WENDAO_KIND:
					hud.show_toast(Loc.t("toast.wendao_demolished"))
				else:
					hud.show_toast(Loc.tf("toast.demolish_returned", [Defs.building_name(str(hb.kind))]))
			return true
		if hud != null and world.building_removal_block_reason(tile) == "ring_full":
			hud.show_toast(Loc.t("toast.demolish_ring_full"))
		return false
	if world.is_realm_fogged(tile):
		if hud != null:
			hud.show_toast(_fog_hint())
		return false
	if world.remove_belt(tile):
		if view != null:
			view._spawn_fx("remove", Vector2(tile) * Defs.TILE + Vector2(8, 8))
		return true
	return false


## 框选拆除：矩形与任意占地格相交的建筑整栋拆除；灵渠逐格拆除；其他格子忽略。
## 只走 world 的公开拆除 API，因此弟子回待命、占用表清理、封锁地标保护与单击完全一致。
func _demolish_box_delete(rect: Rect2i) -> int:
	if not is_world_interactive() or world == null or rect.size.x <= 0 or rect.size.y <= 0:
		return 0
	var removed: int = 0
	var removed_buildings: int = 0
	var ring_blocked: bool = false
	var buildings_to_remove: Array = []
	for b in world.buildings:
		var def = Defs.BUILDING_KINDS.get(b.kind, {})
		if not bool(def.get("buildable", false)) or world.is_building_locked(b):
			continue
		for cell in world.footprint_cells(b.kind, b.origin):
			if rect.has_point(cell):
				buildings_to_remove.append(b)
				break
	for b in buildings_to_remove:
		if world.remove_building_at(b.origin):
			if view != null:
				view._spawn_fx("remove", Vector2(b.origin) * Defs.TILE + Vector2(8, 8))
			if selected == b:
				selected = null
			removed += 1
			removed_buildings += 1
		elif hud != null and world.building_removal_block_reason(b.origin) == "ring_full":
			ring_blocked = true
	for cell in world.belts.keys():
		if rect.has_point(cell) and world.remove_belt(cell):
			if view != null:
				view._spawn_fx("remove", Vector2(cell) * Defs.TILE + Vector2(8, 8))
			removed += 1
	if hud != null and buildings_to_remove.size() > 0:
		if ring_blocked:
			hud.show_toast(Loc.t("toast.demolish_ring_full"))
		elif removed_buildings > 0 and not buildings_to_remove.all(func(b): return str(b.kind) == Defs.WENDAO_KIND):
			hud.show_toast(Loc.tf("toast.demolish_box_returned", [removed_buildings]))
	return removed


## 按住左键拖动：沿拖过的相邻格连续铺灵渠，按“入口边→出口边”自动选直/左/右砖。
func _handle_belt_drag() -> void:
	if not is_world_interactive() or tool_id != "belt" or not _dragging_belt:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_end_belt_drag()
		return
	var tile: Vector2i = _mouse_tile()
	if tile == _drag_prev_tile:
		return
	_drag_prev_tile = tile
	_drag_belt_to_tile(tile)


func _end_belt_drag() -> void:
	_dragging_belt = false
	_drag_prev_tile = Vector2i(-1, -1)
	_last_placed_belt_tile = Vector2i(-1, -1)
	_belt_drag_anchor_pending = false


## 与鼠标解耦的拖拽单步：返回尾格是否推进。遇机器或已有渠即停，倒走 U 形不合法。
func _drag_belt_to_tile(tile: Vector2i) -> bool:
	if not _dragging_belt or _last_placed_belt_tile.x == -1 or tile == _last_placed_belt_tile:
		return false
	var offset := tile - _last_placed_belt_tile
	if offset.x != 0 and offset.y != 0:
		return false
	var step := offset.sign()
	while _last_placed_belt_tile != tile:
		if not _extend_belt_one_cell(_last_placed_belt_tile + step, step):
			return false
	return true


func _extend_belt_one_cell(tile: Vector2i, delta_cell: Vector2i) -> bool:
	var from_tile := _last_placed_belt_tile
	if world.belts.has(tile) or not can_interact_cell(tile) or not world.can_place_belt(tile):
		return false
	var tail_shape: String = ""
	if _belt_drag_anchor_pending:
		_belt_drag_anchor_pending = false
		tail_shape = belt_shape if delta_cell == belt_dir else Defs.belt_shape_for(_belt_drag_entry_dir, delta_cell)
	else:
		tail_shape = Defs.belt_shape_for(_belt_drag_entry_dir, delta_cell)
	if tail_shape == "":
		return false
	if not world.place_belt(from_tile, delta_cell, tail_shape):
		return false
	if not world.place_belt(tile, delta_cell, "straight"):
		return false
	view._spawn_fx("tap", Vector2(tile) * Defs.TILE + Vector2(8, 8))
	_last_placed_belt_tile = tile
	_belt_drag_entry_dir = -delta_cell
	_orient_drag_tail_for_machine(tile, _belt_drag_entry_dir, delta_cell)
	return true


## 新拖到的尾格若邻接机器，立即把出口弯向机器；继续拖离时该格会按新方向重新定形。
func _orient_drag_tail_for_machine(tile: Vector2i, entry_dir: Vector2i, travel_dir: Vector2i) -> void:
	var candidates: Array[Vector2i] = [
		travel_dir,
		Defs.rotate_dir_cw(travel_dir),
		Vector2i(travel_dir.y, -travel_dir.x),
	]
	for out_dir in candidates:
		if world.building_at(tile + out_dir) == null:
			continue
		var shape: String = Defs.belt_shape_for(entry_dir, out_dir)
		if shape == "":
			continue
		var belt = world.belts.get(tile, null)
		if belt != null:
			belt.dir = out_dir
			belt.shape = shape
		return


func _belt_rotate_target() -> Vector2i:
	if world == null:
		return Vector2i(-1, -1)
	if _hover_tile.x != -1 and world.belts.has(_hover_tile):
		return _hover_tile
	if view != null and view.hover_tile.x != -1 and world.belts.has(view.hover_tile):
		return view.hover_tile
	return Vector2i(-1, -1)


## R：悬停已有灵渠则整体顺时针转向；否则只转待铺砖，不改变已铺网络。
func _rotate_belt_action() -> void:
	if world == null or tool_id != "belt":
		return
	var target: Vector2i = _belt_rotate_target()
	if target.x != -1:
		var belt = world.belts.get(target, null)
		if belt != null:
			belt.dir = Defs.rotate_dir_cw(belt.dir)
			if _dragging_belt and target == _last_placed_belt_tile:
				_belt_drag_entry_dir = Defs.belt_entry_dir(belt.dir, belt.shape)
				_belt_drag_anchor_pending = false
	else:
		belt_dir = Defs.rotate_dir_cw(belt_dir)
	_refresh_hud()


func _on_hud_belt_shape_selected(shape: String) -> void:
	if not Defs.is_belt_shape(shape):
		return
	belt_shape = shape
	_refresh_hud()


func _handle_pan(delta: float) -> void:
	if camera == null or not is_world_interactive() or _overview_active:
		return
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if dir.length_squared() > 0.0:
		var factor: float = settings_store.pan_multiplier() if settings_store != null else 1.0
		camera.position += dir.normalized() * Defs.PAN_SPEED * factor * delta / camera.zoom.x
		_clamp_camera()


func _fog_hint() -> String:
	if world != null and world.realm_fog_rank() <= 0:
		return Loc.t("toast.realm_fog.locked_foundation")
	return Loc.t("toast.realm_fog.locked_jindan")


## 锁定地标被点击时的可读提示：不选中、不拆除、不铺灵渠，只解释解锁条件。
func _locked_hint_for(kind: String) -> String:
	if kind == "quanyan":
		return Loc.t("toast.landmark_locked.quanyan")
	return Loc.t("toast.landmark_locked.lingyan_b")


## 中键拖动开始：只有地图可交互时生效，由输入层或测试 helper 调用。
func begin_pan_drag(at: Vector2) -> bool:
	if not is_world_interactive() or camera == null or _overview_active:
		return false
	_pan_dragging = true
	_pan_last_mouse = at
	return true


func end_pan_drag() -> void:
	_pan_dragging = false


## 以视口坐标增量平移镜头（鼠标向右拖 → 地图跟着手走，镜头向左移）；缩放越大拖动越细。
func update_pan_drag(at: Vector2) -> void:
	if not _pan_dragging or not is_world_interactive() or camera == null:
		return
	if _overview_active:
		_pan_dragging = false
		return
	var delta_vp: Vector2 = at - _pan_last_mouse
	_pan_last_mouse = at
	camera.position -= delta_vp / camera.zoom.x
	_clamp_camera()


## 每帧收尾：中键已松开、或界面切换时绑定态一律清除，避免从菜单回来还粘着拖动。
func _handle_pan_drag() -> void:
	if not _pan_dragging:
		return
	if not is_world_interactive() or not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		_pan_dragging = false
		return
	update_pan_drag(get_viewport().get_mouse_position())


func _clamp_camera() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var z: float = camera.zoom.x
	var half: Vector2 = vp * 0.5 / z
	var map_px := Vector2(Defs.MAP_SIZE.x * Defs.TILE, Defs.MAP_SIZE.y * Defs.TILE)
	var pos: Vector2 = camera.position
	if map_px.x <= half.x * 2.0:
		pos.x = map_px.x * 0.5
	else:
		pos.x = clampf(pos.x, half.x, map_px.x - half.x)
	if map_px.y <= half.y * 2.0:
		pos.y = map_px.y * 0.5
	else:
		pos.y = clampf(pos.y, half.y, map_px.y - half.y)
	camera.position = pos


func _map_pixel_size() -> Vector2:
	return Vector2(Defs.MAP_SIZE.x * Defs.TILE, Defs.MAP_SIZE.y * Defs.TILE)


## 当前视口刚好容纳整谷的倍率；镜头下限随窗口尺寸变化，没有离散档位。
func _fit_zoom() -> float:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var map_px: Vector2 = _map_pixel_size()
	return minf(vp.x / map_px.x, vp.y / map_px.y)


func is_overview_active() -> bool:
	return _overview_active


func _sync_zoom_to_viewport() -> void:
	if camera == null:
		return
	var fit: float = _fit_zoom()
	if _overview_active:
		camera.zoom = Vector2(fit, fit)
		camera.position = _map_pixel_size() * 0.5
		_clamp_camera()
		return
	var z: float = clampf(camera.zoom.x, minf(fit, Defs.ZOOM_MAX), Defs.ZOOM_MAX)
	camera.zoom = Vector2(z, z)
	_clamp_camera()


func _set_overview_active(active: bool, restore_view: bool = true) -> void:
	if camera == null:
		return
	if active:
		if _overview_active or not is_world_interactive():
			return
		_overview_return_zoom = camera.zoom.x
		_overview_return_position = camera.position
		_cancel_mouse_mode()
		_overview_active = true
		var fit: float = _fit_zoom()
		camera.zoom = Vector2(fit, fit)
		camera.position = _map_pixel_size() * 0.5
		_clamp_camera()
	elif _overview_active:
		_overview_active = false
		if restore_view:
			var z: float = clampf(_overview_return_zoom, minf(_fit_zoom(), Defs.ZOOM_MAX), Defs.ZOOM_MAX)
			camera.zoom = Vector2(z, z)
			camera.position = _overview_return_position
			_clamp_camera()
		_pan_dragging = false
	if hud != null:
		hud.set_overview_active(_overview_active)
	if world != null and flow == Flow.PLAYING:
		_refresh_hud()


## F 或右上「全图」：整谷入眼并暂时收起遮挡地图的面板；再次切换回到进入前的倍率与位置。
func _toggle_overview() -> void:
	if not is_world_interactive() or camera == null:
		return
	_set_overview_active(not _overview_active)


func _on_overview_exit_requested() -> void:
	if _overview_active:
		_set_overview_active(false)


## 滚轮连续缩放：视口中心与整谷适配倍率之间按固定比例伸缩，仍以光标下世界点为锚。
func _zoom_by(steps: float = 1.0, anchor: Vector2 = Vector2(-1.0, -1.0)) -> void:
	if not is_world_interactive() or camera == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var pivot: Vector2 = anchor
	if pivot.x < 0.0 or pivot.y < 0.0:
		pivot = vp * 0.5
	var old_z: float = camera.zoom.x
	var min_z: float = minf(_fit_zoom(), Defs.ZOOM_MAX)
	var z: float = clampf(old_z * pow(Defs.ZOOM_WHEEL_FACTOR, steps), min_z, Defs.ZOOM_MAX)
	if is_equal_approx(z, old_z):
		return
	var world_at_pivot: Vector2 = camera.position + (pivot - vp * 0.5) / old_z
	if _overview_active:
		_overview_active = false
		if hud != null:
			hud.set_overview_active(false)
	camera.zoom = Vector2(z, z)
	camera.position = world_at_pivot - (pivot - vp * 0.5) / z
	_clamp_camera()


## 把当前鼠标的世界坐标换算为屏幕锚点，避免依赖 InputEvent 的坐标缩放口径。
func _mouse_zoom_anchor() -> Vector2:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var world_mouse: Vector2 = view.get_global_mouse_position()
	return vp * 0.5 + (world_mouse - camera.position) * camera.zoom.x


## H / Home：镜头回到初始中心与 1× 缩放，不动世界状态与选中。
func reset_view() -> void:
	if camera == null:
		return
	_overview_active = false
	if hud != null:
		hud.set_overview_active(false)
	var z: float = clampf(1.0, minf(_fit_zoom(), Defs.ZOOM_MAX), Defs.ZOOM_MAX)
	camera.zoom = Vector2(z, z)
	camera.position = Defs.CAMERA_HOME * Defs.TILE
	_clamp_camera()
	_pan_dragging = false


func _mouse_tile() -> Vector2i:
	var wp: Vector2 = view.get_global_mouse_position()
	return Vector2i(int(floor(wp.x / Defs.TILE)), int(floor(wp.y / Defs.TILE)))


func _update_hover() -> void:
	var tt: Vector2i = Vector2i(-1, -1)
	if is_world_interactive() and get_viewport().gui_get_hovered_control() == null:
		var t: Vector2i = _mouse_tile()
		if can_interact_cell(t):
			tt = t
	_hover_tile = tt
	view.hover_tile = tt
	view.tool_id = tool_id if is_world_interactive() else ""
	view.transplant_kind = transplant_kind if is_world_interactive() else ""
	view.selected = selected
	if tt != Vector2i(-1, -1):
		if transplant_kind != "" and Defs.BUILDING_KINDS.has(transplant_kind):
			view.hover_footprint = Vector2i(Defs.BUILDING_KINDS[transplant_kind]["size"])
		else:
			view.hover_footprint = Vector2i(Defs.BUILDING_KINDS[tool_id]["size"]) if tool_id != "" and tool_id != "belt" and Defs.BUILDING_KINDS.has(tool_id) else Vector2i.ONE
	else:
		view.hover_footprint = Vector2i.ONE


# ---------------------------------------------------------------------
# HUD 回调
# ---------------------------------------------------------------------
func _on_hud_tool_selected(tid: String) -> void:
	if not is_world_interactive():
		return
	if tool_id == tid and tid != "":
		_set_tool("")
	else:
		_set_tool(tid)


func _begin_transplant(kind: String) -> void:
	if not is_world_interactive() or world == null:
		return
	if not world.can_sow_transplant_kind(kind):
		hud.show_toast(_transplant_block_text(kind, "need_herbs"))
		return
	if _demolish_mode:
		_exit_demolish_mode()
	tool_id = ""
	transplant_kind = kind
	selected = null
	_dragging_belt = false
	_drag_prev_tile = Vector2i(-1, -1)
	_last_placed_belt_tile = Vector2i(-1, -1)
	if view != null:
		view.tool_id = ""
		view.transplant_kind = kind
		view.selected = null
	_refresh_hud()


func _transplant_block_text(kind: String, reason: String) -> String:
	var building: String = Defs.building_name(kind)
	var item: String = str(Defs.TRANSPLANT_FIELD_ITEMS.get(kind, ""))
	match reason:
		"need_herbs":
			return Loc.tf("toast.wild_sow_need_herbs", [Defs.item_name(item), Defs.TRANSPLANT_PLANT_COST])
		"occupied":
			return Loc.t("toast.wild_sow_occupied")
		"terrain":
			return Loc.t("toast.wild_sow_terrain")
		"fogged":
			return _fog_hint()
		"already_planted", "not_uprooted", "not_field":
			return Loc.tf("toast.wild_no_pending", [building])
		_:
			return Loc.t("toast.wild_uproot_ring_full")


func _on_hud_wild_field_action(kind: String, origin: Vector2i, action: String) -> void:
	if not is_world_interactive() or world == null:
		return
	var field = world.building_at(origin)
	if field == null or str(field.kind) != kind or world.wild_field_action_at(origin) != action:
		return
	var item: String = str(Defs.TRANSPLANT_FIELD_ITEMS.get(kind, ""))
	var before: Dictionary = world.field_uproot_refund(origin)
	var returned: int = int(before.get(item, 0))
	if not world.uproot_wild_field(origin):
		hud.show_toast(_transplant_block_text(kind, world.wild_field_uproot_block_reason(origin)))
		return
	if selected == field:
		selected = null
	if view != null:
		view._spawn_fx("remove", Vector2(origin) * Defs.TILE + Vector2(8, 8))
	hud.show_toast(Loc.tf("toast.wild_field_uprooted", [Defs.building_name(kind), Defs.item_name(item), returned]))
	_begin_transplant(kind)


func _on_hud_transplant_resume(kind: String) -> void:
	_begin_transplant(kind)


func _on_hud_speed_selected(s: int) -> void:
	if not is_world_interactive():
		return
	_accum = 0.0
	if s == 0:
		paused = not paused
	else:
		paused = false
		speed = clampi(s, 1, 3)


func _toggle_pause() -> void:
	# 旧测试/调试入口：现在 P 打开暂停菜单；此函数保留为切换模拟暂停（速度 0）。
	if not is_world_interactive():
		return
	paused = not paused
	_accum = 0.0


func _skip_breakthroughs() -> void:
	if not is_world_interactive():
		return
	for i in range(world.disciples.size()):
		if world.disciples[i].phase == "breaking":
			world.skip_breakthrough(i)
	_drain_events()
	_refresh_hud()


func _on_hud_assign(disciple_index: int) -> void:
	if not is_world_interactive():
		return
	if selected == null or not world.buildings.has(selected):
		return
	if selected.kind != "xiulian":
		return
	world.assign_disciple(disciple_index, selected)


func _on_hud_unassign() -> void:
	if not is_world_interactive():
		return
	if selected == null or not world.buildings.has(selected):
		return
	if selected.kind != "xiulian" or selected.occupant == -1:
		return
	world.unassign_disciple(selected.occupant)


func _on_hud_rotation(enabled: bool, tier: int) -> void:
	if not is_world_interactive() or selected == null or not world.buildings.has(selected):
		return
	if selected.kind != "xiulian":
		return
	if world.set_room_rotation(selected, enabled, tier):
		_drain_events()
		_refresh_hud()


func _on_hud_station(disciple_index: int) -> void:
	if not is_world_interactive() or selected == null or not world.buildings.has(selected):
		return
	if not bool(Defs.BUILDING_KINDS.get(str(selected.kind), {}).get("stationable", false)):
		return
	if disciple_index < 0 or disciple_index >= world.disciples.size():
		return
	var d = world.disciples[disciple_index]
	var changed: bool = false
	if d.stationed_at == selected and d.phase == "stationed":
		changed = world.unstation_disciple(disciple_index)
	else:
		changed = world.station_disciple(disciple_index, selected)
	if changed:
		_drain_events()
		_refresh_hud()
