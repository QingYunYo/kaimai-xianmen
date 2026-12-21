extends RefCounted
## 存档系统：1 个自动档（auto）+ 3 个手动档（manual_1..3），JSON + 原子写入（tmp → rename）。
## 与 UI / 场景树解耦，所有接口可在 headless 测试中直接调用；目录通过参数注入。
## 读档必须同时通过格式、版本、槽位一致性和 SimWorld 领域校验；任何损坏都返回结构化错误，不崩溃。

const WorldScript := preload("res://scripts/sim/sim_world.gd")
const AtomicFile := preload("res://scripts/app/atomic_file.gd")

const FORMAT_NAME := "kaishan_save"
const FORMAT_VERSION := 2
const DEFAULT_DIR := "user://saves"
const FALLBACK_DIR_DEV := "res://_local_saves"
const PROBE_PREFIX := ".iv_save_probe_"
const AUTO_SLOT := "auto"
const MANUAL_SLOTS: Array = ["manual_1", "manual_2", "manual_3"]
const ALL_SLOTS: Array = ["auto", "manual_1", "manual_2", "manual_3"]


static func is_known_slot(slot: String) -> bool:
	return ALL_SLOTS.has(slot)


static func slot_kind(slot: String) -> String:
	return "auto" if slot == AUTO_SLOT else ("manual" if MANUAL_SLOTS.has(slot) else "")


static func slot_path(dir: String, slot: String) -> String:
	if not is_known_slot(slot):
		return ""
	return dir.trim_suffix("/") + "/" + slot + ".json"


static func format_timestamp(unix: int) -> String:
	var tz: Dictionary = Time.get_time_zone_from_system()
	var bias: int = int(tz.get("bias", 0))
	var local_unix: int = unix + bias * 60
	return Time.get_datetime_string_from_unix_time(local_unix, true).substr(0, 16)


static func _atomic_write(abs_path: String, text: String) -> int:
	return AtomicFile.write_text(abs_path, text)


## 存档目录候选（按优先级）：首选 Godot 用户目录；
## 开发运行回退到工程内 `res://_local_saves`；导出后的可执行文件回退到 exe 同级的 `saves`。
## 这里只描述候选，不创建任何目录；真正写文件前由 resolve_dir() 探测。
static func default_save_dirs() -> Array:
	var out: Array = [DEFAULT_DIR]
	if OS.has_feature("template"):
		out.append(OS.get_executable_path().get_base_dir().path_join("saves"))
	else:
		out.append(FALLBACK_DIR_DEV)
	return out


static func _normalize_dir(dir: String) -> String:
	var d: String = str(dir).strip_edges()
	while d.length() > 1 and d.ends_with("/") and not d.ends_with("://"):
		d = d.left(d.length() - 1)
	return d


static func _unique_dirs(candidates: Array) -> Array:
	var out: Array = []
	for raw in candidates:
		var d: String = _normalize_dir(str(raw))
		if d == "" or out.has(d):
			continue
		out.append(d)
	return out


## 探测单个目录是否真能写入：创建目录 → 写入并 flush 唯一探针 → 删除探针。
## 成功 `{ok:true, err_code:OK, dir, path}`；失败 `{ok:false, err_code, dir, path}`。
static func probe_dir(dir: String) -> Dictionary:
	var rel_dir: String = _normalize_dir(dir)
	if rel_dir == "":
		return {"ok": false, "err_code": ERR_INVALID_PARAMETER, "dir": "", "path": ""}
	var abs_dir: String = ProjectSettings.globalize_path(rel_dir)
	if abs_dir == "":
		return {"ok": false, "err_code": ERR_INVALID_PARAMETER, "dir": rel_dir, "path": ""}
	var mk: int = DirAccess.make_dir_recursive_absolute(abs_dir)
	if mk != OK and not DirAccess.dir_exists_absolute(abs_dir):
		return {"ok": false, "err_code": mk, "dir": rel_dir, "path": abs_dir}
	var probe_abs: String = abs_dir.path_join("%s%d_%d" % [PROBE_PREFIX, OS.get_process_id(), Time.get_ticks_usec()])
	var f := FileAccess.open(probe_abs, FileAccess.WRITE)
	if f == null:
		var oe: int = FileAccess.get_open_error()
		return {"ok": false, "err_code": oe if oe != OK else ERR_FILE_CANT_WRITE, "dir": rel_dir, "path": abs_dir}
	f.store_string("ok")
	f.flush()
	var werr: int = f.get_error()
	f.close()
	if werr != OK:
		if FileAccess.file_exists(probe_abs):
			DirAccess.remove_absolute(probe_abs)
		return {"ok": false, "err_code": werr, "dir": rel_dir, "path": abs_dir}
	if FileAccess.file_exists(probe_abs):
		DirAccess.remove_absolute(probe_abs)
	return {"ok": true, "err_code": OK, "dir": rel_dir, "path": abs_dir}


## 目录里是否存在至少一个通过完整校验的存档。
static func dir_has_valid_saves(dir: String) -> bool:
	for slot in ALL_SLOTS:
		if bool(read_slot(dir, slot).get("ok", false)):
			return true
	return false


## 解析活动存档目录：选第一个“可写且已有有效档”的候选；否则选第一个可写候选；
## 全部不可写返回 ok=false（dir 仍为首选路径，并带 err_code 与逐项 diagnostics 便于定位）。
static func resolve_dir(candidates: Array) -> Dictionary:
	var unique: Array = _unique_dirs(candidates)
	if unique.is_empty():
		unique = [DEFAULT_DIR]
	var diagnostics: Array = []
	var first_writable: String = ""
	var first_err: int = OK
	for d in unique:
		# 已有可写的优先候选且该后续目录尚不存在：空目录不可能藏着有效存档，不为它创建目录/探针。
		var abs_d: String = ProjectSettings.globalize_path(str(d))
		if first_writable != "" and not DirAccess.dir_exists_absolute(abs_d):
			continue
		var probe: Dictionary = probe_dir(str(d))
		var p_ok: bool = bool(probe.get("ok", false))
		diagnostics.append({"dir": str(d), "ok": p_ok, "err_code": int(probe.get("err_code", 0)), "path": str(probe.get("path", ""))})
		if not p_ok:
			if first_err == OK:
				first_err = int(probe.get("err_code", ERR_FILE_CANT_WRITE))
			continue
		if first_writable == "":
			first_writable = str(d)
		if dir_has_valid_saves(str(d)):
			return {
				"ok": true, "dir": str(d), "writable": true, "has_saves": true,
				"using_fallback": str(d) != str(unique[0]), "err_code": OK, "diagnostics": diagnostics,
			}
	if first_writable != "":
		return {
			"ok": true, "dir": first_writable, "writable": true, "has_saves": false,
			"using_fallback": first_writable != str(unique[0]), "err_code": OK, "diagnostics": diagnostics,
		}
	return {
		"ok": false, "dir": str(unique[0]), "writable": false, "has_saves": false,
		"using_fallback": false, "err_code": first_err if first_err != OK else ERR_FILE_CANT_WRITE,
		"diagnostics": diagnostics,
	}


## 把当前世界写入指定槽位。成功返回 {ok:true, path, meta}；失败 {ok:false, error, path}。
static func save_world(dir: String, slot: String, world, now_unix: int = 0) -> Dictionary:
	if not is_known_slot(slot):
		return {"ok": false, "error": "save:unknown_slot", "path": ""}
	if world == null or not world.has_method("to_save_dict"):
		return {"ok": false, "error": "save:no_world", "path": ""}
	var rel_path: String = slot_path(dir, slot)
	var abs_path: String = ProjectSettings.globalize_path(rel_path)
	var ts: int = now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	var disciples_meta: Array = []
	for d in world.disciples:
		disciples_meta.append({"index": int(d.index), "realm": str(d.realm), "cultivation": int(d.cultivation)})
	var meta: Dictionary = {
		"slot": slot,
		"kind": slot_kind(slot),
		"saved_at": ts,
		"saved_at_text": format_timestamp(ts),
		"tick": int(world.elapsed_ticks),
		"play_seconds": int(round(world.elapsed_time())),
		"first_breakthrough": bool(world.sect_first_breakthrough_done),
		"vein_awake": bool(world.vein_awake),
		"buildings": world.buildings.size(),
		"disciples": disciples_meta,
	}
	var payload: Dictionary = {
		"format": FORMAT_NAME, "format_version": FORMAT_VERSION,
		"meta": meta, "world": world.to_save_dict(),
	}
	var err: int = _atomic_write(abs_path, JSON.stringify(payload, "\t") + "\n")
	if err != OK:
		return {"ok": false, "error": "save:write_failed", "path": rel_path, "err_code": err, "dir": rel_path.get_base_dir()}
	return {"ok": true, "error": "", "path": rel_path, "meta": meta}


## 读取并完整校验（含 SimWorld 恢复验证）。不返回活动对象，只返回元数据与原始快照。
static func read_slot(dir: String, slot: String) -> Dictionary:
	if not is_known_slot(slot):
		return {"ok": false, "empty": false, "exists": false, "error": "save:unknown_slot", "meta": {}}
	var rel_path: String = slot_path(dir, slot)
	var abs_path: String = ProjectSettings.globalize_path(rel_path)
	if not FileAccess.file_exists(abs_path):
		return {"ok": false, "empty": true, "exists": false, "error": "save:empty", "meta": {}, "world": {}}
	var raw: String = FileAccess.get_file_as_string(abs_path)
	if raw.strip_edges() == "":
		return {"ok": false, "empty": false, "exists": true, "error": "save:corrupt", "meta": {}, "world": {}}
	var parser := JSON.new()
	if parser.parse(raw) != OK:
		return {"ok": false, "empty": false, "exists": true, "error": "save:corrupt", "meta": {}, "world": {}}
	var parsed: Variant = parser.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "empty": false, "exists": true, "error": "save:corrupt", "meta": {}, "world": {}}
	if str(parsed.get("format", "")) != FORMAT_NAME:
		return {"ok": false, "empty": false, "exists": true, "error": "save:corrupt", "meta": {}, "world": {}}
	var fv: Variant = parsed.get("format_version", null)
	if typeof(fv) != TYPE_FLOAT and typeof(fv) != TYPE_INT:
		return {"ok": false, "empty": false, "exists": true, "error": "save:corrupt", "meta": {}, "world": {}}
	if int(fv) != FORMAT_VERSION:
		return {"ok": false, "empty": false, "exists": true, "error": "save:unsupported_version", "meta": {}, "world": {}}
	if typeof(parsed.get("meta")) != TYPE_DICTIONARY or typeof(parsed.get("world")) != TYPE_DICTIONARY:
		return {"ok": false, "empty": false, "exists": true, "error": "save:corrupt", "meta": {}, "world": {}}
	var meta: Dictionary = parsed["meta"]
	if str(meta.get("slot", "")) != slot:
		return {"ok": false, "empty": false, "exists": true, "error": "save:corrupt", "meta": {}, "world": {}}
	var probe = WorldScript.new()
	if not probe.restore_from_save_dict(parsed["world"]):
		return {"ok": false, "empty": false, "exists": true, "error": "save:corrupt", "meta": {}, "world": {}}
	return {"ok": true, "empty": false, "exists": true, "error": "", "meta": meta, "world": parsed["world"]}


## 读取并返回已恢复的 SimWorld 实例（调用方负责挂到渲染/HUD）。
static func load_world(dir: String, slot: String) -> Dictionary:
	var res: Dictionary = read_slot(dir, slot)
	if not bool(res.get("ok", false)):
		return {"ok": false, "empty": bool(res.get("empty", false)), "error": str(res.get("error", "save:corrupt")), "meta": {}, "world": null}
	var w = WorldScript.new()
	if not w.restore_from_save_dict(res["world"]):
		return {"ok": false, "empty": false, "error": "save:corrupt", "meta": {}, "world": null}
	return {"ok": true, "empty": false, "error": "", "meta": res["meta"], "world": w}


static func list_slots(dir: String) -> Array:
	var out: Array = []
	for slot in ALL_SLOTS:
		var res: Dictionary = read_slot(dir, slot)
		out.append({
			"slot": slot, "kind": slot_kind(slot),
			"exists": bool(res.get("exists", false)),
			"ok": bool(res.get("ok", false)),
			"empty": bool(res.get("empty", false)),
			"error": str(res.get("error", "")),
			"meta": res.get("meta", {}),
		})
	return out


static func slot_status(slot_info: Dictionary) -> String:
	if bool(slot_info.get("ok", false)):
		return "ok"
	if bool(slot_info.get("empty", false)):
		return "empty"
	return "error"


static func delete_slot(dir: String, slot: String) -> bool:
	if not is_known_slot(slot):
		return false
	var abs_path: String = ProjectSettings.globalize_path(slot_path(dir, slot))
	if not FileAccess.file_exists(abs_path):
		return true
	return DirAccess.remove_absolute(abs_path) == OK
