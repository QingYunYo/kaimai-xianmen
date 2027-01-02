extends RefCounted

const World := preload("res://scripts/sim/sim_world.gd")
const Route := preload("res://scripts/sim/belt_route.gd")
const A := Vector2i(10, 10)
const B := Vector2i(14, 10)
var passed := 0
var failed := 0
var world := World.new()
var route := Route.new()


func _check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + message)


func _building(kind: String, origin: Vector2i) -> void:
	var b := world._make_building(kind, origin)
	world.buildings.append(b)
	for tile in world.footprint_cells(kind, origin):
		world.occupied[tile] = b


func run_all(_tree: SceneTree = null) -> int:
	world.realm_fog_revealed = Rect2i(5, 5, 15, 15)
	world.occupied.clear()
	world.buildings.clear()
	route.begin(world, A, Vector2i.UP, "left")
	_check(route.tiles.get(A) == {"dir": Vector2i.UP, "shape": "left"}, "空地单击保留手选")
	world.place_belt(A, Vector2i.LEFT, "right")
	world.belts[A].item = "qi"
	route.begin(world, A, Vector2i.DOWN, "straight")
	_check(route.tiles.is_empty(), "单击旧砖不改写")
	route.extend(world, B)
	_check(route.tiles.get(A) == {"dir": Vector2i.RIGHT, "shape": "straight"}, "拖动起点覆盖旧砖")
	route.extend(world, B + Vector2i(1, 3))
	_check(route.path.has(B + Vector2i.RIGHT) and route.tiles.get(B + Vector2i.RIGHT, {}).get("shape") == "left", "跳格续上次方向再转弯")
	route.extend(world, A)
	_check(route.path == [A] and route.tiles.is_empty() and route.ports.is_empty(), "跨弯回退到起点清空预览")
	_check(world.belts.size() == 1 and world.belts[A].dir == Vector2i.LEFT and world.belts[A].item == "qi", "预览与回退均不写世界")
	route.extend(world, A + Vector2i(2, 3))
	_check(route.path.size() == 6 and route.path.has(A + Vector2i(0, 3)), "回退后可按长边续拖")
	route.clear()
	_check(route.path.is_empty() and route.tiles.is_empty(), "取消清空规划")
	route.begin(world, Vector2i(20, 10), Vector2i.DOWN, "straight")
	_check(route.path.is_empty(), "不能从迷雾开始")
	_building("lingyan_a", A + Vector2i(0, -2))
	_building("julingzhen", B + Vector2i.DOWN)
	world.sect_first_breakthrough_done = true
	_building("julingshi", B + Vector2i.RIGHT)
	route.begin(world, A, Vector2i.UP, "left")
	route.extend(world, B)
	_check(route.ports == {A + Vector2i.UP: "source", B + Vector2i.DOWN: "target"}, "优先兼容侧边建筑而非不兼容直行建筑")
	_check(route.tiles.get(A, {}).get("shape") == "right" and route.tiles.get(B) == {"dir": Vector2i.DOWN, "shape": "left"}, "首尾转弯精确对接")
	route.extend(world, B + Vector2i.UP)
	_check(route.tiles.get(B, {}).get("dir") == Vector2i.UP and route.ports.size() == 1, "延伸时撤销旧终点吸附")
	route.extend(world, A + Vector2i.RIGHT)
	_check(route.path.size() == 2 and route.tiles.size() == 2, "快速回退移除其后全部预览")
	route.begin(world, A, Vector2i.RIGHT, "straight")
	route.extend(world, Vector2i(13, 6))
	_check(route.path.has(Vector2i(13, 10)) and not route.path.has(A + Vector2i.UP), "长边受阻改走另一条 L 路")
	route.extend(world, Vector2i(13, 4))
	_check(not route.path.has(Vector2i(13, 4)), "禁止拖入迷雾")
	return failed
