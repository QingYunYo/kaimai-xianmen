extends RefCounted
## 修炼室自动轮值：双璧解锁、空闲候选、突破即时补位、手动接管、待命与持久化。

const Defs := preload("res://scripts/sim/game_defs.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")
# 四间房的测试地块都在炼气开放区 START 内的空闲处（避开固定灵眼与青芽圃）。
const A := Vector2i(28, 24)
const B := Vector2i(32, 24)
const C := Vector2i(36, 24)
const D := Vector2i(30, 28)

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _add(w, profile: String, root: String, tier: int, recruited: bool = true, cultivation: int = 0):
	var d = SimWorld.Disciple.new()
	d.index = w.disciples.size()
	d.profile_id = profile
	d.spirit_root = root
	d.recruited = recruited
	d.realm_tier = tier
	d.realm = str(Defs.REALM_NAMES[tier])
	d.cultivation = cultivation
	w.disciples.append(d)
	return d


func _world(unlocked: bool = true):
	var w = SimWorld.new()
	_set_caskets(w, 30)
	w.sect_first_breakthrough_done = true
	w.stats["second_breakthroughs"] = 1 if unlocked else 0
	w._unlock_m3_fields()
	# 保留两位开山弟子（非问道台招募），后续新徒从索引二追加。
	var a = SimWorld.Disciple.new()
	a.index = 0
	a.profile_id = "qinglan"
	a.spirit_root = "wood"
	a.realm = "lianqi"
	var b = SimWorld.Disciple.new()
	b.index = 1
	b.profile_id = "yanzhou"
	b.spirit_root = "fire"
	b.realm = "lianqi"
	w.disciples.clear()
	w.disciples.append(a)
	w.disciples.append(b)
	return w


func _count_events(w, type_name: String) -> int:
	var n: int = 0
	for ev in w.events:
		if str(ev.get("type", "")) == type_name:
			n += 1
	return n


func _test_unlock_only_on_second_jade() -> void:
	var w = SimWorld.new()
	_set_caskets(w, 20)
	var room = w.place_building("xiulian", A)
	var first = w.disciples[0]
	var second = w.disciples[1]
	_check(not w.rotation_unlocked() and not w.set_room_rotation(room, true, 0), "未获双璧前域层拒绝启用轮值")
	_check(not room.rotation_enabled and room.rotation_tier == -1 and room.occupant == -1, "拒绝时房间目标、开关与占用均不变")
	first.cultivation = int(Defs.cultivation_rule(0).cap)
	room.input_buf["zhuji_dan"] = 1
	_check(w.assign_disciple(first.index, room), "首位炼气满修入室准备筑基")
	w.step_tick()
	_check(first.phase == "breaking" and int(first.realm_tier) == 0, "首位开始破境但尚未结算")
	_check(w.skip_breakthrough(first.index) and first.realm_tier == 1, "首位筑基礼成并腾出修炼室")
	_check(int(w.stats["second_breakthroughs"]) == 0 and not w.rotation_unlocked(), "首位筑基只记初破，不开放自动轮值")
	_check(not w.set_room_rotation(room, true, 0) and room.occupant == -1, "初破后仍不可启用，不偷跑自动入室")
	second.cultivation = int(Defs.cultivation_rule(0).cap)
	room.input_buf["zhuji_dan"] = 1
	_check(w.assign_disciple(second.index, room), "第二位满修炼气入室")
	w.step_tick()
	_check(second.phase == "breaking", "第二位开始筑基破境")
	w.skip_breakthrough(second.index)
	_check(second.realm_tier == 1 and int(w.stats["second_breakthroughs"]) == 1 and w.rotation_unlocked(), "第二位筑基结算后双璧历史生效并永久开放轮值")
	var extra = _add(w, "yunxiu", "earth", 0)
	_check(w.set_room_rotation(room, true, 0) and room.occupant == extra.index and extra.assigned_room == room, "开放后空室立刻由合格炼气弟子补位")
	w.stats["second_breakthroughs"] = 0
	_check(not w.rotation_unlocked(), "锁回历史字段仅用于验证开关确由二破统计决定")


func _test_targets_candidates_and_events() -> void:
	var w = _world()
	# 两位开山弟子置于金丹，不参与本次炼气、筑基目标的候选排序。
	for founder in w.disciples:
		founder.realm_tier = 2
		founder.realm = "jindan"
	var first = _add(w, "jingxing", "water", 1)
	var second = _add(w, "zhiwei", "fire", 1)
	var room = w.place_building("xiulian", A)
	w.events.clear()
	_check(w.set_room_rotation(room, true, 1) and room.rotation_enabled and room.rotation_tier == 1, "开启自动并选择筑基作为轮值目标")
	_check(room.occupant == first.index and first.assigned_room == room and first.phase == "idle", "只选在册且空闲的同境弟子，其他境界即使空着也跳过")
	_check(second.assigned_room == null and w.disciples[0].assigned_room == null, "不误派第二名合格弟子或开山弟子")
	_check(_count_events(w, "rotation_assigned") == 1, "自动补位只发一次轮值事件")
	var ev: Dictionary = {}
	for item in w.events:
		if str(item.get("type", "")) == "rotation_assigned":
			ev = item
			break
	_check(int(ev.get("disciple", -1)) == first.index and int(ev.get("realm_tier", -1)) == 1 and ev.get("origin", Vector2i.ZERO) == A, "轮值事件记录弟子、目标境界与修炼室位置")
	for i in range(4):
		w.step_tick()
	_check(room.occupant == first.index and second.assigned_room == null and _count_events(w, "rotation_assigned") == 1, "轮值运行中不重复发事件、不把其他弟子塞入满室")
	var other_room = w.place_building("xiulian", B)
	_check(not w.set_room_rotation(null, true, 0) and not w.set_room_rotation("not-a-building", true, 0), "空对象和非建筑对象被拒绝")
	_check(w.can_build("danlu") and not w.set_room_rotation(w.place_building("danlu", C), true, 0), "非修炼室建筑不可开启轮值")
	_check(not w.set_room_rotation(other_room, true, 2) and not w.set_room_rotation(other_room, true, 9), "金丹及以上或未知目标境界被拒绝")
	_check(not other_room.rotation_enabled and other_room.rotation_tier == -1, "非法目标不留下半开启状态")
	var basic = _add(w, "yunxiu", "earth", 0)
	var advanced = _add(w, "huaijin", "metal", 0, true, 90)
	_check(w.place_building("xiulian", D) != null, "建立第二空室夹具")
	var third = null
	for b in w.buildings:
		if b.kind == "xiulian" and b.origin == D:
			third = b
	_check(w.set_room_rotation(third, true, 0) and third.occupant == basic.index and advanced.assigned_room == null, "炼气目标只按名册顺序选首位空闲合格者，不受修为高低影响")
	_check(w.set_room_rotation(first.assigned_room, false) and int(first.assigned_room.rotation_tier) == 1 and not first.assigned_room.rotation_enabled, "显式关闭保留原目标且立即返回成功")


func _test_advancement_refills_same_tick() -> void:
	var w = _world()
	for founder in w.disciples:
		founder.realm_tier = 2
		founder.realm = "jindan"
	var first = _add(w, "jingxing", "water", 0)
	var next = _add(w, "zhiwei", "fire", 0, true, 60)
	var future = _add(w, "yunxiu", "earth", 1)
	var room = w.place_building("xiulian", A)
	w.assign_disciple(first.index, room)
	room.input_buf["zhuji_dan"] = 1
	first.cultivation = int(Defs.cultivation_rule(0).cap)
	_check(w.set_room_rotation(room, true, 0) and room.occupant == first.index and first.assigned_room == room, "在室者修炼时允许开启轮值，不逐出当前弟子")
	_check(next.assigned_room == null and future.assigned_room == null, "开启当下不抢占在室弟子的位置")
	w.events.clear()
	w.step_tick()
	_check(first.phase == "breaking" and room.occupant == first.index and first.assigned_room == room, "破境演出期间原弟子继续占室，不提前塞人")
	_check(next.assigned_room == null and _count_events(w, "rotation_assigned") == 0, "演出期间不发轮值事件")
	_check(w.skip_breakthrough(first.index), "完成首位弟子的炼气至筑基破境")
	_check(first.realm_tier == 1 and not first.assigned_room and first.phase == "idle" and room.occupant == next.index, "结算腾室当刻自动补入下一位同目标弟子")
	_check(next.assigned_room == room and next.realm_tier == 0 and next.phase == "idle" and int(next.cultivation) == 60, "补位不重置下一人的境界、修为或状态")
	_check(future.assigned_room == null and room.rotation_enabled and room.rotation_tier == 0, "已升境的旧弟子和更高境弟子不混入炼气轮值，房间继续待命")
	var assigned_events: Array = []
	for ev in w.events:
		if str(ev.get("type", "")) == "rotation_assigned":
			assigned_events.append(ev)
	_check(assigned_events.size() == 1 and int(assigned_events[0].get("disciple", -1)) == next.index and int(assigned_events[0].get("realm_tier", -1)) == 0, "突破即时补位只记录一名新入室弟子和目标境界")
	var order_ok: bool = false
	for i in range(w.events.size()):
		if str(w.events[i].get("type", "")) == "breakthrough_settled" and i + 1 < w.events.size() and str(w.events[i + 1].get("type", "")) == "rotation_assigned":
			order_ok = true
	_check(order_ok, "先记录破境结算，再记录同刻轮值补位")
	w.step_tick()
	_check(next.phase != "breaking" and room.occupant == next.index and next.assigned_room == room, "下一位从下一息开始正常修炼，不继承破境进度")
	_check(room.crafting == false and first.realm_tier == 1, "补位者修为未满时房间无错误在炼标记，旧弟子境界不回退")


func _test_zhuji_to_jindan_rotation() -> void:
	var w = _world()
	var first = _add(w, "jingxing", "water", 1)
	var next = _add(w, "zhiwei", "fire", 1)
	var qi = _add(w, "yunxiu", "earth", 0)
	var room = w.place_building("xiulian", B)
	w.assign_disciple(first.index, room)
	first.cultivation = int(Defs.cultivation_rule(1).cap)
	room.input_buf["ningjin_dan"] = 1
	_check(w.set_room_rotation(room, true, 1) and room.occupant == first.index, "筑基室可设定筑基目标并保留在室弟子")
	w.step_tick()
	_check(first.phase == "breaking" and int(first.realm_tier) == 1, "筑基满修开始冲击金丹")
	w.skip_breakthrough(first.index)
	_check(first.realm_tier == 2 and first.realm == "jindan" and room.occupant == next.index and next.assigned_room == room, "晋入金丹后立即换入名册下一位空闲筑基弟子")
	_check(qi.assigned_room == null and next.realm_tier == 1 and room.rotation_tier == 1, "炼气弟子不被误选入筑基目标，下一人境界不变")


func _test_manual_recall_takes_over() -> void:
	var w = _world()
	var first = _add(w, "jingxing", "water", 1)
	var second = _add(w, "zhiwei", "fire", 1)
	var room = w.place_building("xiulian", A)
	w.assign_disciple(first.index, room)
	_check(w.set_room_rotation(room, true, 1) and room.occupant == first.index, "筑基室开启轮值后仍由原在室弟子修炼")
	_check(w.unassign_disciple(first.index), "手动召回允许主动叫出非破境弟子")
	_check(room.occupant == -1 and first.assigned_room == null and first.phase == "idle", "召回清空房间与弟子占用关系")
	_check(not room.rotation_enabled and room.rotation_tier == 1, "手动召回暂停自动并保留筑基目标")
	for i in range(6):
		w.step_tick()
	_check(room.occupant == -1 and second.assigned_room == null and _count_events(w, "rotation_assigned") == 0, "暂停后空闲合格弟子不会被自动抢派，多个 tick 也不复活")
	_check(w.set_room_rotation(room, true) and room.occupant == first.index, "重新开启无需重选目标，立即按保留境界补位")
	_check(w.unassign_disciple(first.index), "可手动召回系统自动派入的弟子")
	_check(not room.rotation_enabled and room.rotation_tier == 1 and room.occupant == -1, "召回自动派入者同样由手动接管，不保留开启状态")
	for i in range(4):
		w.step_tick()
	_check(room.occupant == -1 and second.assigned_room == null, "召回自动派入者后不立刻重新自动塞回")
	_check(w.unassign_disciple(first.index) == false, "不在室弟子无法再次召回，也不破坏暂停目标")
	_check(room.rotation_tier == 1 and not room.rotation_enabled, "无效召回不改变已保存的目标")
	var room2 = w.place_building("xiulian", B)
	_check(w.set_room_rotation(room, true, 1) and room.occupant == first.index, "再次开启自动先占首名合格者")
	w.events.clear()
	_check(w.unassign_disciple(first.index) and w.assign_disciple(second.index, room2), "第二名可手动分派到另一间修炼室")
	_check(not room2.rotation_enabled and room2.rotation_tier == -1 and _count_events(w, "rotation_assigned") == 0, "普通手动分派不被误记为轮值且不带入默认目标")
	w.step_tick()
	_check(room.occupant == -1 and room2.occupant == second.index, "正常手动修炼不受另一空室的暂停轮值影响")


func _test_waiting_for_qualified_recruit() -> void:
	var w = _world()
	var junior = _add(w, "jingxing", "water", 0, true, 50)
	var room = w.place_building("xiulian", A)
	_check(w.set_room_rotation(room, true, 1) and room.rotation_enabled and room.occupant == -1, "空室可先设为筑基轮值并待命，不因当下无人降级或报错")
	for i in range(5):
		w.step_tick()
	_check(room.occupant == -1 and junior.assigned_room == null and _count_events(w, "rotation_assigned") == 0, "待命期间不招错境界、不改修为、不重复报事件")
	_check(w.rotation_candidate_index(room) == -1, "无合格候选时明确返回无候选")
	var newcomer = _add(w, "zhiwei", "fire", 1, true, 35)
	_check(w.rotation_candidate_index(room) == newcomer.index and room.occupant == -1, "新入册筑基弟子在下一次模拟刻到来前保持 idle，尚未被偷偷写入")
	w.step_tick()
	_check(room.occupant == newcomer.index and newcomer.assigned_room == room and newcomer.phase == "idle", "下一息自动把新合格弟子补入待命室")
	_check(junior.assigned_room == null and int(junior.cultivation) == 50, "不合境的炼气弟子仍不受影响")
	_check(_count_events(w, "rotation_assigned") == 1, "待命到补位只记一次轮值事件")
	var snapshot: Dictionary = w.to_save_dict()
	w.events.clear()
	for i in range(3):
		w.step_tick()
	_check(room.occupant == newcomer.index and _count_events(w, "rotation_assigned") == 0 and snapshot.has("schema"), "已经占室后不再发补位事件")


func _test_stationed_and_elsewhere_excluded() -> void:
	var w = _world()
	w.stats["wendao_built"] = 1
	var worker = _add(w, "jingxing", "water", 1)
	var room = w.place_building("xiulian", A)
	var lab = w.place_building("danlu", B)
	_check(lab != null and w.station_disciple(worker.index, lab), "唯一的筑基候选先真实驻派到丹炉")
	_check(w.set_room_rotation(room, true, 1) and room.occupant == -1 and w.rotation_candidate_index(room) == -1, "驻派弟子不是轮值候选，空室保持待命")
	for i in range(4):
		w.step_tick()
	_check(room.occupant == -1 and worker.stationed_at == lab and worker.phase == "stationed" and lab.occupant == worker.index, "自动轮值不抢走驻派弟子、不清除工位或改变驻派状态")
	_check(w.unstation_disciple(worker.index), "手动解除驻派让弟子回到 idle")
	w.step_tick()
	_check(room.occupant == worker.index and worker.assigned_room == room and worker.stationed_at == null and lab.occupant == -1, "解除驻派后下一息自动补位，驻派关系保持清空")
	var waiting = _add(w, "zhiwei", "fire", 1)
	var room2 = w.place_building("xiulian", C)
	_check(w.assign_disciple(waiting.index, room2), "另一名筑基弟子已手动进入别的修炼室")
	_check(w.rotation_candidate_index(room) == -1, "已在其他修炼室者不列为候选，即使另一室待命")
	_check(w.unassign_disciple(waiting.index) and room2.rotation_enabled == false, "从另一普通室召回不产生轮值暂停标志")
	w.step_tick()
	_check(room2.occupant == -1 and room.occupant == worker.index, "普通室手动召回不会被误自动补人")


func _test_rotation_save_roundtrip() -> void:
	var w = _world()
	var first = _add(w, "jingxing", "water", 1)
	var second = _add(w, "zhiwei", "fire", 1)
	var room = w.place_building("xiulian", A)
	w.assign_disciple(first.index, room)
	room.input_buf["peiyuan_dan"] = 1
	first.buffer_level = 1
	first.phase = "serving"
	_check(w.set_room_rotation(room, true, 1), "在室修炼且开启筑基轮值的状态用于存读验证")
	var saved: Dictionary = w.to_save_dict()
	_check(int(saved["schema"]) == SimWorld.SAVE_SCHEMA and int(saved["schema"]) == 15, "启用轮值后的新档写当前schema15")
	var raw_room: Dictionary = {}
	for raw in saved["buildings"]:
		if str(raw["kind"]) == "xiulian":
			raw_room = raw
	_check(bool(raw_room.get("rotation_enabled", false)) and int(raw_room.get("rotation_tier", -1)) == 1, "建筑记录持久保存开启状态与目标境界")
	for raw in saved["buildings"]:
		if str(raw["kind"]) != "xiulian":
			if bool(raw.get("rotation_enabled", true)) or int(raw.get("rotation_tier", 0)) != -1:
				_check(false, "非修炼室存档字段应固定关闭且无目标: " + str(raw["kind"]))
	var clone: Dictionary = JSON.parse_string(JSON.stringify(saved))
	var w2 = SimWorld.new()
	_check(w2.restore_from_save_dict(clone), "经过 JSON 往返后恢复合法当前 schema 轮值状态")
	var room2 = null
	for b in w2.buildings:
		if b.kind == "xiulian":
			room2 = b
	var first2 = w2.disciples[first.index]
	var second2 = w2.disciples[second.index]
	_check(room2 != null and room2.rotation_enabled and room2.rotation_tier == 1 and room2.occupant == first2.index, "读档保持房间轮值开关、目标和在室弟子")
	_check(first2.assigned_room == room2 and first2.phase == "serving" and int(first2.buffer_level) == 1 and int(room2.input_buf.get("peiyuan_dan", 0)) == 1, "读档保留当前弟子修炼阶段、丹药缓冲与炉前原料")
	_check(second2.assigned_room == null and second2.phase == "idle", "读档不趁加载时替换仍占室修炼的弟子")
	_check(w2.unassign_disciple(first2.index), "读档后仍可手动召回接管，不弄丢房间引用")
	_check(not room2.rotation_enabled and room2.rotation_tier == 1 and room2.occupant == -1, "读档后的召回同样只暂停自动并保留目标")
	var paused: Dictionary = w2.to_save_dict()
	var w3 = SimWorld.new()
	_check(w3.restore_from_save_dict(paused), "保存召回后的暂停状态可再次加载")
	var room3 = null
	for b in w3.buildings:
		if b.kind == "xiulian":
			room3 = b
	_check(room3 != null and not room3.rotation_enabled and room3.rotation_tier == 1 and room3.occupant == -1, "暂停状态与保留目标一同持久化，加载后不会自动恢复补位")
	for i in range(4):
		w3.step_tick()
	_check(room3.occupant == -1 and w3.disciples[second.index].assigned_room == null, "暂停状态读档后跨刻仍不会被自动覆盖")
	_check(w3.set_room_rotation(room3, true) and room3.occupant == first.index, "读档暂停后仍可一键沿用保留目标重新开启轮值，按名册序补入当前空闲的同境弟子")
	var waiting = _world()
	_add(waiting, "jingxing", "water", 0)
	var waiting_room = waiting.place_building("xiulian", B)
	_check(waiting.set_room_rotation(waiting_room, true, 1) and waiting_room.occupant == -1, "空室待命状态用于存读验证")
	var waiting_saved: Dictionary = waiting.to_save_dict()
	var w4 = SimWorld.new()
	_check(w4.restore_from_save_dict(waiting_saved), "待命空室可恢复")
	var room4 = null
	for b in w4.buildings:
		if b.kind == "xiulian":
			room4 = b
	_check(room4 != null and room4.rotation_enabled and room4.rotation_tier == 1 and room4.occupant == -1, "读档保留待命开关与目标，不伪造占室")
	var newcomer = _add(w4, "zhiwei", "fire", 1)
	w4.step_tick()
	_check(room4.occupant == newcomer.index and newcomer.assigned_room == room4 and _count_events(w4, "rotation_assigned") == 1, "读档后的待命室在合格新弟子到来后正常自动补位")


func _test_legacy_and_invalid_rotation_data() -> void:
	var w = _world()
	w.stats["wendao_built"] = 1
	var first = _add(w, "jingxing", "water", 1)
	var second = _add(w, "zhiwei", "fire", 1)
	var room = w.place_building("xiulian", A)
	w.place_building("danlu", B)
	_check(w.place_building(Defs.TIANGONG_KIND, C) != null, "建立天工阁作为拒绝伪造轮值字段的非修炼室夹具")
	w.assign_disciple(first.index, room)
	_check(w.set_room_rotation(room, true, 1), "构造带轮值状态的当前schema11基线")
	var good: Dictionary = JSON.parse_string(JSON.stringify(w.to_save_dict()))
	var w_good = SimWorld.new()
	_check(w_good.restore_from_save_dict(good.duplicate(true)), "合法基线可恢复")
	for legacy in [6, 5]:
		var old: Dictionary = good.duplicate(true)
		old["schema"] = legacy
		old["creation_caskets"] = int(old["storage_ring"].get(Defs.CASKET_OUTPUT, 0))
		old["storage_ring"].erase(Defs.CASKET_OUTPUT)
		old["wendao"]["guaranteed_root"] = ""
		var w_old = SimWorld.new()
		_check(w_old.restore_from_save_dict(old), "带额外轮值键的 schema%d 仍按旧版规则加载" % legacy)
		var old_room = null
		for b in w_old.buildings:
			if b.kind == "xiulian":
				old_room = b
		_check(old_room != null and old_room.occupant == first.index and not old_room.rotation_enabled and old_room.rotation_tier == -1, "schema%d 忽略新轮值字段，旧在室弟子继续正常修炼" % legacy)
		var old_saved: Dictionary = w_old.to_save_dict()
		_check(int(old_saved["schema"]) == SimWorld.SAVE_SCHEMA and int(old_saved["schema"]) == 15 and not bool(old_saved["buildings"][0].get("rotation_enabled", true)) and int(old_saved["buildings"][0].get("rotation_tier", 0)) == -1, "旧档再存升级 schema15，不凭空启用自动轮值")
		w_old.unassign_disciple(first.index)
		for i in range(3):
			w_old.step_tick()
		_check(old_room.occupant == -1 and w_old.disciples[second.index].assigned_room == null, "旧档忽略的开启字段不会在运行时变成自动派入")
	for key in ["rotation_enabled", "rotation_tier"]:
		var bad: Dictionary = good.duplicate(true)
		for raw in bad["buildings"]:
			if str(raw["kind"]) == "xiulian":
				raw.erase(key)
		_check(not SimWorld.new().restore_from_save_dict(bad), "当前schema11 修炼室缺字段拒绝: " + key)
	var bad_type: Dictionary = good.duplicate(true)
	for raw in bad_type["buildings"]:
		if str(raw["kind"]) == "xiulian":
			raw["rotation_enabled"] = 1
	_check(not SimWorld.new().restore_from_save_dict(bad_type), "当前schema11 轮值开关非布尔拒绝")
	for bad_tier in [-2, 2, 9]:
		var bad_t: Dictionary = good.duplicate(true)
		for raw in bad_t["buildings"]:
			if str(raw["kind"]) == "xiulian":
				raw["rotation_tier"] = bad_tier
		_check(not SimWorld.new().restore_from_save_dict(bad_t), "当前schema11 非法轮值目标境界拒绝: %d" % bad_tier)
	var bad_off: Dictionary = good.duplicate(true)
	for raw in bad_off["buildings"]:
		if str(raw["kind"]) == "xiulian":
			raw["rotation_enabled"] = false
			raw["rotation_tier"] = -2
	_check(not SimWorld.new().restore_from_save_dict(bad_off), "即使关闭，非法目标也不冒充暂停数据")
	var locked: Dictionary = good.duplicate(true)
	locked["stats"]["second_breakthroughs"] = 0
	_check(not SimWorld.new().restore_from_save_dict(locked), "未获双璧的存档不得带开启的轮值室")
	for non_room in ["danlu", Defs.TIANGONG_KIND]:
		for variant in ["enabled", "tier_only"]:
			var bad_kind: Dictionary = good.duplicate(true)
			for raw in bad_kind["buildings"]:
				if str(raw["kind"]) == non_room:
					if variant == "enabled":
						raw["rotation_enabled"] = true
						raw["rotation_tier"] = 0
					else:
						raw["rotation_enabled"] = false
						raw["rotation_tier"] = 1
			_check(not SimWorld.new().restore_from_save_dict(bad_kind), "非修炼室伪造轮值字段拒绝: %s/%s" % [non_room, variant])
	var bad_goal: Dictionary = good.duplicate(true)
	for raw in bad_goal["buildings"]:
		if str(raw["kind"]) == "xiulian":
			raw["rotation_enabled"] = true
			raw["rotation_tier"] = -1
	_check(not SimWorld.new().restore_from_save_dict(bad_goal), "开启却无目标境界的异常存档拒绝")


func run_all(tree: SceneTree) -> int:
	_test_unlock_only_on_second_jade()
	_test_targets_candidates_and_events()
	_test_advancement_refills_same_tick()
	_test_zhuji_to_jindan_rotation()
	_test_manual_recall_takes_over()
	_test_waiting_for_qualified_recruit()
	_test_stationed_and_elsewhere_excluded()
	_test_rotation_save_roundtrip()
	_test_legacy_and_invalid_rotation_data()
	if failed > 0:
		print("ROTATION MODEL FAILURES: %d" % failed)
	return failed

func _set_caskets(w, amount: int) -> void:
	if amount > 0:
		w.storage_ring.items[Defs.CASKET_OUTPUT] = amount
	else:
		w.storage_ring.items.erase(Defs.CASKET_OUTPUT)
