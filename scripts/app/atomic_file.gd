extends RefCounted
## 共享原子文本写入：临时文件写入并 flush 成功后，再 rename 到目标文件。
## 返回值遵循 Godot Error 约定（OK=0）；所有目录创建/打开/flush/重命名失败都会回传具体错误码。
## 仅负责文件系统，不依赖 UI / SceneTree，可被存档与设置仓库复用。

const TMP_SUFFIX := ".tmp"


static func write_text(abs_path: String, text: String) -> int:
	if abs_path == "":
		return ERR_INVALID_PARAMETER
	var dir_path: String = abs_path.get_base_dir()
	if dir_path != "":
		var mk: int = DirAccess.make_dir_recursive_absolute(dir_path)
		if mk != OK and not DirAccess.dir_exists_absolute(dir_path):
			return mk
	var tmp_abs: String = abs_path + TMP_SUFFIX
	var f := FileAccess.open(tmp_abs, FileAccess.WRITE)
	if f == null:
		var oe: int = FileAccess.get_open_error()
		return oe if oe != OK else ERR_FILE_CANT_WRITE
	f.store_string(text)
	f.flush()
	var werr: int = f.get_error()
	f.close()
	if werr != OK:
		_remove_if_exists(tmp_abs)
		return werr
	if not FileAccess.file_exists(tmp_abs):
		return ERR_FILE_CANT_WRITE
	var err: int = DirAccess.rename_absolute(tmp_abs, abs_path)
	if err != OK:
		# 某些文件系统不允许 rename 覆盖已有文件：先删旧文件再改名。
		if FileAccess.file_exists(abs_path):
			if DirAccess.remove_absolute(abs_path) == OK:
				err = DirAccess.rename_absolute(tmp_abs, abs_path)
	if err != OK:
		_remove_if_exists(tmp_abs)
	return err


static func _remove_if_exists(abs_path: String) -> void:
	if FileAccess.file_exists(abs_path):
		DirAccess.remove_absolute(abs_path)
