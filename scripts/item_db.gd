extends Node

const JOB_ADVANCE_LEVEL := 10
const ADVANCED_JOBS: Array[String] = ["swordsman", "scout", "wind_mage"]
const STARTER_WEAPON_IDS: Array[String] = ["starter_warrior", "starter_ninja", "starter_lancer", "starter_mechanist", "starter_druid", "starter_mage"]

const ACTIVE_SKILLS: Dictionary = {
	"novice": {
		"name": "鼓舞衝刺",
		"cooldown": 7.0,
		"buff_duration": 2.5,
		"speed_mult": 1.38,
		"heal": 20,
		"accent": "#38bdf8",
		"desc": "立即回復 20 HP，並提升移動速度 38% 持續 2.5 秒。"
	},
	"swordsman": {
		"name": "旋風重斬",
		"cooldown": 6.0,
		"radius": 108.0,
		"damage_mult": 1.85,
		"knockback": 340.0,
		"accent": "#f97316",
		"desc": "施展 360° 廣域旋風重斬，對周圍敵人造成 1.85 倍傷害與強力擊退。"
	},
	"scout": {
		"name": "疾風連閃",
		"cooldown": 5.5,
		"buff_duration": 3.5,
		"speed_mult": 1.32,
		"dash_distance": 84.0,
		"accent": "#22c55e",
		"desc": "向前疾風突進並獲得 3.5 秒「必然暴擊」與移速 +32% 增益。"
	},
	"wind_mage": {
		"name": "風暴新星",
		"cooldown": 6.5,
		"bolt_count": 6,
		"damage_mult": 1.25,
		"accent": "#38bdf8",
		"desc": "向四周 360° 釋放 6 道穿透風刃法球，壓制包圍的敵人。"
	},
}

const CLASS_SPECS: Dictionary = {
	"novice": {
		"name": "初心者",
		"title": "冒險新手",
		"default_weapon": "class_unarmed",
		"hp_bonus": 0,
		"atk_bonus": 0,
		"speed_mult": 1.0,
		"atk_cd": 0.30,
		"reach": 62.0,
		"dot_thresh": 0.18,
		"knockback": 220.0,
		"crit_chance": 0.05,
		"crit_mult": 1.4,
		"ranged": false,
		"accent": "#94a3b8",
		"summary": "剛踏入冒險的新手，達到 Lv.10 後可選擇轉職方向。"
	},
	"swordsman": {
		"name": "劍士",
		"title": "重裝近戰",
		"default_weapon": "class_sword",
		"hp_bonus": 45,
		"atk_bonus": 6,
		"speed_mult": 1.03,
		"atk_cd": 0.28,
		"reach": 80.0,
		"dot_thresh": -0.15,
		"knockback": 295.0,
		"crit_chance": 0.10,
		"crit_mult": 1.5,
		"ranged": false,
		"accent": "#f97316",
		"summary": "高生命與寬弧近戰重斬，擅長正面迎擊與壓制群怪。"
	},
	"scout": {
		"name": "斥候",
		"title": "疾風暴擊",
		"default_weapon": "class_daggers",
		"hp_bonus": 15,
		"atk_bonus": 3,
		"speed_mult": 1.22,
		"atk_cd": 0.18,
		"reach": 66.0,
		"dot_thresh": 0.10,
		"knockback": 210.0,
		"crit_chance": 0.25,
		"crit_mult": 1.6,
		"ranged": false,
		"accent": "#22c55e",
		"summary": "高移速、極快攻速與高暴擊率，靈活穿梭戰場。"
	},
	"wind_mage": {
		"name": "風術師",
		"title": "遠程風魔",
		"default_weapon": "class_staff",
		"hp_bonus": 10,
		"atk_bonus": 5,
		"speed_mult": 1.06,
		"atk_cd": 0.29,
		"reach": 64.0,
		"dot_thresh": 0.15,
		"knockback": 265.0,
		"crit_chance": 0.12,
		"crit_mult": 1.5,
		"ranged": true,
		"projectile_range": 235.0,
		"projectile_speed": 430.0,
		"accent": "#38bdf8",
		"summary": "以風晶法杖發射遠程穿透風刃法球，在安全距離風箏擊退敵人。"
	},
}

const ITEMS: Dictionary = {
	"class_sword": {
		"name": "劍士長劍",
		"category": "class_weapon",
		"class_default": true,
		"icon": "class_sword",
		"attack": 22,
		"max_stack": 1,
		"desc": "劍士的預設專屬武器，左鍵施展寬弧近戰斬擊。"
	},
	"class_daggers": {
		"name": "斥候雙刀",
		"category": "class_weapon",
		"class_default": true,
		"icon": "class_daggers",
		"attack": 20,
		"max_stack": 1,
		"desc": "斥候的預設專屬雙刃，左鍵發動高暴擊敏捷連斬。"
	},
	"class_staff": {
		"name": "風晶法杖",
		"category": "class_weapon",
		"class_default": true,
		"icon": "class_staff",
		"attack": 21,
		"max_stack": 1,
		"desc": "風術師的預設風晶法杖，左鍵發射遠程穿透風刃法球。"
	},
	"class_unarmed": {
		"name": "空手",
		"category": "class_weapon",
		"class_default": true,
		"icon": "class_unarmed",
		"attack": 12,
		"max_stack": 1,
		"desc": "初心者的赤手空拳，左鍵施展近身拳擊。"
	},
	"starter_warrior": {
		"name": "新手大劍",
		"category": "weapon",
		"slot": "weapon",
		"weapon_category": "雙手武器",
		"class_limit": "novice",
		"level_req": 0,
		"starter_job_hint": "warrior",
		"attack": 10,
		"damage": 10,
		"crit_bonus": 0.10,
		"hit_bonus": 80,
		"icon": "weapon_warrior_greatsword",
		"max_stack": 1,
		"desc": "初心者專用 Lv.0 雙手武器（基礎攻 10／暴率 10%／命中 80）。完成一轉後不可裝備。"
	},
	"starter_ninja": {
		"name": "新手匕首",
		"category": "weapon",
		"slot": "weapon",
		"weapon_category": "短武器",
		"class_limit": "novice",
		"level_req": 0,
		"starter_job_hint": "ninja",
		"attack": 7,
		"damage": 7,
		"crit_bonus": 0.20,
		"hit_bonus": 100,
		"icon": "weapon_ninja_dagger",
		"max_stack": 1,
		"desc": "初心者專用 Lv.0 短武器（基礎攻 7／暴率 20%／命中 100）。完成一轉後不可裝備。"
	},
	"starter_lancer": {
		"name": "新手長槍",
		"category": "weapon",
		"slot": "weapon",
		"weapon_category": "長型武器",
		"class_limit": "novice",
		"level_req": 0,
		"starter_job_hint": "lancer",
		"attack": 5,
		"damage": 5,
		"crit_bonus": 0.25,
		"hit_bonus": 80,
		"icon": "weapon_lancer_lance",
		"max_stack": 1,
		"desc": "初心者專用 Lv.0 長型武器（基礎攻 5／暴率 25%／命中 80）。完成一轉後不可裝備。"
	},
	"starter_mechanist": {
		"name": "新手手槍",
		"category": "weapon",
		"slot": "weapon",
		"weapon_category": "現代射擊武器",
		"class_limit": "novice",
		"level_req": 0,
		"starter_job_hint": "mechanist",
		"attack": 6,
		"damage": 6,
		"crit_bonus": 0.20,
		"hit_bonus": 100,
		"ranged": true,
		"icon": "weapon_mechanist_pistol",
		"max_stack": 1,
		"desc": "初心者專用 Lv.0 現代射擊武器（基礎攻 6／暴率 20%／命中 100）。完成一轉後不可裝備。"
	},
	"starter_druid": {
		"name": "新手短杖",
		"category": "weapon",
		"slot": "weapon",
		"weapon_category": "魔法杖",
		"class_limit": "novice",
		"level_req": 0,
		"starter_job_hint": "druid",
		"attack": 3,
		"damage": 3,
		"crit_bonus": 0.30,
		"hit_bonus": 130,
		"ranged": true,
		"icon": "weapon_druid_wand",
		"max_stack": 1,
		"desc": "初心者專用 Lv.0 魔法杖（基礎攻 3／暴率 30%／命中 130）。完成一轉後不可裝備。"
	},
	"starter_mage": {
		"name": "新手魔法書",
		"category": "weapon",
		"slot": "weapon",
		"weapon_category": "巫師道具",
		"class_limit": "novice",
		"level_req": 0,
		"starter_job_hint": "mage",
		"attack": 3,
		"damage": 3,
		"crit_bonus": 0.30,
		"hit_bonus": 130,
		"ranged": true,
		"icon": "weapon_mage_grimoire",
		"max_stack": 1,
		"desc": "初心者專用 Lv.0 巫師道具（基礎攻 3／暴率 30%／命中 130）。完成一轉後不可裝備。"
	},
	"novice_club": {
		"name": "橡木短棒",
		"category": "weapon",
		"icon": "novice_club",
		"attack": 16,
		"max_stack": 1,
		"desc": "透過打怪或寶箱獲得的結實木棒，適合初心者過渡使用。"
	},
	"novice_dagger": {
		"name": "見習短刀",
		"category": "weapon",
		"icon": "novice_dagger",
		"attack": 19,
		"max_stack": 1,
		"desc": "透過打怪或寶箱獲得的鋒利短刃，出手輕盈俐落。"
	},
	"copper_sword": {
		"name": "銅劍",
		"category": "weapon",
		"icon": "copper_sword",
		"attack": 22,
		"max_stack": 1,
		"desc": "輕巧的銅製短劍，對洞穴史萊姆造成高傷害。"
	},
	"iron_sword": {
		"name": "鐵劍",
		"category": "weapon",
		"icon": "iron_sword",
		"attack": 36,
		"max_stack": 1,
		"desc": "鋒利的鐵製長劍，能迅速擊潰橘色與紫晶強敵。"
	},
	"scimitar": {
		"name": "彎刀",
		"category": "weapon",
		"icon": "scimitar",
		"attack": 28,
		"damage": 28,
		"attack_cooldown": 0.24,
		"attack_range": 60.0,
		"knockback": 210.0,
		"crit_bonus": 0.12,
		"max_stack": 1,
		"desc": "輕快的弧形單手彎刀，攻速與暴擊率俱佳。"
	},
	"battle_axe": {
		"name": "單手戰斧",
		"category": "weapon",
		"icon": "battle_axe",
		"attack": 42,
		"damage": 42,
		"attack_cooldown": 0.36,
		"attack_range": 62.0,
		"knockback": 310.0,
		"max_stack": 1,
		"desc": "沉重剛猛的單手戰斧，擁有極高斬擊傷害與強力擊退。"
	},
	"round_shield": {
		"name": "圓盾",
		"category": "equipment",
		"slot": "off_hand",
		"icon": "round_shield",
		"defense_bonus": 4,
		"max_stack": 1,
		"desc": "鐵箍加固的木質副手圓盾，攜帶時提供防禦 +4。"
	},
	"slime_gel": {
		"name": "史萊姆凝膠",
		"category": "material",
		"icon": "item_slime_gel",
		"max_stack": 99,
		"desc": "史萊姆身上掉落的濃稠黏液，可在補給商人處換取金幣。"
	},
	"slime_core": {
		"name": "史萊姆結晶",
		"category": "material",
		"icon": "item_slime_core",
		"max_stack": 99,
		"desc": "強大史萊姆體內凝聚的稀有魔力結晶，可在補給商人處高價出售。"
	},
	"berry": {
		"name": "發光漿果",
		"category": "consumable",
		"icon": "item_berry",
		"heal": 30,
		"max_stack": 99,
		"desc": "使用可恢復 30 點生命值。"
	},
	"hp_potion": {
		"name": "小型生命藥水",
		"category": "consumable",
		"icon": "item_hp_potion",
		"heal": 55,
		"max_stack": 20,
		"desc": "透過打怪、寶箱或商店取得的紅色藥水，使用可恢復 55 點生命值。"
	},
	"high_potion": {
		"name": "精良回復藥水",
		"category": "consumable",
		"icon": "item_high_potion",
		"heal": 100,
		"max_stack": 20,
		"desc": "蘊含史萊姆結晶精華的濃縮藥劑，使用可恢復 100 點生命值。"
	},
	"gold_coin": {
		"name": "金幣",
		"category": "currency",
		"icon": "item_gold_coin",
		"max_stack": 999,
		"desc": "冒險世界通用的金幣，拾取後直接計入角色錢包。"
	},
	"core_shard": {
		"name": "遠古核心碎片",
		"category": "material",
		"icon": "item_core_shard",
		"max_stack": 99,
		"desc": "蘊含地心能量的結晶，可用來喚醒遠古核心。"
	}
}

const SHOP_STOCK: Array = [
	{"id": "berry", "amount": 1, "price": 15, "tag": "補給"},
	{"id": "hp_potion", "amount": 1, "price": 35, "tag": "補給"},
	{"id": "high_potion", "amount": 1, "price": 80, "tag": "補給"},
	{"id": "novice_club", "amount": 1, "price": 55, "tag": "武器"},
	{"id": "novice_dagger", "amount": 1, "price": 75, "tag": "武器"},
]

const SELL_PRICES: Dictionary = {
	"slime_gel": 4,
	"berry": 6,
	"slime_core": 25,
	"core_shard": 60,
	"hp_potion": 15,
	"high_potion": 35,
	"novice_club": 22,
	"novice_dagger": 32,
	"copper_sword": 45,
	"iron_sword": 85,
	"scimitar": 62,
	"battle_axe": 105,
	"round_shield": 55,
}

func get_sell_price(id: String) -> int:
	var info := get_item(id)
	if info.is_empty() or bool(info.get("class_default", false)) or str(info.get("category", "")) == "currency":
		return 0
	return maxi(1, int(SELL_PRICES.get(id, 5)))

func get_item(id: String) -> Dictionary:
	return ITEMS.get(id, {})

func get_item_name(id: String) -> String:
	return str(ITEMS.get(id, {}).get("name", id))

func get_class_spec(job_id: String) -> Dictionary:
	if CLASS_SPECS.has(job_id):
		return CLASS_SPECS[job_id]
	return CLASS_SPECS["novice"]

func get_active_skill(job_id: String) -> Dictionary:
	if ACTIVE_SKILLS.has(job_id):
		return ACTIVE_SKILLS[job_id]
	return ACTIVE_SKILLS["novice"]

func is_advanced_job(job_id: String) -> bool:
	return job_id in ADVANCED_JOBS

func is_starter_weapon(item_id: String) -> bool:
	return item_id in STARTER_WEAPON_IDS

func get_starter_weapons() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for wid: String in STARTER_WEAPON_IDS:
		var entry: Dictionary = ITEMS[wid].duplicate(true)
		entry["id"] = wid
		result.append(entry)
	return result

func get_category_label(category: String) -> String:
	match category:
		"class_weapon":
			return "職業武器"
		"weapon":
			return "武器"
		"equipment":
			return "裝備"
		"consumable":
			return "消耗品"
		"material":
			return "材料"
		"currency":
			return "貨幣"
		_:
			return "其他"

func get_category_sort_order(category: String) -> int:
	var priority := ["class_weapon", "weapon", "equipment", "consumable", "material", "currency"].find(category)
	return priority if priority >= 0 else 99
