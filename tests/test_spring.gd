extends RefCounted
## 0.37 灵泉：未醒吸石、醒后四天一份灵液、缓冲与邻渠外运，以及存档和旧醒档的兼容边界。

const SimWorld := preload("res://scripts/sim/sim_world.gd")
const Defs := preload("res://scripts/sim/game_defs.gd")

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func run_all(_tree: SceneTree) -> int:
	_test_definition_and_hidden()
	_test_forty_ticks_and_pause()
	_test_inbound_and_flow()
	_test_spring_feed_furnace()
	_test_save_and_old_awake()
	_test_schema_validation()
	return failed


func _json(raw: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(raw))


func _awake_world() -> RefCounted:
	var w = SimWorld.new()
	w._expand_realm_fog_to_rank(1)
	w.vein_awake = true
	return w


func _spring_raw(raw: Dictionary) -> Dictionary:
	for entry in raw["buildings"]:
		if str(entry["kind"]) == "quanyan":
			return entry
	return {}


func _carried(w) -> int:
	var count: int = 0
	for tile in w.belts.keys():
		if str(w.belts[tile].item) == "lingye":
			count += 1
	return count


func _test_definition_and_hidden() -> void:
	_check(is_equal_approx(float(Defs.VEIN_PERIOD_DAYS), 4.0) and Defs.days_to_ticks(float(Defs.VEIN_PERIOD_DAYS)) == 40, "灵泉产液周期为四天即四十刻")
	_check(str(Defs.BUILDING_KINDS["quanyan"]["output"]) == "lingye" and Defs.OUTPUT_BUFFER_CAP == 4, "灵泉产物为灵液，沿用四份缓冲上限")
	var w = SimWorld.new()
	var vein = w.building_at(Defs.VEIN_ORIGIN)
	_check(vein != null and str(vein.kind) == "quanyan" and w.SPRING_SCHEMA == 13 and w.SAVE_SCHEMA == 15 and w.REALM_FOG_SCHEMA == 11, "新局保留泉眼固定地标，当前存档升至十五版而整图雾版本独立")
	_check(int(vein.output_buf.get("lingye", -1)) == 0 and int(vein.total_produced.get("lingye", -1)) == 0 and vein.progress_ticks == 0, "未醒泉眼有零值灵液缓冲和累计产出，不从炼液配方挪用")
	_check(w.is_building_locked(vein) and not w.is_building_revealed(vein) and w.building_bonus_percent(vein) == 0, "开局泉眼仍在雾下且不享受五行加速")
	for _i in 100:
		w.step_tick()
	_check(not w.vein_awake and vein.progress_ticks == 0 and int(vein.output_buf["lingye"]) == 0 and int(vein.total_produced["lingye"]) == 0 and int(w.stats.get("lingye", 0)) == 0 and w.storage_ring.count("lingye") == 0, "未醒且不可见的泉眼不自行计时、不产液、不直接入戒")

	var hidden = SimWorld.new()
	hidden.vein_awake = true
	var hv = hidden.building_at(Defs.VEIN_ORIGIN)
	for _i in 90:
		hidden.step_tick()
	_check(not hidden.is_building_revealed(hv) and hv.progress_ticks == 0 and int(hv.output_buf["lingye"]) == 0 and int(hv.total_produced["lingye"]) == 0 and int(hidden.stats.get("lingye", 0)) == 0, "已醒但在雾下时不积灵液进度或产出，也不补记离线收成")


func _test_forty_ticks_and_pause() -> void:
	var w = _awake_world()
	var vein = w.building_at(Defs.VEIN_ORIGIN)
	w.drain_events()
	for _i in 39:
		w.step_tick()
	_check(vein.progress_ticks == 39 and int(vein.output_buf["lingye"]) == 0 and int(vein.total_produced["lingye"]) == 0 and int(w.stats.get("lingye", 0)) == 0, "唤醒后第三十九刻尚未凝成第一份灵液")
	w.step_tick()
	_check(vein.progress_ticks == 0 and int(vein.output_buf["lingye"]) == 1 and int(vein.total_produced["lingye"]) == 1 and int(w.stats["lingye"]) == 1, "第四十刻恰好凝成一份灵液并计产出与累计统计")
	var produced_one: int = 0
	for ev in w.events:
		if str(ev.get("type", "")) == "produced" and str(ev.get("item", "")) == "lingye" and int(ev.get("amount", 0)) == 1 and ev.get("building") == vein and ev.get("origin") == Defs.VEIN_ORIGIN:
			produced_one += 1
	_check(produced_one == 1 and w.storage_ring.count("lingye") == 0, "产液只发一次真实产出事件；无外渠时留泉内，不暗送入戒")
	w.drain_events()
	for _i in 120:
		w.step_tick()
	_check(int(vein.output_buf["lingye"]) == 4 and int(vein.total_produced["lingye"]) == 4 and int(w.stats["lingye"]) == 4 and vein.progress_ticks == 0, "四轮共一百六十刻积满四份，最后一份仍计累计产出并重置新一轮进度")
	var full_events: int = 0
	for ev in w.events:
		if str(ev.get("type", "")) == "produced" and str(ev.get("item", "")) == "lingye":
			full_events += 1
	_check(full_events == 3, "从一份到四份只再发三次产出事件，没有额外注水")
	w.drain_events()
	for _i in 100:
		w.step_tick()
	var paused_spring_events: int = 0
	for ev in w.events:
		if str(ev.get("type", "")) == "produced" and str(ev.get("item", "")) == "lingye":
			paused_spring_events += 1
	_check(int(vein.output_buf["lingye"]) == 4 and int(vein.total_produced["lingye"]) == 4 and vein.progress_ticks == 40 and int(w.stats["lingye"]) == 4 and paused_spring_events == 0 and w.storage_ring.count("lingye") == 0, "四份满缓冲时停在满进度，不超上限、不增统计也不发灵液产出事件")


func _test_inbound_and_flow() -> void:
	var w = _awake_world()
	var vein = w.building_at(Defs.VEIN_ORIGIN)
	var east := Vector2i(49, 29)
	var west := Vector2i(46, 29)
	for _i in 200:
		w.step_tick()
	_check(w.outflow_belt_count(vein) == 0 and int(vein.output_buf["lingye"]) == 4 and vein.progress_ticks == 40, "尚无渠道时外送渠道数为零，四份灵液完整留在泉内且满进度停等")
	_check(w.place_belt(east, Vector2i.LEFT) and w.place_belt(west, Vector2i.RIGHT) and w.outflow_belt_count(vein) == 0, "东侧朝西、西侧朝东的入向灵渠都不算外送口")
	for _i in 10:
		w.step_tick()
	_check(str(w.belts[east].item) == "" and str(w.belts[west].item) == "" and int(vein.output_buf["lingye"]) == 4 and vein.progress_ticks == 40, "只有入向灵渠时满缓冲不会反向吐进料，产物仍保留")
	_check(w.place_belt(east, Vector2i.RIGHT) and w.outflow_belt_count(vein) == 1, "把东侧邻渠改成向外后只计这一条外送口")
	w.step_tick()
	_check(str(w.belts[east].item) == "lingye" and int(vein.output_buf["lingye"]) == 3 and int(vein.total_produced["lingye"]) == 4 and w.storage_ring.count("lingye") == 0, "满缓冲腾出外渠后先外送一份，累计已产量不变仍不直接入戒")
	w.step_tick()
	_check(int(vein.output_buf["lingye"]) == 4 and int(vein.total_produced["lingye"]) == 5 and vein.progress_ticks == 0 and int(w.stats["lingye"]) == 5, "有可外送方向且缓冲未满时，积压的满进度可继续凝成下一份并重计一轮")
	var second := Vector2i(50, 29)
	var third := Vector2i(51, 29)
	_check(w.place_belt(second, Vector2i.RIGHT) and w.place_belt(third, Vector2i.RIGHT), "向东续铺两截真实灵渠形成外运链")
	for _i in 28:
		w.step_tick()
	_check(int(vein.output_buf["lingye"]) == 2 and _carried(w) == 3 and int(vein.output_buf["lingye"]) + _carried(w) == int(vein.total_produced["lingye"]) and int(vein.total_produced["lingye"]) == 5, "三格外运链上在途三份、泉内余二份，产出只分布在泉内缓冲与灵渠中，没有丢失或凭空增多")
	_check(int(w.stats["lingye"]) == int(vein.total_produced["lingye"]) and w.storage_ring.count("lingye") == 0 and str(w.belts[west].item) == "", "灵液沿外渠在途仍未直接入戒，朝内邻渠始终不接收产物")
	_check(int(vein.output_buf["lingye"]) < 4 and int(vein.progress_ticks) >= 0 and int(vein.progress_ticks) <= 40, "有通畅外运时泉内缓冲不再长期顶满，进度保持在合法一个周期内")


func _test_spring_feed_furnace() -> void:
	var w = _awake_world()
	var vein = w.building_at(Defs.VEIN_ORIGIN)
	var furnace = w.place_building("danlu", Vector2i(50, 29))
	_check(furnace != null and w.casket_count() == 5 and w.set_danlu_recipe(furnace, "juqi_dan"), "泉眼东侧真实放置丹炉并选择聚气丹方，预留真实炉前缓冲")
	var product_in := Vector2i(49, 29)
	var herb_in := Vector2i(49, 30)
	_check(w.place_belt(product_in, Vector2i.RIGHT) and w.place_belt(herb_in, Vector2i.RIGHT) and w.outflow_belt_count(vein) == 2, "东邻与东南邻的灵渠都通向丹炉；后者可供药材，且两渠都可接泉眼灵液")
	w.belts[herb_in].item = "qingya_cao"
	w.step_tick()
	_check(str(w.belts[herb_in].item) == "" and int(furnace.input_buf.get("qingya_cao", 0)) == 1 and furnace.input_buf.get("lingye", 0) == 0 and not furnace.crafting, "丹炉先收下邻渠青芽草；灵液尚在凝成，不提前开炉也不消耗灵草")
	for _i in 39:
		w.step_tick()
	_check(furnace.crafting and str(furnace.active_recipe_id) == "juqi_dan" and int(furnace.input_buf.get("lingye", 0)) == 0 and int(furnace.input_buf.get("qingya_cao", 0)) == 0 and int(w.stats["lingye"]) == 1, "泉眼第四十刻把首份灵液推入真实外渠，丹炉拉取后与邻渠青芽草一起投入聚气丹制作")
	_check(_carried(w) == 0 and int(vein.output_buf["lingye"]) == 0 and w.storage_ring.count("lingye") == 0 and int(vein.total_produced["lingye"]) == 1, "首份灵液完整经渠到炉内加工，未进戒指也未退回泉眼")
	for _i in 59:
		w.step_tick()
	var made: int = int(furnace.total_produced.get("juqi_dan", 0))
	_check(made == 1 and int(furnace.output_buf.get("juqi_dan", 0)) == 1 and not furnace.crafting and int(w.stats.get("juqi_dan", 0)) == 1, "用泉眼实际产出的灵液真实炼成一枚聚气丹并计入原有丹药统计")
	var waiting_lingye: int = int(furnace.input_buf.get("lingye", 0))
	_check(int(vein.total_produced["lingye"]) == 2 and waiting_lingye == 1 and made == 1 and _carried(w) == 0 and int(vein.output_buf["lingye"]) == 0, "第一份灵液炼成聚气丹后，第二份已由外渠送入同一丹炉的炉前缓冲，未直接入戒或丢失")


func _test_save_and_old_awake() -> void:
	var w = _awake_world()
	var vein = w.building_at(Defs.VEIN_ORIGIN)
	for _i in 80:
		w.step_tick()
	for _i in 17:
		w.step_tick()
	_check(int(vein.output_buf["lingye"]) == 2 and int(vein.total_produced["lingye"]) == 2 and vein.progress_ticks == 17 and int(w.stats["lingye"]) == 2, "存读前处于第二轮后的未满进度：缓冲二、累计二、当前进度十七")
	var raw: Dictionary = _json(w.to_save_dict())
	_check(int(raw["schema"]) == w.SAVE_SCHEMA and typeof(raw["vein_awake"]) == TYPE_BOOL and bool(raw["vein_awake"]), "存档使用十五版并保存醒泉状态")
	_check(raw.has("vein_wake_ticks") and _spring_raw(raw).has("output_buf") and _spring_raw(raw)["output_buf"].has("lingye") and _spring_raw(raw)["total_produced"].has("lingye"), "存读写入灵泉的独立生产进度、缓冲与累计产出")
	var r = SimWorld.new()
	_check(r.restore_from_save_dict(_json(raw)), "十五版醒泉半轮存档经真实 JSON 往返可恢复")
	var rv = r.building_at(Defs.VEIN_ORIGIN)
	_check(r.vein_awake and r.is_building_revealed(rv) and rv.progress_ticks == 17 and int(rv.output_buf["lingye"]) == 2 and int(rv.total_produced["lingye"]) == 2 and int(r.stats["lingye"]) == 2, "读回后醒泉身份、进度、缓冲、累计与统计逐项保持")
	for _i in 22:
		r.step_tick()
	_check(rv.progress_ticks == 39 and int(rv.output_buf["lingye"]) == 2 and int(rv.total_produced["lingye"]) == 2, "读档后继续原进度，不重算上一轮也不提前发下一份")
	r.step_tick()
	_check(rv.progress_ticks == 0 and int(rv.output_buf["lingye"]) == 3 and int(rv.total_produced["lingye"]) == 3 and int(r.stats["lingye"]) == 3, "读回再走满二十三刻恰好补齐一轮，多发第三份")

	var old_raw: Dictionary = _json(raw)
	old_raw["schema"] = 12
	old_raw["vein_wake_ticks"] = 50
	var old_quanyan: Dictionary = _spring_raw(old_raw)
	old_quanyan["progress_ticks"] = 0
	old_quanyan["output_buf"] = {}
	old_quanyan["total_produced"] = {}
	var old = SimWorld.new()
	_check(old.restore_from_save_dict(old_raw), "旧十二版已醒档没有灵泉的产出进度字段，仍可恢复")
	var ov = old.building_at(Defs.VEIN_ORIGIN)
	_check(old.vein_awake and ov.progress_ticks == 0 and int(ov.output_buf.get("lingye", -1)) == 0 and int(ov.total_produced.get("lingye", -1)) == 0, "旧醒档按零进度零缓冲接入，不要求补写新字段")
	var old_base: int = int(old.stats["lingye"])
	old.step_tick()
	_check(old.vein_awake and ov.progress_ticks == 1 and int(ov.output_buf["lingye"]) == 0 and int(old.stats["lingye"]) == old_base, "旧醒档第一刻只从零计第一刻，不立即补发也不沿用旧醒演出计时")
	for _i in 38:
		old.step_tick()
	_check(ov.progress_ticks == 39 and int(ov.output_buf["lingye"]) == 0, "旧醒档第三十九刻仍在正常凝成")
	old.step_tick()
	_check(ov.progress_ticks == 0 and int(ov.output_buf["lingye"]) == 1 and int(ov.total_produced["lingye"]) == 1 and int(old.stats["lingye"]) == old_base + 1, "旧醒档第四十刻恰好得到一份新产灵液，不补发不加速")

	var old_sleep_raw: Dictionary = _json(SimWorld.new().to_save_dict())
	old_sleep_raw["schema"] = 12
	var osq: Dictionary = _spring_raw(old_sleep_raw)
	osq["progress_ticks"] = 0
	osq["output_buf"] = {}
	osq["total_produced"] = {}
	var old_sleep = SimWorld.new()
	_check(old_sleep.restore_from_save_dict(old_sleep_raw) and not old_sleep.vein_awake and int(old_sleep.building_at(Defs.VEIN_ORIGIN).output_buf.get("lingye", -1)) == 0, "旧十二版未醒档仍按沉睡灵泉恢复，不凭空唤醒或赠灵液")


func _reject_building(base: Dictionary, key: String, value) -> bool:
	var raw: Dictionary = _json(base)
	_spring_raw(raw)[key] = value
	return not SimWorld.new().restore_from_save_dict(raw)


func _reject_top(base: Dictionary, key: String, value) -> bool:
	var raw: Dictionary = _json(base)
	raw[key] = value
	return not SimWorld.new().restore_from_save_dict(raw)


func _test_schema_validation() -> void:
	var w = _awake_world()
	for _i in 45:
		w.step_tick()
	var base: Dictionary = _json(w.to_save_dict())
	_check(SimWorld.new().restore_from_save_dict(_json(base)), "校验用基线：醒后四十五刻，进度五、缓冲一、累计一，可正常恢复")
	for bad in [-1, 41, 1.5, 5.2, true, "5", null, []]:
		_check(_reject_building(base, "progress_ticks", bad), "拒绝灵泉非法进度 %s（仅允许零至四十的整数）" % str(bad))
	var missing_progress: Dictionary = _json(base)
	_spring_raw(missing_progress).erase("progress_ticks")
	_check(not SimWorld.new().restore_from_save_dict(missing_progress), "当前版灵泉缺少进度字段拒绝")
	for bad in [-1, 5, 1.5, true, "1", null, []]:
		_check(_reject_building(base, "output_buf", bad), "拒绝灵泉非字典缓冲 %s" % str(bad))
		_check(_reject_building(base, "total_produced", bad), "拒绝灵泉非字典累计产出 %s" % str(bad))
	for bad in [-1, 5, 1.5, true, "1", null]:
		_check(_reject_building(base, "output_buf", {"lingye": bad}), "拒绝灵泉缓冲值 %s（上限四且必须整数）" % str(bad))
	for bad in [-1, 1.5, true, "1", null]:
		_check(_reject_building(base, "total_produced", {"lingye": bad}), "拒绝灵泉累计产出值 %s" % str(bad))
	for bad in [{}, {"qi": 0}, {"lingye": 0, "lingye_extra": 0}]:
		_check(_reject_building(base, "output_buf", bad), "灵泉缓冲只准有灵液这一种产物键：%s" % str(bad.keys()))
		_check(_reject_building(base, "total_produced", bad), "灵泉累计产出只准有灵液这一种产物键：%s" % str(bad.keys()))
	for bad in [{"lingye": 0}, {"lingye": 1.5}, {"lingye": true}, {"lingye": "1"}, {"lingye": null}]:
		_check(_reject_building(base, "total_produced", bad), "拒绝灵泉非法累计产出 %s" % str(bad))
	_check(_reject_building(base, "total_produced", {"lingye": 0}) and _reject_building(base, "output_buf", {"lingye": 0, "qi": 0}) and _reject_building(base, "total_produced", {"lingye": 2, "qi": 0}), "累计产出不得小于仍在缓冲的数量，缓冲及累计不得夹带其他物品")
	_check(_reject_building(base, "bonus_units", 1) and _reject_building(base, "bonus_units", -1) and _reject_building(base, "bonus_units", 0.5) and _reject_building(base, "bonus_units", "0") and not _reject_building(base, "bonus_units", 0), "灵泉不享受灵眼或炼炉五行加成，非零或非数字加成拒绝，零合法")
	for bad in [true, 1, "false", null]:
		_check(_reject_building(base, "crafting", bad), "灵泉不是炼制机器，拒绝 crafting=%s" % str(bad))
	for key in ["input_buf", "output_buf", "total_produced"]:
		_check(not SimWorld.new().restore_from_save_dict(_without_key(base, key)), "灵泉缺必需输入、缓冲或累计字段拒绝：%s" % key)
	_check(_reject_building(base, "input_buf", {"lingshi": 1}) and _reject_building(base, "input_buf", {"lingye": 0}) and not _reject_building(base, "input_buf", {}), "灵泉不设输入槽；只有空输入字典合法")
	for key in ["recipe_id", "active_recipe_id"]:
		for bad in ["juqi_dan", "lingye", 1, null]:
			_check(_reject_building(base, key, bad), "灵泉不接受机器配方字段 %s=%s" % [key, str(bad)])
	for bad in [0, 1, "true", null, []]:
		_check(_reject_top(base, "vein_awake", bad), "当前版 vein_awake 必须是布尔，拒绝 %s" % str(bad))
	for bad in [-1, 21, 1.5, "20", true, null, []]:
		_check(_reject_top(base, "vein_progress", bad), "当前版 vein_progress 只允许零至二十的整数，拒绝 %s" % str(bad))
	for bad in [-1, 51, 1.5, "50", true, null, []]:
		_check(_reject_top(base, "vein_wake_ticks", bad), "当前版 vein_wake_ticks 只允许零至二十五的整数，拒绝 %s" % str(bad))

	var sleep_raw: Dictionary = _json(SimWorld.new().to_save_dict())
	_check(SimWorld.new().restore_from_save_dict(_json(sleep_raw)), "当前版未醒基线存档可正常恢复")
	for key in ["progress_ticks", "output_buf", "total_produced"]:
		for bad in ([1] if key == "progress_ticks" else [{"lingye": 1}]):
			_check(_reject_building(sleep_raw, key, bad), "未醒灵泉不得预先存有成长或缓冲：%s=%s" % [key, str(bad)])
	var wrong_schema: Dictionary = _json(base)
	wrong_schema["schema"] = SimWorld.SAVE_SCHEMA + 1
	_check(not SimWorld.new().restore_from_save_dict(wrong_schema), "尚未存在的高于十五版伪档拒绝，不向前兼容猜测")


func _without_key(base: Dictionary, key: String) -> Dictionary:
	var raw: Dictionary = _json(base)
	_spring_raw(raw).erase(key)
	return raw
