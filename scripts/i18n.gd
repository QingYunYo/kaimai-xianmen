extends RefCounted
## 文本本地化访问层：读取 res://i18n/text.csv，把每种语言注册为 Godot Translation，
## 统一经 TranslationServer 取文案；默认语言 zh_CN，缺失 key 回退中文。
##
## CSV 约定：首列列名固定为 keys，其后每列是一种 locale（如 zh_CN、en、ja）。
## 运行时解析 CSV 并注册 TranslationServer，不依赖 .godot 导入缓存，干净检出即可测试。
## 新增语言：加一列（或加一份带 keys + locale 列的 CSV），在对应行填入译文即可。

const DEFAULT_LOCALE := "zh_CN"
const TRANSLATION_CSV := "res://i18n/text.csv"
const BUNDLED_CSV := "i18n/text.csv"

static var _loaded: bool = false
static var _locales: Array[String] = []
static var _messages: Dictionary = {}        # locale -> {key: text}
static var _translations: Dictionary = {}    # locale -> Translation
static var _missing_keys: Dictionary = {}


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var csv_path := TRANSLATION_CSV
	var file := FileAccess.open(csv_path, FileAccess.READ)
	if file == null and OS.has_feature("template"):
		# Exported projects ship the source CSV beside the executable; Godot's importer omits it from the PCK.
		csv_path = OS.get_executable_path().get_base_dir().path_join(BUNDLED_CSV)
		file = FileAccess.open(csv_path, FileAccess.READ)
	if file == null:
		push_error("I18n: cannot open %s (error %d)" % [csv_path, FileAccess.get_open_error()])
		return
	var header: PackedStringArray = file.get_csv_line()
	if header.size() < 2 or header[0].strip_edges() != "keys":
		push_error("I18n: invalid CSV header in %s (expected 'keys,<locale>...')" % csv_path)
		file.close()
		return
	var col_locales: Array[String] = []
	for c in range(1, header.size()):
		var loc: String = header[c].strip_edges()
		if loc == "" or _messages.has(loc):
			continue
		col_locales.append(loc)
		_locales.append(loc)
		_messages[loc] = {}
		var tr := Translation.new()
		tr.locale = loc
		_translations[loc] = tr
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() == 0:
			continue
		var key: String = row[0].strip_edges()
		if key == "":
			continue
		for i in range(col_locales.size()):
			var col: int = i + 1
			if col >= row.size():
				continue
			var text: String = row[col]
			if text == "":
				continue
			var loc: String = col_locales[i]
			_messages[loc][key] = text
			var tr: Translation = _translations[loc]
			tr.add_message(StringName(key), StringName(text))
	file.close()
	for loc in _locales:
		TranslationServer.add_translation(_translations[loc])
	if not _locales.has(DEFAULT_LOCALE):
		push_error("I18n: default locale column '%s' missing in %s" % [DEFAULT_LOCALE, csv_path])
	else:
		TranslationServer.set_locale(DEFAULT_LOCALE)


## 取当前语言（或回退）文案。缺失 key 返回 key 本身并记录一次，便于测试与排查。
static func t(key: String) -> String:
	_ensure_loaded()
	var translated: String = str(TranslationServer.translate(StringName(key)))
	if translated == key:
		var fallback: Dictionary = _messages.get(DEFAULT_LOCALE, {})
		if fallback.has(key):
			translated = str(fallback[key])
	if translated == key:
		if not _missing_keys.has(key):
			_missing_keys[key] = true
		return key
	return translated


## 取文案并用 GDScript 的 % 格式化占位符，例：tf("hud.assign_button", [name])。
static func tf(key: String, args: Array = []) -> String:
	var pattern: String = t(key)
	if args.is_empty():
		return pattern
	return pattern % args


static func set_locale(locale: String) -> void:
	_ensure_loaded()
	TranslationServer.set_locale(locale if locale != "" else DEFAULT_LOCALE)


static func get_locale() -> String:
	return str(TranslationServer.get_locale())


static func default_locale() -> String:
	return DEFAULT_LOCALE


static func available_locales() -> Array:
	_ensure_loaded()
	return _locales.duplicate()


## 某语言的 key -> 文案快照（测试与翻译校对用）；未知语言返回空字典。
static func texts(locale: String) -> Dictionary:
	_ensure_loaded()
	return _messages.get(locale, {}).duplicate()


static func has_key(key: String) -> bool:
	_ensure_loaded()
	return _messages.get(DEFAULT_LOCALE, {}).has(key)


static func missing_keys() -> Array:
	return _missing_keys.keys()


static func reset_missing() -> void:
	_missing_keys.clear()
