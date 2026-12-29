extends RefCounted

const Defs = preload("res://scripts/sim/game_defs.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")

const WENDAO_SITE := Vector2i(42, 20)
const A := Vector2i(40, 8)
const B := Vector2i(12, 8)
const C := Vector2i(16, 8)
const D := Vector2i(20, 8)
const E := Vector2i(24, 8)
const F := Vector2i(28, 8)
const G := Vector2i(32, 8)

var passed: int = 0
var failed: int = 0
var _w: SimWorld


func _check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + what)


func _fresh(unlocked: bool = true) -> void:
	_w = SimWorld.new()
	_w.sect_first_breakthrough_done = true
	_w._unlock_m3_fields()
	if unlocked:
		_w.stats["second_breakthroughs"] = 1


func _unlock() -> void:
	_w.stats["second_breakthroughs"] = 1
	_w.place_building(Defs.WENDAO_KIND, WENDAO_SITE)


func _tick(times: int = 1) -> void:
	for i in range(times):
		_w.step_tick()


func _b(origin: Vector2i):
	for b in _w.buildings:
		if b.origin == origin:
			return b
	return null


func _kind(kind: String):
	for b in _w.buildings:
		if b.kind == kind:
			return b
	return null


func _add_disciple(profile: String, root: String, tier: int = 0, cultivation: int = 0):
	var d = SimWorld.Disciple.new()
	d.index = _w.disciples.size()
	d.profile_id = profile
	d.spirit_root = root
	d.recruited = true
	d.realm_tier = tier
	d.realm = str(Defs.REALM_NAMES[tier])
	d.cultivation = cultivation
	_w.disciples.append(d)
	return d


func _event_count(type_name: String) -> int:
	var total: int = 0
	for ev in _w.events:
		if str(ev.get("type", "")) == type_name:
			total += 1
	return total


func _test_unlock_and_definitions() -> void:
	_fresh(false)
	_check(_w.disciples[0].spirit_root == "wood" and _w.disciples[1].spirit_root == "fire", "开局青岚木灵根、砚舟火灵根")
	_check(not _w.wuxing_unlocked(), "问道台尚未落成时五行司职锁定")
	_check(_w.root_qi_percent("wood") == 0 and _w.root_qi_percent("fire") == 0, "解锁前弟子灵根不产生气运")
	_check(_w.belt_bonus_percent() == 0, "解锁前灵渠没有水行加成")
	_check(_w.stats.get("gardens_built", -1) == 0 and _w.stats.get("caskets_crafted", -1) == 0 and _w.stats.get("station_assigned", -1) == 0, "三项新累计为零")
	_check(Defs.BUILDING_KINDS["tiangong_ge"].get("stationable", false) and Defs.BUILDING_KINDS["danlu"].get("stationable", false), "丹炉、天工阁可驻派")
	_check(Defs.RECIPES["zaoxia"]["period_days"] == 24 and Defs.RECIPES["zaoxia"]["inputs"] == {"lingshi": 2} and Defs.RECIPES["zaoxia"]["outputs"] == {Defs.CASKET_OUTPUT: 1}, "照霞配方二灵石、二十四天、一凡阶营造匣")
	_check(Defs.BUILDING_KINDS["qingya_lingpu"]["period_days"] == 6 and Defs.BUILDING_KINDS["chiyang_lingpu"]["period_days"] == 8, "两座灵圃沿用六天、八天生产节奏")
	_check(Defs.BUILD_ORDER.size() == 9 and Defs.BUILD_ORDER[6] == Defs.TIANGONG_KIND and Defs.BUILD_ORDER[7] == Defs.QINGYA_PLOT_KIND and Defs.BUILD_ORDER[8] == Defs.CHIYANG_PLOT_KIND, "工具栏原六项不变，末尾追加三座新设施")
	_check(Defs.all_guides().size() == 19 and Defs.WUXING_GUIDE.size() == 3 and Defs.WUXING_GUIDE[0]["id"] == "lingpu_built" and Defs.WUXING_GUIDE[1]["id"] == "casket_crafted" and Defs.WUXING_GUIDE[2]["id"] == "disciple_stationed", "原十六目标不改，末尾追加灵圃、制匣、驻派三目标")
	var caskets: int = _w.casket_count()
	for kind in [Defs.TIANGONG_KIND, Defs.QINGYA_PLOT_KIND, Defs.CHIYANG_PLOT_KIND]:
		_check(not _w.can_build(kind), "未解锁不能建造 " + kind)
		_check(_w.place_building(kind, A) == null and _w.casket_count() == caskets, "未解锁落建被拒不扣营造匣 " + kind)
	var old_danlu = _w.place_building("danlu", D)
	_check(old_danlu != null and _w.building_bonus_percent(old_danlu) == 0, "旧丹炉仍可建，但问道台未落成时火灵根不生效")
	_check(not _w.can_station_disciple(0, old_danlu) and not _w.station_disciple(0, old_danlu), "解锁前不能驻派也不改弟子状态")
	_check(_w.disciples[0].phase == "idle" and old_danlu.occupant == -1, "拒绝驻派后弟子与设施均空闲")
	_w.stats["second_breakthroughs"] = 1
	_check(not _w.wuxing_unlocked(), "仅有二破统计但未真正落成问道台仍不解锁")
	var wd = _w.place_building(Defs.WENDAO_KIND, WENDAO_SITE)
	_check(wd != null and _w.wuxing_unlocked(), "实际落成问道台立即解锁五行司职")
	_check(_w.root_qi_percent("wood") == 5 and _w.root_qi_percent("fire") == 5, "解锁后青岚出木气运、砚舟出火气运，各5%")
	_check(_w.building_bonus_percent(old_danlu) == 5, "已建旧丹炉也立即得到火气运")
	_check(_w.can_build(Defs.TIANGONG_KIND) and _w.can_build(Defs.QINGYA_PLOT_KIND) and _w.can_build(Defs.CHIYANG_PLOT_KIND), "三相解锁后可建造")
	_check(_w.place_building(Defs.TIANGONG_KIND, E) != null and _w.casket_count() == caskets - 3, "天工阁落成耗一凡阶营造匣")
	_check(_w.stats["wendao_built"] == 1 and _w.guide_progress("lingpu_built") == 0 and _w.guide_progress("casket_crafted") == 0 and _w.guide_progress("disciple_stationed") == 0, "落台本身不提前完成新三目标")


func _test_root_qi_and_dual_facility() -> void:
	_fresh()
	_unlock()
	_check(_w.root_qi_percent("metal") == 0 and _w.root_qi_percent("water") == 0 and _w.root_qi_percent("earth") == 0, "无对应灵根弟子则无该行气运")
	_check(_w.root_qi_provider_index("wood") == 0 and _w.root_qi_provider_index("fire") == 1 and _w.root_qi_provider_index("water") == -1, "仅同根弟子能成为气运来源")
	var high_wood = _add_disciple("jingxing", "wood", 2, 0)
	var metal_t = _add_disciple("zhiwei", "metal", 0, 0)
	var water_t = _add_disciple("yunxiu", "water", 0, 0)
	_add_disciple("huaijin", "earth", 0, 0)
	_check(_w.root_qi_percent("wood") == 15 and _w.root_qi_provider_index("wood") == high_wood.index, "同根取最高境界，不按人数叠加，金丹木灵根提供15%")
	_check(_w.root_qi_percent("metal") == 5 and _w.root_qi_percent("water") == 5 and _w.root_qi_percent("earth") == 5, "金、水、土各5%只来自各自灵根")
	_w.disciples[0].realm_tier = 2
	_check(_w.root_qi_percent("wood") == 15 and _w.root_qi_provider_index("wood") == 0, "两个同境同根时取名册靠前者且仍只一份气运")
	water_t.realm_tier = 1
	_check(_w.root_qi_percent("water") == 10 and _w.root_qi_provider_index("water") == water_t.index, "筑基水灵根提供10%")
	_set_caskets(_w, 20)
	var mirror = _w.place_building("julingzhen", A)
	var earth_oven = _w.place_building("julingshi", B)
	var danlu = _w.place_building("danlu", C)
	var workshop = _w.place_building(Defs.TIANGONG_KIND, D)
	var qingyu = _w.place_building(Defs.QINGYA_PLOT_KIND, E)
	var chiyang = _w.place_building(Defs.CHIYANG_PLOT_KIND, F)
	var room = _w.place_building("xiulian", G)
	var m: Dictionary = _w.building_bonus_detail(mirror)
	_check(m["qi_root"] == "water" and m["qi_percent"] == 10 and m["total"] == 10 and not m["dual"], "聚灵阵只吃最高水灵根气运10%")
	m = _w.building_bonus_detail(earth_oven)
	_check(m["qi_root"] == "earth" and m["qi_percent"] == 5 and m["total"] == 5, "聚灵石阵只吃土灵根气运5%")
	m = _w.building_bonus_detail(danlu)
	_check(m["qi_root"] == "fire" and m["qi_percent"] == 5 and m["total"] == 5, "丹炉火气运取砚舟5%（不因青岚同为筑基而增加）")
	m = _w.building_bonus_detail(workshop)
	_check(m["dual"] and m["qi_root"] == "metal" and m["qi_percent"] == 5 and m["total"] == 5, "天工阁金火双纳，同为5%时只取较高一份")
	_w.disciples[1].realm_tier = 1
	m = _w.building_bonus_detail(workshop)
	_check(m["dual"] and m["qi_root"] == "fire" and m["qi_percent"] == 10 and m["total"] == 10, "火灵根升筑基后，天工阁改用火10%")
	metal_t.realm_tier = 2
	m = _w.building_bonus_detail(workshop)
	_check(m["qi_root"] == "metal" and m["qi_percent"] == 15 and m["qi_percent"] + m["station_work"] + m["station_same"] == 15 and m["total"] == 15, "天工阁取金15%与火10%中较高值，不相加为25%")
	for garden in [qingyu, chiyang]:
		m = _w.building_bonus_detail(garden)
		_check(m["qi_root"] == "wood" and m["qi_percent"] == 15 and m["total"] == 15, "两座可建灵圃都吃木气运15%")
	m = _w.building_bonus_detail(room)
	_check(m["qi_root"] == "" and m["qi_percent"] == 0 and m["total"] == 0, "修炼室不吃生产气运")
	_check(_w.building_bonus_percent(_kind("qingya_field")) == 0 and _w.building_bonus_percent(_kind("chiyang_field")) == 0, "天地原有的野生药圃不享弟子气运")
	_check(_w.belt_bonus_percent() == 10, "灵渠仅吃水气运，筑基水源弟子给10%")
	_check(_w.building_bonus_detail(null)["total"] == 0, "无效设施不产生加成")
	_fresh()
	_check(_w.building_bonus_detail(null)["total"] == 0 and _w.root_qi_percent("metal") == 0, "锁定或无效查询安全返回零")


func _test_station_work_values() -> void:
	_fresh()
	_unlock()
	var d = _w.disciples[0]
	_check(_w.station_work_percent(0) == 10, "初入炼气修为零，驻派工作加成10%")
	d.cultivation = 50
	_check(_w.station_work_percent(0) == 15, "炼气修为50/100，驻派10%+5%=15%")
	d.cultivation = 100
	_check(_w.station_work_percent(0) == 20, "炼气修为满100，驻派上限20%")
	d.realm_tier = 1
	d.cultivation = 0
	_check(_w.station_work_percent(0) == 20, "筑基修为零，驻派工作加成20%")
	d.cultivation = 150
	_check(_w.station_work_percent(0) == 25, "筑基修为150/300，驻派20%+5%=25%")
	d.cultivation = 300
	_check(_w.station_work_percent(0) == 30, "筑基修为满300，驻派封顶30%")
	d.realm_tier = 2
	d.cultivation = 0
	_check(_w.station_work_percent(0) == 30, "金丹修为零，驻派工作加成30%")
	d.cultivation = 50
	_check(_w.station_work_percent(0) == 35, "金丹修为50/100，驻派30%+5%=35%")
	d.cultivation = 100
	_check(_w.station_work_percent(0) == 40, "金丹修为满100，驻派封顶40%")
	_check(_w.station_work_percent(-1) == 0 and _w.station_work_percent(99) == 0, "无效名册索引无工作加成")
	for entry in [[0, 5], [1, 10], [2, 15]]:
		d.realm_tier = entry[0]
		d.spirit_root = "fire"
		var want: int = entry[1]
		_check(_w.station_same_percent(0, "danlu") == want and _w.station_same_percent(0, Defs.TIANGONG_KIND) == want, "火灵根在丹炉或天工阁享同源驻派加成，随境界提高为5/10/15%")
	for root in ["wood", "water", "earth"]:
		d.spirit_root = root
		d.realm_tier = 2
		_check(_w.station_same_percent(0, "danlu") == 0 and _w.station_same_percent(0, Defs.TIANGONG_KIND) == 0, "木水等非金火灵根不冒充炉火同源 " + root)
	d.spirit_root = "metal"
	_check(_w.station_same_percent(0, Defs.TIANGONG_KIND) == 15 and _w.station_same_percent(0, "danlu") == 0, "金灵根只在双纳金火的天工阁成为同源，不助丹炉")
	d.spirit_root = "fire"
	_check(_w.station_same_percent(0, "julingzhen") == 0 and _w.station_same_percent(0, "julingshi") == 0 and _w.station_same_percent(0, Defs.QINGYA_PLOT_KIND) == 0, "其他设施没有同源驻派加成")
	_check(_w.station_same_percent(-1, "danlu") == 0 and _w.station_same_percent(0, "invalid") == 0, "无效驻派同源查询为零")


func _test_station_rules() -> void:
	_fresh()
	_unlock()
	var danlu = _w.place_building("danlu", D)
	var workshop = _w.place_building(Defs.TIANGONG_KIND, E)
	var room = _w.place_building("xiulian", F)
	var garden = _w.place_building(Defs.QINGYA_PLOT_KIND, G)
	_check(danlu != null and workshop != null and room != null and garden != null, "驻派测试设施落成")
	_check(_w.can_station_disciple(0, danlu) and _w.can_station_disciple(0, workshop), "空闲弟子可派丹炉或天工阁")
	_check(not _w.can_station_disciple(-1, danlu) and not _w.can_station_disciple(2, danlu) and not _w.can_station_disciple(0, null), "越界索引或空设施不可驻派")
	_check(not _w.can_station_disciple(0, room) and not _w.can_station_disciple(0, garden) and not _w.can_station_disciple(0, _kind("wendaotai")), "修炼室、灵圃、问道台都不是驻派设施")
	_check(_w.stats["station_assigned"] == 0, "仅查询不增加驻派统计")
	_check(_w.station_disciple(0, danlu), "空闲青岚驻派丹炉成功")
	var d0 = _w.disciples[0]
	_check(d0.phase == "stationed" and d0.stationed_at == danlu and danlu.occupant == 0, "弟子与丹炉双向绑定并进入驻派状态")
	_check(_w.stats["station_assigned"] == 1 and _event_count("disciple_stationed") == 1, "驻派记累计次数和事件")
	var m: Dictionary = _w.building_bonus_detail(danlu)
	_check(m["stationed"] == 0 and m["station_work"] == 10 and m["station_same"] == 0 and m["qi_percent"] == 5 and m["total"] == 15, "木灵根青岚守丹炉：火气运5%＋工作10%＋同源0%＝15%（工作对任何生产设施有效）")
	_check(not _w.can_station_disciple(0, workshop) and not _w.station_disciple(0, workshop), "同一弟子不能身兼两座工位")
	_check(not _w.can_station_disciple(1, danlu) and not _w.station_disciple(1, danlu), "一座设施只容纳一位驻派弟子")
	_check(_w.disciples[1].phase == "idle" and danlu.occupant == 0, "重复占用失败不改变原驻派")
	_check(not _w.assign_disciple(0, room) and d0.assigned_room == null, "驻派中不能同时被派去修炼室")
	_check(_w.unstation_disciple(0), "收回驻派成功")
	_check(d0.phase == "idle" and d0.stationed_at == null and danlu.occupant == -1 and not _w.unstation_disciple(0), "收派清双向占用，重复收派拒绝")
	_check(_w.stats["station_assigned"] == 1 and _event_count("disciple_unstationed") == 1, "收派不回退累计驻派次数并记收派事件")
	_check(_w.assign_disciple(0, room) and not _w.can_station_disciple(0, danlu) and not _w.station_disciple(0, danlu), "修炼室在修弟子不能同时驻派")
	_check(_w.unassign_disciple(0) and _w.can_station_disciple(0, danlu), "离开修炼室后可再驻派")
	_w.disciples[1].phase = "serving"
	_check(not _w.can_station_disciple(1, danlu), "正在丹房服丹的弟子不能派驻")
	_w.disciples[1].phase = "breaking"
	_check(not _w.can_station_disciple(1, danlu), "正在破境的弟子不能派驻")
	_w.assign_disciple(0, room)
	_w.disciples[0].phase = "breaking"
	_check(not _w.unassign_disciple(0), "既有规则破境中不能从修炼室撤出")
	_w.disciples[0].phase = "idle"
	_w.unassign_disciple(0)
	var d1 = _w.disciples[1]
	d1.realm_tier = 2
	d1.realm = "jindan"
	d1.phase = "idle"
	d1.cultivation = 100
	_check(_w.can_station_disciple(1, workshop) and _w.station_disciple(1, workshop), "金丹弟子可驻派天工阁")
	m = _w.building_bonus_detail(workshop)
	_check(m["stationed"] == 1 and m["qi_percent"] == 15 and m["station_work"] == 40 and m["station_same"] == 15 and m["total"] == 70, "金丹火修驻天工阁：火气运15%＋工作40%＋同源15%＝70%")
	_check(not _w.unstation_disciple(99) and not _w.unstation_disciple(-1), "越界收回请求被拒")
	var caskets: int = _w.casket_count()
	_check(_w.remove_building_at(E) and _w.casket_count() == caskets + 1, "拆天工阁返一凡阶营造匣")
	_check(d1.phase == "idle" and d1.stationed_at == null, "拆掉工位自动释放驻派弟子，不丢人")
	_check(_w.can_station_disciple(1, danlu) and _w.station_disciple(1, danlu), "释放后的弟子可再驻派别处")
	_check(_w.remove_building_at(D) and _w.disciples[1].phase == "idle" and _w.disciples[1].stationed_at == null, "拆丹炉也释放其筑基／金丹火修")
	_check(_w.can_station_disciple(1, garden) == false and _w.stats["station_assigned"] == 3, "拆除不扣累计驻派，灵圃依然不可驻派")


func _test_station_does_not_cultivate() -> void:
	_fresh()
	_unlock()
	var workshop = _w.place_building(Defs.TIANGONG_KIND, E)
	var d0 = _w.disciples[0]
	d0.cultivation = 37
	_check(_w.station_disciple(0, workshop), "弟子驻派供测试")
	_tick(50)
	_check(d0.cultivation == 37 and d0.buffer_level == 0 and d0.progress_ticks == 0 and d0.assigned_room == null, "驻派只做生产工作，不自行服丹、不走修炼进度、修为静置")
	_check(d0.phase == "stationed" and workshop.occupant == 0 and _w.station_work_percent(0) == 13, "驻派中修为未变，驻派工作随修为比例仍为13%")


func _test_neutral_danlu_and_facility_caps() -> void:
	_fresh()
	_unlock()
	_w.disciples[1].spirit_root = "water"
	var danlu = _w.place_building("danlu", D)
	_check(_w.set_danlu_recipe(danlu, "juqi_dan"), "无气运夹具为丹炉手选聚气丹方")
	danlu.input_buf["lingye"] = 1
	danlu.input_buf["qingya_cao"] = 1
	_tick(59)
	_check(danlu.crafting and danlu.progress_ticks == 59 and danlu.bonus_units == 0 and int(danlu.total_produced.get("juqi_dan", 0)) == 0, "无气运无驻派时丹炉按原60刻走，59刻尚未成丹")
	_tick()
	_check(not danlu.crafting and int(danlu.total_produced.get("juqi_dan", 0)) == 1, "第60刻炼成聚气丹，基础节奏不被改写")
	_check(_w.root_qi_percent("fire") == 0, "仅水灵根在场不提供虚假火气运")


func _test_danlu_fire_and_station_speeds() -> void:
	_fresh()
	_unlock()
	var danlu = _w.place_building("danlu", D)
	_check(_w.set_danlu_recipe(danlu, "juqi_dan"), "火气运夹具手选聚气丹方")
	danlu.input_buf["lingye"] = 1
	danlu.input_buf["qingya_cao"] = 1
	_tick(57)
	_check(danlu.crafting and danlu.progress_ticks == 59 and danlu.bonus_units == 85 and int(danlu.total_produced.get("juqi_dan", 0)) == 0, "砚舟5%火气运：57刻时修为进度59、余量85，仍候一瞬")
	_tick()
	_check(not danlu.crafting and int(danlu.total_produced.get("juqi_dan", 0)) == 1 and danlu.bonus_units == 0, "5%火气运使60刻丹期提前到58刻，完成后清余量")
	_fresh()
	_unlock()
	_w.disciples[1].realm_tier = 1
	_w.disciples[1].cultivation = 75
	danlu = _w.place_building("danlu", D)
	_check(_w.set_danlu_recipe(danlu, "juqi_dan"), "筑基驻派夹具手选聚气丹方")
	_check(_w.station_disciple(1, danlu), "筑基砚舟驻派丹炉")
	var m: Dictionary = _w.building_bonus_detail(danlu)
	_check(m["qi_percent"] == 10 and m["station_work"] == 22 and m["station_same"] == 10 and m["total"] == 42, "筑基砚舟守丹炉：火气运10%＋工作22%＋同源10%＝42%")
	danlu.input_buf["lingye"] = 1
	danlu.input_buf["qingya_cao"] = 1
	_tick(42)
	_check(danlu.crafting and danlu.progress_ticks == 59 and int(danlu.total_produced.get("juqi_dan", 0)) == 0 and danlu.bonus_units == 64, "42%槽位每刻推进1并积余量，42刻时进度59仍差一点")
	_tick()
	_check(not danlu.crafting and int(danlu.total_produced.get("juqi_dan", 0)) == 1 and danlu.bonus_units == 0, "42%加成使60刻丹期在第43刻完成，不丢零头")
	_check((_w.building_bonus_detail(danlu) as Dictionary)["qi_percent"] == 10 and _w.building_bonus_detail(danlu)["stationed"] == 1, "丹炉完成生产后驻派维持，气运不因炼丹清空")


func _test_tiangong_crafting_and_offering() -> void:
	_fresh()
	_unlock()
	_w.disciples[1].spirit_root = "earth"
	var workshop = _w.place_building(Defs.TIANGONG_KIND, E)
	var belts_before: Dictionary = _w.belts.duplicate()
	var caskets0: int = _w.casket_count()
	_check(caskets0 == 4 and workshop != null and _w.stats["caskets_crafted"] == 0, "天工阁落成后营造匣余四，未造匣不计统计")
	workshop.input_buf["lingshi"] = 3
	_tick()
	_check(workshop.crafting and workshop.active_recipe_id == "zaoxia" and int(workshop.input_buf.get("lingshi", 0)) == 1 and workshop.progress_ticks == 1 and workshop.bonus_units == 0, "照霞开炉只扣2灵石，多出的1枚留输入缓冲；无金火气运时为原始速度")
	_tick(238)
	_check(workshop.crafting and workshop.progress_ticks == 239 and _w.casket_count() == caskets0 and _w.stats["caskets_crafted"] == 0, "总239刻仍在炼匣，营造匣未提前到账")
	_tick()
	_check(not workshop.crafting and workshop.progress_ticks == 0 and workshop.bonus_units == 0 and workshop.active_recipe_id == "" and int(workshop.input_buf.get("lingshi", 0)) == 1, "满240刻完成并清炉况，只消耗了两枚灵石")
	_check(_w.casket_count() == caskets0 + 1 and _w.stats["caskets_crafted"] == 1 and int(workshop.total_produced.get(Defs.CASKET_OUTPUT, 0)) == 1, "成匣直接入营造匣钱包并记累计制匣1与工坊累计产出")
	var casket_emitted: bool = false
	for ev in _w.events:
		if str(ev.get("type", "")) == "produced" and str(ev.get("item", "")) == Defs.CASKET_OUTPUT:
			casket_emitted = true
	_check(_event_count("casket_crafted") == 1 and not casket_emitted, "发制匣事件，不冒充普通物品产出或入资源统计")
	_check(int(workshop.output_buf.get(Defs.CASKET_OUTPUT, 0)) == 0 and not _w.stats.has(Defs.CASKET_OUTPUT) and _w.belts.keys() == belts_before.keys(), "营造匣不占输出格、不变成第十二种库存物品、不吃物品加成也不上灵渠")
	_tick()
	_check(not workshop.crafting and workshop.progress_ticks == 0 and int(workshop.input_buf.get("lingshi", 0)) == 1, "余下仅1枚灵石不足第二炉，不扣料不开工，留在输入缓冲")
	_check(_w.remove_building_at(E) and _w.casket_count() == caskets0 + 2, "拆天工阁返一枚凡阶营造匣，保留此前已成匣")
	_fresh()
	_unlock()
	workshop = _w.place_building(Defs.TIANGONG_KIND, E)
	var caskets_before: int = _w.casket_count()
	workshop.input_buf["lingshi"] = 2
	_tick(228)
	_check(workshop.crafting and workshop.progress_ticks == 239 and workshop.bonus_units == 40 and _w.casket_count() == caskets_before, "砚舟5%火气运：228刻时进度239、余量40，营造匣未增")
	_tick()
	_check(not workshop.crafting and _w.casket_count() == caskets_before + 1 and _w.stats["caskets_crafted"] == 1, "火气运5%使240刻工期缩短到229刻")
	_fresh()
	_unlock()
	workshop = _w.place_building(Defs.TIANGONG_KIND, E)
	caskets_before = _w.casket_count()
	_w.storage_ring.add(Defs.CASKET_OUTPUT, 1)
	_check(_w.place_building(Defs.QINGYA_PLOT_KIND, A) != null and _w.casket_count() == caskets_before, "新造出的营造匣可用于落建另一座设施，确实回到经济闭环")


func _test_tiangong_dual_element_speed() -> void:
	_fresh()
	_unlock()
	var workshop = _w.place_building(Defs.TIANGONG_KIND, E)
	var metal_t = _add_disciple("jingxing", "metal", 0, 0)
	_check(_w.building_bonus_percent(workshop) == 5 and _w.building_bonus_detail(workshop)["qi_root"] == "metal", "砚舟火5%与景行金5%同档，天工阁只取5%一份")
	_w.disciples[1].realm_tier = 1
	_check(_w.root_qi_percent("fire") == 10 and _w.root_qi_percent("metal") == 5 and _w.building_bonus_percent(workshop) == 10, "火灵根升筑基到10%，天工阁改取火10%，不与金5%求和")
	metal_t.realm_tier = 2
	_check(_w.building_bonus_percent(workshop) == 15 and _w.root_qi_percent("fire") == 10, "金灵根升金丹到15%，天工阁改取金15%，不与火10%求和")
	metal_t.realm_tier = 0
	_check(_w.building_bonus_percent(workshop) == 10, "金灵根降回炼气后，天工阁自动回到火10%")
	_w.disciples[1].spirit_root = "water"
	metal_t.spirit_root = "earth"
	_check(_w.building_bonus_percent(workshop) == 0, "只有水、土灵根时天工阁不具备任何金火气运")
	_fresh()
	_unlock()
	workshop = _w.place_building(Defs.TIANGONG_KIND, E)
	var d0 = _w.disciples[0]
	d0.realm_tier = 1
	d0.cultivation = 75
	_check(_w.station_disciple(0, workshop), "无同源木修的筑基弟子也可驻派天工阁")
	var m: Dictionary = _w.building_bonus_detail(workshop)
	_check(m["stationed"] == 0 and m["station_work"] == 22 and m["station_same"] == 0 and m["qi_percent"] == 5 and m["total"] == 27, "木修守阁只享火气运5%＋工作22%，没有同源与金气运")
	workshop.input_buf["lingshi"] = 2
	_tick(170)
	_check(workshop.crafting and workshop.progress_ticks == 215 and workshop.bonus_units == 90 and _w.stats["caskets_crafted"] == 0, "27%临时驻派加成：170刻时进度215、余量90，未到工期不产出")
	_tick(20)
	_check(not workshop.crafting and workshop.progress_ticks == 0 and _w.stats["caskets_crafted"] == 1 and _w.casket_count() == 5, "27%驻派加成使实际工期缩至约1.9天并真实入账一匣")


func _test_garden_neutral_and_boost() -> void:
	_fresh()
	_unlock()
	_w.disciples[0].spirit_root = "water"
	var qing = _w.place_building(Defs.QINGYA_PLOT_KIND, A)
	_check(qing != null and _w.stats["gardens_built"] == 1 and _w.guide_progress("lingpu_built") == 1 and _w.guide_done.has("lingpu_built"), "首座灵圃落成耗匣并完成手札 target1")
	_check(_w.building_bonus_percent(qing) == 0, "青岚转水根后无木气运，青芽圃零加成")
	_tick(59)
	_check(qing.progress_ticks == 59 and qing.bonus_units == 0 and int(qing.total_produced.get("qingya_cao", 0)) == 0 and int(qing.output_buf.get("qingya_cao", 0)) == 0, "无人木气运时青芽灵圃59刻未产出")
	_tick()
	_check(qing.progress_ticks == 0 and int(qing.output_buf.get("qingya_cao", 0)) == 1 and int(qing.total_produced.get("qingya_cao", 0)) == 1, "第60刻产一枚青云草进输出缓冲")
	_check(_garden_produced_events(qing) == 1, "灵圃产出沿用真实 produced 事件，携带该设施引用")
	var chiyang = _w.place_building(Defs.CHIYANG_PLOT_KIND, B)
	_check(chiyang != null and _w.stats["gardens_built"] == 2 and _w.guide_progress("lingpu_built") == 1, "另建赤阳圃也耗匣并继续累计，但首目标已保持完成")
	var q_before: int = int(qing.total_produced.get("qingya_cao", 0))
	var c_before: int = int(_w.stats.get("chiyang_hua", 0))
	_tick(19)
	_check(int(chiyang.total_produced.get("chiyang_hua", 0)) == 0 and chiyang.progress_ticks == 19, "无木气运时赤阳圃前19刻未开")
	_tick()
	_check(int(chiyang.total_produced.get("chiyang_hua", 0)) == 0 and chiyang.progress_ticks == 20, "赤阳圃到第20刻仍在生长，不是二十刻一熟")
	_tick(60)
	_check(int(chiyang.output_buf.get("chiyang_hua", 0)) == 1 and chiyang.progress_ticks == 0, "到第80刻赤阳圃首产一枚赤阳花并清进度")
	_check(int(chiyang.total_produced.get("chiyang_hua", 0)) == 1 and int(_w.stats.get("chiyang_hua", 0)) == c_before + 2 and _garden_produced_events(chiyang) == 1, "赤阳花计入工坊累计和对应统计；同刻野生赤阳田也首收一枚，统计合计增二，玩家灵圃产出一枚")
	_tick(40)
	_check(int(qing.total_produced.get("qingya_cao", 0)) == q_before + 2 and int(chiyang.total_produced.get("chiyang_hua", 0)) == 1 and int(qing.output_buf.get("qingya_cao", 0)) == 3 and chiyang.progress_ticks == 40, "同一世界继续走：六十刻周期的青芽圃经过第120、180刻共收三轮，八十刻周期的赤阳圃只收第140刻一轮，现进度40/80，二者互不串周期")
	_fresh()
	_unlock()
	qing = _w.place_building(Defs.QINGYA_PLOT_KIND, A)
	_tick(57)
	_check(qing.progress_ticks == 59 and qing.bonus_units == 85 and int(qing.total_produced.get("qingya_cao", 0)) == 0, "青岚木灵根5%气运：青芽圃57刻进度59、余量85，未提前产")
	_tick()
	_check(qing.progress_ticks == 0 and int(qing.total_produced.get("qingya_cao", 0)) == 1 and qing.bonus_units == 0, "5%木气运使青芽圃60→58刻；产完清进度与余量")
	_fresh()
	_unlock()
	chiyang = _w.place_building(Defs.CHIYANG_PLOT_KIND, B)
	_tick(76)
	_check(chiyang.progress_ticks == 79 and chiyang.bonus_units == 80 and int(chiyang.total_produced.get("chiyang_hua", 0)) == 0, "青岚木气运5%：赤阳圃76刻进度79、余量80，仍候")
	_tick()
	_check(chiyang.progress_ticks == 0 and int(chiyang.total_produced.get("chiyang_hua", 0)) == 1 and chiyang.bonus_units == 0, "5%木气运使赤阳圃80→77刻，不把两种灵草加成混用")
	_fresh()
	_unlock()
	_w.disciples[0].realm_tier = 2
	_w.disciples[0].cultivation = 80
	qing = _w.place_building(Defs.QINGYA_PLOT_KIND, A)
	chiyang = _w.place_building(Defs.CHIYANG_PLOT_KIND, B)
	_check(_w.building_bonus_detail(qing)["qi_percent"] == 15 and _w.building_bonus_detail(chiyang)["qi_percent"] == 15, "金丹青岚木气运15%同时润两圃（驻派状态不是前提）")
	_tick(52)
	_check(qing.progress_ticks == 59 and qing.bonus_units == 80 and int(qing.total_produced.get("qingya_cao", 0)) == 0, "15%木气运：青芽圃52刻进度59仍差一刻")
	_tick()
	_check(int(qing.total_produced.get("qingya_cao", 0)) == 1 and int(chiyang.total_produced.get("chiyang_hua", 0)) == 0 and chiyang.progress_ticks == 60, "15%气运下青芽圃53刻先收，赤阳圃同日按加成走到进度60/80")
	_tick(16)
	_check(int(chiyang.total_produced.get("chiyang_hua", 0)) == 0 and chiyang.progress_ticks == 79 and chiyang.bonus_units == 35, "青芽收后赤阳圃到第69刻进度79仍差一点，进度余量独立")
	_tick()
	_check(int(chiyang.total_produced.get("chiyang_hua", 0)) == 1 and int(qing.total_produced.get("qingya_cao", 0)) == 1 and chiyang.progress_ticks == 0, "15%气运下赤阳圃第70刻收成，80→70刻，不误用青芽园的进度")


func _test_garden_buffer_backpressure_and_wild_exclusion() -> void:
	_fresh()
	_unlock()
	var qing = _w.place_building(Defs.QINGYA_PLOT_KIND, A)
	var wild_qing = _kind("qingya_field")
	var wild_chiyang = _kind("chiyang_field")
	_tick(60)
	_check(int(qing.total_produced.get("qingya_cao", 0)) == 1 and int(qing.output_buf.get("qingya_cao", 0)) == 1, "新灵圃首收并入输出缓冲")
	_check(int(wild_qing.total_produced.get("qingya_cao", 0)) == 1 and int(wild_chiyang.total_produced.get("chiyang_hua", 0)) == 0, "同世界原野生青芽田仍按原始60刻、野生赤阳田仍80刻走，不吃木气运15%")
	_tick(20)
	_check(int(wild_chiyang.total_produced.get("chiyang_hua", 0)) == 1, "野生赤阳田到80刻才产，不因新圃与木气运加速")
	_tick(160)
	_check(int(qing.total_produced.get("qingya_cao", 0)) == 4 and int(qing.output_buf.get("qingya_cao", 0)) == 4, "无人取货时灵圃产满四枚输出封顶")
	_tick(60)
	_check(qing.progress_ticks == 60 and int(qing.total_produced.get("qingya_cao", 0)) == 4 and int(qing.output_buf.get("qingya_cao", 0)) == 4, "缓冲4满后成熟期停在第60刻，不超产不丢第5枚")
	_tick(30)
	_check(qing.progress_ticks == 60 and int(qing.output_buf.get("qingya_cao", 0)) == 4, "持续堵塞仍保留待产进度，一次只待一枚")
	_check(_w.place_belt(Vector2i(39, 8), Vector2i.LEFT), "在青芽圃左侧修一格出料灵渠")
	var belt = _w.belts[Vector2i(39, 8)]
	_tick()
	_check(belt.item == "qingya_cao" and int(qing.output_buf.get("qingya_cao", 0)) == 3 and int(qing.total_produced.get("qingya_cao", 0)) == 4, "解除堵塞只先推走库存一枚，不吞掉尚未入库的成熟灵草")
	_tick()
	_check(int(qing.total_produced.get("qingya_cao", 0)) == 5 and int(qing.output_buf.get("qingya_cao", 0)) == 4, "库存腾格后下一瞬补产第5枚并再次积压，累计产出准确")
	_check(int(wild_qing.total_produced.get("qingya_cao", 0)) >= 4 and int(wild_qing.output_buf.get("qingya_cao", 0)) == 4, "原野生田自身缓冲封顶规则没被新圃加成破坏")


func _test_wuxing_guides_tail() -> void:
	_fresh()
	_unlock()
	_w.stats.merge({
		"qi_belt_flow": 1, "lingye": 1, "qingya_cao": 1, "juqi_dan": 1, "room_assigned": 1,
		"cultivation_peak": Defs.CULTIVATION_CAP, "zhuji_dan_crafted": 1, "peiyuan_dan_crafted": 1,
		"peiyuan_dan_consumed": 12, "ningjin_dan_crafted": 1, "jindan_breakthroughs": 1,
		"wendao_built": 1, "wendao_recruited": 1,
	}, true)
	_w.vein_awake = true
	_w._sync_guides()
	_check(str(_w.current_guide().get("id", "")) == "lingpu_built", "旧十六目标全部完成后，才出现五行司职第一目标建灵圃")
	_w.place_building(Defs.QINGYA_PLOT_KIND, A)
	_check(_w.guide_done.has("lingpu_built") and str(_w.current_guide().get("id", "")) == "casket_crafted", "亲手建成首座灵圃完成第一目标，推进制营造匣")
	_check(Defs.all_guides().size() == 19, "原有手札目标数量和新追加三项共存")
	var workshop = _w.place_building(Defs.TIANGONG_KIND, E)
	workshop.input_buf["lingshi"] = 2
	_tick(229)
	_check(_w.stats["caskets_crafted"] == 1 and _w.guide_done.has("casket_crafted") and str(_w.current_guide().get("id", "")) == "disciple_stationed", "首炉照霞产出营造匣才完成制匣目标，推进首次驻派")
	var danlu = _w.place_building("danlu", D)
	_check(_w.station_disciple(0, danlu), "驻派青岚到丹炉")
	_check(_w.stats["station_assigned"] == 1 and _w.guide_done.has("disciple_stationed") and _w.current_guide().is_empty(), "首次驻派完成第三目标；全部十九步完成")
	_check(_w.guide_progress("disciple_stationed") == 1, "手札进度累计映射正确")
	_w.unstation_disciple(0)
	_check(_w.guide_done.has("disciple_stationed") and _w.current_guide().is_empty(), "收派不取消已完成手札")


func _test_rich_schema5_roundtrip_and_rejections() -> void:
	_fresh()
	_unlock()
	var workshop = _w.place_building(Defs.TIANGONG_KIND, A)
	var qing = _w.place_building(Defs.QINGYA_PLOT_KIND, B)
	var chiyang = _w.place_building(Defs.CHIYANG_PLOT_KIND, C)
	var danlu = _w.place_building("danlu", D)
	_check(_w.set_danlu_recipe(danlu, "juqi_dan"), "持久化夹具手选聚气丹方")
	_check(workshop != null and qing != null and chiyang != null and danlu != null and _w.casket_count() == 1, "持久化夹具：落台后建四设施耗至余一匣")
	_w.disciples[0].realm_tier = 2
	_w.disciples[0].realm = "jindan"
	_w.disciples[0].cultivation = 100
	_w.disciples[1].realm_tier = 1
	_w.disciples[1].realm = "zhuji"
	_w.disciples[1].cultivation = 75
	_w._expand_realm_fog_to_rank(2)
	_check(_w.station_disciple(0, workshop) and _w.station_disciple(1, danlu), "金丹木修驻天工阁、筑基火修驻丹炉")
	var used_profile: String = str(_w.wendao_candidate.get("profile_id", ""))
	var water_profile: String = "jingxing"
	for pid in Defs.recruit_profile_ids():
		if pid != used_profile:
			water_profile = pid
			break
	var water_t = _add_disciple(water_profile, "water", 0, 20)
	var _unused_water_index: int = water_t.index
	_check(_w.root_qi_percent("water") == 5, "夹具另有一名已入册水灵根新弟子（与当时候选不同档案）")
	_check(_w.belt_bonus_percent() == 5, "夹具水气运5%可测灵渠余量持久化")
	workshop.input_buf["lingshi"] = 2
	danlu.input_buf["lingye"] = 1
	danlu.input_buf["qingya_cao"] = 1
	_tick(229)
	_check(_w.stats["caskets_crafted"] == 1 and _w.casket_count() == 2 and not workshop.crafting, "真实完成一炉照霞：得匣、累计一并改变")
	workshop.input_buf["lingshi"] = 2
	qing.output_buf.clear()
	chiyang.output_buf.clear()
	qing.progress_ticks = 0
	qing.bonus_units = 0
	chiyang.progress_ticks = 0
	chiyang.bonus_units = 0
	danlu.output_buf.clear()
	danlu.input_buf.clear()
	danlu.input_buf["lingye"] = 1
	danlu.input_buf["qingya_cao"] = 1
	danlu.progress_ticks = 0
	danlu.bonus_units = 0
	danlu.crafting = false
	danlu.active_recipe_id = ""
	var b1_origin := Vector2i(36, 12)
	var b2_origin := Vector2i(37, 12)
	_check(_w.place_belt(b1_origin, Vector2i.RIGHT) and _w.place_belt(b2_origin, Vector2i.RIGHT) and _w.place_belt(Vector2i(38, 12), Vector2i.RIGHT) and _w.place_belt(Vector2i(39, 12), Vector2i.RIGHT), "铺四格接力灵渠供存档在途测试")
	_w.belts[b1_origin].item = "lingshi"
	_w.belts[b1_origin].steps = 2
	_w.belts[b1_origin].bonus_units = 0
	_tick(5)
	_check(workshop.crafting and workshop.progress_ticks > 0 and workshop.bonus_units > 0 and workshop.bonus_units < 100, "存档前工坊第二炉炼制中，有整数进度和不足一格的百分比余量")
	_check(danlu.crafting and danlu.progress_ticks > 0 and danlu.bonus_units > 0, "存档前丹炉炼制中，有驻派火修进度余量")
	_check(qing.progress_ticks == 5 and qing.bonus_units == 75 and chiyang.progress_ticks == 5 and chiyang.bonus_units == 75, "两圃均在生长且余量75非整百分比")
	_check(_w.belts[b2_origin].item == "lingshi" and _w.belts[b2_origin].steps == 2 and _w.belts[b2_origin].bonus_units == 10 and _w.belts[b1_origin].item == "" and _w.belts[Vector2i(38, 12)].item == "", "灵石经水运已换到第二格仍在途，带步骤进度2与水运余量10，首格与第三格空")
	var saved: Dictionary = _w.to_save_dict()
	_check(int(saved["schema"]) == SimWorld.SAVE_SCHEMA and saved.has("wendao") and saved["stats"].has("caskets_crafted") and saved["stats"].has("gardens_built") and saved["stats"].has("station_assigned") and saved.has("storage_ring"), "新档写当前schema、储物戒和新统计")
	var d0_saved: Dictionary = saved["disciples"][0]
	var bwsaved: Dictionary = saved["buildings"][0]
	_check(d0_saved.has("stationed_at_origin") and d0_saved["stationed_at_origin"] == [A.x, A.y], "弟子驻派位置序列化为锚点坐标")
	_check(bwsaved.has("bonus_units") and saved["belts"][0].has("bonus_units"), "设施和灵渠都序列化余量")
	var loaded = SimWorld.new()
	_check(loaded.restore_from_save_dict(saved), "完整司职、制匣、气运余量、驻派与在途灵石的新档成功恢复")
	_check(JSON.stringify(_canonical_save(loaded.to_save_dict())) == JSON.stringify(_canonical_save(saved)), "恢复后再存与原始存档规范数据逐字段完全一致（仅统一省略零值缓冲格，含RNG、候选、进度余量、累计统计）")
	var lw = null
	for b in loaded.buildings:
		if b.kind == Defs.TIANGONG_KIND:
			lw = b
	var ld = loaded.disciples[0]
	_check(lw != null and ld.phase == "stationed" and ld.stationed_at == lw and lw.occupant == 0, "恢复后金丹弟子仍驻天工阁、设施占用互指")
	_check(loaded.building_bonus_detail(lw)["total"] == 50 and _w.building_bonus_detail(workshop)["total"] == 50 and loaded.building_bonus_detail(lw)["station_work"] == 40, "恢复后天工阁仍为火气运10%＋工作40%＋无同源＝50%，双方计算一致")
	_check(loaded.casket_count() == 2 and loaded.stats["caskets_crafted"] == 1 and loaded.root_qi_percent("water") == 5, "钱包、制匣累计、水源气运均恢复")
	for i in range(230):
		_w.step_tick()
		loaded.step_tick()
	_check(loaded.casket_count() == _w.casket_count() and loaded.stats["caskets_crafted"] == _w.stats["caskets_crafted"], "读档与未存的原世界继续运行取得相同营造匣产出和累计")
	_check(JSON.stringify(_canonical_save(loaded.to_save_dict())) == JSON.stringify(_canonical_save(_w.to_save_dict())), "续跑230刻后两世界完整规范状态一致，余量不漂移不丢匣")
	var bad: Dictionary = saved.duplicate(true)
	bad.erase("wendao")
	_check(not SimWorld.new().restore_from_save_dict(bad), "schema5缺问道状态拒绝")
	for key in ["gardens_built", "caskets_crafted", "station_assigned"]:
		bad = saved.duplicate(true)
		bad["stats"].erase(key)
		_check(not SimWorld.new().restore_from_save_dict(bad), "schema5缺新统计拒绝 " + key)
		bad = saved.duplicate(true)
		bad["stats"][key] = -1
		_check(not SimWorld.new().restore_from_save_dict(bad), "schema5负统计拒绝 " + key)
		bad = saved.duplicate(true)
		bad["stats"][key] = "1"
		_check(not SimWorld.new().restore_from_save_dict(bad), "schema5非数值统计拒绝 " + key)
	bad = saved.duplicate(true)
	bad["stats"]["wendao_built"] = 0
	bad["stats"]["second_breakthroughs"] = 0
	_check(not SimWorld.new().restore_from_save_dict(bad), "未解锁问道台的新档却带五行司职累计，拒绝")
	bad = saved.duplicate(true)
	var kept_buildings: Array = []
	for bb in bad["buildings"]:
		if str(bb["kind"]) != Defs.TIANGONG_KIND:
			kept_buildings.append(bb)
	bad["buildings"] = kept_buildings
	_check(not SimWorld.new().restore_from_save_dict(bad), "schema5弟子仍记录驻天工阁但该工位已不在，拒绝")
	for field in ["bonus_units"]:
		bad = saved.duplicate(true)
		bad["belts"][0].erase(field)
		_check(not SimWorld.new().restore_from_save_dict(bad), "schema5灵渠缺余量字段拒绝")
		bad = saved.duplicate(true)
		bad["belts"][0]["bonus_units"] = -1
		_check(not SimWorld.new().restore_from_save_dict(bad), "灵渠负余量拒绝")
		bad = saved.duplicate(true)
		bad["belts"][0]["bonus_units"] = 100
		_check(not SimWorld.new().restore_from_save_dict(bad), "灵渠余量达100未进位拒绝")
		bad = saved.duplicate(true)
		bad["belts"][0]["bonus_units"] = "5"
		_check(not SimWorld.new().restore_from_save_dict(bad), "灵渠余量非数值拒绝")
		bad = saved.duplicate(true)
		bad["buildings"][0].erase("bonus_units")
		_check(not SimWorld.new().restore_from_save_dict(bad), "schema5设施缺余量字段拒绝")
		bad = saved.duplicate(true)
		bad["buildings"][0]["bonus_units"] = 100
		_check(not SimWorld.new().restore_from_save_dict(bad), "设施余量越界拒绝")
		bad = saved.duplicate(true)
		bad["buildings"][0]["bonus_units"] = -3
		_check(not SimWorld.new().restore_from_save_dict(bad), "设施负余量拒绝")
		bad = saved.duplicate(true)
		for bb in bad["buildings"]:
			if str(bb["kind"]) == Defs.QINGYA_PLOT_KIND:
				bb["progress_ticks"] = 0
				bb["bonus_units"] = 5
		_check(not SimWorld.new().restore_from_save_dict(bad), "灵圃无生长进度却遗留余量拒绝")
		bad = saved.duplicate(true)
		for bb in bad["buildings"]:
			if str(bb["kind"]) == Defs.TIANGONG_KIND:
				bb["crafting"] = false
				bb["progress_ticks"] = 0
				bb["bonus_units"] = 12
		_check(not SimWorld.new().restore_from_save_dict(bad), "未开炉设施带余量拒绝")
	bad = saved.duplicate(true)
	bad["disciples"][0].erase("stationed_at_origin")
	_check(not SimWorld.new().restore_from_save_dict(bad), "schema5弟子缺驻派字段拒绝")
	bad = saved.duplicate(true)
	bad["disciples"][0]["stationed_at_origin"] = [A.x, A.y, 0]
	_check(not SimWorld.new().restore_from_save_dict(bad), "驻派坐标长度非法拒绝")
	bad = saved.duplicate(true)
	bad["disciples"][1]["stationed_at_origin"] = null
	_check(not SimWorld.new().restore_from_save_dict(bad), "弟子声称筑基驻派但未记录位置拒绝")
	bad = saved.duplicate(true)
	bad["disciples"][0]["phase"] = "idle"
	_check(not SimWorld.new().restore_from_save_dict(bad), "驻派设施仍占人但弟子改称空闲拒绝")
	bad = saved.duplicate(true)
	bad["disciples"][0]["stationed_at_origin"] = [D.x, D.y]
	_check(not SimWorld.new().restore_from_save_dict(bad), "弟子与设施的互指被错配时拒绝")
	bad = saved.duplicate(true)
	for bb in bad["buildings"]:
		if str(bb["kind"]) == Defs.TIANGONG_KIND:
			bb["occupant"] = 1
	_check(not SimWorld.new().restore_from_save_dict(bad), "设施占用人与驻派弟子不匹配拒绝")
	# 以下测试旧档兼容：在复制档中移除全部新字段并降schema4
	var legacy: Dictionary = saved.duplicate(true)
	legacy["schema"] = 4
	legacy["creation_caskets"] = int(saved["storage_ring"].get(Defs.CASKET_OUTPUT, 0))
	for key in ["gardens_built", "caskets_crafted", "station_assigned"]:
		legacy["stats"].erase(key)
	for bb in legacy["buildings"]:
		bb.erase("bonus_units")
	for bb in legacy["belts"]:
		bb.erase("bonus_units")
	for dd in legacy["disciples"]:
		dd.erase("stationed_at_origin")
	# 上面仍是 schema4 不得含新设施；构造纯旧版世界做真实迁移
	_check(not SimWorld.new().restore_from_save_dict(legacy), "schema4旧档夹带三座新设施继续拒绝")
	_fresh()
	_unlock()
	_tick(12)
	var old_save: Dictionary = _w.to_save_dict()
	old_save["schema"] = 4
	old_save["creation_caskets"] = _w.casket_count()
	old_save.erase("pending_wendao_refund")
	old_save["wendao"]["guaranteed_root"] = ""
	for key in ["gardens_built", "caskets_crafted", "station_assigned"]:
		old_save["stats"].erase(key)
	for bb in old_save["buildings"]:
		bb.erase("bonus_units")
	for bb in old_save["belts"]:
		bb.erase("bonus_units")
	for dd in old_save["disciples"]:
		dd.erase("stationed_at_origin")
	var migrated = SimWorld.new()
	_check(migrated.restore_from_save_dict(old_save), "无新字段的v4问道存档仍成功读入")
	_check(migrated.wuxing_unlocked() and migrated.stats["caskets_crafted"] == 0 and migrated.stats["gardens_built"] == 0 and migrated.stats["station_assigned"] == 0, "旧档已建问道台即自动解锁司职，新统计从零开始")
	_check(migrated.disciples[0].stationed_at == null and migrated.disciples[0].phase == "idle" and migrated.disciples[0].spirit_root == "wood", "迁移保留两徒原灵根，不凭空驻派或改身份")
	_check(migrated.belt_bonus_percent() == 0 and migrated.root_qi_percent("wood") == 5, "旧档无水源仍零水运，木气运可立即生效")
	_check(migrated.can_build(Defs.TIANGONG_KIND) and migrated.place_building(Defs.QINGYA_PLOT_KIND, A) != null and migrated.stats["gardens_built"] == 1, "迁移后可实际落建新设施")
	var upgraded: Dictionary = migrated.to_save_dict()
	_check(int(upgraded["schema"]) == SimWorld.SAVE_SCHEMA and upgraded["stats"]["gardens_built"] == 1 and upgraded["buildings"].back().has("bonus_units") and upgraded.has("storage_ring"), "再存升当前schema并带齐新字段与空储物戒")


func _garden_produced_events(target) -> int:
	var count: int = 0
	for ev in _w.events:
		if str(ev.get("type", "")) == "produced" and ev.get("building", null) == target:
			count += 1
	return count


func _canonical_save(data: Dictionary) -> Dictionary:
	var copy: Dictionary = data.duplicate(true)
	for b in copy.get("buildings", []):
		for field in ["input_buf", "output_buf"]:
			var kept: Dictionary = {}
			for item in b.get(field, {}).keys():
				if int(b[field][item]) != 0:
					kept[item] = int(b[field][item])
			if b.has(field):
				b[field] = kept
	return copy


func run_all(_tree: SceneTree = null) -> int:
	passed = 0
	failed = 0
	print("--- 五行司职、天工制匣与灵圃 ---")
	var tests: Array = [
		_test_unlock_and_definitions, _test_root_qi_and_dual_facility, _test_station_work_values,
		_test_station_rules, _test_station_does_not_cultivate, _test_neutral_danlu_and_facility_caps,
		_test_danlu_fire_and_station_speeds, _test_tiangong_crafting_and_offering, _test_tiangong_dual_element_speed,
		_test_garden_neutral_and_boost, _test_garden_buffer_backpressure_and_wild_exclusion,
		_test_wuxing_guides_tail, _test_rich_schema5_roundtrip_and_rejections,
	]
	for fn in tests:
		fn.call()
	return failed

func _set_caskets(w, amount: int) -> void:
	if amount > 0:
		w.storage_ring.items[Defs.CASKET_OUTPUT] = amount
	else:
		w.storage_ring.items.erase(Defs.CASKET_OUTPUT)
