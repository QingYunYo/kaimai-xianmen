extends RefCounted
## M2-A 确定性模拟回归：青岚谷、产线、丹方、泉眼、修炼破境、荣誉与手札。

const Defs := preload("res://scripts/sim/game_defs.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")
const Advisor := preload("res://scripts/sim/production_advisor.gd")

var passed: int = 0
var failed: int = 0
var _w


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _fresh() -> void:
	_w = SimWorld.new()


func _tick(n: int = 1) -> void:
	for i in n:
		_w.step_tick()


func _b(kind: String):
	for b in _w.buildings:
		if b.kind == kind:
			return b
	return null


func _no_error(fn: Callable, msg: String) -> void:
	var ok = fn.call()
	_check(ok != null, msg)


func run_all(_tree: SceneTree = null) -> int:
	passed = 0
	failed = 0
	print("--- M2-A 模拟世界 ---")
	_test_geometry()
	_test_sources_and_wild()
	_test_belts_and_collector()
	_test_machine_buffers_and_recipes()
	_test_production_advisor()
	_test_m3_advisor()
	_test_m3_alpha()
	_test_round_robin()
	_test_vein_and_boost()
	_test_cultivation_and_rewards()
	_test_second_disciple()
	_test_skip_and_remove()
	_test_full_playthrough()
	return failed


func _test_geometry() -> void:
	_fresh()
	_check(Defs.MAP_SIZE == Vector2i(64, 48), "青岚谷 64×48")
	_check(_w.buildings.size() == 7, "七处固定地标均有实体，四处在开局雾外")
	for pair in [["lingyan_a", Defs.LINGYAN_A_ORIGIN], ["qingya_field", Defs.QINGYA_FIELD_ORIGIN], ["lingyan_b", Defs.LINGYAN_B_ORIGIN], ["chiyang_field", Defs.CHIYANG_FIELD_ORIGIN], ["quanyan", Defs.VEIN_ORIGIN], ["xuanyin_field", Defs.XUANYIN_FIELD_ORIGIN], ["zixia_field", Defs.ZIXIA_FIELD_ORIGIN]]:
		var b = _b(pair[0])
		_check(b != null and b.origin == pair[1], "固定坐标 " + pair[0])
		_check(_w.building_at(b.origin) == b and _w.building_at(b.origin + Vector2i(1, 1)) == b, "占位四格 " + pair[0])
	_check(_w.is_landmark_locked(Defs.LINGYAN_B_ORIGIN) and _w.is_building_locked(_b("lingyan_b")), "灵眼乙首破前锁")
	_check(_w.is_landmark_locked(Defs.VEIN_ORIGIN) and _w.is_building_locked(_b("quanyan")), "泉眼在境界雾外环，开局不可用")
	for t in [Vector2i(2, 24), Vector2i(61, 24), Vector2i(24, 2), Vector2i(24, 45), Vector2i(0, 0), Vector2i(63, 47)]:
		_check(_w.is_terrain_blocked(t), "外圈三格不可建 " + str(t))
	for t in [Vector2i(3, 3), Vector2i(60, 44), Vector2i(32, 24)]:
		_check(not _w.is_terrain_blocked(t), "内域可建 " + str(t))
	_check(_w.can_build("julingzhen") and _w.can_build("danlu") and _w.can_build("xiulian"), "初始三种可建")
	_check(not _w.can_build("julingshi") and not _w.can_build("lingtian"), "首破前不出聚灵石阵且灵田不可建")
	var b = _w.place_building("julingzhen", Vector2i(33, 19))
	_check(b != null and _w.casket_count() == 5, "落位扣营造匣")
	_check(not _w.can_place_building("danlu", Vector2i(34, 20)), "占位重叠拒绝")
	_check(_w.place_belt(Vector2i(32, 19), Vector2i.RIGHT), "铺渠")
	_check(not _w.can_place_building("danlu", Vector2i(31, 18)) and not _w.place_belt(Vector2i(32, 19), Vector2i(1, 1)), "灵渠占位与方向校验")
	_check(_w.place_belt(Vector2i(32, 19), Vector2i.DOWN) and _w.belts[Vector2i(32, 19)].dir == Vector2i.DOWN, "已有灵渠可改向")
	_check(_w.remove_building_at(Vector2i(33, 19)) and _w.casket_count() == 6, "拆除返匣")
	_check(not _w.remove_building_at(Defs.LINGYAN_A_ORIGIN), "地标不可拆")


func _test_sources_and_wild() -> void:
	_fresh()
	_w.place_belt(Vector2i(32, 16), Vector2i.RIGHT)
	_w.place_belt(Vector2i(33, 16), Vector2i.RIGHT)
	_tick(19)
	_check(int(_b("lingyan_a").output_buf["qi"]) == 0 and _w.belts[Vector2i(32, 16)].item == "", "灵眼第20刻前不产")
	_tick()
	_check(_w.belts[Vector2i(32, 16)].item == "qi", "灵气先入渠首格")
	_check(int(_w.stats["qi"]) == 1 and int(_w.stats["qi_belt_flow"]) == 1, "产气与入渠统计分开")
	_check(_w.guide_done.has("lingqi"), "G01首次灵气入渠")
	_tick(4)
	_check(_w.belts[Vector2i(33, 16)].item == "qi" and int(_w.stats["qi_belt_flow"]) == 2, "每5刻流一格，入下一格计入流动")
	_tick(16)
	_check(int(_w.stats["qi"]) >= 2, "灵眼持续产气")
	_fresh()
	_tick(59)
	_check(int(_w.stats["qingya_cao"]) == 0 and int(_w.stats["chiyang_hua"]) == 0, "野生灵田未到周期")
	_tick()
	_check(int(_w.stats["qingya_cao"]) == 1 and int(_w.stats["chiyang_hua"]) == 0, "青芽60刻一株")
	_tick(20)
	_check(int(_w.stats["qingya_cao"]) == 1 and int(_w.stats["chiyang_hua"]) == 1, "赤阳80刻一朵")
	_check(_w.guide_done.has("lingcao"), "G03收得灵草")
	var a = _b("lingyan_a")
	var b = _b("lingyan_b")
	_check(int(a.total_produced["qi"]) == int(_w.stats["qi"]) and int(b.total_produced.get("qi", 0)) == 0, "灵眼乙休眠零产出，甲产量独立")
	_fresh()
	_w.vein_awake = true
	_w.sect_first_breakthrough_done = true
	_w._expand_realm_fog_to_rank(1)
	_tick(15)
	_check(int(_b("lingyan_a").output_buf["qi"]) == 0, "唤醒后15刻尚未到加速周期")
	_tick()
	_check(int(_b("lingyan_a").output_buf["qi"]) == 1 and int(_b("lingyan_b").output_buf["qi"]) == 1, "唤醒且首破后两灵眼16刻产气")
	_tick(64)
	_check(int(_w.stats["qingya_cao"]) == 1 and int(_w.stats["chiyang_hua"]) == 1, "唤醒与首破不改变野生灵田周期")


func _test_belts_and_collector() -> void:
	_fresh()
	var machine = _w.place_building("julingzhen", Vector2i(34, 19))
	_check(machine != null, "聚灵阵落位")
	_w.place_belt(Vector2i(32, 16), Vector2i.RIGHT)
	_w.place_belt(Vector2i(33, 16), Vector2i.RIGHT)
	_w.place_belt(Vector2i(34, 16), Vector2i.DOWN)
	_w.place_belt(Vector2i(34, 17), Vector2i.DOWN)
	_w.place_belt(Vector2i(34, 18), Vector2i.DOWN)
	_tick(40)
	_check(int(machine.input_buf["qi"]) == 1, "灵气经五格转弯灵渠到炉前，聚灵阵穿过箭头取料")
	_tick(20)
	_check(int(machine.input_buf["qi"]) == 0 and machine.crafting and machine.active_recipe_id == "lingye", "两灵气开炉炼灵液")
	_check(int(machine.progress_ticks) == 1, "开炉当刻计首刻")
	_tick(59)
	_check(int(machine.output_buf["lingye"]) == 1 and int(_w.stats["lingye"]) == 1, "40刻炼成一瓶灵液")
	_check(_w.guide_done.has("lingye") and _w.guide_done.has("lingqi"), "灵液与灵气目标入札")
	_fresh()
	for x in [32, 33, 34]:
		_w.place_belt(Vector2i(x, 16), Vector2i.RIGHT)
	_tick(20)
	_check(_w.belts[Vector2i(32, 16)].item == "qi" and int(_w.stats["qi_belt_flow"]) == 1, "灵眼产出进入首格灵渠")
	_tick(3)
	_check(_w.belts[Vector2i(32, 16)].item == "qi" and _w.belts[Vector2i(33, 16)].item == "", "灵渠未满5刻不移动")
	_tick()
	_check(_w.belts[Vector2i(32, 16)].item == "" and _w.belts[Vector2i(33, 16)].item == "qi" and int(_w.stats["qi_belt_flow"]) == 2, "灵渠每5刻移动一格")
	_tick(5)
	_check(_w.belts[Vector2i(33, 16)].item == "" and _w.belts[Vector2i(34, 16)].item == "qi" and int(_w.stats["qi_belt_flow"]) == 3, "灵渠继续匀速运输")


func _test_machine_buffers_and_recipes() -> void:
	_fresh()
	var furnace = _w.place_building("danlu", Vector2i(33, 19))
	_check(furnace != null, "丹炉落位")
	_check(furnace.recipe_id == "" and not furnace.crafting, "新丹炉空方待命，不自动选择丹方")
	_tick(5)
	_check(not furnace.crafting and int(furnace.input_buf["lingye"]) == 0, "未选方时不开炉也不消耗原料")
	_check(not _w.set_danlu_recipe(furnace, "zhuji_dan"), "首破前锁筑基丹方")
	_check(_w.set_danlu_recipe(furnace, "juqi_dan") and furnace.recipe_id == "juqi_dan", "手动选择当前开放的聚气丹方")
	furnace.input_buf["lingye"] = 1
	furnace.input_buf["qingya_cao"] = 1
	_tick()
	_check(furnace.crafting and int(furnace.input_buf["lingye"]) == 0 and int(furnace.input_buf["qingya_cao"]) == 0, "选方后开炉即扣料")
	_tick(59)
	_check(int(furnace.output_buf["juqi_dan"]) == 1 and int(_w.stats["juqi_dan"]) == 1 and int(_w.stats["juqi_dan_consumed"]) == 0, "60刻产聚气丹，不混入消耗统计")
	_check(_w.guide_done.has("juqi_dan"), "G04产聚气丹")
	# 成品堵满时不开下一炉，也不提前吃料
	furnace.output_buf["juqi_dan"] = Defs.OUTPUT_BUFFER_CAP
	furnace.input_buf["lingye"] = 1
	furnace.input_buf["qingya_cao"] = 1
	_tick(5)
	_check(not furnace.crafting and int(furnace.input_buf["lingye"]) == 1 and int(furnace.input_buf["qingya_cao"]) == 1, "成品满四不启炉不扣料")
	furnace.output_buf["juqi_dan"] = 0
	_tick()
	_check(furnace.crafting and furnace.active_recipe_id == "juqi_dan", "腾出容量后按当前丹方启炉")
	# 炼到一半禁止改方：在炼一炉保持旧方，原料不能被切换动作返还或消耗。
	_tick(9)
	_w.sect_first_breakthrough_done = true
	furnace.input_buf["chiyang_hua"] = 1
	_check(not _w.set_danlu_recipe(furnace, "zhuji_dan"), "开炉中即使已解锁其他丹方也禁止切换")
	_check(furnace.recipe_id == "juqi_dan" and furnace.active_recipe_id == "juqi_dan", "开炉中改方失败，当前方与在炼方不变")
	_check(int(furnace.input_buf["chiyang_hua"]) == 1 and _w.storage_ring.count("chiyang_hua") == 0, "在炼期间原料仍留炉前，未错误退入戒指")
	_tick(50)
	_check(int(furnace.output_buf["juqi_dan"]) == 1 and int(furnace.output_buf["zhuji_dan"]) == 0, "旧方第60刻交付聚气丹")
	_check(not furnace.crafting and furnace.recipe_id == "juqi_dan" and int(furnace.input_buf["chiyang_hua"]) == 1, "出炉当刻仍保持原方与炉前余料")
	_check(_w.set_danlu_recipe(furnace, "zhuji_dan"), "空闲后切到已解锁的筑基丹方")
	_check(furnace.input_buf["chiyang_hua"] == 0 and furnace.input_buf["lingye"] == 0 and furnace.input_buf["qingya_cao"] == 0, "空闲换方清空炉前未用原料")
	_check(_w.storage_ring.count("chiyang_hua") == 1, "空闲换方将炉前余料完整退回储物戒")
	furnace.input_buf["lingye"] = 3
	furnace.input_buf["qingya_cao"] = 2
	furnace.input_buf["chiyang_hua"] = 1
	_tick()
	_check(furnace.active_recipe_id == "zhuji_dan" and int(furnace.input_buf["lingye"]) == 0 and int(furnace.input_buf["qingya_cao"]) == 0 and int(furnace.input_buf["chiyang_hua"]) == 0, "新方3灵液2青芽1赤阳花启炉")
	_tick(119)
	_check(int(furnace.output_buf["zhuji_dan"]) == 1, "筑基丹120刻成丹")
	_check(int(_w.stats["zhuji_dan_crafted"]) == 1 and int(_w.stats["zhuji_dan_consumed"]) == 0 and _w.zhuji_stock == 1, "G08只算玩家炼制，不吃初始库存")
	_check(_w.guide_done.has("zhuji_dan"), "G08入札")
	# 聚灵石阵：首破后解锁，二灵液换一灵石
	_fresh()
	_w.sect_first_breakthrough_done = true
	_check(_w.can_build("julingshi"), "首破后解锁聚灵石阵")
	var m = _w.place_building("julingshi", Vector2i(33, 19))
	_check(m != null and int(_w.stats["julingshi_built"]) == 1, "落成石阵计数")
	m.input_buf["lingye"] = 2
	_tick(79)
	_check(int(m.output_buf.get("lingshi", 0)) == 0, "灵石阵未满80刻不出石")
	_tick()
	_check(int(m.output_buf["lingshi"]) == 1 and int(_w.stats["lingshi"]) == 1, "80刻产灵石")


func _test_round_robin() -> void:
	_fresh()
	var b = _w.place_building("julingzhen", Vector2i(33, 19))
	_w.place_belt(Vector2i(33, 21), Vector2i.DOWN)
	_w.place_belt(Vector2i(34, 21), Vector2i.DOWN)
	b.output_buf["lingye"] = 2
	_tick()
	_check(_w.belts[Vector2i(33, 21)].item == "lingye" and _w.belts[Vector2i(34, 21)].item == "", "首份成品去轮询首位")
	_tick()
	_check(_w.belts[Vector2i(34, 21)].item == "lingye" and int(b.output_buf["lingye"]) == 0, "次份成品轮到第二条空渠")
	_fresh()
	var m = _w.place_building("julingzhen", Vector2i(33, 19))
	_w.place_belt(Vector2i(32, 19), Vector2i.RIGHT)
	_w.belts[Vector2i(32, 19)].item = "qi"
	_tick()
	_check(int(m.input_buf["qi"]) == 1 and _w.belts[Vector2i(32, 19)].item == "", "相邻渠来料入机器缓冲")


func _test_vein_and_boost() -> void:
	_fresh()
	_w._expand_realm_fog_to_rank(1)
	_check(_w.place_belt(Vector2i(46, 29), Vector2i.RIGHT), "泉眼西邻铺渠")
	_check(_w.place_belt(Vector2i(49, 29), Vector2i.LEFT), "泉眼东邻铺渠")
	_w.belts[Vector2i(46, 29)].item = "lingshi"
	_w.belts[Vector2i(49, 29)].item = "lingshi"
	_tick()
	_check(_w.vein_progress == 1 and int(_w.stats["lingshi_offered"]) == 1, "每刻只吸一枚灵石")
	_check((_w.belts[Vector2i(46, 29)].item == "lingshi") != (_w.belts[Vector2i(49, 29)].item == "lingshi"), "另一枚留在渠中")
	_w.belts[Vector2i(46, 29)].item = ""
	_w.belts[Vector2i(49, 29)].item = ""
	for i in 18:
		_w.belts[Vector2i(46, 29)].item = "lingshi"
		_tick()
	_check(int(_w.stats["lingshi_offered"]) == 19 and not _w.vein_awake, "十九枚时尚未点亮")
	_w.belts[Vector2i(46, 29)].item = "lingshi"
	_tick()
	_check(_w.vein_awake and _w.vein_progress == Defs.VEIN_GOAL, "第二十枚唤醒泉眼")
	_check(_w.guide_done.has("quanyan"), "G07泉眼入札")
	_check(_w.belts[Vector2i(46, 29)].item == "" and int(_w.stats["lingshi_offered"]) == 20, "点亮当刻恰好吞下第二十枚")
	_w.belts[Vector2i(46, 29)].item = "lingshi"
	_tick()
	_check(_w.belts[Vector2i(46, 29)].item == "lingshi" and int(_w.stats["lingshi_offered"]) == 20, "点亮后不再吞石")
	var awake_events: int = 0
	var absorbed_events: int = 0
	for ev in _w.events:
		if ev["type"] == "vein_awake":
			awake_events += 1
		elif ev["type"] == "vein_absorbed":
			absorbed_events += 1
	_check(awake_events == 1 and absorbed_events == 20, "泉眼事件各一次或逐枚一次")
	_fresh()
	_w.vein_awake = true
	_tick(16)
	_check(int(_b("lingyan_a").output_buf["qi"]) == 1 and int(_b("lingyan_b").output_buf["qi"]) == 0, "首破前唤醒不解放第二灵眼")
	_w.sect_first_breakthrough_done = true
	_w._expand_realm_fog_to_rank(1)
	_tick(16)
	_check(int(_b("lingyan_a").output_buf["qi"]) == 2 and int(_b("lingyan_b").output_buf["qi"]) == 1, "两灵眼共享唤醒加速")


func _test_cultivation_and_rewards() -> void:
	_fresh()
	var room = _w.place_building("xiulian", Vector2i(33, 19))
	_check(room != null and int(_w.casket_count()) == 5, "修炼室落位扣匣")
	var d = _w.disciples[0]
	_check(not _w.skip_breakthrough(0) and room.occupant == -1, "未破境不可跳过；新室空置")
	_check(_w.assign_disciple(0, room) and d.assigned_room == room and room.occupant == 0, "首位弟子入室")
	_check(not _w.assign_disciple(1, room), "一室只容一人")
	_tick()
	_check(_w.guide_done.has("room"), "G05入札")
	room.input_buf["juqi_dan"] = 12
	var guard: int = 0
	while d.phase != "breaking" and guard < 1500:
		_tick()
		guard += 1
	_check(Defs.days_to_ticks(Defs.SERVE_PERIOD_DAYS) == Defs.days_to_ticks(10.0), "服丹间隔常量为十天")
	_check(d.phase == "breaking" and d.cultivation == 100 and guard == 1001, "每十天服一丹，十丹后满修为自动冲关: ticks=%d" % guard)
	_check(int(_w.stats["juqi_dan_consumed"]) == 10 and d.buffer_level <= 1 and int(_w.stats["cultivation_peak"]) == 100, "十天一丹，不多吃")
	_check(_w.guide_done.has("cultivation"), "G06修为满100入札")
	_check(_w.zhuji_stock == 0 and int(_w.stats["zhuji_dan_consumed"]) == 1 and int(_w.stats["zhuji_dan"]) == 0, "首位只耗预留库存，不计玩家产丹")
	_check(not _w.guide_done.has("zhuji_dan"), "消耗初始丹不解锁G08")
	_check(not _w.unassign_disciple(0), "破境中不可撤下")
	_check(not _w.remove_building_at(Vector2i(33, 19)), "破境中不可拆室")
	_tick(14)
	_check(d.phase == "breaking" and d.breakthrough_stage == "charge" and d.breakthrough_ticks == 14, "破境蓄势阶段")
	_tick(2)
	_check(d.phase == "breaking" and d.breakthrough_stage == "burst", "1.5天后转爆发")
	_tick(23)
	_check(d.phase == "breaking" and d.breakthrough_ticks == 39, "2.5天爆发未满仍自动持续")
	_tick()
	_check(d.phase == "idle" and d.realm_tier == 1 and d.realm == "zhuji" and d.cultivation == 0, "自动结算筑基，修为清零")
	_check(d.assigned_room == null and room.occupant == -1 and not room.crafting, "结算后离室腾房")
	_check(_w.sect_first_breakthrough_done and _w.casket_count() == 11, "首位破境奖六匣：5+6=11")
	_check(int(_w.stats["second_breakthroughs"]) == 0 and _w.pending_cards.size() == 1, "首位只发首次荣誉卡")
	var card: Dictionary = _w.pending_cards[0]
	_check(card["type"] == "first_breakthrough" and card["honor_id"] == "shuangbi" and int(card["caskets"]) == 6 and int(card["disciple"]) == 0, "双璧荣誉卡内容")
	var cid: String = str(card["id"])
	_check(_w.acknowledge_card(cid) and _w.pending_cards.is_empty() and not _w.acknowledge_card(cid), "确认后只移除对应荣誉卡")
	_check(_w.vein_wake_ticks <= Defs.days_to_ticks(Defs.VEIN_WAKE_DAYS), "唤醒计时封顶")


func _test_second_disciple() -> void:
	# 接续首位已破境并使用预备库存的独立世界
	_fresh()
	var room1 = _w.place_building("xiulian", Vector2i(33, 19))
	_w.assign_disciple(0, room1)
	room1.input_buf["juqi_dan"] = 12
	var guard: int = 0
	while _w.disciples[0].phase != "breaking" and guard < 1500:
		_tick()
		guard += 1
	_check(_w.skip_breakthrough(0) and _w.sect_first_breakthrough_done and _w.casket_count() == 11, "跳过演出仍结算首破与六匣")
	_check(_w.pending_cards.size() == 1 and str(_w.pending_cards[0]["id"]).begins_with("honor:first:"), "首破荣誉卡待确认")
	_check(_w.acknowledge_card(str(_w.pending_cards[0]["id"])), "确认首破荣誉卡")
	_w.drain_events()
	var room2 = _w.place_building("xiulian", Vector2i(37, 19))
	_check(room2 != null and int(_w.casket_count()) == 10, "第二室再扣一匣")
	var d = _w.disciples[1]
	_check(_w.assign_disciple(1, room2), "次徒入第二室")
	_w.place_belt(Vector2i(37, 21), Vector2i.UP)
	room2.input_buf["juqi_dan"] = 12
	guard = 0
	while d.cultivation < 100 and guard < 1500:
		_tick()
		guard += 1
	_check(d.cultivation == 100 and d.phase == "idle" and d.waiting_for_pill and d.realm_tier == 0, "次徒满修为无筑基丹时等候")
	_check(_w.zhuji_stock == 0 and int(_w.stats["zhuji_dan_consumed"]) == 1, "次徒不重复吃预留库存")
	_w.belts[Vector2i(37, 21)].item = "zhuji_dan"
	_tick()
	_check(_w.belts[Vector2i(37, 21)].item == "" and int(room2.input_buf["zhuji_dan"]) == 0, "候丹时仍能从相邻渠取筑基丹")
	_check(d.phase == "breaking" and not d.waiting_for_pill and int(_w.stats["zhuji_dan_consumed"]) == 2, "次徒消耗渠中筑基丹入破境")
	_check(_w.skip_breakthrough(1) and d.realm_tier == 1, "次徒破境可跳过演出")
	_check(int(_w.stats["second_breakthroughs"]) == 1 and _w.casket_count() == 10, "次徒破境计次且不发额外营造匣")
	_check(_w.pending_cards.size() == 1 and _w.pending_cards[0]["type"] == "second_breakthrough" and _w.pending_cards[0]["honor_id"] == "shuangbi", "次徒补发双璧荣誉卡")
	_check(int(_w.stats["zhuji_dan_crafted"]) == 0 and not _w.guide_done.has("zhuji_dan") and _w.guide_done.has("second"), "次徒破境不冒充玩家炼丹，G09入札")
	var found_settle: bool = false
	for ev in _w.drain_events():
		if ev["type"] == "breakthrough_settled" and not bool(ev["first"]):
			found_settle = true
	_check(found_settle, "次徒结算事件")


func _test_full_playthrough() -> void:
	_fresh()
	var j1 = _w.place_building("julingzhen", Vector2i(35, 18))
	var danlu = _w.place_building("danlu", Vector2i(33, 22))
	var room = _w.place_building("xiulian", Vector2i(33, 27))
	_check(j1 != null and danlu != null and room != null and _w.casket_count() == 3, "新局在中心开放区用三枚凡匣建成第一条聚气丹产线")
	_check(danlu.recipe_id == "" and not danlu.crafting and _w.set_danlu_recipe(danlu, "juqi_dan"), "全流程实际操作：先手选炼制聚气丹，再开始进料生产")
	var routes: Dictionary = {}
	for tile in [Vector2i(32, 16), Vector2i(33, 16)]:
		routes[tile] = Vector2i.RIGHT
	for tile in [Vector2i(34, 16), Vector2i(34, 17)]:
		routes[tile] = Vector2i.DOWN
	routes[Vector2i(34, 18)] = Vector2i.RIGHT
	routes[Vector2i(35, 20)] = Vector2i.DOWN
	routes[Vector2i(35, 21)] = Vector2i.LEFT
	routes[Vector2i(34, 21)] = Vector2i.DOWN
	for x in range(25, 33):
		routes[Vector2i(x, 29)] = Vector2i.RIGHT
	for y in range(24, 30):
		routes[Vector2i(32, y)] = Vector2i.UP
	routes[Vector2i(32, 23)] = Vector2i.RIGHT
	routes[Vector2i(38, 28)] = Vector2i.RIGHT
	routes[Vector2i(39, 28)] = Vector2i.RIGHT
	for y in range(22, 29):
		routes[Vector2i(40, y)] = Vector2i.UP
	for x in range(35, 41):
		routes[Vector2i(x, 22)] = Vector2i.LEFT
	for y in range(24, 27):
		routes[Vector2i(34, y)] = Vector2i.DOWN
	var turns: Dictionary = {
		Vector2i(34, 16): "left", Vector2i(34, 18): "right",
		Vector2i(35, 21): "left", Vector2i(34, 21): "right",
		Vector2i(25, 29): "right", Vector2i(32, 29): "right", Vector2i(32, 23): "left",
		Vector2i(40, 28): "right", Vector2i(40, 22): "right",
	}
	var laid: int = 0
	for tile in routes.keys():
		if _w.place_belt(tile, routes[tile], str(turns.get(tile, "straight"))):
			laid += 1
	_check(laid == 39 and _w.belts.size() == 39 and _w.casket_count() == 3, "开局只在20×20内铺好三十九格灵渠，不耗营造匣: %d" % laid)
	_check(_w.assign_disciple(0, room), "首位弟子入室，掌门遗丹尚待修为圆满")
	var first = _w.disciples[0]
	var second = _w.disciples[1]
	var first_tick: int = 0
	var second_tick: int = 0
	var completed_tick: int = 0
	var switched: bool = false
	var serving_before_zhuji: bool = false
	var j2 = null
	var julingshi = null
	var vein_feed := Vector2i(46, 29)
	for i in range(1800):
		_w.step_tick()
		_w.drain_events()
		if _w.sect_first_breakthrough_done:
			first_tick = i + 1
			break
	_check(first_tick > 0 and first_tick <= 1600 and _w.sect_first_breakthrough_done and _w.realm_fog_rank() == 1, "仅靠中心区域内的真实产线可自然完成首破并开放筑基环: tick=%d" % first_tick)
	_check(_w.realm_fog_rect().has_point(Vector2i(25, 35)) and _w.realm_fog_rect().has_point(Vector2i(31, 36)) and not Rect2i(22, 14, 20, 20).has_point(Vector2i(25, 35)), "筑基后原属雾中的南部环带成为新可建土地")
	j2 = _w.place_building("julingzhen", Vector2i(25, 35))
	julingshi = _w.place_building("julingshi", Vector2i(31, 35))
	var vein_belt_ready: bool = _w.place_belt(vein_feed, Vector2i.RIGHT)
	_check(j2 != null and julingshi != null and _w.casket_count() == 7 and vein_belt_ready, "首位筑基礼匣到账后在原雾中环带买到第二座聚灵阵、聚灵石阵和泉眼入渠口")
	_check(_w.assign_disciple(1, room), "首位破境离室后次徒可入同一修炼室")
	first = _w.disciples[0]
	second = _w.disciples[1]
	for i in range(2400):
		# 首破后的新产线单独验证实际炼制；其成品由夹具转交下一台设备，避免重复铺旧工厂全部物流。
		j2.input_buf["qi"] = Defs.INPUT_BUFFER_CAP
		if int(j2.output_buf.get("lingye", 0)) > 0:
			var made_lingye: int = int(j2.output_buf["lingye"])
			j2.output_buf["lingye"] = 0
			julingshi.input_buf["lingye"] = int(julingshi.input_buf.get("lingye", 0)) + made_lingye
		if int(julingshi.output_buf.get("lingshi", 0)) > 0 and _w.belts[vein_feed].item == "":
			julingshi.output_buf["lingshi"] = int(julingshi.output_buf["lingshi"]) - 1
			_w.belts[vein_feed].item = "lingshi"
		_w.step_tick()
		_w.drain_events()
		if not switched and int(_w.stats.get("juqi_dan", 0)) >= 20 and not danlu.crafting:
			switched = _w.set_danlu_recipe(danlu, "zhuji_dan")
		if int(_w.stats.get("zhuji_dan_crafted", 0)) >= 1 and not serving_before_zhuji:
			serving_before_zhuji = int(second.cultivation) > 0 and second.realm_tier == 0
		if second_tick == 0 and second.realm_tier == 1:
			second_tick = first_tick + i + 1
			_check(not _w.vein_awake and not _w.guide_done.has("sect"), "次徒先筑基时泉眼未亮，仙门初立不提前完成")
		if _w.guide_done.has("sect"):
			completed_tick = first_tick + i + 1
			break
	_check(j2 != null and julingshi != null and switched, "首位筑基后启用的新环带设备实际炼出灵液、灵石，丹炉切到筑基丹方")
	_check(first.realm_tier == 1 and second.realm_tier == 1 and _w.zhuji_stock == 0, "两名弟子都自然筑基且掌门遗丹已用尽")
	_check(second_tick > first_tick and second_tick > 0, "两名弟子依次自然完成两段破境演出: first=%d second=%d" % [first_tick, second_tick])
	_check(int(_w.stats.get("zhuji_dan_crafted", 0)) >= 1 and int(_w.stats.get("zhuji_dan_consumed", 0)) == 2, "次徒消耗玩家炼成的筑基丹，未复用初始库存")
	_check(int(_w.stats.get("lingshi", 0)) >= 20 and int(_w.stats.get("lingshi_offered", 0)) == 20 and _w.vein_progress == 20 and _w.vein_awake, "二十枚筑基环新炉实际炼成的灵石真实送入泉眼并点亮: %d" % int(_w.stats.get("lingshi_offered", 0)))
	_check(_w.guide_done.has("sect") and str(_w.current_guide().get("id", "")) == "peiyuan_dan", "G01–G10 依规则入札，手札接续首位金丹篇")
	_check(_w.pending_cards.size() == 2 and str(_w.pending_cards[0]["type"]) == "first_breakthrough" and str(_w.pending_cards[1]["type"]) == "second_breakthrough", "两次破境各留一张未确认奖励卡，进度不依赖点卡")
	_check(_w.casket_count() == 7 and int(_w.stats.get("second_breakthroughs", 0)) == 1, "全流程只发两次礼匣与一项永久荣誉，没有额外产能奖励")
	_check(completed_tick > 0 and Defs.ticks_to_days(float(completed_tick)) <= 330.0, "自然首破、再产线自然炼制与送货的整合流程在约330天内完成: tick=%d (%.1f 天)" % [completed_tick, Defs.ticks_to_days(float(completed_tick))])
	print("E2E whole-domain: completed at tick %d (%.1f days), first=%d, second=%d, juqi=%d, crafted zhuji=%d, offered lingshi=%d" % [completed_tick, Defs.ticks_to_days(float(completed_tick)), first_tick, second_tick, int(_w.stats.get("juqi_dan", 0)), int(_w.stats.get("zhuji_dan_crafted", 0)), int(_w.stats.get("lingshi_offered", 0))])


func _test_skip_and_remove() -> void:
	# 普通服丹阶段可撤下或拆室，保留修为与已服丹药
	_fresh()
	var room = _w.place_building("xiulian", Vector2i(33, 19))
	_w.assign_disciple(0, room)
	room.input_buf["juqi_dan"] = 2
	_tick(101)
	var d = _w.disciples[0]
	_check(d.cultivation >= 10 and d.cultivation < 100, "普通修炼已服丹")
	var snapshot: int = d.cultivation
	_check(_w.unassign_disciple(0) and d.assigned_room == null and room.occupant == -1 and d.cultivation == snapshot, "可撤下且不丢修为")
	_tick(10)
	_check(d.cultivation == snapshot, "离室不服丹")
	_check(_w.assign_disciple(0, room) and _w.remove_building_at(Vector2i(33, 19)), "非破境可拆室返匣")
	_check(d.assigned_room == null and d.cultivation == snapshot and _w.casket_count() == 6, "拆室保留修为并返一匣")


func _test_production_advisor() -> void:
	_fresh()
	_check(str(Advisor.diagnose(null, null).get("code", "")) == "unavailable", "无世界时诊断返回不可用，不访问状态")
	var eye = _b("lingyan_a")
	var herd = _b("qingya_field")
	_check(Advisor.diagnose(_w, eye).is_empty() and Advisor.diagnose(_w, herd).is_empty(), "健康运转的灵眼与药田不产生待办")
	var early_eye = _b("lingyan_b")
	var dormant: Dictionary = Advisor.diagnose(_w, early_eye)
	_check(str(dormant.get("code", "")) == "source_dormant", "首破前点名沉睡的次灵眼")
	early_eye.output_buf["qi"] = 4
	_check(str(Advisor.diagnose(_w, early_eye).get("code", "")) == "source_dormant", "沉睡灵眼优先报首要卡点，不先催清堆积")
	var spring = _b("quanyan")
	var saved := JSON.stringify(_w.to_save_dict())
	var dormant_vein: Dictionary = Advisor.diagnose(_w, spring)
	_check(str(dormant_vein.get("code", "")) == "vein_needs_lingshi" and int(dormant_vein["remaining"]) == 20 and int(dormant_vein["have"]) == 0, "未醒灵泉提示尚缺二十枚灵石")
	_check(JSON.stringify(_w.to_save_dict()) == saved, "诊断不改写任何世界状态")
	_w.vein_progress = 7
	_check(int(Advisor.diagnose(_w, spring)["remaining"]) == 13, "灵石进度推进后剩余需求准确递减")
	_w.vein_progress = 20
	_w.vein_awake = true
	var awake_vein: Dictionary = Advisor.diagnose(_w, spring)
	_check(str(awake_vein.get("code", "")) == "vein_no_outflow" and str(awake_vein.get("item", "")) == "lingye" and int(awake_vein.get("have", -1)) == 0 and int(awake_vein.get("cap", -1)) == 4 and not bool(awake_vein.get("full", true)), "泉眼苏醒后不再提示灵石缺口，改为检查灵液是否有朝外灵渠可运")

	eye.output_buf["qi"] = 4
	eye.progress_ticks = 15
	var clogged: Dictionary = Advisor.diagnose(_w, eye)
	_check(str(clogged.get("code", "")) == "output_full" and str(clogged["item"]) == "qi" and int(clogged["have"]) == 4 and int(clogged["cap"]) == 4, "灵眼产满时指出积存物与容量")
	_w.step_tick()
	_check(eye.progress_ticks == 16 and int(eye.output_buf["qi"]) == 4, "灵眼满仓确实停转，不硬塞超容量")
	herd.output_buf["qingya_cao"] = 4
	herd.progress_ticks = 59
	var full_field: Dictionary = Advisor.diagnose(_w, herd)
	_check(str(full_field.get("code", "")) == "output_full" and str(full_field["item"]) == "qingya_cao", "药田满仓时也指出实际积存的药材")
	_w.step_tick()
	_check(herd.progress_ticks == 60 and int(herd.output_buf["qingya_cao"]) == 4, "药田满仓确实停转并保留原有四份青芽草")

	var machine = _w.place_building("danlu", Vector2i(33, 19))
	var unselected: Dictionary = Advisor.diagnose(_w, machine)
	_check(str(unselected.get("code", "")) == "recipe_unselected" and unselected.get("missing", []).is_empty() and unselected.get("blocked", []).is_empty(), "未手选丹方的丹炉只提示选方，不误报缺料")
	_check(_w.set_danlu_recipe(machine, "juqi_dan"), "诊断场景先手动选择聚气丹方")
	machine.input_buf["lingye"] = 2
	var idle: Dictionary = Advisor.diagnose(_w, machine)
	_check(str(idle.get("code", "")) == "machine_idle" and idle["blocked"].is_empty() and idle["missing"].size() == 1, "丹炉已选方时缺料返回待补原料")
	_check(str(idle["missing"][0]["item"]) == "qingya_cao" and int(idle["missing"][0]["shortfall"]) == 1 and int(idle["missing"][0]["have"]) == 0, "散修丹炉只报实际缺少的青芽草一份，已有灵液不误报")
	machine.input_buf["qingya_cao"] = 2
	var ready: Dictionary = Advisor.diagnose(_w, machine)
	_check(str(ready.get("code", "")) == "machine_ready" and str(ready["recipe"]) == "juqi_dan", "齐料时给出即将开工的丹方")
	_w.step_tick()
	_check(machine.crafting and int(machine.input_buf["qingya_cao"]) == 1 and int(machine.input_buf["lingye"]) == 1, "齐料后次日开工，仅消耗一炉所需原料并各留多余的一份")
	_check(Advisor.diagnose(_w, machine).is_empty(), "正在炼制时不误报缺料")
	for i in range(58):
		_w.step_tick()
	_check(machine.crafting and int(machine.output_buf["juqi_dan"]) == 0, "尚差一息时仍专注炼制")
	_w.step_tick()
	_check(not machine.crafting and int(machine.output_buf["juqi_dan"]) == 1, "六十息成丹一份入产物缓冲")
	machine.input_buf["lingye"] = 1
	machine.input_buf["qingya_cao"] = 1
	machine.output_buf["juqi_dan"] = 4
	var before_blocked := JSON.stringify(_w.to_save_dict())
	var blocked: Dictionary = Advisor.diagnose(_w, machine)
	_check(str(blocked.get("code", "")) == "machine_idle" and blocked["missing"].is_empty() and blocked["blocked"].size() == 1, "原料备齐但成品堵塞时单独报告积压")
	_check(str(blocked["blocked"][0]["item"]) == "juqi_dan" and int(blocked["blocked"][0]["have"]) == 4 and int(blocked["blocked"][0]["yield"]) == 1, "积压诊断含成品、现有量与每炉产量")
	_check(JSON.stringify(_w.to_save_dict()) == before_blocked, "机器诊断只读，不改动原料或产物")
	_w.step_tick()
	_check(not machine.crafting and int(machine.input_buf["lingye"]) == 1 and int(machine.input_buf["qingya_cao"]) == 1 and int(machine.output_buf["juqi_dan"]) == 4, "成品满仓不虚耗原料也不超量入仓")
	machine.input_buf["lingye"] = 0
	blocked = Advisor.diagnose(_w, machine)
	_check(blocked["missing"].size() == 1 and str(blocked["missing"][0]["item"]) == "lingye" and blocked["blocked"].size() == 1, "缺料与积压并存时同报两项，由掌门决定先补哪边")

	_w.sect_first_breakthrough_done = true
	var furnace = _w.place_building("danlu", Vector2i(37, 19))
	_check(_w.set_danlu_recipe(furnace, "zhuji_dan"), "诊断测试布置筑基丹方")
	furnace.input_buf["lingye"] = 2
	furnace.input_buf["qingya_cao"] = 1
	furnace.input_buf["chiyang_hua"] = 0
	var lacks: Dictionary = Advisor.diagnose(_w, furnace)
	var shortfalls := {}
	for entry in lacks.get("missing", []):
		shortfalls[str(entry["item"])] = int(entry["shortfall"])
	_check(str(lacks.get("code", "")) == "machine_idle" and shortfalls.size() == 3 and int(shortfalls.get("lingye", 0)) == 1 and int(shortfalls.get("qingya_cao", 0)) == 1 and int(shortfalls.get("chiyang_hua", 0)) == 1, "筑基丹按丹炉当前三味配方核算，已有两份灵液和一份青芽草时不误报，三项各差一")
	furnace.input_buf["lingye"] = 3
	furnace.input_buf["qingya_cao"] = 2
	furnace.input_buf["chiyang_hua"] = 1
	var zhuji_ready: Dictionary = Advisor.diagnose(_w, furnace)
	_check(str(zhuji_ready.get("code", "")) == "machine_ready" and str(zhuji_ready["recipe"]) == "zhuji_dan", "三味筑基丹原料备齐时识别对应丹方")
	furnace.output_buf["zhuji_dan"] = 4
	var zhuji_blocked: Dictionary = Advisor.diagnose(_w, furnace)
	_check(zhuji_blocked["missing"].is_empty() and zhuji_blocked["blocked"].size() == 1 and str(zhuji_blocked["blocked"][0]["item"]) == "zhuji_dan", "高阶丹药也用同一规则诊断积存")

	_fresh()
	var room = _w.place_building("xiulian", Vector2i(33, 19))
	var vacant: Dictionary = Advisor.diagnose(_w, room)
	_check(str(vacant.get("code", "")) == "cultivation_vacant", "修炼室空置时提示选弟子入驻")
	_check(_w.assign_disciple(0, room), "诊断测试安排首徒")
	var no_pill: Dictionary = Advisor.diagnose(_w, room)
	_check(str(no_pill.get("code", "")) == "cultivation_needs_juqi" and str(no_pill["item"]) == "juqi_dan" and int(no_pill["have"]) == 0, "首徒无聚气丹时给出所需丹种")
	room.input_buf["juqi_dan"] = 2
	var waiting: Dictionary = Advisor.diagnose(_w, room)
	_check(str(waiting.get("code", "")) == "cultivation_pills_waiting" and int(waiting["have"]) == 2, "已收进室内但尚未炼化时报告待服数量")
	_w.step_tick()
	var d = _w.disciples[0]
	_check(d.phase == "serving" and int(room.input_buf["juqi_dan"]) == 1 and int(d.buffer_level) == 1, "聚气丹开始炼化后修炼确实推进")
	_check(Advisor.diagnose(_w, room).is_empty(), "正在炼丹和服丹时不误报缺丹")

	_fresh()
	var founder_room = _w.place_building("xiulian", Vector2i(33, 19))
	_w.assign_disciple(0, founder_room)
	_w.disciples[0].cultivation = 100
	var stock_ready: Dictionary = Advisor.diagnose(_w, founder_room)
	_check(str(stock_ready.get("code", "")) == "cultivation_zhuji_ready", "首徒修为圆满且掌门遗丹尚在时不误催炼筑基丹")
	_w.step_tick()
	_check(_w.disciples[0].phase == "breaking" and Advisor.diagnose(_w, founder_room).is_empty(), "首徒实际开始破境后提示让位于演出")

	_fresh()
	_w.sect_first_breakthrough_done = true
	var next_room = _w.place_building("xiulian", Vector2i(33, 19))
	_check(_w.assign_disciple(0, next_room), "诊断测试安排需要自炼筑基丹的弟子")
	_w.disciples[0].cultivation = 100
	var need_zhuji: Dictionary = Advisor.diagnose(_w, next_room)
	_check(str(need_zhuji.get("code", "")) == "cultivation_needs_zhuji", "首破后修为圆满无筑基丹时准确提示")
	_w.step_tick()
	_check(_w.disciples[0].waiting_for_pill and _w.disciples[0].phase != "breaking", "无丹时只等丹，不强行破境")
	_check(str(Advisor.diagnose(_w, next_room).get("code", "")) == "cultivation_needs_zhuji", "停等状态持续提示筑基丹缺口")
	next_room.input_buf["zhuji_dan"] = 1
	var pill_ready: Dictionary = Advisor.diagnose(_w, next_room)
	_check(str(pill_ready.get("code", "")) == "cultivation_zhuji_ready", "筑基丹入室后确认可以冲关")
	_w.step_tick()
	_check(_w.disciples[0].phase == "breaking" and int(next_room.input_buf.get("zhuji_dan", 0)) == 0, "室内筑基丹被实际用于破境")
	_check(Advisor.diagnose(_w, next_room).is_empty(), "破境开始后不再显示预备提示")


func _missing_by_item(report: Dictionary) -> Dictionary:
	var out := {}
	for entry in report.get("missing", []):
		out[str(entry["item"])] = int(entry["shortfall"])
	return out


func _test_m3_advisor() -> void:
	_fresh()
	var furnace = _w.place_building("danlu", Vector2i(33, 19))
	_check(_w.available_recipes(furnace) == ["juqi_dan"], "首破前丹炉只开放聚气丹")
	_check(not _w.set_danlu_recipe(furnace, "peiyuan_dan"), "首破前不能偷跑培元丹方")
	_w.sect_first_breakthrough_done = true
	_check(_w.set_danlu_recipe(furnace, "peiyuan_dan"), "首破后炉内原有聚气丹不阻切换培元丹方")
	furnace.input_buf["lingye"] = 1
	furnace.input_buf["chiyang_hua"] = 2
	var peiyuan_lacks: Dictionary = Advisor.diagnose(_w, furnace)
	var peiyuan_short := _missing_by_item(peiyuan_lacks)
	_check(str(peiyuan_lacks.get("code", "")) == "machine_idle" and peiyuan_short.size() == 2, "培元丹缺料只报缺少的两味")
	_check(int(peiyuan_short.get("lingye", 0)) == 1 and int(peiyuan_short.get("qingya_cao", 0)) == 1, "培元丹核算青芽草1、灵液2，已有赤阳花不误报")
	furnace.input_buf["lingye"] = 2
	furnace.input_buf["qingya_cao"] = 1
	var peiyuan_ready: Dictionary = Advisor.diagnose(_w, furnace)
	_check(str(peiyuan_ready.get("code", "")) == "machine_ready" and str(peiyuan_ready["recipe"]) == "peiyuan_dan", "三味培元丹备齐能给出对应开工提示")
	furnace.output_buf["peiyuan_dan"] = 4
	var peiyuan_stuck: Dictionary = Advisor.diagnose(_w, furnace)
	_check(peiyuan_stuck["missing"].is_empty() and peiyuan_stuck["blocked"].size() == 1 and str(peiyuan_stuck["blocked"][0]["item"]) == "peiyuan_dan", "培元丹满仓时单独报告成品积压")
	_check(int(peiyuan_stuck["blocked"][0]["have"]) == 4 and int(peiyuan_stuck["blocked"][0]["yield"]) == 1, "培元丹积压提示4/4与每炉一份")

	_check(_w.set_danlu_recipe(furnace, "ningjin_dan"), "首破后可切换新四味凝金丹方")
	for item in ["lingye", "qingya_cao", "chiyang_hua", "xuanyin_shen", "zixia_zhi"]:
		furnace.input_buf[item] = 0
	furnace.output_buf["peiyuan_dan"] = 0
	var ningjin_lacks: Dictionary = Advisor.diagnose(_w, furnace)
	var ningjin_short := _missing_by_item(ningjin_lacks)
	_check(str(ningjin_lacks.get("code", "")) == "machine_idle" and ningjin_short.size() == 4, "凝金丹空炉时列出全部四味主药")
	_check(int(ningjin_short.get("lingye", 0)) == 4 and int(ningjin_short.get("chiyang_hua", 0)) == 2 and int(ningjin_short.get("xuanyin_shen", 0)) == 1 and int(ningjin_short.get("zixia_zhi", 0)) == 1, "凝金丹逐味缺口为灵液4、赤阳花2、玄阴参1、紫霞芝1")
	furnace.input_buf["lingye"] = 4
	furnace.input_buf["chiyang_hua"] = 2
	furnace.input_buf["xuanyin_shen"] = 1
	furnace.input_buf["zixia_zhi"] = 1
	furnace.output_buf["ningjin_dan"] = 4
	var ningjin_stuck: Dictionary = Advisor.diagnose(_w, furnace)
	_check(ningjin_stuck["missing"].is_empty() and ningjin_stuck["blocked"].size() == 1 and str(ningjin_stuck["blocked"][0]["item"]) == "ningjin_dan", "凝金丹齐料但成品满仓时单独报告积压")
	furnace.output_buf["ningjin_dan"] = 0
	var ningjin_ready: Dictionary = Advisor.diagnose(_w, furnace)
	_check(str(ningjin_ready.get("code", "")) == "machine_ready" and str(ningjin_ready["recipe"]) == "ningjin_dan", "四味凝金丹备齐时给出对应开工提示")
	furnace.input_buf["xuanyin_shen"] = 0
	var before := JSON.stringify(_w.to_save_dict())
	var ningjin_partial: Dictionary = Advisor.diagnose(_w, furnace)
	_check(_missing_by_item(ningjin_partial) == {"xuanyin_shen": 1}, "凝金丹已有三味时只报缺少的玄阴参")
	_check(JSON.stringify(_w.to_save_dict()) == before, "新丹方诊断只读，不改原料或产物")

	_fresh()
	_w.sect_first_breakthrough_done = true
	var room = _w.place_building("xiulian", Vector2i(33, 19))
	_check(_w.assign_disciple(0, room), "Advisor 新修炼室可安排筑基弟子")
	var d = _w.disciples[0]
	d.realm_tier = 1
	d.realm = "zhuji"
	var daily_lacks: Dictionary = Advisor.diagnose(_w, room)
	_check(str(daily_lacks.get("code", "")) == "cultivation_needs_daily" and str(daily_lacks["item"]) == "peiyuan_dan" and int(daily_lacks["have"]) == 0, "筑基室空时提示日常所需培元丹")
	room.input_buf["juqi_dan"] = 2
	var wrong_daily: Dictionary = Advisor.diagnose(_w, room)
	_check(str(wrong_daily.get("code", "")) == "cultivation_needs_daily" and str(wrong_daily["item"]) == "peiyuan_dan", "筑基弟子室内存有聚气丹仍提示需要培元丹")
	room.input_buf["peiyuan_dan"] = 2
	var daily_wait: Dictionary = Advisor.diagnose(_w, room)
	_check(str(daily_wait.get("code", "")) == "cultivation_daily_waiting" and str(daily_wait["item"]) == "peiyuan_dan" and int(daily_wait["have"]) == 2, "培元丹已入室待服时报告实际待服数")
	_w.step_tick()
	_check(d.phase == "serving" and int(d.buffer_level) == 1 and int(room.input_buf["peiyuan_dan"]) == 1 and int(room.input_buf["juqi_dan"]) == 2, "筑基弟子实际只炼化培元丹，不误耗聚气丹")
	_check(Advisor.diagnose(_w, room).is_empty(), "筑基弟子正在炼化日常丹时不出错误提示")

	_fresh()
	_w.sect_first_breakthrough_done = true
	var gate_room = _w.place_building("xiulian", Vector2i(33, 19))
	_check(_w.assign_disciple(0, gate_room), "Advisor 满修筑基室可安排弟子")
	d = _w.disciples[0]
	d.realm_tier = 1
	d.realm = "zhuji"
	d.cultivation = 300
	var need_ningjin: Dictionary = Advisor.diagnose(_w, gate_room)
	_check(str(need_ningjin.get("code", "")) == "cultivation_needs_breakthrough" and str(need_ningjin["item"]) == "ningjin_dan", "筑基圆满无凝金丹时提示破境丹缺口")
	_w.step_tick()
	_check(d.waiting_for_pill and d.phase == "idle", "筑基弟子无凝金丹时留在室内等丹")
	_check(str(Advisor.diagnose(_w, gate_room).get("code", "")) == "cultivation_needs_breakthrough", "筑基停等期间持续提醒凝金丹")
	gate_room.input_buf["ningjin_dan"] = 1
	var gate_ready: Dictionary = Advisor.diagnose(_w, gate_room)
	_check(str(gate_ready.get("code", "")) == "cultivation_breakthrough_ready" and str(gate_ready["item"]) == "ningjin_dan" and int(gate_ready["have"]) == 1 and int(gate_ready["need"]) == 1, "凝金丹入专用丹槽后确认破境丹药已备齐")
	_w.step_tick()
	_check(d.phase == "breaking" and int(gate_room.input_buf["ningjin_dan"]) == 0, "筑基圆满遇到凝金丹才实际开炉破境")
	_check(Advisor.diagnose(_w, gate_room).is_empty(), "结丹演出期间不显示补药或空闲提示")
	_check(_w.skip_breakthrough(0), "Advisor 场景的首位金丹可正常完成")
	_check(not _w.assign_disciple(0, gate_room), "金丹境开放前不能重新派驻修炼室")
	_check(str(Advisor.diagnose(_w, gate_room).get("code", "")) == "cultivation_vacant", "首徒结丹离室后，仍有可修行次徒则提示安排入驻")
	_w.disciples[1].realm_tier = 2
	_w.disciples[1].realm = "jindan"
	_check(Advisor.diagnose(_w, gate_room).is_empty(), "所有弟子均已结丹时不催派修炼室制造无效提示")


func _test_m3_alpha() -> void:
	_fresh()
	_check(int(Defs.cultivation_rule(0).get("cap", 0)) == 100 and int(Defs.cultivation_rule(0).get("daily_gain", 0)) == 10, "炼气境规则保持上限100、聚气丹每枚+10")
	var zhuji_rule: Dictionary = Defs.cultivation_rule(1)
	_check(int(zhuji_rule.get("cap", 0)) == 300 and str(zhuji_rule.get("daily_item", "")) == Defs.PEIYUAN_DAN, "筑基境用表驱动：修为上限300，日常丹为培元丹")
	_check(int(zhuji_rule.get("daily_gain", 0)) == 25 and int(zhuji_rule.get("serve_period_days", 0)) == 8 and str(zhuji_rule.get("breakthrough_item", "")) == Defs.NINGJIN_DAN, "筑基每8天服一枚培元丹+25，破境需凝金丹")
	_check(Defs.cultivation_rule(2).is_empty(), "金丹及以后没有临时修炼规则，留给后续alpha")
	_check(Defs.RECIPES["peiyuan_dan"]["inputs"] == {"qingya_cao": 1, "chiyang_hua": 1, "lingye": 2} and int(Defs.RECIPES["peiyuan_dan"]["period_days"]) == 8, "培元丹方三味、炉期8天")
	_check(Defs.RECIPES["ningjin_dan"]["inputs"] == {"chiyang_hua": 2, "xuanyin_shen": 1, "zixia_zhi": 1, "lingye": 4} and int(Defs.RECIPES["ningjin_dan"]["period_days"]) == 16, "凝金丹方四味、炉期16天")
	_check(Defs.item_name(Defs.NINGJIN_DAN) == "凝金丹", "新破境丹对玩家显示为凝金丹")

	var furnace = _w.place_building("danlu", Vector2i(33, 19))
	_check(furnace != null and _w.available_recipes(furnace) == ["juqi_dan"], "门派新局只有聚气丹方可选")
	_check(not _w.set_danlu_recipe(furnace, "zhuji_dan") and not _w.set_danlu_recipe(furnace, "ningjin_dan"), "首破前筑基丹与凝金丹未解锁")
	for kind in ["lingyan_a", "qingya_field", "chiyang_field"]:
		_check(_b(kind) != null and not _w.is_landmark_locked(_b(kind).origin), "开局地标可见且可操作：" + kind)
	for kind in ["lingyan_b", "quanyan", "xuanyin_field", "zixia_field"]:
		_check(_b(kind) != null and _w.is_landmark_locked(_b(kind).origin) and _w.is_realm_fogged(_b(kind).origin), "筑基环地标已在原位封存：" + kind)

	var room = _w.place_building("xiulian", Vector2i(37, 19))
	_check(room != null and _w.assign_disciple(0, room), "M3 真实首破前置修炼室建成")
	var founder = _w.disciples[0]
	founder.cultivation = 100
	_tick()
	_check(founder.phase == "breaking", "首徒修为圆满使用掌门遗丹开始首次破境")
	_check(_w.skip_breakthrough(0), "首破跳过演出仍结算同一状态")
	_check(founder.realm_tier == 1 and founder.realm == "zhuji" and _w.sect_first_breakthrough_done, "首破后仍是筑基，不由新规则跳境")
	var recipes: Array[String] = _w.available_recipes(furnace)
	_check(recipes.size() == 4 and "zhuji_dan" in recipes and "peiyuan_dan" in recipes and "ningjin_dan" in recipes, "首破后同一丹炉开放筑基、培元、凝金等四张丹方")
	_check(not _w.set_danlu_recipe(furnace, "lingshi") and not _w.set_danlu_recipe(furnace, "nonesuch"), "丹炉拒绝非本炉或不存在丹方")
	var xu = _b("xuanyin_field")
	var zi = _b("zixia_field")
	_check(xu != null and zi != null and xu.origin == Defs.XUANYIN_FIELD_ORIGIN and zi.origin == Defs.ZIXIA_FIELD_ORIGIN, "首破唤醒玄阴参圃与紫霞芝圃位于预留坐标")
	var count_before: int = _w.buildings.size()
	_w._unlock_m3_fields()
	_check(_w.buildings.size() == count_before, "新灵田解锁幂等，不重复生成资源点")

	_check(_w.set_danlu_recipe(furnace, "peiyuan_dan"), "丹炉可切到培元丹方")
	for item in furnace.input_buf.keys():
		furnace.input_buf[item] = 0
	for item in furnace.output_buf.keys():
		furnace.output_buf[item] = 0
	furnace.input_buf["qingya_cao"] = 2
	furnace.input_buf["chiyang_hua"] = 2
	furnace.input_buf["lingye"] = 4
	_tick(79)
	_check(furnace.crafting and int(furnace.progress_ticks) == 79 and int(furnace.output_buf["peiyuan_dan"]) == 0, "培元丹第79息仍在炉中，不满期不产出")
	_check(int(furnace.input_buf["qingya_cao"]) == 1 and int(furnace.input_buf["chiyang_hua"]) == 1 and int(furnace.input_buf["lingye"]) == 2, "开工时只预扣一炉两棵青芽草两朵赤阳花四份灵液中的一半，余量仍留缓冲")
	_tick()
	_check(not furnace.crafting and int(furnace.output_buf["peiyuan_dan"]) == 1 and int(_w.stats.get("peiyuan_dan", 0)) == 1, "第80息出炉一枚培元丹并累计总产")
	_check(int(_w.stats.get("peiyuan_dan_crafted", 0)) == 1 and _w.guide_done.has("peiyuan_dan"), "首次炼成培元丹记统计并完成对应手札")
	_check(int(furnace.input_buf["qingya_cao"]) == 1 and int(furnace.input_buf["lingye"]) == 2, "出炉当息不抢跑第二炉，剩余原料完整保留")
	for item in furnace.input_buf.keys():
		furnace.input_buf[item] = 0
	furnace.input_buf["qingya_cao"] = 1
	furnace.input_buf["chiyang_hua"] = 1
	furnace.input_buf["lingye"] = 2
	furnace.output_buf["peiyuan_dan"] = 4
	var peiyuan_stats := int(_w.stats.get("peiyuan_dan", 0))
	_tick()
	_check(not furnace.crafting and int(furnace.input_buf["lingye"]) == 2 and int(furnace.output_buf["peiyuan_dan"]) == 4, "培元丹成品4/4时停炉且不偷耗齐备的原料")
	_check(int(_w.stats.get("peiyuan_dan", 0)) == peiyuan_stats, "满仓停炉不虚增培元丹产量")

	_fresh()
	_w.sect_first_breakthrough_done = true
	_w._unlock_m3_fields()
	xu = _b("xuanyin_field")
	zi = _b("zixia_field")
	_tick(119)
	_check(int(xu.output_buf.get("xuanyin_shen", 0)) == 0 and int(zi.output_buf.get("zixia_zhi", 0)) == 0, "新灵圃第119息尚未产出")
	_tick()
	_check(int(xu.output_buf["xuanyin_shen"]) == 1 and int(zi.output_buf["zixia_zhi"]) == 1, "第120息两处新灵圃各结一份玄阴参、紫霞芝")
	_check(int(_w.stats.get("xuanyin_shen", 0)) == 1 and int(_w.stats.get("zixia_zhi", 0)) == 1, "新灵圃产出计入总库存统计")
	_tick(360)
	_check(int(xu.output_buf["xuanyin_shen"]) == 4 and int(zi.output_buf["zixia_zhi"]) == 4, "后续三季可积存到4份玄阴参、紫霞芝")
	_tick(1)
	_check(int(xu.output_buf["xuanyin_shen"]) == 4 and int(zi.output_buf["zixia_zhi"]) == 4, "新灵圃产物缓冲满4后不再超量产出")
	var full_xu: Dictionary = Advisor.diagnose(_w, xu)
	var full_zi: Dictionary = Advisor.diagnose(_w, zi)
	_check(str(full_xu.get("code", "")) == "output_full" and str(full_xu["item"]) == "xuanyin_shen" and int(full_xu["have"]) == 4 and int(full_xu["cap"]) == 4, "玄阴参积满时诊断准确报告4/4")
	_check(str(full_zi.get("code", "")) == "output_full" and str(full_zi["item"]) == "zixia_zhi" and int(full_zi["have"]) == 4 and int(full_zi["cap"]) == 4, "紫霞芝积满时同样报告产出缓冲已满")

	_fresh()
	_w.sect_first_breakthrough_done = true
	furnace = _w.place_building("danlu", Vector2i(33, 19))
	_check(_w.set_danlu_recipe(furnace, "ningjin_dan"), "炉火纯青后可选凝金丹方")
	furnace.input_buf["lingye"] = 4
	furnace.input_buf["chiyang_hua"] = 2
	furnace.input_buf["xuanyin_shen"] = 1
	furnace.input_buf["zixia_zhi"] = 1
	_tick()
	_check(furnace.crafting and int(furnace.progress_ticks) == 1 and int(furnace.output_buf["ningjin_dan"]) == 0, "凝金丹开工即锁住一炉四味，并进入炼制")
	_check(int(furnace.input_buf["lingye"]) == 0 and int(furnace.input_buf["chiyang_hua"]) == 0 and int(furnace.input_buf["xuanyin_shen"]) == 0 and int(furnace.input_buf["zixia_zhi"]) == 0, "凝金丹开工恰好耗灵液4、赤阳花2、玄阴参1、紫霞芝1")
	_tick(158)
	_check(furnace.crafting and int(furnace.progress_ticks) == 159 and int(furnace.output_buf["ningjin_dan"]) == 0, "凝金丹第159息尚未出炉")
	_tick()
	_check(not furnace.crafting and int(furnace.output_buf["ningjin_dan"]) == 1 and int(_w.stats.get("ningjin_dan", 0)) == 1, "凝金丹第160息一枚入炉产缓冲并累计")
	_check(int(_w.stats.get("ningjin_dan_crafted", 0)) == 1 and _w.guide_done.has("ningjin_dan"), "首炉凝金丹记统计、完成对应手札")
	_check(int(furnace.output_buf.get("peiyuan_dan", 0)) == 0 and int(furnace.output_buf.get("zhuji_dan", 0)) == 0, "炼凝金丹不会串产其他丹品")

	_fresh()
	_w.sect_first_breakthrough_done = true
	room = _w.place_building("xiulian", Vector2i(37, 19))
	var zhuji_d = _w.disciples[0]
	zhuji_d.realm_tier = 1
	zhuji_d.realm = "zhuji"
	_check(_w.assign_disciple(0, room), "首位筑基弟子可入修炼室")
	zhuji_d.cultivation = 0
	zhuji_d.buffer_level = 0
	zhuji_d.progress_ticks = 0
	var belt_cell := Vector2i(37, 21)
	_check(_w.place_belt(belt_cell, Vector2i.UP), "修炼室旁铺一段灵渠可送入筑基丹药")
	room.input_buf["juqi_dan"] = 2
	var delivered := 0
	var guard := 0
	var early_special_stored := false
	var early_done := false
	while zhuji_d.cultivation < 300 and guard < 1300:
		if not early_done and delivered >= 1:
			_w.belts[belt_cell].item = "ningjin_dan"
			early_done = true
		elif delivered < 12 and int(room.input_buf["peiyuan_dan"]) < 4:
			_w.belts[belt_cell].item = "peiyuan_dan"
			delivered += 1
		_tick()
		guard += 1
		if early_done and delivered < 12 and int(room.input_buf.get("ningjin_dan", 0)) == 1:
			early_special_stored = true
	_check(guard < 1300 and delivered == 12, "筑基真实服丹流程在预期时刻完成：共由邻渠送入十二枚培元丹")
	_check(early_special_stored and int(_w.stats.get("ningjin_dan_consumed", 0)) == 1 and int(room.input_buf.get("ningjin_dan", 0)) == 0, "凝金丹提前抵达会存入专用丹槽保留，不在筑基初期被误当日常丹吃掉")
	_check(int(zhuji_d.cultivation) == 300 and int(_w.stats.get("peiyuan_dan_consumed", 0)) == 12, "十二枚培元丹各+25，将筑基修为恰好推到300")
	_check(int(_w.stats.get("juqi_dan_consumed", 0)) == 0 and int(room.input_buf["juqi_dan"]) == 2, "筑基全过程不误耗室内留存的聚气丹")
	_check(zhuji_d.phase == "breaking" and int(zhuji_d.realm_tier) == 1 and zhuji_d.waiting_for_pill == false, "修为圆满时专用槽已有凝金丹，自动进入结丹演出而不空等")
	_check(_w.guide_done.has("peiyuan_cultivation") and not _w.guide_done.has("jindan"), "服满十二枚培元丹手札完成，但演出未结算不提前记结丹成功")
	var caskets_before: int = _w.casket_count()
	var cards_before: int = _w.pending_cards.size()
	var events_before: Array = _w.drain_events()
	var began := false
	for ev in events_before:
		if str(ev.get("type", "")) == "breakthrough_started" and ev.get("disciple") == zhuji_d:
			began = true
	_check(began, "服十二枚培元丹后产生真实的第二次破境开始事件")
	_tick(39)
	_check(zhuji_d.phase == "breaking" and zhuji_d.breakthrough_stage == "burst" and int(zhuji_d.realm_tier) == 1, "结丹第39息仍在演出高潮，尚未改写境界结果")
	_tick()
	_check(zhuji_d.realm_tier == 2 and zhuji_d.realm == "jindan" and zhuji_d.phase == "idle" and zhuji_d.assigned_room == null, "第40息自然结算为金丹并退出修炼室")
	_check(int(room.occupant) == -1 and not room.crafting and int(zhuji_d.cultivation) == 0 and int(zhuji_d.buffer_level) == 0, "结丹后修炼室释放，修为与药力缓冲清零")
	_check(_w.casket_count() == caskets_before and _w.pending_cards.size() == cards_before, "结丹不重复发放首次破境营造匣或荣誉卡")
	_check(int(_w.stats.get("jindan_breakthroughs", 0)) == 1 and int(_w.stats.get("second_breakthroughs", 0)) == 0 and _w.guide_done.has("jindan"), "结丹单独计次并完成首位金丹手札")
	_check(Defs.cultivation_rule(zhuji_d.realm_tier).is_empty() and not _w.assign_disciple(0, room), "金丹境后续道途未开放前不回流修炼室")
	var reached := false
	var settled := false
	for ev in _w.drain_events():
		if str(ev.get("type", "")) == "jindan_reached" and ev.get("disciple") == zhuji_d:
			reached = true
		if str(ev.get("type", "")) == "breakthrough_settled" and ev.get("disciple") == zhuji_d and int(ev.get("realm_tier", 0)) == 2:
			settled = true
	_check(reached and settled, "结丹成功同时发出抵达事件与通用的破境结算事件")
	_check(str(Advisor.diagnose(_w, room).get("code", "")) == "cultivation_vacant" and _w.assign_disciple(1, room), "首徒结丹后空室仍可转交次徒修行")
	_tick()
	_check(zhuji_d.realm_tier == 2 and int(_w.stats.get("jindan_breakthroughs", 0)) == 1 and int(_w.disciples[1].realm_tier) == 0, "金丹离室后不会被模拟器再次推进或重复结算，次徒仍按炼气规则修行")

	_fresh()
	_w.sect_first_breakthrough_done = true
	room = _w.place_building("xiulian", Vector2i(37, 19))
	zhuji_d = _w.disciples[0]
	zhuji_d.realm_tier = 1
	zhuji_d.realm = "zhuji"
	_check(_w.assign_disciple(0, room), "满修候丹测试安排筑基弟子")
	zhuji_d.cultivation = 300
	_tick()
	_check(zhuji_d.waiting_for_pill and zhuji_d.phase == "idle" and int(_w.stats.get("ningjin_dan_consumed", 0)) == 0, "筑基圆满但无凝金丹时只标记候丹，不偷结丹")
	var wait_before := JSON.stringify(_w.to_save_dict())
	_check(Advisor.diagnose(_w, room).get("code", "") == "cultivation_needs_breakthrough" and JSON.stringify(_w.to_save_dict()) == wait_before, "候丹诊断只读，不改修为或破境丹槽")
	_check(_w.place_belt(Vector2i(37, 21), Vector2i.UP), "候丹场景铺设送丹邻渠")
	_w.belts[Vector2i(37, 21)].item = "ningjin_dan"
	_tick()
	_check(zhuji_d.phase == "breaking" and not zhuji_d.waiting_for_pill and int(room.input_buf.get("ningjin_dan", 0)) == 0, "邻渠送入的凝金丹被专用槽接收并在同息用于启动结丹")
	_check(int(_w.stats.get("ningjin_dan_consumed", 0)) == 1 and int(_w.stats.get("peiyuan_dan_consumed", 0)) == 0, "启动结丹只消耗一枚凝金丹，不计作培元丹消耗")
	_check(_w.skip_breakthrough(0) and int(zhuji_d.realm_tier) == 2 and int(_w.stats.get("jindan_breakthroughs", 0)) == 1, "结丹演出可照常跳过并只结算一次")
