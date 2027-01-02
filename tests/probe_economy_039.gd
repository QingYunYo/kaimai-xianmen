extends SceneTree

const World = preload("res://scripts/sim/sim_world.gd")
const Defs = preload("res://scripts/sim/game_defs.gd")

func _initialize() -> void:
	var failed := 0
	for mode in ["direct", "idle", "station"]:
		if not run_case(mode):
			printerr("FAILED ", mode)
			failed += 1
	print("economy failures=", failed)
	quit(1 if failed else 0)

# Endpoints are occupied building cells, not belt tiles.
func connect_line(w, points: Array) -> bool:
	var tile: Vector2i = points[0]
	var previous := Vector2i.ZERO
	for target: Vector2i in points.slice(1):
		var direction := (target - tile).sign()
		if not Defs.is_cardinal(direction):
			return false
		while tile != target:
			if previous != Vector2i.ZERO:
				if not w.place_belt(tile, direction, Defs.belt_shape_for(-previous, direction)):
					printerr("belt failed ", tile)
					return false
			previous = direction
			tile += direction
	return true

func run_case(mode: String) -> bool:
	var w = World.new()
	var still = w.place_building("julingzhen", Vector2i(35,18))
	var furnace = w.place_building("danlu", Vector2i(33,22))
	var room = w.place_building("xiulian", Vector2i(33,27))
	if not still or not w.set_danlu_recipe(furnace,"juqi_dan") or not w.assign_disciple(0,room):
		return false
	for line in [
		[Vector2i(31,16),Vector2i(34,16),Vector2i(34,18),Vector2i(35,18)],
		[Vector2i(35,19),Vector2i(35,21),Vector2i(34,21),Vector2i(34,22)],
		[Vector2i(25,28),Vector2i(25,29),Vector2i(32,29),Vector2i(32,23),Vector2i(33,23)],
		[Vector2i(37,28),Vector2i(40,28),Vector2i(40,22),Vector2i(34,22)],
		[Vector2i(34,23),Vector2i(34,27)]]:
		if not connect_line(w,line):
			return false
	var days := {}
	var full_ticks := {}
	var peak := 0
	var waiting := 0
	var to_foundation := mode != "direct"
	for tick in range(1,6001):
		w.step_tick()
		w.drain_events()
		var day := Defs.ticks_to_days(tick)
		for b in w.buildings:
			for item in b.output_buf:
				if b.output_buf[item] >= Defs.OUTPUT_BUFFER_CAP:
					var key: String = str(b.origin) + item
					full_ticks[key] = full_ticks.get(key,0) + 1
		if w.disciples[0].waiting_for_pill:
			waiting += 1
		if not w.sect_first_breakthrough_done:
			continue
		if not days.has("first"):
			days.first = day
			print(mode," first=",day," stats=",w.stats," ring=",w.storage_ring.to_save())
			if not connect_line(w,[Vector2i(32,11),Vector2i(29,11),Vector2i(29,22),Vector2i(33,22)]):
				return false
			if not connect_line(w,[Vector2i(28,36),Vector2i(35,36),Vector2i(35,23),Vector2i(34,23)]):
				return false
			if to_foundation:
				if not w.assign_disciple(1,room) or not w.place_building("julingzhen",Vector2i(45,19)) or not w.place_building("julingshi",Vector2i(45,23)):
					return false
				for y in [17,21,25]:
					if not connect_line(w,[Vector2i(45,y-1),Vector2i(45,y+2)]):
						return false
		if to_foundation and w.disciples[1].realm_tier == 1 and not days.has("second"):
			days.second = day
			if not w.place_building(Defs.WENDAO_KIND,Vector2i(45,27)):
				return false
		if (not to_foundation or days.has("second")) and not days.has("resume"):
			if not w.assign_disciple(0,room):
				return false
			days.resume = day
		if w.disciples.size() > 2 and not days.has("recruit"):
			days.recruit = day
			if mode == "station" and not w.station_disciple(2,furnace):
				return false
			print(mode," recruit=",day," root=",w.disciple_root_at(2)," tier=",w.disciples[2].realm_tier," progress=",w.disciples[2].cultivation," furnace=",w.building_bonus_detail(furnace))
		var recipe := "peiyuan_dan"
		if to_foundation and w.stats.juqi_dan < 20:
			recipe = "juqi_dan"
		elif to_foundation and w.stats.zhuji_dan_crafted < 1:
			recipe = "zhuji_dan"
		elif w.stats.peiyuan_dan_crafted >= 12:
			recipe = "ningjin_dan"
		if furnace.recipe_id != recipe and not furnace.crafting:
			if not w.set_danlu_recipe(furnace,recipe):
				printerr(w.danlu_recipe_block_reason(furnace,recipe))
				return false
			days[recipe] = day
			print(mode," switch=",day," ",recipe," ring=",w.storage_ring.to_save())
		peak = maxi(peak,w.storage_ring.used_slots())
		if w.stats.jindan_breakthroughs == 1 or tick == 6000:
			days.end = day
			print(mode," days=",days," stats=",w.stats," full_ticks=",full_ticks," wait_ticks=",waiting," peak_slots=",peak," in=",furnace.input_buf," out=",furnace.output_buf," room=",room.input_buf)
			if mode == "direct":
				var lane := []
				for y in range(24,27):
					lane.append(w.belts[Vector2i(34,y)].item)
				print("direct old pills on shared lane=",lane)
				return tick == 6000 and lane.count("juqi_dan") == 3 and furnace.output_buf.peiyuan_dan == Defs.OUTPUT_BUFFER_CAP and w.stats.peiyuan_dan_consumed == 0
			return w.disciples[0].realm_tier == 2 and days.has("recruit") and w.stats.ningjin_dan_consumed == 1
	return false
