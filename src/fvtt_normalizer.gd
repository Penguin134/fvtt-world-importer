extends RefCounted

const _DND5E_SKILLS: Dictionary = {
	"acr": ["特技", "dex"],
	"ani": ["驯兽", "wis"],
	"arc": ["奥秘", "int"],
	"ath": ["运动", "str"],
	"dec": ["欺瞒", "cha"],
	"his": ["历史", "int"],
	"ins": ["洞悉", "wis"],
	"itm": ["威吓", "cha"],
	"inv": ["调查", "int"],
	"med": ["医药", "wis"],
	"nat": ["自然", "int"],
	"prc": ["察觉", "wis"],
	"prf": ["表演", "cha"],
	"per": ["游说", "cha"],
	"rel": ["宗教", "int"],
	"slt": ["巧手", "dex"],
	"ste": ["隐匿", "dex"],
	"sur": ["求生", "wis"],
}

const _ABILITY_CN: Dictionary = {
	"str": "力量",
	"dex": "敏捷",
	"con": "体质",
	"int": "智力",
	"wis": "感知",
	"cha": "魅力",
}

const _SIZE_EN: Dictionary = {
	"tiny": "Tiny",
	"t": "Tiny",
	"sm": "Small",
	"s": "Small",
	"small": "Small",
	"med": "Medium",
	"m": "Medium",
	"medium": "Medium",
	"lg": "Large",
	"l": "Large",
	"large": "Large",
	"huge": "Huge",
	"h": "Huge",
	"grg": "Gargantuan",
	"g": "Gargantuan",
	"gargantuan": "Gargantuan",
}

const _SIZE_CN: Dictionary = {
	"Tiny": "微型",
	"Small": "小型",
	"Medium": "中型",
	"Large": "大型",
	"Huge": "巨型",
	"Gargantuan": "超巨型",
}

const _CREATURE_TYPE_CN: Dictionary = {
	"aberration": "异怪",
	"beast": "野兽",
	"celestial": "天界",
	"construct": "构装",
	"dragon": "巨龙",
	"elemental": "元素",
	"fey": "精类",
	"fiend": "邪魔",
	"giant": "巨人",
	"humanoid": "类人",
	"monstrosity": "怪兽",
	"ooze": "泥怪",
	"plant": "植物",
	"undead": "不死",
}

const _DAMAGE_TYPE_CN: Dictionary = {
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
	"physical": "非魔法钝击/穿刺/挥砍",
	"healing": "治疗",
}


static func _coerce_bool(value: Variant, fallback: bool) -> bool:
	match typeof(value):
		TYPE_BOOL:
			return value == true
		TYPE_INT:
			return int(value) != 0
		TYPE_FLOAT:
			var num: float = float(value)
			if is_nan(num):
				return fallback
			return num != 0.0
		TYPE_STRING:
			var normalized: String = str(value).strip_edges().to_lower()
			match normalized:
				"true", "1", "yes", "on":
					return true
				"false", "0", "no", "off":
					return false
				_:
					return fallback
		_:
			return fallback


static func _is_num(v: Variant) -> bool:
	if v == null:
		return false
	var t: int = typeof(v)
	if t == TYPE_INT:
		return true
	if t == TYPE_FLOAT:
		return is_finite(float(v))
	return false


static func _to_float(v: Variant, fallback: float = 0.0) -> float:
	if _is_num(v):
		return float(v)
	if v is String:
		var s: String = str(v).strip_edges()
		if s.is_valid_float():
			var f: float = s.to_float()
			if is_finite(f):
				return f
	return fallback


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


static func _try_num_to_int(v: Variant) -> Variant:
	if _is_num(v):
		if v is int:
			return int(v)
		var fv: float = float(v)
		if fv >= -9223372036854775808.0 and fv < 9223372036854775808.0:
			return int(fv)
		return null
	if v is String:
		var s: String = str(v).strip_edges()
		if s.is_empty():
			return null
		var parsed_i64: Variant = _parse_int64_str(s)
		if parsed_i64 != null:
			return int(parsed_i64)
		if s.is_valid_int():
			return null
		if s.is_valid_float():
			var f: float = s.to_float()
			if is_finite(f) and f >= -9223372036854775808.0 and f < 9223372036854775808.0:
				return int(f)
	return null


static func _to_int(v: Variant, fallback: int = 0) -> int:
	var num_int: Variant = _try_num_to_int(v)
	if num_int != null:
		return int(num_int)
	if _is_num(v):
		return fallback
	if v is String:
		var s: String = str(v).strip_edges()
		var parsed_i64: Variant = _parse_int64_str(s)
		if parsed_i64 != null:
			return int(parsed_i64)
		if s.is_valid_int():
			return fallback
		if s.is_valid_float():
			var f: float = s.to_float()
			if is_finite(f) and f >= -9223372036854775808.0 and f < 9223372036854775808.0:
				return int(f)
	return fallback


static func _parse_cr(v: Variant) -> float:
	if _is_num(v):
		return maxf(0.0, float(v))
	if v is String:
		var s: String = str(v).strip_edges()
		if s.is_empty():
			return 0.0
		if s.contains("/"):
			var parts: PackedStringArray = s.split("/", false)
			if parts.size() == 2 and parts[0].strip_edges().is_valid_float() and parts[1].strip_edges().is_valid_float():
				var denom: float = parts[1].strip_edges().to_float()
				if absf(denom) > 1e-9:
					var ratio: float = parts[0].strip_edges().to_float() / denom
					if is_finite(ratio):
						return maxf(0.0, ratio)
		if s.is_valid_float():
			var f: float = s.to_float()
			if is_finite(f):
				return maxf(0.0, f)
	return 0.0


static func _format_cr_str(cr_val: float) -> String:
	if cr_val <= 0.0:
		return "0"
	if is_equal_approx(cr_val, 0.125):
		return "1/8"
	if is_equal_approx(cr_val, 0.25):
		return "1/4"
	if is_equal_approx(cr_val, 0.5):
		return "1/2"
	var rounded: int = roundi(cr_val)
	if is_equal_approx(cr_val, float(rounded)):
		return str(rounded)
	return str(snappedf(cr_val, 0.01))


static func _is_ascii_alpha(code: int) -> bool:
	return (code >= 65 and code <= 90) or (code >= 97 and code <= 122)


static func _has_cjk(s: String) -> bool:
	for i: int in range(s.length()):
		var c: int = s.unicode_at(i)
		if (c >= 0x4E00 and c <= 0x9FFF) or (c >= 0x3400 and c <= 0x4DBF) or (c >= 0xF900 and c <= 0xFAFF):
			return true
	return false


static func _extract_token_copy_suffix(raw_name: String) -> String:
	var trimmed: String = raw_name.strip_edges()
	if trimmed.is_empty():
		return ""
	var rx := RegEx.new()
	if rx.compile("^.*?((\\s+(?:\\([0-9]+\\)|#[0-9]+|[0-9]+))|\\([0-9]+\\))$") == OK:
		var m: RegExMatch = rx.search(trimmed)
		if m != null:
			return m.get_string(1)
	return ""


static func _walls_are_only_canvas_border(sc: Dictionary) -> bool:
	var walls_var: Variant = sc.get("walls", [])
	var walls: Array = walls_var as Array if (walls_var is Array) else []
	if walls.size() > 4:
		return false
	var sx0: float = _to_float(sc.get("scene_x", 0.0), 0.0)
	var sy0: float = _to_float(sc.get("scene_y", 0.0), 0.0)
	var sx1: float = sx0 + maxf(1.0, _to_float(sc.get("width", 3000.0), 3000.0))
	var sy1: float = sy0 + maxf(1.0, _to_float(sc.get("height", 2100.0), 2100.0))
	var tol: float = 2.5
	for w_var: Variant in walls:
		if not (w_var is Dictionary):
			return false
		var w: Dictionary = w_var as Dictionary
		if _to_int(w.get("door", 0), 0) != 0:
			return false
		var c_var: Variant = w.get("c", null)
		if not (c_var is Array) or (c_var as Array).size() < 4:
			return false
		var ca: Array = c_var as Array
		var x0: float = _to_float(ca[0], NAN)
		var y0: float = _to_float(ca[1], NAN)
		var x1: float = _to_float(ca[2], NAN)
		var y1: float = _to_float(ca[3], NAN)
		if not is_finite(x0) or not is_finite(y0) or not is_finite(x1) or not is_finite(y1):
			return false
		var is_h_border: bool = (
			absf(y0 - y1) <= tol
			and (absf(y0 - sy0) <= tol or absf(y0 - sy1) <= tol)
			and minf(x0, x1) >= sx0 - tol
			and maxf(x0, x1) <= sx1 + tol
		)
		var is_v_border: bool = (
			absf(x0 - x1) <= tol
			and (absf(x0 - sx0) <= tol or absf(x0 - sx1) <= tol)
			and minf(y0, y1) >= sy0 - tol
			and maxf(y0, y1) <= sy1 + tol
		)
		if not is_h_border and not is_v_border:
			return false
	return true


static func _is_prefab_staging_pseudo_scene(sc: Dictionary) -> bool:
	if _coerce_bool(sc.get("active", false), false):
		return false
	if _coerce_bool(sc.get("navigation", true), true):
		return false
	if _coerce_bool(sc.get("token_vision", true), true):
		return false
	if not str(sc.get("background_ref", "")).is_empty():
		return false
	if not str(sc.get("foreground_ref", "")).is_empty():
		return false
	var tiles_v: Variant = sc.get("tiles", [])
	if tiles_v is Array and not (tiles_v as Array).is_empty():
		return false
	var lights_v: Variant = sc.get("lights", [])
	if lights_v is Array and not (lights_v as Array).is_empty():
		return false
	var notes_v: Variant = sc.get("notes", [])
	if notes_v is Array and not (notes_v as Array).is_empty():
		return false
	var drawings_v: Variant = sc.get("drawings", [])
	if drawings_v is Array and not (drawings_v as Array).is_empty():
		return false
	var tokens_v: Variant = sc.get("tokens", [])
	if not (tokens_v is Array) or (tokens_v as Array).is_empty():
		return false
	return _walls_are_only_canvas_border(sc)


static func _strip_html_core(html_text: String, preserve_newlines: bool) -> String:
	if html_text.is_empty():
		return ""
	var cleaned_html: String = html_text
	var rx_block := RegEx.new()
	if rx_block.compile("(?is)<(script|style)(?:\\s[^>]*)?>.*?</\\1\\s*>") == OK:
		cleaned_html = rx_block.sub(cleaned_html, " ", true)
	if preserve_newlines:
		var rx_br := RegEx.new()
		if rx_br.compile("(?i)<\\s*(?:br\\s*/?|/p|/div|/li|/tr|/h[1-6])\\s*>") == OK:
			cleaned_html = rx_br.sub(cleaned_html, "\n", true)

	var out: String = ""
	var n: int = cleaned_html.length()
	var i: int = 0
	while i < n:
		var ch: String = cleaned_html[i]
		if ch == "<":
			if cleaned_html.substr(i, 4) == "<!--":
				var cend: int = cleaned_html.find("-->", i + 4)
				if cend >= 0:
					out += " "
					i = cend + 3
					continue
				out += "<"
				i += 1
				continue
			var is_tag_start: bool = false
			if i + 1 < n:
				var c1: int = cleaned_html.unicode_at(i + 1)
				if _is_ascii_alpha(c1) or c1 == 33 or c1 == 63:
					is_tag_start = true
				elif c1 == 47 and i + 2 < n and _is_ascii_alpha(cleaned_html.unicode_at(i + 2)):
					is_tag_start = true
			if is_tag_start:
				var j: int = i + 1
				var quote: String = ""
				var close_idx: int = -1
				var aborted: bool = false
				while j < n:
					var cj: String = cleaned_html[j]
					if quote.is_empty():
						if cj == "\"" or cj == "'":
							quote = cj
						elif cj == "<":
							aborted = true
							break
						elif cj == ">":
							close_idx = j
							break
					else:
						if cj == quote:
							quote = ""
					j += 1
				if not aborted and close_idx >= 0:
					out += " "
					i = close_idx + 1
					continue
			out += "<"
			i += 1
		else:
			out += ch
			i += 1

	out = out.replace("&amp;", "&")
	out = out.replace("&lt;", "<")
	out = out.replace("&gt;", ">")
	out = out.replace("&quot;", "\"")
	out = out.replace("&#39;", "'")
	out = out.replace("&apos;", "'")
	out = out.replace("&nbsp;", " ")
	out = out.replace("&rsquo;", "'")
	out = out.replace("&lsquo;", "'")
	out = out.replace("&ldquo;", "\"")
	out = out.replace("&rdquo;", "\"")
	out = out.replace("&mdash;", "-")
	out = out.replace("&ndash;", "-")

	var rx_uuid := RegEx.new()
	if rx_uuid.compile("@[A-Za-z]+\\[[^\\]]*\\]\\{([^\\}]+)\\}") == OK:
		out = rx_uuid.sub(out, "$1", true)
	var rx_roll := RegEx.new()
	if rx_roll.compile("\\[\\[(?:/r|/roll|/gmroll)?\\s*([^\\]]+)\\]\\]") == OK:
		out = rx_roll.sub(out, "$1", true)

	var lines: PackedStringArray = out.replace("\r\n", "\n").replace("\r", "\n").split("\n", false)
	var clean_parts: Array[String] = []
	for line: String in lines:
		var words: PackedStringArray = line.split(" ", false)
		var joined: String = " ".join(words).strip_edges()
		if not joined.is_empty():
			clean_parts.append(joined)
	return ("\n" if preserve_newlines else " ").join(clean_parts).strip_edges()


static func _strip_html(html_text: String) -> String:
	return _strip_html_core(html_text, false)


static func _strip_html_multiline(html_text: String) -> String:
	return _strip_html_core(html_text, true)


static func _eval_simple_int_expr(expr: String) -> Variant:
	var compact: String = expr.replace(" ", "").replace("\t", "")
	if compact.is_empty():
		return null
	for i: int in range(compact.length()):
		var c: int = compact.unicode_at(i)
		if not ((c >= 48 and c <= 57) or c == 43 or c == 45):
			return null
	var total: int = 0
	var idx: int = 0
	var n: int = compact.length()
	while idx < n:
		var sign: int = 1
		while idx < n and (compact[idx] == "+" or compact[idx] == "-"):
			if compact[idx] == "-":
				sign = -sign
			idx += 1
		if idx >= n:
			return null
		var start_num: int = idx
		while idx < n:
			var cc: int = compact.unicode_at(idx)
			if cc >= 48 and cc <= 57:
				idx += 1
			else:
				break
		if idx == start_num:
			return null
		var num_str: String = compact.substr(start_num, idx - start_num)
		var signed_str: String = ("-" + num_str) if sign < 0 else num_str
		var parsed_term: Variant = _parse_int64_str(signed_str)
		if parsed_term == null:
			return null
		var term: int = int(parsed_term)
		if term > 0 and total > 9223372036854775807 - term:
			return null
		if term < 0 and total < (-9223372036854775807 - 1) - term:
			return null
		total += term
	return total


static func _extract_str(d: Dictionary, key: String, fallback: String = "") -> String:
	var v: Variant = d.get(key, null)
	if v is String:
		return str(v)
	return fallback


static func _pick_non_null(
	primary: Dictionary,
	primary_key: String,
	fallback: Dictionary,
	fallback_key: String,
	default_val: Variant
) -> Variant:
	var v1: Variant = primary.get(primary_key, null)
	if v1 != null:
		return v1
	var v2: Variant = fallback.get(fallback_key, null)
	if v2 != null:
		return v2
	return default_val


static func _extract_src_field(container: Dictionary, key: String) -> String:
	var v: Variant = container.get(key, null)
	if v is String:
		return str(v)
	if v is Dictionary:
		var src: Variant = (v as Dictionary).get("src", null)
		if src is String:
			return str(src)
	return ""


static func _resolve_folder_path(folder_id: Variant, raw_folders: Dictionary) -> String:
	if not (folder_id is String) or str(folder_id).is_empty():
		return ""
	var cur_id: String = str(folder_id)
	var visited: Dictionary = {}
	var parts: Array[String] = []
	while not cur_id.is_empty() and raw_folders.has(cur_id):
		if visited.has(cur_id):
			break
		visited[cur_id] = true
		var fdoc: Dictionary = raw_folders[cur_id]
		var fname: String = _extract_str(fdoc, "name", "").strip_edges()
		if not fname.is_empty():
			parts.append(fname)
		var next_id: String = _extract_str(fdoc, "folder", "").strip_edges()
		if next_id.is_empty():
			next_id = _extract_str(fdoc, "parent", "").strip_edges()
		cur_id = next_id
	parts.reverse()
	return "/".join(parts)


static func _sanitize_scene_category(raw_cat: String) -> String:
	var cleaned: String = raw_cat
	while cleaned.begins_with(char(0xFEFF)):
		cleaned = cleaned.substr(1)
	var out: String = ""
	for i: int in cleaned.length():
		var code: int = cleaned.unicode_at(i)
		if code < 32 or (code >= 127 and code <= 159):
			continue
		out += cleaned.substr(i, 1)
	return out.strip_edges().left(48).strip_edges()


static func _extract_scene_categories(raw_folders: Dictionary, scenes: Array) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	var scene_folders: Dictionary = {}
	for fid_var: Variant in raw_folders.keys():
		var fid: String = str(fid_var)
		var fdoc_var: Variant = raw_folders[fid_var]
		if not (fdoc_var is Dictionary):
			continue
		var fdoc: Dictionary = fdoc_var as Dictionary
		if _extract_str(fdoc, "type", "").strip_edges().to_lower() == "scene":
			scene_folders[fid] = fdoc
	if not scene_folders.is_empty():
		var children_by_parent: Dictionary = {}
		for fid: String in scene_folders.keys():
			var fdoc: Dictionary = scene_folders[fid] as Dictionary
			var pid: String = _extract_str(fdoc, "folder", "").strip_edges()
			if pid.is_empty():
				pid = _extract_str(fdoc, "parent", "").strip_edges()
			if not scene_folders.has(pid) or pid == fid:
				pid = ""
			if not children_by_parent.has(pid):
				children_by_parent[pid] = []
			(children_by_parent[pid] as Array).append({
				"id": fid,
				"sort": _to_int(fdoc.get("sort", 0), 0),
				"name": _extract_str(fdoc, "name", "").strip_edges(),
			})
		for pk_var: Variant in children_by_parent.keys():
			var arr: Array = children_by_parent[pk_var] as Array
			arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var sa: int = int(a["sort"])
				var sb: int = int(b["sort"])
				if sa != sb:
					return sa < sb
				var na: String = str(a["name"])
				var nb: String = str(b["name"])
				if na != nb:
					return na < nb
				return str(a["id"]) < str(b["id"])
			)
		var visited_walk: Dictionary = {}
		var stack: Array[String] = [""]
		while not stack.is_empty() and out.size() < 64:
			var cur_p: String = stack.pop_back()
			if not cur_p.is_empty():
				if visited_walk.has(cur_p):
					continue
				visited_walk[cur_p] = true
				var full_cat: String = _sanitize_scene_category(_resolve_folder_path(cur_p, raw_folders))
				if not full_cat.is_empty() and not seen.has(full_cat):
					seen[full_cat] = true
					out.append(full_cat)
					if out.size() >= 64:
						break
			var kids: Array = children_by_parent.get(cur_p, []) as Array
			for ki: int in range(kids.size() - 1, -1, -1):
				var kid_id: String = str((kids[ki] as Dictionary).get("id", ""))
				if not kid_id.is_empty() and not visited_walk.has(kid_id):
					stack.append(kid_id)
	for sc_var: Variant in scenes:
		if out.size() >= 64:
			break
		if sc_var is Dictionary:
			var sc_cat: String = _sanitize_scene_category(str((sc_var as Dictionary).get("folder_name", "")))
			if not sc_cat.is_empty() and not seen.has(sc_cat):
				seen[sc_cat] = true
				out.append(sc_cat)
	return out


static func _compute_actor_ac(sys: Dictionary, items: Array, abilities: Dictionary, prof_bonus: int, system_id: String = "") -> Dictionary:
	var dex_mod: int = int((abilities.get("dex", {"mod": 0}) as Dictionary).get("mod", 0))
	var attrs: Dictionary = sys.get("attributes", {}) if sys.get("attributes", null) is Dictionary else {}
	var ac: Dictionary = attrs.get("ac", {}) if attrs.get("ac", null) is Dictionary else {}

	if system_id.strip_edges().to_lower() == "pf2e":
		var pf_ov: Variant = _try_num_to_int(ac.get("override", null))
		if pf_ov != null:
			return {"ac": maxi(0, int(pf_ov)), "note": "", "has_ac": true}
		var pf_val: Variant = _try_num_to_int(ac.get("value", null))
		if pf_val != null:
			return {"ac": maxi(0, int(pf_val)), "note": "", "has_ac": true}
		return {"ac": 0, "note": "", "has_ac": false}

	var ov_var: Variant = _try_num_to_int(ac.get("override", null))
	if ov_var != null:
		return {"ac": int(ov_var), "note": "", "has_ac": true}

	var calc_raw: Variant = ac.get("calc", null)
	var calc_str: String = str(calc_raw).strip_edges().to_lower() if calc_raw is String else ""
	var calcs_arr: Array[String] = []
	var calcs_raw: Variant = ac.get("calcs", null)
	if calcs_raw is Array:
		for ce: Variant in calcs_raw:
			if ce is String:
				var cs: String = str(ce).strip_edges().to_lower()
				if not cs.is_empty():
					calcs_arr.append(cs)

	var flat_allowed: bool = false
	if not calc_str.is_empty():
		flat_allowed = (calc_str == "flat" or calc_str == "natural")
	else:
		flat_allowed = (
			calcs_arr.is_empty()
			or ("natural" in calcs_arr)
			or ("flat" in calcs_arr)
		)

	var flat_var: Variant = _try_num_to_int(ac.get("flat", null))
	if flat_allowed and flat_var != null:
		return {"ac": int(flat_var), "note": "天生护甲" if calc_str == "natural" else "", "has_ac": true}

	var has_armor: bool = false
	var armor_base: int = 0
	var best_eff_dex: int = dex_mod
	var best_armor_total: int = -999999
	var shield_bonus: int = 0
	var note_parts: Array[String] = []

	for item_var: Variant in items:
		if not (item_var is Dictionary):
			continue
		var item: Dictionary = item_var
		if str(item.get("type", "")).strip_edges().to_lower() != "equipment":
			continue
		var isys: Dictionary = {}
		if item.get("system", null) is Dictionary:
			isys = item["system"]
		elif item.get("data", null) is Dictionary:
			isys = item["data"]

		var equipped: bool = _coerce_bool(_pick_non_null(isys, "equipped", item, "equipped", false), false)
		if not equipped:
			continue

		var armor_dict: Dictionary = isys.get("armor", {}) if isys.get("armor", null) is Dictionary else {}
		var atype: String = ""
		if isys.get("type", null) is Dictionary:
			atype = _extract_str(isys["type"], "value", "").strip_edges().to_lower()
		if atype.is_empty():
			atype = _extract_str(armor_dict, "type", "").strip_edges().to_lower()

		var aval: int = _to_int(armor_dict.get("value", 0), 0) + _to_int(armor_dict.get("magicalBonus", 0), 0)
		var iname: String = _extract_str(item, "name", "").strip_edges()
		if atype == "shield":
			if aval > shield_bonus:
				shield_bonus = aval
				if not iname.is_empty() and not (iname in note_parts):
					note_parts.append(iname)
		elif atype in ["light", "medium", "heavy", "natural"]:
			var candidate_dex_cap: Variant = null
			var dex_raw: Variant = _try_num_to_int(armor_dict.get("dex", null))
			if dex_raw != null:
				candidate_dex_cap = int(dex_raw)
			elif atype == "medium":
				candidate_dex_cap = 2
			elif atype == "heavy":
				candidate_dex_cap = 0
			var candidate_eff_dex: int = dex_mod if candidate_dex_cap == null else mini(dex_mod, int(candidate_dex_cap))
			if (atype == "heavy" or (candidate_dex_cap != null and int(candidate_dex_cap) == 0)) and candidate_eff_dex < 0:
				candidate_eff_dex = 0
			var candidate_total: int = aval + candidate_eff_dex
			if not has_armor or candidate_total > best_armor_total:
				has_armor = true
				armor_base = aval
				best_eff_dex = candidate_eff_dex
				best_armor_total = candidate_total
				if not iname.is_empty() and not (iname in note_parts):
					note_parts.insert(0, iname)

	var eff_dex: int = best_eff_dex if has_armor else dex_mod
	var base_armor: int = armor_base if has_armor else 10
	var computed: int = base_armor + eff_dex + shield_bonus

	if calc_str == "custom" or ("custom" in calcs_arr):
		var candidate_formulas: Array[String] = []
		var f_single: Variant = ac.get("formula", null)
		if f_single is String and not str(f_single).strip_edges().is_empty():
			candidate_formulas.append(str(f_single).strip_edges())
		var f_list: Variant = ac.get("formulas", null)
		if f_list is Array:
			for f_item: Variant in f_list:
				if f_item is String and not str(f_item).strip_edges().is_empty():
					candidate_formulas.append(str(f_item).strip_edges())
		for formula: String in candidate_formulas:
			var sub_expr: String = formula
			sub_expr = sub_expr.replace("@attributes.ac.armor", str(base_armor))
			sub_expr = sub_expr.replace("@attributes.ac.dex", str(eff_dex))
			sub_expr = sub_expr.replace("@attributes.ac.shield", str(shield_bonus))
			sub_expr = sub_expr.replace("@prof", str(prof_bonus))
			for ab_k: String in ["str", "dex", "con", "int", "wis", "cha"]:
				var m_val: int = int((abilities.get(ab_k, {"mod": 0}) as Dictionary).get("mod", 0))
				sub_expr = sub_expr.replace("@abilities.%s.mod" % ab_k, str(m_val))
			var eval_res: Variant = _eval_simple_int_expr(sub_expr)
			if eval_res != null:
				return {"ac": int(eval_res), "note": "天生护甲" if note_parts.is_empty() else ", ".join(note_parts), "has_ac": true}

	return {"ac": computed, "note": ", ".join(note_parts), "has_ac": true}


static func _format_trait_set(trait_obj: Variant) -> Array[String]:
	var out: Array[String] = []
	if trait_obj is Dictionary:
		var td: Dictionary = trait_obj as Dictionary
		var vals: Variant = td.get("value", [])
		if vals is Array:
			for v: Variant in vals as Array:
				var raw_s: String = str(v).strip_edges()
				if raw_s.is_empty():
					continue
				var mapped: String = str(_DAMAGE_TYPE_CN.get(raw_s.to_lower(), raw_s))
				if not (mapped in out):
					out.append(mapped)
		var cust: String = _extract_str(td, "custom", "").strip_edges()
		if not cust.is_empty():
			for seg: String in cust.split(";", false):
				var cs: String = seg.strip_edges()
				if not cs.is_empty() and not (cs in out):
					out.append(cs)
	elif trait_obj is Array:
		for v2: Variant in trait_obj as Array:
			var s2: String = str(v2).strip_edges()
			if not s2.is_empty():
				out.append(str(_DAMAGE_TYPE_CN.get(s2.to_lower(), s2)))
	return out


static func _weapon_proficient(isys: Dictionary) -> bool:
	if not isys.has("proficient") or isys.get("proficient") == null:
		return true
	return _coerce_bool(isys.get("proficient"), true)


static func _resolve_item_quantity(isys: Dictionary, key: String = "quantity", parent_doc: Dictionary = {}) -> int:
	var raw_v: Variant = null
	if isys.has(key) and isys.get(key) != null:
		raw_v = isys.get(key)
	elif parent_doc.has(key) and parent_doc.get(key) != null:
		raw_v = parent_doc.get(key)
	else:
		return 1
	var num_v: Variant = _try_num_to_int(raw_v)
	if num_v != null:
		return clampi(int(num_v), 0, 999)
	if raw_v is String:
		var trimmed: String = str(raw_v).strip_edges()
		if trimmed.is_empty():
			return 1
		var parsed_i: Variant = _parse_int64_str(trimmed)
		if parsed_i != null:
			return clampi(int(parsed_i), 0, 999)
		if trimmed.is_valid_float():
			return clampi(int(trimmed.to_float()), 0, 999)
	return 1


static func _append_unique_trimmed(out: Array[String], seen: Dictionary, s: String) -> void:
	var clean: String = s.strip_edges()
	if not clean.is_empty() and not seen.has(clean):
		seen[clean] = true
		out.append(clean)


static func _extract_trait_list(raw_trait: Variant) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	if raw_trait is Dictionary:
		var td: Dictionary = raw_trait as Dictionary
		var vals: Variant = td.get("value", null)
		if vals is Array:
			for v: Variant in vals as Array:
				_append_unique_trimmed(out, seen, str(v))
		elif vals is String:
			for seg: String in str(vals).split(";", false):
				_append_unique_trimmed(out, seen, seg)
		var custom_s: String = _extract_str(td, "custom", "")
		if not custom_s.is_empty():
			for seg2: String in custom_s.split(";", false):
				for seg3: String in seg2.split(",", false):
					_append_unique_trimmed(out, seen, seg3)
	elif raw_trait is Array:
		for v2: Variant in raw_trait as Array:
			_append_unique_trimmed(out, seen, str(v2))
	elif raw_trait is String:
		for seg4: String in str(raw_trait).split(";", false):
			_append_unique_trimmed(out, seen, seg4)
	return out


static func _extract_item_desc(isys: Dictionary) -> String:
	var d_var: Variant = isys.get("description", null)
	if d_var is Dictionary:
		return _strip_html(_extract_str(d_var as Dictionary, "value", "")).left(1400)
	if d_var is String:
		return _strip_html(str(d_var)).left(1400)
	return ""


static func _extract_item_weight(isys: Dictionary) -> float:
	var w_var: Variant = isys.get("weight", null)
	if w_var is Dictionary:
		return maxf(0.0, _to_float((w_var as Dictionary).get("value", 0.0), 0.0))
	return maxf(0.0, _to_float(w_var, 0.0))


static func _format_dnd4_damage_obj(dmg_obj: Dictionary) -> Array:
	var formula: String = ""
	var dtype: String = ""
	var custom_d: Variant = dmg_obj.get("custom", null)
	if custom_d is Dictionary and _coerce_bool((custom_d as Dictionary).get("enabled", false), false):
		formula = _extract_str(custom_d as Dictionary, "formula", "").strip_edges()
	if formula.is_empty():
		var num_v: int = _to_int(dmg_obj.get("number", 0), 0)
		var denom_v: int = _to_int(dmg_obj.get("denomination", 0), 0)
		var bonus_s: String = str(dmg_obj.get("bonus", "")).strip_edges()
		if num_v > 0 and denom_v > 0:
			formula = "%dd%d" % [num_v, denom_v]
			if not bonus_s.is_empty() and bonus_s != "0":
				if bonus_s.begins_with("+") or bonus_s.begins_with("-"):
					formula += bonus_s
				else:
					formula += "+" + bonus_s
		elif not bonus_s.is_empty():
			formula = bonus_s
	var types_v: Variant = dmg_obj.get("types", null)
	if types_v is Array and not (types_v as Array).is_empty():
		dtype = str((types_v as Array)[0]).strip_edges()
	if formula.is_empty():
		return []
	return [formula, dtype]


static func _extract_item_combat_fields(isys: Dictionary) -> Dictionary:
	var activation_type: String = ""
	if isys.get("activation", null) is Dictionary:
		activation_type = _extract_str(isys["activation"] as Dictionary, "type", "").strip_edges().to_lower()
	var action_type: String = _extract_str(isys, "actionType", "").strip_edges().to_lower()
	var attack_bonus: Variant = _try_num_to_int(isys.get("attackBonus", null))
	var damage_parts: Array = []

	var dmg_dict: Dictionary = isys.get("damage", {}) if isys.get("damage", null) is Dictionary else {}
	var raw_parts: Variant = dmg_dict.get("parts", null)
	if raw_parts is Array:
		for p_v: Variant in raw_parts as Array:
			if p_v is Array and (p_v as Array).size() >= 1:
				var p_arr: Array = p_v as Array
				var f_str: String = str(p_arr[0]).strip_edges()
				var dt_str: String = str(p_arr[1]).strip_edges() if p_arr.size() >= 2 else ""
				if not f_str.is_empty():
					damage_parts.append([f_str, dt_str])
	if damage_parts.is_empty() and dmg_dict.get("base", null) is Dictionary:
		var base_pair: Array = _format_dnd4_damage_obj(dmg_dict["base"] as Dictionary)
		if not base_pair.is_empty():
			damage_parts.append(base_pair)

	# dnd5e 4.x activities fallback
	if isys.get("activities", null) is Dictionary:
		var acts_d: Dictionary = isys["activities"] as Dictionary
		for ak: Variant in acts_d.keys():
			var act_v: Variant = acts_d[ak]
			if not (act_v is Dictionary):
				continue
			var act_d: Dictionary = act_v as Dictionary
			if activation_type.is_empty() and act_d.get("activation", null) is Dictionary:
				activation_type = _extract_str(act_d["activation"] as Dictionary, "type", "").strip_edges().to_lower()
			var at_kind: String = _extract_str(act_d, "type", "").strip_edges().to_lower()
			if action_type.is_empty() and not at_kind.is_empty():
				if at_kind == "attack" and act_d.get("attack", null) is Dictionary:
					var atk_d: Dictionary = act_d["attack"] as Dictionary
					var atk_t: Dictionary = atk_d.get("type", {}) if atk_d.get("type", null) is Dictionary else {}
					var val_t: String = _extract_str(atk_t, "value", "").to_lower()
					var cls_t: String = _extract_str(atk_t, "classification", "").to_lower()
					if val_t == "ranged" and cls_t == "spell":
						action_type = "rsak"
					elif cls_t == "spell":
						action_type = "msak"
					elif val_t == "ranged":
						action_type = "rwak"
					else:
						action_type = "mwak"
					if attack_bonus == null:
						attack_bonus = _try_num_to_int(atk_d.get("bonus", null))
				elif at_kind == "save":
					action_type = "save"
				elif at_kind == "heal":
					action_type = "heal"
			if damage_parts.is_empty() and act_d.get("damage", null) is Dictionary:
				var admg: Dictionary = act_d["damage"] as Dictionary
				if admg.get("parts", null) is Array:
					for ap_v: Variant in admg["parts"] as Array:
						if ap_v is Dictionary:
							var ap_pair: Array = _format_dnd4_damage_obj(ap_v as Dictionary)
							if not ap_pair.is_empty():
								damage_parts.append(ap_pair)
						elif ap_v is Array and (ap_v as Array).size() >= 1:
							var ap_arr: Array = ap_v as Array
							var af_str: String = str(ap_arr[0]).strip_edges()
							var adt_str: String = str(ap_arr[1]).strip_edges() if ap_arr.size() >= 2 else ""
							if not af_str.is_empty():
								damage_parts.append([af_str, adt_str])

	return {
		"activation_type": activation_type,
		"action_type": action_type,
		"attack_bonus": attack_bonus,
		"damage_parts": damage_parts,
	}


static func _normalize_actor_items(actor_items: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it_v: Variant in actor_items:
		if not (it_v is Dictionary):
			continue
		var it: Dictionary = it_v as Dictionary
		var itype: String = _extract_str(it, "type", "").strip_edges().to_lower()
		var iname: String = _extract_str(it, "name", "").strip_edges()
		if iname.is_empty():
			continue
		var isys: Dictionary = {}
		if it.get("system", null) is Dictionary:
			isys = it["system"] as Dictionary
		elif it.get("data", null) is Dictionary:
			isys = it["data"] as Dictionary

		var equipped: bool = _coerce_bool(_pick_non_null(isys, "equipped", it, "equipped", false), false)
		var attuned: bool = _coerce_bool(isys.get("attuned", false), false) or (_to_int(isys.get("attunement", 0), 0) >= 2)
		var quantity: int = _resolve_item_quantity(isys, "quantity", it)
		var weight: float = _extract_item_weight(isys)
		var rarity: String = _extract_str(isys, "rarity", "").strip_edges()
		var desc: String = _extract_item_desc(isys)

		var type_value: String = ""
		var type_subtype: String = ""
		if isys.get("type", null) is Dictionary:
			var td: Dictionary = isys["type"] as Dictionary
			type_value = _extract_str(td, "value", "").strip_edges().to_lower()
			type_subtype = _extract_str(td, "subtype", "").strip_edges().to_lower()

		var prep_d: Dictionary = isys.get("preparation", {}) if isys.get("preparation", null) is Dictionary else {}
		var prep_mode: String = _extract_str(prep_d, "mode", "prepared").strip_edges().to_lower()
		var prepared: bool = _coerce_bool(prep_d.get("prepared", false), false)

		var armor_d: Dictionary = isys.get("armor", {}) if isys.get("armor", null) is Dictionary else {}
		var armor_type: String = type_value if not type_value.is_empty() else _extract_str(armor_d, "type", "").strip_edges().to_lower()
		var armor_val: int = _to_int(armor_d.get("value", 0), 0) + _to_int(armor_d.get("magicalBonus", 0), 0)
		var armor_dex: Variant = _try_num_to_int(armor_d.get("dex", null))

		var uses_out: Dictionary = {}
		if isys.get("uses", null) is Dictionary:
			var ud: Dictionary = isys["uses"] as Dictionary
			var umax: int = _to_int(ud.get("max", 0), 0)
			if umax > 0:
				var uval: int = _to_int(ud.get("value", umax), umax)
				var uper: String = _extract_str(ud, "per", "").strip_edges().to_lower()
				if uper.is_empty() and ud.get("recovery", null) is Array and not (ud["recovery"] as Array).is_empty():
					var rec0: Variant = (ud["recovery"] as Array)[0]
					if rec0 is Dictionary:
						uper = _extract_str(rec0 as Dictionary, "period", "").strip_edges().to_lower()
				uses_out = {"value": maxi(0, uval), "max": umax, "per": uper}

		var cb_fields: Dictionary = _extract_item_combat_fields(isys)
		var hit_dice_str: String = ""
		if isys.get("hd", null) is Dictionary:
			hit_dice_str = _extract_str(isys["hd"] as Dictionary, "denomination", "").strip_edges()
		if hit_dice_str.is_empty():
			hit_dice_str = _extract_str(isys, "hitDice", "").strip_edges()
		var hd_used: int = _to_int(isys.get("hitDiceUsed", 0), 0)
		if hd_used == 0 and isys.get("hd", null) is Dictionary:
			hd_used = _to_int((isys["hd"] as Dictionary).get("spent", 0), 0)

		var src_label: String = ""
		if isys.get("source", null) is Dictionary:
			src_label = _extract_str(isys["source"] as Dictionary, "book", _extract_str(isys["source"] as Dictionary, "custom", "")).strip_edges()
		elif isys.get("source", null) is String:
			src_label = str(isys["source"]).strip_edges()

		var subclass_ref: String = _extract_str(isys, "subclass", "").strip_edges()
		if subclass_ref.is_empty():
			subclass_ref = _extract_str(isys, "classIdentifier", "").strip_edges()
		var identifier: String = _extract_str(isys, "identifier", "").strip_edges()

		var prop_strs: Array[String] = []
		var props_v: Variant = isys.get("properties", null)
		if props_v is Array:
			for pv: Variant in props_v as Array:
				var ps: String = str(pv).strip_edges()
				if not ps.is_empty():
					prop_strs.append(ps)
		elif props_v is Dictionary:
			for pk: Variant in (props_v as Dictionary).keys():
				if _coerce_bool((props_v as Dictionary)[pk], false):
					prop_strs.append(str(pk).strip_edges())

		out.append({
			"name": iname,
			"type": itype,
			"equipped": equipped,
			"attuned": attuned,
			"quantity": quantity,
			"weight": weight,
			"rarity": rarity,
			"description": desc,
			"level": _to_int(isys.get("level", 0), 0),
			"levels": _to_int(isys.get("levels", 0), 0),
			"identifier": identifier,
			"subclass": subclass_ref,
			"hit_dice": hit_dice_str,
			"hit_dice_used": hd_used,
			"prepared": prepared,
			"prep_mode": prep_mode,
			"activation_type": str(cb_fields["activation_type"]),
			"action_type": str(cb_fields["action_type"]),
			"attack_bonus": cb_fields["attack_bonus"],
			"proficient": _weapon_proficient(isys),
			"damage_parts": cb_fields["damage_parts"],
			"properties": prop_strs,
			"armor": {"type": armor_type, "value": armor_val, "dex": armor_dex},
			"type_value": type_value,
			"type_subtype": type_subtype,
			"uses": uses_out,
			"source": src_label,
			"requirements": _extract_str(isys, "requirements", "").strip_edges(),
		})
	return out


static func _index_token_deltas(raw_deltas: Variant) -> Dictionary:
	var by_pair: Dictionary = {}
	var by_exact: Dictionary = {}
	if raw_deltas is Dictionary:
		var d: Dictionary = raw_deltas as Dictionary
		for k_v: Variant in d.keys():
			var rec_key: String = str(k_v)
			var doc_v: Variant = d[k_v]
			if not (doc_v is Dictionary):
				continue
			by_exact[rec_key] = doc_v
			var parts: PackedStringArray = rec_key.split(".", false)
			if parts.size() >= 2:
				var pair_k: String = "%s.%s" % [parts[0], parts[1]]
				if not by_pair.has(pair_k):
					by_pair[pair_k] = doc_v
	elif raw_deltas is Array:
		for doc_v2: Variant in raw_deltas as Array:
			if not (doc_v2 is Dictionary):
				continue
			var doc2: Dictionary = doc_v2 as Dictionary
			var p_id: String = _extract_str(doc2, "parent", "")
			var d_id: String = _extract_str(doc2, "_id", "")
			if not p_id.is_empty():
				by_pair[p_id] = doc2
				if not d_id.is_empty():
					by_exact["%s.%s" % [p_id, d_id]] = doc2
	return {"by_pair": by_pair, "by_exact": by_exact}


static func _resolve_token_vitals(
	tokdoc: Dictionary,
	delta_index: Dictionary,
	sid: String,
	tid: String,
	linked_actor: Dictionary,
	tok_link: bool,
	system_id: String = ""
) -> Dictionary:
	var is_pf2e: bool = (system_id.strip_edges().to_lower() == "pf2e")
	var actor_type: String = str(linked_actor.get("actor_type", "npc")) if not linked_actor.is_empty() else "npc"
	if actor_type == "loot":
		return {
			"hp_value": 0,
			"hp_max": 0,
			"hp_temp": 0,
			"ac": 0,
			"has_hp": false,
			"has_ac": false,
		}
	var default_ac: int = 0 if is_pf2e else 10
	var hp_max: int = maxi(0, _to_int(linked_actor.get("hp_max", 0), 0)) if not linked_actor.is_empty() else 0
	var hp_value: int = maxi(0, _to_int(linked_actor.get("hp_value", hp_max), hp_max)) if not linked_actor.is_empty() else 0
	var hp_temp: int = maxi(0, _to_int(linked_actor.get("hp_temp", 0), 0)) if not linked_actor.is_empty() else 0
	var ac: int = maxi(0, _to_int(linked_actor.get("ac", default_ac), default_ac)) if not linked_actor.is_empty() else default_ac
	var has_ac: bool = bool(linked_actor.get("has_ac", not is_pf2e)) if not linked_actor.is_empty() else (not is_pf2e)

	var delta_doc: Dictionary = {}
	var raw_delta: Variant = tokdoc.get("delta", null)
	if raw_delta is Dictionary and not (raw_delta as Dictionary).is_empty():
		delta_doc = raw_delta as Dictionary
	else:
		var by_exact: Dictionary = delta_index.get("by_exact", {})
		var by_pair: Dictionary = delta_index.get("by_pair", {})
		var pair_k: String = "%s.%s" % [sid, tid]
		if raw_delta is String and not str(raw_delta).is_empty():
			var exact_k: String = "%s.%s.%s" % [sid, tid, str(raw_delta)]
			if by_exact.has(exact_k):
				delta_doc = by_exact[exact_k] as Dictionary
			elif by_exact.has("%s.%s" % [tid, str(raw_delta)]):
				delta_doc = by_exact["%s.%s" % [tid, str(raw_delta)]] as Dictionary
		if delta_doc.is_empty() and by_exact.has(pair_k):
			delta_doc = by_exact[pair_k] as Dictionary
		if delta_doc.is_empty() and by_pair.has(pair_k):
			delta_doc = by_pair[pair_k] as Dictionary
		if delta_doc.is_empty() and not tid.is_empty() and by_pair.has(tid):
			delta_doc = by_pair[tid] as Dictionary

	if delta_doc.is_empty() and tokdoc.get("actorData", null) is Dictionary and not (tokdoc["actorData"] as Dictionary).is_empty():
		delta_doc = tokdoc["actorData"] as Dictionary

	if not tok_link and not delta_doc.is_empty():
		var ov_sys: Dictionary = {}
		if delta_doc.get("system", null) is Dictionary:
			ov_sys = delta_doc["system"] as Dictionary
		elif delta_doc.get("data", null) is Dictionary:
			ov_sys = delta_doc["data"] as Dictionary
		var ov_attrs: Dictionary = ov_sys.get("attributes", {}) if ov_sys.get("attributes", null) is Dictionary else {}
		if ov_attrs.get("hp", null) is Dictionary:
			var ov_hp: Dictionary = ov_attrs["hp"] as Dictionary
			var ov_max: Variant = _try_num_to_int(ov_hp.get("max", null))
			if ov_max != null:
				hp_max = maxi(0, int(ov_max))
			var ov_val: Variant = _try_num_to_int(ov_hp.get("value", null))
			if ov_val != null:
				hp_value = maxi(0, int(ov_val))
			var ov_temp: Variant = _try_num_to_int(ov_hp.get("temp", null))
			if ov_temp != null:
				hp_temp = maxi(0, int(ov_temp))
		if ov_attrs.get("ac", null) is Dictionary:
			var ov_ac_d: Dictionary = ov_attrs["ac"] as Dictionary
			var ac_cand: Variant = _try_num_to_int(ov_ac_d.get("override", null))
			if ac_cand == null:
				var ov_calc_raw: Variant = ov_ac_d.get("calc", null)
				var ov_calc_str: String = str(ov_calc_raw).strip_edges().to_lower() if ov_calc_raw is String else ""
				var ov_flat_allowed: bool = ov_calc_str.is_empty() or ov_calc_str == "flat" or ov_calc_str == "natural"
				if ov_flat_allowed:
					ac_cand = _try_num_to_int(ov_ac_d.get("flat", null))
			# R-6: gate ov_ac_d.get("value") strictly under is_pf2e so D&D default value=10 never clobbers armored AC
			if ac_cand == null and is_pf2e:
				ac_cand = _try_num_to_int(ov_ac_d.get("value", null))
			if ac_cand != null:
				ac = maxi(0, int(ac_cand))
				has_ac = true

	# R-2: PF2e PC / familiar without persisted hp.max
	if is_pf2e and hp_max <= 0 and hp_value > 0:
		hp_max = hp_value

	return {
		"hp_value": hp_value,
		"hp_max": hp_max,
		"hp_temp": hp_temp,
		"ac": ac,
		"has_hp": hp_max > 0 or (is_pf2e and hp_value > 0),
		"has_ac": has_ac,
	}


static func _format_item_action_desc(item: Dictionary, isys: Dictionary, abilities: Dictionary, prof_bonus: int) -> String:
	var raw_desc: String = ""
	if isys.get("description", null) is Dictionary:
		raw_desc = _extract_str(isys["description"] as Dictionary, "value", "")
	elif isys.get("description", null) is String:
		raw_desc = str(isys["description"])
	var clean_desc: String = _strip_html(raw_desc)

	var itype: String = _extract_str(item, "type", "").strip_edges().to_lower()
	var cb_desc: Dictionary = _extract_item_combat_fields(isys)
	var action_type: String = str(cb_desc.get("action_type", ""))
	var prefix_parts: Array[String] = []
	if itype == "weapon" or action_type in ["mwak", "rwak", "msak", "rsak"]:
		var ab_key: String = _extract_str(isys, "ability", "").strip_edges().to_lower()
		if ab_key.is_empty():
			ab_key = "dex" if action_type in ["rwak", "rsak"] else "str"
		var ab_mod: int = int((abilities.get(ab_key, {"mod": 0}) as Dictionary).get("mod", 0))
		var atk_b_v: Variant = cb_desc.get("attack_bonus", null)
		var atk_bonus_extra: int = _to_int(atk_b_v, 0) if atk_b_v != null else 0
		var is_prof: bool = _weapon_proficient(isys) if itype == "weapon" else true
		var total_atk: int = ab_mod + (prof_bonus if is_prof else 0) + atk_bonus_extra
		var atk_label: String = "近战或远程攻击"
		if action_type == "mwak":
			atk_label = "近战武器攻击"
		elif action_type == "rwak":
			atk_label = "远程武器攻击"
		elif action_type == "msak":
			atk_label = "近战法术攻击"
		elif action_type == "rsak":
			atk_label = "远程法术攻击"
		if not clean_desc.contains("命中") and not clean_desc.to_lower().contains("hit:"):
			prefix_parts.append("%s：命中 %s%d" % [atk_label, "+" if total_atk >= 0 else "", total_atk])

		var parts_var: Variant = cb_desc.get("damage_parts", [])
		if parts_var is Array and not (parts_var as Array).is_empty() and not clean_desc.contains("伤害") and not clean_desc.to_lower().contains("damage"):
			var dmg_strs: Array[String] = []
			for dp: Variant in parts_var as Array:
				if dp is Array and (dp as Array).size() >= 1:
					var d_arr: Array = dp as Array
					var expr_s: String = str(d_arr[0]).replace("@mod", str(ab_mod)).strip_edges()
					var dt_raw: String = str(d_arr[1]).strip_edges().to_lower() if d_arr.size() >= 2 else ""
					var dt_cn: String = str(_DAMAGE_TYPE_CN.get(dt_raw, dt_raw))
					if not expr_s.is_empty():
						dmg_strs.append(("%s %s" % [expr_s, dt_cn]).strip_edges())
			if not dmg_strs.is_empty():
				prefix_parts.append("伤害：" + " + ".join(dmg_strs))

	var combined: String = ""
	if not prefix_parts.is_empty() and not clean_desc.is_empty():
		combined = "；".join(prefix_parts) + "。" + clean_desc
	elif not prefix_parts.is_empty():
		combined = "；".join(prefix_parts)
	else:
		combined = clean_desc
	return combined.left(1200)


static func _make_safe_slug(aid: String, aname: String) -> String:
	var raw: String = aid if not aid.is_empty() else aname
	var out: String = "fvtt_"
	for i: int in raw.length():
		var c: int = raw.unicode_at(i)
		if (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95 or c == 45:
			out += char(c).to_lower()
	if out == "fvtt_":
		out = "fvtt_" + aname.sha256_text().left(12)
	return out.left(64)


static func _normalize_actor_lookup_name(raw_name: String) -> String:
	var s: String = raw_name.strip_edges().to_lower()
	if s.is_empty():
		return ""
	for _pass_idx: int in range(4):
		var prev: String = s
		if s.ends_with(")") or s.ends_with("）") or s.ends_with("]"):
			var open_ch: String = "(" if s.ends_with(")") else ("（" if s.ends_with("）") else "[")
			var open_pos: int = s.rfind(open_ch)
			if open_pos > 0:
				var inner: String = s.substr(open_pos + 1, s.length() - open_pos - 2).strip_edges()
				if inner.begins_with("#"):
					inner = inner.substr(1).strip_edges()
				if inner.is_valid_int():
					s = s.substr(0, open_pos).strip_edges()
		var hash_pos: int = s.rfind("#")
		if hash_pos > 0:
			var tail_num: String = s.substr(hash_pos + 1).strip_edges()
			if tail_num.is_valid_int():
				s = s.substr(0, hash_pos).strip_edges()
		var sp_pos: int = s.rfind(" ")
		if sp_pos > 0:
			var tail_tok: String = s.substr(sp_pos + 1).strip_edges()
			if tail_tok.is_valid_int():
				s = s.substr(0, sp_pos).strip_edges()
		for suffix: String in [" marker", " token", " icon", "-marker", "_marker", " 标记", " 棋子", " 占位"]:
			if s.ends_with(suffix) and s.length() > suffix.length():
				s = s.substr(0, s.length() - suffix.length()).strip_edges()
		if s == prev:
			break
	return s


static func _group_sublevel_by_parent(sublevel_container: Variant) -> Dictionary:
	var grouped: Dictionary = {}
	if sublevel_container is Dictionary:
		var sdict: Dictionary = sublevel_container
		for k_var: Variant in sdict.keys():
			var rec_key: String = str(k_var)
			var doc_var: Variant = sdict[k_var]
			if not (doc_var is Dictionary):
				continue
			var dot: int = rec_key.rfind(".")
			var parent_id: String = rec_key.substr(0, dot) if dot > 0 else ""
			if parent_id.is_empty():
				parent_id = _extract_str(doc_var as Dictionary, "parent", "")
			if parent_id.is_empty():
				continue
			if not grouped.has(parent_id):
				grouped[parent_id] = []
			(grouped[parent_id] as Array).append(doc_var)
	elif sublevel_container is Array:
		for doc_var2: Variant in sublevel_container:
			if not (doc_var2 is Dictionary):
				continue
			var p_id: String = _extract_str(doc_var2 as Dictionary, "parent", "")
			if p_id.is_empty():
				continue
			if not grouped.has(p_id):
				grouped[p_id] = []
			(grouped[p_id] as Array).append(doc_var2)
	return grouped


static func _pick_child_docs(parent_doc: Dictionary, field: String, sublevel_by_parent: Dictionary, parent_id: String) -> Array:
	var embedded: Variant = parent_doc.get(field, null)
	if embedded is Array:
		var dict_items: Array = []
		for el: Variant in (embedded as Array):
			if el is Dictionary:
				dict_items.append(el)
		if not dict_items.is_empty():
			return dict_items
	return sublevel_by_parent.get(parent_id, [])


static func _extract_manifest_meta_norm(wj: Dictionary, manifest_kind: String) -> Dictionary:
	var wid: String = _extract_str(wj, "id", "").strip_edges()
	if wid.is_empty():
		wid = _extract_str(wj, "name", "").strip_edges()
	if wid.is_empty():
		wid = "fvtt_world"
	var wtitle: String = _extract_str(wj, "title", "").strip_edges()
	if wtitle.is_empty():
		wtitle = wid

	var sys_id: String = _extract_str(wj, "system", "").strip_edges()
	var sys_ver: String = _extract_str(wj, "systemVersion", "").strip_edges()
	var rel_v: Variant = wj.get("relationships", null)
	if rel_v is Dictionary:
		var rel_sys: Variant = (rel_v as Dictionary).get("systems", null)
		if rel_sys is Array:
			for si: Variant in rel_sys as Array:
				if si is Dictionary:
					var sd: Dictionary = si as Dictionary
					var sid_c: String = _extract_str(sd, "id", "").strip_edges()
					if sys_id.is_empty() and not sid_c.is_empty():
						sys_id = sid_c
					if sys_ver.is_empty():
						var sc_v: Variant = sd.get("compatibility", null)
						if sc_v is Dictionary:
							sys_ver = _extract_str(sc_v as Dictionary, "verified", "").strip_edges()
							if sys_ver.is_empty():
								sys_ver = _extract_str(sc_v as Dictionary, "minimum", "").strip_edges()
						if sys_ver.is_empty():
							sys_ver = _extract_str(sd, "version", "").strip_edges()
					if not sys_id.is_empty():
						break
				elif si is String:
					var s_str: String = str(si).strip_edges()
					if sys_id.is_empty() and not s_str.is_empty():
						sys_id = s_str
						break

	if sys_id.is_empty():
		var leg_sys: Variant = wj.get("systems", null)
		if leg_sys is Array:
			for lsi: Variant in leg_sys as Array:
				if lsi is Dictionary:
					var l_id: String = _extract_str(lsi as Dictionary, "id", "").strip_edges()
					if not l_id.is_empty():
						sys_id = l_id
						break
				elif lsi is String:
					var l_str: String = str(lsi).strip_edges()
					if not l_str.is_empty():
						sys_id = l_str
						break

	if sys_id.is_empty():
		var packs_v: Variant = wj.get("packs", null)
		if packs_v is Array:
			for p_v: Variant in packs_v as Array:
				if p_v is Dictionary:
					var p_sys: String = _extract_str(p_v as Dictionary, "system", "").strip_edges()
					if not p_sys.is_empty():
						sys_id = p_sys
						break

	var core_ver: String = _extract_str(wj, "coreVersion", "").strip_edges()
	if core_ver.is_empty():
		var compat_v: Variant = wj.get("compatibility", null)
		if compat_v is Dictionary:
			core_ver = _extract_str(compat_v as Dictionary, "verified", "").strip_edges()
			if core_ver.is_empty():
				core_ver = _extract_str(compat_v as Dictionary, "minimum", "").strip_edges()
	if core_ver.is_empty():
		core_ver = _extract_str(wj, "compatibleCoreVersion", "").strip_edges()
	if core_ver.is_empty() and manifest_kind != "module":
		core_ver = _extract_str(wj, "version", "").strip_edges()

	return {
		"id": wid,
		"title": wtitle,
		"system": sys_id,
		"system_version": sys_ver,
		"core_version": core_ver,
	}


static func _register_asset(
	raw_ref: String,
	world_id: String,
	source: RefCounted,
	assets: Dictionary,
	warnings: Array[String],
	unsupported_refs: Dictionary,
	skip_missing_assets: bool = true,
	enabled: bool = true
) -> String:
	if not enabled:
		return ""
	var trimmed: String = raw_ref.strip_edges()
	if trimmed.is_empty():
		return ""
	var resolved: Dictionary = {}
	if source != null and source.has_method("resolve_asset_ref"):
		var res_var: Variant = source.resolve_asset_ref(trimmed, world_id)
		if res_var is Dictionary:
			resolved = res_var
	else:
		var low: String = trimmed.to_lower()
		if low.begins_with("http://") or low.begins_with("https://"):
			resolved = {"kind": "remote", "rel_path": "", "url": trimmed, "exists": true, "unsafe": false, "ext": ""}
		else:
			resolved = {"kind": "local", "rel_path": trimmed, "url": "", "exists": false, "unsafe": false, "ext": trimmed.get_extension().to_lower()}

	var kind_var: Variant = resolved.get("kind", "empty")
	var kind: String = str(kind_var) if kind_var is String else "empty"
	if kind == "empty":
		return ""

	var sk_var: Variant = source.get_source_kind() if (source != null and source.has_method("get_source_kind")) else ""
	var source_kind: String = str(sk_var) if sk_var is String else ""
	var ext_var: Variant = resolved.get("ext", "")
	var ext: String = str(ext_var).to_lower() if ext_var is String else ""
	var is_unsafe: bool = (kind == "unsafe" or _coerce_bool(resolved.get("unsafe", false), false))
	var is_unsupported_ext: bool = (ext == "gif")

	var logical_ref: String = ""
	var resolved_path_or_url: String = ""
	var external_or_missing: bool = false

	if kind == "remote":
		var url_var: Variant = resolved.get("url", trimmed)
		logical_ref = str(url_var) if url_var is String else trimmed
		resolved_path_or_url = logical_ref
		source_kind = "remote"
		external_or_missing = true
	elif is_unsafe:
		logical_ref = trimmed
		resolved_path_or_url = ""
		external_or_missing = true
		if not unsupported_refs.has(logical_ref):
			unsupported_refs[logical_ref] = true
			warnings.append("已拦截不安全资源引用：" + logical_ref)
	else:
		var rel_var: Variant = resolved.get("rel_path", trimmed)
		logical_ref = str(rel_var) if rel_var is String else trimmed
		resolved_path_or_url = logical_ref
		external_or_missing = not _coerce_bool(resolved.get("exists", false), false)

	if is_unsupported_ext:
		if skip_missing_assets:
			if not assets.has(logical_ref):
				warnings.append("检测到已跳过的 GIF 图片格式（将占位降级）：" + logical_ref)
		else:
			if not unsupported_refs.has(logical_ref):
				unsupported_refs[logical_ref] = true
				warnings.append("检测到不支持的 GIF 图片格式：" + logical_ref)

	if not assets.has(logical_ref):
		var meta_d: Dictionary = {}
		meta_d["kind"] = kind
		meta_d["source_kind"] = source_kind
		meta_d["resolved_path_or_url"] = resolved_path_or_url
		meta_d["external_or_missing"] = external_or_missing
		meta_d["unsupported_ext"] = is_unsupported_ext
		meta_d["unsafe"] = is_unsafe
		meta_d["ext"] = ext
		assets[logical_ref] = meta_d
	return logical_ref


static func _extract_scene_link_from_text(raw_text: String) -> String:
	if raw_text.is_empty():
		return ""
	var rx := RegEx.new()
	if rx.compile("@(?:Scene|UUID)\\[(?:Scene\\.)?([A-Za-z0-9]{12,32})\\]") == OK:
		var m: RegExMatch = rx.search(raw_text)
		if m != null:
			return m.get_string(1)
	return ""


static func _parse_hex_color(hex_str: Variant, alpha: float = 1.0, fallback: Color = Color.BLACK) -> Color:
	var a_clamped: float = clampf(alpha if is_finite(alpha) else 1.0, 0.0, 1.0)
	if hex_str is String:
		var s: String = (hex_str as String).strip_edges()
		if not s.is_empty() and Color.html_is_valid(s):
			var c: Color = Color.html(s)
			c.a = clampf(c.a * a_clamped, 0.0, 1.0)
			return c
	var fb: Color = fallback
	fb.a = a_clamped
	return fb


func normalize(
	world_json: Variant = {},
	collections: Variant = {},
	source: RefCounted = null,
	options: Variant = {},
	session: RefCounted = null
) -> Dictionary:
	if not (world_json is Dictionary):
		return {"ok": false, "reason": "invalid_world_json"}
	if not (collections is Dictionary):
		return {"ok": false, "reason": "missing_required_collections"}
	var wj: Dictionary = world_json
	var cols: Dictionary = collections
	var opts: Dictionary = options if (options is Dictionary) else {}

	var import_scenes: bool = _coerce_bool(opts.get("import_scenes", true), true)
	var import_characters: bool = _coerce_bool(opts.get("import_characters", true), true)
	var import_monsters: bool = _coerce_bool(opts.get("import_monsters", true), true)
	var import_notes_drawings: bool = _coerce_bool(opts.get("import_notes_drawings", import_scenes), import_scenes)
	var skip_missing_assets: bool = _coerce_bool(opts.get("skip_missing_assets", true), true)
	var include_hidden: bool = _coerce_bool(opts.get("include_hidden", true), true)
	var download_remote_assets: bool = _coerce_bool(opts.get("download_remote_assets", true), true)

	var scenes_col: Dictionary = cols.get("scenes", {}) if cols.get("scenes", null) is Dictionary else {}
	var actors_col: Dictionary = cols.get("actors", {}) if cols.get("actors", null) is Dictionary else {}
	var folders_col: Dictionary = cols.get("folders", {}) if cols.get("folders", null) is Dictionary else {}
	var journal_col: Dictionary = cols.get("journal", {}) if cols.get("journal", null) is Dictionary else {}
	var users_col: Dictionary = cols.get("users", {}) if cols.get("users", null) is Dictionary else {}

	var scenes_ok: bool = _coerce_bool(scenes_col.get("ok", false), false)
	var actors_ok: bool = _coerce_bool(actors_col.get("ok", false), false)
	if not scenes_ok and not actors_ok:
		return {"ok": false, "reason": "missing_required_collections"}

	var warnings: Array[String] = []
	if source != null and source.has_method("get_warnings"):
		var src_warnings: Variant = source.get_warnings()
		if src_warnings is Array:
			for sw: Variant in src_warnings:
				warnings.append(str(sw))
	var col_parse_errors: int = 0
	for w_col: Variant in [scenes_col, actors_col, cols.get("pack_actors", {}), folders_col, journal_col, users_col]:
		if w_col is Dictionary:
			var col_dict: Dictionary = w_col
			col_parse_errors += _to_int(col_dict.get("parse_errors", 0), 0)
			var col_warnings: Variant = col_dict.get("warnings", [])
			if col_warnings is Array:
				for wm: Variant in col_warnings:
					warnings.append(str(wm))

	var gm_user_ids: Dictionary = {}
	var user_docs: Array = users_col.get("docs", []) if users_col.get("docs", null) is Array else []
	for u_var: Variant in user_docs:
		if u_var is Dictionary:
			var udoc: Dictionary = u_var as Dictionary
			var uid_s: String = _extract_str(udoc, "_id", "")
			if not uid_s.is_empty() and _to_int(udoc.get("role", 0), 0) >= 3:
				gm_user_ids[uid_s] = true

	if not scenes_ok:
		warnings.append("未找到 scenes 集合，将按空场景列表导入")
	if not actors_ok:
		warnings.append("未找到 actors 集合，将按空角色/怪物列表导入")

	var manifest_kind: String = ""
	if source != null and source.has_method("get_manifest_kind"):
		var mk_var: Variant = source.get_manifest_kind()
		if mk_var is String:
			manifest_kind = str(mk_var).strip_edges().to_lower()
	if manifest_kind.is_empty():
		var has_world_sys: bool = not _extract_str(wj, "system", "").strip_edges().is_empty()
		var has_world_cv: bool = not _extract_str(wj, "coreVersion", "").strip_edges().is_empty() or not _extract_str(wj, "compatibleCoreVersion", "").strip_edges().is_empty()
		if has_world_sys or has_world_cv:
			manifest_kind = "world"
		elif wj.get("relationships", null) is Dictionary and _extract_str(wj, "system", "").strip_edges().is_empty():
			manifest_kind = "module"
		else:
			manifest_kind = "world"

	var mmeta: Dictionary = _extract_manifest_meta_norm(wj, manifest_kind)
	var world_id: String = str(mmeta["id"])
	var world_title: String = str(mmeta["title"])
	var core_version: String = str(mmeta["core_version"])
	var system_id: String = str(mmeta["system"])
	var system_version: String = str(mmeta["system_version"])
	var is_pf2e: bool = (system_id.strip_edges().to_lower() == "pf2e")
	var sk_var: Variant = source.get_source_kind() if (source != null and source.has_method("get_source_kind")) else ""
	var source_kind: String = str(sk_var) if sk_var is String else ""

	var assets: Dictionary = {}
	var unsupported_refs: Dictionary = {}
	var world_bg_ref: String = _register_asset(
		_extract_str(wj, "background", ""),
		world_id,
		source,
		assets,
		warnings,
		unsupported_refs,
		skip_missing_assets,
		import_scenes
	)

	var world_meta: Dictionary = {}
	world_meta["id"] = world_id
	world_meta["title"] = world_title
	world_meta["core_version"] = core_version
	world_meta["system"] = system_id
	world_meta["system_version"] = system_version
	world_meta["manifest_kind"] = manifest_kind
	world_meta["source_kind"] = source_kind
	world_meta["background_ref"] = world_bg_ref

	# Folders
	var raw_folders: Dictionary = {}
	var folder_docs: Array = folders_col.get("docs", []) if folders_col.get("docs", null) is Array else []
	for f_var: Variant in folder_docs:
		if f_var is Dictionary:
			var fdoc: Dictionary = f_var
			var fid: String = _extract_str(fdoc, "_id", "")
			if not fid.is_empty():
				raw_folders[fid] = fdoc

	# Journals (for resolving Scene Note pins & cross-scene links)
	var journal_docs: Array = journal_col.get("docs", []) if journal_col.get("docs", null) is Array else []
	var journal_sublevels: Dictionary = journal_col.get("sublevels", {}) if journal_col.get("sublevels", null) is Dictionary else {}
	var pages_by_journal: Dictionary = _group_sublevel_by_parent(journal_sublevels.get("journal.pages", {}))
	var journal_by_id: Dictionary = {}
	for j_var: Variant in journal_docs:
		if not (j_var is Dictionary):
			continue
		var jdoc: Dictionary = j_var as Dictionary
		var jid: String = _extract_str(jdoc, "_id", "")
		if jid.is_empty():
			continue
		var jname: String = _extract_str(jdoc, "name", "").strip_edges()
		var raw_pages: Array = _pick_child_docs(jdoc, "pages", pages_by_journal, jid)
		var page_texts: Array[String] = []
		var page_map: Dictionary = {}
		var raw_html_concat: String = ""
		if not raw_pages.is_empty():
			for pg_var: Variant in raw_pages:
				if not (pg_var is Dictionary):
					continue
				var pg: Dictionary = pg_var as Dictionary
				var pg_id: String = _extract_str(pg, "_id", "")
				var pg_name: String = _extract_str(pg, "name", "").strip_edges()
				var pg_type: String = _extract_str(pg, "type", "text").strip_edges().to_lower()
				var pg_html: String = ""
				if pg.get("text", null) is Dictionary:
					pg_html = _extract_str(pg["text"] as Dictionary, "content", "")
				elif pg.get("content", null) is String:
					pg_html = str(pg["content"])
				raw_html_concat += " " + pg_html
				var pg_clean: String = _strip_html_multiline(pg_html)
				if pg_type == "image" and pg_clean.is_empty():
					var pg_src: String = _extract_str(pg, "src", "")
					if not pg_src.is_empty():
						pg_clean = "[图片] " + pg_src.get_file()
				var pg_full: String = pg_clean
				if not pg_name.is_empty() and pg_name != jname and not pg_clean.begins_with(pg_name):
					pg_full = (pg_name + "\n" + pg_clean).strip_edges()
				if not pg_id.is_empty():
					page_map[pg_id] = pg_full
				if not pg_full.is_empty():
					page_texts.append(pg_full)
		else:
			var v9_html: String = _extract_str(jdoc, "content", "")
			raw_html_concat = v9_html
			var v9_clean: String = _strip_html_multiline(v9_html)
			if not v9_clean.is_empty():
				page_texts.append(v9_clean)
		var j_entry: Dictionary = {}
		j_entry["id"] = jid
		j_entry["name"] = jname
		j_entry["text"] = "\n\n".join(page_texts).left(8192)
		j_entry["pages"] = page_map
		j_entry["linked_scene_id"] = _extract_scene_link_from_text(raw_html_concat)
		journal_by_id[jid] = j_entry

	# Actors (MUST normalize ALL actors before import_characters / import_monsters filtering)
	var actor_docs: Array = actors_col.get("docs", []) if actors_col.get("docs", null) is Array else []
	var actors_sublevels: Dictionary = actors_col.get("sublevels", {}) if actors_col.get("sublevels", null) is Dictionary else {}
	var items_by_actor: Dictionary = _group_sublevel_by_parent(actors_sublevels.get("actors.items", {}))

	var pack_actors_col: Dictionary = cols.get("pack_actors", {}) if cols.get("pack_actors", null) is Dictionary else {}
	var pack_actor_docs: Array = pack_actors_col.get("docs", []) if pack_actors_col.get("docs", null) is Array else []
	var pack_actors_sublevels: Dictionary = pack_actors_col.get("sublevels", {}) if pack_actors_col.get("sublevels", null) is Dictionary else {}
	var pack_items_by_actor: Dictionary = _group_sublevel_by_parent(pack_actors_sublevels.get("actors.items", {}))

	var all_actors: Array[Dictionary] = []
	var actor_by_id: Dictionary = {}
	var actor_by_exact_name: Dictionary = {}
	var actor_by_base_name: Dictionary = {}
	var pack_actor_by_id: Dictionary = {}
	var pack_actor_by_exact_name: Dictionary = {}
	var pack_actor_by_base_name: Dictionary = {}
	var pack_dummy_assets: Dictionary = {}
	var pack_dummy_warnings: Array[String] = []
	var pack_dummy_unsup: Dictionary = {}
	var total_actor_items: int = 0
	var pack_actor_items_box: Array[int] = [0]

	var combined_actor_inputs: Array[Dictionary] = []
	var seen_world_actor_ids: Dictionary = {}
	for w_a_var: Variant in actor_docs:
		if w_a_var is Dictionary:
			var w_aid: String = _extract_str(w_a_var as Dictionary, "_id", "")
			if not w_aid.is_empty():
				seen_world_actor_ids[w_aid] = true
			combined_actor_inputs.append({"doc": w_a_var, "is_pack": false})
	for p_a_var: Variant in pack_actor_docs:
		if p_a_var is Dictionary:
			var p_aid: String = _extract_str(p_a_var as Dictionary, "_id", "")
			if p_aid.is_empty() or seen_world_actor_ids.has(p_aid):
				continue
			seen_world_actor_ids[p_aid] = true
			combined_actor_inputs.append({"doc": p_a_var, "is_pack": true})

	for a_entry: Dictionary in combined_actor_inputs:
		var is_pack_actor: bool = bool(a_entry.get("is_pack", false))
		var adoc: Dictionary = a_entry["doc"] as Dictionary
		var aid: String = _extract_str(adoc, "_id", "")
		var aname: String = _extract_str(adoc, "name", "").strip_edges()
		if aname.is_empty():
			aname = "Unnamed Actor"
		var raw_type: String = _extract_str(adoc, "type", "npc").strip_edges().to_lower()
		var actor_type: String = "character" if raw_type == "character" else ("loot" if (is_pf2e and raw_type == "loot") else "npc")

		var sys: Dictionary = {}
		if adoc.get("system", null) is Dictionary:
			sys = adoc["system"]
		elif adoc.get("data", null) is Dictionary:
			sys = adoc["data"]

		var actor_items: Array = _pick_child_docs(adoc, "items", pack_items_by_actor if is_pack_actor else items_by_actor, aid)
		if not is_pack_actor:
			total_actor_items += actor_items.size()

		var details: Dictionary = sys.get("details", {}) if sys.get("details", null) is Dictionary else {}
		var cr_or_level: float = 0.0
		var class_rows: Array[Dictionary] = []
		var class_summary_parts: Array[String] = []
		if actor_type == "character":
			var raw_pc_lvl: Variant = details.get("level", null)
			var lvl_var: Variant = _try_num_to_int((raw_pc_lvl as Dictionary).get("value", null)) if (raw_pc_lvl is Dictionary) else _try_num_to_int(raw_pc_lvl)
			var lvl_sum: int = 0
			for it_var: Variant in actor_items:
				if not (it_var is Dictionary):
					continue
				var it: Dictionary = it_var
				if str(it.get("type", "")).strip_edges().to_lower() == "class":
					var isys_c: Dictionary = it.get("system", {}) if it.get("system", null) is Dictionary else (it.get("data", {}) if it.get("data", null) is Dictionary else {})
					var clvl: int = _to_int(isys_c.get("levels", 0), 0)
					lvl_sum += clvl
					var cname: String = _extract_str(it, "name", "").strip_edges()
					var sub_c: String = _extract_str(isys_c, "subclass", "").strip_edges()
					if not cname.is_empty():
						class_summary_parts.append("%s %d" % [cname, clvl])
						var crow: Dictionary = {}
						crow["role"] = "主职" if class_rows.is_empty() else "兼职"
						crow["name"] = cname.left(32)
						crow["subclass"] = sub_c.left(32)
						crow["level"] = clampi(clvl if clvl > 0 else 1, 1, 20)
						class_rows.append(crow)
			# R-6: Fall back to class level sum when details.level is null or 0 while classes exist
			if lvl_var != null and int(lvl_var) > 0:
				cr_or_level = float(int(lvl_var))
			elif lvl_sum > 0:
				cr_or_level = float(lvl_sum)
			elif lvl_var != null:
				cr_or_level = float(int(lvl_var))
			else:
				cr_or_level = 0.0
		elif is_pf2e or details.get("cr", null) == null:
			var raw_npc_lvl: Variant = details.get("level", null)
			var npc_lvl_var: Variant = _try_num_to_int((raw_npc_lvl as Dictionary).get("value", null)) if (raw_npc_lvl is Dictionary) else _try_num_to_int(raw_npc_lvl)
			cr_or_level = float(int(npc_lvl_var)) if npc_lvl_var != null else _parse_cr(details.get("cr", 0))
		else:
			cr_or_level = _parse_cr(details.get("cr", 0))

		var attrs: Dictionary = sys.get("attributes", {}) if sys.get("attributes", null) is Dictionary else {}
		var prof_override_v: Variant = _try_num_to_int(attrs.get("prof", null))
		var prof_bonus: int = int(prof_override_v) if (prof_override_v != null and int(prof_override_v) > 0) else 0
		if prof_bonus <= 0:
			var eff_tier: float = maxf(1.0, cr_or_level)
			prof_bonus = 2 + int(floor((eff_tier - 1.0) / 4.0))

		var raw_abs: Dictionary = sys.get("abilities", {}) if sys.get("abilities", null) is Dictionary else {}
		var abilities: Dictionary = {}
		var sb_abilities: Dictionary = {}
		var save_texts: Array[String] = []
		for ab_key: String in ["str", "dex", "con", "int", "wis", "cha"]:
			var ab_obj: Dictionary = raw_abs.get(ab_key, {}) if raw_abs.get(ab_key, null) is Dictionary else {}
			var ab_val_var: Variant = _try_num_to_int(ab_obj.get("value", null))
			var ab_mod_var: Variant = _try_num_to_int(ab_obj.get("mod", null))
			var ab_val: int = int(ab_val_var) if ab_val_var != null else (10 + int(ab_mod_var) * 2 if (is_pf2e and ab_mod_var != null) else 10)
			var ab_mod: int = int(ab_mod_var) if ab_mod_var != null else int(floor((float(ab_val) - 10.0) / 2.0))
			var sv_prof_raw: Variant = ab_obj.get("proficient", 0)
			var sv_prof: bool = (_to_float(sv_prof_raw, 0.0) > 0.0) or _coerce_bool(sv_prof_raw, false)
			var sv_var: Variant = _try_num_to_int(ab_obj.get("save", null))
			var sv_total: int = int(sv_var) if sv_var != null else (ab_mod + (prof_bonus if sv_prof else 0))
			if sv_prof or sv_total != ab_mod:
				save_texts.append("%s %s%d" % [str(_ABILITY_CN.get(ab_key, ab_key)), "+" if sv_total >= 0 else "", sv_total])
			var ab_row: Dictionary = {}
			ab_row["value"] = ab_val
			ab_row["mod"] = ab_mod
			ab_row["proficient"] = sv_prof
			ab_row["save"] = sv_total
			ab_row["save_bonus"] = sv_var
			abilities[ab_key] = ab_row
			sb_abilities[ab_key] = clampi(ab_val, 1, 40)

		var ac_info: Dictionary = _compute_actor_ac(sys, actor_items, abilities, prof_bonus, system_id)
		var ac: int = int(ac_info.get("ac", 0 if is_pf2e else 10))
		var has_ac: bool = bool(ac_info.get("has_ac", not is_pf2e))
		var ac_note: String = str(ac_info.get("note", "")).left(48)

		var hp_obj: Dictionary = attrs.get("hp", {}) if attrs.get("hp", null) is Dictionary else {}
		var hp_max: int = maxi(0, _to_int(hp_obj.get("max", 0), 0))
		var hp_val_var: Variant = _try_num_to_int(hp_obj.get("value", null))
		var hp_value: int = maxi(0, int(hp_val_var)) if hp_val_var != null else hp_max
		var hp_temp: int = maxi(0, _to_int(hp_obj.get("temp", 0), 0))
		var hp_formula: String = _extract_str(hp_obj, "formula", "").strip_edges().left(64)
		if is_pf2e and actor_type != "loot" and hp_max <= 0 and hp_value > 0:
			# R-2: PF2e PC / familiar lacking persisted hp.max
			var computed_pf2e_max: int = 0
			if actor_type == "character":
				var anc_hp: int = 0
				var cls_hp: int = 0
				for pfit_v: Variant in actor_items:
					if not (pfit_v is Dictionary):
						continue
					var pfit: Dictionary = pfit_v as Dictionary
					var pf_itype: String = _extract_str(pfit, "type", "").strip_edges().to_lower()
					var pf_isys: Dictionary = pfit.get("system", {}) if pfit.get("system", null) is Dictionary else {}
					if pf_itype == "ancestry":
						anc_hp += maxi(0, _to_int(pf_isys.get("hp", 0), 0))
					elif pf_itype == "class":
						cls_hp += maxi(0, _to_int(pf_isys.get("hp", 0), 0))
				var pf_pc_lvl: int = maxi(1, roundi(cr_or_level))
				var pf_con_mod: int = int((abilities.get("con", {"mod": 0}) as Dictionary).get("mod", 0))
				if anc_hp > 0 or cls_hp > 0:
					computed_pf2e_max = maxi(1, anc_hp + (cls_hp + pf_con_mod) * pf_pc_lvl)
			hp_max = maxi(hp_value, computed_pf2e_max) if computed_pf2e_max > 0 else hp_value
		if actor_type == "loot":
			hp_max = 0
			hp_value = 0
			hp_temp = 0
			ac = 0
			has_ac = false
		var has_hp: bool = (actor_type != "loot") and (hp_max > 0 or (is_pf2e and hp_value > 0))

		var sub_type: String = ""
		var type_custom: String = ""
		var type_subtype: String = ""
		var type_detail: String = ""
		var dtype_var: Variant = details.get("type", null)
		if dtype_var is Dictionary:
			var dtype: Dictionary = dtype_var
			var dval: String = _extract_str(dtype, "value", "").strip_edges().to_lower()
			var dcust: String = _extract_str(dtype, "custom", "").strip_edges()
			var dsub: String = _extract_str(dtype, "subtype", "").strip_edges()
			type_custom = dcust
			type_subtype = dsub
			if dval == "vehicle" or dcust.to_lower().contains("vehicle"):
				sub_type = "vehicle"
			elif not dval.is_empty():
				sub_type = dval
			type_detail = dsub if not dsub.is_empty() else dcust
		elif dtype_var is String:
			sub_type = str(dtype_var).strip_edges().to_lower()
		if sub_type.is_empty() and raw_type != "character" and raw_type != "npc":
			sub_type = raw_type

		var alignment_str: String = _extract_str(details, "alignment", "").strip_edges().left(40)
		if alignment_str.is_empty():
			alignment_str = "无阵营"
		var race_str: String = ""
		if details.get("race", null) is String:
			race_str = _extract_str(details, "race", "").strip_edges()
		elif details.get("race", null) is Dictionary:
			race_str = _extract_str(details["race"] as Dictionary, "name", "").strip_edges()
		var source_book: String = ""
		if details.get("source", null) is String:
			source_book = _extract_str(details, "source", "").strip_edges()
		elif details.get("source", null) is Dictionary:
			source_book = _extract_str(details["source"] as Dictionary, "book", _extract_str(details["source"] as Dictionary, "custom", "")).strip_edges()

		var traits_dict: Dictionary = sys.get("traits", {}) if sys.get("traits", null) is Dictionary else {}
		var raw_size_v: Variant = traits_dict.get("size", "med")
		var raw_size_code: String = (_extract_str(raw_size_v as Dictionary, "value", "med") if raw_size_v is Dictionary else str(raw_size_v)).strip_edges().to_lower()
		var size_en: String = str(_SIZE_EN.get(raw_size_code, "Medium"))
		var size_cn: String = str(_SIZE_CN.get(size_en, "中型"))
		var vuln_list: Array[String] = _format_trait_set(traits_dict.get("dv", null))
		var resist_list: Array[String] = _format_trait_set(traits_dict.get("dr", null))
		var immune_list: Array[String] = _format_trait_set(traits_dict.get("di", null))
		var cond_immune_list: Array[String] = _format_trait_set(traits_dict.get("ci", null))
		var lang_list: Array[String] = _format_trait_set(traits_dict.get("languages", null))
		var weapon_prof_list: Array[String] = _extract_trait_list(traits_dict.get("weaponProf", null))
		var armor_prof_list: Array[String] = _extract_trait_list(traits_dict.get("armorProf", null))
		var tool_prof_list: Array[String] = _extract_trait_list(traits_dict.get("toolProf", sys.get("tools", null)))
		var traits_out: Dictionary = {
			"size": raw_size_code if not raw_size_code.is_empty() else "med",
			"dr": _extract_trait_list(traits_dict.get("dr", null)),
			"di": _extract_trait_list(traits_dict.get("di", null)),
			"dv": _extract_trait_list(traits_dict.get("dv", null)),
			"ci": _extract_trait_list(traits_dict.get("ci", null)),
			"languages": _extract_trait_list(traits_dict.get("languages", null)),
			"weapon_prof": weapon_prof_list,
			"armor_prof": armor_prof_list,
			"tool_prof": tool_prof_list,
		}

		# Skills
		var raw_skills: Dictionary = sys.get("skills", {}) if sys.get("skills", null) is Dictionary else {}
		var skill_texts: Array[String] = []
		var pc_skills: Array[Dictionary] = []
		var passive_prc: int = 10 + int((abilities["wis"] as Dictionary)["mod"])
		for sk_code: String in _DND5E_SKILLS.keys():
			var meta_pair: Array = _DND5E_SKILLS[sk_code]
			var sk_cn: String = str(meta_pair[0])
			var sk_ab: String = str(meta_pair[1])
			var sk_obj: Dictionary = raw_skills.get(sk_code, {}) if raw_skills.get(sk_code, null) is Dictionary else {}
			var prof_mult: float = _to_float(sk_obj.get("value", 0.0), 0.0)
			var sk_bonuses_d: Dictionary = sk_obj.get("bonuses", {}) if sk_obj.get("bonuses", null) is Dictionary else {}
			var sk_bonus: int = _to_int(sk_obj.get("bonus", sk_bonuses_d.get("check", 0)), 0)
			var ab_m: int = int((abilities[sk_ab] as Dictionary)["mod"])
			var sk_tot_var: Variant = _try_num_to_int(sk_obj.get("total", null))
			var prof_contrib: int = 0
			if prof_mult >= 2.0:
				prof_contrib = prof_bonus * 2
			elif prof_mult >= 1.0:
				prof_contrib = prof_bonus
			elif prof_mult >= 0.5:
				prof_contrib = int(floor(float(prof_bonus) * 0.5))
			var calc_tot: int = ab_m + prof_contrib + sk_bonus
			var sk_tot: int = int(sk_tot_var) if sk_tot_var != null else calc_tot
			if sk_code == "prc":
				var pas_var: Variant = _try_num_to_int(sk_obj.get("passive", null))
				passive_prc = int(pas_var) if pas_var != null else (10 + sk_tot)
			if prof_mult >= 0.5 or sk_bonus != 0 or sk_tot != ab_m:
				skill_texts.append("%s %s%d" % [sk_cn, "+" if sk_tot >= 0 else "", sk_tot])
			var prof_str: String = "expertise" if prof_mult >= 2.0 else ("proficient" if prof_mult >= 1.0 else "none")
			var sk_row: Dictionary = {}
			sk_row["name"] = sk_cn
			sk_row["ability"] = sk_ab
			sk_row["proficiency"] = prof_str
			sk_row["misc_bonus"] = sk_tot - (ab_m + (prof_bonus * 2 if prof_str == "expertise" else (prof_bonus if prof_str == "proficient" else 0)))
			sk_row["total"] = sk_tot
			pc_skills.append(sk_row)

		var mov: Dictionary = attrs.get("movement", {}) if attrs.get("movement", null) is Dictionary else {}
		var pf_spd: Dictionary = attrs.get("speed", {}) if attrs.get("speed", null) is Dictionary else {}
		var mov_src: Dictionary = mov.get("speeds", {}) if mov.get("speeds", null) is Dictionary else mov
		var walk_spd: float = _to_float(mov_src.get("walk", pf_spd.get("value", 0.0) if is_pf2e else 0.0), 0.0)
		var fly_spd: float = _to_float(mov_src.get("fly", 0.0), 0.0)
		var swim_spd: float = _to_float(mov_src.get("swim", 0.0), 0.0)
		var climb_spd: float = _to_float(mov_src.get("climb", 0.0), 0.0)
		var burrow_spd: float = _to_float(mov_src.get("burrow", 0.0), 0.0)
		if is_pf2e and pf_spd.get("otherSpeeds", null) is Array:
			for os_v: Variant in pf_spd["otherSpeeds"] as Array:
				if not (os_v is Dictionary):
					continue
				var os_d: Dictionary = os_v as Dictionary
				var os_t: String = _extract_str(os_d, "type", "").strip_edges().to_lower()
				var os_val: float = _to_float(os_d.get("value", 0.0), 0.0)
				if os_t == "fly":
					fly_spd = maxf(fly_spd, os_val)
				elif os_t == "swim":
					swim_spd = maxf(swim_spd, os_val)
				elif os_t == "climb":
					climb_spd = maxf(climb_spd, os_val)
				elif os_t == "burrow":
					burrow_spd = maxf(burrow_spd, os_val)
		var spd_units: String = _extract_str(mov, "units", "ft")
		if spd_units.is_empty():
			spd_units = "ft"
		var speed: Dictionary = {
			"walk": walk_spd,
			"fly": fly_spd,
			"swim": swim_spd,
			"climb": climb_spd,
			"burrow": burrow_spd,
			"units": spd_units,
		}

		var spd_parts: Array[String] = []
		var unit_label: String = "尺" if spd_units.to_lower() in ["ft", "feet"] else spd_units
		if walk_spd > 0.0 or (fly_spd <= 0.0 and swim_spd <= 0.0 and climb_spd <= 0.0 and burrow_spd <= 0.0):
			spd_parts.append("%d%s" % [roundi(walk_spd if walk_spd > 0.0 else 30.0), unit_label])
		if fly_spd > 0.0:
			spd_parts.append("飞行 %d%s" % [roundi(fly_spd), unit_label])
		if swim_spd > 0.0:
			spd_parts.append("游泳 %d%s" % [roundi(swim_spd), unit_label])
		if climb_spd > 0.0:
			spd_parts.append("攀爬 %d%s" % [roundi(climb_spd), unit_label])
		if burrow_spd > 0.0:
			spd_parts.append("掘穴 %d%s" % [roundi(burrow_spd), unit_label])
		var speed_text: String = ", ".join(spd_parts)

		var sen: Dictionary = attrs.get("senses", {}) if attrs.get("senses", null) is Dictionary else {}
		var sen_src: Dictionary = sen.get("ranges", {}) if sen.get("ranges", null) is Dictionary else sen
		var dv_val: float = _to_float(sen_src.get("darkvision", 0.0), 0.0)
		var bs_val: float = _to_float(sen_src.get("blindsight", 0.0), 0.0)
		var ts_val: float = _to_float(sen_src.get("tremorsense", 0.0), 0.0)
		var tr_val: float = _to_float(sen_src.get("truesight", 0.0), 0.0)
		var sen_special: String = _extract_str(sen, "special", "").strip_edges()
		var perc_mod_val: Variant = null
		if is_pf2e:
			var perc_d: Dictionary = sys.get("perception", attrs.get("perception", {})) if (sys.get("perception", null) is Dictionary or attrs.get("perception", null) is Dictionary) else {}
			var perc_mod_v: Variant = _try_num_to_int(perc_d.get("totalModifier", perc_d.get("mod", perc_d.get("value", null))))
			if perc_mod_v != null:
				perc_mod_val = int(perc_mod_v)
				passive_prc = 10 + int(perc_mod_v)
			var pf_senses: Variant = perc_d.get("senses", traits_dict.get("senses", null))
			if pf_senses is Array:
				for ps_v: Variant in pf_senses as Array:
					if ps_v is Dictionary:
						var ps_d: Dictionary = ps_v as Dictionary
						var ps_t: String = _extract_str(ps_d, "type", "").strip_edges().to_lower()
						var ps_r: float = _to_float(ps_d.get("range", 0.0), 0.0)
						if ps_t == "darkvision" or ps_t == "greater-darkvision":
							dv_val = maxf(dv_val, ps_r if ps_r > 0.0 else 60.0)
						elif ps_t == "tremorsense":
							ts_val = maxf(ts_val, ps_r if ps_r > 0.0 else 30.0)
						elif ps_t == "truesight" or ps_t == "see-invisibility":
							tr_val = maxf(tr_val, ps_r if ps_r > 0.0 else 60.0)
						elif ps_t == "low-light-vision" and sen_special.is_empty():
							sen_special = "昏暗视觉"
		var sen_units: String = _extract_str(sen, "units", "ft")
		if sen_units.is_empty():
			sen_units = "ft"
		var senses: Dictionary = {
			"darkvision": dv_val,
			"blindsight": bs_val,
			"tremorsense": ts_val,
			"truesight": tr_val,
			"units": sen_units,
		}

		var sen_parts: Array[String] = []
		var sen_u_lbl: String = "尺" if sen_units.to_lower() in ["ft", "feet"] else sen_units
		if dv_val > 0.0:
			sen_parts.append("黑暗视觉 %d%s" % [roundi(dv_val), sen_u_lbl])
		if bs_val > 0.0:
			sen_parts.append("盲视 %d%s" % [roundi(bs_val), sen_u_lbl])
		if ts_val > 0.0:
			sen_parts.append("震颤感知 %d%s" % [roundi(ts_val), sen_u_lbl])
		if tr_val > 0.0:
			sen_parts.append("真实视觉 %d%s" % [roundi(tr_val), sen_u_lbl])
		if not sen_special.is_empty():
			sen_parts.append(sen_special)
		sen_parts.append("被动察觉 %d" % passive_prc)
		var senses_text: String = "，".join(sen_parts)

		# Categorize actor items for statblock / PC sheet / backpack
		var sb_traits: Array[Dictionary] = []
		var sb_actions: Array[Dictionary] = []
		var sb_bonus: Array[Dictionary] = []
		var sb_reactions: Array[Dictionary] = []
		var sb_legendary: Array[Dictionary] = []
		var spells_by_lvl: Dictionary = {}
		var pc_weapons: Array[Dictionary] = []
		var pc_spells: Array[Dictionary] = []
		var pc_features: Array[Dictionary] = []
		var pc_inv_items: Array[Dictionary] = []
		var backpack_items: Array[Dictionary] = []

		for it_v2: Variant in actor_items:
			if not (it_v2 is Dictionary):
				continue
			var item_d: Dictionary = it_v2 as Dictionary
			var iname: String = _extract_str(item_d, "name", "").strip_edges()
			if iname.is_empty():
				continue
			var itype: String = _extract_str(item_d, "type", "").strip_edges().to_lower()
			var isys: Dictionary = item_d.get("system", {}) if item_d.get("system", null) is Dictionary else (item_d.get("data", {}) if item_d.get("data", null) is Dictionary else {})
			var act_cfg: Dictionary = isys.get("activation", {}) if isys.get("activation", null) is Dictionary else {}
			var act_type: String = _extract_str(act_cfg, "type", "").strip_edges().to_lower()

			if itype == "spell":
				var sp_lvl: int = clampi(_to_int(isys.get("level", 0), 0), 0, 9)
				if not spells_by_lvl.has(sp_lvl):
					spells_by_lvl[sp_lvl] = []
				(spells_by_lvl[sp_lvl] as Array).append(iname)
				if actor_type == "character" and pc_spells.size() < 64:
					var sp_desc: String = ""
					if isys.get("description", null) is Dictionary:
						sp_desc = _strip_html(_extract_str(isys["description"] as Dictionary, "value", "")).left(400)
					var prep_d: Dictionary = isys.get("preparation", {}) if isys.get("preparation", null) is Dictionary else {}
					var sp_row: Dictionary = {}
					sp_row["name"] = iname.left(48)
					sp_row["level"] = sp_lvl
					sp_row["group"] = null
					sp_row["prepared"] = _coerce_bool(prep_d.get("prepared", true), true)
					sp_row["always_known"] = (_extract_str(prep_d, "mode", "") == "always")
					sp_row["is_cantrip"] = (sp_lvl == 0)
					sp_row["description"] = sp_desc
					sp_row["meta"] = {}
					sp_row["effect"] = {}
					pc_spells.append(sp_row)
				continue

			if itype == "class" or itype == "subclass":
				continue

			var formatted_desc: String = _format_item_action_desc(item_d, isys, abilities, prof_bonus)
			var entry_pair: Dictionary = {}
			entry_pair["name"] = iname.left(64)
			entry_pair["desc"] = formatted_desc

			if act_type == "legendary":
				if sb_legendary.size() < 24:
					sb_legendary.append(entry_pair)
			elif act_type == "reaction":
				if sb_reactions.size() < 24:
					sb_reactions.append(entry_pair)
			elif act_type == "bonus":
				if sb_bonus.size() < 24:
					sb_bonus.append(entry_pair)
			elif act_type in ["action", "crew", "lair", "mythic"] or itype == "weapon":
				if sb_actions.size() < 32:
					sb_actions.append(entry_pair)
			elif itype == "feat":
				if sb_traits.size() < 31:
					sb_traits.append(entry_pair)

			if actor_type == "character":
				if itype == "weapon" and pc_weapons.size() < 16:
					var w_cb: Dictionary = _extract_item_combat_fields(isys)
					var w_act_t: String = str(w_cb.get("action_type", ""))
					var w_ab: String = _extract_str(isys, "ability", "").strip_edges().to_lower()
					if w_ab.is_empty():
						w_ab = "dex" if w_act_t in ["rwak", "rsak"] else "str"
					var w_mod: int = int((abilities.get(w_ab, {"mod": 0}) as Dictionary).get("mod", 0))
					var w_prof: bool = _weapon_proficient(isys)
					var w_ab_v: Variant = w_cb.get("attack_bonus", null)
					var w_atk: int = w_mod + (prof_bonus if w_prof else 0) + (_to_int(w_ab_v, 0) if w_ab_v != null else 0)
					var d_parts: Array = w_cb.get("damage_parts", [])
					var w_dmg: String = "1d6"
					var w_dtype: String = "挥砍"
					if not d_parts.is_empty() and d_parts[0] is Array and (d_parts[0] as Array).size() >= 1:
						var dp0: Array = d_parts[0] as Array
						w_dmg = str(dp0[0]).replace("@mod", str(w_mod)).strip_edges()
						if dp0.size() >= 2:
							var dtr: String = str(dp0[1]).strip_edges().to_lower()
							w_dtype = str(_DAMAGE_TYPE_CN.get(dtr, dtr))
					var w_row: Dictionary = {}
					w_row["name"] = iname.left(48)
					w_row["properties"] = ""
					w_row["proficient"] = w_prof
					w_row["attack_bonus"] = "%s%d" % ["+" if w_atk >= 0 else "", w_atk]
					w_row["damage"] = w_dmg.left(32)
					w_row["damage_type"] = w_dtype.left(24)
					w_row["mastery"] = ""
					w_row["effect"] = {}
					pc_weapons.append(w_row)
				elif itype == "feat" and pc_features.size() < 48:
					var ft_row: Dictionary = {}
					ft_row["name"] = iname.left(48)
					ft_row["description"] = formatted_desc.left(400)
					ft_row["level"] = null
					ft_row["source"] = ""
					ft_row["uses"] = null
					ft_row["effect"] = {}
					pc_features.append(ft_row)

			if itype in ["loot", "consumable", "tool", "backpack", "equipment", "weapon"]:
				var wtype_str: String = _extract_str(isys, "weaponType", "").strip_edges().to_lower()
				if wtype_str == "" and isys.get("type", null) is Dictionary:
					wtype_str = _extract_str(isys["type"] as Dictionary, "value", "").strip_edges().to_lower()
				var is_natural: bool = (wtype_str == "natural")
				if actor_type == "character" or (not is_natural and itype in ["loot", "consumable", "backpack"]):
					var qty: int = _resolve_item_quantity(isys, "quantity", item_d)
					if qty > 0 and backpack_items.size() < 16:
						var bp_row: Dictionary = {}
						bp_row["name"] = iname.left(48)
						bp_row["note"] = formatted_desc.left(150)
						bp_row["qty"] = qty
						backpack_items.append(bp_row)
					if actor_type == "character" and pc_inv_items.size() < 64:
						var inv_row: Dictionary = {}
						inv_row["name"] = iname.left(64)
						inv_row["quantity"] = qty
						inv_row["equipped"] = _coerce_bool(isys.get("equipped", false), false)
						inv_row["attuned"] = (_to_int(isys.get("attunement", 0), 0) == 2)
						inv_row["weight"] = maxf(0.0, _to_float(isys.get("weight", 0.0), 0.0))
						inv_row["category"] = itype
						inv_row["rarity"] = _extract_str(isys, "rarity", "").left(24)
						inv_row["summary"] = ""
						inv_row["description"] = formatted_desc.left(300)
						pc_inv_items.append(inv_row)

		if not spells_by_lvl.is_empty() and sb_traits.size() < 32:
			var lvl_keys: Array = spells_by_lvl.keys()
			lvl_keys.sort()
			var sp_lines: Array[String] = []
			var raw_spells_sys: Dictionary = sys.get("spells", {}) if sys.get("spells", null) is Dictionary else {}
			for lk: Variant in lvl_keys:
				var lv_i: int = int(lk)
				var names_arr: Array = spells_by_lvl[lk]
				var names_str: Array[String] = []
				for nm_v: Variant in names_arr:
					names_str.append(str(nm_v))
				if lv_i == 0:
					sp_lines.append("戏法（随意）：" + "、".join(names_str))
				else:
					var slot_d: Dictionary = raw_spells_sys.get("spell%d" % lv_i, {}) if raw_spells_sys.get("spell%d" % lv_i, null) is Dictionary else {}
					var slot_max: int = _to_int(slot_d.get("max", slot_d.get("value", 0)), 0)
					var slot_txt: String = ("（%d环位）" % slot_max) if slot_max > 0 else ""
					sp_lines.append("%d环%s：%s" % [lv_i, slot_txt, "、".join(names_str)])
			var sp_trait: Dictionary = {}
			sp_trait["name"] = "施法"
			sp_trait["desc"] = "；".join(sp_lines).left(1200)
			sb_traits.append(sp_trait)

		var bio_raw: String = ""
		if details.get("biography", null) is Dictionary:
			bio_raw = _extract_str(details["biography"], "value", "")
		elif details.get("biography", null) is String:
			bio_raw = str(details["biography"])
		var biography: String = _strip_html(bio_raw)

		var folder_name: String = _resolve_folder_path(adoc.get("folder", null), raw_folders)

		var ptok: Dictionary = {}
		if adoc.get("prototypeToken", null) is Dictionary:
			ptok = adoc["prototypeToken"]
		elif adoc.get("token", null) is Dictionary:
			ptok = adoc["token"]

		var proto_name: String = _extract_str(ptok, "name", "").strip_edges()
		var babele_original_name: String = ""
		if adoc.get("flags", null) is Dictionary:
			var aflags_d: Dictionary = adoc["flags"] as Dictionary
			if aflags_d.get("babele", null) is Dictionary:
				babele_original_name = _extract_str(aflags_d["babele"] as Dictionary, "originalName", "").strip_edges()

		var own_d: Dictionary = {}
		if adoc.get("ownership", null) is Dictionary:
			own_d = adoc["ownership"] as Dictionary
		elif adoc.get("permission", null) is Dictionary:
			own_d = adoc["permission"] as Dictionary
		var has_player_ownership: bool = (_to_int(own_d.get("default", 0), 0) >= 2)
		if not has_player_ownership:
			for own_k_var: Variant in own_d.keys():
				var own_k: String = str(own_k_var)
				if own_k == "default" or own_k.is_empty() or gm_user_ids.has(own_k):
					continue
				if _to_int(own_d[own_k_var], 0) >= 2:
					has_player_ownership = true
					break

		var raw_actor_img: String = _extract_str(adoc, "img", "")
		var raw_tok_img: String = _extract_src_field(ptok, "texture")
		if raw_tok_img.is_empty():
			raw_tok_img = _extract_str(ptok, "img", "")
		if raw_tok_img.is_empty():
			raw_tok_img = raw_actor_img

		var act_asset_enabled: bool = true if is_pack_actor else (import_characters if actor_type == "character" else ((import_scenes or import_monsters) if actor_type == "loot" else import_monsters))
		var img_ref: String = _register_asset(
			raw_actor_img,
			world_id,
			source,
			pack_dummy_assets if is_pack_actor else assets,
			pack_dummy_warnings if is_pack_actor else warnings,
			pack_dummy_unsup if is_pack_actor else unsupported_refs,
			skip_missing_assets,
			act_asset_enabled
		)
		var token_img_ref: String = _register_asset(
			raw_tok_img,
			world_id,
			source,
			pack_dummy_assets if is_pack_actor else assets,
			pack_dummy_warnings if is_pack_actor else warnings,
			pack_dummy_unsup if is_pack_actor else unsupported_refs,
			skip_missing_assets,
			act_asset_enabled
		)

		var token_width: float = maxf(0.1, _to_float(ptok.get("width", 1.0), 1.0))
		var token_height: float = maxf(0.1, _to_float(ptok.get("height", 1.0), 1.0))
		var token_scale: float = 1.0
		var token_mirror_x: bool = _coerce_bool(ptok.get("mirrorX", false), false)
		var token_mirror_y: bool = _coerce_bool(ptok.get("mirrorY", false), false)
		if ptok.get("texture", null) is Dictionary:
			var ptex: Dictionary = ptok["texture"] as Dictionary
			if _is_num(ptex.get("scaleX", null)):
				var sx_raw: float = _to_float(ptex.get("scaleX", 1.0), 1.0)
				if sx_raw < 0.0:
					token_mirror_x = not token_mirror_x
				token_scale = absf(sx_raw)
			if _is_num(ptex.get("scaleY", null)) and _to_float(ptex.get("scaleY", 1.0), 1.0) < 0.0:
				token_mirror_y = not token_mirror_y
		elif _is_num(ptok.get("scale", null)):
			token_scale = absf(_to_float(ptok.get("scale", 1.0), 1.0))
		if token_scale <= 0.0:
			token_scale = 1.0

		var disposition: int = _to_int(ptok.get("disposition", 1 if actor_type == "character" else -1), 1 if actor_type == "character" else -1)
		var actor_link: bool = _coerce_bool(ptok.get("actorLink", actor_type == "character"), actor_type == "character")

		var sb_hp_max: int = clampi(hp_max if hp_max > 0 else (hp_value if hp_value > 0 else 10), 1, 99999)
		var sb_hp_cur: int = clampi(hp_value if (hp_max > 0 or hp_value > 0) else 10, 0, sb_hp_max)
		var sb_hp_temp: int = clampi(maxi(0, hp_temp), 0, 9999)
		var ctype_cn: String = str(_CREATURE_TYPE_CN.get(sub_type, "怪兽" if sub_type.is_empty() else sub_type.left(12)))

		var sb_name_en: String = ""
		if _has_cjk(aname):
			if not babele_original_name.is_empty() and not _has_cjk(babele_original_name):
				sb_name_en = babele_original_name.left(64)
			elif not proto_name.is_empty() and not _has_cjk(proto_name):
				sb_name_en = proto_name.left(64)

		# Exact 37-key MonsterCompendiumSchema statblock
		var statblock: Dictionary = {}
		statblock["schema_version"] = 1
		statblock["slug"] = _make_safe_slug(aid, aname)
		statblock["name"] = aname.left(64)
		statblock["name_en"] = sb_name_en
		statblock["source"] = source_book.left(24) if not source_book.is_empty() else "FVTT"
		statblock["token_url"] = ""
		statblock["token_fallback_url"] = ""
		statblock["size_cat"] = size_en
		statblock["creature_type"] = ctype_cn
		statblock["type_detail"] = (type_detail if not type_detail.is_empty() else ctype_cn).left(48)
		statblock["alignment"] = alignment_str
		statblock["cr"] = _format_cr_str(cr_or_level)
		statblock["cr_num"] = clampf(cr_or_level, 0.0, 40.0)
		statblock["ac"] = clampi(ac, 0, 99)
		statblock["ac_note"] = ac_note
		statblock["hp_cur"] = sb_hp_cur
		statblock["hp_max"] = sb_hp_max
		statblock["hp_temp"] = sb_hp_temp
		statblock["hp_formula"] = hp_formula
		statblock["hp_locked"] = true
		statblock["statblock_locked"] = true
		statblock["speed_text"] = speed_text.left(120)
		statblock["abilities"] = sb_abilities
		statblock["saves_text"] = ", ".join(save_texts).left(120)
		statblock["skills_text"] = ", ".join(skill_texts).left(180)
		statblock["vuln_text"] = "、".join(vuln_list).left(180)
		statblock["resist_text"] = "、".join(resist_list).left(180)
		statblock["immune_text"] = "、".join(immune_list).left(180)
		statblock["cond_immune_text"] = "、".join(cond_immune_list).left(180)
		statblock["senses"] = senses_text.left(140)
		statblock["languages_text"] = "、".join(lang_list).left(140)
		statblock["traits"] = sb_traits
		statblock["actions"] = sb_actions
		statblock["bonus_actions"] = sb_bonus
		statblock["reactions"] = sb_reactions
		statblock["legendary_header"] = "该生物拥有传奇动作，可在其他生物回合结束时执行。" if not sb_legendary.is_empty() else ""
		statblock["legendary_actions"] = sb_legendary

		var cur_sys: Dictionary = sys.get("currency", {}) if sys.get("currency", null) is Dictionary else {}
		var currency: Dictionary = {
			"pp": maxi(0, _to_int(cur_sys.get("pp", 0), 0)),
			"gp": maxi(0, _to_int(cur_sys.get("gp", 0), 0)),
			"ep": maxi(0, _to_int(cur_sys.get("ep", 0), 0)),
			"sp": maxi(0, _to_int(cur_sys.get("sp", 0), 0)),
			"cp": maxi(0, _to_int(cur_sys.get("cp", 0), 0)),
		}

		var pc_extra: Dictionary = {}
		if actor_type == "character":
			pc_extra["classes"] = class_rows
			pc_extra["race"] = race_str.left(32)
			pc_extra["alignment"] = alignment_str
			pc_extra["languages"] = lang_list
			pc_extra["prof_bonus"] = prof_bonus
			pc_extra["skills"] = pc_skills
			pc_extra["size_cn"] = size_cn
			pc_extra["passive_prc"] = passive_prc
			pc_extra["weapons"] = pc_weapons
			pc_extra["spells"] = pc_spells
			pc_extra["features"] = pc_features
			pc_extra["items"] = pc_inv_items
			pc_extra["currency"] = currency
			pc_extra["resistances"] = resist_list
			pc_extra["immunities"] = immune_list
			pc_extra["vulnerabilities"] = vuln_list
			pc_extra["condition_immunities"] = cond_immune_list
			pc_extra["spellcasting_ability"] = _extract_str(attrs, "spellcasting", "").strip_edges().to_lower()
			var pc_slots: Dictionary = {}
			var raw_sp_s: Dictionary = sys.get("spells", {}) if sys.get("spells", null) is Dictionary else {}
			for sl_i: int in range(1, 10):
				var sl_d: Dictionary = raw_sp_s.get("spell%d" % sl_i, {}) if raw_sp_s.get("spell%d" % sl_i, null) is Dictionary else {}
				var sl_mx: int = clampi(_to_int(sl_d.get("max", sl_d.get("override", 0)), 0), 0, 99)
				var sl_cur: int = clampi(_to_int(sl_d.get("value", sl_mx), sl_mx), 0, sl_mx)
				if sl_mx > 0:
					pc_slots[str(sl_i)] = {"current": sl_cur, "max": sl_mx}
			pc_extra["spell_slots"] = pc_slots
			pc_extra["traits_note"] = _strip_html(_extract_str(details, "trait", "")).left(400)
			pc_extra["ideals"] = _strip_html(_extract_str(details, "ideal", "")).left(400)
			pc_extra["bonds"] = _strip_html(_extract_str(details, "bond", "")).left(400)
			pc_extra["flaws"] = _strip_html(_extract_str(details, "flaw", "")).left(400)

		var init_d: Dictionary = attrs.get("init", {}) if attrs.get("init", null) is Dictionary else {}
		var hd_d: Dictionary = attrs.get("hd", {}) if attrs.get("hd", null) is Dictionary else {}
		var bg_str: String = ""
		if details.get("background", null) is String:
			bg_str = _extract_str(details, "background", "").strip_edges()
		elif details.get("background", null) is Dictionary:
			bg_str = _extract_str(details["background"] as Dictionary, "name", "").strip_edges()
		var details_ext: Dictionary = {
			"alignment": _extract_str(details, "alignment", "").strip_edges(),
			"race": race_str,
			"background": bg_str,
			"faith": _extract_str(details, "faith", "").strip_edges(),
			"source": source_book,
			"creature_type": sub_type,
			"type_custom": type_custom,
			"type_subtype": type_subtype,
			"armor_note": ac_note,
			"prof": prof_override_v,
			"inspiration": _coerce_bool(attrs.get("inspiration", false), false),
			"exhaustion": _to_int(attrs.get("exhaustion", 0), 0),
			"init_bonus": _to_int(init_d.get("bonus", 0), 0),
			"hd_max": _try_num_to_int(hd_d.get("max", null)),
			"hd_value": _try_num_to_int(hd_d.get("value", null)),
			"spellcasting": _extract_str(attrs, "spellcasting", "").strip_edges().to_lower(),
			"trait": _strip_html(_extract_str(details, "trait", "")),
			"ideal": _strip_html(_extract_str(details, "ideal", "")),
			"bond": _strip_html(_extract_str(details, "bond", "")),
			"flaw": _strip_html(_extract_str(details, "flaw", "")),
			"appearance": _strip_html(_extract_str(details, "appearance", "")),
			"xp": _to_int((details.get("xp", {}) as Dictionary).get("value", 0), 0) if details.get("xp", null) is Dictionary else _to_int(details.get("xp", 0), 0),
			"senses_special": sen_special,
			"perception_mod": perc_mod_val if perc_mod_val != null else (passive_prc - 10),
		}
		var normalized_items: Array[Dictionary] = _normalize_actor_items(actor_items)
		var raw_spell_slots: Dictionary = sys.get("spells", {}) if sys.get("spells", null) is Dictionary else {}

		var norm_actor: Dictionary = {
			"id": aid,
			"name": aname,
			"actor_type": actor_type,
			"raw_type": raw_type,
			"sub_type": sub_type,
			"system_id": system_id,
			"folder_name": folder_name,
			"img_ref": img_ref,
			"token_img_ref": token_img_ref,
			"_raw_actor_img": raw_actor_img,
			"_raw_tok_img": raw_tok_img,
			"_pack_item_count": actor_items.size(),
			"token_width": token_width,
			"token_height": token_height,
			"token_scale": token_scale,
			"token_mirror_x": token_mirror_x,
			"token_mirror_y": token_mirror_y,
			"disposition": disposition,
			"actor_link": actor_link,
			"has_player_ownership": has_player_ownership,
			"proto_name": proto_name,
			"babele_original_name": babele_original_name,
			"_aliased_en_names": [],
			"ac": ac,
			"has_ac": has_ac,
			"hp_value": hp_value,
			"hp_max": hp_max,
			"hp_temp": hp_temp,
			"hp_formula": hp_formula,
			"has_hp": has_hp,
			"cr_or_level": cr_or_level,
			"abilities": abilities,
			"skills": raw_skills,
			"traits": traits_out,
			"speed": speed,
			"senses": senses,
			"biography": biography,
			"details_ext": details_ext,
			"items": normalized_items,
			"spell_slots": pc_extra.get("spell_slots", raw_spell_slots) if not pc_extra.is_empty() else raw_spell_slots,
			"currency": currency,
			"statblock": statblock,
			"backpack_items": backpack_items,
			"pc_extra": pc_extra,
			"raw_summary": {
				"classes": class_summary_parts,
				"sub_type": sub_type,
				"folder": folder_name,
			},
		}
		var exact_n_key: String = aname.strip_edges().to_lower()
		var base_n_key: String = _normalize_actor_lookup_name(aname)
		if is_pack_actor:
			if not aid.is_empty():
				pack_actor_by_id[aid] = norm_actor
				if not exact_n_key.is_empty() and not pack_actor_by_exact_name.has(exact_n_key):
					pack_actor_by_exact_name[exact_n_key] = aid
				if not base_n_key.is_empty() and not pack_actor_by_base_name.has(base_n_key):
					pack_actor_by_base_name[base_n_key] = aid
		else:
			all_actors.append(norm_actor)
			if not aid.is_empty():
				actor_by_id[aid] = norm_actor
				if not exact_n_key.is_empty() and not actor_by_exact_name.has(exact_n_key):
					actor_by_exact_name[exact_n_key] = aid
				if not base_n_key.is_empty() and not actor_by_base_name.has(base_n_key):
					actor_by_base_name[base_n_key] = aid

	# Deduplicate untranslated English twin Actors onto their authoritative Chinese Actors in bilingual/translated worlds
	var actor_id_alias: Dictionary = {}
	var cjk_by_en_exact: Dictionary = {}
	var cjk_by_en_base: Dictionary = {}
	var has_any_cjk_actor: bool = false
	var has_any_en_actor: bool = false
	for chk_act: Dictionary in all_actors:
		var chk_name: String = str(chk_act.get("name", "")).strip_edges()
		var chk_aid: String = str(chk_act.get("id", ""))
		if _has_cjk(chk_name):
			has_any_cjk_actor = true
			if not chk_aid.is_empty():
				for en_cand_raw: String in [str(chk_act.get("proto_name", "")), str(chk_act.get("babele_original_name", ""))]:
					var en_cand: String = en_cand_raw.strip_edges()
					if not en_cand.is_empty() and not _has_cjk(en_cand):
						var ex_k: String = en_cand.to_lower()
						if not cjk_by_en_exact.has(ex_k):
							cjk_by_en_exact[ex_k] = chk_aid
						var bs_k: String = _normalize_actor_lookup_name(en_cand)
						if not bs_k.is_empty() and not cjk_by_en_base.has(bs_k):
							cjk_by_en_base[bs_k] = chk_aid
		else:
			has_any_en_actor = true

	if has_any_cjk_actor and has_any_en_actor and not cjk_by_en_exact.is_empty():
		var deduped_actors: Array[Dictionary] = []
		var merged_en_twins: int = 0
		for cur_act: Dictionary in all_actors:
			var cur_aid: String = str(cur_act.get("id", ""))
			var cur_name: String = str(cur_act.get("name", "")).strip_edges()
			if not _has_cjk(cur_name) and not cur_aid.is_empty():
				var cur_ex: String = cur_name.to_lower()
				var cur_bs: String = _normalize_actor_lookup_name(cur_name)
				var target_cjk_aid: String = ""
				if cjk_by_en_exact.has(cur_ex):
					target_cjk_aid = str(cjk_by_en_exact[cur_ex])
				elif not cur_bs.is_empty() and cjk_by_en_base.has(cur_bs):
					target_cjk_aid = str(cjk_by_en_base[cur_bs])
				if not target_cjk_aid.is_empty() and target_cjk_aid != cur_aid and actor_by_id.has(target_cjk_aid):
					actor_id_alias[cur_aid] = target_cjk_aid
					var target_cjk_act: Dictionary = actor_by_id[target_cjk_aid] as Dictionary
					var alias_list: Array = target_cjk_act.get("_aliased_en_names", []) as Array
					if not alias_list.has(cur_name):
						alias_list.append(cur_name)
					target_cjk_act["_aliased_en_names"] = alias_list
					var t_sb: Dictionary = target_cjk_act.get("statblock", {}) as Dictionary
					if str(t_sb.get("name_en", "")).is_empty():
						t_sb["name_en"] = cur_name.left(64)
					if _coerce_bool(cur_act.get("has_player_ownership", false), false):
						target_cjk_act["has_player_ownership"] = true
					actor_by_id.erase(cur_aid)
					if not cur_ex.is_empty():
						actor_by_exact_name[cur_ex] = target_cjk_aid
					if not cur_bs.is_empty():
						actor_by_base_name[cur_bs] = target_cjk_aid
					merged_en_twins += 1
					continue
			deduped_actors.append(cur_act)
		if merged_en_twins > 0:
			all_actors = deduped_actors
			warnings.append("已合并 %d 条重复的未汉化英文生物档案至对应中文角色/怪物记录" % merged_en_twins)

	# Scenes
	var scene_docs: Array = scenes_col.get("docs", []) if scenes_col.get("docs", null) is Array else []
	var scenes_sublevels: Dictionary = scenes_col.get("sublevels", {}) if scenes_col.get("sublevels", null) is Dictionary else {}
	var raw_delta_sub: Variant = scenes_sublevels.get("scenes.tokens.delta", null)
	if raw_delta_sub == null or (raw_delta_sub is Dictionary and (raw_delta_sub as Dictionary).is_empty()):
		raw_delta_sub = scenes_sublevels.get("actors.delta", scenes_sublevels.get("tokens.delta", null))
	var delta_index: Dictionary = _index_token_deltas(raw_delta_sub)
	var levels_by_scene: Dictionary = _group_sublevel_by_parent(scenes_sublevels.get("scenes.levels", {}))
	var walls_by_scene: Dictionary = _group_sublevel_by_parent(scenes_sublevels.get("scenes.walls", {}))
	var lights_by_scene: Dictionary = _group_sublevel_by_parent(scenes_sublevels.get("scenes.lights", {}))
	var tiles_by_scene: Dictionary = _group_sublevel_by_parent(scenes_sublevels.get("scenes.tiles", {}))
	var tokens_by_scene: Dictionary = _group_sublevel_by_parent(scenes_sublevels.get("scenes.tokens", {}))
	var notes_by_scene: Dictionary = _group_sublevel_by_parent(scenes_sublevels.get("scenes.notes", {}))
	var drawings_by_scene: Dictionary = _group_sublevel_by_parent(scenes_sublevels.get("scenes.drawings", {}))

	var promote_pack_actor: Callable = func(pack_aid: String) -> Dictionary:
		if actor_by_id.has(pack_aid):
			return actor_by_id[pack_aid] as Dictionary
		if not pack_actor_by_id.has(pack_aid):
			return {}
		var p_act: Dictionary = pack_actor_by_id[pack_aid] as Dictionary
		var p_atype: String = str(p_act.get("actor_type", "npc"))
		var p_asset_enabled: bool = import_scenes and (import_characters if p_atype == "character" else (true if p_atype == "loot" else import_monsters))
		p_act["img_ref"] = _register_asset(str(p_act.get("_raw_actor_img", "")), world_id, source, assets, warnings, unsupported_refs, skip_missing_assets, p_asset_enabled)
		p_act["token_img_ref"] = _register_asset(str(p_act.get("_raw_tok_img", "")), world_id, source, assets, warnings, unsupported_refs, skip_missing_assets, p_asset_enabled)
		all_actors.append(p_act)
		actor_by_id[pack_aid] = p_act
		pack_actor_items_box[0] += int(p_act.get("_pack_item_count", 0))
		return p_act

	# Pre-index valid sibling tokens across all scenes so unlinked duplicate tokens (e.g., Violinist with actorId: null) resolve to the exact Actor
	var sibling_actor_by_name_src: Dictionary = {}
	var sibling_actor_by_name: Dictionary = {}
	var sibling_actor_by_base_name: Dictionary = {}
	for pre_s_var: Variant in scene_docs:
		if not (pre_s_var is Dictionary):
			continue
		var pre_sdoc: Dictionary = pre_s_var as Dictionary
		var pre_sid: String = _extract_str(pre_sdoc, "_id", "")
		var pre_toks: Array = _pick_child_docs(pre_sdoc, "tokens", tokens_by_scene, pre_sid)
		for pre_t_var: Variant in pre_toks:
			if not (pre_t_var is Dictionary):
				continue
			var pre_tdoc: Dictionary = pre_t_var as Dictionary
			var pre_aid_v: Variant = pre_tdoc.get("actorId", null)
			var pre_aid: String = str(pre_aid_v).strip_edges() if pre_aid_v is String else ""
			if not pre_aid.is_empty() and actor_id_alias.has(pre_aid):
				pre_aid = str(actor_id_alias[pre_aid])
			if pre_aid.is_empty() or (not actor_by_id.has(pre_aid) and not pack_actor_by_id.has(pre_aid)):
				continue
			var pre_tname: String = _extract_str(pre_tdoc, "name", "").strip_edges().to_lower()
			var pre_tsrc: String = _extract_src_field(pre_tdoc, "texture")
			if pre_tsrc.is_empty():
				pre_tsrc = _extract_str(pre_tdoc, "img", "")
			var pre_tsrc_low: String = pre_tsrc.strip_edges().replace("\\", "/").to_lower()
			if not pre_tname.is_empty():
				if not pre_tsrc_low.is_empty():
					var ns_key: String = pre_tname + "|" + pre_tsrc_low
					if not sibling_actor_by_name_src.has(ns_key):
						sibling_actor_by_name_src[ns_key] = pre_aid
				if not sibling_actor_by_name.has(pre_tname):
					sibling_actor_by_name[pre_tname] = pre_aid
				var pre_base: String = _normalize_actor_lookup_name(pre_tname)
				if not pre_base.is_empty() and not sibling_actor_by_base_name.has(pre_base):
					sibling_actor_by_base_name[pre_base] = pre_aid

	var all_scenes: Array[Dictionary] = []
	var inv_levels: int = 0
	var inv_walls: int = 0
	var inv_doors: int = 0
	var inv_lights: int = 0
	var inv_tiles: int = 0
	var inv_tokens: int = 0
	var inv_notes: int = 0
	var inv_drawings: int = 0
	var inv_hidden: int = 0

	for s_var: Variant in scene_docs:
		if not (s_var is Dictionary):
			continue
		var sdoc: Dictionary = s_var
		var sid: String = _extract_str(sdoc, "_id", "")
		var sname: String = _extract_str(sdoc, "name", "").strip_edges()
		if sname.is_empty():
			sname = "Unnamed Scene"
		var s_hidden: bool = _coerce_bool(sdoc.get("hidden", false), false)
		var s_navigation: bool = _coerce_bool(sdoc.get("navigation", true), true)
		var s_nav_order: int = _to_int(sdoc.get("navOrder", 0), 0)
		var s_global_light: bool = _coerce_bool(sdoc.get("globalLight", false), false)
		var s_token_vision: bool = _coerce_bool(sdoc.get("tokenVision", true), true)
		var s_fog_exploration: bool = _coerce_bool(sdoc.get("fogExploration", true), true)
		var s_darkness: float = clampf(_to_float(sdoc.get("darkness", 0.0), 0.0), 0.0, 1.0)
		if s_hidden:
			inv_hidden += 1

		var width: float = maxf(1.0, _to_float(sdoc.get("width", 3000.0), 3000.0))
		var height: float = maxf(1.0, _to_float(sdoc.get("height", 2100.0), 2100.0))
		var padding: float = maxf(0.0, _to_float(sdoc.get("padding", 0.0), 0.0))
		var shift_x: float = _to_float(sdoc.get("shiftX", 0.0), 0.0)
		var shift_y: float = _to_float(sdoc.get("shiftY", 0.0), 0.0)

		var grid_size: float = 100.0
		var grid_type: int = 1
		var grid_distance: float = 5.0
		var grid_units: String = "ft"
		if sdoc.get("grid", null) is Dictionary:
			var gdict: Dictionary = sdoc["grid"]
			grid_size = _to_float(gdict.get("size", 100.0), 100.0)
			grid_type = _to_int(gdict.get("type", 1), 1)
			grid_distance = _to_float(gdict.get("distance", 5.0), 5.0)
			grid_units = _extract_str(gdict, "units", "ft")
		else:
			grid_size = _to_float(sdoc.get("grid", 100.0), 100.0)
			grid_type = _to_int(sdoc.get("gridType", 1), 1)
			grid_distance = _to_float(sdoc.get("gridDistance", 5.0), 5.0)
			grid_units = _extract_str(sdoc, "gridUnits", "ft")
		if grid_size <= 0.0 or not is_finite(grid_size):
			grid_size = 0.0
		else:
			grid_size = clampf(grid_size, 1.0, 1e6)
		if grid_distance <= 0.0:
			grid_distance = 5.0
		if grid_units.is_empty():
			grid_units = "ft"

		var raw_pad_w: float = width * padding
		var pad_w: float = (ceil(raw_pad_w / grid_size) * grid_size) if (padding > 0.0 and grid_size > 0.0) else round(raw_pad_w)
		if not is_finite(pad_w):
			pad_w = 0.0
		var raw_pad_h: float = height * padding
		var pad_h: float = (ceil(raw_pad_h / grid_size) * grid_size) if (padding > 0.0 and grid_size > 0.0) else round(raw_pad_h)
		if not is_finite(pad_h):
			pad_h = 0.0
		var scene_x: float = pad_w + shift_x
		if not is_finite(scene_x):
			scene_x = shift_x if is_finite(shift_x) else 0.0
		var scene_y: float = pad_h + shift_y
		if not is_finite(scene_y):
			scene_y = shift_y if is_finite(shift_y) else 0.0

		var init_x: float = NAN
		var init_y: float = NAN
		var init_scale: float = NAN
		if sdoc.get("initial", null) is Dictionary:
			var init_d: Dictionary = sdoc["initial"] as Dictionary
			if _is_num(init_d.get("x", null)) and _is_num(init_d.get("y", null)):
				init_x = _to_float(init_d.get("x", NAN), NAN)
				init_y = _to_float(init_d.get("y", NAN), NAN)
			if _is_num(init_d.get("scale", null)):
				var isc: float = _to_float(init_d.get("scale", NAN), NAN)
				if is_finite(isc) and isc > 0.0:
					init_scale = clampf(isc, 0.05, 8.0)

		var scene_levels: Array = _pick_child_docs(sdoc, "levels", levels_by_scene, sid)
		inv_levels += scene_levels.size()
		var chosen_level: Dictionary = {}
		if not scene_levels.is_empty():
			var init_id: String = _extract_str(sdoc, "initialLevel", "")
			if init_id.is_empty() and sdoc.get("levels", null) is Array and not (sdoc["levels"] as Array).is_empty():
				var first_l: Variant = (sdoc["levels"] as Array)[0]
				if first_l is String:
					init_id = str(first_l)
				elif first_l is Dictionary:
					init_id = _extract_str(first_l as Dictionary, "_id", "")
			for lv_var: Variant in scene_levels:
				if lv_var is Dictionary and _extract_str(lv_var as Dictionary, "_id", "") == init_id:
					chosen_level = lv_var
					break
			if chosen_level.is_empty() and scene_levels[0] is Dictionary:
				chosen_level = scene_levels[0]

		var bg_offset_x: float = 0.0
		var bg_offset_y: float = 0.0
		var bg_dict_src: Dictionary = {}
		var lvl_bg_src: String = _extract_src_field(chosen_level, "background") if not chosen_level.is_empty() else ""
		if not lvl_bg_src.is_empty() and chosen_level.get("background", null) is Dictionary:
			bg_dict_src = chosen_level["background"] as Dictionary
		elif sdoc.get("background", null) is Dictionary:
			bg_dict_src = sdoc["background"] as Dictionary
		elif not chosen_level.is_empty() and chosen_level.get("background", null) is Dictionary:
			bg_dict_src = chosen_level["background"] as Dictionary
		if not bg_dict_src.is_empty():
			bg_offset_x = _to_float(bg_dict_src.get("offsetX", 0.0), 0.0)
			bg_offset_y = _to_float(bg_dict_src.get("offsetY", 0.0), 0.0)
			if not is_finite(bg_offset_x):
				bg_offset_x = 0.0
			if not is_finite(bg_offset_y):
				bg_offset_y = 0.0
		var v9_migrated: bool = false
		if sdoc.get("flags", null) is Dictionary:
			var exp_src: Variant = (sdoc["flags"] as Dictionary).get("exportSource", null)
			if exp_src is Dictionary:
				var exp_cv: String = _extract_str(exp_src as Dictionary, "coreVersion", "")
				if exp_cv.begins_with("9.") or exp_cv.begins_with("0."):
					v9_migrated = true

		var raw_bg: String = ""
		if not chosen_level.is_empty():
			raw_bg = _extract_src_field(chosen_level, "background")
		if raw_bg.is_empty():
			raw_bg = _extract_src_field(sdoc, "background")
		if raw_bg.is_empty():
			raw_bg = _extract_str(sdoc, "img", "")
		var background_ref: String = _register_asset(raw_bg, world_id, source, assets, warnings, unsupported_refs, skip_missing_assets, import_scenes)

		var raw_fg: String = ""
		if not chosen_level.is_empty():
			raw_fg = _extract_src_field(chosen_level, "foreground")
		if raw_fg.is_empty():
			raw_fg = _extract_src_field(sdoc, "foreground")
		var foreground_ref: String = _register_asset(raw_fg, world_id, source, assets, warnings, unsupported_refs, skip_missing_assets, import_scenes)
		var s_fg_elev: float = _to_float(_pick_non_null(chosen_level, "foregroundElevation", sdoc, "foregroundElevation", 0.0), 0.0)

		# Walls
		var raw_walls: Array = _pick_child_docs(sdoc, "walls", walls_by_scene, sid)
		var norm_walls: Array[Dictionary] = []
		for w_var: Variant in raw_walls:
			if not (w_var is Dictionary):
				continue
			var wdoc: Dictionary = w_var
			var c_var: Variant = wdoc.get("c", null)
			if not (c_var is Array) or (c_var as Array).size() < 4:
				continue
			var ca: Array = c_var
			var x0: float = _to_float(ca[0], NAN)
			var y0: float = _to_float(ca[1], NAN)
			var x1: float = _to_float(ca[2], NAN)
			var y1: float = _to_float(ca[3], NAN)
			if not is_finite(x0) or not is_finite(y0) or not is_finite(x1) or not is_finite(y1):
				warnings.append("跳过包含非有限坐标的墙体：" + _extract_str(wdoc, "_id", ""))
				continue
			var door: int = _to_int(wdoc.get("door", 0), 0)
			var ds: int = _to_int(wdoc.get("ds", 0), 0)
			var move_v: int = _to_int(wdoc.get("move", 20), 20)
			var sight_v: int = _to_int(wdoc.get("sight", 20), 20)
			var light_v: int = _to_int(wdoc.get("light", 20), 20)
			var sense_v: int = _to_int(_pick_non_null(wdoc, "sense", wdoc, "sound", 20), 20)
			var dir_v: int = _to_int(wdoc.get("dir", 0), 0)
			var thr_d: Dictionary = wdoc.get("threshold", {}) if wdoc.get("threshold", null) is Dictionary else {}
			var thr_sight: float = _to_float(thr_d.get("sight", 0.0), 0.0)
			var thr_light: float = _to_float(thr_d.get("light", 0.0), 0.0)
			if door == 1 or door == 2:
				inv_doors += 1
				if door == 2:
					inv_hidden += 1
			else:
				inv_walls += 1
			norm_walls.append({
				"id": _extract_str(wdoc, "_id", ""),
				"c": [x0, y0, x1, y1],
				"door": door,
				"ds": ds,
				"move": move_v,
				"sight": sight_v,
				"light": light_v,
				"sense": sense_v,
				"dir": dir_v,
				"thr_sight": thr_sight,
				"thr_light": thr_light,
			})

		# Lights
		var raw_lights: Array = _pick_child_docs(sdoc, "lights", lights_by_scene, sid)
		var norm_lights: Array[Dictionary] = []
		for lt_var: Variant in raw_lights:
			if not (lt_var is Dictionary):
				continue
			var ltdoc: Dictionary = lt_var
			var lcfg: Dictionary = ltdoc.get("config", {}) if ltdoc.get("config", null) is Dictionary else {}
			var bright: float = maxf(0.0, _to_float(_pick_non_null(lcfg, "bright", ltdoc, "bright", 0.0), 0.0))
			var dim: float = maxf(0.0, _to_float(_pick_non_null(lcfg, "dim", ltdoc, "dim", 0.0), 0.0))
			var angle: float = _to_float(_pick_non_null(lcfg, "angle", ltdoc, "angle", 360.0), 360.0)
			if angle <= 0.0 or angle >= 360.0:
				angle = 360.0
			var l_hidden: bool = _coerce_bool(ltdoc.get("hidden", false), false)
			if l_hidden:
				inv_hidden += 1
			inv_lights += 1
			norm_lights.append({
				"id": _extract_str(ltdoc, "_id", ""),
				"x": _to_float(ltdoc.get("x", 0.0), 0.0),
				"y": _to_float(ltdoc.get("y", 0.0), 0.0),
				"bright": bright,
				"dim": dim,
				"angle": angle,
				"color": _extract_str(lcfg, "color", _extract_str(ltdoc, "tintColor", "#ffffff")),
				"hidden": l_hidden,
			})

		# Tiles
		var raw_tiles: Array = _pick_child_docs(sdoc, "tiles", tiles_by_scene, sid)
		var norm_tiles: Array[Dictionary] = []
		for t_var: Variant in raw_tiles:
			if not (t_var is Dictionary):
				continue
			var tdoc: Dictionary = t_var
			var raw_timg: String = _extract_src_field(tdoc, "texture")
			if raw_timg.is_empty():
				raw_timg = _extract_str(tdoc, "img", "")
			var t_img_ref: String = _register_asset(raw_timg, world_id, source, assets, warnings, unsupported_refs, skip_missing_assets, import_scenes)
			var t_hidden: bool = _coerce_bool(tdoc.get("hidden", false), false)
			var t_mirror_x: bool = _coerce_bool(tdoc.get("mirrorX", false), false)
			var t_mirror_y: bool = _coerce_bool(tdoc.get("mirrorY", false), false)
			if tdoc.get("texture", null) is Dictionary:
				var ttex: Dictionary = tdoc["texture"] as Dictionary
				if _is_num(ttex.get("scaleX", null)) and _to_float(ttex.get("scaleX", 1.0), 1.0) < 0.0:
					t_mirror_x = not t_mirror_x
				if _is_num(ttex.get("scaleY", null)) and _to_float(ttex.get("scaleY", 1.0), 1.0) < 0.0:
					t_mirror_y = not t_mirror_y
			if t_hidden:
				inv_hidden += 1
			inv_tiles += 1
			var t_elev: float = _to_float(tdoc.get("elevation", 0.0), 0.0)
			var t_overhead: bool = (
				_coerce_bool(tdoc.get("overhead", false), false)
				or _coerce_bool(tdoc.get("roof", false), false)
				or (s_fg_elev > 0.0 and t_elev >= s_fg_elev)
			)
			norm_tiles.append({
				"id": _extract_str(tdoc, "_id", ""),
				"img_ref": t_img_ref,
				"x": _to_float(tdoc.get("x", 0.0), 0.0),
				"y": _to_float(tdoc.get("y", 0.0), 0.0),
				"width": maxf(1.0, _to_float(tdoc.get("width", 100.0), 100.0)),
				"height": maxf(1.0, _to_float(tdoc.get("height", 100.0), 100.0)),
				"rotation": _to_float(tdoc.get("rotation", 0.0), 0.0),
				"z_order": _to_int(_pick_non_null(tdoc, "sort", tdoc, "z", 0), 0),
				"hidden": t_hidden,
				"overhead": t_overhead,
				"mirror_x": t_mirror_x,
				"mirror_y": t_mirror_y,
			})

		# Tokens
		var raw_tokens: Array = _pick_child_docs(sdoc, "tokens", tokens_by_scene, sid)
		var norm_tokens: Array[Dictionary] = []
		for tok_var: Variant in raw_tokens:
			if not (tok_var is Dictionary):
				continue
			var tokdoc: Dictionary = tok_var
			var tid: String = _extract_str(tokdoc, "_id", "")
			var tname: String = _extract_str(tokdoc, "name", "").strip_edges()
			var actor_id_raw: Variant = tokdoc.get("actorId", null)
			var raw_actor_id_str: String = str(actor_id_raw).strip_edges() if actor_id_raw is String else ""
			if raw_actor_id_str == "null" or raw_actor_id_str == "undefined":
				raw_actor_id_str = ""
			var actor_id: String = str(actor_id_alias.get(raw_actor_id_str, raw_actor_id_str)) if not raw_actor_id_str.is_empty() else ""

			var raw_tok_src: String = _extract_src_field(tokdoc, "texture")
			if raw_tok_src.is_empty():
				raw_tok_src = _extract_str(tokdoc, "img", "")
			var raw_tok_src_low: String = raw_tok_src.strip_edges().replace("\\", "/").to_lower()

			var linked_actor: Dictionary = {}
			var actor_missing: bool = false
			var is_standalone_prop: bool = false
			var tok_actor_type: String = "npc"
			if not actor_id.is_empty() and actor_by_id.has(actor_id):
				linked_actor = actor_by_id[actor_id]
			elif not actor_id.is_empty() and pack_actor_by_id.has(actor_id):
				linked_actor = promote_pack_actor.call(actor_id)
			else:
				var recovered_aid: String = ""
				var tname_low: String = tname.to_lower()
				var tbase_low: String = _normalize_actor_lookup_name(tname)
				if not tname_low.is_empty() and not raw_tok_src_low.is_empty():
					var ns_cand: String = tname_low + "|" + raw_tok_src_low
					if sibling_actor_by_name_src.has(ns_cand):
						recovered_aid = str(sibling_actor_by_name_src[ns_cand])
				if recovered_aid.is_empty() and not tname_low.is_empty():
					if actor_by_exact_name.has(tname_low):
						recovered_aid = str(actor_by_exact_name[tname_low])
					elif sibling_actor_by_name.has(tname_low):
						recovered_aid = str(sibling_actor_by_name[tname_low])
					elif pack_actor_by_exact_name.has(tname_low):
						recovered_aid = str(pack_actor_by_exact_name[tname_low])
				if recovered_aid.is_empty() and not tbase_low.is_empty():
					if actor_by_base_name.has(tbase_low):
						recovered_aid = str(actor_by_base_name[tbase_low])
					elif sibling_actor_by_base_name.has(tbase_low):
						recovered_aid = str(sibling_actor_by_base_name[tbase_low])
					elif pack_actor_by_base_name.has(tbase_low):
						recovered_aid = str(pack_actor_by_base_name[tbase_low])
				if not recovered_aid.is_empty():
					actor_id = recovered_aid
					if actor_by_id.has(actor_id):
						linked_actor = actor_by_id[actor_id]
					elif pack_actor_by_id.has(actor_id):
						linked_actor = promote_pack_actor.call(actor_id)

			if not linked_actor.is_empty():
				tok_actor_type = str(linked_actor.get("actor_type", "npc"))
			elif raw_actor_id_str.is_empty():
				# Intentional FVTT unlinked map marker / trap / prop token (actorId: null)
				is_standalone_prop = true
				actor_missing = false
				tok_actor_type = "npc"
			else:
				actor_missing = true
				is_standalone_prop = true
				tok_actor_type = "npc"
				warnings.append("场景 %s 棋子 %s 引用的角色记录（%s）不存在，已转为独立物件导入" % [sname, tname if not tname.is_empty() else tid, raw_actor_id_str])

			if tname.is_empty():
				tname = str(linked_actor.get("name", "Unnamed Token"))
			elif not linked_actor.is_empty():
				var act_disp_name: String = str(linked_actor.get("name", "")).strip_edges()
				if _has_cjk(act_disp_name) and not _has_cjk(tname):
					var t_norm_cmp: String = _normalize_actor_lookup_name(tname)
					var matches_en_proto: bool = false
					var cand_en_names: Array[String] = [
						str(linked_actor.get("proto_name", "")).strip_edges(),
						str(linked_actor.get("babele_original_name", "")).strip_edges(),
					]
					var aliased_v: Variant = linked_actor.get("_aliased_en_names", [])
					if aliased_v is Array:
						for al_s: Variant in aliased_v as Array:
							cand_en_names.append(str(al_s).strip_edges())
					for cand_en: String in cand_en_names:
						if cand_en.is_empty():
							continue
						if cand_en.to_lower() == tname.to_lower():
							matches_en_proto = true
							break
						if not t_norm_cmp.is_empty() and _normalize_actor_lookup_name(cand_en) == t_norm_cmp:
							matches_en_proto = true
							break
					if matches_en_proto:
						tname = act_disp_name + _extract_token_copy_suffix(tname)
					else:
						tname = "%s (%s)" % [act_disp_name, tname]

			var tok_img_ref: String = ""
			var tok_asset_enabled: bool = import_scenes and (import_characters if tok_actor_type == "character" else (true if tok_actor_type == "loot" else import_monsters))
			if not raw_tok_src.is_empty():
				tok_img_ref = _register_asset(raw_tok_src, world_id, source, assets, warnings, unsupported_refs, skip_missing_assets, tok_asset_enabled)
			elif not linked_actor.is_empty():
				tok_img_ref = str(linked_actor.get("token_img_ref", ""))

			var tw: float = maxf(0.1, _to_float(_pick_non_null(tokdoc, "width", linked_actor, "token_width", 1.0), 1.0))
			var th: float = maxf(0.1, _to_float(_pick_non_null(tokdoc, "height", linked_actor, "token_height", 1.0), 1.0))
			var tscale: float = 1.0
			var tok_mirror_x: bool = _coerce_bool(_pick_non_null(tokdoc, "mirrorX", linked_actor, "token_mirror_x", false), false)
			var tok_mirror_y: bool = _coerce_bool(_pick_non_null(tokdoc, "mirrorY", linked_actor, "token_mirror_y", false), false)
			if tokdoc.get("texture", null) is Dictionary:
				var tok_tex: Dictionary = tokdoc["texture"] as Dictionary
				if _is_num(tok_tex.get("scaleX", null)):
					var tsx: float = _to_float(tok_tex.get("scaleX", 1.0), 1.0)
					if tsx < 0.0:
						tok_mirror_x = not tok_mirror_x
					tscale = absf(tsx)
				if _is_num(tok_tex.get("scaleY", null)) and _to_float(tok_tex.get("scaleY", 1.0), 1.0) < 0.0:
					tok_mirror_y = not tok_mirror_y
			elif _is_num(tokdoc.get("scale", null)):
				tscale = absf(_to_float(tokdoc.get("scale", 1.0), 1.0))
			if tscale <= 0.0:
				tscale = 1.0

			var sight_enabled: bool = false
			var sight_range: float = 0.0
			var sight_angle: float = 360.0
			if tokdoc.get("sight", null) is Dictionary:
				var sdict: Dictionary = tokdoc["sight"]
				sight_enabled = _coerce_bool(sdict.get("enabled", false), false)
				sight_range = maxf(0.0, _to_float(sdict.get("range", 0.0), 0.0))
				sight_angle = _to_float(sdict.get("angle", 360.0), 360.0)
			else:
				sight_enabled = _coerce_bool(tokdoc.get("vision", false), false)
				sight_range = maxf(0.0, maxf(_to_float(tokdoc.get("dimSight", 0.0), 0.0), _to_float(tokdoc.get("brightSight", 0.0), 0.0)))
				sight_angle = _to_float(tokdoc.get("sightAngle", 360.0), 360.0)
			if sight_angle <= 0.0 or sight_angle >= 360.0:
				sight_angle = 360.0

			var tok_light_bright: float = 0.0
			var tok_light_dim: float = 0.0
			var tok_light_angle: float = 360.0
			if tokdoc.get("light", null) is Dictionary:
				var tl_d: Dictionary = tokdoc["light"] as Dictionary
				tok_light_bright = maxf(0.0, _to_float(tl_d.get("bright", 0.0), 0.0))
				tok_light_dim = maxf(0.0, _to_float(tl_d.get("dim", 0.0), 0.0))
				tok_light_angle = _to_float(tl_d.get("angle", 360.0), 360.0)
				if tok_light_angle <= 0.0 or tok_light_angle >= 360.0:
					tok_light_angle = 360.0

			var tok_hidden: bool = _coerce_bool(tokdoc.get("hidden", false), false)
			if tok_hidden:
				inv_hidden += 1
			inv_tokens += 1

			var default_disp: int = _to_int(linked_actor.get("disposition", -1), -1) if not linked_actor.is_empty() else -1
			var tok_disp: int = _to_int(_pick_non_null(tokdoc, "disposition", linked_actor, "disposition", default_disp), default_disp)
			var tok_link: bool = _coerce_bool(_pick_non_null(tokdoc, "actorLink", linked_actor, "actor_link", false), false)
			var tok_vitals: Dictionary = _resolve_token_vitals(tokdoc, delta_index, sid, tid, linked_actor, tok_link, system_id)

			norm_tokens.append({
				"id": tid,
				"name": tname,
				"actor_id": actor_id,
				"actor_type": tok_actor_type,
				"actor_missing": actor_missing,
				"is_standalone_prop": is_standalone_prop,
				"img_ref": tok_img_ref,
				"x": _to_float(tokdoc.get("x", 0.0), 0.0),
				"y": _to_float(tokdoc.get("y", 0.0), 0.0),
				"width": tw,
				"height": th,
				"scale": tscale,
				"mirror_x": tok_mirror_x,
				"mirror_y": tok_mirror_y,
				"rotation": _to_float(tokdoc.get("rotation", 0.0), 0.0),
				"hidden": tok_hidden,
				"disposition": tok_disp,
				"actor_link": tok_link,
				"hp_value": int(tok_vitals["hp_value"]),
				"hp_max": int(tok_vitals["hp_max"]),
				"hp_temp": int(tok_vitals["hp_temp"]),
				"ac": int(tok_vitals["ac"]),
				"has_hp": bool(tok_vitals["has_hp"]),
				"has_ac": bool(tok_vitals["has_ac"]),
				"sight_enabled": sight_enabled,
				"sight_range": sight_range,
				"sight_angle": sight_angle,
				"light_bright": tok_light_bright,
				"light_dim": tok_light_dim,
				"light_angle": tok_light_angle,
			})

		# Notes & Teleports (count raw array size when embedded, matching upstream parity)
		var raw_notes_embedded: Variant = sdoc.get("notes", null)
		var raw_notes: Array = _pick_child_docs(sdoc, "notes", notes_by_scene, sid)
		if raw_notes_embedded is Array:
			inv_notes += (raw_notes_embedded as Array).size()
		else:
			inv_notes += raw_notes.size()
		var norm_notes: Array[Dictionary] = []
		for n_var: Variant in raw_notes:
			if not (n_var is Dictionary):
				continue
			var ndoc: Dictionary = n_var as Dictionary
			var nid: String = _extract_str(ndoc, "_id", "")
			var entry_id: String = _extract_str(ndoc, "entryId", "")
			var page_id: String = _extract_str(ndoc, "pageId", "")
			var label_txt: String = _extract_str(ndoc, "text", "").strip_edges()
			var j_rec: Dictionary = journal_by_id.get(entry_id, {}) if not entry_id.is_empty() else {}
			var j_title: String = _extract_str(j_rec, "name", "").strip_edges()
			var j_body: String = ""
			if not page_id.is_empty() and j_rec.get("pages", null) is Dictionary and (j_rec["pages"] as Dictionary).has(page_id):
				j_body = str((j_rec["pages"] as Dictionary)[page_id])
			else:
				j_body = _extract_str(j_rec, "text", "")
			var pin_title: String = label_txt if not label_txt.is_empty() else (j_title if not j_title.is_empty() else "地图图钉")
			var full_pin_text: String = pin_title
			if not j_title.is_empty() and j_title != pin_title:
				full_pin_text += "\n【" + j_title + "】"
			if not j_body.is_empty():
				full_pin_text += "\n" + j_body

			var tp_scene_to: String = ""
			var tp_note_to: String = ""
			var nflags: Dictionary = ndoc.get("flags", {}) if ndoc.get("flags", null) is Dictionary else {}
			if nflags.get("teleport", null) is Dictionary:
				var tpd: Dictionary = nflags["teleport"] as Dictionary
				tp_scene_to = _extract_str(tpd, "sceneTo", "").strip_edges()
				tp_note_to = _extract_str(tpd, "noteTo", "").strip_edges()
			elif not j_rec.is_empty():
				var j_linked_sc: String = _extract_str(j_rec, "linked_scene_id", "")
				if not j_linked_sc.is_empty():
					tp_scene_to = j_linked_sc

			norm_notes.append({
				"id": nid,
				"title": pin_title.left(64),
				"text": full_pin_text.left(4096),
				"x": _to_float(ndoc.get("x", 0.0), 0.0),
				"y": _to_float(ndoc.get("y", 0.0), 0.0),
				"icon_size": maxf(24.0, _to_float(ndoc.get("iconSize", 40.0), 40.0)),
				"global_visible": _coerce_bool(ndoc.get("global", false), false),
				"teleport_scene_to": tp_scene_to,
				"teleport_note_to": tp_note_to,
			})

		# Drawings
		var raw_drawings_embedded: Variant = sdoc.get("drawings", null)
		var raw_drawings: Array = _pick_child_docs(sdoc, "drawings", drawings_by_scene, sid)
		if raw_drawings_embedded is Array:
			inv_drawings += (raw_drawings_embedded as Array).size()
		else:
			inv_drawings += raw_drawings.size()
		var norm_drawings: Array[Dictionary] = []
		for dr_var: Variant in raw_drawings:
			if not (dr_var is Dictionary):
				continue
			var drdoc: Dictionary = dr_var as Dictionary
			var dr_hidden: bool = _coerce_bool(drdoc.get("hidden", false), false)
			if dr_hidden:
				inv_hidden += 1
			var sh: Dictionary = drdoc.get("shape", {}) if drdoc.get("shape", null) is Dictionary else {}
			var sh_type: String = _extract_str(sh, "type", _extract_str(drdoc, "type", "r")).strip_edges().to_lower()
			var sh_w: float = maxf(4.0, _to_float(_pick_non_null(sh, "width", drdoc, "width", 64.0), 64.0))
			var sh_h: float = maxf(4.0, _to_float(_pick_non_null(sh, "height", drdoc, "height", 64.0), 64.0))
			var sh_pts_raw: Variant = _pick_non_null(sh, "points", drdoc, "points", [])
			var pts_clean: Array[float] = []
			if sh_pts_raw is Array:
				for pv: Variant in sh_pts_raw as Array:
					if pv is Array and (pv as Array).size() >= 2:
						pts_clean.append(_to_float((pv as Array)[0], 0.0))
						pts_clean.append(_to_float((pv as Array)[1], 0.0))
					elif _is_num(pv):
						pts_clean.append(_to_float(pv, 0.0))
			var fill_type: int = _to_int(drdoc.get("fillType", 0), 0)
			var fill_alpha: float = _to_float(drdoc.get("fillAlpha", 0.0), 0.0) if fill_type > 0 else 0.0
			var stroke_w: float = _to_float(drdoc.get("strokeWidth", 1.0), 1.0)
			var stroke_alpha: float = _to_float(drdoc.get("strokeAlpha", 1.0), 1.0) if stroke_w > 0.0 else 0.0
			var fill_col: Color = _parse_hex_color(drdoc.get("fillColor", "#000000"), fill_alpha, Color.TRANSPARENT)
			var line_col: Color = _parse_hex_color(drdoc.get("strokeColor", "#163a46"), stroke_alpha, Color(0.086, 0.227, 0.275, 1.0))

			norm_drawings.append({
				"id": _extract_str(drdoc, "_id", ""),
				"x": _to_float(drdoc.get("x", 0.0), 0.0),
				"y": _to_float(drdoc.get("y", 0.0), 0.0),
				"width": sh_w,
				"height": sh_h,
				"rotation": _to_float(drdoc.get("rotation", 0.0), 0.0),
				"z_order": _to_int(drdoc.get("z", 0), 0),
				"hidden": dr_hidden,
				"shape_type": sh_type,
				"points": pts_clean,
				"fill_color": fill_col,
				"line_color": line_col,
				"text": _extract_str(drdoc, "text", "").strip_edges().left(2048),
				"font_size": clampf(_to_float(drdoc.get("fontSize", 24.0), 24.0), 8.0, 256.0),
			})

		all_scenes.append({
			"id": sid,
			"name": sname,
			"active": _coerce_bool(sdoc.get("active", false), false),
			"navigation": s_navigation,
			"nav_order": s_nav_order,
			"global_light": s_global_light,
			"token_vision": s_token_vision,
			"fog_exploration": s_fog_exploration,
			"darkness": s_darkness,
			"width": width,
			"height": height,
			"padding": padding,
			"shift_x": shift_x,
			"shift_y": shift_y,
			"bg_offset_x": bg_offset_x,
			"bg_offset_y": bg_offset_y,
			"v9_migrated": v9_migrated,
			"scene_x": scene_x,
			"scene_y": scene_y,
			"init_x": init_x,
			"init_y": init_y,
			"init_scale": init_scale,
			"grid_size": grid_size,
			"grid_type": grid_type,
			"grid_distance": grid_distance,
			"grid_units": grid_units,
			"background_ref": background_ref,
			"foreground_ref": foreground_ref,
			"hidden": s_hidden,
			"folder_name": _resolve_folder_path(sdoc.get("folder", null), raw_folders),
			"tiles": norm_tiles,
			"walls": norm_walls,
			"lights": norm_lights,
			"tokens": norm_tokens,
			"notes": norm_notes,
			"drawings": norm_drawings,
		})

	# Option-filtered scenes & actors for downstream mapper
	var filtered_scenes: Array[Dictionary] = []
	var selected_tiles_count: int = 0
	var selected_lights_count: int = 0
	var selected_dangling_tokens_count: int = 0
	var selected_image_refs: Dictionary = {}

	if import_scenes and not world_bg_ref.is_empty():
		var wbg_meta: Dictionary = assets.get(world_bg_ref, {})
		if not _coerce_bool(wbg_meta.get("unsupported_ext", false), false) and not _coerce_bool(wbg_meta.get("unsafe", false), false):
			if download_remote_assets or str(wbg_meta.get("kind", "")) != "remote":
				selected_image_refs[world_bg_ref] = true

	if import_scenes:
		var skipped_pseudo_scenes: Array[String] = []
		var staging_folders_by_aid: Dictionary = {}
		var map_folders_by_aid: Dictionary = {}
		for sc_scan: Dictionary in all_scenes:
			if not include_hidden and bool(sc_scan.get("hidden", false)):
				continue
			var sc_fcat: String = str(sc_scan.get("folder_name", "")).strip_edges()
			if sc_fcat.is_empty() or sc_fcat == "通用场景":
				continue
			var is_pseudo: bool = _is_prefab_staging_pseudo_scene(sc_scan)
			for tok_scan: Dictionary in sc_scan["tokens"]:
				if not include_hidden and bool(tok_scan.get("hidden", false)):
					continue
				var aid_scan: String = str(tok_scan.get("actor_id", "")).strip_edges()
				if aid_scan.is_empty():
					continue
				if is_pseudo:
					var st_set: Dictionary = staging_folders_by_aid.get(aid_scan, {}) as Dictionary
					st_set[sc_fcat] = true
					staging_folders_by_aid[aid_scan] = st_set
				else:
					var mp_set: Dictionary = map_folders_by_aid.get(aid_scan, {}) as Dictionary
					mp_set[sc_fcat] = true
					map_folders_by_aid[aid_scan] = mp_set
		for act_enr: Dictionary in all_actors:
			var aid_enr: String = str(act_enr.get("id", "")).strip_edges()
			if aid_enr.is_empty():
				continue
			var cur_af: String = str(act_enr.get("folder_name", "")).strip_edges()
			if cur_af.contains("/"):
				continue
			var chosen_sub: String = ""
			var st_s: Dictionary = staging_folders_by_aid.get(aid_enr, {}) as Dictionary
			var mp_s: Dictionary = map_folders_by_aid.get(aid_enr, {}) as Dictionary
			if st_s.size() == 1:
				chosen_sub = str(st_s.keys()[0])
			elif st_s.is_empty() and mp_s.size() == 1:
				chosen_sub = str(mp_s.keys()[0])
			if not chosen_sub.is_empty() and chosen_sub != cur_af:
				act_enr["folder_name"] = (cur_af + "/" + chosen_sub) if not cur_af.is_empty() else chosen_sub
		for sc: Dictionary in all_scenes:
			if not include_hidden and bool(sc.get("hidden", false)):
				continue
			if _is_prefab_staging_pseudo_scene(sc):
				skipped_pseudo_scenes.append(str(sc.get("name", "未命名场景")))
				continue
			var f_tiles: Array[Dictionary] = []
			for t: Dictionary in sc["tiles"]:
				if not include_hidden and bool(t.get("hidden", false)):
					continue
				f_tiles.append(t)
				selected_tiles_count += 1
				var tref: String = str(t.get("img_ref", ""))
				if not tref.is_empty():
					selected_image_refs[tref] = true

			var f_lights: Array[Dictionary] = []
			for lt: Dictionary in sc["lights"]:
				if not include_hidden and bool(lt.get("hidden", false)):
					continue
				f_lights.append(lt)
				selected_lights_count += 1

			var f_walls: Array[Dictionary] = []
			for w: Dictionary in sc["walls"]:
				if not include_hidden and int(w.get("door", 0)) == 2:
					continue
				f_walls.append(w)

			var f_tokens: Array[Dictionary] = []
			for tok: Dictionary in sc["tokens"]:
				if not include_hidden and bool(tok.get("hidden", false)):
					continue
				var ttype: String = str(tok.get("actor_type", "npc"))
				if ttype == "character" and not import_characters:
					continue
				if ttype != "character" and ttype != "loot" and not import_monsters:
					continue
				f_tokens.append(tok)
				if bool(tok.get("actor_missing", false)):
					selected_dangling_tokens_count += 1
				var tok_ref: String = str(tok.get("img_ref", ""))
				if not tok_ref.is_empty():
					selected_image_refs[tok_ref] = true

			var f_notes: Array[Dictionary] = []
			if import_notes_drawings:
				for nn: Dictionary in sc["notes"]:
					f_notes.append(nn)

			var f_drawings: Array[Dictionary] = []
			if import_notes_drawings:
				for dr: Dictionary in sc["drawings"]:
					if not include_hidden and bool(dr.get("hidden", false)):
						continue
					f_drawings.append(dr)

			var bg_r: String = str(sc.get("background_ref", ""))
			if not bg_r.is_empty():
				selected_image_refs[bg_r] = true
			var fg_r: String = str(sc.get("foreground_ref", ""))
			if not fg_r.is_empty():
				selected_image_refs[fg_r] = true

			var f_sc: Dictionary = sc.duplicate(false)
			f_sc["tiles"] = f_tiles
			f_sc["lights"] = f_lights
			f_sc["walls"] = f_walls
			f_sc["tokens"] = f_tokens
			f_sc["notes"] = f_notes
			f_sc["drawings"] = f_drawings
			filtered_scenes.append(f_sc)
		if not skipped_pseudo_scenes.is_empty():
			warnings.append("已自动跳过 %d 个仅用于存放预设棋子的非游玩图标页场景（%s），其关联角色与怪物已保留至素材库与图鉴" % [
				skipped_pseudo_scenes.size(),
				"、".join(skipped_pseudo_scenes.slice(0, 6)),
			])

	var filtered_actors: Array[Dictionary] = []
	var selected_char_count: int = 0
	var selected_npc_count: int = 0
	for act: Dictionary in all_actors:
		var atype: String = str(act.get("actor_type", "npc"))
		if atype == "character":
			if not import_characters:
				continue
			selected_char_count += 1
		elif atype == "loot":
			if not import_scenes and not import_monsters:
				continue
		else:
			if not import_monsters:
				continue
			selected_npc_count += 1
		filtered_actors.append(act)
		for aref_key: String in ["img_ref", "token_img_ref"]:
			var aref: String = str(act.get(aref_key, ""))
			if not aref.is_empty():
				selected_image_refs[aref] = true

	var valid_selected_image_count: int = 0
	for sref_var: Variant in selected_image_refs.keys():
		var sref: String = str(sref_var)
		var ameta: Dictionary = assets.get(sref, {})
		if _coerce_bool(ameta.get("unsupported_ext", false), false) or _coerce_bool(ameta.get("unsafe", false), false):
			continue
		if not download_remote_assets and str(ameta.get("kind", "")) == "remote":
			continue
		valid_selected_image_count += 1

	var remote_assets: Dictionary = {}
	if download_remote_assets:
		for ak_var: Variant in assets.keys():
			var ak: String = str(ak_var)
			var am: Dictionary = assets[ak]
			if str(am.get("kind", "")) == "remote":
				remote_assets[ak] = 1

	var total_records: int = (
		all_scenes.size()
		+ inv_levels
		+ inv_walls
		+ inv_doors
		+ inv_lights
		+ inv_tiles
		+ inv_tokens
		+ inv_notes
		+ inv_drawings
		+ all_actors.size()
		+ total_actor_items + pack_actor_items_box[0]
		+ folder_docs.size()
	)

	var inspect_counts: Dictionary = {
		"records": total_records,
		"images": assets.size(),
		"selected_images": valid_selected_image_count,
		"maps": filtered_scenes.size() if import_scenes else 0,
		"characters": selected_char_count if import_characters else 0,
		"objects": (selected_npc_count + selected_dangling_tokens_count if import_monsters else 0) + (selected_tiles_count + selected_lights_count if import_scenes else 0),
		"text": inv_notes,
		"drawings": inv_drawings,
		"walls": inv_walls,
		"doors": inv_doors,
		"hidden": inv_hidden,
		"unsupported": unsupported_refs.size() + col_parse_errors,
	}

	if session != null and session.has_method("add_warning"):
		for w_out: String in warnings:
			session.add_warning(w_out)

	var ordered_scene_categories: Array[String] = _extract_scene_categories(raw_folders, filtered_scenes) if import_scenes else ([] as Array[String])

	return {
		"ok": true,
		"model": {
			"world_meta": world_meta,
			"scene_categories": ordered_scene_categories,
			"scenes": filtered_scenes,
			"actors": filtered_actors,
			"assets": assets,
			"warnings": warnings,
			"inspect_counts": inspect_counts,
			"remote_assets": remote_assets,
			"source_records": total_records,
		},
	}
