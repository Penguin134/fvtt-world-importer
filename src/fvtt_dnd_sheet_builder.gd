extends RefCounted

const _MAX_CARDS: int = 64
const _CARD_SYNC_BUDGET_BYTES: int = 35 * 1024
const _MAX_TRAITS: int = 32
const _MAX_ACTIONS: int = 32

const _ABILITIES: Array[String] = ["str", "dex", "con", "int", "wis", "cha"]
const _ABILITY_LABELS: Dictionary = {
	"str": "力量",
	"dex": "敏捷",
	"con": "体质",
	"int": "智力",
	"wis": "感知",
	"cha": "魅力",
}
const _STANDARD_SKILLS: Array = [
	["运动", "str", "ath"],
	["特技", "dex", "acr"],
	["巧手", "dex", "slt"],
	["隐匿", "dex", "ste"],
	["调查", "int", "inv"],
	["奥秘", "int", "arc"],
	["历史", "int", "his"],
	["自然", "int", "nat"],
	["宗教", "int", "rel"],
	["察觉", "wis", "prc"],
	["洞悉", "wis", "ins"],
	["驯兽", "wis", "ani"],
	["医药", "wis", "med"],
	["求生", "wis", "sur"],
	["游说", "cha", "per"],
	["欺瞒", "cha", "dec"],
	["威吓", "cha", "itm"],
	["表演", "cha", "prf"],
]
const _FVTT_SKILL_ZH: Dictionary = {
	"ath": "运动",
	"acr": "特技",
	"slt": "巧手",
	"ste": "隐匿",
	"inv": "调查",
	"arc": "奥秘",
	"his": "历史",
	"nat": "自然",
	"rel": "宗教",
	"prc": "察觉",
	"ins": "洞悉",
	"ani": "驯兽",
	"med": "医药",
	"sur": "求生",
	"per": "游说",
	"dec": "欺瞒",
	"itm": "威吓",
	"prf": "表演",
}
const _FVTT_SKILL_AB: Dictionary = {
	"ath": "str",
	"acr": "dex",
	"slt": "dex",
	"ste": "dex",
	"inv": "int",
	"arc": "int",
	"his": "int",
	"nat": "int",
	"rel": "int",
	"prc": "wis",
	"ins": "wis",
	"ani": "wis",
	"med": "wis",
	"sur": "wis",
	"per": "cha",
	"dec": "cha",
	"itm": "cha",
	"prf": "cha",
}
const _SIZE_CODE_EN: Dictionary = {
	"tiny": "Tiny",
	"t": "Tiny",
	"sm": "Small",
	"s": "Small",
	"med": "Medium",
	"m": "Medium",
	"lg": "Large",
	"l": "Large",
	"huge": "Huge",
	"h": "Huge",
	"grg": "Gargantuan",
	"g": "Gargantuan",
}
const _SIZE_EN_ZH: Dictionary = {
	"Tiny": "微型",
	"Small": "小型",
	"Medium": "中型",
	"Large": "大型",
	"Huge": "巨型",
	"Gargantuan": "超巨型",
}
const _TYPE_MAP_ZH: Dictionary = {
	"humanoid": "类人",
	"undead": "不死",
	"dragon": "巨龙",
	"fiend": "邪魔",
	"beast": "野兽",
	"construct": "构装",
	"aberration": "异怪",
	"giant": "巨人",
	"monstrosity": "怪兽",
	"elemental": "元素",
	"fey": "精类",
	"celestial": "天界",
	"ooze": "泥怪",
	"plant": "植物",
	"vehicle": "载具",
}
const _DAMAGE_TYPE_ZH: Dictionary = {
	"acid": "强酸",
	"bludgeoning": "钝击",
	"cold": "寒冷",
	"fire": "火焰",
	"force": "力场",
	"lightning": "闪电",
	"necrotic": "黯蚀",
	"piercing": "穿刺",
	"poison": "毒素",
	"psychic": "心灵",
	"radiant": "光耀",
	"slashing": "挥砍",
	"thunder": "雷鸣",
}
const _CONDITION_ZH: Dictionary = {
	"blinded": "目盲",
	"charmed": "魅惑",
	"deafened": "耳聋",
	"exhaustion": "力竭",
	"frightened": "恐慌",
	"grappled": "受擒",
	"incapacitated": "失能",
	"invisible": "隐形",
	"paralyzed": "麻痹",
	"petrified": "石化",
	"poisoned": "中毒",
	"prone": "倒地",
	"restrained": "束缚",
	"stunned": "震慑",
	"unconscious": "昏迷",
}


static func _num(base_val: int) -> Dictionary:
	return {"base": base_val, "auto": null, "override": null}


static func _parse_int64_str(s: String) -> Variant:
	var t: String = s.strip_edges()
	if t.is_empty():
		return null
	var negative: bool = false
	var idx: int = 0
	var first_ch: int = t.unicode_at(0)
	if first_ch == 45:
		negative = true
		idx = 1
	elif first_ch == 43:
		idx = 1
	var n: int = t.length()
	if idx >= n:
		return null
	for i: int in range(idx, n):
		var c: int = t.unicode_at(i)
		if c < 48 or c > 57:
			return null
	while idx < n and t.unicode_at(idx) == 48:
		idx += 1
	if idx == n:
		return 0
	var digits: String = t.substr(idx)
	var dlen: int = digits.length()
	if dlen > 19:
		return null
	if dlen == 19:
		var limit: String = "9223372036854775808" if negative else "9223372036854775807"
		if digits > limit:
			return null
		if negative and digits == "9223372036854775808":
			return -9223372036854775807 - 1
	var mag: int = int(digits)
	return -mag if negative else mag


static func _to_int(v: Variant, fallback: int = 0) -> int:
	if v == null:
		return fallback
	var t: int = typeof(v)
	if t == TYPE_INT:
		return int(v)
	if t == TYPE_FLOAT:
		var f: float = float(v)
		if is_finite(f) and f >= -9223372036854775808.0 and f < 9223372036854775808.0:
			return int(f)
		return fallback
	if t == TYPE_STRING:
		var s: String = str(v).strip_edges()
		var parsed_i64: Variant = _parse_int64_str(s)
		if parsed_i64 != null:
			return int(parsed_i64)
		if s.is_valid_int():
			return fallback
		if s.is_valid_float():
			var fs: float = s.to_float()
			if is_finite(fs) and fs >= -9223372036854775808.0 and fs < 9223372036854775808.0:
				return int(fs)
	return fallback


static func _to_float(v: Variant, fallback: float = 0.0) -> float:
	if v == null:
		return fallback
	var t: int = typeof(v)
	if t == TYPE_INT:
		return float(v)
	if t == TYPE_FLOAT:
		var f: float = float(v)
		return f if is_finite(f) else fallback
	if t == TYPE_STRING:
		var s: String = str(v).strip_edges()
		if s.is_valid_float():
			var fs: float = s.to_float()
			return fs if is_finite(fs) else fallback
	return fallback


static func _is_ascii_text(s: String) -> bool:
	if s.is_empty():
		return false
	for i: int in range(s.length()):
		if s.unicode_at(i) > 127:
			return false
	return true


static func _is_valid_uid32(value: String) -> bool:
	return value.length() == 32 and value.is_valid_hex_number(false) and value.to_lower() == value


static func _sanitize_data(value: Variant, depth: int = 0) -> Variant:
	if depth >= 32:
		if value is Dictionary:
			return {}
		if value is Array:
			return []
		if typeof(value) in [TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING]:
			return value
		if value is float:
			return float(value) if is_finite(float(value)) else 0.0
		return str(value)
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return value
		TYPE_STRING_NAME, TYPE_NODE_PATH:
			return str(value)
		TYPE_FLOAT:
			var f: float = float(value)
			return f if is_finite(f) else 0.0
		TYPE_ARRAY:
			var out_arr: Array = []
			for item: Variant in value as Array:
				out_arr.append(_sanitize_data(item, depth + 1))
			return out_arr
		TYPE_DICTIONARY:
			var out_d: Dictionary = {}
			var src_d: Dictionary = value as Dictionary
			for k: Variant in src_d.keys():
				var ks: String = k if (k is String) else str(k)
				out_d[ks] = _sanitize_data(src_d[k], depth + 1)
			return out_d
		_:
			return str(value)


static func _map_size_en(raw_size: String) -> String:
	var s: String = raw_size.strip_edges().to_lower()
	if _SIZE_CODE_EN.has(s):
		return str(_SIZE_CODE_EN[s])
	for valid_sz: String in ["Tiny", "Small", "Medium", "Large", "Huge", "Gargantuan"]:
		if s == valid_sz.to_lower():
			return valid_sz
	return "Medium"


static func _map_type_zh(raw_type: String, custom_type: String = "") -> String:
	var low: String = raw_type.strip_edges().to_lower()
	if _TYPE_MAP_ZH.has(low):
		return str(_TYPE_MAP_ZH[low])
	var cust_low: String = custom_type.strip_edges().to_lower()
	for k: String in _TYPE_MAP_ZH.keys():
		if cust_low.contains(k):
			return str(_TYPE_MAP_ZH[k])
	if not raw_type.strip_edges().is_empty():
		return raw_type.strip_edges().left(12)
	return "怪兽"


static func _map_damage_zh(raw_dt: String) -> String:
	var low: String = raw_dt.strip_edges().to_lower()
	if _DAMAGE_TYPE_ZH.has(low):
		return str(_DAMAGE_TYPE_ZH[low])
	return raw_dt.strip_edges()


static func _map_cond_zh(raw_cond: String) -> String:
	var low: String = raw_cond.strip_edges().to_lower()
	if _CONDITION_ZH.has(low):
		return str(_CONDITION_ZH[low])
	return raw_cond.strip_edges()


static func _map_string_list(arr_var: Variant, mapper_kind: String) -> Array[String]:
	var out: Array[String] = []
	if not (arr_var is Array):
		return out
	for v: Variant in arr_var as Array:
		var s: String = str(v).strip_edges()
		if s.is_empty():
			continue
		if mapper_kind == "dmg":
			out.append(_map_damage_zh(s))
		elif mapper_kind == "cond":
			out.append(_map_cond_zh(s))
		else:
			out.append(s)
	return out


static func _format_cr_str(cr_val: float) -> String:
	if not is_finite(cr_val) or cr_val <= 0.0:
		return "0"
	cr_val = minf(cr_val, 9999.0)
	if absf(cr_val - 0.125) < 0.001:
		return "1/8"
	if absf(cr_val - 0.25) < 0.001:
		return "1/4"
	if absf(cr_val - 0.5) < 0.001:
		return "1/2"
	var rounded: int = roundi(cr_val)
	if absf(cr_val - float(rounded)) < 0.001:
		return str(rounded)
	return str(snappedf(cr_val, 0.01))


static func _format_speed_text(speed_d: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var walk_v: int = roundi(clampf(_to_float(speed_d.get("walk", 0.0), 0.0), 0.0, 99999.0))
	if walk_v > 0:
		parts.append("%d 尺" % walk_v)
	for pair: Array in [["burrow", "掘穴"], ["climb", "攀爬"], ["fly", "飞行"], ["swim", "游泳"]]:
		var k: String = str(pair[0])
		var lbl: String = str(pair[1])
		var v: int = roundi(clampf(_to_float(speed_d.get(k, 0.0), 0.0), 0.0, 99999.0))
		if v > 0:
			parts.append("%s %d 尺" % [lbl, v])
	if parts.is_empty():
		return "0 尺"
	return "，".join(parts).left(96)


static func _format_senses_text(senses_d: Dictionary, passive_perc: int) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for pair: Array in [
		["darkvision", "黑暗视觉"],
		["blindsight", "盲视"],
		["tremorsense", "震颤感知"],
		["truesight", "真实视觉"],
	]:
		var k: String = str(pair[0])
		var lbl: String = str(pair[1])
		var v: int = roundi(clampf(_to_float(senses_d.get(k, 0.0), 0.0), 0.0, 99999.0))
		if v > 0:
			parts.append("%s %d 尺" % [lbl, v])
	parts.append("被动察觉 %d" % passive_perc)
	return "，".join(parts).left(140)


static func _format_damage_formula(raw_formula: String, ab_mod: int) -> String:
	var f: String = raw_formula.strip_edges()
	if f.is_empty():
		return ""
	if f.contains("@mod"):
		var plus_rep: String = ""
		if ab_mod > 0:
			plus_rep = "+ %d" % ab_mod
		elif ab_mod < 0:
			plus_rep = "- %d" % absi(ab_mod)
		var minus_rep: String = ""
		if ab_mod > 0:
			minus_rep = "- %d" % ab_mod
		elif ab_mod < 0:
			minus_rep = "+ %d" % absi(ab_mod)
		f = f.replace("+ @mod", plus_rep).replace("+@mod", plus_rep)
		f = f.replace("- @mod", minus_rep).replace("-@mod", minus_rep)
		f = f.replace("@mod", str(ab_mod))
	while f.contains("  "):
		f = f.replace("  ", " ")
	return f.strip_edges()


static func _parse_die_size(hd_str: String) -> int:
	var s: String = hd_str.strip_edges().to_lower().trim_prefix("d")
	var d_val: int = _to_int(s, 8)
	if d_val in [4, 6, 8, 10, 12]:
		return d_val
	return 8


static func _recharge_label(per: String) -> String:
	var low: String = per.strip_edges().to_lower()
	if low == "sr" or low == "short":
		return "短休"
	return "长休"


static func _build_single_card(
	actor: Dictionary,
	actor_key: String,
	entity_uid: String,
	portrait_ref: String,
	world_id: String
) -> Dictionary:
	var card_id: String = ("fvtt:card:%s:%s" % [world_id, actor_key]).sha256_text().left(32)
	var clean_eid: String = entity_uid if _is_valid_uid32(entity_uid) else ""
	var raw_name: String = str(actor.get("name", "")).strip_edges()
	var char_name: String = raw_name.left(64).strip_edges()
	if char_name.is_empty():
		char_name = "未命名角色"

	var details_ext: Dictionary = actor.get("details_ext", {}) if actor.get("details_ext", null) is Dictionary else {}
	var traits: Dictionary = actor.get("traits", {}) if actor.get("traits", null) is Dictionary else {}
	var raw_items: Array = actor.get("items", []) if actor.get("items", null) is Array else []

	var classes_out: Array = []
	var subclass_by_class_id: Dictionary = {}
	var race_name: String = str(details_ext.get("race", "")).strip_edges()
	var bg_name: String = str(details_ext.get("background", "")).strip_edges()
	var best_die_size: int = 8
	var has_primary_die: bool = false
	var total_hd_max: int = 0
	var total_hd_used: int = 0

	for it_v: Variant in raw_items:
		if not (it_v is Dictionary):
			continue
		var it: Dictionary = it_v as Dictionary
		var itype: String = str(it.get("type", ""))
		if itype == "subclass":
			var cl_id: String = str(it.get("subclass", "")).strip_edges()
			if not cl_id.is_empty():
				subclass_by_class_id[cl_id] = str(it.get("name", "")).strip_edges()
		elif itype == "race" and race_name.is_empty():
			race_name = str(it.get("name", "")).strip_edges()
		elif itype == "background" and bg_name.is_empty():
			bg_name = str(it.get("name", "")).strip_edges()

	var total_class_lv: int = 0
	for it_v2: Variant in raw_items:
		if not (it_v2 is Dictionary):
			continue
		var it2: Dictionary = it_v2 as Dictionary
		if str(it2.get("type", "")) != "class":
			continue
		var cname: String = str(it2.get("name", "")).strip_edges()
		if cname.is_empty():
			continue
		var clv: int = clampi(_to_int(it2.get("levels", 0), 0), 0, 20)
		var cid_str: String = str(it2.get("identifier", "")).strip_edges()
		var sub_nm: String = str(subclass_by_class_id.get(cid_str, str(it2.get("subclass", "")))).strip_edges()
		classes_out.append({
			"role": "主职" if classes_out.is_empty() else "兼职",
			"name": cname.left(32),
			"subclass": sub_nm.left(32),
			"level": clv,
		})
		total_class_lv += clv
		var hd_str: String = str(it2.get("hit_dice", ""))
		if not has_primary_die and not hd_str.is_empty():
			best_die_size = _parse_die_size(hd_str)
			has_primary_die = true
		total_hd_max += maxi(0, clv)
		total_hd_used += maxi(0, _to_int(it2.get("hit_dice_used", 0), 0))

	var eff_lv: int = clampi(roundi(clampf(_to_float(actor.get("cr_or_level", 0.0), 0.0), 1.0, 99.0)), 1, 99)
	if total_class_lv > 0:
		eff_lv = clampi(total_class_lv, 1, 99)
	var prof_override: Variant = details_ext.get("prof", null)
	var pb: int = clampi(_to_int(prof_override, 0), 1, 20) if prof_override != null else clampi(2 + floori(float(eff_lv - 1) / 4.0), 2, 10)
	if pb <= 0:
		pb = clampi(2 + floori(float(eff_lv - 1) / 4.0), 2, 10)

	var raw_abs: Dictionary = actor.get("abilities", {}) if actor.get("abilities", null) is Dictionary else {}
	var abilities_out: Dictionary = {}
	for ab: String in _ABILITIES:
		var ab_d: Dictionary = raw_abs.get(ab, {}) if raw_abs.get(ab, null) is Dictionary else {}
		var sc: int = clampi(_to_int(ab_d.get("value", 10), 10), 1, 30)
		var mod: int = _to_int(ab_d.get("mod", floori(float(sc - 10) / 2.0)), floori(float(sc - 10) / 2.0))
		var sv_prof: bool = bool(ab_d.get("proficient", false))
		var sv_bonus_v: Variant = ab_d.get("save_bonus", null)
		var sv_bonus: int = _to_int(sv_bonus_v, 0) if sv_bonus_v != null else (mod + (pb if sv_prof else 0))
		abilities_out[ab] = {
			"components": {"initial": sc, "background": 0, "growth": 0, "misc": 0},
			"score": _num(sc),
			"modifier": _num(mod),
			"save": {"proficient": sv_prof, "misc": 0, "bonus": _num(sv_bonus)},
		}

	var raw_skills: Dictionary = actor.get("skills", {}) if actor.get("skills", null) is Dictionary else {}
	var skills_out: Array = []
	var perception_total: int = 10 + int(((abilities_out["wis"] as Dictionary)["modifier"] as Dictionary)["base"])
	for sk_row: Array in _STANDARD_SKILLS:
		var zh_name: String = str(sk_row[0])
		var ab_key: String = str(sk_row[1])
		var fvtt_key: String = str(sk_row[2])
		var sk_d: Dictionary = raw_skills.get(fvtt_key, {}) if raw_skills.get(fvtt_key, null) is Dictionary else {}
		var prof_num: float = _to_float(sk_d.get("value", 0.0), 0.0)
		var prof_str: String = "none"
		var mult: int = 0
		if prof_num >= 2.0:
			prof_str = "expertise"
			mult = 2
		elif prof_num >= 1.0:
			prof_str = "proficient"
			mult = 1
		var misc_b: int = _to_int(sk_d.get("bonus", 0), 0)
		if prof_num > 0.0 and prof_num < 1.0:
			misc_b += floori(float(pb) * prof_num)
		var ab_mod: int = int(((abilities_out[ab_key] as Dictionary)["modifier"] as Dictionary)["base"])
		var calc_total: int = ab_mod + pb * mult + misc_b
		var raw_tot_v: Variant = sk_d.get("total", null)
		var sk_total: int = _to_int(raw_tot_v, calc_total) if raw_tot_v != null else calc_total
		if fvtt_key == "prc":
			var pas_v: Variant = sk_d.get("passive", null)
			if pas_v != null:
				perception_total = _to_int(pas_v, 10 + sk_total)
			else:
				perception_total = 10 + sk_total
		skills_out.append({
			"name": zh_name,
			"ability": ab_key,
			"proficiency": prof_str,
			"misc_bonus": misc_b,
			"total": _num(sk_total),
		})

	var speed_d: Dictionary = actor.get("speed", {}) if actor.get("speed", null) is Dictionary else {}
	var walk_i: int = roundi(clampf(_to_float(speed_d.get("walk", 30.0), 30.0), 0.0, 99999.0))
	var movement_out: Dictionary = {
		"walk": walk_i,
		"fly": roundi(clampf(_to_float(speed_d.get("fly", 0.0), 0.0), 0.0, 99999.0)),
		"swim": roundi(clampf(_to_float(speed_d.get("swim", 0.0), 0.0), 0.0, 99999.0)),
		"climb": roundi(clampf(_to_float(speed_d.get("climb", 0.0), 0.0), 0.0, 99999.0)),
		"burrow": roundi(clampf(_to_float(speed_d.get("burrow", 0.0), 0.0), 0.0, 99999.0)),
	}
	var size_en: String = _map_size_en(str(traits.get("size", "med")))
	var size_zh: String = str(_SIZE_EN_ZH.get(size_en, "中型"))

	var hp_max: int = clampi(_to_int(actor.get("hp_max", 10), 10), 1, 99999)
	var hp_cur: int = clampi(_to_int(actor.get("hp_value", hp_max), hp_max), 0, hp_max)
	var hp_temp: int = clampi(_to_int(actor.get("hp_temp", 0), 0), 0, 9999)

	var hd_max: int = clampi(total_hd_max if total_hd_max > 0 else eff_lv, 1, 999)
	if details_ext.get("hd_max", null) != null:
		hd_max = clampi(_to_int(details_ext["hd_max"], hd_max), 1, 999)
	var hd_cur: int = clampi(hd_max - total_hd_used, 0, hd_max)
	if details_ext.get("hd_value", null) != null:
		hd_cur = clampi(_to_int(details_ext["hd_value"], hd_cur), 0, hd_max)

	var dex_mod: int = int(((abilities_out["dex"] as Dictionary)["modifier"] as Dictionary)["base"])
	var init_total: int = dex_mod + _to_int(details_ext.get("init_bonus", 0), 0)

	var armor_out: Dictionary = {}
	var has_best_armor: bool = false
	var best_armor_total: int = -999999
	var shield_out: Dictionary = {}
	var weapons_out: Array = []
	var spells_out: Array = []
	var class_features: Array = []
	var race_features: Array = []
	var feats_list: Array = []
	var special_abilities: Array = []
	var special_resources: Array = []
	var inv_items: Array = []

	for it_v3: Variant in raw_items:
		if not (it_v3 is Dictionary):
			continue
		var it3: Dictionary = it_v3 as Dictionary
		var itype3: String = str(it3.get("type", ""))
		var iname3: String = str(it3.get("name", "")).strip_edges()
		if iname3.is_empty():
			continue
		var idesc3: String = str(it3.get("description", "")).strip_edges()

		var uses_d: Variant = it3.get("uses", {})
		if uses_d is Dictionary and not (uses_d as Dictionary).is_empty():
			var ud: Dictionary = uses_d as Dictionary
			var umax: int = maxi(0, _to_int(ud.get("max", 0), 0))
			if umax > 0:
				special_resources.append({
					"name": iname3.left(32),
					"current": clampi(_to_int(ud.get("value", umax), umax), 0, umax),
					"max": umax,
					"recharge": _recharge_label(str(ud.get("per", ""))),
				})

		if itype3 == "weapon":
			var prop_arr: Array = it3.get("properties", []) if it3.get("properties", null) is Array else []
			var prop_strs: PackedStringArray = PackedStringArray()
			for pv: Variant in prop_arr:
				prop_strs.append(str(pv))
			var w_prof: bool = bool(it3.get("proficient", true))
			var atk_type: String = str(it3.get("action_type", "mwak"))
			var ab_mod_w: int = int(((abilities_out["dex"] as Dictionary)["modifier"] as Dictionary)["base"]) if atk_type == "rwak" else int(((abilities_out["str"] as Dictionary)["modifier"] as Dictionary)["base"])
			if "fin" in prop_arr:
				ab_mod_w = maxi(
					int(((abilities_out["str"] as Dictionary)["modifier"] as Dictionary)["base"]),
					int(((abilities_out["dex"] as Dictionary)["modifier"] as Dictionary)["base"])
				)
			var w_atk_num: int = ab_mod_w + (pb if w_prof else 0) + _to_int(it3.get("attack_bonus", 0), 0)
			var dmg_parts: Array = it3.get("damage_parts", []) if it3.get("damage_parts", null) is Array else []
			var dmg_formula: String = ""
			var dmg_type: String = ""
			if not dmg_parts.is_empty() and dmg_parts[0] is Array:
				var dp0: Array = dmg_parts[0] as Array
				if not dp0.is_empty():
					dmg_formula = _format_damage_formula(str(dp0[0]), ab_mod_w)
					if dp0.size() >= 2:
						dmg_type = _map_damage_zh(str(dp0[1]))
			weapons_out.append({
				"name": iname3.left(48),
				"properties": "，".join(prop_strs).left(48),
				"proficient": w_prof,
				"attack_bonus": "%+d" % w_atk_num,
				"damage": dmg_formula.left(32),
				"damage_type": dmg_type.left(24),
				"mastery": "",
				"effect": {"description": idesc3.left(400)} if not idesc3.is_empty() else {},
			})
			inv_items.append({
				"name": iname3.left(64),
				"quantity": clampi(_to_int(it3.get("quantity", 1) if it3.get("quantity", null) != null else 1, 1), 0, 99999),
				"equipped": bool(it3.get("equipped", false)),
				"attuned": bool(it3.get("attuned", false)),
				"weight": snappedf(clampf(_to_float(it3.get("weight", 0.0), 0.0), 0.0, 1e9), 0.01),
				"category": "武器",
				"rarity": str(it3.get("rarity", "")).left(24),
				"summary": dmg_formula.left(96),
				"description": idesc3,
			})
		elif itype3 == "equipment":
			var armor_d: Dictionary = it3.get("armor", {}) if it3.get("armor", null) is Dictionary else {}
			var atype: String = str(armor_d.get("type", ""))
			var aval: int = _to_int(armor_d.get("value", 0), 0)
			if bool(it3.get("equipped", false)) and aval > 0:
				if atype == "shield":
					if shield_out.is_empty() or aval > int(shield_out.get("ac_bonus", 0)):
						shield_out = {"name": iname3.left(48), "ac_bonus": aval}
				elif atype in ["light", "medium", "heavy", "natural"]:
					var a_rec: Dictionary = {"name": iname3.left(48), "ac_base": aval}
					var cand_dex_cap: Variant = null
					if armor_d.get("dex", null) != null:
						cand_dex_cap = _to_int(armor_d["dex"], 0)
						a_rec["dex_bonus_cap"] = int(cand_dex_cap)
					elif atype == "medium":
						cand_dex_cap = 2
						a_rec["dex_bonus_cap"] = 2
					elif atype == "heavy":
						cand_dex_cap = 0
						a_rec["dex_bonus_cap"] = 0
					var cand_eff_dex: int = dex_mod if cand_dex_cap == null else mini(dex_mod, int(cand_dex_cap))
					if (atype == "heavy" or (cand_dex_cap != null and int(cand_dex_cap) == 0)) and cand_eff_dex < 0:
						cand_eff_dex = 0
					var cand_total: int = aval + cand_eff_dex
					if not has_best_armor or cand_total > best_armor_total:
						has_best_armor = true
						best_armor_total = cand_total
						armor_out = a_rec
			inv_items.append({
				"name": iname3.left(64),
				"quantity": clampi(_to_int(it3.get("quantity", 1) if it3.get("quantity", null) != null else 1, 1), 0, 99999),
				"equipped": bool(it3.get("equipped", false)),
				"attuned": bool(it3.get("attuned", false)),
				"weight": snappedf(clampf(_to_float(it3.get("weight", 0.0), 0.0), 0.0, 1e9), 0.01),
				"category": "护甲/装备",
				"rarity": str(it3.get("rarity", "")).left(24),
				"summary": "",
				"description": idesc3,
			})
		elif itype3 == "spell":
			var sp_lv: int = clampi(_to_int(it3.get("level", 0), 0), 0, 9)
			var pmode: String = str(it3.get("prep_mode", "prepared"))
			var always_k: bool = (pmode == "always" or pmode == "innate" or pmode == "atwill" or sp_lv == 0)
			spells_out.append({
				"name": iname3.left(64),
				"level": sp_lv,
				"group": null,
				"prepared": bool(it3.get("prepared", false)) or always_k,
				"always_known": always_k,
				"is_cantrip": sp_lv == 0,
				"description": idesc3,
				"meta": {},
				"effect": {},
			})
		elif itype3 == "feat":
			var f_obj: Dictionary = {
				"name": iname3.left(64),
				"description": idesc3,
				"level": null,
				"source": str(it3.get("source", "")).left(32),
				"uses": null,
				"effect": {},
			}
			var tv: String = str(it3.get("type_value", ""))
			if tv == "class":
				class_features.append(f_obj)
			elif tv == "race":
				race_features.append(f_obj)
			elif tv == "feat":
				feats_list.append(f_obj)
			else:
				special_abilities.append(f_obj)
		elif itype3 not in ["class", "subclass", "race", "background"]:
			inv_items.append({
				"name": iname3.left(64),
				"quantity": clampi(_to_int(it3.get("quantity", 1) if it3.get("quantity", null) != null else 1, 1), 0, 99999),
				"equipped": bool(it3.get("equipped", false)),
				"attuned": bool(it3.get("attuned", false)),
				"weight": snappedf(clampf(_to_float(it3.get("weight", 0.0), 0.0), 0.0, 1e9), 0.01),
				"category": itype3.left(32),
				"rarity": str(it3.get("rarity", "")).left(24),
				"summary": "",
				"description": idesc3,
			})

	var sc_ab_raw: String = str(details_ext.get("spellcasting_ability", details_ext.get("spellcasting", ""))).strip_edges().to_lower()
	var sc_ab_zh: String = str(_ABILITY_LABELS.get(sc_ab_raw, ""))
	var sc_ab_mod: int = 0
	if abilities_out.has(sc_ab_raw):
		sc_ab_mod = int(((abilities_out[sc_ab_raw] as Dictionary)["modifier"] as Dictionary)["base"])
	var raw_dc_v: Variant = details_ext.get("spelldc", null)
	var save_dc: int = _to_int(raw_dc_v, 8 + pb + sc_ab_mod) if raw_dc_v != null else (8 + pb + sc_ab_mod)
	var raw_slots: Dictionary = actor.get("spell_slots", {}) if actor.get("spell_slots", null) is Dictionary else {}
	var slots_out: Dictionary = {}
	for sk_v: Variant in raw_slots.keys():
		var sk_s: String = str(sk_v).strip_edges()
		if sk_s.begins_with("spell") and sk_s.length() > 5:
			var rest_lv: String = sk_s.substr(5)
			if rest_lv.is_valid_int():
				sk_s = rest_lv
		if raw_slots[sk_v] is Dictionary:
			var sd: Dictionary = raw_slots[sk_v] as Dictionary
			var mx: int = clampi(_to_int(sd.get("max", sd.get("override", 0)), 0), 0, 99)
			var cur_raw: Variant = sd.get("current", sd.get("value", mx))
			var cur: int = clampi(_to_int(cur_raw, mx), 0, mx)
			if mx > 0:
				slots_out[sk_s] = {"current": cur, "max": mx}

	var raw_cur: Dictionary = actor.get("currency", {}) if actor.get("currency", null) is Dictionary else {}
	var currency_out: Dictionary = {
		"pp": maxi(0, _to_int(raw_cur.get("pp", 0), 0)),
		"gp": maxi(0, _to_int(raw_cur.get("gp", 0), 0)),
		"ep": maxi(0, _to_int(raw_cur.get("ep", 0), 0)),
		"sp": maxi(0, _to_int(raw_cur.get("sp", 0), 0)),
		"cp": maxi(0, _to_int(raw_cur.get("cp", 0), 0)),
	}

	var safe_portrait: String = portrait_ref if (portrait_ref.begins_with("asset://") or portrait_ref.begins_with("res://")) else ""
	var card: Dictionary = {
		"schema_version": 2,
		"card_id": card_id,
		"kind": "character",
		"owner": "host",
		"access": true,
		"visibility": "public",
		"entity_uid": clean_eid,
		"source": {
			"template": "fvtt_world_importer",
			"template_version": "1",
			"layout_id": "fvtt_actor",
			"filename": world_id.left(64),
		},
		"identity": {
			"character_name": char_name,
			"display_name": char_name,
			"player": "",
			"race": {"name": race_name.left(48), "subrace": ""},
			"alignment": str(details_ext.get("alignment", "")).left(48),
			"faith": str(details_ext.get("faith", "")).left(48),
			"age": null,
			"gender": "",
			"height": "",
			"weight": "",
			"hometown": "",
			"languages": _map_string_list(traits.get("languages", []), ""),
			"tool_proficiencies": _map_string_list(traits.get("tool_prof", []), ""),
			"portrait_ref": safe_portrait,
		},
		"classes": classes_out,
		"total_level": _num(eff_lv),
		"proficiency_bonus": _num(pb),
		"abilities": abilities_out,
		"skills": skills_out,
		"combat": {
			"ac": _num(clampi(_to_int(actor.get("ac", 10), 10), 0, 99)),
			"initiative": _num(init_total),
			"speed": walk_i,
			"movement": movement_out,
			"size": size_zh,
			"passive_perception": _num(perception_total),
			"hp": {"current": hp_cur, "max": hp_max, "temp": hp_temp},
			"hp_locked": true,
			"hit_dice": {"current": hd_cur, "max": hd_max, "die_size": best_die_size},
			"death_saves": {"success": 0, "fail": 0},
			"inspiration": bool(details_ext.get("inspiration", false)),
			"exhaustion": clampi(_to_int(details_ext.get("exhaustion", 0), 0), 0, 6),
			"conditions": [],
			"armor": armor_out,
			"shield": shield_out,
			"weapons": weapons_out,
		},
		"defenses": {
			"resistances": _map_string_list(traits.get("dr", []), "dmg"),
			"immunities": _map_string_list(traits.get("di", []), "dmg"),
			"vulnerabilities": _map_string_list(traits.get("dv", []), "dmg"),
			"condition_immunities": _map_string_list(traits.get("ci", []), "cond"),
			"conditions": [],
		},
		"spellcasting": {
			"spellcasting_ability": sc_ab_zh,
			"save_dc": _num(save_dc),
			"attack_bonus": _num(pb + sc_ab_mod),
			"max_prepared": null,
			"spell_slots": slots_out,
			"sorcery_points": null,
			"spells": spells_out,
		},
		"features": {
			"class_features": class_features,
			"race_features": race_features,
			"feats": feats_list,
			"fighting_style_feats": [],
			"special_abilities": special_abilities,
		},
		"special_resources": special_resources,
		"inventory": {
			"currency": currency_out,
			"items": inv_items,
			"notes": "",
		},
		"background": {
			"background_name": bg_name.left(48),
			"personality": str(details_ext.get("personality", details_ext.get("trait", ""))).left(800),
			"appearance": str(details_ext.get("appearance", "")).left(800),
			"traits": "",
			"ideals": str(details_ext.get("ideals", details_ext.get("ideal", ""))).left(800),
			"bonds": str(details_ext.get("bonds", details_ext.get("bond", ""))).left(800),
			"flaws": str(details_ext.get("flaws", details_ext.get("flaw", ""))).left(800),
			"story": str(actor.get("biography", "")).left(2400),
			"description": "",
		},
		"meta": {},
	}
	var clean_card: Dictionary = _sanitize_data(card) as Dictionary
	_enforce_card_sync_budget(clean_card)
	return clean_card


static func _enforce_card_sync_budget(card: Dictionary) -> void:
	if var_to_bytes(card).size() <= _CARD_SYNC_BUDGET_BYTES:
		return
	card["meta"] = {}
	for cap: int in [900, 600, 420, 280, 180, 100, 48, 24, 0]:
		if var_to_bytes(card).size() <= _CARD_SYNC_BUDGET_BYTES:
			return
		var sc_b: Dictionary = card.get("spellcasting", {}) as Dictionary
		for sp_v: Variant in (sc_b.get("spells", []) as Array):
			if sp_v is Dictionary:
				var sd: Dictionary = sp_v as Dictionary
				if str(sd.get("description", "")).length() > cap:
					sd["description"] = (str(sd["description"]).left(cap) + "…") if cap > 0 else ""
		var ft_b: Dictionary = card.get("features", {}) as Dictionary
		for gk: String in ["class_features", "race_features", "feats", "fighting_style_feats", "special_abilities"]:
			for fv: Variant in (ft_b.get(gk, []) as Array):
				if fv is Dictionary:
					var fd: Dictionary = fv as Dictionary
					if str(fd.get("description", "")).length() > cap:
						fd["description"] = (str(fd["description"]).left(cap) + "…") if cap > 0 else ""
		var inv_b: Dictionary = card.get("inventory", {}) as Dictionary
		for iv: Variant in (inv_b.get("items", []) as Array):
			if iv is Dictionary:
				var idd: Dictionary = iv as Dictionary
				if str(idd.get("description", "")).length() > cap:
					idd["description"] = (str(idd["description"]).left(cap) + "…") if cap > 0 else ""
		var cb_b: Dictionary = card.get("combat", {}) as Dictionary
		for wv: Variant in (cb_b.get("weapons", []) as Array):
			if wv is Dictionary:
				var wd: Dictionary = wv as Dictionary
				if cap == 0:
					wd["effect"] = {}
				elif wd.get("effect") is Dictionary:
					var weff: Dictionary = wd["effect"] as Dictionary
					var wcap: int = mini(cap, 200)
					if str(weff.get("description", "")).length() > wcap:
						weff["description"] = str(weff["description"]).left(wcap) + "…"
		var bg_b: Dictionary = card.get("background", {}) as Dictionary
		for bk: String in ["story", "description", "traits", "appearance", "personality", "ideals", "bonds", "flaws"]:
			var bcap: int = cap * 2
			if str(bg_b.get(bk, "")).length() > bcap:
				bg_b[bk] = (str(bg_b[bk]).left(bcap) + "…") if bcap > 0 else ""

	# If still over 35 KiB (e.g. hundreds of items/spells/weapons/resources), trim list tails cleanly
	var sc_t: Dictionary = card.get("spellcasting", {}) as Dictionary
	var inv_t: Dictionary = card.get("inventory", {}) as Dictionary
	var ft_t: Dictionary = card.get("features", {}) as Dictionary
	var cb_t: Dictionary = card.get("combat", {}) as Dictionary
	for list_cap: int in [80, 48, 24, 12, 4, 0]:
		if var_to_bytes(card).size() <= _CARD_SYNC_BUDGET_BYTES:
			return
		var sp_arr: Array = sc_t.get("spells", []) as Array
		if sp_arr.size() > list_cap:
			sc_t["spells"] = sp_arr.slice(0, list_cap)
		var it_arr: Array = inv_t.get("items", []) as Array
		if it_arr.size() > list_cap:
			inv_t["items"] = it_arr.slice(0, list_cap)
		for gk2: String in ["class_features", "race_features", "feats", "fighting_style_feats", "special_abilities"]:
			var fa: Array = ft_t.get(gk2, []) as Array
			if fa.size() > list_cap:
				ft_t[gk2] = fa.slice(0, list_cap)
		var w_arr: Array = cb_t.get("weapons", []) as Array
		if w_arr.size() > list_cap:
			cb_t["weapons"] = w_arr.slice(0, list_cap)
		var sr_arr: Array = card.get("special_resources", []) as Array
		if sr_arr.size() > list_cap:
			card["special_resources"] = sr_arr.slice(0, list_cap)

	if var_to_bytes(card).size() <= _CARD_SYNC_BUDGET_BYTES:
		return
	inv_t["notes"] = ""
	for cls_cap: int in [8, 4, 1, 0]:
		if var_to_bytes(card).size() <= _CARD_SYNC_BUDGET_BYTES:
			return
		var cls_arr: Array = card.get("classes", []) as Array
		if cls_arr.size() > cls_cap:
			card["classes"] = cls_arr.slice(0, cls_cap)
	if var_to_bytes(card).size() <= _CARD_SYNC_BUDGET_BYTES:
		return
	var id_t: Dictionary = card.get("identity", {}) as Dictionary
	id_t["languages"] = []
	id_t["tool_proficiencies"] = []
	var def_t: Dictionary = card.get("defenses", {}) as Dictionary
	for dk: String in ["resistances", "immunities", "vulnerabilities", "condition_immunities", "conditions"]:
		def_t[dk] = []
	cb_t["conditions"] = []
	sc_t["spell_slots"] = {}


func build_single_card(
	actor: Dictionary,
	actor_key: String,
	entity_uid: String,
	portrait_ref: String,
	world_id: String
) -> Dictionary:
	return _build_single_card(actor, actor_key, entity_uid, portrait_ref, world_id)


func build_character_sheet_module_state(
	actors: Array,
	actor_keys: Array[String],
	actor_token_uid_map: Dictionary,
	actor_sprite_map: Dictionary,
	world_id: String,
	session: RefCounted
) -> Dictionary:
	var placed_pcs: Array[Dictionary] = []
	var unplaced_pcs: Array[Dictionary] = []
	for i: int in range(actors.size()):
		if not (actors[i] is Dictionary):
			continue
		var act: Dictionary = actors[i] as Dictionary
		if str(act.get("actor_type", "npc")) != "character":
			continue
		var aid: String = str(act.get("id", ""))
		var akey: String = actor_keys[i] if i < actor_keys.size() else (aid if not aid.is_empty() else ("_idx_%d" % i))
		var eid: String = str(actor_token_uid_map.get(aid, ""))
		var row: Dictionary = {
			"actor": act,
			"key": akey,
			"eid": eid,
			"sprite": str(actor_sprite_map.get(akey, "")),
		}
		if not eid.is_empty():
			placed_pcs.append(row)
		else:
			unplaced_pcs.append(row)

	var combined: Array[Dictionary] = []
	combined.append_array(placed_pcs)
	combined.append_array(unplaced_pcs)
	if combined.is_empty():
		return {}

	if combined.size() > _MAX_CARDS:
		if session != null and session.has_method("add_warning"):
			session.add_warning("D&D 角色卡数量（%d）超过宿主上限 %d，已优先保留前 %d 位已放置角色卡。" % [combined.size(), _MAX_CARDS, _MAX_CARDS])
		combined = combined.slice(0, _MAX_CARDS)

	var cards: Dictionary = {}
	var first_card_id: String = ""
	for entry: Dictionary in combined:
		var card: Dictionary = _build_single_card(
			entry["actor"] as Dictionary,
			str(entry["key"]),
			str(entry["eid"]),
			str(entry["sprite"]),
			world_id
		)
		var cid: String = str(card["card_id"])
		if first_card_id.is_empty():
			first_card_id = cid
		cards[cid] = card

	var primary_by_owner: Dictionary = {}
	if not first_card_id.is_empty():
		primary_by_owner["host"] = first_card_id

	return {
		"schema_version": 1,
		"cards": cards,
		"primary_by_owner": primary_by_owner,
		"shared_guesses": {},
	}


func build_monster_statblock(
	actor: Dictionary,
	token: Dictionary = {},
	_sprite_ref: String = "",
	_world_id: String = ""
) -> Dictionary:
	var aid: String = str(actor.get("id", "")).strip_edges()
	var raw_name: String = str(actor.get("name", "")).strip_edges()
	var name_str: String = raw_name.left(64).strip_edges()
	if name_str.is_empty():
		name_str = str(token.get("name", "")).strip_edges().left(64)
	if name_str.is_empty():
		name_str = "未知怪物"

	var slug_core: String = aid.to_lower() if not aid.is_empty() else ("m_%d" % absi(name_str.hash()))
	var slug: String = ("fvtt_" + slug_core).left(80)

	var details_ext: Dictionary = actor.get("details_ext", {}) if actor.get("details_ext", null) is Dictionary else {}
	var traits_d: Dictionary = actor.get("traits", {}) if actor.get("traits", null) is Dictionary else {}
	var size_cat: String = _map_size_en(str(traits_d.get("size", "med")))

	var sub_type: String = str(actor.get("sub_type", "")).strip_edges()
	var type_custom: String = str(details_ext.get("type_custom", "")).strip_edges()
	var type_subtype: String = str(details_ext.get("type_subtype", "")).strip_edges()
	var creature_type: String = _map_type_zh(sub_type, type_custom)
	var type_detail: String = creature_type
	if not type_subtype.is_empty():
		type_detail = ("%s（%s）" % [creature_type, type_subtype]).left(48)
	elif not type_custom.is_empty():
		type_detail = ("%s（%s）" % [creature_type, type_custom]).left(48)

	var alignment: String = str(details_ext.get("alignment", "")).strip_edges().left(40)
	if alignment.is_empty():
		alignment = "无阵营"

	var cr_num: float = clampf(_to_float(actor.get("cr_or_level", 0.0), 0.0), 0.0, 40.0)
	var cr_str: String = _format_cr_str(cr_num).left(12)

	var raw_ac: int = _to_int(token.get("ac", actor.get("ac", 10)) if not token.is_empty() else actor.get("ac", 10), 10)
	var ac: int = clampi(raw_ac, 1, 99)
	var ac_note: String = str(details_ext.get("ac_note", details_ext.get("armor_note", ""))).left(64)

	var raw_hp_max: int = _to_int(token.get("hp_max", actor.get("hp_max", 1)) if not token.is_empty() else actor.get("hp_max", 1), 1)
	var hp_max: int = clampi(raw_hp_max, 1, 99999)
	var raw_hp_cur: int = _to_int(token.get("hp_value", actor.get("hp_value", hp_max)) if not token.is_empty() else actor.get("hp_value", hp_max), hp_max)
	var hp_cur: int = clampi(raw_hp_cur, 0, hp_max)
	var raw_hp_temp: int = _to_int(token.get("hp_temp", actor.get("hp_temp", 0)) if not token.is_empty() else actor.get("hp_temp", 0), 0)
	var hp_temp: int = clampi(raw_hp_temp, 0, 9999)
	var hp_formula: String = str(actor.get("hp_formula", "")).left(40)

	var raw_abs: Dictionary = actor.get("abilities", {}) if actor.get("abilities", null) is Dictionary else {}
	var abilities_out: Dictionary = {}
	var saves_parts: PackedStringArray = PackedStringArray()
	var pb: int = maxi(2, 2 + floori(maxf(0.0, cr_num - 1.0) / 4.0))
	for ab: String in _ABILITIES:
		var ab_d: Dictionary = raw_abs.get(ab, {}) if raw_abs.get(ab, null) is Dictionary else {}
		var sc: int = clampi(_to_int(ab_d.get("value", 10), 10), 1, 40)
		abilities_out[ab] = sc
		var mod: int = _to_int(ab_d.get("mod", floori(float(sc - 10) / 2.0)), floori(float(sc - 10) / 2.0))
		if bool(ab_d.get("proficient", false)) or ab_d.get("save_bonus", null) != null:
			var sv_v: int = _to_int(ab_d.get("save_bonus", null), mod + pb) if ab_d.get("save_bonus", null) != null else (mod + pb)
			if bool(ab_d.get("proficient", false)) or sv_v != mod:
				saves_parts.append("%s %+d" % [str(_ABILITY_LABELS.get(ab, ab)), sv_v])

	var raw_skills: Dictionary = actor.get("skills", {}) if actor.get("skills", null) is Dictionary else {}
	var skills_parts: PackedStringArray = PackedStringArray()
	var perc_bonus: int = floori(float(int(abilities_out["wis"]) - 10) / 2.0)
	var perc_passive_override: Variant = null
	for sk_k_v: Variant in raw_skills.keys():
		var sk_k: String = str(sk_k_v)
		var sk_d: Dictionary = raw_skills[sk_k_v] as Dictionary if raw_skills[sk_k_v] is Dictionary else {}
		var prof_v: float = _to_float(sk_d.get("value", 0.0), 0.0)
		var sk_tot_v: Variant = sk_d.get("total", null)
		var sk_bonuses_d: Dictionary = sk_d.get("bonuses", {}) if sk_d.get("bonuses", null) is Dictionary else {}
		var sk_bonus_i: int = _to_int(sk_d.get("bonus", sk_bonuses_d.get("check", 0)), 0)
		var sk_ab: String = str(_FVTT_SKILL_AB.get(sk_k, "wis"))
		var ab_m: int = floori(float(int(abilities_out.get(sk_ab, 10)) - 10) / 2.0)
		if sk_k == "prc":
			if sk_d.get("passive", null) != null:
				perc_passive_override = _to_int(sk_d.get("passive"), 10 + perc_bonus)
			if sk_tot_v != null:
				perc_bonus = _to_int(sk_tot_v, perc_bonus)
			elif prof_v >= 1.0:
				perc_bonus += pb * (2 if prof_v >= 2.0 else 1) + sk_bonus_i
			elif prof_v >= 0.5:
				perc_bonus += floori(float(pb) * 0.5) + sk_bonus_i
			else:
				perc_bonus += sk_bonus_i
		if prof_v > 0.0 or sk_tot_v != null:
			var mult: int = 2 if prof_v >= 2.0 else (1 if prof_v >= 1.0 else 0)
			if mult > 0 or sk_bonus_i != 0 or sk_tot_v != null:
				var zh_sk: String = str(_FVTT_SKILL_ZH.get(sk_k, sk_k))
				var val_i: int = _to_int(sk_tot_v, 0) if sk_tot_v != null else (ab_m + pb * mult + sk_bonus_i)
				skills_parts.append("%s %+d" % [zh_sk, val_i])

	var vuln_text: String = "、".join(_map_string_list(traits_d.get("dv", []), "dmg")).left(180)
	var resist_text: String = "、".join(_map_string_list(traits_d.get("dr", []), "dmg")).left(180)
	var immune_text: String = "、".join(_map_string_list(traits_d.get("di", []), "dmg")).left(180)
	var cond_immune_text: String = "、".join(_map_string_list(traits_d.get("ci", []), "cond")).left(180)
	var languages_text: String = "、".join(_map_string_list(traits_d.get("languages", []), "")).left(140)

	var speed_text: String = _format_speed_text(actor.get("speed", {}) if actor.get("speed", null) is Dictionary else {})
	var passive_perc_final: int = int(perc_passive_override) if perc_passive_override != null else (10 + perc_bonus)
	var senses_text: String = _format_senses_text(actor.get("senses", {}) if actor.get("senses", null) is Dictionary else {}, passive_perc_final)

	var traits_arr: Array = []
	var actions_arr: Array = []
	var bonus_arr: Array = []
	var react_arr: Array = []
	var leg_arr: Array = []
	var raw_items: Array = actor.get("items", []) if actor.get("items", null) is Array else []
	var str_mod: int = floori(float(int(abilities_out["str"]) - 10) / 2.0)
	var dex_mod: int = floori(float(int(abilities_out["dex"]) - 10) / 2.0)
	var int_mod: int = floori(float(int(abilities_out["int"]) - 10) / 2.0)
	var wis_mod: int = floori(float(int(abilities_out["wis"]) - 10) / 2.0)
	var cha_mod: int = floori(float(int(abilities_out["cha"]) - 10) / 2.0)
	var sb_sc_ab: String = str(details_ext.get("spellcasting_ability", details_ext.get("spellcasting", ""))).strip_edges().to_lower()
	var spell_atk_mod: int = maxi(int_mod, maxi(wis_mod, cha_mod))
	if abilities_out.has(sb_sc_ab):
		spell_atk_mod = floori(float(int(abilities_out[sb_sc_ab]) - 10) / 2.0)

	for it_v: Variant in raw_items:
		if not (it_v is Dictionary):
			continue
		var it: Dictionary = it_v as Dictionary
		var itype: String = str(it.get("type", ""))
		var iname: String = str(it.get("name", "")).strip_edges().left(80)
		if iname.is_empty():
			continue
		var idesc: String = str(it.get("description", "")).strip_edges().left(1200)
		var act_type: String = str(it.get("activation_type", ""))
		var action_kind: String = str(it.get("action_type", ""))
		var it_props: Array = it.get("properties", []) if it.get("properties", null) is Array else []

		if itype == "weapon" or (itype == "feat" and not act_type.is_empty()):
			var atk_b: int = -999
			var base_m: int = str_mod
			if action_kind in ["msak", "rsak"]:
				base_m = spell_atk_mod
			elif action_kind == "rwak":
				base_m = dex_mod
			elif "fin" in it_props:
				base_m = maxi(str_mod, dex_mod)
			if action_kind in ["mwak", "rwak", "msak", "rsak"]:
				var extra_ab: int = _to_int(it.get("attack_bonus", 0), 0)
				atk_b = clampi(base_m + pb + extra_ab, -20, 40)
			var dmg_dice: String = ""
			var dmg_parts: Array = it.get("damage_parts", []) if it.get("damage_parts", null) is Array else []
			if not dmg_parts.is_empty() and dmg_parts[0] is Array and not (dmg_parts[0] as Array).is_empty():
				dmg_dice = _format_damage_formula(str((dmg_parts[0] as Array)[0]), base_m).left(32)
			var act_entry: Dictionary = {
				"name": iname,
				"attack_bonus": atk_b,
				"damage_dice": dmg_dice,
				"desc": idesc,
			}
			if act_type == "bonus":
				if bonus_arr.size() < _MAX_ACTIONS:
					bonus_arr.append(act_entry)
			elif act_type == "reaction":
				if react_arr.size() < _MAX_ACTIONS:
					react_arr.append(act_entry)
			elif act_type == "legendary":
				if leg_arr.size() < _MAX_ACTIONS:
					leg_arr.append(act_entry)
			else:
				if actions_arr.size() < _MAX_ACTIONS:
					actions_arr.append(act_entry)
		elif itype == "feat":
			if traits_arr.size() < _MAX_TRAITS:
				traits_arr.append({"name": iname, "desc": idesc})

	var safe_token_url: String = _sprite_ref if (_sprite_ref.begins_with("asset://") or _sprite_ref.begins_with("res://")) else ""
	var statblock: Dictionary = {
		"schema_version": 1,
		"slug": slug,
		"name": name_str,
		"name_en": name_str if _is_ascii_text(name_str) else "",
		"source": "FVTT",
		"token_url": safe_token_url,
		"token_fallback_url": "",
		"size_cat": size_cat,
		"creature_type": creature_type,
		"type_detail": type_detail,
		"alignment": alignment,
		"cr": cr_str,
		"cr_num": cr_num,
		"ac": ac,
		"ac_note": ac_note,
		"hp_cur": hp_cur,
		"hp_max": hp_max,
		"hp_temp": hp_temp,
		"hp_formula": hp_formula,
		"hp_locked": true,
		"statblock_locked": true,
		"speed_text": speed_text,
		"abilities": abilities_out,
		"saves_text": "，".join(saves_parts).left(120),
		"skills_text": "，".join(skills_parts).left(180),
		"vuln_text": vuln_text,
		"resist_text": resist_text,
		"immune_text": immune_text,
		"cond_immune_text": cond_immune_text,
		"senses": senses_text,
		"languages_text": languages_text,
		"traits": traits_arr,
		"actions": actions_arr,
		"bonus_actions": bonus_arr,
		"reactions": react_arr,
		"legendary_header": "",
		"legendary_actions": leg_arr,
	}
	return _sanitize_data(statblock) as Dictionary


func build_stat_bubble_state(
	hp_cur: int,
	hp_max: int,
	hp_temp: int,
	ac: int,
	auto_bridge: bool,
	locked: bool,
	show_ac: bool = true
) -> Dictionary:
	return {
		"schema_version": 1,
		"hp_cur": clampi(hp_cur, 0, 99999),
		"hp_max": clampi(hp_max, 1, 99999),
		"shield": clampi(hp_temp, 0, 9999),
		"ac": clampi(ac, 0, 99),
		"show_shield": true,
		"show_ac": show_ac,
		"auto_bridge": auto_bridge,
		"anchor_pos": "top",
		"locked": locked,
	}
