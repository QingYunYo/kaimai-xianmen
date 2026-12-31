extends RefCounted
## 营造匣入戒与拆建回收：单一实物账本、满戒暂存、原子退料与旧档迁移。

const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")
const StorageRingScript := preload("res://scripts/sim/storage_ring.gd")
const ProductionAdvisor := preload("res://scripts/sim/production_advisor.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")
const Loc := preload("res://scripts/i18n.gd")

# 炼气开放区 START 内的空闲地块（避开灵眼·甲与青芽圃）。
const A := Vector2i(28, 24)
const B := Vector2i(32, 24)
const TEST_DIR := "res://_tmp/casket_ledger_ui"
const SETTINGS_PATH := "res://_tmp/casket_ledger_ui_settings.json"

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _event_count(w, type_name: String) -> int:
	var n: int = 0
	for ev in w.events:
		if str(ev.get("type", "")) == type_name:
			n += 1
	return n


func _last_event(w, type_name: String) -> Dictionary:
	for i in range(w.events.size() - 1, -1, -1):
		if str(w.events[i].get("type", "")) == type_name:
			return w.events[i]
	return {}


func _fill_ring(w, casket_amount: int = 100) -> void:
	var ids: Array = Defs.ITEMS.keys()
	w.storage_ring.clear()
	for i in ids.size():
		w.storage_ring.items[str(ids[i])] = 300 if i < 2 else 200
	w.storage_ring.items[Defs.CASKET_OUTPUT] = casket_amount


func _free_one_regular_slot(w) -> void:
	var ids: Array = Defs.ITEMS.keys()
	for i in range(2, ids.size()):
		if int(w.storage_ring.items.get(str(ids[i]), 0)) == 200:
			w.storage_ring.items[str(ids[i])] = 100
			return


func _test_ring_rules() -> void:
	var ring := StorageRingScript.new()
	var c: String = Defs.CASKET_OUTPUT
	_check(Defs.is_storable_item(c) and not Defs.is_storable_item("unknown") and not Defs.ITEMS.has(c), "营造匣是戒指可存的真实物品，但不混入丹材图鉴与丹方物品表")
	_check(ring.add(c, 100) and ring.used_slots() == 1 and ring.max_addable(c) == 2400, "一百枚凡阶营造匣占一格，余下恰可再收2400枚")
	_check(ring.add(c, 1) and ring.count(c) == 101 and ring.used_slots() == 2 and ring.max_addable(c) == 2399, "跨过整百才另开一格，可入库上限随真实余量计算")
	_check(not ring.add("not_an_item", 1) and not ring.can_add_many({c: true}) and not ring.can_add_many({c: 1.5}), "未知物品与非整数数量仍被拒绝")
	_check(not ring.restore({c: 1}, false) and ring.count(c) == 101, "旧版戒指读取不许混入营造匣，失败不覆盖有效库存")
	_check(ring.restore({c: 100}) and ring.count(c) == 100 and ring.used_slots() == 1, "新版戒指可恢复营造匣堆叠")
	_check(not ring.restore({c: 2501}) and not ring.adopt_legacy_caskets(-1), "超容量新档与负遗产被拒绝")
	var regular := StorageRingScript.new()
	var ids: Array = Defs.ITEMS.keys()
	for i in ids.size():
		regular.items[str(ids[i])] = 300 if i < 3 else 200
	_check(regular.used_slots() == 25 and regular.adopt_legacy_caskets(12) and regular.used_slots() == 26 and regular.free_slots() == 0, "旧钱包并入满戒时暂许超格，保留原物与十二枚旧匣")
	_check(regular.max_addable(c) == 88 and regular.can_add(c, 88) and not regular.can_add(c, 89), "旧档超格时仅可补满已有匣堆，不能另开新堆")


func _test_new_game_and_placement() -> void:
	var w = SimWorld.new()
	_check(SimWorld.SAVE_SCHEMA == 14 and SimWorld.ROTATION_SCHEMA == 7 and SimWorld.CASKET_RING_SCHEMA == 8 and w.casket_count() == 6 and w.pending_caskets == 0 and w.storage_ring.used_slots() == 1, "新局把六枚初赠营造匣放入真实库存并只占一格")
	var saved: Dictionary = w.to_save_dict()
	_check(int(saved["schema"]) == SimWorld.SAVE_SCHEMA and int(saved["schema"]) == 14 and not saved.has("creation_caskets") and saved.has("pending_caskets") and int(saved["storage_ring"][Defs.CASKET_OUTPUT]) == 6, "新档只保存储物戒与待入账数，没有并行的旧匣库字段")
	var furnace = w.place_building("danlu", A)
	_check(furnace != null and w.casket_count() == 5 and w.storage_ring.used_slots() == 1, "落成扣的是戒中一枚入账营造匣")
	_check(w.place_building("danlu", A) == null and w.casket_count() == 5, "占用格落位失败不扣匣")
	var empty = SimWorld.new()
	empty.storage_ring.items.erase(Defs.CASKET_OUTPUT)
	var before_count: int = empty.buildings.size()
	_check(not empty.can_afford_building("danlu") and empty.place_building("danlu", A) == null and empty.buildings.size() == before_count, "戒中没有营造匣即使地块空闲也不能赊建")


func _test_workshop_stall() -> Array:
	var w = SimWorld.new()
	w.stats["wendao_built"] = 1
	w.storage_ring.add("lingshi", 2)
	var ws = w.place_building(Defs.TIANGONG_KIND, B)
	_check(ws != null and w.casket_count() == 5, "天工阁从真实库存扣一枚后落成")
	_check(w.return_ring_item(ws, "lingshi") and w.return_ring_item(ws, "lingshi"), "逐份送回两份灵石作为一炉真实投入")
	var period: int = Defs.recipe_period_ticks(Defs.RECIPES["zaoxia"])
	w.step_tick()
	_check(ws.crafting and ws.progress_ticks == 1 and w.storage_ring.count("lingshi") == 0 and ws.input_buf.get("lingshi", 0) == 0, "开工时消耗炉前两份灵石")
	_fill_ring(w, 100)
	w.events.clear()
	for i in range(period):
		if ws.crafting and ws.progress_ticks < period:
			w.step_tick()
	_check(ws.crafting and ws.progress_ticks == period and w.storage_ring.used_slots() == 25 and int(w.stats["caskets_crafted"]) == 0 and int(ws.total_produced.get(Defs.CASKET_OUTPUT, 0)) == 0, "炼成遇满戒时停在已炼成状态，不计制作统计也不丢进度")
	_check(w.casket_count() == 100 and int(ws.output_buf.get(Defs.CASKET_OUTPUT, 0)) == 0 and _event_count(w, "casket_crafted") == 0, "未入戒的匣不计入余额、不塞入普通出料缓冲、不发礼成事件")
	var advice: Dictionary = ProductionAdvisor.diagnose(w, ws)
	_check(str(advice.get("code", "")) == "machine_ring_full" and str(advice.get("item", "")) == Defs.CASKET_OUTPUT and int(advice.get("have", -1)) == 100 and int(advice.get("cap", -1)) == 25, "只读诊断准确指出戒内同类堆已满与真实容量")
	for i in range(3):
		w.step_tick()
	_check(ws.crafting and ws.progress_ticks == period and w.casket_count() == 100 and int(w.stats["caskets_crafted"]) == 0, "持续等待不重复推进、不重复发奖")
	var stalled_snapshot: Dictionary = w.to_save_dict().duplicate(true)
	w.storage_ring.items[str(Defs.ITEMS.keys()[0])] = 100
	w.step_tick()
	var ev: Dictionary = _last_event(w, "casket_crafted")
	_check(not ws.crafting and ws.progress_ticks == 0 and ws.active_recipe_id == "" and w.casket_count() == 101 and w.storage_ring.used_slots() == 24, "出现空位后的次日自动入戒一枚并恢复空闲")
	_check(int(w.stats["caskets_crafted"]) == 1 and int(ws.total_produced[Defs.CASKET_OUTPUT]) == 1 and int(ws.output_buf.get(Defs.CASKET_OUTPUT, 0)) == 0 and int(ev.get("amount", 0)) == 1 and ev.get("origin", Vector2i.ZERO) == B, "完成时只记一次实物入戒与制作，礼成事件注明数量与位置")
	var topped = SimWorld.new()
	topped.stats["wendao_built"] = 1
	topped.storage_ring.add("lingshi", 2)
	var ws2 = topped.place_building(Defs.TIANGONG_KIND, B)
	topped.return_ring_item(ws2, "lingshi")
	topped.return_ring_item(ws2, "lingshi")
	topped.step_tick()
	_fill_ring(topped, 99)
	_check(topped.storage_ring.used_slots() == 25 and topped.storage_ring.free_slots() == 0 and topped.storage_ring.can_add(Defs.CASKET_OUTPUT, 1), "没有空格但现有匣堆未满时仍可接纳入库")
	for i in range(period):
		if ws2.crafting:
			topped.step_tick()
	_check(not ws2.crafting and topped.casket_count() == 100 and topped.storage_ring.used_slots() == 25 and str(ProductionAdvisor.diagnose(topped, ws2).get("code", "")) == "machine_idle", "补满已有匣堆不要求额外空格，完成后回到普通待料而非误报满戒")
	return [stalled_snapshot]


func _test_pending_and_rewards() -> void:
	var w = SimWorld.new()
	_fill_ring(w, 100)
	w.events.clear()
	w._grant_caskets(150)
	_check(w.casket_count() == 100 and w.pending_caskets == 150, "戒指全满时礼匣进入待入账，不计为可花费余额")
	var wait_ev: Dictionary = _last_event(w, "casket_reward_waiting")
	_check(_event_count(w, "casket_reward_waiting") == 1 and int(wait_ev.get("amount", 0)) == 150, "待入账礼匣发等待事件，告知尚未入库的真实数量")
	w.events.clear()
	w.step_tick()
	_check(w.pending_caskets == 150 and w.casket_count() == 100 and _event_count(w, "casket_reward_waiting") == 0, "没有空间时等待礼匣原样保留，不逐刻重复催促")
	_free_one_regular_slot(w)
	w.events.clear()
	w.step_tick()
	var partial: Dictionary = _last_event(w, "casket_reward_stored")
	_check(w.casket_count() == 200 and w.pending_caskets == 50 and w.storage_ring.used_slots() == 25, "只腾一格时先入账一百枚，其余五十枚继续等待")
	_check(int(partial.get("amount", 0)) == 100 and int(partial.get("remaining", -1)) == 50, "部分入账回执同时报入账数与仍未入账数")
	w.events.clear()
	w.step_tick()
	_check(w.casket_count() == 200 and w.pending_caskets == 50 and w.events.filter(func(ev): return str(ev.get("type", "")).begins_with("casket_reward")).is_empty(), "再次满仓暂停入账，不发出误导性的完成回执")
	_free_one_regular_slot(w)
	w.events.clear()
	w.step_tick()
	var done: Dictionary = _last_event(w, "casket_reward_stored")
	_check(w.casket_count() == 250 and w.pending_caskets == 0 and w.storage_ring.used_slots() == 25 and int(done.get("amount", 0)) == 50 and int(done.get("remaining", -1)) == 0, "再腾一格后剩余礼匣全部入账，精确标记归零")
	_check(w.place_building("danlu", A) != null and w.casket_count() == 249 and w.pending_caskets == 0, "入账后的礼匣确实可作建造余额，与炼出的营造匣没有两套价值")


func _test_demolition_refunds() -> void:
	var w = SimWorld.new()
	var room = w.place_building("xiulian", A)
	var d = w.disciples[0]
	_check(room != null and w.assign_disciple(d.index, room) and w.casket_count() == 5, "建立带修炼弟子的拆除样板")
	room.input_buf["juqi_dan"] = 3
	w.step_tick()
	_check(d.buffer_level == 1 and int(room.input_buf["juqi_dan"]) == 2 and d.phase == "serving", "修炼室真实取一枚入弟子服丹缓冲，其余仍存室前")
	var cultivation_before: int = int(d.cultivation)
	w.events.clear()
	_check(w.building_removal_block_reason(A) == "" and w.remove_building_at(A), "非破境占用室可整座拆除")
	_check(w.casket_count() == 6 and w.storage_ring.count("juqi_dan") == 3 and w.storage_ring.used_slots() == 2, "拆室返还营造匣，并把室前两份与弟子手持一份聚气丹一起收入戒内")
	_check(d.buffer_level == 0 and d.assigned_room == null and d.phase == "idle" and not d.waiting_for_pill and int(d.cultivation) == cultivation_before, "召回时清弟子丹药缓冲防复制，保留其修为与待命身份")
	_check(w.building_at(A) == null and not w.occupied.has(A) and not w.buildings.has(room), "拆卸清除整栋建筑及占用格")

	var machine_world = SimWorld.new()
	var furnace = machine_world.place_building("danlu", A)
	_check(furnace != null and machine_world.set_danlu_recipe(furnace, "juqi_dan") and machine_world.casket_count() == 5, "建立正在炼制聚气丹的丹炉样板")
	furnace.input_buf["lingye"] = 3
	furnace.input_buf["qingya_cao"] = 2
	furnace.output_buf["juqi_dan"] = 1
	machine_world.step_tick()
	_check(furnace.crafting and furnace.progress_ticks == 1 and int(furnace.input_buf["lingye"]) == 2 and int(furnace.input_buf["qingya_cao"]) == 1, "开炉实际扣过一炉的灵液与青芽草，留下多余原料和已成丹")
	machine_world.events.clear()
	_check(machine_world.remove_building_at(A), "含在炼批次与成品的丹炉可拆除并整栋结算")
	_check(machine_world.casket_count() == 6 and machine_world.storage_ring.count("lingye") == 3 and machine_world.storage_ring.count("qingya_cao") == 2 and machine_world.storage_ring.count("juqi_dan") == 1 and machine_world.storage_ring.used_slots() == 4, "退还在炼整炉投入、炉前余料、炉内成品与建炉营造匣，各自恰一份")
	_check(machine_world.building_at(A) == null and not machine_world.occupied.has(A), "成功退款后建筑与占用表一并清除")

	var blocked = SimWorld.new()
	var furnace2 = blocked.place_building("danlu", A)
	blocked.set_danlu_recipe(furnace2, "juqi_dan")
	furnace2.input_buf["lingye"] = 3
	furnace2.input_buf["qingya_cao"] = 2
	furnace2.output_buf["juqi_dan"] = 1
	blocked.step_tick()
	_fill_ring(blocked, 100)
	var ring_before: Dictionary = blocked.storage_ring.to_save()
	var input_before: Dictionary = furnace2.input_buf.duplicate(true)
	var output_before: Dictionary = furnace2.output_buf.duplicate(true)
	var stats_before: Dictionary = blocked.stats.duplicate(true)
	_check(blocked.building_removal_block_reason(A) == "ring_full" and not blocked.remove_building_at(A), "戒指无法整笔收下返还物时拒绝拆除")
	_check(blocked.building_at(A) == furnace2 and blocked.occupied.has(A) and blocked.storage_ring.to_save() == ring_before and furnace2.input_buf == input_before and furnace2.output_buf == output_before and blocked.stats == stats_before, "拒绝时建筑、地块、戒指、炉前、成品、统计全部原样，不做部分退款")
	_check(furnace2.crafting and furnace2.progress_ticks == 1 and blocked.casket_count() == 100, "被拒绝的拆炉没有取消或吞掉在炼批次")

	var breaking = SimWorld.new()
	var room2 = breaking.place_building("xiulian", A)
	var candidate = breaking.disciples[1]
	_check(breaking.assign_disciple(candidate.index, room2), "第二位弟子入室用于破境中断保护")
	candidate.cultivation = int(Defs.cultivation_rule(0).cap)
	room2.input_buf["zhuji_dan"] = 1
	breaking.step_tick()
	_check(candidate.phase == "breaking" and room2.occupant == candidate.index, "真实破境演出开始，弟子仍在室内")
	var ring_frozen: Dictionary = breaking.storage_ring.to_save()
	var room_input: Dictionary = room2.input_buf.duplicate(true)
	_check(breaking.building_removal_block_reason(A) == "breaking" and not breaking.remove_building_at(A), "弟子破境演出中拒绝拆迁")
	_check(breaking.building_at(A) == room2 and candidate.assigned_room == room2 and room2.occupant == candidate.index and breaking.storage_ring.to_save() == ring_frozen and room2.input_buf == room_input, "破境拒绝不改变关系、丹药、戒指或破境阶段")

	var garden_world = SimWorld.new()
	garden_world.stats["wendao_built"] = 1
	var garden = garden_world.place_building("qingya_lingpu", A)
	_check(garden != null and garden_world.casket_count() == 5, "凡阶灵圃照常以库存营造匣落成")
	for i in range(60):
		garden_world.step_tick()
	_check(int(garden.output_buf.get("qingya_cao", 0)) == 1, "真实运转一周期后灵圃缓冲区已有一份青芽草")
	_check(garden_world.remove_building_at(A) and garden_world.casket_count() == 6 and garden_world.storage_ring.count("qingya_cao") == 1 and garden_world.building_at(A) == null, "拆灵圃同时收回未取走的青芽草与营造匣，不让产物凭空消失")


func _test_save_and_migration(stalled: Array) -> void:
	var pend = SimWorld.new()
	_fill_ring(pend, 100)
	pend._grant_caskets(150)
	var pend_raw = JSON.parse_string(JSON.stringify(pend.to_save_dict()))
	var restored = SimWorld.new()
	_check(restored.restore_from_save_dict(pend_raw) and restored.casket_count() == 100 and restored.pending_caskets == 150, "JSON往返后戒内营造匣与待入账礼匣数量均保留")
	_check(restored.storage_ring.to_save() == pend.storage_ring.to_save() and restored.storage_ring.used_slots() == 25, "待入账不混进戒指格，库存字典也逐项一致")
	_free_one_regular_slot(restored)
	restored.events.clear()
	restored.step_tick()
	_check(restored.casket_count() == 200 and restored.pending_caskets == 50 and _event_count(restored, "casket_reward_stored") == 1, "读档后腾格可继续分批入账，不会重复领取已入账数量")

	var stalled_raw = JSON.parse_string(JSON.stringify(stalled[0]))
	var resumed = SimWorld.new()
	_check(resumed.restore_from_save_dict(stalled_raw), "天工阁停在已炼成等空位的存档可恢复")
	var ws = resumed.building_at(B)
	_check(ws != null and ws.crafting and ws.progress_ticks == Defs.recipe_period_ticks(Defs.RECIPES["zaoxia"]) and resumed.casket_count() == 100 and int(resumed.stats["caskets_crafted"]) == 0 and str(ProductionAdvisor.diagnose(resumed, ws).get("code", "")) == "machine_ring_full", "读档不丢失待入戒进度，也不凭存档恢复就重复发匣")
	_free_one_regular_slot(resumed)
	resumed.events.clear()
	resumed.step_tick()
	_check(ws != null and not ws.crafting and resumed.casket_count() == 101 and int(resumed.stats["caskets_crafted"]) == 1 and _event_count(resumed, "casket_crafted") == 1, "恢复后腾出位置，工坊在原进度续结并只入账一次")

	var old_world = SimWorld.new()
	old_world.storage_ring.add("qi", 101)
	var old_raw = JSON.parse_string(JSON.stringify(old_world.to_save_dict()))
	old_raw["schema"] = 7
	old_raw["creation_caskets"] = 12
	old_raw.erase("pending_caskets")
	old_raw["storage_ring"].erase(Defs.CASKET_OUTPUT)
	old_raw["wendao"]["guaranteed_root"] = ""
	var migrated = SimWorld.new()
	_check(migrated.restore_from_save_dict(old_raw) and migrated.casket_count() == 12 and migrated.pending_caskets == 0 and migrated.storage_ring.count("qi") == 101 and migrated.storage_ring.used_slots() == 3, "旧七版存档的独立营造匣余额迁入戒指原物，原库存两堆保留且不双计")
	var migrated_save: Dictionary = migrated.to_save_dict()
	_check(int(migrated_save["schema"]) == SimWorld.SAVE_SCHEMA and int(migrated_save["schema"]) == 14 and not migrated_save.has("creation_caskets") and int(migrated_save["storage_ring"][Defs.CASKET_OUTPUT]) == 12, "迁移后再存为新版单一账本")
	var reloaded = SimWorld.new()
	_check(reloaded.restore_from_save_dict(JSON.parse_string(JSON.stringify(migrated_save))) and reloaded.casket_count() == 12 and reloaded.pending_caskets == 0, "迁移结果再次往返仍为十二枚，无重复迁移")

	var full_old = SimWorld.new()
	full_old.storage_ring.clear()
	var ids: Array = Defs.ITEMS.keys()
	for i in ids.size():
		full_old.storage_ring.items[str(ids[i])] = 300 if i < 3 else 200
	var over_raw = JSON.parse_string(JSON.stringify(full_old.to_save_dict()))
	over_raw["schema"] = 7
	over_raw["creation_caskets"] = 12
	over_raw.erase("pending_caskets")
	over_raw["wendao"]["guaranteed_root"] = ""
	var over = SimWorld.new()
	_check(over.restore_from_save_dict(over_raw) and over.casket_count() == 12 and over.storage_ring.used_slots() == 26 and over.storage_ring.free_slots() == 0, "旧七版满戒仍有十二枚匣时迁移允许暂时26/25，不吞任一方资产")
	_check(over.can_afford_building("danlu") and over.place_building("danlu", A) != null and over.casket_count() == 11 and over.storage_ring.count(Defs.ITEMS.keys()[0]) == 300, "超格过渡期仍可花用旧匣建造，其他旧物品完整保留")
	_check(over.storage_ring.max_addable(Defs.CASKET_OUTPUT) == 89 and not over.storage_ring.can_add(Defs.CASKET_OUTPUT, 90), "超格未消化前不能增加新堆；腾格或补满已有堆按真实容量执行")
	_check(not over.storage_ring.adopt_legacy_caskets(1), "已有匣堆的戒指不能再次迁入旧钱包")
	var over_save: Dictionary = over.to_save_dict()
	_check(bool(over_save["ring_overcap"]) and over.storage_ring.used_slots() == 26, "旧档超格状态写为新档显式迁移标记，避免下次读取误当普通满戒")
	var over_reloaded = SimWorld.new()
	_check(over_reloaded.restore_from_save_dict(JSON.parse_string(JSON.stringify(over_save))) and over_reloaded.casket_count() == 11 and over_reloaded.storage_ring.used_slots() == 26 and over_reloaded.storage_ring.count("qi") == 300, "迁移后的超格存档可无损往返，剩余旧匣与原有材料全部保留")
	var took_all: bool = true
	for i in 11:
		took_all = over.storage_ring.take_one(Defs.CASKET_OUTPUT) and took_all
	_check(took_all and not bool(over.to_save_dict()["ring_overcap"]) and over.storage_ring.used_slots() == 25 and over.casket_count() == 0, "旧匣全部花完后容量回到25/25，不再延续过渡标记")
	var over_cleared = SimWorld.new()
	_check(over_cleared.restore_from_save_dict(JSON.parse_string(JSON.stringify(over.to_save_dict()))) and over_cleared.storage_ring.used_slots() == 25, "消化超格后的存档按普通满戒正常重读")
	var forged_overcap = SimWorld.new()
	var forged_raw: Dictionary = forged_overcap.to_save_dict()
	forged_raw["storage_ring"][Defs.CASKET_OUTPUT] = 2501
	forged_raw["ring_overcap"] = false
	_check(not SimWorld.new().restore_from_save_dict(forged_raw), "没有迁移标记的普通新档仍严格拒绝超容量库存")
	var strict = SimWorld.new()
	var missing_overcap: Dictionary = strict.to_save_dict()
	missing_overcap.erase("ring_overcap")
	_check(not SimWorld.new().restore_from_save_dict(missing_overcap), "新版容量迁移标记必须是显式布尔值")
	missing_overcap["ring_overcap"] = 1
	_check(not SimWorld.new().restore_from_save_dict(missing_overcap), "新版容量迁移标记不接受数字冒充布尔值")
	var false_overcap: Dictionary = strict.to_save_dict()
	false_overcap["ring_overcap"] = true
	_check(not SimWorld.new().restore_from_save_dict(false_overcap), "未超格的戒指不能伪造迁移标记")
	var ordinary_overcap: Dictionary = strict.to_save_dict()
	ordinary_overcap["storage_ring"][Defs.CASKET_OUTPUT] = 100
	ordinary_overcap["storage_ring"]["qi"] = 2600
	ordinary_overcap["ring_overcap"] = true
	_check(not SimWorld.new().restore_from_save_dict(ordinary_overcap), "过渡超格只容许旧匣占额外格，不能夹带超出原容量的普通物品")
	var ordinary_full_marked: Dictionary = strict.to_save_dict()
	ordinary_full_marked["storage_ring"].erase(Defs.CASKET_OUTPUT)
	ordinary_full_marked["storage_ring"]["qi"] = 2500
	ordinary_full_marked["ring_overcap"] = true
	_check(not SimWorld.new().restore_from_save_dict(ordinary_full_marked), "满戒没有匣时也不能借迁移标记超格")

	var bad_pending: Dictionary = strict.to_save_dict()
	bad_pending["pending_caskets"] = -1
	_check(not SimWorld.new().restore_from_save_dict(bad_pending), "新版负待入账数被拒绝")
	bad_pending["pending_caskets"] = 1.5
	_check(not SimWorld.new().restore_from_save_dict(bad_pending), "新版非整数待入账数被拒绝")
	var missing_pending: Dictionary = strict.to_save_dict()
	missing_pending.erase("pending_caskets")
	_check(not SimWorld.new().restore_from_save_dict(missing_pending), "新版缺少待入账字段被拒绝")
	var bad_modern_in_old = JSON.parse_string(JSON.stringify(strict.to_save_dict()))
	bad_modern_in_old["schema"] = 7
	bad_modern_in_old["creation_caskets"] = 0
	bad_modern_in_old.erase("pending_caskets")
	bad_modern_in_old["wendao"]["guaranteed_root"] = ""
	_check(not SimWorld.new().restore_from_save_dict(bad_modern_in_old), "七版戒指若夹带新版营造匣键则拒绝，保持旧档严格校验")
	old_raw["creation_caskets"] = -1
	_check(not SimWorld.new().restore_from_save_dict(old_raw), "旧档负营造匣余额被拒绝")
	old_raw["creation_caskets"] = 1.5
	_check(not SimWorld.new().restore_from_save_dict(old_raw), "旧档非整数营造匣余额被拒绝")


func _remove_file(abs_path: String) -> void:
	if FileAccess.file_exists(abs_path):
		DirAccess.remove_absolute(abs_path)


func _cleanup_fixture() -> void:
	for slot in SaveSystem.ALL_SLOTS:
		_remove_file(ProjectSettings.globalize_path(SaveSystem.slot_path(TEST_DIR, slot)))
	_remove_file(ProjectSettings.globalize_path(SETTINGS_PATH))
	var dir_abs: String = ProjectSettings.globalize_path(TEST_DIR)
	if DirAccess.dir_exists_absolute(dir_abs) and DirAccess.get_files_at(dir_abs).is_empty() and DirAccess.get_directories_at(dir_abs).is_empty():
		DirAccess.remove_absolute(dir_abs)


func _last_toast(m) -> String:
	return str(m.hud._toast.text) if m.hud != null and m.hud._toast != null else ""


func _run_ui(tree: SceneTree, m) -> void:
	_check(m.start_new_game(false), "满戒炼制与拆返提示从真实主场景取证")
	var w = m.world
	var hud = m.hud
	m.set_process(false)
	hud.reset_transient_state()
	await tree.process_frame
	await tree.process_frame
	w.stats["wendao_built"] = 1
	w.storage_ring.add("lingshi", 2)
	var workshop = w.place_building(Defs.TIANGONG_KIND, B)
	var period: int = Defs.recipe_period_ticks(Defs.RECIPES["zaoxia"])
	_check(workshop != null and w.return_ring_item(workshop, "lingshi") and w.return_ring_item(workshop, "lingshi"), "真实主场景内落成天工阁并备齐一炉灵石")
	m._drain_events()
	w.step_tick()
	_fill_ring(w, 100)
	m.selected = workshop
	m._refresh_hud()
	hud._ring_button.pressed.emit()
	m._drain_events()
	for i in range(period):
		if workshop.crafting and workshop.progress_ticks < period:
			w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(workshop.crafting and workshop.progress_ticks == period and w.casket_count() == 100 and w.storage_ring.used_slots() == 25, "镜头选中天工阁时模拟真实停在满戒等待状态")
	_check(hud._ring_button.text == "储物戒 25/25" and hud._status_label.text == Loc.t("hud.desc.state_machine_ring_full") and hud._status_label.text.contains("等待储物戒空位"), "顶栏显示真实25/25，选中设施状态改为已炼成等待空位")
	_check(hud._advice_panel.visible and hud._advice_label.text == Loc.t("hud.advice.machine_ring_full") and hud._advice_label.text.contains("空位出现后会自动入戒"), "建议面板明确告知为何停工与如何恢复，不误报缺原料")
	_check(hud._ring_panel.visible and hud._ring_panel._slot_items.size() == 25 and hud._ring_panel._slot_amounts[0] == 100 and hud._ring_panel._slots[0].disabled and hud._ring_panel._slots[0].get_node("ItemIcon").texture != null and is_equal_approx(hud._ring_panel._slots[0].get_node("ItemIcon").modulate.a, 1.0), "满戒玉简把整百营造匣显示为明亮可辨的实物，不误导为可送回原料")
	_check(_event_count(w, "casket_crafted") == 0 and not _last_toast(m).contains("礼成"), "等待中的营造匣没有提前发送礼成回执")
	_free_one_regular_slot(w)
	m._refresh_hud()
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(not workshop.crafting and w.casket_count() == 101 and _last_toast(m) == Loc.tf("toast.casket_crafted", [1, 101]) and _last_toast(m).contains("已入储物戒") and _last_toast(m).contains("现有 101 枚"), "空位出现后同一真实工坊自动炼结，回执报礼匣已入戒和真实余额")
	_check(hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and hud._advice_label.text != Loc.t("hud.advice.machine_ring_full") and hud._ring_panel._slot_amounts[0] == 100 and hud._ring_panel._slot_amounts[1] == 1, "恢复生产后建议与状态及时刷新，玉简将101枚按堆上限显示为100与1")

	_fill_ring(w, 100)
	w.events.clear()
	m._refresh_hud()
	_check(not m._demolish_single_tile(B), "主场景满戒单击拆天工阁被真实拒绝")
	_check(w.building_at(B) == workshop and m.selected == workshop and hud._ring_panel._slot_amounts[0] == 100 and _last_toast(m) == Loc.t("toast.demolish_ring_full"), "拒绝拆除后建筑仍在、选中未丢、戒指不变，并提示先腾格")
	_free_one_regular_slot(w)
	m._refresh_hud()
	_check(m._demolish_single_tile(B) and w.building_at(B) == null and m.selected == null and w.casket_count() == 101 and _last_toast(m) == Loc.tf("toast.demolish_returned", [Defs.building_name(Defs.TIANGONG_KIND)]), "腾出一格后同一拆除操作成功，整栋营造匣入戒并清选中、给回执")
	w._grant_caskets(150)
	m._drain_events()
	m._refresh_hud()
	_check(w.casket_count() == 200 and w.pending_caskets == 51 and _last_toast(m).contains("储物戒已满") and _last_toast(m).contains("51 枚礼匣待入") and _last_toast(m).contains("腾格后自动收入"), "礼匣超出可用格时主场景提示尚有多少枚待入戒与腾格办法，不宣称已全入账")
	_check(hud._ring_button.text == "储物戒 25/25" and hud._ring_panel._slot_amounts[0] == 100 and hud._ring_panel._slot_amounts[1] == 100 and w.pending_caskets == 51, "待入账51枚不占格、不计顶栏余额，戒内仍只展示200枚已入账实物")
	_check(hud._ring_panel._used_label.text == Loc.tf("hud.ring.used_pending", [25, 25, 51]) and hud._ring_panel._used_label.text == "已用 25/25 格，待入 51 枚" and hud._ring_panel._rule_label.text == Loc.t("hud.ring.rule") and hud._casket_label.tooltip_text.contains("另有 51 枚营造匣等待入戒"), "玉简页眉与顶栏悬停提示持续标明等待入戒的51枚，规则不额外占行，不依赖一闪而过的回执")
	_check(hud._toast.get_index() == hud._root.get_child_count() - 1 and hud._toast.get_minimum_size().x <= hud._root.size.x - 32.0, "重要回执绘制在玉简与选择面板最上层且完整落在可视宽度内，不被遮挡或裁切")
	_free_one_regular_slot(w)
	m._refresh_hud()
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(w.pending_caskets == 0 and w.casket_count() == 251 and _last_toast(m) == Loc.tf("toast.casket_reward_stored", [51, 251]) and _last_toast(m).contains("已入储物戒"), "真实腾格并推进一息后待入账自动到账，回执同时报本次数量与戒内总数")
	_check(hud._ring_button.text == "储物戒 25/25" and hud._ring_panel._slot_amounts[0] == 100 and hud._ring_panel._slot_amounts[1] == 100 and hud._ring_panel._slot_amounts[2] == 51 and hud._ring_panel._used_label.text == "已用 25/25 格", "到账后界面按三堆百枚上限显示251枚实物，仍是同一物品与同一容量")
	_check(hud._ring_panel._rule_label.text == Loc.t("hud.ring.rule") and hud._casket_label.tooltip_text == Loc.t("hud.caskets_hint"), "全部礼匣到账后清掉待入提示，规则和悬停说明恢复常态")


func run_all(tree: SceneTree) -> int:
	Loc.reset_missing()
	_cleanup_fixture()
	_test_ring_rules()
	_test_new_game_and_placement()
	var stalled: Array = _test_workshop_stall()
	_test_pending_and_rewards()
	_test_demolition_refunds()
	_test_save_and_migration(stalled)
	var m = MainScript.new()
	m.save_dir_override = TEST_DIR
	m.settings_path_override = SETTINGS_PATH
	tree.root.add_child(m)
	await _run_ui(tree, m)
	m.queue_free()
	await tree.process_frame
	_cleanup_fixture()
	_check(Loc.missing_keys().is_empty(), "营造匣入戒、待入账、拆除回收与满戒提示用到的文案键全部有本地化")
	return failed
