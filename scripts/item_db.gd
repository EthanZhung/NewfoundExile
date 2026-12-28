extends Node

const JOB_ADVANCE_LEVEL := 10
const JobSystemScript = preload("res://scripts/core/job_system.gd")
const ADVANCED_JOBS: Array[String] = JobSystemScript.ADVANCED_JOBS
const LEGACY_TO_V2_JOB: Dictionary = {
	"swordsman": "warrior",
	"scout": "ninja",
	"wind_mage": "mage",
}
const STARTER_WEAPON_IDS: Array[String] = ["starter_warrior", "starter_ninja", "starter_lancer", "starter_mechanist", "starter_druid", "starter_mage"]
const V2_WEAPON_IDS: Array[String] = [
	"weapon_warrior_greatsword", "weapon_warrior_greataxe", "weapon_warrior_warhammer",
	"weapon_ninja_dagger", "weapon_ninja_shuriken",
	"weapon_lancer_lance", "weapon_lancer_spear",
	"weapon_mechanist_pistol", "weapon_mechanist_cannon", "weapon_mechanist_smg",
	"weapon_druid_wand", "weapon_druid_staff",
	"weapon_mage_grimoire", "weapon_mage_orb",
]
const V2_ARMOR_ACCESSORY_IDS: Array[String] = [
	"eq_armor", "eq_pants", "eq_boots", "eq_gloves", "eq_earring", "eq_ring",
]
const RARITY_SELL_MULTS: Dictionary = {
	"common": 1.0,
	"uncommon": 1.4,
	"rare": 2.0,
	"epic": 3.0,
	"unique": 4.5,
	"legendary": 6.5,
	"ancient": 10.0,
}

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
	"warrior": {
		"name": "橫掃",
		"cooldown": 5.0,
		"radius": 125.0,
		"damage_mult": 2.0,
		"knockback": 300.0,
		"accent": "#f59e0b",
		"desc": "揮舞雙手武器斬擊前方 135 度，對範圍內敵人造成 2.0 倍傷害。"
	},
	"ninja": {
		"name": "雙重打擊",
		"cooldown": 2.5,
		"reach": 84.0,
		"hits": 2,
		"damage_mult": 0.95,
		"knockback": 180.0,
		"accent": "#a7a2fa",
		"desc": "揮舞短武器快速連續斬擊前方目標 2 次，每段造成 0.95 倍傷害。"
	},
	"lancer": {
		"name": "突刺",
		"cooldown": 2.5,
		"reach": 135.0,
		"damage_mult": 1.5,
		"knockback": 260.0,
		"accent": "#e1d580",
		"desc": "持長型武器向前直線貫通刺擊，造成 1.5 倍傷害並擊退敵人。"
	},
	"mechanist": {
		"name": "雙重射擊",
		"cooldown": 2.0,
		"bolt_count": 2,
		"damage_mult": 0.9,
		"accent": "#f0ba72",
		"desc": "迅速向瞄準方向連射 2 發強化彈藥，每發造成 0.9 倍傷害。"
	},
	"druid": {
		"name": "治療術",
		"cooldown": 3.0,
		"radius": 220.0,
		"accent": "#8be6a2",
		"desc": "以自然之力治療自身與周圍友軍，回復量等於自身攻擊力。"
	},
	"mage": {
		"name": "連鎖閃電",
		"cooldown": 3.5,
		"range": 280.0,
		"chain_radius": 160.0,
		"damage_mult": 1.8,
		"accent": "#d6a3fb",
		"desc": "釋放高壓雷電攻擊目標並彈射至鄰近敵人，造成 1.8 倍傷害。"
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
	"warrior": {
		"name": "劍士",
		"title": "雙手重武",
		"weapon_category": "雙手武器",
		"default_weapon": "class_greatsword",
		"hp_bonus": 45,
		"atk_bonus": 6,
		"speed_mult": 1.02,
		"atk_cd": 0.42,
		"reach": 84.0,
		"dot_thresh": -0.15,
		"knockback": 300.0,
		"crit_chance": 0.10,
		"crit_mult": 1.5,
		"ranged": false,
		"accent": "#fb927d",
		"summary": "使用雙手大劍、大斧與大錘，擁有高生命與大範圍正面壓制能力。"
	},
	"ninja": {
		"name": "忍者",
		"title": "短刃疾影",
		"weapon_category": "短武器",
		"default_weapon": "class_ninja_dagger",
		"hp_bonus": 15,
		"atk_bonus": 4,
		"speed_mult": 1.20,
		"atk_cd": 0.20,
		"reach": 66.0,
		"dot_thresh": 0.10,
		"knockback": 205.0,
		"crit_chance": 0.20,
		"crit_mult": 1.6,
		"ranged": false,
		"accent": "#a7a2fa",
		"summary": "使用匕首與飛鏢，具備高移速、高命中與高暴擊連斬。"
	},
	"lancer": {
		"name": "槍騎兵",
		"title": "長槍突刺",
		"weapon_category": "長型武器",
		"default_weapon": "class_lancer_lance",
		"hp_bonus": 30,
		"atk_bonus": 5,
		"speed_mult": 1.08,
		"atk_cd": 0.27,
		"reach": 96.0,
		"dot_thresh": 0.20,
		"knockback": 270.0,
		"crit_chance": 0.25,
		"crit_mult": 1.55,
		"ranged": false,
		"accent": "#e1d580",
		"summary": "使用長槍與長矛，憑藉超長突刺距離與高暴擊率主導中距戰場。"
	},
	"mechanist": {
		"name": "機械師",
		"title": "現代火器",
		"weapon_category": "現代射擊武器",
		"default_weapon": "class_mechanist_pistol",
		"hp_bonus": 20,
		"atk_bonus": 4,
		"speed_mult": 1.06,
		"atk_cd": 0.25,
		"reach": 64.0,
		"dot_thresh": 0.15,
		"knockback": 215.0,
		"crit_chance": 0.20,
		"crit_mult": 1.5,
		"ranged": true,
		"projectile_range": 270.0,
		"projectile_speed": 480.0,
		"accent": "#f0ba72",
		"summary": "使用手槍、火炮與衝鋒槍，擅長穩定遠程射擊與機械火力支援。"
	},
	"druid": {
		"name": "德魯伊",
		"title": "自然守護",
		"weapon_category": "魔法杖",
		"default_weapon": "class_druid_staff",
		"hp_bonus": 25,
		"atk_bonus": 3,
		"speed_mult": 1.05,
		"atk_cd": 0.28,
		"reach": 64.0,
		"dot_thresh": 0.15,
		"knockback": 230.0,
		"crit_chance": 0.30,
		"crit_mult": 1.5,
		"ranged": true,
		"projectile_range": 260.0,
		"projectile_speed": 440.0,
		"accent": "#8be6a2",
		"summary": "使用短杖與長杖施放魔法彈，能以自然之力治療與守護隊友。"
	},
	"mage": {
		"name": "魔法師",
		"title": "元素奧術",
		"weapon_category": "巫師道具",
		"default_weapon": "class_mage_grimoire",
		"hp_bonus": 10,
		"atk_bonus": 5,
		"speed_mult": 1.05,
		"atk_cd": 0.28,
		"reach": 64.0,
		"dot_thresh": 0.15,
		"knockback": 245.0,
		"crit_chance": 0.30,
		"crit_mult": 1.55,
		"ranged": true,
		"projectile_range": 265.0,
		"projectile_speed": 440.0,
		"accent": "#d6a3fb",
		"summary": "使用魔法書與魔法球施放冰霜彈與高爆發範圍元素法術。"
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
	"class_greatsword": {
		"name": "劍士大劍",
		"category": "class_weapon",
		"class_default": true,
		"weapon_category": "雙手武器",
		"icon": "weapon_warrior_greatsword",
		"attack": 18,
		"crit_bonus": 0.10,
		"hit_bonus": 80,
		"max_stack": 1,
		"desc": "劍士專屬雙手大劍，左鍵施展寬弧重斬。"
	},
	"class_ninja_dagger": {
		"name": "忍者匕首",
		"category": "class_weapon",
		"class_default": true,
		"weapon_category": "短武器",
		"icon": "weapon_ninja_dagger",
		"attack": 14,
		"crit_bonus": 0.20,
		"hit_bonus": 100,
		"max_stack": 1,
		"desc": "忍者專屬短刃，出手極快且擁有高暴擊與高命中。"
	},
	"class_lancer_lance": {
		"name": "騎士長槍",
		"category": "class_weapon",
		"class_default": true,
		"weapon_category": "長型武器",
		"icon": "weapon_lancer_lance",
		"attack": 13,
		"crit_bonus": 0.25,
		"hit_bonus": 80,
		"max_stack": 1,
		"desc": "槍騎兵專屬長槍，具備優秀中距離直線刺擊範圍。"
	},
	"class_mechanist_pistol": {
		"name": "機械手槍",
		"category": "class_weapon",
		"class_default": true,
		"weapon_category": "現代射擊武器",
		"icon": "weapon_mechanist_pistol",
		"attack": 13,
		"crit_bonus": 0.20,
		"hit_bonus": 100,
		"ranged": true,
		"max_stack": 1,
		"desc": "機械師專屬制式手槍，可於中遠距離精準射擊。"
	},
	"class_druid_staff": {
		"name": "自然法杖",
		"category": "class_weapon",
		"class_default": true,
		"weapon_category": "魔法杖",
		"icon": "weapon_druid_staff",
		"attack": 11,
		"crit_bonus": 0.30,
		"hit_bonus": 130,
		"ranged": true,
		"max_stack": 1,
		"desc": "德魯伊專屬魔法杖，左鍵發射自然魔法彈。"
	},
	"class_mage_grimoire": {
		"name": "星輝魔法書",
		"category": "class_weapon",
		"class_default": true,
		"weapon_category": "巫師道具",
		"icon": "weapon_mage_grimoire",
		"attack": 11,
		"crit_bonus": 0.30,
		"hit_bonus": 130,
		"ranged": true,
		"max_stack": 1,
		"desc": "魔法師專屬巫師道具，左鍵施放冰霜彈攻擊敵人。"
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
	"weapon_warrior_greatsword": {
		"name": "雙手大劍",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "warrior",
		"weapon_category": "雙手武器",
		"attack": 10,
		"damage": 10,
		"crit_bonus": 0.10,
		"hit_bonus": 80,
		"ranged": false,
		"icon": "weapon_warrior_greatsword",
		"max_stack": 1,
		"desc": "劍士專屬雙手大劍，具備厚重揮砍威力。"
	},
	"weapon_warrior_greataxe": {
		"name": "重型戰斧",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "warrior",
		"weapon_category": "雙手武器",
		"attack": 10,
		"damage": 10,
		"crit_bonus": 0.10,
		"hit_bonus": 80,
		"ranged": false,
		"icon": "weapon_warrior_greataxe",
		"max_stack": 1,
		"desc": "劍士專屬雙手大斧，擅長正面劈裂重甲。"
	},
	"weapon_warrior_warhammer": {
		"name": "破甲戰錘",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "warrior",
		"weapon_category": "雙手武器",
		"attack": 10,
		"damage": 10,
		"crit_bonus": 0.10,
		"hit_bonus": 80,
		"ranged": false,
		"icon": "weapon_warrior_warhammer",
		"max_stack": 1,
		"desc": "劍士專屬雙手大錘，每次重擊皆具強大壓制力。"
	},
	"weapon_ninja_dagger": {
		"name": "影刃匕首",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "ninja",
		"weapon_category": "短武器",
		"attack": 7,
		"damage": 7,
		"crit_bonus": 0.20,
		"hit_bonus": 100,
		"ranged": false,
		"icon": "weapon_ninja_dagger",
		"max_stack": 1,
		"desc": "忍者專屬短刃，出手迅捷且暴擊出眾。"
	},
	"weapon_ninja_shuriken": {
		"name": "十字飛鏢",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "ninja",
		"weapon_category": "短武器",
		"attack": 7,
		"damage": 7,
		"crit_bonus": 0.20,
		"hit_bonus": 100,
		"ranged": false,
		"icon": "weapon_ninja_shuriken",
		"max_stack": 1,
		"desc": "忍者專屬飛鏢，輕巧銳利且命中精準。"
	},
	"weapon_lancer_lance": {
		"name": "蒼風長槍",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "lancer",
		"weapon_category": "長型武器",
		"attack": 5,
		"damage": 5,
		"crit_bonus": 0.25,
		"hit_bonus": 80,
		"ranged": false,
		"icon": "weapon_lancer_lance",
		"max_stack": 1,
		"desc": "槍騎兵專屬長槍，突刺射程長且暴擊率高。"
	},
	"weapon_lancer_spear": {
		"name": "貫穿長矛",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "lancer",
		"weapon_category": "長型武器",
		"attack": 5,
		"damage": 5,
		"crit_bonus": 0.25,
		"hit_bonus": 80,
		"ranged": false,
		"icon": "weapon_lancer_spear",
		"max_stack": 1,
		"desc": "槍騎兵專屬長矛，兼具中距穿刺與穩定破陣能力。"
	},
	"weapon_mechanist_pistol": {
		"name": "連發手槍",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "mechanist",
		"weapon_category": "現代射擊武器",
		"attack": 6,
		"damage": 6,
		"crit_bonus": 0.20,
		"hit_bonus": 100,
		"ranged": true,
		"icon": "weapon_mechanist_pistol",
		"max_stack": 1,
		"desc": "機械師專屬手槍，遠程射擊靈活精準。"
	},
	"weapon_mechanist_cannon": {
		"name": "重型火炮",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "mechanist",
		"weapon_category": "現代射擊武器",
		"attack": 6,
		"damage": 6,
		"crit_bonus": 0.20,
		"hit_bonus": 100,
		"ranged": true,
		"icon": "weapon_mechanist_cannon",
		"max_stack": 1,
		"desc": "機械師專屬火炮，發射高壓能量彈幕壓制敵陣。"
	},
	"weapon_mechanist_smg": {
		"name": "銅輪衝鋒槍",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "mechanist",
		"weapon_category": "現代射擊武器",
		"attack": 6,
		"damage": 6,
		"crit_bonus": 0.20,
		"hit_bonus": 100,
		"ranged": true,
		"icon": "weapon_mechanist_smg",
		"max_stack": 1,
		"desc": "機械師專屬衝鋒槍，提供穩定高頻遠程火力。"
	},
	"weapon_druid_wand": {
		"name": "翡翠短杖",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "druid",
		"weapon_category": "魔法杖",
		"attack": 3,
		"damage": 3,
		"crit_bonus": 0.30,
		"hit_bonus": 130,
		"ranged": true,
		"icon": "weapon_druid_wand",
		"max_stack": 1,
		"desc": "德魯伊專屬短杖，凝聚森林魔力施放遠程法彈。"
	},
	"weapon_druid_staff": {
		"name": "古木長杖",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "druid",
		"weapon_category": "魔法杖",
		"attack": 3,
		"damage": 3,
		"crit_bonus": 0.30,
		"hit_bonus": 130,
		"ranged": true,
		"icon": "weapon_druid_staff",
		"max_stack": 1,
		"desc": "德魯伊專屬長杖，擁有高命中與自然魔力共鳴。"
	},
	"weapon_mage_grimoire": {
		"name": "星輝魔法書",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "mage",
		"weapon_category": "巫師道具",
		"attack": 3,
		"damage": 3,
		"crit_bonus": 0.30,
		"hit_bonus": 130,
		"ranged": true,
		"icon": "weapon_mage_grimoire",
		"max_stack": 1,
		"desc": "魔法師專屬魔法書，引導元素奧術釋放遠程法擊。"
	},
	"weapon_mage_orb": {
		"name": "星辰魔法球",
		"category": "weapon",
		"slot": "weapon",
		"job_limit": "mage",
		"weapon_category": "巫師道具",
		"attack": 3,
		"damage": 3,
		"crit_bonus": 0.30,
		"hit_bonus": 130,
		"ranged": true,
		"icon": "weapon_mage_orb",
		"max_stack": 1,
		"desc": "魔法師專屬魔法球，匯聚星光大幅提升暴擊與命中。"
	},
	"eq_armor": {
		"name": "冒險胸甲",
		"category": "equipment",
		"slot": "armor",
		"class_restricted": false,
		"icon": "equip_slot_armor",
		"max_stack": 1,
		"desc": "全職業通用防具，提供最大生命、防禦力與迴避值加成。"
	},
	"eq_pants": {
		"name": "冒險護腿",
		"category": "equipment",
		"slot": "pants",
		"class_restricted": false,
		"icon": "equip_slot_pants",
		"max_stack": 1,
		"desc": "全職業通用防具，提供最大生命、防禦力與迴避值加成。"
	},
	"eq_boots": {
		"name": "冒險戰靴",
		"category": "equipment",
		"slot": "boots",
		"class_restricted": false,
		"icon": "equip_slot_boots",
		"max_stack": 1,
		"desc": "全職業通用防具，提供防禦力與迴避值加成。"
	},
	"eq_gloves": {
		"name": "冒險護手",
		"category": "equipment",
		"slot": "gloves",
		"class_restricted": false,
		"icon": "equip_slot_gloves",
		"max_stack": 1,
		"desc": "全職業通用防具，提供攻擊力、防禦力與迴避值加成。"
	},
	"eq_earring": {
		"name": "星光耳環",
		"category": "equipment",
		"slot": "earring",
		"class_restricted": false,
		"icon": "equip_slot_earring",
		"max_stack": 1,
		"desc": "全職業通用飾品，提供命中值與迴避值加成。"
	},
	"eq_ring": {
		"name": "秘銀戒指",
		"category": "equipment",
		"slot": "ring",
		"class_restricted": false,
		"icon": "equip_slot_ring",
		"max_stack": 1,
		"desc": "全職業通用飾品，提供攻擊力與命中值加成。"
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
	},
	# ENH-001: dropped by monsters (loot_config.json enhancement_stone_drop), spent in the
	# O forge panel. A high stack limit because +41 and up costs 16+ stones per step.
	"enhancement_stone": {
		"name": "強化石",
		"category": "material",
		"icon": "item_enhancement_stone",
		"max_stack": 999,
		"desc": "打倒怪物有機率掉落。按強化鍛造鍵（預設 O）可消耗強化石與金幣強化裝備，100% 成功、不會降級或損壞。"
	},
	# DIS-001: from dismantling gear; AFX-004 spends it to reroll potential in the forge window.
	"reforge_stone": {
		"name": "潛能重鑄石",
		"category": "material",
		"icon": "item_reforge_stone",
		"max_stack": 999,
		"desc": "分解裝備取得。按強化鍛造鍵（預設 O）開啟「潛能重鑄」，可換掉未鎖定的潛能。"
	},
	# AFX-002: sold by every merchant and dropped by monsters (loot_config.json
	# magnifier_drop_chance); one is spent per appraisal in the backpack.
	"magnifier": {
		"name": "放大鏡",
		"category": "material",
		"icon": "item_appraisal_magnifier",
		"max_stack": 99,
		"desc": "鑑定未鑑定裝備用。在背包選取標有「？」的裝備後按「鑑定」，每次消耗 1 個。"
	},
	# DUN-001: dropped by monsters (loot_config.json atlas_drop_chance), spent at the atlas portal.
	"dungeon_atlas": {
		"name": "輿圖",
		"category": "material",
		"icon": "item_dungeon_atlas",
		"max_stack": 99,
		"desc": "打倒怪物有機率掉落。在星環城中央的輿圖傳送門消耗 1 張，開啟一座隨機副本。"
	}
}

const SHOP_STOCK: Array = [
	{"id": "berry", "amount": 1, "price": 15, "tag": "補給"},
	{"id": "hp_potion", "amount": 1, "price": 35, "tag": "補給"},
	{"id": "high_potion", "amount": 1, "price": 80, "tag": "補給"},
	{"id": "magnifier", "amount": 1, "price": 50, "tag": "鑑定"}, # price: get_shop_stock()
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
	"magnifier": 20,
	"dungeon_atlas": 40,
	"novice_club": 22,
	"novice_dagger": 32,
	"copper_sword": 45,
	"iron_sword": 85,
	"scimitar": 62,
	"battle_axe": 105,
	"round_shield": 55,
	"weapon_warrior_greatsword": 45,
	"weapon_warrior_greataxe": 45,
	"weapon_warrior_warhammer": 45,
	"weapon_ninja_dagger": 45,
	"weapon_ninja_shuriken": 45,
	"weapon_lancer_lance": 45,
	"weapon_lancer_spear": 45,
	"weapon_mechanist_pistol": 45,
	"weapon_mechanist_cannon": 45,
	"weapon_mechanist_smg": 45,
	"weapon_druid_wand": 45,
	"weapon_druid_staff": 45,
	"weapon_mage_grimoire": 45,
	"weapon_mage_orb": 45,
	"eq_armor": 38,
	"eq_pants": 36,
	"eq_boots": 32,
	"eq_gloves": 34,
	"eq_earring": 35,
	"eq_ring": 35,
}

## Merchant stock with the prices that are set in config filled in.
func get_shop_stock() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for offer: Dictionary in SHOP_STOCK:
		var row := offer.duplicate()
		if str(row["id"]) == "magnifier":
			row["price"] = load("res://scripts/equipment/appraisal.gd").shop_price()
		out.append(row)
	return out

func get_sell_price(id: String) -> int:
	var info := get_item(id)
	if info.is_empty() or bool(info.get("class_default", false)) or str(info.get("category", "")) == "currency":
		return 0
	return maxi(1, int(SELL_PRICES.get(id, 5)))

func get_sell_price_for_entry(entry: Dictionary) -> int:
	if entry.is_empty():
		return 0
	var item_id := str(entry.get("id", ""))
	var base := get_sell_price(item_id)
	if base <= 0:
		return 0
	if not entry.has("rarity") and not entry.has("instance_id"):
		return base
	var rarity_id := str(entry.get("rarity", "common"))
	var mult := float(RARITY_SELL_MULTS.get(rarity_id, 1.0))
	var lv := maxi(0, int(entry.get("level", 1)))
	var lv_mult := 1.0 + float(lv) * 0.08
	return maxi(1, roundi(float(base) * lv_mult * mult))

func get_equipment_templates_for_slot(slot_id: String, job_filter: String = "") -> Array[String]:
	var out: Array[String] = []
	if slot_id == "weapon":
		var norm_job := JobSystemScript.normalize_job_id(job_filter) if not job_filter.is_empty() else ""
		for wid: String in V2_WEAPON_IDS:
			var info: Dictionary = ITEMS.get(wid, {})
			if norm_job.is_empty() or norm_job == "novice" or str(info.get("job_limit", "")) == norm_job:
				out.append(wid)
		return out
	for eid: String in V2_ARMOR_ACCESSORY_IDS:
		var info: Dictionary = ITEMS.get(eid, {})
		if str(info.get("slot", "")) == slot_id:
			out.append(eid)
	return out

func get_item(id: String) -> Dictionary:
	return ITEMS.get(id, {})

func get_item_name(id: String) -> String:
	return str(ITEMS.get(id, {}).get("name", id))

func get_class_spec(job_id: String) -> Dictionary:
	if CLASS_SPECS.has(job_id):
		var out: Dictionary = (CLASS_SPECS[job_id] as Dictionary).duplicate(true)
		if job_id == "novice" or job_id in ADVANCED_JOBS:
			var info := JobSystemScript.get_weapon_category_info(job_id)
			if not str(info.get("weapon_category", "")).is_empty():
				out["name"] = str(info.get("name", out.get("name", job_id)))
				out["weapon_category"] = str(info.get("weapon_category", out.get("weapon_category", "")))
				out["weapon_examples"] = info.get("weapon_examples", [])
				out["base_weapon_attack"] = int(info.get("base_weapon_attack", 0))
				out["base_weapon_hit"] = int(info.get("base_weapon_hit", 0))
				out["crit_chance"] = float(info.get("base_weapon_crit_rate", out.get("crit_chance", 0.05)))
				out["village_scene_id"] = str(info.get("village_scene_id", ""))
				out["region_id"] = str(info.get("region_id", ""))
				out["basic_skill_id"] = str(info.get("basic_skill_id", ""))
				out["tier_skills"] = info.get("tier_skills", {})
		return out
	return get_class_spec("novice")

func get_job_weapon_category(job_id: String) -> Dictionary:
	return JobSystemScript.get_weapon_category_info(job_id)

func get_starter_weapon_for_job(job_id: String) -> String:
	var norm := normalize_v2_job(job_id)
	var wid := "starter_" + norm
	return wid if wid in STARTER_WEAPON_IDS else ""

func get_active_skill(job_id: String) -> Dictionary:
	if ACTIVE_SKILLS.has(job_id):
		return ACTIVE_SKILLS[job_id]
	return ACTIVE_SKILLS["novice"]

func is_advanced_job(job_id: String) -> bool:
	return JobSystemScript.is_advanced_job(job_id)

func normalize_v2_job(job_id: String) -> String:
	return JobSystemScript.normalize_job_id(job_id)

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
