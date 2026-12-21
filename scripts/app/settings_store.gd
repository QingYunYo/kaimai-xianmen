extends RefCounted
## 数据驱动设置仓库：schema 表决定设置项、默认值、合法取值与界面生成顺序。
## 不依赖任何 UI / DisplayServer，便于 headless 测试与后续新增设置：
##   - 新设置项：在 SCHEMA 注册一项（键、分组、文案 key、choices、默认值）。
##   - 设置面板按 SCHEMA 自动生成行，main 只负责把变更应用到设备/玩法。
## 持久化：JSON（带 schema_version）→ 临时文件 → 重命名，避免写一半坏文件；
## 坏文件/未知版本/非法取值一律回退默认，不崩溃、不阻断启动。

signal changed(key: String, value: Variant)
signal reset_completed()

const AtomicFile := preload("res://scripts/app/atomic_file.gd")
const SCHEMA_VERSION: int = 4
const DEFAULT_PATH: String = "user://settings.json"
const FALLBACK_PATH_DEV: String = "res://_local_saves/settings.json"
const DEFAULT_WINDOW_SIZE: String = "1920x1080"
const DEFAULT_AUTOSAVE_MINUTES: int = 5
const DEFAULT_UI_SCALE: String = "100"
const DEFAULT_ART_PACK: String = "inkvein_v1"
## 界面缩放的观感基准：旧版 80% 的尺寸重定为新版 100% 基准，旧 100% 对应新 125%。
const UI_SCALE_BASE_FACTOR: float = 0.8
const UI_SCALE_MIN_PERCENT: int = 75
const UI_SCALE_MAX_PERCENT: int = 125

const SCHEMA: Array = [
	{
		"key": "display.window_mode",
		"group": "display",
		"label_key": "settings.display.window_mode",
		"hint_key": "settings.display.window_mode.hint",
		"default": "windowed",
		"choices": [
			{"value": "windowed", "label_key": "settings.option.windowed"},
			{"value": "fullscreen", "label_key": "settings.option.fullscreen"},
		],
	},
	{
		"key": "display.window_size",
		"group": "display",
		"label_key": "settings.display.window_size",
		"hint_key": "settings.display.window_size.hint",
		"default": DEFAULT_WINDOW_SIZE,
		"choices": [
			{"value": "auto", "label_key": "settings.option.size_auto"},
			{"value": "1920x1080", "label_key": "settings.option.size_1920x1080"},
			{"value": "1600x900", "label_key": "settings.option.size_1600x900"},
			{"value": "1280x720", "label_key": "settings.option.size_1280x720"},
		],
	},
	{
		"key": "display.vsync",
		"group": "display",
		"label_key": "settings.display.vsync",
		"hint_key": "settings.display.vsync.hint",
		"default": true,
		"choices": [
			{"value": true, "label_key": "settings.option.on"},
			{"value": false, "label_key": "settings.option.off"},
		],
	},
	{
		"key": "display.art_pack",
		"group": "display",
		"label_key": "settings.display.art_pack",
		"hint_key": "settings.display.art_pack.hint",
		"default": DEFAULT_ART_PACK,
		"dynamic": true,
		"choices": [],
	},
	{
		"key": "display.ui_scale",
		"group": "display",
		"label_key": "settings.display.ui_scale",
		"hint_key": "settings.display.ui_scale.hint",
		"default": DEFAULT_UI_SCALE,
		"choices": [
			{"value": "75", "label_key": "settings.option.scale_75"},
			{"value": "90", "label_key": "settings.option.scale_90"},
			{"value": "100", "label_key": "settings.option.scale_100"},
			{"value": "110", "label_key": "settings.option.scale_110"},
			{"value": "125", "label_key": "settings.option.scale_125"},
		],
	},
	{
		"key": "controls.pan_speed",
		"group": "controls",
		"label_key": "settings.controls.pan_speed",
		"hint_key": "settings.controls.pan_speed.hint",
		"default": "standard",
		"choices": [
			{"value": "slow", "label_key": "settings.option.slow"},
			{"value": "standard", "label_key": "settings.option.standard"},
			{"value": "fast", "label_key": "settings.option.fast"},
		],
	},
	{
		"key": "save.autosave_interval",
		"group": "save",
		"label_key": "settings.save.autosave_interval",
		"hint_key": "settings.save.autosave_interval.hint",
		"default": DEFAULT_AUTOSAVE_MINUTES,
		"choices": [
			{"value": 1, "label_key": "settings.option.minutes_1"},
			{"value": 2, "label_key": "settings.option.minutes_2"},
			{"value": 5, "label_key": "settings.option.minutes_5"},
			{"value": 10, "label_key": "settings.option.minutes_10"},
		],
	},
]

const GROUP_ORDER: Array = ["display", "controls", "save"]
const PAN_FACTORS: Dictionary = {"slow": 0.65, "standard": 1.0, "fast": 1.5}

var path: String = DEFAULT_PATH
var fallback_path: String = ""
var active_path: String = DEFAULT_PATH
var using_fallback: bool = false
var last_write_error: int = OK
var values: Dictionary = {}
var load_warning: String = ""
var migrated_from_version: int = 0


func _init(store_path: String = DEFAULT_PATH, fallback_store_path: String = "") -> void:
	path = str(store_path)
	if fallback_store_path != "":
		fallback_path = str(fallback_store_path)
	elif path == DEFAULT_PATH:
		fallback_path = default_fallback_path()
	else:
		fallback_path = ""
	active_path = path
	values = _defaults()
	load_from_disk()


## 默认设置的回退路径与存档一致：开发运行写工程内 `_local_saves`，导出后写 exe 同级 `saves`。
## 显式传路径的实例（测试/调试）不会自动添加回退，保持原有单文件语义。
static func default_fallback_path() -> String:
	if OS.has_feature("template"):
		return OS.get_executable_path().get_base_dir().path_join("saves").path_join("settings.json")
	return FALLBACK_PATH_DEV


static func defaults() -> Dictionary:
	var out: Dictionary = {}
	for entry in SCHEMA:
		out[str(entry["key"])] = entry["default"]
	return out


func _defaults() -> Dictionary:
	return defaults()


static func entry(key: String) -> Dictionary:
	for item in SCHEMA:
		if str(item["key"]) == key:
			return item
	return {}


static func has_setting(key: String) -> bool:
	return not entry(key).is_empty()


static func choice_values(key: String) -> Array:
	var out: Array = []
	for choice in entry(key).get("choices", []):
		out.append(choice["value"])
	return out


static func is_valid_value(key: String, value: Variant) -> bool:
	if not has_setting(key):
		return false
	var e: Dictionary = entry(key)
	if bool(e.get("dynamic", false)):
		# 动态选项（如美术包）：合法值由发现器/应用层校验，这里只挡住空值与错类型。
		return typeof(value) == TYPE_STRING and str(value).strip_edges() != ""
	for allowed in choice_values(key):
		# JSON 没有整数类型：回读时 5 会变成 5.0，整数值的浮点按整数选项接受。
		if typeof(allowed) == TYPE_INT and typeof(value) == TYPE_FLOAT and is_equal_approx(value, float(int(value))):
			if int(value) == allowed:
				return true
			continue
		if typeof(allowed) != typeof(value):
			continue
		if allowed == value:
			return true
	return false


static func pan_factor(value: String) -> float:
	return float(PAN_FACTORS.get(value, 1.0))


static func parse_window_size(value: String) -> Vector2i:
	var parts: PackedStringArray = value.split("x")
	if parts.size() != 2:
		return Vector2i(1920, 1080)
	return Vector2i(int(parts[0]), int(parts[1]))


func get_value(key: String) -> Variant:
	if values.has(key):
		return values[key]
	var e: Dictionary = entry(key)
	return e.get("default", null)


func get_string(key: String) -> String:
	return str(get_value(key))


func get_bool(key: String) -> bool:
	return bool(get_value(key))


func pan_multiplier() -> float:
	return pan_factor(get_string("controls.pan_speed"))


## 自动存档间隔（分钟）：默认 5 分钟，合法下限 1 分钟。
func autosave_minutes() -> int:
	return maxi(1, int(get_value("save.autosave_interval")))


func autosave_seconds() -> float:
	return float(autosave_minutes() * 60)


## 界面缩放（百分比）：只作用于 HUD 与菜单，不影响世界地图与镜头。
func ui_scale_percent() -> int:
	return clampi(int(get_string("display.ui_scale")), UI_SCALE_MIN_PERCENT, UI_SCALE_MAX_PERCENT)


func ui_scale_factor() -> float:
	return float(ui_scale_percent()) / 100.0 * UI_SCALE_BASE_FACTOR


func art_pack_id() -> String:
	return get_string("display.art_pack")


## 设置单项；非法值直接拒绝且不落盘。值未变化时也返回 true（幂等）。
func set_value(key: String, value: Variant, persist: bool = true) -> bool:
	if not is_valid_value(key, value):
		return false
	# 整数值浮点（如 5.0）统一归一化为 int，避免同一设置出现 int/float 两种运行时类型。
	var stored_value: Variant = value
	if typeof(entry(key).get("default")) == TYPE_INT and typeof(value) == TYPE_FLOAT:
		stored_value = int(value)
	if values.get(key) == stored_value and values.has(key):
		return true
	values[key] = stored_value
	changed.emit(key, stored_value)
	if persist:
		save_to_disk()
	return true


## 全部恢复默认。逐项发 changed 让应用层/界面同步，最后发 reset_completed。
func reset_to_defaults(persist: bool = true) -> bool:
	var defs: Dictionary = _defaults()
	var changed_any := false
	for entry_item in SCHEMA:
		var key := str(entry_item["key"])
		var def_val: Variant = defs[key]
		if values.get(key) != def_val or not values.has(key):
			values[key] = def_val
			changed_any = true
			changed.emit(key, def_val)
	reset_completed.emit()
	if persist:
		save_to_disk()
	return changed_any


## 读取：主文件缺失时读回退文件；两者都存在时取修改时间更新的一份（相同则主文件）；
## 两者都不存在 → 静默默认；坏文件/错版本 → 默认 + load_warning，不崩溃。
func load_from_disk() -> bool:
	load_warning = ""
	migrated_from_version = 0
	using_fallback = false
	active_path = path
	last_write_error = OK
	values = _defaults()
	var read_path: String = path
	var has_primary: bool = FileAccess.file_exists(path)
	var has_fallback: bool = fallback_path != "" and fallback_path != path and FileAccess.file_exists(fallback_path)
	if not has_primary:
		if has_fallback:
			read_path = fallback_path
			active_path = fallback_path
			using_fallback = true
		else:
			return false
	elif has_fallback:
		# 主文件存在但上次只能写到回退文件（例如主文件只读）时，回退文件更新：
		# 取修改时间更新的一份，避免每次启动都读到旧设置。
		if FileAccess.get_modified_time(fallback_path) > FileAccess.get_modified_time(path):
			read_path = fallback_path
			active_path = fallback_path
			using_fallback = true
	var raw := FileAccess.get_file_as_string(read_path)
	if raw.strip_edges() == "":
		load_warning = "settings:empty_file"
		return false
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		load_warning = "settings:invalid_json"
		return false
	var version: int = int(parsed.get("schema_version", -1))
	if version < 1 or version > SCHEMA_VERSION:
		load_warning = "settings:unsupported_version"
		return false
	var raw_values: Variant = parsed.get("values", null)
	if typeof(raw_values) != TYPE_DICTIONARY:
		load_warning = "settings:missing_values"
		return false
	migrated_from_version = version if version != SCHEMA_VERSION else 0
	for entry_item in SCHEMA:
		var key := str(entry_item["key"])
		var e: Dictionary = entry_item
		# v1 → v2：旧窗口尺寸档位废弃，自动存档取默认 5 分钟。
		if version == 1 and (key == "display.window_size" or key == "save.autosave_interval"):
			values[key] = e["default"]
			continue
		# v1/v2 → v3：界面缩放与美术包是 v3 新增项，旧文件即使残留同名键也不导入。
		if version <= 2 and (key == "display.art_pack" or key == "display.ui_scale"):
			values[key] = e["default"]
			continue
		# v3 → v4：缩放档位重新定标（旧 80% 观感 = 新 100% 基准），旧百分比不能沿用；回到新默认 100%。
		if version == 3 and key == "display.ui_scale":
			values[key] = e["default"]
			continue
		if not raw_values.has(key):
			values[key] = e["default"]
			continue
		var candidate: Variant = raw_values[key]
		if is_valid_value(key, candidate):
			values[key] = int(candidate) if typeof(e["default"]) == TYPE_INT else candidate
		else:
			values[key] = e["default"]
			if version >= 2 and load_warning == "":
				load_warning = "settings:invalid_value:" + key
	# 未知键忽略、不写回：保持向前兼容，旧版本可无损读取新版本新增项。
	return true


func save_to_disk() -> bool:
	var payload: Dictionary = {"schema_version": SCHEMA_VERSION, "values": values.duplicate()}
	var text := JSON.stringify(payload, "\t") + "\n"
	last_write_error = OK
	var candidates: Array = []
	# 先尝试规范主路径：主路径恢复可写后自动迁回；失败再写当前生效/回退文件。
	for raw_candidate in [path, active_path, fallback_path]:
		var candidate: String = str(raw_candidate)
		if candidate != "" and not candidates.has(candidate):
			candidates.append(candidate)
	var last_err: int = OK
	for candidate in candidates:
		var err: int = AtomicFile.write_text(ProjectSettings.globalize_path(str(candidate)), text)
		if err == OK:
			active_path = str(candidate)
			using_fallback = active_path != path
			last_write_error = OK
			if load_warning == "settings:write_failed":
				load_warning = ""
			return true
		last_err = err
	last_write_error = last_err if last_err != OK else ERR_FILE_CANT_WRITE
	load_warning = "settings:write_failed"
	return false
