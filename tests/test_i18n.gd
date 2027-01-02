extends RefCounted
## M2-A 文本检查：数据表驱动的文案、关键新名称、旧名称清理与缺键回退。

const Defs := preload("res://scripts/sim/game_defs.gd")
const Loc := preload("res://scripts/i18n.gd")

var passed: int = 0
var failed: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + msg)


func run_all(_tree: SceneTree) -> int:
	_test_csv_integrity()
	_test_definitions_have_text()
	_test_m2_vocabulary()
	_test_runtime_fallback()
	return failed


func _test_csv_integrity() -> void:
	var texts: Dictionary = Loc.texts("zh_CN")
	_check(Loc.available_locales() == ["zh_CN"], "only zh_CN is shipped")
	_check(texts.size() >= 250, "M2 dictionary is populated (%d keys)" % texts.size())
	var raw: PackedStringArray = FileAccess.get_file_as_string(Loc.TRANSLATION_CSV).split("\n")
	_check(raw[0].strip_edges() == "keys,zh_CN", "CSV header remains keys,zh_CN")
	var seen: Dictionary = {}
	var duplicate: Array = []
	var blank: Array = []
	for line in raw.slice(1):
		if line.strip_edges() == "":
			continue
		var cols: PackedStringArray = line.split(",", true, 1)
		if cols.size() != 2:
			blank.append(cols[0])
			continue
		if seen.has(cols[0]):
			duplicate.append(cols[0])
		seen[cols[0]] = true
		if cols[1].strip_edges() == "":
			blank.append(cols[0])
	_check(seen.size() == texts.size(), "no CSV key is silently dropped")
	_check(duplicate.is_empty(), "no duplicate translation keys: %s" % str(duplicate))
	_check(blank.is_empty(), "no empty translation values: %s" % str(blank))


func _test_definitions_have_text() -> void:
	for item_id in Defs.ITEMS:
		var item_name: String = Loc.t("item.%s.name" % str(item_id))
		var short_name: String = Loc.t("item.%s.short" % str(item_id))
		_check(item_name != "item.%s.name" % str(item_id) and item_name != "", "item name text: " + str(item_id))
		_check(short_name != "item.%s.short" % str(item_id) and short_name.length() <= 3, "short item badge: " + str(item_id))
	for recipe_id in Defs.RECIPES:
		_check(Loc.t("recipe.%s.name" % str(recipe_id)) != "recipe.%s.name" % str(recipe_id), "recipe name text: " + str(recipe_id))
	for kind in Defs.BUILDING_KINDS:
		for suffix in ["name", "short", "desc"]:
			var key: String = Defs.BUILDING_KINDS[kind][suffix + "_key"]
			_check(Loc.has_key(key) and Loc.t(key) != key, "building text: " + key)
	for guide in Defs.GUIDE:
		for suffix in ["title", "desc"]:
			var key: String = "guide.%s.%s" % [str(guide["id"]), suffix]
			_check(Loc.has_key(key), "guide text: " + key)
		_check(int(guide["target"]) >= 1, "guide target is positive: " + str(guide["id"]))
	for i in range(Defs.DISCIPLE_DEFS.size()):
		_check(Defs.disciple_name(i) != str(i) and not Defs.disciple_name(i).begins_with("disciple."), "disciple name resolves: %d" % i)
		_check(Defs.disciple_spirit_root(i).begins_with("木") or Defs.disciple_spirit_root(i).begins_with("火"), "spirit root resolves: %d" % i)
	for realm in ["lianqi", "zhuji"]:
		_check(Defs.realm_name(realm) != realm and Defs.realm_name(realm) != "realm." + realm, "realm text: " + realm)


func _test_m2_vocabulary() -> void:
	_check(Defs.item_name("qingya_cao") == "青芽草", "item renamed to 青芽草")
	_check(Defs.item_name("chiyang_hua") == "赤阳花", "new item 赤阳花")
	_check(Defs.item_name("lingcao") == "lingcao", "old lingcao item id no longer resolves")
	_check(not Loc.has_key("item.lingcao.name") and not Loc.has_key("building.lingtian.name"), "obsolete generic herb / player-field text removed")
	_check(Loc.t("hud.recipe.juqi_dan") == "炼制聚气丹：灵液×1 + 青芽草×1", "聚气丹 recipe button asks to craft and names ingredients")
	_check(Loc.t("hud.recipe.zhuji_dan") == "炼制筑基丹：灵液×3 + 青芽草×2 + 赤阳花×1", "筑基丹 recipe button names all three ingredients and the action")
	for rid in ["lingye", "juqi_dan", "zhuji_dan", "lingshi"]:
		_check(Defs.recipe_name(rid) == Loc.t("recipe." + rid + ".name"), "display recipe name follows the data table: " + rid)
		_check(Defs.recipe_name(rid).begins_with("炼制"), "recipe display name is an action: " + rid)
	_check(Defs.recipe_name("lingshi") == "炼制灵石" and Defs.building_name("julingshi") == "聚灵石阵", "灵石 recipe is an action while the building keeps its name")
	_check(Defs.item_name("juqi_dan") == "聚气丹" and Defs.item_name("zhuji_dan") == "筑基丹" and Defs.item_name("peiyuan_dan") == "培元丹", "pills keep bare item names in storage and descriptions")
	_check(Defs.building_name("quanyan") == "地脉·灵泉" and not Defs.building_name("quanyan").contains("泉眼"), "visible landmark name is 灵泉 while its internal id stays quanyan")
	_check(not Loc.t("hint.quanyan_feed").contains("泉眼") and not Loc.t("toast.vein_awake").contains("泉眼"), "hints and notices consistently use 灵泉")
	for crop in ["qingya", "chiyang"]:
		var wild: String = crop + "_field"
		var planted: String = crop + "_lingpu"
		_check(Defs.building_name(wild) == Defs.building_name(planted) and Defs.building_name(wild).ends_with("灵田"), crop + " 同草同名")
		_check(Defs.building_short(wild) == Defs.building_short(planted), crop + " 同草简称一致")
	for key in ["game.title", "building.quanyan.name", "building.lingyan_a.name", "building.lingyan_b.name"]:
		_check(Loc.t(key).contains("·"), "named title keeps its intentional separator: " + key)
	var ordinary_dots: Array = []
	for key in Loc.texts("zh_CN"):
		if not str(key) in ["game.title", "building.quanyan.name", "building.lingyan_a.name", "building.lingyan_b.name"] and Loc.t(str(key)).contains(" · "):
			ordinary_dots.append(str(key))
	_check(ordinary_dots.is_empty(), "ordinary copy uses plain Chinese punctuation instead of spaced middots: " + str(ordinary_dots))
	_check(Loc.t("hud.book.guide") == "掌门手札" and Loc.t("hud.book.codex") == "宗门志", "two books are named 掌门手札 and 宗门志")
	for key in ["hud.book.guide.tip", "hud.book.codex.tip", "hud.zoom.overview.tip", "hud.zoom.restore.tip", "save.action.delete", "save.action.overwrite_current", "save.confirm.delete.title", "save.confirm.delete.body", "save.confirm.delete.ok", "save.confirm.delete.cancel", "save.confirm.overwrite.title", "save.confirm.overwrite.body", "save.confirm.overwrite.ok", "save.confirm.overwrite.cancel", "save.panel.deleted", "save.panel.delete_failed", "save.note.error_manual", "save.note.error_auto"]:
		_check(Loc.has_key(key) and not Loc.t(key).is_empty(), "new interaction text exists: " + key)
	_check(Loc.t("honor.shuangbi.title") == "双璧", "honor title is 双璧")
	_check(Loc.t("card.second.title") == "双璧同辉，问道台开启", "second breakthrough card announces both the honor and 问道台")
	_check(Loc.t("card.second.line.honor").contains("宗门雅号：双璧"), "second card carries the honor line with Chinese punctuation")
	_check(Loc.t("card.second.line.wendao").contains("问道台") and Loc.t("card.second.line.guide").contains("凡阶营造匣×1"), "second card explains 问道台 unlock and casket cost")
	_check(Defs.building_name(Defs.WENDAO_KIND) == "问道台" and Defs.building_name("wendaotai") == "问道台", "new building is named 问道台")
	for root_id in Defs.WENDAO_ROOTS:
		var rkey: String = "wendao.root.%s" % str(root_id)
		_check(Loc.t(rkey) != rkey and Loc.t(rkey).ends_with("灵根"), "five-root name resolves: " + str(root_id))
		_check(Loc.has_key("wendao.root_short.%s" % str(root_id)), "five-root short badge exists: " + str(root_id))
	var seen_names: Dictionary = {}
	for profile_id in Defs.recruit_profile_ids():
		var pname: String = Defs.recruit_name(str(profile_id))
		_check(pname != str(profile_id) and not pname.begins_with("wendao."), "recruit name resolves: " + str(profile_id))
		seen_names[pname] = true
	_check(seen_names.size() == Defs.RECRUIT_NAMES.size() and seen_names.size() == 12, "twelve distinct recruit names resolve")
	for guide in Defs.WENDAO_GUIDE:
		for suffix in ["title", "desc"]:
			var key: String = "guide.%s.%s" % [str(guide["id"]), suffix]
			_check(Loc.has_key(key), "问道台 guide text: " + key)
	_check(Loc.t("card.first.line.casket").contains("凡阶营造匣 ×6"), "first card announces six caskets")
	_check(Loc.t("card.first.line.building").contains("聚灵石阵"), "first card announces 聚灵石阵")
	_check(Loc.t("card.first.line.landmark").contains("灵眼·乙"), "first card announces 灵眼·乙")
	_check(Loc.t("hint.done").contains("金丹") and Loc.t("hint.done").contains("问道台") and Loc.t("hint.done").contains("招纳门徒") and Loc.t("hint.done").contains("天工阁") and Loc.t("guide.all_done").contains("五行"), "completion copy celebrates the gold-core, wendao and wuxing chapters")
	_check(Defs.item_name("ningjin_dan") == "凝金丹" and Defs.recipe_name("ningjin_dan") == "炼制凝金丹", "breakthrough pill is named 凝金丹 and its recipe names the action")
	_check(not Loc.t("hint.peiyuan_cultivation").contains("凝金丹") and Loc.t("hint.ningjin_dan").contains("凝金丹"), "筑基日常丹与结丹破境丹各有清晰用途")
	for guide in Defs.M3_GUIDE:
		for suffix in ["title", "desc"]:
			var key: String = "guide.%s.%s" % [str(guide["id"]), suffix]
			_check(Loc.has_key(key), "M3 guide text: " + key)
	for realm in Defs.REALM_NAMES:
		_check(Loc.has_key("realm.%s" % realm), "realm text: " + realm)


func _test_runtime_fallback() -> void:
	Loc.reset_missing()
	_check(Loc.t("__m2_missing_probe__") == "__m2_missing_probe__", "missing key falls back to its key")
	_check(Loc.missing_keys() == ["__m2_missing_probe__"], "missing key is recorded once")
	_check(Loc.tf("hud.caskets", [6]) == "凡阶营造匣 ×6", "format arguments are applied")
	_check(Loc.tf("card.first.title", ["青岚"]) == "青岚突破筑基", "breakthrough title formatting")
	Loc.reset_missing()
	_check(Loc.missing_keys().is_empty(), "missing-key recorder resets cleanly")
