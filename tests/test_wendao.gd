extends RefCounted
## 问道台：第二次筑基解锁、实体供奉、自动结缘、实名候补与拆除退款。

const Defs := preload("res://scripts/sim/game_defs.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")
const SITE := Vector2i(28, 24)
const FEED := Vector2i(28, 26)

var passed: int = 0
var failed: int = 0
var _w


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _new_unlocked():
	var w = SimWorld.new()
	w.sect_first_breakthrough_done = true
	for i in 2:
		var d = w.disciples[i]
		d.realm_tier = 1
		d.realm = "zhuji"
		d.cultivation = 0
	w.stats["second_breakthroughs"] = 1
	return w


func _fresh_unlocked() -> void:
	_w = _new_unlocked()


func _tick(n: int = 1) -> void:
	for i in n:
		_w.step_tick()


func _events(kind: String) -> Array:
	return _w.events.filter(func(ev): return str(ev.get("type", "")) == kind)


func _put_stone_on_feed() -> void:
	_w.place_belt(FEED, Vector2i.UP)
	_w.belts[FEED].item = "lingshi"
	_w.belts[FEED].steps = 2


func run_all(tree: SceneTree = null) -> int:
	passed = 0
	failed = 0
	print("--- 问道台自动结缘 ---")
	_test_unlock_gate_and_settlement()
	_test_candidate_cycle_without_manual_actions()
	_test_paid_candidate_recruited_automatically()
	_test_funds_wait_for_next_candidate()
	_test_roster_exhaustion_and_real_cultivation()
	_test_capacity_holds_funds_and_candidate_updates()
	_test_real_stone_transport()
	_test_demolish_pause_and_resume()
	_test_guide_tail()
	return failed


func _test_unlock_gate_and_settlement() -> void:
	_w = SimWorld.new()
	_check(not _w.wendao_unlocked() and not _w.can_build(Defs.WENDAO_KIND), "第二筑基前问道台未解锁")
	_check(_w.place_building(Defs.WENDAO_KIND, SITE) == null and _w.casket_count() == Defs.INITIAL_CASKETS, "未解锁不可落台且不扣匣")
	_check(_w.wendao_building() == null and not _w.wendao_cycle_started and _w.wendao_candidate.is_empty() and _w.wendao_days_left() == 0.0 and _w.wendao_auto_status() == "inactive", "未落台没有候选、倒计时或自动结缘状态")
	_check(not _w.has_method("recruit_wendao_candidate") and not _w.has_method("set_wendao_target") and not _w.has_method("can_recruit_wendao_candidate"), "域层不再提供手动招募或定向入口")
	_check(Defs.WENDAO_RECRUIT_COST == 4 and Defs.WENDAO_STONE_CAP == 4 and Defs.WENDAO_PERIOD_DAYS == 30.0, "结缘由台内四枚灵石支付，每三十天问灵一次")
	_w.sect_first_breakthrough_done = true
	_w.disciples[0].realm_tier = 1
	_w.disciples[0].realm = "zhuji"
	_w.events.clear()
	_w._settle_breakthrough(_w.disciples[1])
	_check(_w.wendao_unlocked() and int(_w.stats["second_breakthroughs"]) == 1, "实际第二次筑基结算后才解锁")
	_check(_w.can_build(Defs.WENDAO_KIND) and _w.can_build("julingshi"), "解锁后可建问道台且原聚灵石阵仍可建")
	_check(_w.pending_cards.size() == 1 and str(_w.pending_cards[0]["type"]) == SimWorld.CARD_SECOND and str(_w.pending_cards[0]["unlock"]) == Defs.WENDAO_KIND, "只发第二破境卡并标明解锁问道台")
	_check(_events("wendao_unlocked").size() == 1 and _events("breakthrough_settled").size() == 1, "第二筑基同时通知解锁与结算")
	_w.events.clear()
	_w._settle_breakthrough(_w.disciples[0])
	_check(int(_w.stats["jindan_breakthroughs"]) == 1 and _w.pending_cards.size() == 1 and _events("wendao_unlocked").is_empty(), "第一位先筑基者继续结丹不重发问道台卡")
	var third = SimWorld.Disciple.new()
	third.index = 2
	third.realm = "lianqi"
	_w.disciples.append(third)
	_w._settle_breakthrough(third)
	_check(int(_w.stats["second_breakthroughs"]) == 2 and _w.pending_cards.size() == 1 and _events("wendao_unlocked").is_empty(), "后续再有弟子筑基只累计统计，不重复发卡或解锁")


func _test_candidate_cycle_without_manual_actions() -> void:
	_fresh_unlocked()
	_w.events.clear()
	var b = _w.place_building(Defs.WENDAO_KIND, SITE)
	_check(b != null and _w.wendao_building() == b and _w.casket_count() == Defs.INITIAL_CASKETS - 1, "选空地落台只扣一枚营造匣")
	for cell in [SITE, SITE + Vector2i(1, 0), SITE + Vector2i(0, 1), SITE + Vector2i(1, 1)]:
		_check(_w.building_at(cell) == b, "问道台占位 " + str(cell))
	_check(int(_w.stats["wendao_built"]) == 1 and _w.wendao_cycle_started and _w.wendao_phase_ticks == 0, "落台即记统计并启动周期")
	_check(not _w.wendao_candidate.is_empty() and _w.wendao_candidate_name() != "" and Defs.WENDAO_ROOTS.has(_w.wendao_candidate_root()), "落台立即显现首位候补")
	var first: Dictionary = _w.wendao_candidate.duplicate(true)
	_check(not _w._wendao_profile_in_use(str(first["profile_id"])) and str(first["profile_id"]) != "qinglan" and str(first["profile_id"]) != "yanzhou", "候选只从十二名新弟子里选且不与原两位重名")
	_check(int(first["cultivation"]) >= 0 and int(first["cultivation"]) <= 30 and int(first["realm_tier"]) == 0, "候选修为在0–30且从炼气起步")
	_check(_w.wendao_days_left() == 30.0 and _w.wendao_stones == 0 and _w.wendao_auto_status() == "needs_stones", "零供奉时等待集齐四石且有30天倒计时")
	_check(not _w.can_build(Defs.WENDAO_KIND) and _w.place_building(Defs.WENDAO_KIND, Vector2i(34, 30)) == null and _w.casket_count() == Defs.INITIAL_CASKETS - 1, "同宗门只能有一座问道台")
	_tick(299)
	_check(_w.wendao_candidate == first and _w.wendao_phase_ticks == 299 and absf(_w.wendao_days_left() - 0.1) < 0.0001 and _w.disciples.size() == 2, "第299刻仍是原候补且只余0.1天，无供奉绝不招募")
	_tick()
	_check(_w.wendao_phase_ticks == 0 and _w.wendao_days_left() == 30.0 and not _w.wendao_candidate.is_empty(), "第300刻更新候补并重置周期")
	_check(_w.wendao_candidate != first and _w.disciples.size() == 2 and int(_w.stats["wendao_recruited"]) == 0, "首次更新由确定性随机序列换出新候补，不因候补存在而免费招人")
	var other = _new_unlocked()
	other.place_building(Defs.WENDAO_KIND, SITE)
	_check(other.wendao_candidate == first, "同种子新世界的首候补一致")
	for i in 300:
		other.step_tick()
	_check(other.wendao_candidate == _w.wendao_candidate and other.wendao_rng_state == _w.wendao_rng_state, "独立推进300刻抽到同一候补且RNG状态一致")
	var changed: int = 0
	var previous: Dictionary = _w.wendao_candidate.duplicate(true)
	for r in 6:
		_tick(300)
		for skip in 300:
			other.step_tick()
		if _w.wendao_candidate != previous:
			changed += 1
		previous = _w.wendao_candidate.duplicate(true)
		_check(_w.wendao_candidate == other.wendao_candidate and _w.wendao_rng_state == other.wendao_rng_state, "多轮候补与RNG可复现 #%d" % r)
	_check(changed >= 5 and _w.disciples.size() == 2, "连续问灵仍有实际变化且不会手动/自动入册")


func _test_paid_candidate_recruited_automatically() -> void:
	_fresh_unlocked()
	var b = _w.place_building(Defs.WENDAO_KIND, SITE)
	_check(_w.storage_ring.add("lingshi", 4), "隔离夹具：在储物戒备好四枚灵石")
	var ring_before: int = _w.storage_ring.count("lingshi")
	_tick(17)
	_check(_w.disciples.size() == 2 and _w.wendao_stones == 0 and _w.wendao_phase_ticks == 17 and _w.storage_ring.count("lingshi") == ring_before, "戒内灵石再多也不会直接扣款或越过相邻灵渠自动结缘")
	_fresh_unlocked()
	_w.place_building(Defs.WENDAO_KIND, SITE)
	var chosen: Dictionary = _w.wendao_candidate.duplicate(true)
	_w.drain_events()
	for i in 3:
		_put_stone_on_feed()
		_tick()
		_check(_w.wendao_stones == i + 1 and _w.disciples.size() == 2 and _w.wendao_auto_status() == "needs_stones", "前三枚只入台寄存，不提前招募或扣款 #%d" % (i + 1))
	_put_stone_on_feed()
	_tick()
	_check(_w.belts[FEED].item == "" and _w.wendao_stones == 0 and _w.disciples.size() == 3, "第四枚经灵渠入台即自动结缘并只扣四枚")
	_check(_w.wendao_candidate.is_empty() and _w.wendao_phase_ticks == 0 and _w.wendao_days_left() == 30.0, "结缘即清候补并重新计30天，下一次问灵此后才到来")
	var d = _w.disciples[2]
	_check(d.index == 2 and d.recruited and d.profile_id == str(chosen["profile_id"]) and d.spirit_root == str(chosen["spirit_root"]), "新弟子保留测灵档案与实际灵根，紫霞等既有名称不变")
	_check(d.realm_tier == 0 and d.realm == "lianqi" and d.cultivation == int(chosen["cultivation"]) and d.phase == "idle" and not d.assigned_room and not d.stationed_at, "新弟子以候选修为从炼气闲置起步")
	_check(_w.disciple_name_at(2) == Defs.recruit_name(str(chosen["profile_id"])) and _w.disciple_root_at(2) == Defs.root_name(str(chosen["spirit_root"])), "名册和灵根按新弟子实际身份显示")
	var recruited: Array = _events("wendao_recruited")
	_check(int(_w.stats["wendao_recruited"]) == 1 and recruited.size() == 1 and recruited[0]["disciple"] == d and int(recruited[0]["spent"]) == 4, "自动结缘统计与事件只记一次，事件带实际弟子与扣费")
	_check(_events("wendao_target_set").is_empty() and _events("wendao_stone_received").size() == 4 and int(_w.stats["wendao_stones_received"]) == 4, "只记实体入台与结缘事件，不存在旧定向事件")
	_tick()
	_check(_w.wendao_phase_ticks == 1 and _w.wendao_candidate.is_empty() and _w.disciples.size() == 3, "新周期从第一刻正常推进，不另送候补")
	_tick(298)
	_check(_w.wendao_candidate.is_empty() and _w.wendao_phase_ticks == 299 and _w.wendao_stones == 0 and _w.disciples.size() == 3, "成功结缘后第299天仍无新候补，不提前重抽")
	_tick()
	_check(not _w.wendao_candidate.is_empty() and _w.wendao_phase_ticks == 0 and _w.wendao_stones == 0 and _w.disciples.size() == 3, "重新计时满30天更新实名候补，空囊仍不招募")
	_check(str(_w.wendao_candidate["profile_id"]) != str(chosen["profile_id"]) and _w._wendao_profile_in_use(str(_w.wendao_candidate["profile_id"])) == false and _w.wendao_auto_status() == "needs_stones", "已入册身份不再候补，新候补等待新的供奉")


func _test_funds_wait_for_next_candidate() -> void:
	_fresh_unlocked()
	_w.place_building(Defs.WENDAO_KIND, SITE)
	_w.drain_events()
	for i in 4:
		_put_stone_on_feed()
		_tick()
	_check(_w.disciples.size() == 3 and _w.wendao_candidate.is_empty() and _w.wendao_stones == 0 and _w.wendao_phase_ticks == 0, "首轮四石先结缘眼前候补，不预付下一位")
	for i in 4:
		_put_stone_on_feed()
		_tick()
	_check(_w.wendao_stones == 4 and _w.disciples.size() == 3 and _w.wendao_candidate.is_empty(), "候补空窗仍可实际寄存四枚灵石，不扣款不凭档招人")
	_check(_w.wendao_auto_status() == "awaiting_candidate" and _w.disciple_count_at_tier(0) == 1 and _w.disciple_capacity_for_tier(0) == 4, "供奉已在台、候补不足且有炼气席位时显示等问灵")
	var phase: int = _w.wendao_phase_ticks
	_check(phase == 4 and _w.wendao_days_left() == 29.6, "寄存不重置问灵周期，空窗计时钟照常前进")
	_tick(300 - phase - 1)
	_check(_w.wendao_phase_ticks == 299 and _w.wendao_candidate.is_empty() and _w.wendao_stones == 4 and _w.disciples.size() == 3, "到第299刻供奉原封保留，尚无候补可结缘")
	_w.drain_events()
	_tick()
	_check(_w.wendao_phase_ticks == 0 and _w.wendao_candidate.is_empty() and _w.wendao_stones == 0 and _w.disciples.size() == 4, "第300刻新候补到来后以已备四石自动结缘并重新计时")
	var d = _w.disciples[3]
	var evs: Array = _events("wendao_recruited")
	_check(evs.size() == 1 and evs[0]["disciple"] == d and int(evs[0]["spent"]) == 4 and d.index == 3 and d.recruited and d.realm == "lianqi", "跨空窗自动结缘事件指向实际第四位弟子")
	_check(int(_w.stats["wendao_recruited"]) == 2 and _w.wendao_auto_status() == "needs_stones", "统计累计两次，成功后再等下一轮供奉")


func _test_roster_exhaustion_and_real_cultivation() -> void:
	_fresh_unlocked()
	_w.place_building(Defs.WENDAO_KIND, SITE)
	var seen: Dictionary = {"qinglan": true, "yanzhou": true}
	var last_cultivation: int = 0
	var last_root: String = ""
	var last_pid: String = ""
	for n in 12:
		var chosen_pid: String = str(_w.wendao_candidate["profile_id"])
		_check(not seen.has(chosen_pid), "候补永不重复已入册身份 #%d" % n)
		seen[chosen_pid] = true
		var chosen_cult: int = int(_w.wendao_candidate["cultivation"])
		var chosen_root: String = str(_w.wendao_candidate["spirit_root"])
		for i in 4:
			_put_stone_on_feed()
			_tick()
		var d = _w.disciples[2 + n]
		_check(_w.disciples.size() == 3 + n and d.index == 2 + n and d.profile_id == chosen_pid and d.spirit_root == chosen_root and d.cultivation == chosen_cult and d.recruited, "第%d名由四枚实物供奉自动入册且档案逐字段一致" % (n + 1))
		_check(_w.wendao_stones == 0 and _w.wendao_candidate.is_empty() and _w.wendao_phase_ticks == 0 and int(_w.stats["wendao_recruited"]) == n + 1, "每名只付四石并重置问灵 #%d" % n)
		last_cultivation = chosen_cult
		last_root = chosen_root
		last_pid = chosen_pid
		if n < 11:
			d.realm_tier = 1
			d.realm = "zhuji"
			for skip in 300:
				_w.step_tick()
			_check(not _w.wendao_candidate.is_empty() and _w.wendao_phase_ticks == 0, "满30天问灵为剩余档案换出新候补 #%d" % n)
	_check(seen.size() == 14 and _w.disciples.size() == 14 and int(_w.stats["wendao_recruited"]) == 12 and _w.casket_count() == Defs.INITIAL_CASKETS - 1, "两原名加十二新名恰好十四人全部唯一，问道台只耗落成的那枚匣")
	_check(_w.wendao_candidate.is_empty() and _w.wendao_auto_status() == "roster_exhausted" and _w.wendao_stones == 0, "十二名用尽后候补为空、显示档案已尽")
	_check(_w._generate_wendao_candidate() == false and _w.wendao_candidate.is_empty(), "无剩余档案时不生成占位或重复候选")
	_tick(300)
	_check(_w.wendao_candidate.is_empty() and _w.wendao_phase_ticks == 0 and _w.wendao_auto_status() == "roster_exhausted" and _w.disciples.size() == 14, "档案尽后问灵不再造候补，也绝不乱招")
	# 新招的末位弟子不是陈列数据：实际入修炼室、服丹并按周期增长修为。
	var room = _w.place_building("xiulian", Vector2i(34, 24))
	var newbie = _w.disciples[13]
	_check(room != null and _w.assign_disciple(13, room), "自动招收的第十二位新人可被安排到修炼室")
	_check(newbie.assigned_room == room and room.occupant == 13 and newbie.phase == "idle" and room.input_buf["juqi_dan"] == 0, "刚入室待服时位置与状态正确")
	room.input_buf["juqi_dan"] = 1
	_tick(1)
	_check(newbie.phase == "serving" and newbie.assigned_room == room and newbie.buffer_level == 1, "入室并服下日常丹后进入修行")
	_tick(99)
	_check(newbie.cultivation == last_cultivation and newbie.progress_ticks == 99 and newbie.spirit_root == last_root and newbie.profile_id == last_pid, "修行未满周期前不提前加修为，保留末位入职档案")
	_tick(1)
	_check(newbie.cultivation == last_cultivation + 10 and newbie.assigned_room == room and newbie.realm_tier == 0, "新徒从自身入门修为起步，完整周期后增长十点")


func _test_capacity_holds_funds_and_candidate_updates() -> void:
	_fresh_unlocked()
	# 解锁记录仍在一份合法存档里；将两位都置回炼气只用于制造满额场景。
	for i in 2:
		_w.disciples[i].realm_tier = 0
		_w.disciples[i].realm = "lianqi"
	_w.place_building(Defs.WENDAO_KIND, SITE)
	_w.drain_events()
	_check(_w.disciple_capacity_for_tier(0) == 2 and _w.disciple_count_at_tier(0) == 2 and _w.wendao_auto_status() == "needs_stones", "炼气满两位且尚无供奉，先如实提示等候灵石")
	var blocked: Dictionary = _w.wendao_candidate.duplicate(true)
	for i in 5:
		_put_stone_on_feed()
		_tick()
		if i < 3:
			_check(_w.wendao_stones == i + 1 and _w.disciples.size() == 2 and _w.wendao_auto_status() == "needs_stones", "满额仍可逐渐集齐供奉 #%d" % (i + 1))
		elif i == 3:
			_check(_w.wendao_stones == 4 and _w.disciples.size() == 2 and _w.wendao_auto_status() == "quota_full", "第四枚到账即备齐，但满额不扣款")
		else:
			_check(_w.wendao_stones == 4 and _w.belts[FEED].item == "lingshi", "台内寄存上限四枚，第五枚留在灵渠不消失")
	_check(_w.disciples.size() == 2 and int(_w.stats["wendao_recruited"]) == 0 and _events("wendao_recruited").is_empty(), "哪怕四石已备，炼气无席位就绝不扣款或入册")
	_check(_w.wendao_auto_status() == "quota_full" and int(_w.stats["wendao_stones_received"]) == 4 and _events("wendao_stone_received").size() == 4, "四石已备但名额满才显示额度已满，入台统计仅四次")
	_check(_w.wendao_candidate == blocked and _w.wendao_stones == 4, "满额未扣四石，眼前候补完整保留")
	_tick(300 - int(_w.wendao_phase_ticks) - 1)
	_check(_w.wendao_phase_ticks == 299 and _w.wendao_candidate == blocked and _w.wendao_stones == 4, "满额期间第299刻仍是原候补，满额不会停摆计时")
	_tick()
	_check(_w.wendao_phase_ticks == 0 and _w.wendao_candidate != blocked and not _w.wendao_candidate.is_empty(), "满额期间仍按满30天更新候补，不因不招而停摆")
	var refreshed: Dictionary = _w.wendao_candidate.duplicate(true)
	_check(_w.wendao_stones == 4 and _w.disciples.size() == 2 and _w.wendao_auto_status() == "quota_full" and _w.belts[FEED].item == "lingshi", "更新候补不扣老供奉，第五枚仍等在相邻灵渠")
	_w.drain_events()
	_w.disciples[0].realm_tier = 1
	_w.disciples[0].realm = "zhuji"
	_check(_w.disciple_count_at_tier(0) == 1 and _w.disciple_capacity_for_tier(0) == 4 and _w.wendao_auto_status() == "ready", "一位筑基腾出炼气名额后，三条件齐备即转为待履约")
	_check(_w.disciples.size() == 2, "仅腾位不会在周期步骤之外偷跑结缘")
	_tick()
	_check(_w.disciples.size() == 3 and _w.wendao_stones == 0 and _w.wendao_candidate.is_empty() and _w.wendao_phase_ticks == 0 and _w.belts[FEED].item == "lingshi", "腾位后下一模拟刻自动招收保留的最新候补，恰扣四石并重置问灵")
	var joined = _w.disciples[2]
	_check(joined.index == 2 and joined.profile_id == str(refreshed["profile_id"]) and joined.spirit_root == str(refreshed["spirit_root"]) and joined.cultivation == int(refreshed["cultivation"]) and joined.recruited, "履约对象是更新后的候补，档案与实际入册完全一致")
	var recruiting: Array = _events("wendao_recruited")
	_check(recruiting.size() == 1 and recruiting[0]["disciple"] == joined and int(_w.stats["wendao_recruited"]) == 1, "腾位履约发出唯一成功事件")
	_tick()
	_check(_w.wendao_stones == 1 and _w.belts[FEED].item == "" and _w.disciples.size() == 3, "扣款腾出容量后，等在渠上的第五枚在下一模拟刻才正常入台")
	_check(_w.stats.has("wendao_recruited") and _w.stats.has("wendao_stones_received") and not _w.stats.has("wendao_targets_set"), "只保留自动结缘所需统计，不再产生定向计数")


func _test_real_stone_transport() -> void:
	_fresh_unlocked()
	_w.place_building(Defs.WENDAO_KIND, SITE)
	var source = _w.place_building("julingshi", Vector2i(32, 24))
	_check(source != null and _w.place_belt(Vector2i(31, 24), Vector2i.LEFT) and _w.place_belt(Vector2i(30, 24), Vector2i.LEFT), "聚灵石阵与两格相邻灵渠成线通向问道台")
	source.input_buf["lingye"] = 2
	_w.drain_events()
	_tick(79)
	var early: Array = _events("produced").filter(func(ev): return str(ev.get("item", "")) == "lingshi" and ev.get("building") == source)
	_check(early.is_empty() and int(_w.wendao_stones) == 0 and _w.belts[Vector2i(31, 24)].item == "" and source.crafting and _w.wendao_phase_ticks == 79, "真实聚灵石阵炼满八十天前尚未出货，道台不入账在途产物")
	_tick()
	var made: Array = _events("produced").filter(func(ev): return str(ev.get("item", "")) == "lingshi" and ev.get("building") == source)
	_check(made.size() == 1 and int(made[0]["amount"]) == 1 and int(source.output_buf["lingshi"]) == 0 and _w.belts[Vector2i(31, 24)].item == "lingshi" and int(_w.wendao_stones) == 0, "第八十天真实配方产出并被推上相邻灵渠，尚未到账")
	_tick(3)
	_check(_w.belts[Vector2i(31, 24)].item == "lingshi" and _w.belts[Vector2i(31, 24)].steps == 4 and _w.belts[Vector2i(30, 24)].item == "" and int(_w.wendao_stones) == 0, "真实灵石在首格灵渠走满四刻仍在运输途中")
	_tick()
	_check(_w.belts[Vector2i(31, 24)].item == "" and _w.belts[Vector2i(30, 24)].item == "lingshi" and int(_w.wendao_stones) == 0, "真实灵石第5刻抵达道台旁末格，仍需下一模拟刻才入库")
	_tick()
	var received: Array = _events("wendao_stone_received")
	_check(_w.belts[Vector2i(30, 24)].item == "" and int(_w.wendao_stones) == 1 and int(_w.stats["wendao_stones_received"]) == 1 and received.size() == 1 and int(received[0]["stored"]) == 1, "真实配方产物下一模拟刻入库，产出与接收各记一次")
	_check(_w.disciples.size() == 2 and _w.wendao_auto_status() == "needs_stones" and _w.wendao_phase_ticks < 90, "仅到账一枚不触发四石结缘，周期正常前进")


func _test_demolish_pause_and_resume() -> void:
	_fresh_unlocked()
	var b = _w.place_building(Defs.WENDAO_KIND, SITE)
	for i in 3:
		_put_stone_on_feed()
		_tick()
	_tick(37)
	_check(int(_w.wendao_stones) == 3 and int(_w.wendao_phase_ticks) == 40 and _w.disciples.size() == 2 and _w.wendao_auto_status() == "needs_stones", "拆前台内寄存三枚且周期已走四十刻，不提前结缘")
	var saved_candidate: Dictionary = _w.wendao_candidate.duplicate(true)
	var saved_phase: int = _w.wendao_phase_ticks
	var saved_rng: int = _w.wendao_rng_state
	var saved_elapsed: int = _w.elapsed_ticks
	_check(_w.remove_building_at(SITE) and _w.wendao_building() == null and _w.casket_count() == Defs.INITIAL_CASKETS, "拆除问道台返还凡阶营造匣")
	_check(int(_w.stats["wendao_built"]) == 1 and int(_w.stats["wendao_stones_received"]) == 3 and int(_w.stats["wendao_recruited"]) == 0, "拆除不撤销已达成统计")
	_check(_w.wendao_cycle_started and _w.wendao_phase_ticks == saved_phase and _w.wendao_candidate == saved_candidate and _w.wendao_rng_state == saved_rng, "拆除保留当前候补、周期进度与随机序列")
	_check(_w.wendao_stones == 0 and int(_w.storage_ring.count("lingshi")) == 3 and _w.storage_ring.count(Defs.CASKET_OUTPUT) == Defs.INITIAL_CASKETS, "整拆把台内三枚未花灵石与营造匣一起原子返还储物戒，清空台内保管")
	_check(_w.wendao_days_left() == 0.0 and _w.wendao_auto_status() == "inactive", "拆后暂停：不显示倒计时且不会自动结缘")
	_tick(430)
	_check(_w.elapsed_ticks == saved_elapsed + 430 and _w.wendao_phase_ticks == saved_phase and _w.wendao_candidate == saved_candidate and _w.wendao_stones == 0 and _w.wendao_rng_state == saved_rng, "无台期间世界继续走时道台自身冻结，不重扣已退灵石或凭空招人")
	var rebuilt = _w.place_building(Defs.WENDAO_KIND, Vector2i(34, 24))
	_check(rebuilt != null and int(_w.stats["wendao_built"]) == 2 and _w.casket_count() == Defs.INITIAL_CASKETS - 1, "拆后另择地重建成功并再记落成统计")
	_check(_w.wendao_phase_ticks == saved_phase and _w.wendao_candidate == saved_candidate and _w.wendao_stones == 0, "重建从原刻续接，不免费重抽；已退的灵石不被继承")
	_tick(300 - saved_phase - 1)
	_check(_w.wendao_phase_ticks == 299 and _w.wendao_candidate == saved_candidate and _w.wendao_stones == 0 and _w.disciples.size() == 2, "重建后第299刻仍保留原候补，戒内三石不算台内供奉")
	_tick()
	_check(not _w.wendao_candidate.is_empty() and _w.wendao_candidate != saved_candidate and Defs.WENDAO_ROOTS.has(_w.wendao_candidate_root()), "重建后的原定更新刻正常测灵换出新候补")
	_check(int(_w.wendao_stones) == 0 and int(_w.storage_ring.count("lingshi")) == 3 and int(_w.stats["wendao_recruited"]) == 0 and _w.wendao_auto_status() == "needs_stones", "重建不重复退款、不吞回戒内灵石或凭旧退款自动招人")
	# 再次拆除不应把此前已退的三枚再复制一份。
	_check(_w.remove_building_at(Vector2i(34, 24)) and int(_w.storage_ring.count("lingshi")) == 3 and _w.casket_count() == Defs.INITIAL_CASKETS and _w.wendao_stones == 0, "空台再拆只返营造匣，不重复返还已退灵石")


func _test_guide_tail() -> void:
	_fresh_unlocked()
	_w.stats.merge({
		"qi_belt_flow": 1, "lingye": 1, "qingya_cao": 1, "juqi_dan": 1, "room_assigned": 1,
		"cultivation_peak": Defs.CULTIVATION_CAP, "zhuji_dan_crafted": 1, "peiyuan_dan_crafted": 1,
		"peiyuan_dan_consumed": 12, "ningjin_dan_crafted": 1, "jindan_breakthroughs": 1,
	}, true)
	_w.vein_awake = true
	_w._sync_guides()
	_check(str(_w.current_guide().get("id", "")) == "wendao_built" and _w.guide_progress("wendao_built") == 0, "旧十项与首位金丹四步完成后才追加问道台目标")
	_w.place_building(Defs.WENDAO_KIND, SITE)
	_check(str(_w.current_guide().get("id", "")) == "wendao_recruited" and _w.guide_progress("wendao_built") == 1 and _w.guide_done.has("wendao_built"), "落台后第一目标完成并推进到首次结缘")
	_tick(3)
	_check(str(_w.current_guide().get("id", "")) == "wendao_recruited" and _w.guide_progress("wendao_recruited") == 0 and _w.disciples.size() == 2, "仅落台未结缘不会误判问道篇完成")
	for i in 4:
		_put_stone_on_feed()
		_tick()
	_check(_w.disciples.size() == 3 and str(_w.current_guide().get("id", "")) == "lingpu_built" and _w.guide_progress("wendao_recruited") == 1 and _w.guide_done.has("wendao_recruited"), "四石触发真实自动结缘后，问道篇两目标自然完成并续接五行司职")
	_check(Defs.all_guides().size() == 19 and Defs.M3_GUIDE.size() == 4 and Defs.WENDAO_GUIDE.size() == 2 and Defs.WUXING_GUIDE.size() == 3, "原十步、原金丹四步、问道两步不改，只在末尾加五行三步")
