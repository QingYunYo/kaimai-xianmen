extends RefCounted
## 原创「开脉 · 青玉灵印」应用图标：运行时引用、像素母版、小尺寸重绘、ICO与可复现生成器。

const BRAND := "res://assets/brand/"
const SVG_SHA := "455880a944e241d59057778b0b4e5a097e118fd40d1ce27b1e9fb5317b5e54d6"
const ICO_SHA := "24cd6660319fa8b92a4948b74c9f7eced06214724f10f78d34df2096ee61ff92"

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _read_text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func _png(path: String) -> Image:
	var image := Image.new()
	var err: int = image.load(ProjectSettings.globalize_path(path))
	_check(err == OK and not image.is_empty(), "可解码品牌图像 " + path.get_file())
	return image


func _test_wiring() -> void:
	_check(str(ProjectSettings.get_setting("application/config/icon")) == BRAND + "kaishan_icon.svg", "项目运行时图标指向原创青玉灵印矢量母版")
	var preset: String = _read_text("res://export_presets.cfg")
	_check(preset.contains('application/icon="res://assets/brand/kaishan_icon.ico"') and preset.contains("application/modify_resources=true"), "Windows 导出预设用原创多尺寸 ICO 写入可执行文件资源")
	var svg: String = _read_text(BRAND + "kaishan_icon.svg")
	_check(FileAccess.get_sha256(BRAND + "kaishan_icon.svg") == SVG_SHA and svg.contains('viewBox="0 0 64 64"') and svg.contains('shape-rendering="crispEdges"'), "运行时 SVG 是定稿的硬边 64×64 矢量像素版本")
	_check(svg.count("<rect") == 1343 and not svg.contains("<text") and not svg.contains("<image") and not svg.to_lower().contains("#478cbf"), "图标由内嵌原创矩形组成，无字体、位图、网络依赖或 Godot 默认机器人配色")
	_check(FileAccess.get_sha256("res://icon.svg") == SVG_SHA and _read_text("res://icon.svg") == svg, "根目录 icon.svg 就是同一份原创青玉灵印，不留默认 Godot 占位")
	var script: String = _read_text("res://tools/art/brand_icon.py")
	_check(script.contains("KAI_MASTER") and script.contains("MAI_MASTER") and script.contains("def build_32") and script.contains("def build_16") and script.contains("def make_svg"), "原创点阵、32/16独立重绘与矢量输出均由可复现生成器保存")


func _test_pngs() -> void:
	var expected := {"kaishan_icon_64.png": [64, 17, "059aeae35687c79781245358ac88ffafe1f97eea9f7fa75d5a137406e88df0d4"], "kaishan_icon_32.png": [32, 16, "56e1a0e83603de024476e52a74c9603821dea138e4fd9668635a3819886e15fc"], "kaishan_icon_16.png": [16, 14, "635cb93c97853a6ee1685a01b03e85d964ff64fbdfdac1567d383a439642c65d"]}
	for name in expected:
		var spec: Array = expected[name]
		var img: Image = _png(BRAND + name)
		var colors: Dictionary = {}
		var opaque: bool = true
		for y in range(img.get_height()):
			for x in range(img.get_width()):
				var c: Color = img.get_pixel(x, y)
				if c.a8 != 255:
					opaque = false
				colors[c.to_html(false)] = true
		_check(img.get_size() == Vector2i(int(spec[0]), int(spec[0])) and img.get_format() == Image.FORMAT_RGBA8, "%s：%d×%d RGBA 原生像素图" % [name, spec[0], spec[0]])
		_check(opaque and colors.size() == int(spec[1]), "%s：完全不透明，使用 %d 色固定色板" % [name, spec[1]])
		_check(FileAccess.get_sha256(BRAND + name) == str(spec[2]), name + " 与定稿哈希一致")
	var master: Image = _png(BRAND + "kaishan_icon_64.png")
	var palette: Dictionary = {}
	for y in range(64):
		for x in range(64):
			palette[master.get_pixel(x, y).to_html(false)] = true
	_check(palette.has("ffd778") and palette.has("f2b24c") and palette.has("67e8c4") and palette.has("32c3a8") and palette.has("05171e"), "母版含暖金「开」、青玉薄荷「脉」与深墨青底的核心色阶")
	for name in ["kaishan_icon_256.png", "kaishan_icon_512.png"]:
		var im: Image = _png(BRAND + name)
		_check(im.get_width() == im.get_height() and im.get_width() in [256, 512] and im.get_format() == Image.FORMAT_RGBA8, name + " 可直接作高分辨率应用图标")


func _test_ico() -> void:
	var path: String = BRAND + "kaishan_icon.ico"
	var data: PackedByteArray = FileAccess.get_file_as_bytes(path)
	_check(FileAccess.get_sha256(path) == ICO_SHA and data.size() == 9426, "ICO 与定稿字节一致")
	if data.size() < 6:
		return
	var expected: Array = [16, 24, 32, 48, 64, 128, 256]
	var count: int = data.decode_u16(4)
	_check(data.decode_u16(0) == 0 and data.decode_u16(2) == 1 and count == expected.size(), "ICO 头为 7 个小端图标目录项")
	var all_frames: bool = true
	for i in range(mini(count, expected.size())):
		var at: int = 6 + i * 16
		var w: int = 256 if data[at] == 0 else int(data[at])
		var h: int = 256 if data[at + 1] == 0 else int(data[at + 1])
		var bits: int = data.decode_u16(at + 6)
		var length: int = data.decode_u32(at + 8)
		var offset: int = data.decode_u32(at + 12)
		var is_png: bool = offset + length <= data.size() and data.slice(offset, offset + 8) == PackedByteArray([137, 80, 78, 71, 13, 10, 26, 10])
		var png_w: int = (data[offset + 16] << 24) | (data[offset + 17] << 16) | (data[offset + 18] << 8) | data[offset + 19]
		var png_h: int = (data[offset + 20] << 24) | (data[offset + 21] << 16) | (data[offset + 22] << 8) | data[offset + 23]
		if w != int(expected[i]) or h != w or bits != 32 or not is_png or png_w != w or png_h != h:
			all_frames = false
	_check(all_frames, "ICO 七帧均为声明的 32 位 RGBA PNG，16/24/32/48/64/128/256 齐全且无矢量缩放糊边")


func _test_previews() -> void:
	var expected := {"kaishan-icon-jade-seal.png": [Vector2i(1360, 900), "9c58ebbc52ef5fcf4a67384c8e0f755c525997a2618b1af4f7d0afc78733710b"], "kaishan-icon-sizes.png": [Vector2i(1320, 1010), "e50010292826c5a2411e4bbc1a05dfd66efe14baaba925096e5bc8d8a9a4436d"]}
	for name in expected:
		var path: String = "res://docs/screenshots/" + name
		var im: Image = _png(path)
		_check(im.get_size() == expected[name][0] and FileAccess.get_sha256(path) == expected[name][1], name + " 为可复现的尺寸与多底色审阅图")


func run_all(_tree: SceneTree) -> int:
	_test_wiring()
	_test_pngs()
	_test_ico()
	_test_previews()
	return failed
