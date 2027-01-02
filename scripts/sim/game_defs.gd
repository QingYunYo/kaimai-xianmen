extends RefCounted
## 开脉仙门 · M2-A —— 单一数据源。所有首版数值均为可调参数。

const Loc := preload("res://scripts/i18n.gd")
const TITLE_KEY := "game.title"

# ---- 世界历法与内部节拍 ----
# 游戏时间以“天”为唯一口径：现实 1 秒 = 游戏 1 天。刻只是每 0.1 天推进一次的内部量化。
const REAL_SECONDS_PER_DAY := 1.0
const TICKS_PER_DAY := 10
const TICK := REAL_SECONDS_PER_DAY / float(TICKS_PER_DAY)
const MAP_SIZE := Vector2i(64, 48)
const TILE := 16.0
const VIEW_SIZE := Vector2i(640, 360)
# 归位镜头对准境界墨雾的中心开放域；左上展开的手札仍由 HUD 自行避让。
const CAMERA_HOME := Vector2(27.0, 24.0)
const BELT_SPEED_TILES_PER_SEC := 2.0
const STEPS_PER_TILE := 5
const BELT_RATE := 2.0
const INPUT_BUFFER_CAP := 4
const OUTPUT_BUFFER_CAP := 4
# ---- 储物戒基础：同类物品每格最多一堆，满戒时整笔拒收以便上层先行提示 ----
const STORAGE_RING_SLOTS := 25
const STORAGE_STACK_CAP := 100
const PAN_SPEED := 220.0
const ZOOM_MAX := 3.0
const ZOOM_WHEEL_FACTOR := 1.15

# ---- 固定的环谷三景与野生灵田（2×2 左上原点）----
# 新局布局：筑基前所需产线都在中心 20×20；灵眼·乙、两圃与灵泉都在筑基环。
const XUANYIN_FIELD_ORIGIN := Vector2i(32, 10)
const ZIXIA_FIELD_ORIGIN := Vector2i(27, 36)
const RARE_FIELD_PERIOD_DAYS := 12
static var PLANT_KINDS: Array[String] = []
static var TRANSPLANT_FIELD_ITEMS: Dictionary = {}
const FIELD_UPROOT_RETURN := 6
const TRANSPLANT_PLANT_COST := 4
const LINGYAN_A_ORIGIN := Vector2i(30, 16)
const QINGYA_FIELD_ORIGIN := Vector2i(24, 27)
const LINGYAN_B_ORIGIN := Vector2i(44, 15)
const CHIYANG_FIELD_ORIGIN := Vector2i(36, 27)
const VEIN_ORIGIN := Vector2i(47, 29)
# 旧档的固定坐标只用于兼容读取，不用于新局或搬迁旧建筑。
const LEGACY_FIXED_ORIGINS := {
	"lingyan_a": Vector2i(17, 21), "lingyan_b": Vector2i(35, 15),
	"qingya_field": Vector2i(22, 21), "chiyang_field": Vector2i(37, 27),
	"xuanyin_field": Vector2i(26, 16), "zixia_field": Vector2i(25, 28),
}
# 整图境界门控：炼气开放中心 20×20，首位筑基开放 40×32，首位金丹显露全图。
const REALM_FOG_RECTS := [Rect2i(22, 14, 20, 20), Rect2i(12, 8, 40, 32), Rect2i(0, 0, 64, 48)]
const LINGYAN_A := LINGYAN_A_ORIGIN
const LINGYAN_B := LINGYAN_B_ORIGIN
const LINGYAN_PERIOD_DAYS := 2.0
const VEIN_GOAL := 20
const VEIN_GAIN := 1.25
const VEIN_WAKE_DAYS := 2.5
const VEIN_PERIOD_DAYS := 4.0
const PILL_CAP := 1

# ---- 问道台：第二位弟子筑基后开放；每 30 天问灵一次，台内集齐 4 灵石即自动结缘 ----
const WENDAO_KIND := "wendaotai"
const WENDAO_UNLOCK := "second_breakthrough"
const WENDAO_PERIOD_DAYS := 30
const WENDAO_CULTIVATION_MIN := 0
const WENDAO_CULTIVATION_MAX := 30
const WENDAO_STONE_CAP := 4
const WENDAO_RECRUIT_COST := 4
const WENDAO_RNG_SEED := 0x5EED1221
const WENDAO_ROOTS := ["metal", "wood", "water", "fire", "earth"]

# ---- 五行司职：问道台落成后开放；木养灵圃，火旺丹炉，水土金各司其产 ----
const WUXING_UNLOCK := "wendao_built"
const WUXING_QI_PER_TIER := 5
const WUXING_QI_CAP := 30
const WUXING_WORK_PER_TIER := 10
const WUXING_WORK_PROGRESS := 10
const WUXING_WORK_CAP := 50
const WUXING_SAME_PER_TIER := 5
const WUXING_SAME_CAP := 20
const TIANGONG_KIND := "tiangong_ge"
const QINGYA_PLOT_KIND := "qingya_lingpu"
const CHIYANG_PLOT_KIND := "chiyang_lingpu"
const PLAYER_GARDENS := [QINGYA_PLOT_KIND, CHIYANG_PLOT_KIND]
const STATION_KINDS := ["danlu", TIANGONG_KIND]
const RING_RETURN_KINDS := ["danlu", TIANGONG_KIND]
const CASKET_OUTPUT := "creation_casket"

# ---- 营造与宗门荣誉 ----
const INITIAL_CASKETS := 6
const HONOR_CASKETS := 6
const HONOR_ID := "shuangbi"
const HONOR_TITLE_KEY := "honor.shuangbi.title"
const HONOR_LINE_KEY := "honor.shuangbi.line"
const HONOR_LORE_KEY := "honor.shuangbi.lore"

# ---- 修炼与破境 ----
const CULTIVATION_CAP := 100
const CULTIVATION_PER_PILL := 10
const SERVE_PERIOD_DAYS := 10
const PILL_BUFFER_CAP := 5
const PILL_ITEM := "juqi_dan"
const BREAKTHROUGH_CHARGE_DAYS := 1.5
const BREAKTHROUGH_BURST_DAYS := 2.5
# M3-alpha 首位金丹：炼气、筑基的日常丹/破境丹/上限由同一张表驱动。
const PEIYUAN_DAN := "peiyuan_dan"
const NINGJIN_DAN := "ningjin_dan"
const REALM_NAMES := ["lianqi", "zhuji", "jindan"]
const CULTIVATION_RULES := {
	0: {
		"realm": "lianqi", "next_realm": "zhuji", "cap": CULTIVATION_CAP, "daily_item": PILL_ITEM,
		"daily_gain": CULTIVATION_PER_PILL, "serve_period_days": SERVE_PERIOD_DAYS, "buffer_cap": PILL_BUFFER_CAP,
		"breakthrough_item": "zhuji_dan",
	},
	1: {
		"realm": "zhuji", "next_realm": "jindan", "cap": 300, "daily_item": PEIYUAN_DAN,
		"daily_gain": 25, "serve_period_days": 8, "buffer_cap": PILL_BUFFER_CAP,
		"breakthrough_item": NINGJIN_DAN,
	},
}

# ---- 界面配色 ----
const COL_FLOOR_A := Color(0.086, 0.129, 0.169)
const COL_FLOOR_B := Color(0.102, 0.157, 0.2)
const COL_GRID := Color(0.063, 0.098, 0.129)
const COL_BELT_BASE := Color(0.07, 0.204, 0.227)
const COL_BELT_EDGE := Color(0.18, 0.42, 0.41)
const COL_BELT_ARROW := Color(0.31, 0.62, 0.58)
const COL_GOLD := Color(1.0, 0.843, 0.416)
const COL_TEXT := Color(0.9, 0.95, 0.94)
const COL_TEXT_DIM := Color(0.62, 0.72, 0.72)
const COL_OK := Color(0.435, 0.878, 0.816)
const COL_BAD := Color(0.878, 0.376, 0.353)
const COL_HIGHLIGHT := Color(1.0, 0.843, 0.416)

const ITEMS := {
	"qi": {"name_key": "item.qi.name", "short_key": "item.qi.short", "color": Color(0.847, 1.0, 0.957), "source": "lingyan_a"},
	"lingye": {"name_key": "item.lingye.name", "short_key": "item.lingye.short", "color": Color(0.31, 0.839, 0.753), "source": "julingzhen"},
	"qingya_cao": {"name_key": "item.qingya_cao.name", "short_key": "item.qingya_cao.short", "color": Color(0.47, 0.92, 0.72), "source": "qingya_field"},
	"chiyang_hua": {"name_key": "item.chiyang_hua.name", "short_key": "item.chiyang_hua.short", "color": Color(1.0, 0.48, 0.36), "source": "chiyang_field"},
	"juqi_dan": {"name_key": "item.juqi_dan.name", "short_key": "item.juqi_dan.short", "color": Color(1.0, 0.812, 0.42), "source": "danlu"},
	"lingshi": {"name_key": "item.lingshi.name", "short_key": "item.lingshi.short", "color": Color(1.0, 0.694, 0.325), "source": "julingshi"},
	"zhuji_dan": {"name_key": "item.zhuji_dan.name", "short_key": "item.zhuji_dan.short", "color": Color(1.0, 0.486, 0.275), "source": "danlu"},
	"peiyuan_dan": {"name_key": "item.peiyuan_dan.name", "short_key": "item.peiyuan_dan.short", "color": Color(0.56, 0.94, 0.72), "source": "danlu"},
	"xuanyin_shen": {"name_key": "item.xuanyin_shen.name", "short_key": "item.xuanyin_shen.short", "color": Color(0.50, 0.64, 1.0), "source": "xuanyin_field"},
	"zixia_zhi": {"name_key": "item.zixia_zhi.name", "short_key": "item.zixia_zhi.short", "color": Color(0.88, 0.52, 0.96), "source": "zixia_field"},
	"ningjin_dan": {"name_key": "item.ningjin_dan.name", "short_key": "item.ningjin_dan.short", "color": Color(1.0, 0.93, 0.68), "source": "danlu"},
}

# period_days 是统一的游戏历工期；内部步进由 days_to_ticks 精确换算。
const RECIPES := {
	"lingye": {"name_key": "recipe.lingye.name", "inputs": {"qi": 2}, "outputs": {"lingye": 1}, "period_days": 4},
	"juqi_dan": {"name_key": "recipe.juqi_dan.name", "inputs": {"lingye": 1, "qingya_cao": 1}, "outputs": {"juqi_dan": 1}, "period_days": 6},
	"zhuji_dan": {"name_key": "recipe.zhuji_dan.name", "inputs": {"lingye": 3, "qingya_cao": 2, "chiyang_hua": 1}, "outputs": {"zhuji_dan": 1}, "period_days": 12},
	"lingshi": {"name_key": "recipe.lingshi.name", "inputs": {"lingye": 2}, "outputs": {"lingshi": 1}, "period_days": 8},
	"peiyuan_dan": {
		"name_key": "recipe.peiyuan_dan.name", "inputs": {"qingya_cao": 1, "chiyang_hua": 1, "lingye": 2},
		"outputs": {"peiyuan_dan": 1}, "period_days": 8,
	},
	"ningjin_dan": {
		"name_key": "recipe.ningjin_dan.name", "inputs": {"chiyang_hua": 2, "xuanyin_shen": 1, "zixia_zhi": 1, "lingye": 4},
		"outputs": {"ningjin_dan": 1}, "period_days": 16,
	},
	"zaoxia": {"name_key": "recipe.zaoxia.name", "inputs": {"lingshi": 2}, "outputs": {CASKET_OUTPUT: 1}, "period_days": 24},
}

# 生产与生长周期统一以 period_days 标定。
const BUILDING_KINDS := {
	"lingyan_a": {
		"name_key": "building.lingyan_a.name", "short_key": "building.lingyan_a.short",
		"size": Vector2i(2, 2), "category": "source", "output": "qi", "period_days": LINGYAN_PERIOD_DAYS, "buildable": false, "fixed": true,
		"fill": Color(0.075, 0.298, 0.29), "edge": Color(0.447, 0.902, 0.839), "desc_key": "building.lingyan_a.desc",
	},
	"julingzhen": {
		"name_key": "building.julingzhen.name", "short_key": "building.julingzhen.short",
		"size": Vector2i(2, 2), "category": "machine", "recipe": "lingye", "buildable": true,
		"fill": Color(0.114, 0.306, 0.4), "edge": Color(0.494, 0.788, 0.91), "desc_key": "building.julingzhen.desc",
	},
	"danlu": {
		"name_key": "building.danlu.name", "short_key": "building.danlu.short",
		"size": Vector2i(2, 2), "category": "machine", "recipe": "juqi_dan", "alternate_recipe": "zhuji_dan",
		"extra_recipes": ["peiyuan_dan", "ningjin_dan"], "buildable": true, "stationable": true,
		"fill": Color(0.369, 0.2, 0.141), "edge": Color(0.941, 0.627, 0.416), "desc_key": "building.danlu.desc",
	},
	"xiulian": {
		"name_key": "building.xiulian.name", "short_key": "building.xiulian.short",
		"size": Vector2i(2, 2), "category": "cultivation", "buildable": true,
		"fill": Color(0.239, 0.216, 0.4), "edge": Color(0.71, 0.643, 0.96), "desc_key": "building.xiulian.desc",
	},
	"lingyan_b": {
		"name_key": "building.lingyan_b.name", "short_key": "building.lingyan_b.short",
		"size": Vector2i(2, 2), "category": "source", "output": "qi", "period_days": LINGYAN_PERIOD_DAYS, "buildable": false, "fixed": true,
		"fill": Color(0.16, 0.30, 0.26), "edge": Color(0.494, 0.788, 0.91), "desc_key": "building.lingyan_b.desc",
	},
	"julingshi": {
		"name_key": "building.julingshi.name", "short_key": "building.julingshi.short",
		"size": Vector2i(2, 2), "category": "machine", "recipe": "lingshi", "buildable": true, "unlock": "first_breakthrough",
		"fill": Color(0.30, 0.21, 0.16), "edge": Color(1.0, 0.694, 0.325), "desc_key": "building.julingshi.desc",
	},
	"wendaotai": {
		"name_key": "building.wendaotai.name", "short_key": "building.wendaotai.short",
		"size": Vector2i(2, 2), "category": "wendao", "buildable": true, "unlock": WENDAO_UNLOCK,
		"fill": Color(0.20, 0.27, 0.25), "edge": Color(0.91, 0.79, 0.50), "desc_key": "building.wendaotai.desc",
	},
	"tiangong_ge": {
		"name_key": "building.tiangong_ge.name", "short_key": "building.tiangong_ge.short",
		"size": Vector2i(2, 2), "category": "machine", "recipe": "zaoxia", "buildable": true,
		"unlock": WUXING_UNLOCK, "stationable": true,
		"fill": Color(0.18, 0.24, 0.26), "edge": Color(1.0, 0.76, 0.42), "desc_key": "building.tiangong_ge.desc",
	},
	"qingya_lingpu": {
		"name_key": "building.qingya_field.name", "short_key": "building.qingya_field.short",
		"size": Vector2i(2, 2), "category": "garden", "output": "qingya_cao", "period_days": 6,
		"buildable": true, "unlock": WUXING_UNLOCK,
		"fill": Color(0.11, 0.28, 0.19), "edge": Color(0.62, 0.91, 0.58), "desc_key": "building.qingya_lingpu.desc",
	},
	"chiyang_lingpu": {
		"name_key": "building.chiyang_field.name", "short_key": "building.chiyang_field.short",
		"size": Vector2i(2, 2), "category": "garden", "output": "chiyang_hua", "period_days": 8,
		"buildable": true, "unlock": WUXING_UNLOCK,
		"fill": Color(0.33, 0.16, 0.13), "edge": Color(1.0, 0.58, 0.42), "desc_key": "building.chiyang_lingpu.desc",
	},
	"quanyan": {
		"name_key": "building.quanyan.name", "short_key": "building.quanyan.short",
		"size": Vector2i(2, 2), "category": "vein", "output": "lingye", "period_days": VEIN_PERIOD_DAYS, "buildable": false, "fixed": true,
		"fill": Color(0.10, 0.22, 0.22), "edge": Color(0.50, 0.72, 0.65), "desc_key": "building.quanyan.desc",
	},
	"qingya_field": {
		"name_key": "building.qingya_field.name", "short_key": "building.qingya_field.short",
		"size": Vector2i(2, 2), "category": "wild", "output": "qingya_cao", "period_days": 6, "buildable": false, "fixed": true,
		"fill": Color(0.10, 0.30, 0.24), "edge": Color(0.50, 0.90, 0.72), "desc_key": "building.qingya_field.desc",
	},
	"chiyang_field": {
		"name_key": "building.chiyang_field.name", "short_key": "building.chiyang_field.short",
		"size": Vector2i(2, 2), "category": "wild", "output": "chiyang_hua", "period_days": 8, "buildable": false, "fixed": true,
		"fill": Color(0.34, 0.12, 0.13), "edge": Color(1.0, 0.50, 0.39), "desc_key": "building.chiyang_field.desc",
	},
	"xuanyin_field": {
		"name_key": "building.xuanyin_field.name", "short_key": "building.xuanyin_field.short",
		"size": Vector2i(2, 2), "category": "wild", "output": "xuanyin_shen", "period_days": RARE_FIELD_PERIOD_DAYS,
		"buildable": false, "fixed": true, "unlock": "first_breakthrough",
		"fill": Color(0.12, 0.20, 0.34), "edge": Color(0.50, 0.64, 1.0), "desc_key": "building.xuanyin_field.desc",
	},
	"zixia_field": {
		"name_key": "building.zixia_field.name", "short_key": "building.zixia_field.short",
		"size": Vector2i(2, 2), "category": "wild", "output": "zixia_zhi", "period_days": RARE_FIELD_PERIOD_DAYS,
		"buildable": false, "fixed": true, "unlock": "first_breakthrough",
		"fill": Color(0.27, 0.13, 0.32), "edge": Color(0.88, 0.52, 0.96), "desc_key": "building.zixia_field.desc",
	},
}

# 数字键 1–9 固定；后三项在问道台首次落成前不显示。
const BUILD_ORDER := ["belt", "julingzhen", "danlu", "xiulian", "julingshi", "wendaotai", TIANGONG_KIND, QINGYA_PLOT_KIND, CHIYANG_PLOT_KIND]

# G01–G10：目标完成状态由累计统计推导并随存档保留，不依赖当前界面是否看过解锁卡。
const GUIDE := [
	{"id": "lingqi", "title": "guide.lingqi.title", "desc": "guide.lingqi.desc", "target": 1},
	{"id": "lingye", "title": "guide.lingye.title", "desc": "guide.lingye.desc", "target": 1},
	{"id": "lingcao", "title": "guide.lingcao.title", "desc": "guide.lingcao.desc", "target": 1},
	{"id": "juqi_dan", "title": "guide.juqi_dan.title", "desc": "guide.juqi_dan.desc", "target": 1},
	{"id": "room", "title": "guide.room.title", "desc": "guide.room.desc", "target": 1},
	{"id": "cultivation", "title": "guide.cultivation.title", "desc": "guide.cultivation.desc", "target": 1},
	{"id": "quanyan", "title": "guide.quanyan.title", "desc": "guide.quanyan.desc", "target": 1},
	{"id": "zhuji_dan", "title": "guide.zhuji_dan.title", "desc": "guide.zhuji_dan.desc", "target": 1},
	{"id": "second", "title": "guide.second.title", "desc": "guide.second.desc", "target": 1},
	{"id": "sect", "title": "guide.sect.title", "desc": "guide.sect.desc", "target": 9},
]

# M3-alpha 首位金丹：在原有仙门初立之后接续，不改变 G01–G10 的完成条件。
const M3_GUIDE := [
	{"id": "peiyuan_dan", "title": "guide.peiyuan_dan.title", "desc": "guide.peiyuan_dan.desc", "target": 1},
	{"id": "peiyuan_cultivation", "title": "guide.peiyuan_cultivation.title", "desc": "guide.peiyuan_cultivation.desc", "target": 12},
	{"id": "ningjin_dan", "title": "guide.ningjin_dan.title", "desc": "guide.ningjin_dan.desc", "target": 1},
	{"id": "jindan", "title": "guide.jindan.title", "desc": "guide.jindan.desc", "target": 1},
]

const WENDAO_GUIDE := [
	{"id": "wendao_built", "title": "guide.wendao_built.title", "desc": "guide.wendao_built.desc", "target": 1},
	{"id": "wendao_recruited", "title": "guide.wendao_recruited.title", "desc": "guide.wendao_recruited.desc", "target": 1},
]

const WUXING_GUIDE := [
	{"id": "lingpu_built", "title": "guide.lingpu_built.title", "desc": "guide.lingpu_built.desc", "target": 1},
	{"id": "casket_crafted", "title": "guide.casket_crafted.title", "desc": "guide.casket_crafted.desc", "target": 1},
	{"id": "disciple_stationed", "title": "guide.disciple_stationed.title", "desc": "guide.disciple_stationed.desc", "target": 1},
]

const DISCIPLE_DEFS := [
	{"id": "qinglan", "name_key": "disciple.qinglan.name", "spirit_root": "wood"},
	{"id": "yanzhou", "name_key": "disciple.yanzhou.name", "spirit_root": "fire"},
]

const RECRUIT_NAMES := [
	{"id": "jingxing", "name_key": "wendao.name.jingxing"},
	{"id": "zhiwei", "name_key": "wendao.name.zhiwei"},
	{"id": "yunxiu", "name_key": "wendao.name.yunxiu"},
	{"id": "huaijin", "name_key": "wendao.name.huaijin"},
	{"id": "tinglan", "name_key": "wendao.name.tinglan"},
	{"id": "mingche", "name_key": "wendao.name.mingche"},
	{"id": "ruogu", "name_key": "wendao.name.ruogu"},
	{"id": "xingye", "name_key": "wendao.name.xingye"},
	{"id": "shuying", "name_key": "wendao.name.shuying"},
	{"id": "guihong", "name_key": "wendao.name.guihong"},
	{"id": "zhixia", "name_key": "wendao.name.zhixia"},
	{"id": "yanqing", "name_key": "wendao.name.yanqing"},
]


static func _static_init() -> void:
	for kind in BUILDING_KINDS:
		var definition: Dictionary = BUILDING_KINDS[kind]
		if definition.category in ["wild", "garden"]:
			TRANSPLANT_FIELD_ITEMS[kind] = definition.output
			if definition.category == "wild":
				PLANT_KINDS.append(kind)
	PLANT_KINDS.make_read_only()
	TRANSPLANT_FIELD_ITEMS.make_read_only()


static func days_to_ticks(days: float) -> int:
	return int(round(days * float(TICKS_PER_DAY)))


static func ticks_to_days(ticks: float) -> float:
	return ticks / float(TICKS_PER_DAY)


static func wendao_period_ticks() -> int:
	return days_to_ticks(float(WENDAO_PERIOD_DAYS))


static func is_cardinal(dir: Vector2i) -> bool:
	return absi(dir.x) + absi(dir.y) == 1


const BELT_SHAPES := ["straight", "left", "right"]


static func is_belt_shape(shape: String) -> bool:
	return BELT_SHAPES.has(shape)


static func rotate_dir_cw(dir: Vector2i) -> Vector2i:
	return Vector2i(-dir.y, dir.x)


## 入口边相对格心的方向；直行在出口正后方，左/右弯按画面方向命名。
static func belt_entry_dir(dir: Vector2i, shape: String) -> Vector2i:
	match shape:
		"left":
			return Vector2i(-dir.y, dir.x)
		"right":
			return Vector2i(dir.y, -dir.x)
	return -dir


static func belt_shape_for(entry_dir: Vector2i, exit_dir: Vector2i) -> String:
	if not is_cardinal(entry_dir) or not is_cardinal(exit_dir):
		return ""
	if exit_dir == -entry_dir:
		return "straight"
	if belt_entry_dir(exit_dir, "left") == entry_dir:
		return "left"
	if belt_entry_dir(exit_dir, "right") == entry_dir:
		return "right"
	return ""


static func belt_ticks(_rate: float = 1.0) -> int:
	return STEPS_PER_TILE


static func source_ticks(period_days: float, boosted: bool = false) -> int:
	return maxi(1, days_to_ticks(period_days / (VEIN_GAIN if boosted else 1.0)))


static func recipe_period_ticks(recipe: Dictionary) -> int:
	return days_to_ticks(float(recipe["period_days"]))


static func cultivation_rule(tier: int) -> Dictionary:
	return CULTIVATION_RULES.get(tier, {})


static func cultivation_cap(tier: int) -> int:
	return int(cultivation_rule(tier).get("cap", CULTIVATION_CAP))


static func all_guides() -> Array:
	var out: Array = GUIDE.duplicate(true)
	out.append_array(M3_GUIDE.duplicate(true))
	out.append_array(WENDAO_GUIDE.duplicate(true))
	out.append_array(WUXING_GUIDE.duplicate(true))
	return out


static func is_storable_item(item_id: String) -> bool:
	return item_id == CASKET_OUTPUT or ITEMS.has(item_id)


static func item_name(item_id: String) -> String:
	if item_id == CASKET_OUTPUT:
		return Loc.t("item.creation_casket.name")
	var def = ITEMS.get(item_id, null)
	if def == null:
		return item_id
	return Loc.t(str(def["name_key"]))


static func item_short(item_id: String) -> String:
	if item_id == CASKET_OUTPUT:
		return Loc.t("item.creation_casket.short")
	var def = ITEMS.get(item_id, null)
	if def == null:
		return item_id
	return Loc.t(str(def["short_key"]))


static func recipe_name(recipe_id: String) -> String:
	var def = RECIPES.get(recipe_id, null)
	if def == null:
		return recipe_id
	return Loc.t(str(def["name_key"]))


static func building_name(kind: String) -> String:
	var def = BUILDING_KINDS.get(kind, null)
	if def == null:
		return kind
	return Loc.t(str(def["name_key"]))


static func building_short(kind: String) -> String:
	var def = BUILDING_KINDS.get(kind, null)
	if def == null:
		return kind
	return Loc.t(str(def["short_key"]))


static func building_desc(kind: String) -> String:
	var def = BUILDING_KINDS.get(kind, null)
	if def == null:
		return kind
	return Loc.t(str(def["desc_key"]))


static func disciple_name(index: int) -> String:
	if index < 0 or index >= DISCIPLE_DEFS.size():
		return str(index)
	return Loc.t(str(DISCIPLE_DEFS[index]["name_key"]))


static func disciple_spirit_root(index: int) -> String:
	if index < 0 or index >= DISCIPLE_DEFS.size():
		return ""
	return root_name(str(DISCIPLE_DEFS[index]["spirit_root"]))


static func recruit_identity(profile_id: String) -> Dictionary:
	for item in RECRUIT_NAMES:
		if str(item["id"]) == profile_id:
			return item
	return {}


static func recruit_profile_ids() -> Array[String]:
	var out: Array[String] = []
	for item in RECRUIT_NAMES:
		out.append(str(item["id"]))
	return out


static func recruit_name(profile_id: String) -> String:
	var item: Dictionary = recruit_identity(profile_id)
	if item.is_empty():
		return profile_id
	return Loc.t(str(item["name_key"]))


static func root_name(root_id: String) -> String:
	return Loc.t("wendao.root.%s" % root_id)


static func root_short(root_id: String) -> String:
	return Loc.t("wendao.root_short.%s" % root_id)


static func realm_name(realm: String) -> String:
	return Loc.t("realm.%s" % realm)


static func tool_label(tool_id: String) -> String:
	if tool_id == "belt":
		return Loc.t("tool.belt")
	if not BUILDING_KINDS.has(tool_id):
		return tool_id
	return building_name(tool_id)
