extends RefCounted
## 问道台自动结缘的持久化边界：九版字段、旧档退款、满戒暂存与再次迁移不复制资产。

const Defs := preload("res://scripts/sim/game_defs.gd")
const SimWorld := preload("res://scripts/sim/sim_world.gd")
const SITE := Vector2i(28, 24)
const FEED := Vector2i(28, 26)

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func run_all(tree: SceneTree = null) -> int:
	passed = 0
	failed = 0
	print("--- 问道台自动结缘：存档与迁移 ---")
	_test_schema9_roundtrip()
	_test_schema9_strict_fields()
	_test_legacy_preserves_rng_and_refunds()
	_test_full_ring_keeps_refund_pending()
	_test_legacy_wendao_field_validation()
	return failed


func _new_active(feed: int = 3, wait: int = 10):
	var w = SimWorld.new()
	w.sect_first_breakthrough_done = true
	w._unlock_m3_fields()
	for i in 2:
		var d = w.disciples[i]
		d.realm_tier = 1
		d.realm = "zhuji"
		d.cultivation = 0
	w.stats["second_breakthroughs"] = 1
	w.place_building(Defs.WENDAO_KIND, SITE)
	if feed > 0:
		w.place_belt(FEED, Vector2i.UP)
		for i in feed:
			w.belts[FEED].item = "lingshi"
			w.belts[FEED].steps = 2
			w.step_tick()
	if wait > 0:
		for i in wait:
			w.step_tick()
	return w


func _json_roundtrip(raw: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(raw))


func _typed_candidate(legacy: Dictionary) -> Dictionary:
	var raw: Dictionary = legacy["candidate"]
	return {
		"profile_id": str(raw["profile_id"]),
		"realm_tier": int(raw["realm_tier"]),
		"spirit_root": str(raw["spirit_root"]),
		"cultivation": int(raw["cultivation"]),
	}


func _fill_unified_ring(w, casket_amount: int = 100) -> void:
	var ids: Array = Defs.ITEMS.keys()
	w.storage_ring.clear()
	for i in ids.size():
		w.storage_ring.items[str(ids[i])] = 300 if i < 2 else 200
	w.storage_ring.items[Defs.CASKET_OUTPUT] = casket_amount


func _fill_regular_full(w) -> void:
	var ids: Array = Defs.ITEMS.keys()
	w.storage_ring.clear()
	for i in ids.size():
		w.storage_ring.items[str(ids[i])] = 300 if i < 3 else 200


func _legacy_raw(schema: int, guarantee: String, full_ring: bool = false) -> Dictionary:
	var w = _new_active()
	if full_ring:
		if schema >= SimWorld.CASKET_RING_SCHEMA:
			_fill_unified_ring(w)
		else:
			_fill_regular_full(w)
	var raw: Dictionary = _json_roundtrip(w.to_save_dict())
	raw["schema"] = schema
	raw.erase("pending_wendao_refund")
	raw["wendao"]["guaranteed_root"] = guarantee
	if schema < SimWorld.CASKET_RING_SCHEMA:
		raw["creation_caskets"] = 12
		raw.erase("pending_caskets")
		raw.erase("ring_overcap")
		raw["storage_ring"].erase(Defs.CASKET_OUTPUT)
	return raw


func _test_schema9_roundtrip() -> void:
	var w = _new_active()
	_check(SimWorld.SAVE_SCHEMA == 14 and SimWorld.BELT_SHAPES_SCHEMA == 14 and SimWorld.SPRING_SCHEMA == 13 and SimWorld.REALM_FOG_SCHEMA == 11 and SimWorld.TRANSPLANT_SCHEMA == 12 and SimWorld.AUTO_RECRUIT_SCHEMA == 9, "当前存档已升到十四版，自动结缘字段沿用九版契约")
	var raw: Dictionary = _json_roundtrip(w.to_save_dict())
	_check(int(raw["schema"]) == 14 and raw.has("pending_wendao_refund") and int(raw["pending_wendao_refund"]) == 0, "新档明确保存待入戒的问道退款数，正常为零")
	var fog: Variant = raw.get("realm_fog_revealed")
	_check(fog is Array and fog.size() == 4 and [int(fog[0]), int(fog[1]), int(fog[2]), int(fog[3])] == [12, 8, 40, 32] and not raw.has("sealed_fields"),
		"十一版新档保存顶层境界雾矩形且不再写三处封存字段")
	_check(raw["wendao"].has("cycle_started") and raw["wendao"].has("phase_ticks") and raw["wendao"].has("candidate") and raw["wendao"].has("stones") and raw["wendao"].has("rng_state"), "九版保留周期、候补、台内灵石与RNG状态")
	_check(not raw["wendao"].has("guaranteed_root") and not raw.has("creation_caskets"), "新档不写旧保底或独立匣库")
	var loaded = SimWorld.new()
	_check(loaded.restore_from_save_dict(raw), "活动中等候供奉的问道台存档可读取")
	_check(loaded.wendao_phase_ticks == 13 and loaded.wendao_stones == 3 and loaded.wendao_candidate == w.wendao_candidate and loaded.wendao_rng_state == w.wendao_rng_state and loaded.wendao_cycle_started, "读回时周期十三刻、三枚寄存、实名候补与RNG逐项一致")
	_check(int(loaded.storage_ring.count("lingshi")) == 0 and loaded.pending_wendao_refund == 0 and loaded.disciples.size() == 2 and loaded.wendao_auto_status() == "needs_stones", "新档往返不会凭已有三枚或戒内库存自动招人")
	loaded.events.clear()
	loaded.place_belt(FEED, Vector2i.UP)
	loaded.belts[FEED].item = "lingshi"
	loaded.belts[FEED].steps = 2
	loaded.step_tick()
	_check(loaded.disciples.size() == 3 and loaded.wendao_stones == 0 and loaded.wendao_phase_ticks == 0 and loaded.wendao_candidate.is_empty(), "读回后下一枚实体灵石到账即延续原候补自动结缘并重置周期")
	var joined = loaded.disciples[2]
	_check(joined.recruited and joined.profile_id == str(w.wendao_candidate["profile_id"]) and joined.spirit_root == str(w.wendao_candidate["spirit_root"]) and joined.cultivation == int(w.wendao_candidate["cultivation"]) and int(loaded.stats["wendao_recruited"]) == 1, "自动入册保存实际身份与修为，不出现重复结算")
	var saved_after = _json_roundtrip(loaded.to_save_dict())
	var again = SimWorld.new()
	_check(again.restore_from_save_dict(saved_after) and again.disciples.size() == 3 and again.disciples[2].profile_id == joined.profile_id and again.disciples[2].cultivation == joined.cultivation and again.stats["wendao_recruited"] == 1, "招入的第三人及修为随新档完整保存重读，不双扣或重复招人")
	# 空窗已备四枚同样往返，不误转成开台时扣款。
	var funded = _new_active(4, 0)
	for i in 4:
		funded.belts[FEED].item = "lingshi"
		funded.belts[FEED].steps = 2
		funded.step_tick()
	for i in 4:
		funded.step_tick()
	_check(funded.wendao_stones == 4 and funded.wendao_candidate.is_empty() and funded.wendao_auto_status() == "awaiting_candidate", "夹具：炼气有余而候补已用，四枚实际寄存等下次问灵")
	var funded_raw: Dictionary = _json_roundtrip(funded.to_save_dict())
	var funded_back = SimWorld.new()
	_check(funded_back.restore_from_save_dict(funded_raw) and funded_back.wendao_stones == 4 and funded_back.wendao_candidate.is_empty() and funded_back.wendao_phase_ticks == funded.wendao_phase_ticks and funded_back.wendao_rng_state == funded.wendao_rng_state and funded_back.disciples.size() == 3, "满四石等新候补的状态读回原样，不即时付款")
	funded_back.step_tick()
	_check(funded_back.disciples.size() == 3 and funded_back.wendao_stones == 4 and funded_back.wendao_auto_status() == "awaiting_candidate", "读档后照常等下一问灵刻，不凭存档动作招人")


func _test_schema9_strict_fields() -> void:
	var w = SimWorld.new()
	var base: Dictionary = _json_roundtrip(w.to_save_dict())
	for bad in [-1, 2, 1.5, "1", true, null]:
		var raw: Dictionary = base.duplicate(true)
		raw["pending_wendao_refund"] = bad
		_check(not SimWorld.new().restore_from_save_dict(raw), "九版待入戒退款只接受零或一的整数，拒绝 " + str(bad))
	var missing: Dictionary = base.duplicate(true)
	missing.erase("pending_wendao_refund")
	_check(not SimWorld.new().restore_from_save_dict(missing), "九版缺少待入戒退款字段被拒绝")
	var old_guarantee: Dictionary = base.duplicate(true)
	old_guarantee["wendao"]["guaranteed_root"] = ""
	_check(not SimWorld.new().restore_from_save_dict(old_guarantee), "九版不能夹带已取消的旧保底字段，空字符串也不接受")
	old_guarantee["wendao"]["guaranteed_root"] = "fire"
	_check(not SimWorld.new().restore_from_save_dict(old_guarantee), "九版夹带未兑现保底会被拒绝，不静默丢失")
	var bad_cand: Dictionary = base.duplicate(true)
	bad_cand["wendao"]["candidate"] = {"profile_id": "outsider", "spirit_root": "fire", "realm_tier": 0, "cultivation": 3}
	_check(not SimWorld.new().restore_from_save_dict(bad_cand), "新档未知身份候选被拒绝")
	bad_cand["wendao"]["candidate"] = {"profile_id": str(Defs.RECRUIT_NAMES[0]["id"]), "spirit_root": "fire", "realm_tier": 0, "cultivation": 31}
	_check(not SimWorld.new().restore_from_save_dict(bad_cand), "新档候选修为超出炼气零到三十范围被拒绝")
	bad_cand["wendao"]["candidate"] = {"profile_id": str(Defs.RECRUIT_NAMES[0]["id"]), "spirit_root": "zixia", "realm_tier": 0, "cultivation": 30}
	_check(not SimWorld.new().restore_from_save_dict(bad_cand), "新档候选只能带五根之一，不接受伪灵根")


func _test_legacy_preserves_rng_and_refunds() -> void:
	var baseline = _new_active()
	for schema in range(SimWorld.WUXING_LEGACY_SCHEMA, SimWorld.AUTO_RECRUIT_SCHEMA):
		for guarantee in ["", "fire"]:
			var raw: Dictionary = _legacy_raw(schema, guarantee)
			var legacy: Dictionary = raw["wendao"]
			var mig = SimWorld.new()
			var ok: bool = mig.restore_from_save_dict(raw)
			_check(ok, "旧%d版有/无未兑现保底均能迁移（%s）" % [schema, guarantee])
			if not ok:
				continue
			_check(mig.wendao_cycle_started and mig.wendao_phase_ticks == 13 and mig.wendao_candidate == _typed_candidate(legacy) and mig.wendao_rng_state == int(legacy["rng_state"]), "旧%d版保留台周期、实名候选和随机序列（%s）" % [schema, guarantee])
			_check(mig.wendao_stones == 3 and int(mig.stats["wendao_stones_received"]) == 3 and mig.disciples.size() == 2 and mig.wendao_candidate_name() == Defs.recruit_name(str(_typed_candidate(legacy)["profile_id"])), "旧%d版保留台内三枚已收供奉、统计和名册（%s）" % [schema, guarantee])
			_check(mig.casket_count() == (5 if schema >= SimWorld.CASKET_RING_SCHEMA else 12) and mig.pending_caskets == 0, "旧%d版营造匣与待入账在迁移中保持正确（%s）" % [schema, guarantee])
			var refund: int = 1 if guarantee != "" else 0
			_check(mig.pending_wendao_refund == 0 and int(mig.storage_ring.count("lingshi")) == refund, "旧%d版未用保底%s以一枚真实灵石退入戒" % [schema, "退还" if refund == 1 else "不存在，零退"])
			var deposited: Array = mig.events.filter(func(ev): return str(ev.get("type", "")) == "wendao_refund_deposited")
			_check(deposited.size() == refund and int(mig.stats.get("wendao_refunded", 0)) == 0, "旧%d版有格时只发出一次实际入戒回执，不凭事件重复计钱（%s）" % [schema, guarantee])
			var upgraded: Dictionary = _json_roundtrip(mig.to_save_dict())
			_check(int(upgraded["schema"]) == 14 and int(upgraded["pending_wendao_refund"]) == 0 and not upgraded["wendao"].has("guaranteed_root") and not upgraded.has("creation_caskets")
				and upgraded.has("realm_fog_revealed") and not upgraded.has("sealed_fields"), "旧%d版迁后保存为当前十四版，带整图境界雾矩形且不再带旧保底或匣库（%s）" % [schema, guarantee])
			var reloaded = SimWorld.new()
			var ok2: bool = reloaded.restore_from_save_dict(upgraded)
			_check(ok2 and reloaded.wendao_candidate == _typed_candidate(legacy) and reloaded.wendao_phase_ticks == 13 and reloaded.wendao_stones == 3 and reloaded.wendao_rng_state == int(legacy["rng_state"]), "旧%d版迁后再次读取仍保留同样候补、供奉、周期与RNG（%s）" % [schema, guarantee])
			_check(int(reloaded.storage_ring.count("lingshi")) == refund and reloaded.pending_wendao_refund == 0, "旧%d版二次读取不重复退保底灵石（%s）" % [schema, guarantee])
			reloaded.place_belt(FEED, Vector2i.UP)
			reloaded.belts[FEED].item = "lingshi"
			reloaded.belts[FEED].steps = 2
			reloaded.events.clear()
			reloaded.step_tick()
			var migrated_stone: Array = reloaded.events.filter(func(ev): return str(ev.get("type", "")) == "wendao_recruited")
			_check(reloaded.disciples.size() == 3 and reloaded.wendao_stones == 0 and reloaded.wendao_phase_ticks == 0 and migrated_stone.size() == 1 and int(reloaded.stats["wendao_recruited"]) == 1, "旧%d版迁后由第四枚真实到账自动招原候补，无定向、无二次扣款（%s）" % [schema, guarantee])
			var joined = reloaded.disciples[2] if reloaded.disciples.size() == 3 else null
			_check(joined != null and joined.profile_id == str(_typed_candidate(legacy)["profile_id"]) and joined.spirit_root == str(_typed_candidate(legacy)["spirit_root"]) and joined.cultivation == int(_typed_candidate(legacy)["cultivation"]), "旧%d版新弟子沿用原实测档案（%s）" % [schema, guarantee])
			_check(int(reloaded.storage_ring.count("lingshi")) == refund and reloaded.pending_wendao_refund == 0, "自动结缘不误花新退入戒的灵石，旧保底退款仅发生一次（%s）" % guarantee)


func _test_full_ring_keeps_refund_pending() -> void:
	for schema in range(SimWorld.MANUAL_RECIPE_SCHEMA, SimWorld.AUTO_RECRUIT_SCHEMA):
		var raw: Dictionary = _legacy_raw(schema, "water", true)
		var legacy: Dictionary = raw["wendao"]
		var mig = SimWorld.new()
		var ok: bool = mig.restore_from_save_dict(raw)
		_check(ok, "旧%d版满戒仍有未兑现保底可打开，不因退款无格而拒载" % schema)
		if not ok:
			continue
		_check(mig.pending_wendao_refund == 1 and int(mig.storage_ring.count("lingshi")) == 200 and mig.storage_ring.used_slots() == (26 if schema < SimWorld.CASKET_RING_SCHEMA else 25), "旧%d版满戒时退款待入一枚，原库存%s不吞不丢" % [schema, "超格过渡26/25" if schema < SimWorld.CASKET_RING_SCHEMA else "25/25"])
		_check(mig.wendao_phase_ticks == 13 and mig.wendao_stones == 3 and mig.wendao_candidate == _typed_candidate(legacy) and mig.wendao_rng_state == int(legacy["rng_state"]) and mig.disciples.size() == 2, "旧%d版即使退款延迟，台内寄存、候补与RNG也完整保留" % schema)
		_check(mig.events.filter(func(ev): return str(ev.get("type", "")) == "wendao_refund_deposited").is_empty(), "旧%d版无格时没有假装已退入戒的回执" % schema)
		var pending_save: Dictionary = _json_roundtrip(mig.to_save_dict())
		_check(int(pending_save["schema"]) == 14 and int(pending_save["pending_wendao_refund"]) == 1, "旧%d版退款待入显式写入十四版" % schema)
		var reloaded = SimWorld.new()
		_check(reloaded.restore_from_save_dict(pending_save) and reloaded.pending_wendao_refund == 1 and int(reloaded.storage_ring.count("lingshi")) == 200 and reloaded.wendao_phase_ticks == 13 and reloaded.wendao_candidate == _typed_candidate(legacy) and reloaded.wendao_rng_state == int(legacy["rng_state"]), "旧%d版退款仍待入时多次存读只保留一笔，候补与RNG不漂移" % schema)
		_check(bool(pending_save["ring_overcap"]) == (schema < SimWorld.CASKET_RING_SCHEMA), "旧%d版迁移过渡标记准确表达是否仍超格" % schema)
	# 九版停在待退款满戒：不流逝、不新喂料的情况下跨多刻与多次重存都只欠一枚。
	var raw8: Dictionary = _legacy_raw(SimWorld.CASKET_RING_SCHEMA, "earth", true)
	var waiting = SimWorld.new()
	_check(waiting.restore_from_save_dict(raw8) and waiting.pending_wendao_refund == 1, "夹具：八版满戒迁入九版后一枚退款尚未入账")
	var before_ring: Dictionary = waiting.storage_ring.to_save().duplicate(true)
	waiting.events.clear()
	for i in 41:
		waiting.step_tick()
	_check(waiting.pending_wendao_refund == 1 and waiting.storage_ring.to_save() == before_ring and waiting.wendao_stones == 3 and waiting.wendao_phase_ticks == 54 and waiting.disciples.size() == 2, "待退款跨四十一模拟刻仍冻结，不占戒格、不凭时间蒸发、不触发结缘")
	var first_round: Dictionary = _json_roundtrip(waiting.to_save_dict())
	var wait_again = SimWorld.new()
	_check(wait_again.restore_from_save_dict(first_round) and wait_again.pending_wendao_refund == 1 and wait_again.storage_ring.to_save() == before_ring and wait_again.wendao_phase_ticks == 54, "满戒带待退款的原样存读仍只欠一枚，不重复计欠款")
	for i in 3:
		wait_again.step_tick()
	_check(wait_again.pending_wendao_refund == 1 and wait_again.storage_ring.to_save() == before_ring and wait_again.wendao_phase_ticks == 57 and wait_again.events.filter(func(ev): return str(ev.get("type", "")) == "wendao_refund_deposited").is_empty(), "重读后继续等格也不重复尝试发钱或丢欠款")
	# 腾出恰好一格：旧灵石原有200枚，退款加一枚会占第三格，应自动入账为201枚，待入归零。
	var freed: bool = false
	for item_id in Defs.ITEMS.keys():
		if str(item_id) != "lingshi" and int(wait_again.storage_ring.items.get(str(item_id), 0)) == 200:
			wait_again.storage_ring.items[str(item_id)] = 100
			freed = true
			break
	_check(freed and wait_again.storage_ring.used_slots() == 24 and wait_again.storage_ring.count("lingshi") == 200, "夹具：只腾出普通库存一格，尚未入账前仍欠一枚")
	wait_again.events.clear()
	wait_again.step_tick()
	var refunds: Array = wait_again.events.filter(func(ev): return str(ev.get("type", "")) == "wendao_refund_deposited")
	_check(wait_again.pending_wendao_refund == 0 and wait_again.storage_ring.count("lingshi") == 201 and wait_again.storage_ring.used_slots() == 25 and refunds.size() == 1 and int(refunds[0]["amount"]) == 1 and int(refunds[0]["remaining"]) == 0, "腾出一格后下一模拟刻自动入账一枚至201，实际库存与回执吻合")
	_check(wait_again.wendao_stones == 3 and wait_again.disciples.size() == 2 and wait_again.wendao_auto_status() == "needs_stones", "退款入的是储物戒，不混为问道台第四枚供奉，不凭退款自动招人")
	var paid_save: Dictionary = _json_roundtrip(wait_again.to_save_dict())
	var paid_back = SimWorld.new()
	_check(paid_back.restore_from_save_dict(paid_save) and paid_back.pending_wendao_refund == 0 and paid_back.storage_ring.count("lingshi") == 201 and paid_back.storage_ring.used_slots() == 25 and not paid_save["ring_overcap"], "退款落库后可正常存读满戒，剩余欠款零且不带超格标记")
	paid_back.events.clear()
	for i in 7:
		paid_back.step_tick()
	_check(paid_back.storage_ring.count("lingshi") == 201 and paid_back.pending_wendao_refund == 0 and paid_back.wendao_stones == 3 and paid_back.events.filter(func(ev): return str(ev.get("type", "")) == "wendao_refund_deposited").is_empty(), "退款入账后即使再读再走多刻也不再复制灵石")
	paid_back.place_belt(FEED, Vector2i.UP)
	paid_back.belts[FEED].item = "lingshi"
	paid_back.belts[FEED].steps = 2
	paid_back.step_tick()
	_check(paid_back.disciples.size() == 3 and paid_back.wendao_stones == 0 and paid_back.storage_ring.count("lingshi") == 201 and paid_back.pending_wendao_refund == 0, "迁档满戒腾格后仍能靠真实第四枚供奉完成自动结缘，戒中退石一枚不少")


func _test_legacy_wendao_field_validation() -> void:
	var raw8: Dictionary = _legacy_raw(SimWorld.CASKET_RING_SCHEMA, "fire")
	var missing: Dictionary = raw8.duplicate(true)
	missing["wendao"].erase("guaranteed_root")
	_check(not SimWorld.new().restore_from_save_dict(missing), "八版旧档必须明确带保底字段，缺失不能悄悄免退")
	var bad_root: Dictionary = raw8.duplicate(true)
	bad_root["wendao"]["guaranteed_root"] = "zixia"
	_check(not SimWorld.new().restore_from_save_dict(bad_root), "旧档未知定向灵根被拒绝，不猜测退款")
	var bad_type: Dictionary = raw8.duplicate(true)
	bad_type["wendao"]["guaranteed_root"] = 1
	_check(not SimWorld.new().restore_from_save_dict(bad_type), "旧档保底字段非字符串被拒绝")
	var bad_candidate: Dictionary = raw8.duplicate(true)
	bad_candidate["wendao"]["candidate"]["profile_id"] = "qinglan"
	_check(not SimWorld.new().restore_from_save_dict(bad_candidate), "旧档候补与既有名册重复被拒绝")
	bad_candidate = raw8.duplicate(true)
	bad_candidate["wendao"]["candidate"]["cultivation"] = -1
	_check(not SimWorld.new().restore_from_save_dict(bad_candidate), "旧档候补修为越界被拒绝")
	bad_candidate = raw8.duplicate(true)
	bad_candidate["wendao"]["stones"] = 5
	_check(not SimWorld.new().restore_from_save_dict(bad_candidate), "旧档道台寄存超过上限被拒绝")
	# 未落台、未启动的老档不该凭一次读档就产生保底退款或自动候选。
	var idle = SimWorld.new()
	var idle_raw: Dictionary = _json_roundtrip(idle.to_save_dict())
	idle_raw["schema"] = 8
	idle_raw.erase("pending_wendao_refund")
	idle_raw["wendao"]["guaranteed_root"] = ""
	var idle_back = SimWorld.new()
	_check(idle_back.restore_from_save_dict(idle_raw) and idle_back.wendao_candidate.is_empty() and not idle_back.wendao_cycle_started and idle_back.pending_wendao_refund == 0 and idle_back.disciples.size() == 2 and idle_back.wendao_auto_status() == "inactive", "八版未开台存档迁入九版仍保持未启动，无白送候选、供奉或退款")
