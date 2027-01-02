extends RefCounted
## 第一批宗门治理：名额、身份显示、雅号仅发一次、丹方手选与储物戒。

const MainScript := preload("res://scripts/main.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")
const Loc := preload("res://scripts/i18n.gd")
const SaveSystem := preload("res://scripts/app/save_system.gd")
const Advisor := preload("res://scripts/sim/production_advisor.gd")

const TEST_DIR := "res://_tmp/first_batch_ui"
const SETTINGS_PATH := "res://_tmp/first_batch_ui_settings.json"
const A := Vector2i(22, 16)
const B := Vector2i(12, 8)
const C := Vector2i(16, 8)

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func _key(code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	return ev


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


func _append(w, profile: String, root: String, tier: int = 0, cultivation: int = 0):
	var d = SimWorld.Disciple.new()
	d.index = w.disciples.size()
	d.profile_id = profile
	d.spirit_root = root
	d.recruited = true
	d.realm_tier = tier
	d.realm = str(Defs.REALM_NAMES[tier])
	d.cultivation = cultivation
	w.disciples.append(d)
	return d


func _event_count(w, type_name: String) -> int:
	var n: int = 0
	for ev in w.events:
		if str(ev.get("type", "")) == type_name:
			n += 1
	return n


func _last_settled(w) -> Dictionary:
	for i in range(w.events.size() - 1, -1, -1):
		if str(w.events[i].get("type", "")) == "breakthrough_settled":
			return w.events[i]
	return {}


func _finish_breakthrough(w, d, limit: int = 70) -> void:
	var before_tier: int = int(d.realm_tier)
	for n in range(limit):
		if int(d.realm_tier) > before_tier:
			return
		w.step_tick()


func _test_capacity_and_recruitment() -> void:
	var w = SimWorld.new()
	_check(w.disciple_count_at_tier(0) == 2 and w.disciple_capacity_for_tier(0) == 2 and w.disciple_capacity_for_tier(1) == 0 and w.disciple_capacity_for_tier(2) == 0, "初始二人皆炼气，最高炼气时仅开放两个炼气名额")
	_check(w.disciple_capacity_for_tier(-1) == 0 and w.disciple_capacity_for_tier(9) == 0, "不存在的大境界不给名额")
	w.disciples[0].realm_tier = 1
	w.disciples[0].realm = "zhuji"
	_check(w.disciple_capacity_for_tier(0) == 4 and w.disciple_capacity_for_tier(1) == 2 and w.disciple_capacity_for_tier(2) == 0, "最高筑基时炼气四、筑基二，金丹尚未开放")
	w.disciples[0].realm_tier = 2
	w.disciples[0].realm = "jindan"
	_check(w.disciple_capacity_for_tier(0) == 8 and w.disciple_capacity_for_tier(1) == 4 and w.disciple_capacity_for_tier(2) == 2, "最高金丹时逐境为八、四、二，不设高低比例")

	var r = SimWorld.new()
	r.stats.second_breakthroughs = 1
	var feed := Vector2i(28, 26)
	var casks: int = r.casket_count()
	var terrace = r.place_building(Defs.WENDAO_KIND, Vector2i(28, 24))
	var belt_ready: bool = terrace != null and r.place_belt(feed, Vector2i.UP)
	var captured: Dictionary = r.wendao_candidate.duplicate(true)
	r.drain_events()
	_check(terrace != null and belt_ready and r.casket_count() == casks - 1 and captured.size() == 4 and not Defs.recruit_identity(str(captured.get("profile_id", ""))).is_empty(),
		"招募测试真实落成问道台，接好一格相邻灵渠，台上已有专属名册候补")
	_check(r.disciple_count_at_tier(0) == 2 and r.disciple_capacity_for_tier(0) == 2 and r.wendao_auto_status() == "needs_stones",
		"初始二人皆炼气已占满炼气名额，问道台已启动但仍等候灵石")
	for i in range(1, 5):
		r.belts[feed].item = "lingshi"
		r.step_tick()
		_check(int(r.wendao_stones) == i and int(r.stats.wendao_stones_received) == i and r.disciples.size() == 2 and int(r.stats.wendao_recruited) == 0
			and r.wendao_candidate == captured and r.belts[feed].item == "",
			"满额时第%d枚灵石由真实灵渠送入并暂存，不招收、不扣石、候补原封不动" % i)
	_check(r.wendao_auto_status() == "quota_full" and int(r.wendao_stones) == 4 and _event_count(r, "wendao_stone_received") == 4 and _event_count(r, "wendao_recruited") == 0,
		"四枚齐备时状态明示名额已满：四枚全在台上寄存，逐枚入库有记录而零结缘事件")
	r.disciples[0].realm_tier = 1
	r.disciples[0].realm = "zhuji"
	_check(r.disciple_count_at_tier(0) == 1 and r.disciple_capacity_for_tier(0) == 4 and r.wendao_candidate == captured and r.wendao_auto_status() == "ready",
		"有弟子真正晋入筑基后腾出炼气名额，已备齐四石的台上候补即就绪")
	r.events.clear()
	r.step_tick()
	var newbie = r.disciples[2]
	var recruited_events: Array = []
	for ev in r.events:
		if str(ev.get("type", "")) == "wendao_recruited":
			recruited_events.append(ev)
	_check(r.disciples.size() == 3 and newbie.index == 2 and newbie.profile_id == str(captured["profile_id"]) and newbie.spirit_root == str(captured["spirit_root"])
		and newbie.recruited and int(newbie.realm_tier) == 0 and newbie.realm == "lianqi" and int(newbie.cultivation) == int(captured["cultivation"]),
		"下一 tick 自动招入台上那名候补：专属身份、灵根、炼气境界与测灵修为如实兑现")
	_check(int(r.stats.wendao_recruited) == 1 and int(r.stats.wendao_stones_received) == 4 and int(r.wendao_stones) == 0 and r.wendao_candidate.is_empty()
		and int(r.wendao_phase_ticks) == 0 and r.wendao_auto_status() == "needs_stones" and r.belts[feed].item == "",
		"自动入册只记结缘一次并耗台上四石，台内清零、候补离座、问灵周期重新计")
	_check(recruited_events.size() == 1 and recruited_events[0].get("disciple") == newbie and int(recruited_events[0].get("spent", -1)) == 4
		and _event_count(r, "wendao_stone_received") == 0 and r.casket_count() == casks - 1,
		"自动结缘事件精确指向新徒、只发生一次并标明耗石四枚，不额外扣营造匣")
	_check(_append(r, "zhiwei", "fire", 0, 5) != null and _append(r, "yunxiu", "earth", 0, 9) != null and r.disciple_count_at_tier(0) == 4,
		"测试夹具补入两名弟子，与原有炼气弟子及新徒共四人")
	r.events.clear()
	for i in range(1, 5):
		r.belts[feed].item = "lingshi"
		r.step_tick()
		_check(int(r.wendao_stones) == i and int(r.stats.wendao_stones_received) == 4 + i and r.disciples.size() == 5
			and int(r.stats.wendao_recruited) == 1 and _event_count(r, "wendao_recruited") == 0,
			"再次满额时新送的第%d枚仍只暂存，不凭旧候补或新到灵石招收第二人" % i)
	_check(r.wendao_auto_status() == "quota_full" and int(r.wendao_stones) == 4 and int(r.stats.wendao_stones_received) == 8 and r.wendao_candidate.is_empty(),
		"后续四枚再填满寄存后回到名额已满状态，候补为空、无人被扣石或入册")
	var guard: int = 0
	while r.wendao_candidate.is_empty() and guard < Defs.wendao_period_ticks() + 10:
		r.step_tick()
		guard += 1
	_check(guard == Defs.wendao_period_ticks() - 4 and int(r.wendao_phase_ticks) == 0 and not r.wendao_candidate.is_empty()
		and not Defs.recruit_identity(str(r.wendao_candidate.get("profile_id", ""))).is_empty() and int(r.stats.wendao_recruited) == 1
		and r.disciples.size() == 5 and int(r.wendao_stones) == 4 and int(r.stats.wendao_stones_received) == 8
		and _event_count(r, "wendao_recruited") == 0 and r.wendao_auto_status() == "quota_full" and r.casket_count() == casks - 1,
		"满额不妨碍问灵准点换签：下一轮新候补在座仍不自动招收，四枚寄存石、五人名册、结缘统计与营造匣余数均不变")


func _test_breakthrough_reservation_and_capacity() -> void:
	var w = SimWorld.new()
	w.sect_first_breakthrough_done = true
	w.stats.second_breakthroughs = 1
	w._expand_realm_fog_to_rank(w.realm_fog_rank())
	_set_caskets(w, 20)
	var keeper = w.disciples[0]
	keeper.realm_tier = 1
	keeper.realm = "zhuji"
	keeper.cultivation = 0
	var first = w.disciples[1]
	first.cultivation = 100
	var second = _append(w, "jingxing", "water", 0, 100)
	var room_a = w.place_building("xiulian", A)
	var room_b = w.place_building("xiulian", B)
	var room_c = w.place_building("xiulian", C)
	_check(room_a != null and room_b != null and room_c != null, "三间修炼室夹具落成")
	_check(w.assign_disciple(first.index, room_a) and w.assign_disciple(second.index, room_b), "两位炼气满修弟子分别入室")
	room_a.input_buf["zhuji_dan"] = 1
	room_b.input_buf["zhuji_dan"] = 1
	_check(w.disciple_capacity_for_tier(1) == 2 and w.has_breakthrough_slot(first.index), "现有筑基一人时仅余一个筑基席位")
	w.events.clear()
	w.step_tick()
	_check(first.phase == "breaking" and int(first.realm_tier) == 0 and int(room_a.input_buf.get("zhuji_dan", 0)) == 0 and int(w.stats["zhuji_dan_consumed"]) == 1, "第一人开破境时已经预留空位并耗一枚筑基丹")
	_check(second.phase == "idle" and int(second.realm_tier) == 0 and int(second.cultivation) == 100 and int(room_b.input_buf.get("zhuji_dan", 0)) == 1 and not second.waiting_for_pill, "第二人同刻无法开工，不排等待、不耗丹、修为不动")
	_check(not w.has_breakthrough_slot(second.index) and _event_count(w, "breakthrough_started") == 1, "第一人在途占一席，后来者看不到第二个空位")
	for i in range(12):
		w.step_tick()
	_check(first.phase == "breaking" and second.phase == "idle" and int(second.cultivation) == 100 and int(room_b.input_buf.get("zhuji_dan", 0)) == 1, "破境演出期间名额持续预留，后来者不被吞丹")
	_finish_breakthrough(w, first)
	_check(first.realm_tier == 1 and first.realm == "zhuji" and not first.assigned_room and room_a.occupant == -1, "第一人礼成晋筑基、出室，完成占用名额")
	_check(int(second.realm_tier) == 0 and int(second.cultivation) == 100 and second.phase == "idle" and int(room_b.input_buf.get("zhuji_dan", 0)) == 1 and int(second.breakthrough_ticks) == 0, "第一人出室后筑基二席已满，第二人修为、丹药、破境进度均保留")
	for i in range(10):
		w.step_tick()
	_check(int(second.realm_tier) == 0 and int(second.cultivation) == 100 and int(room_b.input_buf.get("zhuji_dan", 0)) == 1 and int(w.stats["zhuji_dan_consumed"]) == 1 and int(room_a.crafting) == 0, "等待更高名额的十刻内仍未开工、不吞丹、不错误占室")
	_check(str(Advisor.diagnose(w, room_b).get("code", "")) == "cultivation_quota_full" and str(Advisor.diagnose(w, room_b).get("next_realm", "")) == "zhuji", "名额满时产线诊断指出下一境名额已满，不提示缺丹")

	keeper.cultivation = 300
	room_a.input_buf["ningjin_dan"] = 1
	_check(w.assign_disciple(keeper.index, room_a), "原有筑基弟子可入室冲击金丹")
	w.step_tick()
	_check(keeper.phase == "breaking" and int(room_a.input_buf.get("ningjin_dan", 0)) == 0, "金丹破境开工消耗凝金丹")
	_finish_breakthrough(w, keeper)
	_check(keeper.realm_tier == 2 and keeper.realm == "jindan" and w.disciple_capacity_for_tier(1) == 4, "首位金丹抬高宗门最高境界，筑基名额随之由二增至四")
	var consumed: int = int(w.stats["zhuji_dan_consumed"])
	_finish_breakthrough(w, second)
	_check(second.realm_tier == 1 and second.realm == "zhuji" and not second.assigned_room and room_b.occupant == -1, "新名额开放后，保留原丹的第二人自动完成筑基")
	_check(int(w.stats["zhuji_dan_consumed"]) == 2 and int(second.cultivation) == 0 and int(room_b.input_buf.get("zhuji_dan", 0)) == 0 and consumed <= 2, "两人各耗去一枚筑基丹，第二人耗的是原先保留的那枚")


func _promote_from_full(w, d, room, pill: String, captured: bool = false) -> void:
	d.cultivation = int(Defs.cultivation_rule(d.realm_tier).cap)
	var before: int = int(d.realm_tier)
	room.input_buf[pill] = 1
	w.assign_disciple(d.index, room)
	w.events.clear()
	for n in range(80):
		if int(d.realm_tier) > before:
			return
		w.step_tick()


func _test_honor_once_across_reload() -> void:
	var w = SimWorld.new()
	_set_caskets(w, 20)
	var room = w.place_building("xiulian", A)
	var d0 = w.disciples[0]
	var d1 = w.disciples[1]
	w.assign_disciple(d0.index, room)
	_promote_from_full(w, d0, room, "zhuji_dan")
	_check(d0.realm_tier == 1 and w.pending_cards.size() == 1 and str(w.pending_cards[0]["type"]) == "first_breakthrough", "初徒破境只发首批传承卡，未授予双璧")
	_check(int(w.stats["second_breakthroughs"]) == 0 and not w.wendao_unlocked() and str(w.pending_cards[0]["type"]) == "first_breakthrough", "第一人破境不记二破、不解锁问道台，只记首批传承")
	w.acknowledge_card(str(w.pending_cards[0]["id"]))
	_promote_from_full(w, d1, room, "zhuji_dan")
	var settled: Dictionary = _last_settled(w)
	_check(d1.realm_tier == 1 and w.pending_cards.size() == 1 and str(w.pending_cards[0]["type"]) == "second_breakthrough", "第二个筑基者才发唯一一张双璧问道卡")
	_check(settled.get("first", true) == false and settled.get("realm_tier", 0) == 1 and settled.get("became_second", false) == true, "二破结算事件明确标记 became_second")
	_check(int(w.stats["second_breakthroughs"]) == 1 and w.wendao_unlocked() and _event_count(w, "honor_unlocked") == 1, "二破仅一次荣誉事件并记一，境界上限随即生效")
	w.acknowledge_card(str(w.pending_cards[0]["id"]))
	_promote_from_full(w, d0, room, "ningjin_dan")
	settled = _last_settled(w)
	_check(d0.realm_tier == 2 and w.pending_cards.is_empty() and _event_count(w, "honor_unlocked") == 0 and int(w.stats["second_breakthroughs"]) == 1, "第三人结丹普通晋境：不发荣誉卡、不再累加二破")
	_check(settled.get("became_second", true) == false and settled.get("first", true) == false and settled.get("realm_tier", 0) == 2, "结丹结算同样不误标二破解锁")
	var d2 = _append(w, "jingxing", "water", 0, 0)
	var saved: Dictionary = w.to_save_dict()
	_check(int(saved.schema) == SimWorld.SAVE_SCHEMA and int(saved.schema) == 14 and saved.has("storage_ring") and int(saved["storage_ring"].get(Defs.CASKET_OUTPUT, 0)) == w.casket_count() and w.casket_count() > 0, "存档使用当前schema14，营造匣与其他物品同存于储物戒")
	var w2 = SimWorld.new()
	_check(w2.restore_from_save_dict(saved), "仅加载内存保存字典，不读写真实档")
	_check(int(w2.stats["second_breakthroughs"]) == 1 and w2.wendao_unlocked() and w2.pending_cards.is_empty(), "读档恢复二破历史与已领卡状态，不重塞旧荣誉卡或重置解锁")
	if w2.events.is_empty() and w2.pending_cards.is_empty():
		pass
	var d2r = w2.disciples[d2.index]
	var roomr = null
	for b in w2.buildings:
		if b.kind == "xiulian":
			roomr = b
			break
	_promote_from_full(w2, d2r, roomr, "zhuji_dan")
	settled = _last_settled(w2)
	_check(d2r.realm_tier == 1 and settled.get("became_second", true) == false and settled.get("first", true) == false and _event_count(w2, "honor_unlocked") == 0, "读档后又一人筑基（第四个筑基者）仍仅记一次荣誉事件 [tier=%d phase=%s roomocc=%d settled=%s honors=%d pending=%d]" % [d2r.realm_tier, d2r.phase, roomr.occupant, str(settled), _event_count(w2, "honor_unlocked"), w2.pending_cards.size()])
	_check(w2.pending_cards.is_empty() and int(w2.stats["second_breakthroughs"]) == 2 and w2.wendao_unlocked(), "读档后的普通筑基只累计既有的筑基统计，不会生成双璧卡或重置解锁")
	var d3 = _append(w2, "zhiwei", "earth", 0, 0)
	_promote_from_full(w2, d3, roomr, "zhuji_dan")
	_check(d3.realm_tier == 1 and w2.pending_cards.is_empty() and _event_count(w2, "honor_unlocked") == 0 and int(w2.stats["second_breakthroughs"]) == 3 and w2.wendao_unlocked(), "后续再筑基仍只累计统计，不发雅号事件，解锁资格始终保留")


func _identity(w, i: int, state_text: String) -> String:
	var d = w.disciples[i]
	return Loc.tf("hud.disciple.identity", [w.disciple_name_at(i), w.disciple_root_at(i), Defs.realm_name(str(d.realm)), state_text])


func run_all(tree: SceneTree) -> int:
	_cleanup_fixture()
	Loc.reset_missing()
	_test_capacity_and_recruitment()
	_test_breakthrough_reservation_and_capacity()
	_test_honor_once_across_reload()
	_test_storage_roundtrip()
	var m = MainScript.new()
	m.save_dir_override = TEST_DIR
	m.settings_path_override = SETTINGS_PATH
	tree.root.add_child(m)
	await _run_main(tree, m)
	m.queue_free()
	await tree.process_frame
	_cleanup_fixture()
	return failed


func _test_storage_roundtrip() -> void:
	var w = SimWorld.new()
	w.sect_first_breakthrough_done = true
	w._unlock_m3_fields()
	_set_caskets(w, 8)
	var f = w.place_building("danlu", A)
	_check(f != null and f.recipe_id == "" and not w.set_danlu_recipe(f, "lingshi"), "新炉未选方，非本炉配方拒绝")
	_check(w.set_danlu_recipe(f, "juqi_dan") and f.recipe_id == "juqi_dan", "丹炉可手选聚气丹")
	f.input_buf["lingye"] = 2
	f.input_buf["qingya_cao"] = 1
	_check(w.set_danlu_recipe(f, "zhuji_dan") and w.storage_ring.count("lingye") == 2 and w.storage_ring.count("qingya_cao") == 1 and w.storage_ring.count("chiyang_hua") == 0, "空闲从聚气丹改筑基丹，整笔退回炉前灵液与青芽草，不凭空补缺料")
	_check(w.set_danlu_recipe(f, "zhuji_dan") and w.storage_ring.count("lingye") == 2, "选择相同丹方幂等，不重复退回材料")
	f.input_buf["lingye"] = 3
	f.input_buf["qingya_cao"] = 2
	f.input_buf["chiyang_hua"] = 1
	w.step_tick()
	_check(f.crafting and f.active_recipe_id == "zhuji_dan" and int(f.input_buf["lingye"]) == 0 and int(f.input_buf["qingya_cao"]) == 0 and int(f.input_buf["chiyang_hua"]) == 0, "齐料自动开炼制筑基丹，不把旧退料留在炉前重复用")
	for i in range(129):
		w.step_tick()
	_check(not f.crafting and int(f.output_buf.get("zhuji_dan", 0)) == 1 and f.recipe_id == "zhuji_dan", "筑基丹在满基础周期一百二十刻礼成，方名保留供续炼")
	var saved: Dictionary = w.to_save_dict()
	var r = SimWorld.new()
	_check(r.restore_from_save_dict(saved), "带炉前原料退料与产出缓冲的存档可恢复")
	var rf = null
	for b in r.buildings:
		if b.kind == "danlu":
			rf = b
	_check(r.storage_ring.count("lingye") == 2 and r.storage_ring.count("qingya_cao") == 1 and r.storage_ring.count("chiyang_hua") == 0 and r.storage_ring.used_slots() == 3 and r.storage_ring.count(Defs.CASKET_OUTPUT) == 7 and rf != null and rf.recipe_id == "zhuji_dan" and int(rf.output_buf.get("zhuji_dan", 0)) == 1, "读档后营造匣与退入戒指的灵液二、青芽草一共占三格，已选筑基丹方与新炼成一枚的产出缓冲逐项保留，炼制消耗不会二次扣除戒指实物")
	saved["storage_ring"]["qi"] = -3
	var bad = SimWorld.new()
	_check(not bad.restore_from_save_dict(saved) and bad.storage_ring.count("qi") == 0, "异常负数库存被存档校验拒绝，不回填到储物戒")


func _run_main(tree: SceneTree, m) -> void:
	_check(m.start_new_game(false), "第一批宗门治理从真实新开局启动")
	var w = m.world
	var hud = m.hud
	m.set_process(false)
	hud.reset_transient_state()
	await tree.process_frame
	await tree.process_frame

	# 修炼室：指派入口即显示姓名、灵根、境界与当前去向。
	m._handle_key(_key(KEY_4))
	m._on_left_click_tile(Vector2i(28, 24))
	var room = w.building_at(Vector2i(28, 24))
	_check(room != null and room.kind == "xiulian" and m.selected == room, "真实地图操作落成修炼室")
	m._refresh_hud()
	_check(hud._assign_buttons.size() == 2 and hud._assign_buttons[0].visible and not hud._assign_buttons[0].disabled and not hud._assign_buttons[1].disabled, "入室选择给每名可修炼弟子一枚可选按钮")
	var qinglan_idle: String = _identity(w, 0, Loc.t("hud.disciple.state.idle"))
	var yanzhou_idle: String = _identity(w, 1, Loc.t("hud.disciple.state.idle"))
	_check(qinglan_idle.contains("青岚") and qinglan_idle.contains(Defs.root_name("wood")) and qinglan_idle.contains(Defs.realm_name("lianqi")) and qinglan_idle.contains(Loc.t("hud.disciple.state.idle")), "待命选择行实际显示青岚、木灵根、炼气与待命")
	_check(yanzhou_idle.contains("砚舟") and yanzhou_idle.contains(Defs.root_name("fire")) and yanzhou_idle.contains(Defs.realm_name("lianqi")) and yanzhou_idle.contains(Loc.t("hud.disciple.state.idle")), "待命选择行实际显示砚舟、火灵根、炼气与待命")
	_check(hud._assign_buttons[0].text == Loc.tf("hud.assign_button", [qinglan_idle]) and hud._assign_buttons[1].text == Loc.tf("hud.assign_button", [yanzhou_idle]), "实际按钮文本来自身份选择行，不再只写名字")
	hud._assign_buttons[0].pressed.emit()
	m._refresh_hud()
	var qinglan_cultivating: String = _identity(w, 0, Loc.t("hud.disciple.state.cultivating"))
	_check(room.occupant == 0 and w.disciples[0].assigned_room == room and hud._assign_buttons[0].disabled and hud._assign_buttons[1].disabled, "真实按钮把青岚安排入室，空房占用期间他人不可同室")
	_check(hud._assign_buttons[0].text.contains(qinglan_cultivating), "出室前选择行实时标明青岚正在修炼并保留灵根境界")
	_check(hud._disciple_labels[0].text.contains(Loc.tf("hud.status.cultivation_realm", [Defs.realm_name("lianqi"), 0, 100])), "手札名册同步显示青岚炼气修为进度")

	# 首次破境只记首批传承；真实确认后再推演二破和后续筑基。
	w.disciples[0].cultivation = 100
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(w.disciples[0].phase == "breaking" and not hud._building_actions.visible, "青岚入破境演出时收起修炼室指派控件")
	_check(hud._bt_banner.visible and hud._bt_banner.text.contains("青岚") and hud._bt_banner.text.contains(Defs.realm_name("zhuji")), "修炼室内破境横幅标明弟子与目标境界")
	hud._on_banner_pressed()
	m._drain_events()
	m._refresh_hud()
	_check(w.disciples[0].realm_tier == 1 and int(w.stats["second_breakthroughs"]) == 0 and w.pending_cards.size() == 1 and str(w.pending_cards[0]["type"]) == "first_breakthrough", "首次筑基只发首批传承卡，不提前授予双璧")
	_check(hud._toast.text == Loc.tf("toast.first_unlock", ["青岚"]) and hud._toast.text.contains("可见范围由中心 20×20 扩至 40×32") and hud._toast.text.contains("灵眼·乙、玄阴灵田、紫霞灵田与灵泉已显现") and not hud._toast.text.contains("双璧") and not hud._honor_unlocked(w) and hud._card_title.text == Loc.tf("card.first.title", ["青岚"]), "首批提示写明墨雾扩至筑基环且与卡片均不是双璧雅号")
	hud._on_card_confirm_pressed()
	m._drain_events()
	m._refresh_hud()
	_check(w.pending_cards.is_empty() and not hud._card_panel.visible, "确认真实首批卡后清待领队列")

	m.selected = room
	m._refresh_hud()
	var qinglan_foundation: String = _identity(w, 0, Loc.t("hud.disciple.state.idle"))
	_check(hud._assign_buttons[0].text.contains(Defs.realm_name("zhuji")) and not hud._assign_buttons[0].disabled and not hud._assign_buttons[1].disabled, "青岚出室后境界已更新为筑基，室空后可重新安排")
	_check(qinglan_foundation.contains(Defs.root_name("wood")) and qinglan_foundation.contains(Defs.realm_name("zhuji")) and qinglan_foundation.contains(Loc.t("hud.disciple.state.idle")), "青岚破境后身份行继续显示木灵根与新境界")
	hud._assign_buttons[1].pressed.emit()
	m._refresh_hud()
	_check(room.occupant == 1 and w.disciples[1].assigned_room == room, "从真实选择按钮安排砚舟入室")
	_check(hud._assign_buttons[1].text.contains(_identity(w, 1, Loc.t("hud.disciple.state.cultivating"))), "砚舟入室后身份行显示火灵根、炼气与修炼状态")
	w.disciples[1].cultivation = 90
	w.disciples[1].buffer_level = 1
	w.disciples[1].progress_ticks = Defs.days_to_ticks(Defs.SERVE_PERIOD_DAYS) - 1
	w.disciples[1].phase = "serving"
	room.input_buf["zhuji_dan"] = 1
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(w.disciples[1].phase == "breaking" and w.disciples[1].realm_tier == 0 and int(w.stats["second_breakthroughs"]) == 0 and w.pending_cards.is_empty(), "第二徒进入破境演出时尚未结算发奖")
	hud._on_banner_pressed()
	m._drain_events()
	m._refresh_hud()
	_check(w.disciples[1].realm_tier == 1 and int(w.stats["second_breakthroughs"]) == 1 and w.wendao_unlocked(), "真实第二次筑基结算开启问道台资格并记二破")
	_check(w.pending_cards.size() == 1 and str(w.pending_cards[0]["type"]) == "second_breakthrough" and hud._card_panel.visible and hud._card_title.text == Loc.t("card.second.title") and hud._card_title.text.contains("双璧"), "第二次筑基唯一一次弹出双璧同辉问道卡")
	_check(hud._toast.text == Loc.t("toast.second_unlock") and hud._toast.text.contains("双璧") and hud._honor_unlocked(w), "第二次筑基才提示宗门雅号双璧与问道台解锁")
	hud._on_card_confirm_pressed()
	m._drain_events()
	m._refresh_hud()
	_check(w.pending_cards.is_empty() and not hud._card_panel.visible and int(w.stats["second_breakthroughs"]) == 1, "确认双璧卡只入账一次")

	# 先结丹抬高筑基名额，再让本来满额的第三筑基者真实突破。
	m.selected = room
	m._refresh_hud()
	hud._assign_buttons[0].pressed.emit()
	m._refresh_hud()
	w.disciples[0].cultivation = 300
	room.input_buf["ningjin_dan"] = 1
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(w.disciples[0].phase == "breaking", "筑基青岚服凝金丹冲击金丹")
	hud._on_banner_pressed()
	m._drain_events()
	m._refresh_hud()
	_check(w.disciples[0].realm_tier == 2 and int(w.stats["jindan_breakthroughs"]) == 1 and w.pending_cards.is_empty(), "青岚结丹只更新金丹记录，不占新卡名额")
	_check(hud._toast.text == Loc.tf("toast.jindan_reached_expanded", ["青岚"]) and hud._toast.text.contains("64×48") and not hud._toast.text.contains("双璧") and int(w.stats["second_breakthroughs"]) == 1, "第三位破境者结丹并开全图，只出现结丹扩雾提示，不重播雅号解锁")
	var extra = _append(w, "jingxing", "water", 0, 100)
	m.selected = room
	m._refresh_hud()
	_check(hud._assign_buttons.size() == 3 and hud._assign_buttons[2].visible and not hud._assign_buttons[2].disabled, "新名册成员自动获得选择行")
	var jingxing_idle: String = _identity(w, extra.index, Loc.t("hud.disciple.state.idle"))
	_check(hud._assign_buttons[2].text == Loc.tf("hud.assign_button", [jingxing_idle]) and jingxing_idle.contains(w.disciple_name_at(extra.index)) and jingxing_idle.contains(Defs.root_name("water")) and jingxing_idle.contains(Defs.realm_name("lianqi")), "第三位待命弟子的选择行显示实名、水灵根与炼气")
	hud._assign_buttons[2].pressed.emit()
	m._refresh_hud()
	_check(room.occupant == 2 and extra.assigned_room == room and hud._assign_buttons[2].text.contains(_identity(w, extra.index, Loc.t("hud.disciple.state.cultivating"))), "第三位由新增选择行真实入室，状态变为修炼中")
	room.input_buf["zhuji_dan"] = 1
	w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(extra.phase == "breaking" and extra.realm_tier == 0 and w.pending_cards.is_empty(), "第三筑基者服丹后同样先进入破境演出，无荣誉卡")
	hud._on_banner_pressed()
	m._drain_events()
	m._refresh_hud()
	_check(extra.realm_tier == 1 and extra.realm == "zhuji" and int(extra.cultivation) == 0, "第三位弟子礼成筑基于正常名额内")
	_check(w.pending_cards.is_empty() and not hud._card_panel.visible and hud._toast.text == Loc.tf("toast.breakthrough_settled", [w.disciple_name_at(extra.index), Defs.realm_name("zhuji")]), "后续筑基只出现普通破境成功提示，不重复双璧卡或雅号解锁提示")
	_check(int(w.stats["second_breakthroughs"]) == 2 and hud._toast.text != Loc.t("toast.second_unlock") and not hud._toast.text.contains("双璧") and hud._honor_unlocked(w), "后续筑基只累计既有的非首次统计，雅号保持已解锁但不重复播报")

	# 丹炉：初建无色、无方名状态，只描述事实；点选丹方才收对应料。
	m._handle_key(_key(KEY_3))
	m._on_left_click_tile(Vector2i(18, 34))
	var furnace = w.building_at(Vector2i(18, 34))
	_check(furnace != null and furnace.kind == "danlu" and furnace.recipe_id == "" and not furnace.crafting and m.selected == null and m.tool_id == "danlu", "真实按键与地图落成新丹炉，建成默认未选丹方、不开炉；丹炉非修炼室，落成后不自动选中")
	m.tool_id = ""
	m.selected = furnace
	m._refresh_hud()
	_check(hud._status_label.text == Loc.t("hud.desc.recipe_unselected") and hud._advice_label.text == Loc.t("hud.advice.recipe_unselected") and hud._recipe_label.text == Loc.t("hud.desc.recipe_none"), "新炉状态、建议和丹方栏均为尚未选择，不显示名不副实的预计产物")
	_check(hud._detail_label.text.contains(Loc.t("hud.desc.recipe_unselected_hint")) and hud._detail_label.text.contains(Loc.tf("hud.desc.storage_ring_items", [1, Defs.STORAGE_RING_SLOTS])), "未选方详情说明不收料不生产，同时如实显示储物戒内已有开局营造匣")
	_check(not hud._recipe_buttons[0].disabled and not hud._recipe_buttons[1].disabled and not hud._recipe_buttons[2].disabled and not hud._recipe_buttons[3].disabled and hud._recipe_note.visible and hud._recipe_note.text == Loc.t("hud.recipe.select_first"), "四张已按进度开放的丹方按钮均可手选，并提示选方后才收料")
	var no_current: bool = true
	for i in range(4):
		no_current = no_current and hud._recipe_buttons[i].text == Loc.t("hud.recipe." + ["juqi_dan", "zhuji_dan", "peiyuan_dan", "ningjin_dan"][i])
	_check(no_current, "未选方时没有按钮预亮为当前或将炼制")
	_check(w._accepted_for(furnace).is_empty() and not w._can_start(furnace, "juqi_dan") and not w._can_start(furnace, "zhuji_dan"), "域层未选方时原料白名单为空且任何丹方不能启动")
	_check(not w.set_danlu_recipe(furnace, "lingshi") and furnace.recipe_id == "" and not furnace.crafting, "未选方状态拒绝不属于丹炉的配方，仍保持停机未选方")
	hud._recipe_buttons[0].pressed.emit()
	m._refresh_hud()
	_check(furnace.recipe_id == "juqi_dan" and not furnace.crafting and hud._toast.text == Loc.tf("toast.danlu_recipe_selected", [Defs.recipe_name("juqi_dan")]), "点击炼制聚气丹按钮后真实选中该方并给出明确反馈")
	_check(hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and not hud._status_label.text.contains("炼制配方") and hud._recipe_buttons[0].text == Loc.t("hud.recipe.juqi_dan") + Loc.t("hud.recipe.current_mark") and not hud._recipe_buttons[0].disabled and not hud._recipe_buttons[1].disabled and not hud._recipe_note.visible, "选定空闲炉显示真实等待原料状态与当前标记，状态行不重复配方，其他方仍可切换")
	_check(hud._detail_label.text.contains(Loc.tf("hud.desc.product", [Defs.recipe_name("juqi_dan")])) and hud._detail_label.text.contains(Defs.item_name("lingye")) and hud._detail_label.text.contains(Defs.item_name("qingya_cao")) and not hud._advice_label.text.is_empty() and hud._advice_label.text != Loc.t("hud.advice.recipe_unselected"), "详情只列聚气丹真实用料与进度，建议转入所选方的缺料诊断")
	var accepted: Dictionary = w._accepted_for(furnace)
	_check(accepted.size() == 2 and int(accepted.get("lingye", 0)) == 1 and int(accepted.get("qingya_cao", 0)) == 1 and not accepted.has("lingshi") and not accepted.has("chiyang_hua"), "选聚气丹后只接受灵液与青芽草，不收灵石、赤阳花或其他方材料")
	furnace.input_buf["lingshi"] = 2
	furnace.input_buf["lingye"] = 1
	furnace.input_buf["qingya_cao"] = 1
	w.step_tick()
	_check(furnace.crafting and furnace.active_recipe_id == "juqi_dan" and furnace.recipe_id == "juqi_dan" and int(furnace.input_buf["lingshi"]) == 2 and int(furnace.input_buf["lingye"]) == 0 and int(furnace.input_buf["qingya_cao"]) == 0, "开炉只耗所选方的一灵液一青芽草，不误耗其他材料")
	m._drain_events()
	m._refresh_hud()
	var juqi_mark: String = Loc.t("hud.recipe.juqi_dan") + Loc.t("hud.recipe.current_mark") + Loc.t("hud.recipe.crafting_mark")
	_check(hud._status_label.text == Loc.tf("hud.desc.state_crafting", [1]) and hud._recipe_buttons[0].text == juqi_mark, "炼制状态与按钮同时标出丹方和当前进度")
	_check(hud._recipe_buttons[0].disabled and hud._recipe_buttons[1].disabled and hud._recipe_buttons[2].disabled and hud._recipe_buttons[3].disabled and hud._recipe_note.visible and hud._recipe_note.text == Loc.t("hud.desc.recipe"), "开炉后所有换方按钮锁定并常驻显示锁定说明")
	_check(hud._recipe_buttons[0].tooltip_text == Loc.t("hud.recipe.crafting_lock") and hud._recipe_buttons[1].tooltip_text == Loc.t("hud.recipe.switch_lock"), "按钮悬浮说明区分本炉正在炼制之方与其它丹方")
	var recipe_try: String = furnace.recipe_id
	var gi_done: int = int(w.stats.get("juqi_dan", 0))
	hud._recipe_buttons[1].pressed.emit()
	m._refresh_hud()
	_check(furnace.crafting and furnace.recipe_id == recipe_try and furnace.active_recipe_id == "juqi_dan" and hud._toast.text == Loc.t("toast.danlu_recipe_locked"), "对锁定按钮发真实请求也被域层拒绝，当前方与在炼进度不变并提示开炉前不能换方")
	for i in range(59):
		w.step_tick()
	m._drain_events()
	m._refresh_hud()
	_check(not furnace.crafting and int(furnace.output_buf.get("juqi_dan", 0)) == 1 and int(w.stats.get("juqi_dan", 0)) == gi_done + 1 and furnace.recipe_id == "juqi_dan" and furnace.active_recipe_id == "", "六十刻礼成一枚聚气丹，方名保留供续炼而运行态清空")
	_check(hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and not hud._recipe_buttons[0].disabled and not hud._recipe_buttons[1].disabled and not hud._recipe_note.visible, "礼成后丹炉回到等待原料状态而不重复配方，按钮解锁")
	furnace.input_buf["lingye"] = 2
	furnace.input_buf["qingya_cao"] = 1
	furnace.input_buf["chiyang_hua"] = 1
	furnace.input_buf["lingshi"] = 0
	hud._recipe_buttons[1].pressed.emit()
	m._refresh_hud()
	var ring = w.storage_ring
	_check(furnace.recipe_id == "zhuji_dan" and not furnace.crafting and int(furnace.input_buf["lingye"]) == 0 and int(furnace.input_buf["qingya_cao"]) == 0 and int(furnace.input_buf["chiyang_hua"]) == 0, "空闲时真实点击筑基丹可改方，炉前灵液、青芽草、赤阳花整数清回")
	_check(ring.count("lingye") == 2 and ring.count("qingya_cao") == 1 and ring.count("chiyang_hua") == 1 and ring.used_slots() == 4 and ring.count(Defs.CASKET_OUTPUT) > 0 and ring.count("lingshi") == 0, "未用的有效原料逐份进入储物戒，与原有营造匣共占四格，成品缓冲与零值键不被卷入")
	_check(hud._toast.text == Loc.tf("toast.danlu_recipe_returned", [Defs.recipe_name("zhuji_dan"), "灵液×2、青芽草×1、赤阳花×1", 4, 25]), "退料提示报清新方名、各原料实数与戒指含匣已用四格，顺序随炉前物料表")
	_check(hud._detail_label.text.contains(Loc.tf("hud.desc.storage_ring_items", [4, 25])) and not hud._detail_label.text.contains("灵液×2"), "选中丹炉详情实时显示储物戒格数并引导从顶栏查看，不重复罗列物品")
	_check(hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and hud._recipe_buttons[1].text == Loc.t("hud.recipe.zhuji_dan") + Loc.t("hud.recipe.current_mark") and hud._detail_label.text.contains(Defs.recipe_name("zhuji_dan")) and not hud._detail_label.text.contains("炼制配方：炼制聚气丹"), "退料改方后界面立即显示新选筑基丹，状态等待原料，不残留旧方")
	# 真实点选凝金丹，再令炉前有一枚其专用原料；填满戒指后任何需要新格的退料都必须整笔失败。
	hud._recipe_buttons[3].pressed.emit()
	m._refresh_hud()
	_check(furnace.recipe_id == "ningjin_dan" and ring.used_slots() == 4 and hud._toast.text == Loc.tf("toast.danlu_recipe_selected", [Defs.recipe_name("ningjin_dan")]), "空闲无料时可再手选凝金丹，不清走已入戒物料")
	furnace.input_buf["xuanyin_shen"] = 1
	_check(ring.add_many({"qi": 2100}) and ring.used_slots() == 25 and ring.free_slots() == 0, "测试夹具把戒指余下二十一格填满，验证真实满戒边界")
	m._refresh_hud()
	_check(hud._detail_label.text.contains(Loc.tf("hud.desc.storage_ring_items", [25, 25])) and not hud._detail_label.text.contains("灵气×2100"), "满戒时详情保持紧凑的二十五比二十五格占用提示，完整堆叠在图鉴式储物戒玉简查看")
	_check(w.danlu_recipe_block_reason(furnace, "juqi_dan") == "ring_full", "没有空余格容纳炉前玄阴参时配方切换被标为储物戒已满")
	hud._recipe_buttons[0].pressed.emit()
	m._refresh_hud()
	_check(furnace.recipe_id == "ningjin_dan" and int(furnace.input_buf["xuanyin_shen"]) == 1 and ring.count("xuanyin_shen") == 0 and ring.count("qi") == 2100 and ring.used_slots() == 25, "满戒请求被拒后丹方、炉前玄阴参、戒指库存与格数全部原样不变")
	_check(hud._toast.text == Loc.t("toast.danlu_recipe_ring_full") and not furnace.crafting, "满戒不改方有专门提示，不错误声称已退回或已选新方")
	_check(hud._recipe_buttons[3].text == Loc.t("hud.recipe.ningjin_dan") + Loc.t("hud.recipe.current_mark") and hud._recipe_buttons[0].disabled and hud._recipe_buttons[0].tooltip_text == Loc.t("hud.recipe.ring_full_lock") and hud._status_label.text == Loc.t("hud.desc.state_waiting_materials") and hud._detail_label.text.contains(Defs.recipe_name("ningjin_dan")), "被满戒条件锁住的其它方给出空间不足说明，当前方显示与等待原料状态不变")

func _set_caskets(w, amount: int) -> void:
	if amount > 0:
		w.storage_ring.items[Defs.CASKET_OUTPUT] = amount
	else:
		w.storage_ring.items.erase(Defs.CASKET_OUTPUT)
