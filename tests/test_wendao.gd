extends RefCounted
## 问道台：第二次筑基解锁、实体寄存灵石、五行定向、动态名册与追加手札。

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


func _fresh_unlocked() -> void:
	_w = SimWorld.new()
	_w.sect_first_breakthrough_done = true
	for i in 2:
		var d = _w.disciples[i]
		d.realm_tier = 1
		d.realm = "zhuji"
		d.cultivation = 0
	_w.stats["second_breakthroughs"] = 1


func _tick(n: int = 1) -> void:
	for i in n:
		_w.step_tick()


func _events(kind: String) -> Array:
	return _w.events.filter(func(ev): return str(ev.get("type", "")) == kind)


func _put_stone_on_feed() -> void:
	_w.place_belt(FEED, Vector2i.UP)
	_w.belts[FEED].item = "lingshi"
	_w.belts[FEED].steps = 2


func run_all(_tree: SceneTree = null) -> int:
	passed = 0
	failed = 0
	print("--- 问道台与动态名册 ---")
	_test_unlock_gate_and_settlement()
	_test_candidate_cycle_and_recruitment()
	_test_dynamic_roster_and_capacity()
	_test_stone_logistics_and_cap()
	_test_directed_next_candidate_only()
	_test_demolish_pause_and_resume()
	_test_guide_tail()
	return failed


func _test_unlock_gate_and_settlement() -> void:
	_w = SimWorld.new()
	_check(not _w.wendao_unlocked() and not _w.can_build(Defs.WENDAO_KIND), "第二筑基前问道台未解锁")
	_check(_w.place_building(Defs.WENDAO_KIND, SITE) == null and _w.casket_count() == Defs.INITIAL_CASKETS, "未解锁不可落台且不扣匣")
	_check(_w.wendao_building() == null and not _w.wendao_cycle_started and _w.wendao_candidate.is_empty() and _w.wendao_seconds_left() == 0.0, "未落台没有候选或倒计时")
	_check(not _w.recruit_wendao_candidate() and not _w.set_wendao_target("wood"), "未落台不可招募或定向")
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


func _test_candidate_cycle_and_recruitment() -> void:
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
	_check(_w.wendao_seconds_left() == 30.0 and _w.can_recruit_wendao_candidate(), "初候补可招且有30秒倒计时")
	_check(not _w.can_build(Defs.WENDAO_KIND) and _w.place_building(Defs.WENDAO_KIND, Vector2i(34, 30)) == null and _w.casket_count() == Defs.INITIAL_CASKETS - 1, "同宗门只能有一座问道台")
	_tick(299)
	_check(_w.wendao_candidate == first and _w.wendao_phase_ticks == 299 and absf(_w.wendao_seconds_left() - 0.1) < 0.0001, "第299刻仍是原候补且只余0.1秒")
	_tick()
	_check(_w.wendao_phase_ticks == 0 and _w.wendao_seconds_left() == 30.0 and not _w.wendao_candidate.is_empty(), "第300刻换候补并重置周期")
	_check(_w.wendao_candidate != first, "首次更新由确定性随机序列换出新候补")
	# 另一座同种子世界应逐轮得到相同答案。
	var other = SimWorld.new()
	other.sect_first_breakthrough_done = true
	for i in 2:
		other.disciples[i].realm_tier = 1
		other.disciples[i].realm = "zhuji"
	other.stats["second_breakthroughs"] = 1
	other.place_building(Defs.WENDAO_KIND, SITE)
	_check(other.wendao_candidate == first, "新世界首候补同种子可复现")
	_w.drain_events()
	other.drain_events()
	# 主世界已轮换一次；独立世界也走到同一轮后从相同状态比较后续序列。
	for i in 300:
		other.step_tick()
	_check(other.wendao_candidate == _w.wendao_candidate and other.wendao_rng_state == _w.wendao_rng_state, "独立推进300刻与主世界抽到同一候补")
	var rounds: int = 12
	var changed: int = 0
	var previous: Dictionary = _w.wendao_candidate.duplicate(true)
	for r in rounds:
		_tick(300)
		other.step_tick()
		# 对齐另一世界只需以相同总刻数推进。
		for skip in 299:
			other.step_tick()
		if _w.wendao_candidate != previous:
			changed += 1
		previous = _w.wendao_candidate.duplicate(true)
		_check(_w.wendao_candidate == other.wendao_candidate and _w.wendao_rng_state == other.wendao_rng_state, "多轮候补序列与RNG状态可复现 #%d" % r)
		_check(int(_w.wendao_candidate["cultivation"]) >= 0 and int(_w.wendao_candidate["cultivation"]) <= 30, "每轮修为均合法 #%d" % r)
	_check(changed >= rounds - 1, "定时轮换会实际带来不同候补")
	var chosen: Dictionary = _w.wendao_candidate.duplicate(true)
	_w.events.clear()
	_check(_w.recruit_wendao_candidate(), "名额足够时可招收入门")
	_check(_w.disciples.size() == 3 and _w.wendao_candidate.is_empty(), "入门后名册增至三位且候补位清空")
	var d = _w.disciples[2]
	_check(d.index == 2 and d.recruited and d.profile_id == str(chosen["profile_id"]) and d.spirit_root == str(chosen["spirit_root"]), "新弟子保留测灵档案")
	_check(d.realm_tier == 0 and d.realm == "lianqi" and d.cultivation == int(chosen["cultivation"]) and d.phase == "idle" and not d.assigned_room, "新弟子以候选修为从炼气闲置起步")
	_check(int(_w.stats["wendao_recruited"]) == 1 and _events("wendao_recruited").size() == 1 and _events("wendao_recruited")[0]["disciple"] == d, "招募统计与事件只记一次")
	_check(_w.disciple_name_at(2) == Defs.recruit_name(str(chosen["profile_id"])) and _w.disciple_root_at(2) == Defs.root_name(str(chosen["spirit_root"])), "名册和灵根按新弟子实际身份显示")
	_check(not _w.recruit_wendao_candidate() and _w.disciples.size() == 3 and int(_w.stats["wendao_recruited"]) == 1, "空候补不可重复招募或误加弟子")
	_tick(150)
	_check(_w.wendao_candidate.is_empty(), "招收入门后等待下一轮测灵而非立刻免费补人")
	_tick(150)
	_check(not _w.wendao_candidate.is_empty() and str(_w.wendao_candidate["profile_id"]) != str(chosen["profile_id"]), "下一轮到来时新候补不会重复已入门弟子")


func _test_dynamic_roster_and_capacity() -> void:
	_fresh_unlocked()
	_w.place_building(Defs.WENDAO_KIND, SITE)
	var seen: Dictionary = {"qinglan": true, "yanzhou": true}
	for n in 12:
		_check(_w.can_recruit_wendao_candidate(), "十二轮逐名招募名额可用 #%d" % n)
		var chosen_pid: String = str(_w.wendao_candidate["profile_id"])
		_check(not seen.has(chosen_pid), "候补永不重复已入册身份 #%d" % n)
		seen[chosen_pid] = true
		var chosen_cult: int = int(_w.wendao_candidate["cultivation"])
		var chosen_root: String = str(_w.wendao_candidate["spirit_root"])
		_check(_w.recruit_wendao_candidate(), "招收入门成功 #%d" % n)
		var d = _w.disciples[2 + n]
		_check(d.index == 2 + n and d.profile_id == chosen_pid and d.spirit_root == chosen_root and d.cultivation == chosen_cult and d.recruited, "第%d名档案逐字段一致" % (n + 1))
		# 每批最多四名炼气同门；将已招弟子送入筑基以继续检验其余十二份档案。
		if n < 11:
			_check(_w.disciple_count_at_tier(0) == 1 and _w.disciple_capacity_for_tier(0) == 4, "已有筑基同门时每名新炼气弟子可入四席之一")
			d.realm_tier = 1
			d.realm = "zhuji"
		_tick(300)
	_check(seen.size() == 14 and _w.disciples.size() == 14 and int(_w.stats["wendao_recruited"]) == 12, "两原名加十二新名恰好十四人全部唯一")
	_check(_w.wendao_candidate.is_empty() and not _w.can_recruit_wendao_candidate(), "十二名新弟子用尽后候补为空且不可再招")
	_check(_w._generate_wendao_candidate() == false and _w.wendao_candidate.is_empty(), "无剩余档案时不生成占位或重复候选")
	# 满员与腾位：以初始两位都仍在炼气为一个合法的高境界名额场景。
	_fresh_unlocked()
	_w.disciples[0].realm_tier = 0
	_w.disciples[0].realm = "lianqi"
	_w.disciples[1].realm_tier = 0
	_w.disciples[1].realm = "lianqi"
	_w.place_building(Defs.WENDAO_KIND, SITE)
	_check(_w.disciple_capacity_for_tier(0) == 2 and _w.disciple_count_at_tier(0) == 2, "炼气满两位时名额为二")
	var blocked: Dictionary = _w.wendao_candidate.duplicate(true)
	_check(not _w.can_recruit_wendao_candidate() and not _w.recruit_wendao_candidate(), "满员时招募被拒绝")
	_check(_w.wendao_candidate == blocked and _w.disciples.size() == 2 and int(_w.stats["wendao_recruited"]) == 0, "满员拒绝不吞候补、不改变名册统计")
	_tick(300)
	_check(_w.wendao_candidate != blocked and _w.wendao_candidate != {} and not _w.can_recruit_wendao_candidate(), "满员仍会测出并替换候补但不自动入册")
	_w.disciples[0].realm_tier = 1
	_w.disciples[0].realm = "zhuji"
	_check(_w.disciple_count_at_tier(0) == 1 and _w.disciple_capacity_for_tier(0) == 4 and _w.can_recruit_wendao_candidate(), "一人筑基后炼气名额升为四，候补可招")
	var entry_cultivation: int = int(_w.wendao_candidate["cultivation"])
	_check(_w.recruit_wendao_candidate(), "腾位后招收成功")
	# 新弟子确实可入修炼室并获得修为，而不是只陈列在名册。
	var room = _w.place_building("xiulian", Vector2i(34, 24))
	_check(room != null and _w.assign_disciple(2, room), "新招弟子可被安排到修炼室")
	_check(_w.disciples[2].assigned_room == room and room.occupant == 2 and _w.disciples[2].phase == "idle" and room.input_buf["juqi_dan"] == 0, "刚入室待服时位置与状态正确")
	room.input_buf["juqi_dan"] = 1
	_tick(1)
	_check(_w.disciples[2].phase == "serving" and _w.disciples[2].assigned_room == room and _w.disciples[2].buffer_level == 1, "入室并服下日常丹后进入修行")
	_tick(98)
	_check(_w.disciples[2].cultivation == entry_cultivation and _w.disciples[2].progress_ticks == 98, "修行未满一百刻前不提前加修为")
	_tick(1)
	_check(_w.disciples[2].cultivation == entry_cultivation and _w.disciples[2].progress_ticks == 99, "炼气服丹第九十九刻仍不提前结算")
	_tick(1)
	_check(_w.disciples[2].cultivation == entry_cultivation + 10 and _w.disciples[2].assigned_room == room, "新徒从自身入门修为起步，服丹一百刻后增长十点")
	var front = _w.disciples[2].cultivation
	room.input_buf["juqi_dan"] = 1
	_tick(100)
	_check(_w.disciples[2].cultivation == front and _w.disciples[2].progress_ticks == 99, "第二枚丹同样走满修行周期，不瞬时叠加")
	_tick(1)
	_check(_w.disciples[2].cultivation == front + 10 and _w.disciples[2].assigned_room == room, "后续服药仍可继续提升同一新弟子的修为")


func _test_stone_logistics_and_cap() -> void:
	_fresh_unlocked()
	var b = _w.place_building(Defs.WENDAO_KIND, SITE)
	_w.events.clear()
	_check(_w.wendao_stones == 0 and not _w.can_set_wendao_target("water"), "无寄存灵石不可定向")
	_check(not _w.set_wendao_target("water") and _w.wendao_stones == 0 and _w.wendao_guaranteed_root == "" and int(_w.stats["wendao_targets_set"]) == 0, "失败的定向不扣费不留状态")
	for i in 5:
		_put_stone_on_feed()
		_tick()
		if i < 4:
			_check(int(_w.wendao_stones) == i + 1 and _w.belts[FEED].item == "", "相邻渠上灵石送达后记入道台 #%d" % (i + 1))
		else:
			_check(int(_w.wendao_stones) == 4 and _w.belts[FEED].item == "lingshi", "寄存上限4枚，第5枚留在灵渠不消失")
	_check(int(_w.stats["wendao_stones_received"]) == 4 and _events("wendao_stone_received").size() == 4, "入库统计仅计已接收的四枚")
	_check(_events("produced").is_empty() and _events("wendao_recruited").is_empty(), "吸收供养灵石不把灵石误当产物或人数")
	_tick(10)
	_check(int(_w.wendao_stones) == 4 and _w.belts[FEED].item == "lingshi", "寄存满时原灵石仍在渠上等待，不凭空消耗")
	_check(_w.set_wendao_target("earth") and int(_w.wendao_stones) == 3, "确认定向只扣一枚寄存灵石")
	_tick()
	_check(int(_w.wendao_stones) == 4 and _w.belts[FEED].item == "", "腾出一格后可接收第5枚在途灵石")
	# 真正从聚灵石阵生产到灵渠送达，而不是只摆放测试灵石。
	_fresh_unlocked()
	_w.place_building(Defs.WENDAO_KIND, SITE)
	var source = _w.place_building("julingshi", Vector2i(32, 24))
	_check(source != null and _w.place_belt(Vector2i(31, 24), Vector2i.LEFT) and _w.place_belt(Vector2i(30, 24), Vector2i.LEFT), "聚灵石阵与相邻灵渠成线")
	_w.drain_events()
	source.output_buf["lingshi"] = 1
	_tick(1)
	_check(_w.belts[Vector2i(31, 24)].item == "lingshi" and _w.belts[Vector2i(30, 24)].item == "" and int(_w.wendao_stones) == 0, "灵石先离开石阵进入首格灵渠，尚未入库")
	_tick(3)
	_check(_w.belts[Vector2i(31, 24)].item == "lingshi" and int(_w.wendao_stones) == 0, "渠上运输需要时间，未瞬移扣款")
	_tick(1)
	_check(_w.belts[Vector2i(31, 24)].item == "" and _w.belts[Vector2i(30, 24)].item == "lingshi" and int(_w.wendao_stones) == 0, "第5刻灵石流入道台旁末格")
	_tick()
	_check(_w.belts[Vector2i(30, 24)].item == "" and int(_w.wendao_stones) == 1 and int(_w.stats["wendao_stones_received"]) == 1, "下一模拟刻道台从实体灵渠收入寄存灵石")
	var received_events: Array = _events("wendao_stone_received")
	_check(received_events.size() == 1 and int(received_events[0]["stored"]) == 1 and int(source.output_buf["lingshi"]) == 0 and int(_w.wendao_stones) == 1, "预置在石阵产出仓的一枚灵石经两格灵渠送达，入库统计只记一次")
	# 再由真实配方生产：投入两份灵液，炼满80刻产出灵石并自动送渠。
	_fresh_unlocked()
	_w.place_building(Defs.WENDAO_KIND, SITE)
	source = _w.place_building("julingshi", Vector2i(32, 24))
	_w.place_belt(Vector2i(31, 24), Vector2i.LEFT)
	_w.place_belt(Vector2i(30, 24), Vector2i.LEFT)
	source.input_buf["lingye"] = 2
	_w.drain_events()
	_tick(79)
	var early_lingshi: Array = _events("produced").filter(func(ev): return str(ev.get("item", "")) == "lingshi" and ev.get("building") == source)
	_check(early_lingshi.is_empty() and int(_w.wendao_stones) == 0 and _w.belts[Vector2i(31, 24)].item == "" and source.crafting, "真实聚灵石阵炼满79刻尚未出货，道台不入账在途产物")
	_tick(1)
	var lingshi_made: Array = _events("produced").filter(func(ev): return str(ev.get("item", "")) == "lingshi" and ev.get("building") == source)
	_check(lingshi_made.size() == 1 and int(lingshi_made[0]["amount"]) == 1 and int(source.output_buf["lingshi"]) == 0 and _w.belts[Vector2i(31, 24)].item == "lingshi" and int(_w.wendao_stones) == 0, "第80刻真实配方产出并被推上相邻灵渠，尚未到账")
	_tick(3)
	_check(_w.belts[Vector2i(31, 24)].item == "lingshi" and _w.belts[Vector2i(31, 24)].steps == 4 and _w.belts[Vector2i(30, 24)].item == "" and int(_w.wendao_stones) == 0, "真实灵石在首格灵渠走满四刻仍在运输途中")
	_tick(1)
	_check(_w.belts[Vector2i(31, 24)].item == "" and _w.belts[Vector2i(30, 24)].item == "lingshi" and int(_w.wendao_stones) == 0, "真实灵石第5刻抵达道台旁末格，仍需下一模拟刻才入库")
	_tick(1)
	var real_received: Array = _events("wendao_stone_received")
	_check(_w.belts[Vector2i(30, 24)].item == "" and int(_w.wendao_stones) == 1 and int(_w.stats["wendao_stones_received"]) == 1 and real_received.size() == 1 and int(real_received[0]["stored"]) == 1, "真实配方产物下一模拟刻入库，产出与接收各记一次")


func _test_directed_next_candidate_only() -> void:
	_fresh_unlocked()
	_w.place_building(Defs.WENDAO_KIND, SITE)
	var current: Dictionary = _w.wendao_candidate.duplicate(true)
	_w.drain_events()
	for i in 2:
		_put_stone_on_feed()
		_tick()
	_check(int(_w.wendao_stones) == 2 and _w.can_set_wendao_target("metal"), "两枚灵石寄存可定向")
	_check(_w.wendao_guaranteed_root == "" and _w.wendao_stones == 2 and current == _w.wendao_candidate, "仅满足条件不会自动扣费改运")
	_check(not _w.set_wendao_target("lightning") and _w.wendao_stones == 2 and _w.wendao_guaranteed_root == "", "非法灵根被拒绝且不扣费")
	_check(_w.set_wendao_target("metal") and _w.wendao_guaranteed_root == "metal" and _w.wendao_stones == 1 and int(_w.stats["wendao_targets_set"]) == 1, "确认定向立即锁定灵根并只扣一枚")
	_check(_w.wendao_candidate == current, "已付费保底不替换眼前候选")
	var target_events: Array = _events("wendao_target_set")
	_check(target_events.size() == 1 and str(target_events[0]["spirit_root"]) == "metal", "定向成功发出带灵根的事件")
	_check(not _w.can_set_wendao_target("water") and not _w.set_wendao_target("water") and _w.wendao_guaranteed_root == "metal" and _w.wendao_stones == 1, "已有待生效定向不可更改或再扣一枚")
	var phase_before: int = _w.wendao_phase_ticks
	_tick(299 - phase_before)
	_check(_w.wendao_candidate == current and _w.wendao_guaranteed_root == "metal" and _w.wendao_stones == 1, "保留当前候选到下一轮测灵")
	_tick()
	var promised: Dictionary = _w.wendao_candidate.duplicate(true)
	_check(str(promised["spirit_root"]) == "metal" and _w.wendao_guaranteed_root == "" and _w.wendao_stones == 1, "仅下一次测灵必得所选金灵根，保底随即兑现")
	_check(promised != current and int(promised["cultivation"]) >= 0 and int(promised["cultivation"]) <= 30, "保底只锁灵根，档案和修为仍由随机产生")
	# 不再付费时后续灵根回归随机，不会永久固定为金。
	var roots: Dictionary = {}
	for i in 24:
		_tick(300)
		roots[_w.wendao_candidate_root()] = true
	_check(roots.size() >= 2 and not (roots.size() == 1 and roots.has("metal")), "兑现一次后不继续锁定后续测灵")
	# 先招走眼前候补，已付费的保底仍应留给下一次测灵。
	_fresh_unlocked()
	_w.place_building(Defs.WENDAO_KIND, SITE)
	_put_stone_on_feed()
	_tick()
	_check(_w.set_wendao_target("wood") and _w.wendao_stones == 0 and _w.wendao_guaranteed_root == "wood", "第二座台验证木灵根定向")
	var old: Dictionary = _w.wendao_candidate.duplicate(true)
	_tick(7)
	_check(_w.recruit_wendao_candidate() and _w.wendao_candidate.is_empty() and _w.wendao_guaranteed_root == "wood", "招走当前候补不清除已付费保底")
	_check(str(old["spirit_root"]) == "wood" or _w.wendao_guaranteed_root == "wood", "是否原本同根不影响待生效保底")
	_tick(291)
	_check(_w.wendao_candidate.is_empty() and _w.wendao_guaranteed_root == "wood" and _w.wendao_seconds_left() == 0.1, "候补空窗到仅余0.1秒时保底仍在等待下一轮")
	_tick()
	_check(str(_w.wendao_candidate.get("spirit_root", "")) == "wood" and _w.wendao_guaranteed_root == "", "下一轮新候补兑现木灵根并清空待生效标记")
	_check(int(_w.wendao_stones) == 0 and int(_w.stats["wendao_targets_set"]) == 1, "同一保底只收费一次")


func _test_demolish_pause_and_resume() -> void:
	_fresh_unlocked()
	var b = _w.place_building(Defs.WENDAO_KIND, SITE)
	for i in 3:
		_put_stone_on_feed()
		_tick()
	_tick(37)
	_check(_w.set_wendao_target("fire") and int(_w.wendao_stones) == 2, "拆前寄存三枚并花一枚定向火灵根")
	var saved_candidate: Dictionary = _w.wendao_candidate.duplicate(true)
	var saved_phase: int = _w.wendao_phase_ticks
	var saved_rng: int = _w.wendao_rng_state
	var saved_elapsed: int = _w.elapsed_ticks
	_check(_w.remove_building_at(SITE) and _w.wendao_building() == null and _w.casket_count() == Defs.INITIAL_CASKETS, "拆除问道台返还凡阶营造匣")
	_check(int(_w.stats["wendao_built"]) == 1 and int(_w.stats["wendao_stones_received"]) == 3, "拆除不撤销已达成统计")
	_check(_w.wendao_cycle_started and _w.wendao_phase_ticks == saved_phase and _w.wendao_candidate == saved_candidate, "拆除保留当前候补与周期进度")
	_check(_w.wendao_guaranteed_root == "" and _w.wendao_stones == 0 and _w.wendao_rng_state == saved_rng and int(_w.storage_ring.count("lingshi")) == 3, "拆台退回寄存的两枚灵石与已付的一枚保底灵石，清空台内保管状态")
	_check(_w.wendao_seconds_left() == 0.0 and not _w.can_recruit_wendao_candidate() and not _w.can_set_wendao_target("water"), "拆后暂停：不显示倒计时、不可招募或再定向")
	_tick(430)
	_check(_w.elapsed_ticks == saved_elapsed + 430 and _w.wendao_phase_ticks == saved_phase and _w.wendao_candidate == saved_candidate and _w.wendao_guaranteed_root == "" and _w.wendao_stones == 0 and _w.wendao_rng_state == saved_rng, "无台期间世界继续走时，道台自身完全冻结，不会把已退的灵石再扣一次")
	_check(_w.place_building(Defs.WENDAO_KIND, Vector2i(34, 24)) != null and int(_w.stats["wendao_built"]) == 2 and _w.casket_count() == Defs.INITIAL_CASKETS - 1, "拆后另择地重建成功并再记落成统计")
	_check(_w.wendao_phase_ticks == saved_phase and _w.wendao_candidate == saved_candidate and _w.wendao_guaranteed_root == "" and _w.wendao_stones == 0, "重建从原刻续接，不免费重抽；已退的灵石和保底不被重建继承")
	_tick(300 - saved_phase)
	_check(not _w.wendao_candidate.is_empty() and Defs.WENDAO_ROOTS.has(str(_w.wendao_candidate.get("spirit_root", ""))) and _w.wendao_guaranteed_root == "", "重建后的原定更新刻正常测灵，不再带定向保底")
	_check(int(_w.wendao_stones) == 0 and int(_w.storage_ring.count("lingshi")) == 3 and int(_w.stats["wendao_recruited"]) == 0, "重建不重复退款、不吞回灵石或自动招人")
	# 招完后在空候补窗口拆建，不应靠拆建刷出即时新候补。
	_tick(12)
	_check(_w.recruit_wendao_candidate() and _w.wendao_candidate.is_empty(), "空窗测试先招走候补")
	var empty_phase: int = _w.wendao_phase_ticks
	var empty_rng: int = _w.wendao_rng_state
	_check(_w.remove_building_at(Vector2i(34, 24)) and _w.wendao_candidate.is_empty(), "空窗期可拆台")
	_check(_w.place_building(Defs.WENDAO_KIND, SITE) != null, "空窗期可重建")
	_check(_w.wendao_candidate.is_empty() and _w.wendao_phase_ticks == empty_phase and _w.wendao_rng_state == empty_rng, "拆建不会提前测灵或额外消耗随机序列")
	_tick(300 - empty_phase)
	_check(not _w.wendao_candidate.is_empty() and _w.recruit_wendao_candidate(), "原定周期到点恢复测灵且新候补可招")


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
	_check(str(_w.current_guide().get("id", "")) == "wendao_recruited" and _w.guide_progress("wendao_built") == 1 and _w.guide_done.has("wendao_built"), "落台后第一目标完成并推进到首次招募")
	_w.recruit_wendao_candidate()
	_check(str(_w.current_guide().get("id", "")) == "lingpu_built" and _w.guide_progress("wendao_recruited") == 1 and _w.guide_done.has("wendao_recruited"), "招入首位新弟子后问道篇两目标完成，手札续接五行司职首步")
	_check(Defs.all_guides().size() == 19 and Defs.M3_GUIDE.size() == 4 and Defs.WENDAO_GUIDE.size() == 2 and Defs.WUXING_GUIDE.size() == 3, "原十步、原金丹四步、问道两步不改，只在末尾加五行三步")
