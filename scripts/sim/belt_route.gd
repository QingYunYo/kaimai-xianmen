extends RefCounted

const Defs := preload("res://scripts/sim/game_defs.gd")
const DIRS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]

var path: Array[Vector2i] = []
var tiles: Dictionary = {}
var ports: Dictionary = {}


func clear() -> void:
	path.clear()
	tiles.clear()
	ports.clear()


func begin(world, tile: Vector2i, dir: Vector2i, shape: String) -> void:
	clear()
	if not world.can_place_belt(tile):
		return
	path.append(tile)
	if not world.belts.has(tile):
		tiles[tile] = {"dir": dir, "shape": shape}


func extend(world, tile: Vector2i) -> bool:
	if path.is_empty() or tile == path[-1]:
		return false
	var index := path.find(tile)
	if index >= 0:
		path.resize(index + 1)
	else:
		var delta := tile - path[-1]
		var horizontal := absi(delta.x) >= absi(delta.y)
		if path.size() > 1:
			var last := path[-1] - path[-2]
			if last.x * delta.x + last.y * delta.y > 0:
				horizontal = last.x != 0
		var steps := _segment(world, tile, horizontal)
		if delta.x and delta.y and steps[-1] != tile:
			var other := _segment(world, tile, not horizontal)
			if other.size() > steps.size():
				steps = other
		if steps.size() == 1:
			return false
		for i in range(1, steps.size()):
			var previous := path.find(steps[i])
			if previous >= 0:
				path.resize(previous + 1)
			else:
				path.append(steps[i])
	_rebuild(world)
	return true


func _segment(world, tile: Vector2i, horizontal: bool) -> Array[Vector2i]:
	var current := path[-1]
	var result: Array[Vector2i] = [current]
	var corner := Vector2i(tile.x, current.y) if horizontal else Vector2i(current.x, tile.y)
	for goal: Vector2i in [corner, tile]:
		var step := (goal - current).sign()
		while current != goal:
			current += step
			if not world.can_place_belt(current):
				return result
			result.append(current)
	return result


func _rebuild(world) -> void:
	tiles.clear()
	ports.clear()
	if path.size() < 2:
		return
	var entry := path[0] - path[1]
	var exit := path[-1] - path[-2]
	var sources := _neighbors(world, path[0], entry, true)
	var targets := _neighbors(world, path[-1], exit, false)
	var best := -1
	var best_entry := entry
	var best_exit := exit
	for source: Vector2i in sources:
		for target: Vector2i in targets:
			var score := int(source == entry) + int(target == exit)
			for item in sources[source]:
				if targets[target].has(item):
					score += 3
					break
			if score > best:
				best = score
				best_entry = source
				best_exit = target
	if not sources[best_entry].is_empty():
		ports[path[0] + best_entry] = "source"
	elif world.belts.has(path[0]):
		var old = world.belts[path[0]]
		var previous := Defs.belt_entry_dir(old.dir, old.shape)
		var upstream = world.belts.get(path[0] + previous)
		if previous != -entry and upstream != null and upstream.dir == -previous:
			best_entry = previous
	if not targets[best_exit].is_empty():
		if ports.has(path[0] + best_entry) and world.building_at(path[0] + best_entry) == world.building_at(path[-1] + best_exit):
			best_exit = exit
		else:
			ports[path[-1] + best_exit] = "target"
	_set_tiles(best_entry, best_exit)


func _set_tiles(entry: Vector2i, exit: Vector2i) -> void:
	for i in path.size():
		var dir := path[i + 1] - path[i] if i + 1 < path.size() else exit
		tiles[path[i]] = {"dir": dir, "shape": Defs.belt_shape_for(entry, dir)}
		entry = -dir


func _neighbors(world, tile: Vector2i, straight: Vector2i, output: bool) -> Dictionary:
	var options := {}
	for side in DIRS:
		if side == -straight or world.is_realm_fogged(tile + side):
			continue
		var b = world.building_at(tile + side)
		if b == null or world.is_building_locked(b):
			continue
		var items := _items(world, b, output)
		if not items.is_empty():
			options[side] = items
	if options.is_empty():
		options[straight] = []
	return options


func _items(world, b, output: bool) -> Array:
	var definition: Dictionary = Defs.BUILDING_KINDS[b.kind]
	match definition.category:
		"vein":
			if not world.vein_awake:
				return [] if output else ["lingshi"]
		"wendao":
			return [] if output else ["lingshi"]
		"machine":
			if not output:
				return world._accepted_for(b).keys()
			var recipe: Dictionary = Defs.RECIPES.get(b.recipe_id, {})
			var items: Array = recipe.get("outputs", {}).keys()
			for item in b.output_buf:
				if b.output_buf[item] > 0 and not items.has(item):
					items.append(item)
			items.erase(Defs.CASKET_OUTPUT)
			return items
	return b.output_buf.keys() if output else b.input_buf.keys()
