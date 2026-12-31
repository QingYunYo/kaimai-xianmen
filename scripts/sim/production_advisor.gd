extends RefCounted
## 只读产线诊断：把设施停下的原因整理为下一步，不推进模拟、不改库存，也不拼装界面文案。

const Defs := preload("res://scripts/sim/game_defs.gd")


static func diagnose(w, b) -> Dictionary:
	if w == null or b == null or not w.buildings.has(b):
		return {"code": "unavailable"}
	var def: Dictionary = Defs.BUILDING_KINDS.get(b.kind, {})
	if def.is_empty():
		return {"code": "unavailable"}
	match str(def.get("category", "")):
		"source":
			return _diagnose_source(w, b, def)
		"wild", "garden":
			return _diagnose_grower(b, str(def["output"]))
		"vein":
			return _diagnose_vein(w, b)
		"machine":
			return _diagnose_machine(w, b, def)
		"cultivation":
			return _diagnose_cultivation(w, b)
	return {"code": "unavailable"}


static func _diagnose_source(w, b, def: Dictionary) -> Dictionary:
	if b.kind == "lingyan_b" and not w.sect_first_breakthrough_done:
		return {"code": "source_dormant"}
	return _diagnose_grower(b, str(def["output"]))


static func _diagnose_grower(b, item: String) -> Dictionary:
	var have: int = int(b.output_buf.get(item, 0))
	if have >= Defs.OUTPUT_BUFFER_CAP:
		return {"code": "output_full", "item": item, "have": have, "cap": Defs.OUTPUT_BUFFER_CAP}
	return {}


static func _diagnose_vein(w, b) -> Dictionary:
	if not w.vein_awake:
		return {
			"code": "vein_needs_lingshi",
			"have": w.vein_progress,
			"goal": Defs.VEIN_GOAL,
			"remaining": maxi(0, Defs.VEIN_GOAL - int(w.vein_progress)),
		}
	var item: String = str(Defs.BUILDING_KINDS["quanyan"]["output"])
	var have: int = int(b.output_buf.get(item, 0))
	var cap: int = Defs.OUTPUT_BUFFER_CAP
	if w.outflow_belt_count(b) == 0:
		return {"code": "vein_no_outflow", "item": item, "have": have, "cap": cap, "full": have >= cap}
	if have >= cap:
		return {"code": "vein_output_full", "item": item, "have": have, "cap": cap}
	return {}


static func _diagnose_machine(w, b, def: Dictionary) -> Dictionary:
	if b.crafting:
		var active: String = str(b.active_recipe_id) if str(b.active_recipe_id) != "" else str(b.recipe_id)
		if Defs.RECIPES.has(active):
			var rec: Dictionary = Defs.RECIPES[active]
			if b.progress_ticks >= Defs.recipe_period_ticks(rec):
				for item in rec["outputs"].keys():
					if str(item) == Defs.CASKET_OUTPUT and not w.storage_ring.can_add(str(item), int(rec["outputs"][item])):
						return {"code": "machine_ring_full", "item": str(item), "have": w.storage_ring.count(str(item)), "cap": Defs.STORAGE_RING_SLOTS}
		return {}
	var rid: String = str(b.recipe_id)
	if rid == "":
		return {"code": "recipe_unselected"}
	if not Defs.RECIPES.has(rid):
		return {}
	var recipe: Dictionary = Defs.RECIPES[rid]
	var missing: Array[Dictionary] = []
	for item in recipe["inputs"]:
		var have: int = int(b.input_buf.get(item, 0))
		var needed: int = int(recipe["inputs"][item])
		if have < needed:
			missing.append({"item": str(item), "have": have, "need": needed, "shortfall": needed - have})
	var blocked: Array[Dictionary] = []
	for item in recipe["outputs"]:
		var have_out: int = int(b.output_buf.get(item, 0))
		var produced: int = int(recipe["outputs"][item])
		if have_out + produced > Defs.OUTPUT_BUFFER_CAP:
			blocked.append({"item": str(item), "have": have_out, "yield": produced, "cap": Defs.OUTPUT_BUFFER_CAP})
	if missing.is_empty() and blocked.is_empty():
		return {"code": "machine_ready", "recipe": rid}
	return {"code": "machine_idle", "recipe": rid, "missing": missing, "blocked": blocked}


static func _diagnose_cultivation(w, b) -> Dictionary:
	if b.occupant < 0 or b.occupant >= w.disciples.size():
		for d in w.disciples:
			if Defs.CULTIVATION_RULES.has(d.realm_tier):
				return {"code": "cultivation_vacant"}
		return {}
	var d = w.disciples[b.occupant]
	if d.assigned_room != b or d.phase == "breaking":
		return {}
	var rule: Dictionary = Defs.cultivation_rule(d.realm_tier)
	if rule.is_empty():
		return {}
	var daily: String = str(rule["daily_item"])
	var special: String = str(rule["breakthrough_item"])
	if d.cultivation >= int(rule["cap"]):
		if not w.has_breakthrough_slot(d.index):
			return {"code": "cultivation_quota_full", "next_realm": str(rule["next_realm"])}
		return _diagnose_breakthrough(w, b, d.realm_tier, special)
	if d.phase == "serving" or d.buffer_level > 0:
		return {}
	var pills: int = int(b.input_buf.get(daily, 0))
	if d.realm_tier > 0:
		if pills > 0:
			return {"code": "cultivation_daily_waiting", "item": daily, "have": pills}
		return {"code": "cultivation_needs_daily", "item": daily, "have": pills}
	if pills > 0:
		return {"code": "cultivation_pills_waiting", "have": pills}
	return {"code": "cultivation_needs_juqi", "item": daily, "have": pills}


static func _diagnose_breakthrough(w, b, realm_tier: int, special: String) -> Dictionary:
	if realm_tier == 0 and not w.sect_first_breakthrough_done:
		if w.zhuji_stock > 0:
			return {"code": "cultivation_zhuji_ready"}
		return {"code": "cultivation_needs_zhuji"}
	var stock: int = int(b.input_buf.get(special, 0))
	if stock > 0:
		if realm_tier == 0:
			return {"code": "cultivation_zhuji_ready", "have": stock, "need": 1}
		return {"code": "cultivation_breakthrough_ready", "item": special, "have": stock, "need": 1}
	if realm_tier == 0:
		return {"code": "cultivation_needs_zhuji"}
	return {"code": "cultivation_needs_breakthrough", "item": special}
