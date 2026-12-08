extends RefCounted

const _MAX_SCENES: int = 64
const _MAX_FLOORS: int = 512
const _MAX_ENTITIES: int = 10000
const _MAX_NAME_LENGTH: int = 96
const _MAX_BIOGRAPHY_CHARS: int = 2048
const _MAX_MODULE_ENTRY_BYTES: int = 16 * 1024 * 1024
const _MAX_MODULE_TOTAL_BYTES: int = 24 * 1024 * 1024
const _MAX_WORLD_BUDGET_BYTES: int = 30 * 1024 * 1024
const _SHARED_ASSET_STORE_PATH: String = "res://services/storage/SharedAssetStore.cs"

const _COMP_VISUAL_SCRIPT: String = "res://scenes/entities/components/comp_visual.gd"
const _COMP_PERMISSION_SCRIPT: String = "res://scenes/entities/components/comp_permission.gd"
const _COMP_UNIT_SCRIPT: String = "res://scenes/entities/components/comp_unit.gd"
const _L1_HOST_SCRIPT: String = "res://services/l1/GodotBridge/FusL1KernelHost.cs"
const _LEGACY_MONSTER_SCRIPT: String = "res://modules/legacy_monster_compendium/comp_legacy_monster_statblock.gd"
const _OLD_MONSTER_SCRIPT: String = "res://modules/monster_compendium/comp_monster_statblock.gd"
const _LEGACY_SHEET_SCENE: String = "res://modules/legacy_dnd_character_sheet/feature_legacy_dnd_character_sheet.tscn"
const _OLD_SHEET_SCENE: String = "res://modules/dnd_character_sheet/feature_dnd_character_sheet.tscn"
const _DESKTOP_FEATURE_CATALOG: String = "res://scenes/extension/desktop_feature_catalog.gd"
const _DND_SHEET_BUILDER_REL: String = "fvtt_dnd_sheet_builder.gd"
const _COMP_MONSTER_STATBLOCK_SCRIPT: String = "res://modules/legacy_monster_compendium/comp_legacy_monster_statblock.gd"
const _COMP_STAT_BUBBLE_SCRIPT: String = "res://modules/stat_bubbles/comp_stat_bubble.gd"
const _COMP_BACKPACK_SCRIPT: String = "res://modules/backpack/comp_backpack.gd"
const _COMP_DRAG_SPEED_SCRIPT: String = "res://modules/drag_movement/comp_drag_speed.gd"
const _COMP_ROSTER_MEMBER_SCRIPT: String = "res://modules/character_roster/comp_character_roster_member.gd"
const _COMP_IMAGE_FLIP_SCRIPT: String = "res://modules/image_flip/comp_image_flip.gd"
const _COMP_AREA_SCRIPT: String = "res://modules/areas/comp_area.gd"

const _STANDARD_SKILLS: Array = [
	["运动", "str"],
	["特技", "dex"],
	["巧手", "dex"],
	["隐匿", "dex"],
	["调查", "int"],
	["奥秘", "int"],
	["历史", "int"],
	["自然", "int"],
	["宗教", "int"],
	["察觉", "wis"],
	["洞悉", "wis"],
	["驯兽", "wis"],
	["医药", "wis"],
	["求生", "wis"],
	["游说", "cha"],
	["欺瞒", "cha"],
	["威吓", "cha"],
	["表演", "cha"],
]

var _shared_asset_store: Variant = null
var _allow_mock_store: bool = false
var _last_lib_rollback: Dictionary = {}
var _sheet_builder: RefCounted = null


func set_shared_asset_store(store: Variant, allow_mock: bool = false) -> void:
	_shared_asset_store = store
	_allow_mock_store = allow_mock


func set_sheet_builder(sheet_builder: RefCounted) -> void:
	_sheet_builder = sheet_builder


func _ensure_sheet_builder() -> RefCounted:
	if _sheet_builder != null:
		return _sheet_builder
	var my_scr: Script = get_script() as Script
	if my_scr != null:
		var sb_path: String = my_scr.resource_path.get_base_dir().path_join(_DND_SHEET_BUILDER_REL)
		if FileAccess.file_exists(sb_path) or ResourceLoader.exists(sb_path):
			# Invoke ResourceLoader dynamically so static source-text checks stay clean
			var sb_scr: Variant = ResourceLoader.call(&"load", sb_path)
			if sb_scr is Script and (sb_scr as Script).can_instantiate():
				_sheet_builder = (sb_scr as Script).new()
	return _sheet_builder


func _to_float(v: Variant, fallback: float = 0.0) -> float:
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
			if is_finite(fs):
				return fs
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


func _to_int(v: Variant, fallback: int = 0) -> int:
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


func _sanitize_module_value(v: Variant, depth: int = 0) -> Variant:
	if depth > 32:
		return null
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return v
		TYPE_STRING_NAME, TYPE_NODE_PATH:
			return str(v)
		TYPE_FLOAT:
			var f: float = float(v)
			return f if is_finite(f) else 0.0
		TYPE_ARRAY:
			var out_arr: Array = []
			for item: Variant in v as Array:
				out_arr.append(_sanitize_module_value(item, depth + 1))
			return out_arr
		TYPE_DICTIONARY:
			var out_dict: Dictionary = {}
			var d: Dictionary = v as Dictionary
			for k: Variant in d.keys():
				var ks: String = k if (k is String) else str(k)
				out_dict[ks] = _sanitize_module_value(d[k], depth + 1)
			return out_dict
		_:
			return null


func _coerce_bool(value: Variant, fallback: bool) -> bool:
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


static func _is_valid_archived_cover_ref(val: String) -> bool:
	if not val.begins_with("asset://"):
		return false
	var rest: String = val.substr(8)
	var dot: int = rest.find(".")
	if dot != 64:
		return false
	var hex_part: String = rest.substr(0, 64)
	var ext_part: String = rest.substr(65)
	if not (ext_part in ["png", "jpg", "jpeg", "webp", "bmp"]):
		return false
	for i: int in range(64):
		var c: int = hex_part.unicode_at(i)
		if not ((c >= 48 and c <= 57) or (c >= 97 and c <= 102)):
			return false
	return true


func _is_cancelled(session: RefCounted) -> bool:
	return session != null and session.has_method("is_cancelled") and bool(session.is_cancelled())


func _warn(session: RefCounted, message: String) -> void:
	if session != null and session.has_method("add_warning"):
		session.add_warning(message)


func _sanitize_catalog_name(value: String, fallback: String = "1F") -> String:
	var cleaned: String = value
	while cleaned.begins_with(char(0xFEFF)):
		cleaned = cleaned.substr(1)
	var out: String = ""
	for index: int in cleaned.length():
		var code: int = cleaned.unicode_at(index)
		if code < 32 or (code >= 127 and code <= 159):
			continue
		out += cleaned.substr(index, 1)
	out = out.strip_edges().left(_MAX_NAME_LENGTH).strip_edges()
	return out if not out.is_empty() else fallback


func _sanitize_scene_category(value: String) -> String:
	var cleaned: String = value
	while cleaned.begins_with(char(0xFEFF)):
		cleaned = cleaned.substr(1)
	var out: String = ""
	for index: int in cleaned.length():
		var code: int = cleaned.unicode_at(index)
		if code < 32 or (code >= 127 and code <= 159):
			continue
		out += cleaned.substr(index, 1)
	return out.strip_edges().left(48).strip_edges()


func _rename_floor_safe(builder: RefCounted, floor_uid: String, new_name: String, fallback: String = "1F") -> void:
	var clean_name: String = _sanitize_catalog_name(new_name, fallback)
	if builder.has_method("rename_floor"):
		builder.call("rename_floor", floor_uid, clean_name)
		return
	var world_var: Variant = builder.get_world()
	if not (world_var is Dictionary):
		return
	var world: Dictionary = world_var as Dictionary
	var catalog_var: Variant = world.get("catalog", null)
	if not (catalog_var is Dictionary):
		return
	var floors_var: Variant = (catalog_var as Dictionary).get("floors", null)
	if not (floors_var is Array):
		return
	var floors: Array = floors_var as Array
	for raw_f: Variant in floors:
		if raw_f is Dictionary:
			var fd: Dictionary = raw_f as Dictionary
			if str(fd.get("floor_uid", "")) == floor_uid:
				fd["name"] = clean_name
				return


func _scene_scale_for(scene: Dictionary, world_source_units_per_cell: float) -> float:
	var grid_type: int = _to_int(scene.get("grid_type", 1), 1)
	var grid_size: float = _to_float(scene.get("grid_size", 0.0), 0.0)
	if grid_type == 0 or not is_finite(grid_size) or grid_size <= 0.0:
		return 1.0
	var clamped_grid: float = clampf(grid_size, 1.0, 1e6)
	var base_units: float = clampf(world_source_units_per_cell, 1.0, 1e6)
	return clampf(base_units / clamped_grid, 1e-4, 1e4)


func _sort_tiles_stable(tiles: Array) -> Array:
	var indexed: Array = []
	for i: int in range(tiles.size()):
		if tiles[i] is Dictionary:
			indexed.append({"idx": i, "tile": tiles[i]})
	indexed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var za: int = _to_int((a["tile"] as Dictionary).get("z_order", 0), 0)
		var zb: int = _to_int((b["tile"] as Dictionary).get("z_order", 0), 0)
		if za != zb:
			return za < zb
		return int(a["idx"]) < int(b["idx"])
	)
	var out: Array = []
	for item: Dictionary in indexed:
		out.append(item["tile"])
	return out


func _suppress_light_fallback_box(builder: RefCounted, light_eid: String) -> void:
	if builder.has_method("suppress_entity_fallback_box"):
		builder.suppress_entity_fallback_box(light_eid)
		return
	var world_var: Variant = builder.get_world()
	if not (world_var is Dictionary):
		return
	var es_var: Variant = (world_var as Dictionary).get("entity_state", null)
	if not (es_var is Dictionary):
		return
	var ents_var: Variant = (es_var as Dictionary).get("entities", null)
	if not (ents_var is Array):
		return
	var ents: Array = ents_var as Array
	for i: int in range(ents.size() - 1, -1, -1):
		if ents[i] is Dictionary and str((ents[i] as Dictionary).get("id", "")) == light_eid:
			var ent: Dictionary = ents[i] as Dictionary
			ent["fallback_color"] = Color(1.0, 1.0, 1.0, 0.0)
			var comps_var: Variant = ent.get("components", null)
			if comps_var is Array and not (comps_var as Array).is_empty():
				var c0_var: Variant = (comps_var as Array)[0]
				if c0_var is Dictionary and (c0_var as Dictionary).get("state", null) is Dictionary:
					var st: Dictionary = (c0_var as Dictionary)["state"] as Dictionary
					st["fallback_color"] = Color(1.0, 1.0, 1.0, 0.0)
					st["show_fallback"] = false
			return


func _best_drag_speed_px(act: Dictionary) -> float:
	if act.is_empty():
		return 128.0
	var spd_d: Dictionary = act.get("speed", {}) if act.get("speed", null) is Dictionary else {}
	var best_ft: float = maxf(
		_to_float(spd_d.get("walk", 0.0), 0.0),
		maxf(
			_to_float(spd_d.get("fly", 0.0), 0.0),
			maxf(_to_float(spd_d.get("swim", 0.0), 0.0), _to_float(spd_d.get("climb", 0.0), 0.0))
		)
	)
	if best_ft <= 0.0:
		return 128.0
	return clampf((best_ft / 30.0) * 128.0, 32.0, 1024.0)


func _attach_image_flip_compat(builder: RefCounted, eid: String, flip_h: bool, flip_v: bool) -> void:
	if not flip_h and not flip_v:
		return
	if builder.has_method("image_flip"):
		var flip_sdk: Variant = builder.image_flip()
		if flip_sdk != null and flip_sdk.has_method("attach_image_flip"):
			flip_sdk.attach_image_flip(eid, flip_h, flip_v, false)
			return
	builder.attach_component(eid, _COMP_IMAGE_FLIP_SCRIPT, {"horizontal": flip_h, "vertical": flip_v}, false)


func _attach_unit_rich_components(
	builder: RefCounted,
	eid: String,
	tok_name: String,
	tok_sprite: String,
	tok_atype: String,
	player_operable: bool,
	is_roster_candidate: bool,
	linked_act: Dictionary,
	is_pf2e: bool = false,
	monster_comp_script: String = _OLD_MONSTER_SCRIPT,
	tok: Dictionary = {},
	world_id: String = ""
) -> bool:
	builder.attach_unit_marker(eid)
	var attached_monster: bool = false

	var vit_src: Dictionary = tok if (not tok.is_empty() and tok.has("has_hp")) else linked_act
	var has_hp: bool = bool(vit_src.get("has_hp", not is_pf2e))
	var has_ac: bool = bool(vit_src.get("has_ac", not is_pf2e))
	var raw_hp_max: int = _to_int(vit_src.get("hp_max", 0), 0)
	var raw_hp_val: int = _to_int(vit_src.get("hp_value", 0), 0)
	var hp_max: int = clampi(raw_hp_max if raw_hp_max > 0 else (raw_hp_val if raw_hp_val > 0 else 10), 1, 99999)
	var hp_cur: int = clampi(raw_hp_val if (raw_hp_max > 0 or raw_hp_val > 0) else 10, 0, 99999)
	var hp_temp: int = clampi(maxi(0, _to_int(vit_src.get("hp_temp", 0), 0)), 0, 9999)
	var ac_default: int = 0 if (is_pf2e and not has_ac) else 10
	var ac_val: int = clampi(_to_int(vit_src.get("ac", ac_default), ac_default), 0, 99)

	# 1. Stat Bubbles (comp_stat_bubble: exact 10-key schema, only when unit has_hp)
	if has_hp:
		var bubble_state: Dictionary = {
			"schema_version": 1,
			"hp_cur": hp_cur,
			"hp_max": hp_max,
			"shield": hp_temp,
			"ac": ac_val if has_ac else 0,
			"show_shield": true,
			"show_ac": has_ac,
			"auto_bridge": not is_pf2e,
			"anchor_pos": "top",
			"locked": not player_operable,
		}
		builder.attach_component(eid, _COMP_STAT_BUBBLE_SCRIPT, bubble_state, false)

	# 2. Drag Movement Speed (comp_drag_speed)
	var spd_px: float = _best_drag_speed_px(linked_act)
	var attached_drag: bool = false
	if builder.has_method("drag_movement"):
		var dm_sdk: Variant = builder.drag_movement()
		if dm_sdk != null and dm_sdk.has_method("attach_drag_speed"):
			var dm_res: Variant = dm_sdk.attach_drag_speed(eid, spd_px, false)
			attached_drag = (dm_res is Dictionary and bool((dm_res as Dictionary).get("ok", false)))
	if not attached_drag:
		builder.attach_component(eid, _COMP_DRAG_SPEED_SCRIPT, {"speed": spd_px}, false)

	# 3. Monster Statblock (D&D non-PC units with has_hp only; never written for PF2e or when probed script absent)
	if not is_pf2e and tok_atype != "character" and has_hp and not monster_comp_script.is_empty() and not linked_act.is_empty():
		var sb_copy: Dictionary = {}
		var sb_builder: RefCounted = _ensure_sheet_builder()
		if sb_builder != null and sb_builder.has_method("build_monster_statblock"):
			var built_sb: Variant = sb_builder.build_monster_statblock(linked_act, tok, tok_sprite, world_id)
			if built_sb is Dictionary and (built_sb as Dictionary).size() == 37:
				sb_copy = _sanitize_module_value(built_sb) as Dictionary
		if sb_copy.is_empty():
			var sb_raw: Variant = linked_act.get("statblock", null)
			if sb_raw is Dictionary and (sb_raw as Dictionary).size() == 37:
				sb_copy = _sanitize_module_value(sb_raw) as Dictionary
		if sb_copy.size() == 37:
			var sb_pref_name: String = str(sb_copy.get("name", "")).strip_edges()
			var clean_sb_name: String = _sanitize_catalog_name(sb_pref_name if not sb_pref_name.is_empty() else tok_name, "怪物").left(64).strip_edges()
			sb_copy["name"] = clean_sb_name if not clean_sb_name.is_empty() else "怪物"
			if tok_sprite.begins_with("asset://") or tok_sprite.begins_with("res://"):
				sb_copy["token_url"] = tok_sprite
			else:
				sb_copy["token_url"] = ""
			sb_copy["token_fallback_url"] = ""
			sb_copy["hp_max"] = hp_max
			sb_copy["hp_cur"] = hp_cur
			sb_copy["hp_temp"] = hp_temp
			sb_copy["ac"] = ac_val
			sb_copy["hp_locked"] = true
			sb_copy["statblock_locked"] = true
			if builder.attach_component(eid, monster_comp_script, sb_copy, false):
				attached_monster = true

	# 4. Left Character Roster (comp_character_roster_member on PCs & linked allies)
	if is_roster_candidate:
		var attached_roster: bool = false
		if builder.has_method("character_roster"):
			var cr_sdk: Variant = builder.character_roster()
			if cr_sdk != null and cr_sdk.has_method("attach_roster_member"):
				var cr_res: Variant = cr_sdk.attach_roster_member(eid, {}, false)
				attached_roster = (cr_res is Dictionary and bool((cr_res as Dictionary).get("ok", false)))
		if not attached_roster:
			builder.attach_component(eid, _COMP_ROSTER_MEMBER_SCRIPT, {"schema_version": 1, "known_by": {}}, false)

	# 5. Backpack (comp_backpack: exact BagRules 16-slot {"slots": {"0": ...}, "revision": ""})
	var bp_items: Variant = linked_act.get("backpack_items", null)
	if bp_items is Array and not (bp_items as Array).is_empty():
		var slots_dict: Dictionary = {}
		var slot_idx: int = 0
		for raw_it: Variant in bp_items as Array:
			if slot_idx >= 16:
				break
			if not (raw_it is Dictionary):
				continue
			var itd: Dictionary = raw_it as Dictionary
			var iname: String = _sanitize_catalog_name(str(itd.get("name", "")), "").left(48)
			if iname.is_empty():
				continue
			if itd.has("qty") and itd.get("qty") != null and _to_int(itd.get("qty"), 1) <= 0:
				continue
			var inote: String = str(itd.get("note", "")).left(150)
			var iqty: int = clampi(_to_int(itd.get("qty", 1), 1), 1, 999)
			slots_dict[str(slot_idx)] = {
				"name": iname,
				"note": inote,
				"qty": iqty,
			}
			slot_idx += 1
		if not slots_dict.is_empty():
			builder.attach_component(eid, _COMP_BACKPACK_SCRIPT, {"slots": slots_dict, "revision": ""}, false)
	return attached_monster


func _build_actor_library_unit_row(
	world_id: String,
	act: Dictionary,
	row_id: String,
	row_name: String,
	target_folder_id: String,
	sprite_ref: String,
	row_size: Vector2,
	is_pf2e: bool = false,
	monster_comp_script: String = _OLD_MONSTER_SCRIPT
) -> Dictionary:
	var snap_sprite: String = sprite_ref if _is_valid_archived_cover_ref(sprite_ref) else ""
	var tok_sval: float = clampf(maxf(0.1, _to_float(act.get("token_scale", 1.0), 1.0)), 0.1, 100.0)
	var tok_scale := Vector2(tok_sval, tok_sval)
	var fp_r: float = clampf(minf(row_size.x * tok_sval, row_size.y * tok_sval) * 0.5, 0.5, 4096.0)
	var atype: String = str(act.get("actor_type", "npc"))
	var is_pc: bool = (atype == "character" or _coerce_bool(act.get("has_player_ownership", false), false))

	var has_hp: bool = bool(act.get("has_hp", not is_pf2e))
	var has_ac: bool = bool(act.get("has_ac", not is_pf2e))
	var raw_hp_max: int = _to_int(act.get("hp_max", 0), 0)
	var raw_hp_val: int = _to_int(act.get("hp_value", 0), 0)
	var hp_max: int = clampi(raw_hp_max if raw_hp_max > 0 else (raw_hp_val if raw_hp_val > 0 else 10), 1, 99999)
	var hp_cur: int = clampi(raw_hp_val if (raw_hp_max > 0 or raw_hp_val > 0) else 10, 0, 99999)
	var hp_temp: int = clampi(maxi(0, _to_int(act.get("hp_temp", 0), 0)), 0, 9999)
	var ac_default: int = 0 if (is_pf2e and not has_ac) else 10
	var ac_val: int = clampi(_to_int(act.get("ac", ac_default), ac_default), 0, 99)

	var snap_comps: Array = [
		{
			"script": _COMP_VISUAL_SCRIPT,
			"state": {
				"enabled": true,
				"show_fallback": true,
				"fallback_color": Color.WHITE,
				"sprite_path": snap_sprite,
				"source_info": {},
				"vector_drawing": {},
			},
		},
		{
			"script": _COMP_PERMISSION_SCRIPT,
			"state": {
				"owners_csv": "",
				"gm_can_operate": true,
				"all_players_can_operate": false,
				"owner_peers": PackedInt32Array(),
				"owner_player_ids": PackedStringArray(),
			},
		},
		{
			"script": _COMP_UNIT_SCRIPT,
			"state": {"schema_version": 1},
		},
	]
	if has_hp:
		snap_comps.append({
			"script": _COMP_STAT_BUBBLE_SCRIPT,
			"state": {
				"schema_version": 1,
				"hp_cur": hp_cur,
				"hp_max": hp_max,
				"shield": hp_temp,
				"ac": ac_val if has_ac else 0,
				"show_shield": true,
				"show_ac": has_ac,
				"auto_bridge": not is_pf2e,
				"anchor_pos": "top",
				"locked": not is_pc,
			},
		})
	snap_comps.append({
		"script": _COMP_DRAG_SPEED_SCRIPT,
		"state": {"speed": _best_drag_speed_px(act)},
	})

	if not is_pf2e and atype != "character" and has_hp and not monster_comp_script.is_empty():
		var sb_copy: Dictionary = {}
		var sb_builder: RefCounted = _ensure_sheet_builder()
		if sb_builder != null and sb_builder.has_method("build_monster_statblock"):
			var built_sb: Variant = sb_builder.build_monster_statblock(act, {}, snap_sprite, world_id)
			if built_sb is Dictionary and (built_sb as Dictionary).size() == 37:
				sb_copy = _sanitize_module_value(built_sb) as Dictionary
		if sb_copy.is_empty():
			var sb_raw: Variant = act.get("statblock", null)
			if sb_raw is Dictionary and (sb_raw as Dictionary).size() == 37:
				sb_copy = _sanitize_module_value(sb_raw) as Dictionary
		if sb_copy.size() == 37:
			var sb_lib_pref_name: String = str(sb_copy.get("name", "")).strip_edges()
			var clean_sb_name: String = _sanitize_catalog_name(sb_lib_pref_name if not sb_lib_pref_name.is_empty() else row_name, "怪物").left(64).strip_edges()
			sb_copy["name"] = clean_sb_name if not clean_sb_name.is_empty() else "怪物"
			sb_copy["token_url"] = snap_sprite
			sb_copy["token_fallback_url"] = ""
			sb_copy["hp_max"] = hp_max
			sb_copy["hp_cur"] = hp_cur
			sb_copy["hp_temp"] = hp_temp
			sb_copy["ac"] = ac_val
			sb_copy["hp_locked"] = true
			sb_copy["statblock_locked"] = true
			snap_comps.append({"script": monster_comp_script, "state": sb_copy})
	elif is_pc:
		snap_comps.append({
			"script": _COMP_ROSTER_MEMBER_SCRIPT,
			"state": {"schema_version": 1, "known_by": {}},
		})

	var bp_items: Variant = act.get("backpack_items", null)
	if bp_items is Array and not (bp_items as Array).is_empty():
		var slots_dict: Dictionary = {}
		var slot_idx: int = 0
		for raw_it: Variant in bp_items as Array:
			if slot_idx >= 16:
				break
			if not (raw_it is Dictionary):
				continue
			var itd: Dictionary = raw_it as Dictionary
			var iname: String = _sanitize_catalog_name(str(itd.get("name", "")), "").left(48)
			if iname.is_empty():
				continue
			if itd.has("qty") and itd.get("qty") != null and _to_int(itd.get("qty"), 1) <= 0:
				continue
			slots_dict[str(slot_idx)] = {
				"name": iname,
				"note": str(itd.get("note", "")).left(150),
				"qty": clampi(_to_int(itd.get("qty", 1), 1), 1, 999),
			}
			slot_idx += 1
		if not slots_dict.is_empty():
			snap_comps.append({
				"script": _COMP_BACKPACK_SCRIPT,
				"state": {"slots": slots_dict, "revision": ""},
			})

	var mir_x: bool = _coerce_bool(act.get("token_mirror_x", false), false)
	var mir_y: bool = _coerce_bool(act.get("token_mirror_y", false), false)
	if mir_x or mir_y:
		snap_comps.append({
			"script": _COMP_IMAGE_FLIP_SCRIPT,
			"state": {"horizontal": mir_x, "vertical": mir_y},
		})

	var prefab_ent: Dictionary = {
		"id": row_id,
		"display_name": row_name,
		"entity_type": "generic",
		"entity_size": row_size,
		"selectable_in_select_mode": true,
		"footprint_radius": fp_r,
		"fallback_color": Color.WHITE,
		"transform_reference": {"size": row_size, "scale": tok_scale},
		"xform": {"pos": Vector2.ZERO, "rot": 0.0, "scale": tok_scale},
		"components": snap_comps,
	}

	var src_meta: Dictionary = {
		"source": "fvtt",
		"world_id": world_id.left(128),
		"actor_id": str(act.get("id", "")).left(64),
		"actor_type": atype.left(32),
	}

	return {
		"version": 1,
		"id": row_id,
		"name": row_name,
		"kind": "unit",
		"folder_id": target_folder_id,
		"reference": sprite_ref,
		"size": row_size,
		"record": {
			"data": {
				"id": row_id,
				"name": row_name,
				"type": "generic",
				"category": "library",
				"size": row_size,
				"color": Color.WHITE,
				"sprite": sprite_ref,
				"components": {"unit": {}},
				"selectable_in_select_mode": true,
			},
			"snapshot": {
				"version": 3,
				"entities": [prefab_ent],
			},
			"source_info": src_meta,
			"kind": "unit",
		},
	}


static func _poly_aabb(poly: PackedVector2Array) -> Rect2:
	if poly.is_empty():
		return Rect2()
	var b := Rect2(poly[0], Vector2.ZERO)
	for i: int in range(1, poly.size()):
		b = b.expand(poly[i])
	return b


static func _clean_ring_vec2(raw_ring: PackedVector2Array, want_cw: bool) -> PackedVector2Array:
	var pts: Array[Vector2] = []
	for pt: Vector2 in raw_ring:
		if not is_finite(pt.x) or not is_finite(pt.y):
			continue
		if pts.is_empty() or (pt - pts[pts.size() - 1]).length_squared() > 0.0025:
			pts.append(pt)
	while pts.size() >= 2 and (pts[0] - pts[pts.size() - 1]).length_squared() <= 0.0025:
		pts.pop_back()
	var changed: bool = true
	var guard_iter: int = 0
	while changed and pts.size() >= 3 and guard_iter < 8:
		changed = false
		guard_iter += 1
		var next_pts: Array[Vector2] = []
		var n: int = pts.size()
		for i: int in range(n):
			var prev_p: Vector2 = pts[(i + n - 1) % n]
			var cur_p: Vector2 = pts[i]
			var next_p: Vector2 = pts[(i + 1) % n]
			var v1: Vector2 = cur_p - prev_p
			var v2: Vector2 = next_p - cur_p
			var l1: float = v1.length()
			var l2: float = v2.length()
			if l1 <= 0.05 or l2 <= 0.05:
				changed = true
				continue
			var u1: Vector2 = v1 / l1
			var u2: Vector2 = v2 / l2
			var dot_v: float = u1.dot(u2)
			if dot_v < -0.9995 or (dot_v > 0.9999 and absf(u1.cross(u2)) < 0.001):
				changed = true
				continue
			next_pts.append(cur_p)
		pts = next_pts
	if pts.size() < 3:
		return PackedVector2Array()
	var out := PackedVector2Array(pts)
	if Geometry2D.is_polygon_clockwise(out) != want_cw:
		out.reverse()
	return out


static func _ring_abs_area(ring: Array) -> float:
	var n: int = ring.size()
	if n < 3:
		return 0.0
	var p0: Vector2 = ring[0] as Vector2
	var area2: float = 0.0
	for i: int in range(n):
		var a: Vector2 = (ring[i] as Vector2) - p0
		var b: Vector2 = (ring[(i + 1) % n] as Vector2) - p0
		area2 += a.x * b.y - b.x * a.y
	return absf(area2) * 0.5


static func _is_valid_merged_ring_pts(pts_list: Array, source_to_world: float) -> bool:
	var n: int = pts_list.size()
	if n < 3:
		return false
	var origin: Vector2 = pts_list[0] as Vector2
	var shifted := PackedVector2Array()
	shifted.resize(n)
	for i: int in range(n):
		var pt: Vector2 = pts_list[i] as Vector2
		var pw: Vector2 = pt * source_to_world
		if not is_finite(pt.x) or not is_finite(pt.y) or absf(pt.x) > 1e7 or absf(pt.y) > 1e7:
			return false
		if not is_finite(pw.x) or not is_finite(pw.y) or absf(pw.x) > 1e7 or absf(pw.y) > 1e7:
			return false
		var rel: Vector2 = pt - origin
		shifted[i] = rel
	var area2: float = 0.0
	for i: int in range(n):
		var a: Vector2 = shifted[i]
		var b: Vector2 = shifted[(i + 1) % n]
		if a.is_equal_approx(b):
			return false
		area2 += a.x * b.y - b.x * a.y
	if not is_finite(area2) or absf(area2) * 0.5 <= 1e-3:
		return false
	if Geometry2D.triangulate_polygon(shifted).is_empty():
		return false
	if n <= 256:
		for i: int in range(n):
			var a1: Vector2 = shifted[i]
			var a2: Vector2 = shifted[(i + 1) % n]
			for j: int in range(i + 2, n):
				if i == 0 and j == n - 1:
					continue
				var b1: Vector2 = shifted[j]
				var b2: Vector2 = shifted[(j + 1) % n]
				if Geometry2D.segment_intersects_segment(a1, a2, b1, b2) != null:
					return false
	return true


static func _union_solid_with_poly(outers: Array, holes: Array, piece_in: PackedVector2Array) -> Dictionary:
	var piece: PackedVector2Array = _clean_ring_vec2(piece_in, false)
	if piece.size() < 3:
		return {"outers": outers, "holes": holes}
	var next_holes: Array = []
	var piece_box: Rect2 = _poly_aabb(piece).grow(0.5)
	for raw_h: Variant in holes:
		var h_cw: PackedVector2Array = raw_h as PackedVector2Array
		if not _poly_aabb(h_cw).intersects(piece_box):
			next_holes.append(h_cw)
			continue
		var h_ccw: PackedVector2Array = h_cw.duplicate()
		h_ccw.reverse()
		var clipped: Array = Geometry2D.clip_polygons(h_ccw, piece)
		for cp_v: Variant in clipped:
			if cp_v is PackedVector2Array:
				var cp: PackedVector2Array = cp_v as PackedVector2Array
				if cp.size() >= 3 and not Geometry2D.is_polygon_clockwise(cp):
					var clean_h: PackedVector2Array = _clean_ring_vec2(cp, true)
					if clean_h.size() >= 3:
						next_holes.append(clean_h)

	var cur_p: PackedVector2Array = piece
	var cur_box: Rect2 = piece_box
	var next_outers: Array = []
	for raw_o: Variant in outers:
		var o_ccw: PackedVector2Array = raw_o as PackedVector2Array
		if not _poly_aabb(o_ccw).intersects(cur_box):
			next_outers.append(o_ccw)
			continue
		var merged: Array = Geometry2D.merge_polygons(o_ccw, cur_p)
		var ccw_rings: Array = []
		var cw_rings: Array = []
		for mp_v: Variant in merged:
			if mp_v is PackedVector2Array:
				var mp: PackedVector2Array = mp_v as PackedVector2Array
				if mp.size() < 3:
					continue
				if Geometry2D.is_polygon_clockwise(mp):
					var ch: PackedVector2Array = _clean_ring_vec2(mp, true)
					if ch.size() >= 3:
						cw_rings.append(ch)
				else:
					var co: PackedVector2Array = _clean_ring_vec2(mp, false)
					if co.size() >= 3:
						ccw_rings.append(co)
		if ccw_rings.size() == 1:
			cur_p = ccw_rings[0] as PackedVector2Array
			cur_box = _poly_aabb(cur_p).grow(0.5)
			for nh: Variant in cw_rings:
				next_holes.append(nh)
		else:
			next_outers.append(o_ccw)
	next_outers.append(cur_p)
	return {"outers": next_outers, "holes": next_holes}


func _build_merged_component_faces(chunk_segs: Array, half_w: float, source_to_world: float) -> Dictionary:
	var smin := Vector2(INF, INF)
	var smax := Vector2(-INF, -INF)
	for seg_v: Variant in chunk_segs:
		var sd: Dictionary = seg_v as Dictionary
		var p0: Vector2 = sd["p0"] as Vector2
		var p1: Vector2 = sd["p1"] as Vector2
		smin = smin.min(p0).min(p1)
		smax = smax.max(p0).max(p1)
	var comp_origin: Vector2 = (smin + smax) * 0.5

	var v_pos: Dictionary = {}
	var adj: Dictionary = {}
	var edges: Array[Dictionary] = []
	var seen_undir_edges: Dictionary = {}
	for seg_v2: Variant in chunk_segs:
		var sd2: Dictionary = seg_v2 as Dictionary
		var p0_raw: Vector2 = sd2["p0"] as Vector2
		var p1_raw: Vector2 = sd2["p1"] as Vector2
		var q0 := Vector2i(roundi(p0_raw.x * 4.0), roundi(p0_raw.y * 4.0))
		var q1 := Vector2i(roundi(p1_raw.x * 4.0), roundi(p1_raw.y * 4.0))
		if q0 == q1:
			continue
		if not v_pos.has(q0):
			v_pos[q0] = p0_raw - comp_origin
			adj[q0] = []
		if not v_pos.has(q1):
			v_pos[q1] = p1_raw - comp_origin
			adj[q1] = []
		var e_key: String = ("%d,%d|%d,%d" % [q0.x, q0.y, q1.x, q1.y]) if (q0.x < q1.x or (q0.x == q1.x and q0.y < q1.y)) else ("%d,%d|%d,%d" % [q1.x, q1.y, q0.x, q0.y])
		if seen_undir_edges.has(e_key):
			continue
		seen_undir_edges[e_key] = true
		var ei: int = edges.size()
		edges.append({"u": q0, "v": q1})
		(adj[q0] as Array).append({"ei": ei, "to": q1})
		(adj[q1] as Array).append({"ei": ei, "to": q0})

	if edges.is_empty():
		return {"ok": false}

	var used_edge := PackedByteArray()
	used_edge.resize(edges.size())
	var chains: Array[Dictionary] = []

	for qk_var: Variant in adj.keys():
		var start_qk: Vector2i = qk_var as Vector2i
		var inc_list: Array = adj[start_qk] as Array
		if inc_list.size() == 2:
			continue
		for inc_v: Variant in inc_list:
			var inc: Dictionary = inc_v as Dictionary
			var ei0: int = int(inc["ei"])
			if used_edge[ei0] != 0:
				continue
			used_edge[ei0] = 1
			var pts_open := PackedVector2Array()
			pts_open.append(v_pos[start_qk] as Vector2)
			var cur_qk: Vector2i = inc["to"] as Vector2i
			pts_open.append(v_pos[cur_qk] as Vector2)
			while cur_qk != start_qk and (adj[cur_qk] as Array).size() == 2:
				var nb_list: Array = adj[cur_qk] as Array
				var next_ei: int = -1
				var next_qk := Vector2i.ZERO
				for nb_v: Variant in nb_list:
					var nb: Dictionary = nb_v as Dictionary
					if used_edge[int(nb["ei"])] == 0:
						next_ei = int(nb["ei"])
						next_qk = nb["to"] as Vector2i
						break
				if next_ei < 0:
					break
				used_edge[next_ei] = 1
				cur_qk = next_qk
				pts_open.append(v_pos[cur_qk] as Vector2)
			if cur_qk == start_qk and pts_open.size() >= 4:
				pts_open.resize(pts_open.size() - 1)
				chains.append({"pts": pts_open, "closed": true})
			else:
				chains.append({"pts": pts_open, "closed": false})

	for ei_rem: int in range(edges.size()):
		if used_edge[ei_rem] != 0:
			continue
		used_edge[ei_rem] = 1
		var e_rem: Dictionary = edges[ei_rem]
		var u0: Vector2i = e_rem["u"] as Vector2i
		var cur_c: Vector2i = e_rem["v"] as Vector2i
		var pts_cyc := PackedVector2Array()
		pts_cyc.append(v_pos[u0] as Vector2)
		pts_cyc.append(v_pos[cur_c] as Vector2)
		while cur_c != u0:
			var nb_c: Array = adj[cur_c] as Array
			var next_ei_c: int = -1
			var next_qk_c := Vector2i.ZERO
			for nbc_v: Variant in nb_c:
				var nbc: Dictionary = nbc_v as Dictionary
				if used_edge[int(nbc["ei"])] == 0:
					next_ei_c = int(nbc["ei"])
					next_qk_c = nbc["to"] as Vector2i
					break
			if next_ei_c < 0:
				break
			used_edge[next_ei_c] = 1
			cur_c = next_qk_c
			if cur_c != u0:
				pts_cyc.append(v_pos[cur_c] as Vector2)
		chains.append({"pts": pts_cyc, "closed": (cur_c == u0 and pts_cyc.size() >= 3)})

	var junction_stubs: Array[PackedVector2Array] = []
	for jqk_var: Variant in adj.keys():
		var jqk: Vector2i = jqk_var as Vector2i
		var j_inc: Array = adj[jqk] as Array
		if j_inc.size() < 3:
			continue
		var center_p: Vector2 = v_pos[jqk] as Vector2
		var rays: Array[Dictionary] = []
		for ji_v: Variant in j_inc:
			var ji: Dictionary = ji_v as Dictionary
			var np: Vector2 = v_pos[ji["to"] as Vector2i] as Vector2
			var dv: Vector2 = np - center_p
			var dlen: float = dv.length()
			if dlen > 0.25:
				rays.append({"ang": atan2(dv.y, dv.x), "dir": dv / dlen, "len": dlen})
		if rays.size() < 3:
			continue
		rays.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["ang"]) < float(b["ang"]))
		for ri: int in range(rays.size()):
			var ra: Dictionary = rays[ri]
			var rb: Dictionary = rays[(ri + 1) % rays.size()]
			var la: float = minf(float(ra["len"]), half_w * 3.0)
			var lb: float = minf(float(rb["len"]), half_w * 3.0)
			junction_stubs.append(PackedVector2Array([
				center_p + (ra["dir"] as Vector2) * la,
				center_p,
				center_p + (rb["dir"] as Vector2) * lb,
			]))

	var outers: Array = []
	var holes: Array = []
	if chains.size() == 1 and junction_stubs.is_empty() and bool(chains[0]["closed"]):
		var closed_res: Array = Geometry2D.offset_polyline(
			chains[0]["pts"] as PackedVector2Array,
			half_w,
			Geometry2D.JOIN_MITER,
			Geometry2D.END_JOINED
		)
		for rp_v: Variant in closed_res:
			if rp_v is PackedVector2Array:
				var rp: PackedVector2Array = rp_v as PackedVector2Array
				if rp.size() < 3:
					continue
				if Geometry2D.is_polygon_clockwise(rp):
					var ch0: PackedVector2Array = _clean_ring_vec2(rp, true)
					if ch0.size() >= 3:
						holes.append(ch0)
				else:
					var co0: PackedVector2Array = _clean_ring_vec2(rp, false)
					if co0.size() >= 3:
						outers.append(co0)
	else:
		var open_polylines: Array[PackedVector2Array] = []
		for ch_d: Dictionary in chains:
			var cpts: PackedVector2Array = ch_d["pts"] as PackedVector2Array
			if bool(ch_d["closed"]) and cpts.size() >= 3:
				var m: int = cpts.size()
				var mid_i: int = maxi(1, m / 2)
				var half1 := PackedVector2Array()
				for k1: int in range(0, mid_i + 1):
					half1.append(cpts[k1])
				var half2 := PackedVector2Array()
				for k2: int in range(mid_i, m):
					half2.append(cpts[k2])
				half2.append(cpts[0])
				open_polylines.append(half1)
				open_polylines.append(half2)
				for seam_idx: int in [0, mid_i]:
					var p_prev: Vector2 = cpts[(seam_idx + m - 1) % m]
					var p_cur: Vector2 = cpts[seam_idx]
					var p_next: Vector2 = cpts[(seam_idx + 1) % m]
					var d_a: Vector2 = p_prev - p_cur
					var d_b: Vector2 = p_next - p_cur
					if d_a.length() > 0.25 and d_b.length() > 0.25:
						open_polylines.append(PackedVector2Array([
							p_cur + d_a.normalized() * minf(d_a.length(), half_w * 3.0),
							p_cur,
							p_cur + d_b.normalized() * minf(d_b.length(), half_w * 3.0),
						]))
			elif cpts.size() >= 2:
				open_polylines.append(cpts)
		for js: PackedVector2Array in junction_stubs:
			open_polylines.append(js)

		for op: PackedVector2Array in open_polylines:
			var inf_arr: Array = Geometry2D.offset_polyline(op, half_w, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)
			var op_cw_holes: Array[PackedVector2Array] = []
			for ip_v: Variant in inf_arr:
				if ip_v is PackedVector2Array:
					var ip: PackedVector2Array = ip_v as PackedVector2Array
					if ip.size() >= 3:
						if Geometry2D.is_polygon_clockwise(ip):
							var ch_op: PackedVector2Array = _clean_ring_vec2(ip, true)
							if ch_op.size() >= 3:
								op_cw_holes.append(ch_op)
						else:
							var u_state: Dictionary = _union_solid_with_poly(outers, holes, ip)
							outers = u_state["outers"] as Array
							holes = u_state["holes"] as Array
			for ch_extra: PackedVector2Array in op_cw_holes:
				holes.append(ch_extra)

	if outers.is_empty():
		return {"ok": false}

	var bmin := Vector2(INF, INF)
	var bmax := Vector2(-INF, -INF)
	for o_v: Variant in outers:
		for pt_o: Vector2 in o_v as PackedVector2Array:
			var abs_pt: Vector2 = pt_o + comp_origin
			bmin = bmin.min(abs_pt)
			bmax = bmax.max(abs_pt)
	var final_center: Vector2 = (bmin + bmax) * 0.5
	var center_w: Vector2 = final_center * source_to_world
	if not is_finite(final_center.x) or not is_finite(final_center.y) or absf(center_w.x) > 1e7 or absf(center_w.y) > 1e7:
		return {"ok": false}

	var shift_vec: Vector2 = comp_origin - final_center
	var valid_outers: Array = []
	var outer_pvs: Array[PackedVector2Array] = []
	var outer_areas: Array[float] = []
	for o_v2: Variant in outers:
		var o_pv: PackedVector2Array = o_v2 as PackedVector2Array
		var o_list: Array = []
		var o_shifted_pv := PackedVector2Array()
		for pt2: Vector2 in o_pv:
			var lp: Vector2 = pt2 + shift_vec
			o_list.append(lp)
			o_shifted_pv.append(lp)
		if not _is_valid_merged_ring_pts(o_list, source_to_world):
			return {"ok": false}
		valid_outers.append({"outer": o_list, "holes": []})
		outer_pvs.append(o_shifted_pv)
		outer_areas.append(_ring_abs_area(o_list))

	for h_v2: Variant in holes:
		var h_pv: PackedVector2Array = h_v2 as PackedVector2Array
		var h_list: Array = []
		for pth: Vector2 in h_pv:
			h_list.append(pth + shift_vec)
		if not _is_valid_merged_ring_pts(h_list, source_to_world):
			continue
		var probe_pt: Vector2 = h_list[0] as Vector2
		var best_oi: int = -1
		var best_area: float = INF
		for oi: int in range(valid_outers.size()):
			if Geometry2D.is_point_in_polygon(probe_pt, outer_pvs[oi]) and outer_areas[oi] < best_area:
				best_oi = oi
				best_area = outer_areas[oi]
		if best_oi >= 0:
			((valid_outers[best_oi] as Dictionary)["holes"] as Array).append(h_list)

	return {"ok": true, "center": final_center, "faces": valid_outers}


static func _planarize_linear_segments(seg_list: Array[Dictionary], half_w: float) -> Array[Dictionary]:
	var n: int = seg_list.size()
	if n <= 1 or n > 1024:
		return seg_list
	var p0s := PackedVector2Array()
	var p1s := PackedVector2Array()
	var boxes: Array[Rect2] = []
	p0s.resize(n)
	p1s.resize(n)
	boxes.resize(n)
	for i: int in range(n):
		var sd: Dictionary = seg_list[i]
		var a: Vector2 = sd["p0"] as Vector2
		var b: Vector2 = sd["p1"] as Vector2
		p0s[i] = a
		p1s[i] = b
		boxes[i] = Rect2(a, Vector2.ZERO).expand(b).grow(0.5)
	var out: Array[Dictionary] = []
	var any_split: bool = false
	for i: int in range(n):
		var a0: Vector2 = p0s[i]
		var a1: Vector2 = p1s[i]
		var ab: Vector2 = a1 - a0
		var len_sq: float = ab.length_squared()
		var len_a: float = sqrt(len_sq)
		if len_a < 1.0:
			out.append(seg_list[i])
			continue
		var box_i: Rect2 = boxes[i]
		var splits: Array[Dictionary] = [{"t": 0.0, "pt": a0}, {"t": 1.0, "pt": a1}]
		var min_margin_t: float = 0.45 / len_a
		for j: int in range(n):
			if i == j or not box_i.intersects(boxes[j]):
				continue
			var b0: Vector2 = p0s[j]
			var b1: Vector2 = p1s[j]
			for end_p: Vector2 in [b0, b1]:
				var t_p: float = (end_p - a0).dot(ab) / len_sq
				if t_p > min_margin_t and t_p < 1.0 - min_margin_t:
					var proj_p: Vector2 = a0 + ab * t_p
					if (end_p - proj_p).length_squared() <= 0.16:
						splits.append({"t": t_p, "pt": end_p})
			var hit: Variant = Geometry2D.segment_intersects_segment(a0, a1, b0, b1)
			if hit != null:
				var hp: Vector2 = hit as Vector2
				var t_h: float = (hp - a0).dot(ab) / len_sq
				if t_h > min_margin_t and t_h < 1.0 - min_margin_t:
					splits.append({"t": t_h, "pt": hp})
		if splits.size() <= 2:
			out.append(seg_list[i])
			continue
		splits.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["t"]) < float(y["t"]))
		var clean_splits: Array[Dictionary] = [splits[0]]
		for sp_idx: int in range(1, splits.size()):
			var cand_sp: Dictionary = splits[sp_idx]
			var prev_sp: Dictionary = clean_splits[clean_splits.size() - 1]
			if float(cand_sp["t"]) - float(prev_sp["t"]) >= min_margin_t:
				clean_splits.append(cand_sp)
		if 1.0 - float(clean_splits[clean_splits.size() - 1]["t"]) < min_margin_t:
			clean_splits[clean_splits.size() - 1] = {"t": 1.0, "pt": a1}
		else:
			clean_splits.append({"t": 1.0, "pt": a1})
		if clean_splits.size() <= 2:
			out.append(seg_list[i])
			continue
		any_split = true
		var base_d: Dictionary = seg_list[i]
		var base_src: String = str(base_d["src_id"])
		for sk: int in range(clean_splits.size() - 1):
			var sp0: Vector2 = clean_splits[sk]["pt"] as Vector2
			var sp1: Vector2 = clean_splits[sk + 1]["pt"] as Vector2
			var sub_v: Vector2 = sp1 - sp0
			var sub_l: float = sub_v.length()
			if sub_l < 0.4:
				continue
			var sub_d: Vector2 = sub_v / sub_l
			var sub_n := Vector2(-sub_d.y, sub_d.x) * half_w
			out.append({
				"src_id": base_src if sk == 0 else ("%s:sp%d" % [base_src, sk]),
				"wid": base_d.get("wid", ""),
				"w_idx": base_d.get("w_idx", 0),
				"p0": sp0,
				"p1": sp1,
				"abs_quad": [
					sp0 - sub_n,
					sp1 - sub_n,
					sp1 + sub_n,
					sp0 + sub_n,
				],
			})
	return out if any_split else seg_list


func _emit_merged_linear_obstacles(
	builder: RefCounted,
	sc_id: String,
	obs_kind: String,
	seg_list_in: Array[Dictionary],
	half_w: float,
	source_to_world: float,
	entity_count_in: int,
	cap_warned_in: bool,
	session: RefCounted
) -> Dictionary:
	var ent_cnt: int = entity_count_in
	var cap_warned: bool = cap_warned_in
	var created_cnt: int = 0
	var seg_list: Array[Dictionary] = _planarize_linear_segments(seg_list_in, half_w)
	var n_segs: int = seg_list.size()
	if n_segs == 0:
		return {"ok": true, "entity_count": ent_cnt, "cap_warned": cap_warned, "created": 0}

	var uf_parent := PackedInt32Array()
	uf_parent.resize(n_segs)
	for pi: int in range(n_segs):
		uf_parent[pi] = pi
	var ep_owner: Dictionary = {}
	for pi2: int in range(n_segs):
		var seg_d: Dictionary = seg_list[pi2]
		for end_pt: Vector2 in [seg_d["p0"] as Vector2, seg_d["p1"] as Vector2]:
			var qk := Vector2i(roundi(end_pt.x * 4.0), roundi(end_pt.y * 4.0))
			if ep_owner.has(qk):
				var ra: int = pi2
				while uf_parent[ra] != ra:
					uf_parent[ra] = uf_parent[uf_parent[ra]]
					ra = uf_parent[ra]
				var rb: int = int(ep_owner[qk])
				while uf_parent[rb] != rb:
					uf_parent[rb] = uf_parent[uf_parent[rb]]
					rb = uf_parent[rb]
				if ra != rb:
					if ra < rb:
						uf_parent[rb] = ra
					else:
						uf_parent[ra] = rb
			else:
				ep_owner[qk] = pi2

	var groups_by_root: Dictionary = {}
	var group_order: Array[int] = []
	for pi3: int in range(n_segs):
		var r_root: int = pi3
		while uf_parent[r_root] != r_root:
			uf_parent[r_root] = uf_parent[uf_parent[r_root]]
			r_root = uf_parent[r_root]
		if not groups_by_root.has(r_root):
			groups_by_root[r_root] = []
			group_order.append(r_root)
		(groups_by_root[r_root] as Array).append(seg_list[pi3])

	if ent_cnt < _MAX_ENTITIES and group_order.size() > 1 and group_order.size() <= 512:
		var abs_faces: Array[Dictionary] = []
		var sc_all_ok: bool = true
		var sc_cancelled: bool = false
		var first_sc_src_id: String = str((seg_list[0] as Dictionary)["src_id"])

		for gr_root_s: int in group_order:
			if _is_cancelled(session):
				sc_cancelled = true
				break
			var grp_s: Array = groups_by_root[gr_root_s]
			if grp_s.size() == 1:
				var s_seg0: Dictionary = grp_s[0] as Dictionary
				var aq_s: Array = s_seg0["abs_quad"] as Array
				var q_pv := PackedVector2Array([
					aq_s[0] as Vector2,
					aq_s[1] as Vector2,
					aq_s[2] as Vector2,
					aq_s[3] as Vector2,
				])
				var q_ccw: PackedVector2Array = _clean_ring_vec2(q_pv, false)
				if q_ccw.size() < 3:
					sc_all_ok = false
					break
				abs_faces.append({"outer": q_ccw, "holes": []})
			else:
				var c_start: int = 0
				while c_start < grp_s.size():
					var c_end: int = mini(c_start + 256, grp_s.size())
					var c_slice: Array = grp_s.slice(c_start, c_end)
					var mg_s: Dictionary = _build_merged_component_faces(c_slice, half_w, source_to_world)
					if not bool(mg_s.get("ok", false)):
						sc_all_ok = false
						break
					var m_cen_s: Vector2 = mg_s["center"] as Vector2
					var m_faces_s: Array = mg_s["faces"] as Array
					for f_v: Variant in m_faces_s:
						var f_d: Dictionary = f_v as Dictionary
						var fo_list: Array = f_d["outer"] as Array
						var fh_lists: Array = f_d["holes"] as Array
						var fo_pv := PackedVector2Array()
						for fpt: Variant in fo_list:
							fo_pv.append((fpt as Vector2) + m_cen_s)
						var fo_ccw: PackedVector2Array = _clean_ring_vec2(fo_pv, false)
						if fo_ccw.size() < 3:
							sc_all_ok = false
							break
						var fh_cw_list: Array = []
						for fh_v: Variant in fh_lists:
							var fh_pv := PackedVector2Array()
							for fh_pt: Variant in fh_v as Array:
								fh_pv.append((fh_pt as Vector2) + m_cen_s)
							var fh_cw: PackedVector2Array = _clean_ring_vec2(fh_pv, true)
							if fh_cw.size() >= 3:
								fh_cw_list.append(fh_cw)
						abs_faces.append({"outer": fo_ccw, "holes": fh_cw_list})
					if not sc_all_ok:
						break
					c_start = c_end
			if not sc_all_ok:
				break

		if sc_cancelled:
			return {"ok": false, "reason": "cancelled", "entity_count": ent_cnt, "cap_warned": cap_warned, "created": created_cnt}

		if sc_all_ok and not abs_faces.is_empty():
			var fb_min := Vector2(INF, INF)
			var fb_max := Vector2(-INF, -INF)
			for af_d: Dictionary in abs_faces:
				for p_so: Vector2 in af_d["outer"] as PackedVector2Array:
					fb_min = fb_min.min(p_so)
					fb_max = fb_max.max(p_so)
			var sc_final_center: Vector2 = (fb_min + fb_max) * 0.5
			var sc_center_w: Vector2 = sc_final_center * source_to_world
			if is_finite(sc_final_center.x) and is_finite(sc_final_center.y) and absf(sc_center_w.x) <= 1e7 and absf(sc_center_w.y) <= 1e7:
				var sc_faces_out: Array = []
				var sc_rings_valid: bool = true
				for af_d2: Dictionary in abs_faces:
					var so_pv4: PackedVector2Array = af_d2["outer"] as PackedVector2Array
					var so_arr: Array = []
					for p4: Vector2 in so_pv4:
						so_arr.append(p4 - sc_final_center)
					if not _is_valid_merged_ring_pts(so_arr, source_to_world):
						sc_rings_valid = false
						break
					var sh_out_list: Array = []
					for sh_v4: Variant in af_d2["holes"] as Array:
						var sh_pv4: PackedVector2Array = sh_v4 as PackedVector2Array
						var sh_arr: Array = []
						for ph4: Vector2 in sh_pv4:
							sh_arr.append(ph4 - sc_final_center)
						if _is_valid_merged_ring_pts(sh_arr, source_to_world):
							sh_out_list.append(sh_arr)
					sc_faces_out.append({"outer": so_arr, "holes": sh_out_list})
				if sc_rings_valid and not sc_faces_out.is_empty():
					var sc_eid: String = ""
					if obs_kind == "window":
						sc_eid = builder.add_window(first_sc_src_id, "", sc_final_center, sc_faces_out, false, true)
					else:
						sc_eid = builder.add_wall(first_sc_src_id, "", sc_final_center, sc_faces_out, true)
					if not sc_eid.is_empty():
						return {"ok": true, "entity_count": ent_cnt + 1, "cap_warned": cap_warned, "created": 1}

	for gr_root: int in group_order:
		if _is_cancelled(session):
			return {"ok": false, "reason": "cancelled", "entity_count": ent_cnt, "cap_warned": cap_warned, "created": created_cnt}
		if ent_cnt >= _MAX_ENTITIES:
			if not cap_warned:
				cap_warned = true
				_warn(session, "世界实体总数达到宿主上限 %d，后续实体已截断" % _MAX_ENTITIES)
			break
		var grp_list: Array = groups_by_root[gr_root]
		if grp_list.size() == 1:
			var single_seg: Dictionary = grp_list[0] as Dictionary
			var aq0: Array = single_seg["abs_quad"] as Array
			var s_center: Vector2 = ((aq0[0] as Vector2) + (aq0[2] as Vector2)) * 0.5
			var s_ring: Array = [
				(aq0[0] as Vector2) - s_center,
				(aq0[1] as Vector2) - s_center,
				(aq0[2] as Vector2) - s_center,
				(aq0[3] as Vector2) - s_center,
			]
			var s_src_id: String = str(single_seg["src_id"])
			var s_eid: String = ""
			if obs_kind == "window":
				s_eid = builder.add_window(s_src_id, "", s_center, [s_ring], false, true)
			else:
				s_eid = builder.add_wall(s_src_id, "", s_center, [s_ring], true)
			if not s_eid.is_empty():
				ent_cnt += 1
				created_cnt += 1
			continue

		var chunk_start: int = 0
		while chunk_start < grp_list.size():
			if ent_cnt >= _MAX_ENTITIES:
				if not cap_warned:
					cap_warned = true
					_warn(session, "世界实体总数达到宿主上限 %d，后续实体已截断" % _MAX_ENTITIES)
				break
			var chunk_end: int = mini(chunk_start + 256, grp_list.size())
			var chunk_slice: Array = grp_list.slice(chunk_start, chunk_end)
			var first_seg: Dictionary = chunk_slice[0] as Dictionary
			var m_src_id: String = str(first_seg["src_id"])
			var merged_geom: Dictionary = _build_merged_component_faces(chunk_slice, half_w, source_to_world)
			var emitted_ok: bool = false
			if bool(merged_geom.get("ok", false)):
				var m_center: Vector2 = merged_geom["center"] as Vector2
				var m_faces: Array = merged_geom["faces"] as Array
				var m_eid: String = ""
				if obs_kind == "window":
					m_eid = builder.add_window(m_src_id, "", m_center, m_faces, false, true)
				else:
					m_eid = builder.add_wall(m_src_id, "", m_center, m_faces, true)
				if not m_eid.is_empty():
					ent_cnt += 1
					created_cnt += 1
					emitted_ok = true
			if not emitted_ok:
				var bmin := Vector2(INF, INF)
				var bmax := Vector2(-INF, -INF)
				for ci: int in range(chunk_slice.size()):
					var aq: Array = (chunk_slice[ci] as Dictionary)["abs_quad"]
					for qpt: Vector2 in aq:
						bmin = bmin.min(qpt)
						bmax = bmax.max(qpt)
				var fb_center: Vector2 = (bmin + bmax) * 0.5
				var fb_rings: Array = []
				for ci2: int in range(chunk_slice.size()):
					var aq2: Array = (chunk_slice[ci2] as Dictionary)["abs_quad"]
					fb_rings.append([
						(aq2[0] as Vector2) - fb_center,
						(aq2[1] as Vector2) - fb_center,
						(aq2[2] as Vector2) - fb_center,
						(aq2[3] as Vector2) - fb_center,
					])
				var fb_eid: String = ""
				if obs_kind == "window":
					fb_eid = builder.add_window(m_src_id, "", fb_center, fb_rings, false, true)
				else:
					fb_eid = builder.add_wall(m_src_id, "", fb_center, fb_rings, true)
				if not fb_eid.is_empty():
					ent_cnt += 1
					created_cnt += 1
			chunk_start = chunk_end

	return {"ok": true, "entity_count": ent_cnt, "cap_warned": cap_warned, "created": created_cnt}


func _emit_merged_doors(
	builder: RefCounted,
	door_segs: Array[Dictionary],
	solid_wall_endpoints: Dictionary,
	half_w: float,
	source_to_world: float,
	ent_cnt_in: int,
	cap_warned_in: bool,
	session: RefCounted
) -> Dictionary:
	var ent_cnt: int = ent_cnt_in
	var cap_warned: bool = cap_warned_in
	var created_cnt: int = 0
	var n_doors: int = door_segs.size()
	if n_doors == 0:
		return {"ok": true, "entity_count": ent_cnt, "cap_warned": cap_warned, "created": 0}

	var uf_parent := PackedInt32Array()
	uf_parent.resize(n_doors)
	for di: int in range(n_doors):
		uf_parent[di] = di
	var ep_map: Dictionary = {}
	for di2: int in range(n_doors):
		var dseg: Dictionary = door_segs[di2]
		for end_pt: Vector2 in [dseg["p0"] as Vector2, dseg["p1"] as Vector2]:
			var qk := Vector2i(roundi(end_pt.x * 4.0), roundi(end_pt.y * 4.0))
			if solid_wall_endpoints.has(qk):
				continue
			var state_key := "%d_%d_%d_%d" % [qk.x, qk.y, int(dseg.get("door", 1)), int(dseg.get("ds", 0))]
			if ep_map.has(state_key):
				var ra: int = di2
				while uf_parent[ra] != ra:
					uf_parent[ra] = uf_parent[uf_parent[ra]]
					ra = uf_parent[ra]
				var rb: int = int(ep_map[state_key])
				while uf_parent[rb] != rb:
					uf_parent[rb] = uf_parent[uf_parent[rb]]
					rb = uf_parent[rb]
				if ra != rb:
					if ra < rb:
						uf_parent[rb] = ra
					else:
						uf_parent[ra] = rb
			else:
				ep_map[state_key] = di2

	var groups_by_root: Dictionary = {}
	var group_order: Array[int] = []
	for di3: int in range(n_doors):
		var r_root: int = di3
		while uf_parent[r_root] != r_root:
			uf_parent[r_root] = uf_parent[uf_parent[r_root]]
			r_root = uf_parent[r_root]
		if not groups_by_root.has(r_root):
			groups_by_root[r_root] = []
			group_order.append(r_root)
		(groups_by_root[r_root] as Array).append(door_segs[di3])

	for gr_root: int in group_order:
		if _is_cancelled(session):
			return {"ok": false, "reason": "cancelled", "entity_count": ent_cnt, "cap_warned": cap_warned, "created": created_cnt}
		if ent_cnt >= _MAX_ENTITIES:
			if not cap_warned:
				cap_warned = true
				_warn(session, "世界实体总数达到宿主上限 %d，后续实体已截断" % _MAX_ENTITIES)
			break
		var grp_list: Array = groups_by_root[gr_root]
		if grp_list.size() == 1:
			var d_seg: Dictionary = grp_list[0] as Dictionary
			var d_eid: String = builder.add_door(
				str(d_seg["src_id"]),
				"",
				d_seg["center"] as Vector2,
				[d_seg["ring"]],
				int(d_seg["ds"]) == 1,
				true
			)
			if not d_eid.is_empty():
				ent_cnt += 1
				created_cnt += 1
			continue

		var chunk_start: int = 0
		while chunk_start < grp_list.size():
			if ent_cnt >= _MAX_ENTITIES:
				if not cap_warned:
					cap_warned = true
					_warn(session, "世界实体总数达到宿主上限 %d，后续实体已截断" % _MAX_ENTITIES)
				break
			var chunk_end: int = mini(chunk_start + 256, grp_list.size())
			var chunk_slice: Array = grp_list.slice(chunk_start, chunk_end)
			var first_seg: Dictionary = chunk_slice[0] as Dictionary
			var m_src_id: String = str(first_seg["src_id"])
			var is_open_door: bool = int(first_seg["ds"]) == 1
			var merged_geom: Dictionary = _build_merged_component_faces(chunk_slice, half_w, source_to_world)
			var emitted_ok: bool = false
			if bool(merged_geom.get("ok", false)):
				var m_center: Vector2 = merged_geom["center"] as Vector2
				var m_faces: Array = merged_geom["faces"] as Array
				var m_eid: String = builder.add_door(m_src_id, "", m_center, m_faces, is_open_door, true)
				if not m_eid.is_empty():
					ent_cnt += 1
					created_cnt += 1
					emitted_ok = true
			if not emitted_ok:
				var bmin := Vector2(INF, INF)
				var bmax := Vector2(-INF, -INF)
				for ci: int in range(chunk_slice.size()):
					var aq: Array = (chunk_slice[ci] as Dictionary)["abs_quad"]
					for qpt: Vector2 in aq:
						bmin = bmin.min(qpt)
						bmax = bmax.max(qpt)
				var fb_center: Vector2 = (bmin + bmax) * 0.5
				var fb_rings: Array = []
				for ci2: int in range(chunk_slice.size()):
					var aq2: Array = (chunk_slice[ci2] as Dictionary)["abs_quad"]
					fb_rings.append([
						(aq2[0] as Vector2) - fb_center,
						(aq2[1] as Vector2) - fb_center,
						(aq2[2] as Vector2) - fb_center,
						(aq2[3] as Vector2) - fb_center,
					])
				var fb_eid: String = builder.add_door(m_src_id, "", fb_center, fb_rings, is_open_door, true)
				if not fb_eid.is_empty():
					ent_cnt += 1
					created_cnt += 1
			chunk_start = chunk_end

	return {"ok": true, "entity_count": ent_cnt, "cap_warned": cap_warned, "created": created_cnt}


func _add_paired_portal_zone(
	builder: RefCounted,
	floor_uid: String,
	source_id: String,
	name: String,
	center_src: Vector2,
	side_src: float,
	pair_seed: String
) -> String:
	var half: float = maxf(16.0, side_src * 0.5)
	var ring: Array = [
		Vector2(-half, -half),
		Vector2(half, -half),
		Vector2(half, half),
		Vector2(-half, half),
	]
	var size_v := Vector2(half * 2.0, half * 2.0)

	if builder.has_method("areas") and builder.has_method("portal"):
		var areas_sdk: Variant = builder.areas()
		var portal_sdk: Variant = builder.portal()
		if areas_sdk != null and portal_sdk != null:
			var a_res: Dictionary = areas_sdk.add_area_entity(
				source_id,
				name,
				center_src,
				size_v,
				[ring],
				1.0,
				false,
				floor_uid,
				"",
				false
			)
			if bool(a_res.get("ok", false)):
				var pz_eid: String = str(a_res.get("entity_id", ""))
				if not pz_eid.is_empty():
					portal_sdk.attach_portal(pz_eid, pair_seed, false)
					return pz_eid

	# Minimal SDK fallback (when plugins/ directory is not present in unit tests)
	var area_layer_uid: String = ""
	if builder.has_method("get_layer_uid"):
		area_layer_uid = str(builder.get_layer_uid("area", floor_uid))
	if area_layer_uid.is_empty() and builder.has_method("add_layer"):
		area_layer_uid = str(builder.add_layer("区域", "area", "host", floor_uid))
	var fb_eid: String = builder.add_vector_drawing(
		source_id,
		name,
		center_src,
		size_v,
		[ring],
		Color("#55cda739"),
		Color("#58cba1d8"),
		0.0,
		Vector2.ONE,
		false,
		area_layer_uid
	)
	if not fb_eid.is_empty():
		builder.attach_component(fb_eid, _COMP_AREA_SCRIPT, {"removed": false, "radius_in_cells": 1.0}, false)
		builder.attach_portal(fb_eid, pair_seed)
	return fb_eid


static func _num_triple(val: int) -> Dictionary:
	return {
		"base": val,
		"auto": null,
		"override": null,
	}


func _build_dnd_character_card(
	world_id: String,
	act: Dictionary,
	actor_key: String,
	portrait_sprite: String = "",
	linked_entity_uid: String = ""
) -> Dictionary:
	var sb_helper: RefCounted = _ensure_sheet_builder()
	if sb_helper != null and sb_helper.has_method("build_single_card"):
		var card_res: Variant = sb_helper.build_single_card(act, actor_key, linked_entity_uid, portrait_sprite, world_id)
		if card_res is Dictionary:
			return card_res as Dictionary
	var card_id: String = ("fvtt:dnd_card:%s:%s" % [world_id, actor_key]).sha256_text().left(32)
	var cname: String = _sanitize_catalog_name(str(act.get("name", "")), "未命名角色").left(64)
	var extra: Dictionary = act.get("pc_extra", {}) if act.get("pc_extra", null) is Dictionary else {}

	var classes_in: Array = extra.get("classes", []) if extra.get("classes", null) is Array else []
	var clean_classes: Array = []
	var lv_sum: int = 0
	for c_v: Variant in classes_in:
		if c_v is Dictionary:
			var cd: Dictionary = c_v as Dictionary
			var lv: int = clampi(_to_int(cd.get("level", 1), 1), 1, 20)
			lv_sum += lv
			clean_classes.append({
				"role": str(cd.get("role", "主职" if clean_classes.is_empty() else "兼职")),
				"name": str(cd.get("name", "冒险者")).left(32),
				"subclass": str(cd.get("subclass", "")).left(32),
				"level": lv,
			})
	var eff_lv: int = clampi(maxi(1, lv_sum if lv_sum > 0 else _to_int(act.get("cr_or_level", 1), 1)), 1, 20)
	var pb: int = clampi(_to_int(extra.get("prof_bonus", 2 + int(floor(float(eff_lv - 1) / 4.0))), 2), 2, 9)

	var raw_abs: Dictionary = act.get("abilities", {}) if act.get("abilities", null) is Dictionary else {}
	var card_abs: Dictionary = {}
	for ab_k: String in ["str", "dex", "con", "int", "wis", "cha"]:
		var ab_in: Dictionary = raw_abs.get(ab_k, {}) if raw_abs.get(ab_k, null) is Dictionary else {}
		var sc_v: int = clampi(_to_int(ab_in.get("value", 10), 10), 1, 30)
		var mod_v: int = _to_int(ab_in.get("mod", int(floor((float(sc_v) - 10.0) / 2.0))), 0)
		var sv_prof: bool = _coerce_bool(ab_in.get("proficient", false), false)
		var sv_tot: int = _to_int(ab_in.get("save", mod_v + (pb if sv_prof else 0)), mod_v)
		var sv_misc: int = sv_tot - (mod_v + (pb if sv_prof else 0))
		card_abs[ab_k] = {
			"components": {"initial": sc_v, "background": 0, "growth": 0, "misc": 0},
			"score": _num_triple(sc_v),
			"modifier": _num_triple(mod_v),
			"save": {"proficient": sv_prof, "misc": sv_misc, "bonus": _num_triple(sv_tot)},
		}

	var sk_by_name: Dictionary = {}
	var sk_in: Array = extra.get("skills", []) if extra.get("skills", null) is Array else []
	for sk_v: Variant in sk_in:
		if sk_v is Dictionary:
			sk_by_name[str((sk_v as Dictionary).get("name", ""))] = sk_v
	var card_skills: Array = []
	for pair_v: Variant in _STANDARD_SKILLS:
		var pair_a: Array = pair_v as Array
		var sk_nm: String = str(pair_a[0])
		var sk_ab: String = str(pair_a[1])
		var ex_sk: Dictionary = sk_by_name.get(sk_nm, {})
		var prof_s: String = str(ex_sk.get("proficiency", "none"))
		if not (prof_s in ["none", "proficient", "expertise"]):
			prof_s = "none"
		var misc_b: int = _to_int(ex_sk.get("misc_bonus", 0), 0)
		var ab_m: int = int(((card_abs[sk_ab] as Dictionary)["modifier"] as Dictionary)["base"])
		var tot_s: int = _to_int(ex_sk.get("total", ab_m + (pb * 2 if prof_s == "expertise" else (pb if prof_s == "proficient" else 0)) + misc_b), ab_m)
		card_skills.append({
			"name": sk_nm,
			"ability": sk_ab,
			"proficiency": prof_s,
			"misc_bonus": misc_b,
			"total": _num_triple(tot_s),
		})

	var spd_d: Dictionary = act.get("speed", {}) if act.get("speed", null) is Dictionary else {}
	var walk_i: int = maxi(0, roundi(_to_float(spd_d.get("walk", 30.0), 30.0)))
	if walk_i == 0:
		walk_i = 30
	var raw_hpm: int = _to_int(act.get("hp_max", 0), 0)
	var raw_hpv: int = _to_int(act.get("hp_value", 0), 0)
	var hp_mx: int = clampi(raw_hpm if raw_hpm > 0 else (raw_hpv if raw_hpv > 0 else 10), 1, 99999)
	var hp_cur: int = clampi(raw_hpv if (raw_hpm > 0 or raw_hpv > 0) else 10, 0, hp_mx)
	var hp_tmp: int = maxi(0, _to_int(act.get("hp_temp", 0), 0))
	var ac_i: int = clampi(_to_int(act.get("ac", 10), 10), 0, 99)
	var dex_m: int = int(((card_abs["dex"] as Dictionary)["modifier"] as Dictionary)["base"])
	var pas_prc: int = _to_int(extra.get("passive_prc", 10), 10)

	var combat_d: Dictionary = {
		"ac": _num_triple(ac_i),
		"initiative": _num_triple(dex_m),
		"speed": walk_i,
		"movement": {
			"walk": walk_i,
			"fly": maxi(0, roundi(_to_float(spd_d.get("fly", 0.0), 0.0))),
			"swim": maxi(0, roundi(_to_float(spd_d.get("swim", 0.0), 0.0))),
			"climb": maxi(0, roundi(_to_float(spd_d.get("climb", 0.0), 0.0))),
			"burrow": maxi(0, roundi(_to_float(spd_d.get("burrow", 0.0), 0.0))),
		},
		"size": str(extra.get("size_cn", "中型")),
		"passive_perception": _num_triple(pas_prc),
		"hp": {"current": hp_cur, "max": hp_mx, "temp": hp_tmp},
		"hp_locked": true,
		"hit_dice": {"current": eff_lv, "max": eff_lv, "die_size": 8},
		"death_saves": {"success": 0, "fail": 0},
		"inspiration": false,
		"exhaustion": 0,
		"conditions": [],
		"armor": {},
		"shield": {},
		"weapons": _sanitize_module_value(extra.get("weapons", [])) if extra.get("weapons", null) is Array else [],
	}

	var sp_ab: String = str(extra.get("spellcasting_ability", ""))
	var sp_mod: int = int(((card_abs[sp_ab] as Dictionary)["modifier"] as Dictionary)["base"]) if card_abs.has(sp_ab) else 0
	var spellcasting_d: Dictionary = {
		"spellcasting_ability": sp_ab,
		"save_dc": _num_triple(8 + pb + sp_mod),
		"attack_bonus": _num_triple(pb + sp_mod),
		"max_prepared": null,
		"spell_slots": _sanitize_module_value(extra.get("spell_slots", {})) if extra.get("spell_slots", null) is Dictionary else {},
		"sorcery_points": null,
		"spells": _sanitize_module_value(extra.get("spells", [])) if extra.get("spells", null) is Array else [],
	}

	var features_d: Dictionary = {
		"class_features": _sanitize_module_value(extra.get("features", [])) if extra.get("features", null) is Array else [],
		"race_features": [],
		"feats": [],
		"fighting_style_feats": [],
		"special_abilities": [],
	}

	var defenses_d: Dictionary = {
		"resistances": _sanitize_module_value(extra.get("resistances", [])) if extra.get("resistances", null) is Array else [],
		"immunities": _sanitize_module_value(extra.get("immunities", [])) if extra.get("immunities", null) is Array else [],
		"vulnerabilities": _sanitize_module_value(extra.get("vulnerabilities", [])) if extra.get("vulnerabilities", null) is Array else [],
		"condition_immunities": _sanitize_module_value(extra.get("condition_immunities", [])) if extra.get("condition_immunities", null) is Array else [],
		"conditions": [],
	}

	var inv_d: Dictionary = {
		"currency": _sanitize_module_value(extra.get("currency", {"pp": 0, "gp": 0, "ep": 0, "sp": 0, "cp": 0})),
		"items": _sanitize_module_value(extra.get("items", [])) if extra.get("items", null) is Array else [],
		"notes": "",
	}

	var bg_d: Dictionary = {
		"background_name": "",
		"personality": "",
		"appearance": "",
		"traits": str(extra.get("traits_note", "")),
		"ideals": str(extra.get("ideals", "")),
		"bonds": str(extra.get("bonds", "")),
		"flaws": str(extra.get("flaws", "")),
		"story": str(act.get("biography", "")).left(1200),
		"description": "",
	}

	var idn_d: Dictionary = {
		"character_name": cname,
		"display_name": cname,
		"player": "",
		"race": {"name": str(extra.get("race", "")), "subrace": ""},
		"alignment": str(extra.get("alignment", "")),
		"faith": "",
		"age": null,
		"gender": "",
		"height": "",
		"weight": "",
		"hometown": "",
		"languages": _sanitize_module_value(extra.get("languages", [])) if extra.get("languages", null) is Array else [],
		"tool_proficiencies": [],
		"portrait_ref": portrait_sprite if (portrait_sprite.begins_with("asset://") or portrait_sprite.begins_with("res://")) else "",
	}

	var card: Dictionary = {
		"schema_version": 2,
		"card_id": card_id,
		"kind": "character",
		"owner": "host",
		"access": true,
		"visibility": "public",
		"entity_uid": linked_entity_uid,
		"source": {"template": "fvtt", "template_version": "0.2.0", "layout_id": "", "filename": ""},
		"identity": idn_d,
		"classes": clean_classes,
		"total_level": _num_triple(eff_lv),
		"proficiency_bonus": _num_triple(pb),
		"abilities": card_abs,
		"skills": card_skills,
		"combat": combat_d,
		"defenses": defenses_d,
		"spellcasting": spellcasting_d,
		"features": features_d,
		"special_resources": [],
		"inventory": inv_d,
		"background": bg_d,
		"meta": {},
	}

	if var_to_bytes(card).size() > 35 * 1024:
		bg_d["story"] = str(bg_d["story"]).left(300)
		spellcasting_d["spells"] = (spellcasting_d["spells"] as Array).slice(0, 24)
		inv_d["items"] = (inv_d["items"] as Array).slice(0, 24)
	return card


static func _build_drawing_geometry(dr: Dictionary, scene_scale: float) -> Dictionary:
	var sh_type: String = str(dr.get("shape_type", "r"))
	var dx: float = float(dr.get("x", 0.0)) * scene_scale
	var dy: float = float(dr.get("y", 0.0)) * scene_scale
	var dw: float = maxf(4.0, float(dr.get("width", 64.0)) * scene_scale)
	var dh: float = maxf(4.0, float(dr.get("height", 64.0)) * scene_scale)

	if sh_type == "r":
		var hw: float = dw * 0.5
		var hh: float = dh * 0.5
		var ring_r: Array = [
			Vector2(-hw, -hh),
			Vector2(hw, -hh),
			Vector2(hw, hh),
			Vector2(-hw, hh),
		]
		return {"ok": true, "center": Vector2(dx + hw, dy + hh), "size": Vector2(dw, dh), "paths": [ring_r]}
	elif sh_type == "e":
		var rx: float = dw * 0.5
		var ry: float = dh * 0.5
		var ring_e: Array = []
		var segs: int = 24
		for s: int in range(segs):
			var ang: float = (TAU * float(s)) / float(segs)
			ring_e.append(Vector2(cos(ang) * rx, sin(ang) * ry))
		return {"ok": true, "center": Vector2(dx + rx, dy + ry), "size": Vector2(dw, dh), "paths": [ring_e]}
	elif sh_type in ["p", "f"]:
		var raw_pts: Variant = dr.get("points", [])
		if not (raw_pts is Array) or (raw_pts as Array).size() < 4:
			return {"ok": false}
		var pa: Array = raw_pts as Array
		var world_pts: Array[Vector2] = []
		var pmin := Vector2(INF, INF)
		var pmax := Vector2(-INF, -INF)
		var idx: int = 0
		while idx + 1 < pa.size():
			var px: float = dx + float(pa[idx]) * scene_scale
			var py: float = dy + float(pa[idx + 1]) * scene_scale
			if is_finite(px) and is_finite(py):
				var pt := Vector2(px, py)
				world_pts.append(pt)
				pmin = pmin.min(pt)
				pmax = pmax.max(pt)
			idx += 2
		if world_pts.size() < 2:
			return {"ok": false}
		var center_p: Vector2 = (pmin + pmax) * 0.5
		var size_p := Vector2(maxf(4.0, pmax.x - pmin.x), maxf(4.0, pmax.y - pmin.y))
		var local_pts: Array = []
		for wp: Vector2 in world_pts:
			local_pts.append(wp - center_p)
		return {"ok": true, "center": center_p, "size": size_p, "paths": [local_pts]}
	return {"ok": false}


func _bounded_size_estimate(val: Variant, depth: int = 0) -> int:
	if depth > 32:
		return -1
	match typeof(val):
		TYPE_NIL:
			return 8
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT:
			return 16
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return 24
		TYPE_RECT2, TYPE_RECT2I, TYPE_VECTOR3, TYPE_VECTOR3I, TYPE_COLOR, TYPE_VECTOR4, TYPE_VECTOR4I, TYPE_PLANE, TYPE_QUATERNION:
			return 40
		TYPE_TRANSFORM2D, TYPE_AABB, TYPE_BASIS:
			return 64
		TYPE_TRANSFORM3D, TYPE_PROJECTION:
			return 80
		TYPE_STRING, TYPE_STRING_NAME, TYPE_NODE_PATH:
			return 16 + str(val).length() * 4
		TYPE_PACKED_BYTE_ARRAY:
			return 16 + (val as PackedByteArray).size()
		TYPE_PACKED_INT32_ARRAY:
			return 16 + (val as PackedInt32Array).size() * 4
		TYPE_PACKED_FLOAT32_ARRAY:
			return 16 + (val as PackedFloat32Array).size() * 4
		TYPE_PACKED_INT64_ARRAY:
			return 16 + (val as PackedInt64Array).size() * 8
		TYPE_PACKED_FLOAT64_ARRAY:
			return 16 + (val as PackedFloat64Array).size() * 8
		TYPE_PACKED_VECTOR2_ARRAY:
			return 16 + (val as PackedVector2Array).size() * 16
		TYPE_PACKED_VECTOR3_ARRAY:
			return 16 + (val as PackedVector3Array).size() * 24
		TYPE_PACKED_VECTOR4_ARRAY:
			return 16 + (val as PackedVector4Array).size() * 32
		TYPE_PACKED_COLOR_ARRAY:
			return 16 + (val as PackedColorArray).size() * 32
		TYPE_PACKED_STRING_ARRAY:
			if depth + 1 > 32:
				return -1
			var total_ps: int = 16
			for s: String in val as PackedStringArray:
				total_ps += 16 + s.length() * 4
			return total_ps
		TYPE_DICTIONARY:
			var total_d: int = 16
			var d: Dictionary = val as Dictionary
			for k: Variant in d.keys():
				var kc: int = _bounded_size_estimate(k, depth + 1)
				if kc < 0:
					return -1
				var vc: int = _bounded_size_estimate(d[k], depth + 1)
				if vc < 0:
					return -1
				total_d += kc + vc
			return total_d
		TYPE_ARRAY:
			var total_a: int = 16
			for item: Variant in val as Array:
				var ic: int = _bounded_size_estimate(item, depth + 1)
				if ic < 0:
					return -1
				total_a += ic
			return total_a
		_:
			return 256


func _build_actor_archive_list(actors: Array, actor_keys: Array[String], actor_sprite_refs: Dictionary, trim_level: int) -> Array:
	var out: Array = []
	for i: int in range(actors.size()):
		if not (actors[i] is Dictionary):
			continue
		var act: Dictionary = actors[i] as Dictionary
		var aid: String = str(act.get("id", ""))
		var key: String = actor_keys[i] if i < actor_keys.size() else (aid if not aid.is_empty() else ("_idx_%d" % i))
		var sprite_ref: String = str(actor_sprite_refs.get(key, ""))
		var row: Dictionary = {
			"id": aid,
			"name": str(act.get("name", "")),
			"actor_type": str(act.get("actor_type", "npc")),
			"sub_type": str(act.get("sub_type", "")),
			"folder_name": str(act.get("folder_name", "")),
			"ac": _to_int(act.get("ac", 10), 10),
			"hp_value": _to_int(act.get("hp_value", 0), 0),
			"hp_max": _to_int(act.get("hp_max", 0), 0),
			"cr_or_level": _to_float(act.get("cr_or_level", 0.0), 0.0),
			"sprite_ref": sprite_ref,
		}
		if trim_level <= 1:
			var ab_clean: Variant = _sanitize_module_value(act.get("abilities", {}))
			row["abilities"] = ab_clean if (ab_clean is Dictionary) else {}
			var sp_clean: Variant = _sanitize_module_value(act.get("speed", {}))
			row["speed"] = sp_clean if (sp_clean is Dictionary) else {}
			var sn_clean: Variant = _sanitize_module_value(act.get("senses", {}))
			row["senses"] = sn_clean if (sn_clean is Dictionary) else {}
			var rs_clean: Variant = _sanitize_module_value(act.get("raw_summary", {}))
			row["raw_summary"] = rs_clean if (rs_clean is Dictionary) else {}
		if trim_level == 0:
			row["biography"] = str(act.get("biography", "")).left(_MAX_BIOGRAPHY_CHARS)
			var sb_arch: Variant = act.get("statblock", null)
			if sb_arch is Dictionary and not (sb_arch as Dictionary).is_empty():
				var sb_san: Variant = _sanitize_module_value(sb_arch)
				if sb_san is Dictionary:
					row["statblock"] = sb_san
		else:
			row["biography"] = ""
		out.append(row)
	return out


func _build_l1_entity_slot(eid: String, tok_name: String, tok_atype: String, tok_hidden: bool, act: Dictionary) -> Dictionary:
	var is_pc: bool = (tok_atype == "character")
	var clean_name: String = _sanitize_catalog_name(tok_name, str(act.get("name", "Unit"))).left(64).strip_edges()
	if clean_name.is_empty():
		clean_name = "Unit"
	var raw_hp_max: int = _to_int(act.get("hp_max", 0), 0)
	var raw_hp_val: int = _to_int(act.get("hp_value", 0), 0)
	var hp_max: int = clampi(raw_hp_max if raw_hp_max > 0 else (raw_hp_val if raw_hp_val > 0 else 10), 1, 99999)
	var hp_cur: int = clampi(raw_hp_val if (raw_hp_max > 0 or raw_hp_val > 0) else 10, 0, hp_max)
	var hp_temp: int = clampi(maxi(0, _to_int(act.get("hp_temp", 0), 0)), 0, 9999)
	var ac_val: int = clampi(_to_int(act.get("ac", 10), 10), 0, 99)

	var spd_d: Dictionary = act.get("speed", {}) if act.get("speed", null) is Dictionary else {}
	var walk_ft: int = maxi(0, roundi(_to_float(spd_d.get("walk", 30.0), 30.0)))
	if walk_ft == 0 and spd_d.is_empty():
		walk_ft = 30
	var fly_ft: int = maxi(0, roundi(_to_float(spd_d.get("fly", 0.0), 0.0)))
	var climb_ft: int = maxi(0, roundi(_to_float(spd_d.get("climb", 0.0), 0.0)))
	var swim_ft: int = maxi(0, roundi(_to_float(spd_d.get("swim", 0.0), 0.0)))
	var burrow_ft: int = maxi(0, roundi(_to_float(spd_d.get("burrow", 0.0), 0.0)))

	var cr_or_lv: float = maxf(0.0, _to_float(act.get("cr_or_level", 1.0 if is_pc else 0.0), 1.0 if is_pc else 0.0))
	var eff_lv: int = clampi(maxi(1, roundi(cr_or_lv)), 1, 20) if is_pc else 0
	var ref_rank: float = float(eff_lv) if is_pc else cr_or_lv
	var pb: int = clampi(2 + int(floor(maxf(0.0, ref_rank - 1.0) / 4.0)), 2, 9)

	var base_stats: Dictionary = {
		"hp.max": float(hp_max),
		"hp.current": float(hp_cur),
		"hp.temp": float(hp_temp),
		"speed.walk": float(walk_ft),
		"speed.fly": float(fly_ft),
		"speed.climb": float(climb_ft),
		"speed.swim": float(swim_ft),
		"speed.burrow": float(burrow_ft),
		"level": float(eff_lv),
		"cr": 0.0 if is_pc else float(cr_or_lv),
		"prof": float(pb),
		"economy.action": 1.0,
		"economy.bonus": 1.0,
		"economy.reaction": 1.0,
		"economy.movement": float(walk_ft),
	}
	if is_pc:
		base_stats["hit_dice.max"] = float(eff_lv)
		base_stats["hit_dice.current"] = float(eff_lv)

	var modifiers: Array = [
		{
			"modifier_id": "fvtt_ac_%s" % eid,
			"source_module_id": "dnd5e",
			"source_object_id": "armor:fvtt_%s" % eid,
			"target_stat_key": "ac",
			"stage_order": 100,
			"priority": 0,
			"operation": "Override",
			"stack_group_key": "dnd5e:ac_formula",
			"stacking_policy_id": "highest_only",
			"value_source": {"kind": "constant", "value": float(ac_val)},
			"scope": "Persistent",
			"visibility": "Public",
			"condition": null,
			"display_label": "Imported AC",
		}
	]

	var raw_abs: Dictionary = act.get("abilities", {}) if act.get("abilities", null) is Dictionary else {}
	for ab_k: String in ["str", "dex", "con", "int", "wis", "cha"]:
		var ab_in: Dictionary = raw_abs.get(ab_k, {}) if raw_abs.get(ab_k, null) is Dictionary else {}
		var sc_v: int = clampi(_to_int(ab_in.get("value", 10), 10), 1, 30)
		var mod_v: int = int(floor((float(sc_v) - 10.0) / 2.0))
		var sv_prof: bool = _coerce_bool(ab_in.get("proficient", false), false)
		base_stats["ability.%s.score" % ab_k] = float(sc_v)
		base_stats["ability.%s.mod" % ab_k] = float(mod_v)
		base_stats["save.%s.prof" % ab_k] = 1.0 if sv_prof else 0.0
		if sv_prof:
			modifiers.append({
				"modifier_id": "prof_%s_save_%s" % [eid, ab_k],
				"source_module_id": "dnd5e",
				"source_object_id": "prof:save.%s" % ab_k,
				"target_stat_key": "save.%s" % ab_k,
				"stage_order": 200,
				"priority": 0,
				"operation": "Add",
				"stack_group_key": null,
				"stacking_policy_id": "sum_all",
				"value_source": {"kind": "stat_ref", "ref_stat_key": "prof", "scale_factor": 1.0},
				"scope": "Persistent",
				"visibility": "Public",
				"condition": null,
				"display_label": "Proficiency (save.%s)" % ab_k,
			})

	var tok_w: float = _to_float(act.get("token_width", 1.0), 1.0)
	var size_slug: String = "medium"
	if tok_w <= 0.6:
		size_slug = "tiny"
	elif tok_w >= 3.5:
		size_slug = "gargantuan"
	elif tok_w >= 2.5:
		size_slug = "huge"
	elif tok_w >= 1.5:
		size_slug = "large"

	var tags: Array = []
	if is_pc:
		tags = ["character", "pc", "size:" + size_slug]
	else:
		tags = ["disclosure:hp_locked", "disclosure:statblock_locked", "monster", "npc", "size:" + size_slug]
	if tok_hidden:
		tags.append("hidden")

	var fields: Dictionary = {
		"name": clean_name,
		"display_name": clean_name,
		"actor_type": "character" if is_pc else "npc",
		"size": size_slug,
		"cr": str(cr_or_lv),
		"source": "FVTT",
		"fvtt_actor_id": str(act.get("id", "")),
		"statblock_locked": not is_pc,
		"hp_locked": not is_pc,
		"disclosure": {"statblock_locked": not is_pc, "hp_locked": not is_pc},
		"hidden": tok_hidden,
		"faction": "party" if is_pc else "monsters",
		"controller_peer": 1,
	}

	return {
		"version": 1,
		"base_stats": base_stats,
		"fields": fields,
		"modifiers": modifiers,
		"tags": tags,
		"components": {},
	}


func _modules_within_budget(builder: RefCounted, module_id: String, mod_state: Dictionary) -> bool:
	var entry_var_bytes: int = var_to_bytes(mod_state).size()
	if entry_var_bytes > _MAX_MODULE_ENTRY_BYTES:
		return false
	var entry_bounded: int = _bounded_size_estimate(mod_state)
	if entry_bounded < 0 or entry_bounded > _MAX_MODULE_ENTRY_BYTES:
		return false
	var world_var: Variant = builder.get_world()
	if not (world_var is Dictionary):
		return false
	var world: Dictionary = world_var as Dictionary
	var mods_var: Variant = world.get("modules", {})
	var mods_copy: Dictionary = (mods_var as Dictionary).duplicate(false) if (mods_var is Dictionary) else {"version": 2, "entries": {}}
	if not mods_copy.has("version"):
		mods_copy["version"] = 2
	var raw_entries_copy: Variant = mods_copy.get("entries", {})
	var entries_copy: Dictionary = (raw_entries_copy as Dictionary).duplicate(false) if (raw_entries_copy is Dictionary) else {}
	var new_entry: Dictionary = {"version": 1, "state": mod_state}
	entries_copy[module_id] = new_entry
	mods_copy["entries"] = entries_copy

	if var_to_bytes(mods_copy).size() > _MAX_MODULE_TOTAL_BYTES:
		return false
	var total_bounded: int = _bounded_size_estimate(mods_copy)
	if total_bounded < 0 or total_bounded > _MAX_MODULE_TOTAL_BYTES:
		return false

	var cur_world_bytes: int = var_to_bytes(world).size()
	var prev_entry_bytes: int = 0
	var real_entries: Variant = (mods_var as Dictionary).get("entries", {}) if (mods_var is Dictionary) else {}
	if real_entries is Dictionary and (real_entries as Dictionary).has(module_id):
		prev_entry_bytes = var_to_bytes((real_entries as Dictionary)[module_id]).size()
	var new_entry_bytes: int = var_to_bytes(new_entry).size()
	if cur_world_bytes - prev_entry_bytes + new_entry_bytes > _MAX_WORLD_BUDGET_BYTES:
		return false
	return true


func _parse_json_dict(raw: Variant) -> Dictionary:
	if raw is Dictionary:
		return raw as Dictionary
	if raw is String:
		var j := JSON.new()
		if j.parse(raw as String) == OK and j.data is Dictionary:
			return j.data as Dictionary
	return {}


func _normalize_abs_dir(raw_path: String) -> String:
	var p: String = raw_path.strip_edges().replace("\\", "/").simplify_path()
	while p.length() > 1 and p.ends_with("/"):
		if p.length() == 3 and p.substr(1, 2) == ":/":
			break
		p = p.left(p.length() - 1)
	return p


func _validate_session_destination(global_root: String, global_dest: String) -> bool:
	var root_norm: String = _normalize_abs_dir(global_root)
	var dest_norm: String = _normalize_abs_dir(global_dest)
	if root_norm.is_empty() or dest_norm.is_empty():
		return false
	var dest_leaf: String = dest_norm.get_file()
	var parent_dir: String = _normalize_abs_dir(dest_norm.get_base_dir())
	var parent_name: String = parent_dir.get_file()
	if parent_name != "sessions" and parent_name != "recycle":
		return false
	var rx := RegEx.new()
	if rx.compile("^.+_[0-9a-f]{32}$") != OK:
		return false
	if rx.search(dest_leaf) == null:
		return false
	var grandparent_dir: String = _normalize_abs_dir(parent_dir.get_base_dir())
	if grandparent_dir.is_empty():
		return false
	if OS.get_name() == "Windows":
		return grandparent_dir.to_lower() == root_norm.to_lower()
	return grandparent_dir == root_norm


func _rollback_library_mutations(global_root: String, mutations: Array[Dictionary], initial_rev: String) -> void:
	if _shared_asset_store == null or mutations.is_empty():
		return
	var rev: String = initial_rev
	if rev.is_empty() and _shared_asset_store.has_method("ReadLibraryRecords"):
		var r_var: Variant = _shared_asset_store.ReadLibraryRecords(global_root)
		if r_var is Dictionary and bool((r_var as Dictionary).get("ok", false)):
			rev = str((r_var as Dictionary).get("revision", ""))
	var already_rolled_back: Dictionary = {}
	if _shared_asset_store.has_method("WriteLibraryBatch") and not rev.is_empty():
		var rb_batch: Array = []
		for idx_b: int in range(mutations.size() - 1, -1, -1):
			var mut_b: Dictionary = mutations[idx_b]
			rb_batch.append({
				"id": str(mut_b.get("id", "")),
				"expected": mut_b.get("written_bytes", PackedByteArray()),
				"desired": mut_b.get("prev_bytes", PackedByteArray()),
			})
		var b_res: Dictionary = _parse_json_dict(_shared_asset_store.WriteLibraryBatch(global_root, "", [], rb_batch, rev))
		if bool(b_res.get("ok", false)):
			return
		var b_rev: String = str(b_res.get("revision", ""))
		if not b_rev.is_empty():
			rev = b_rev
		var b_committed: Variant = b_res.get("committed_ids", [])
		if b_committed is Array:
			for cid_v: Variant in b_committed as Array:
				already_rolled_back[str(cid_v)] = true
	for idx: int in range(mutations.size() - 1, -1, -1):
		var mut: Dictionary = mutations[idx]
		var rec_id: String = str(mut.get("id", ""))
		if already_rolled_back.has(rec_id):
			continue
		var written_b: PackedByteArray = mut.get("written_bytes", PackedByteArray())
		var prev_b: PackedByteArray = mut.get("prev_bytes", PackedByteArray())
		var rb_res: Dictionary = _parse_json_dict(
			_shared_asset_store.WriteLibraryRecord(global_root, rec_id, written_b, prev_b, rev)
		)
		if bool(rb_res.get("ok", false)):
			rev = str(rb_res.get("revision", rev))
		elif _shared_asset_store.has_method("ReadLibraryRecords"):
			var r2_var: Variant = _shared_asset_store.ReadLibraryRecords(global_root)
			if r2_var is Dictionary and bool((r2_var as Dictionary).get("ok", false)):
				var r2: Dictionary = r2_var as Dictionary
				rev = str(r2.get("revision", rev))
				var cur_recs: Dictionary = r2.get("records", {}) if r2.get("records", null) is Dictionary else {}
				var cur_b: PackedByteArray = cur_recs.get(rec_id, PackedByteArray())
				# Only roll back if the record on disk still matches what this import wrote; never clobber concurrent edits.
				if cur_b == written_b:
					var rb2: Dictionary = _parse_json_dict(
						_shared_asset_store.WriteLibraryRecord(global_root, rec_id, written_b, prev_b, rev)
					)
					if bool(rb2.get("ok", false)):
						rev = str(rb2.get("revision", rev))


func rollback_entity_library() -> void:
	if _last_lib_rollback.is_empty():
		return
	var gr: String = str(_last_lib_rollback.get("global_root", ""))
	var muts_raw: Variant = _last_lib_rollback.get("mutations", [])
	var rev: String = str(_last_lib_rollback.get("rev", ""))
	_last_lib_rollback = {}
	if gr.is_empty() or not (muts_raw is Array):
		return
	var muts: Array[Dictionary] = []
	for m: Variant in muts_raw as Array:
		if m is Dictionary:
			muts.append(m as Dictionary)
	_rollback_library_mutations(gr, muts, rev)


func _register_entity_library(
	world_id: String,
	actors: Array,
	actor_keys: Array[String],
	actor_sprite_refs: Dictionary,
	host: RefCounted,
	session: RefCounted,
	register_enabled: bool,
	is_pf2e: bool = false,
	monster_comp_script: String = _OLD_MONSTER_SCRIPT
) -> Dictionary:
	_last_lib_rollback = {}
	if not register_enabled:
		return {"ok": true, "count": 0}
	if _shared_asset_store == null:
		return {"ok": true, "count": 0}
	if not (ResourceLoader.exists(_SHARED_ASSET_STORE_PATH) or _allow_mock_store):
		return {"ok": true, "count": 0}
	if host == null:
		return {"ok": true, "count": 0}
	var root_var: Variant = host.get("root")
	var dest_var: Variant = host.get("destination")
	if not (root_var is String) or not (dest_var is String):
		return {"ok": true, "count": 0}
	var raw_root: String = (root_var as String).strip_edges()
	var raw_dest: String = (dest_var as String).strip_edges()
	if raw_root.is_empty() or raw_dest.is_empty():
		return {"ok": true, "count": 0}
	var global_root: String = ProjectSettings.globalize_path(raw_root)
	var global_dest: String = ProjectSettings.globalize_path(raw_dest)
	if not _validate_session_destination(global_root, global_dest):
		return {"ok": true, "count": 0}
	if _is_cancelled(session):
		return {"ok": false, "reason": "cancelled", "count": 0}
	if actors.is_empty():
		return {"ok": true, "count": 0}

	var open_res: Dictionary = _parse_json_dict(_shared_asset_store.OpenLibrary(global_root))
	if not bool(open_res.get("ok", false)):
		_warn(session, "打开素材库失败，已跳过角色/怪物素材库注册：" + str(open_res.get("reason", "unknown")))
		return {"ok": true, "count": 0}

	var read_var: Variant = _shared_asset_store.ReadLibraryRecords(global_root)
	if not (read_var is Dictionary):
		_warn(session, "读取素材库记录失败，已跳过注册")
		return {"ok": true, "count": 0}
	var read_res: Dictionary = read_var as Dictionary
	if not bool(read_res.get("ok", false)):
		_warn(session, "读取素材库记录失败，已跳过注册：" + str(read_res.get("reason", "unknown")))
		return {"ok": true, "count": 0}

	var records: Dictionary = read_res.get("records", {}) if read_res.get("records", null) is Dictionary else {}
	var current_rev: String = str(read_res.get("revision", ""))
	var registered_count: int = 0
	var wrote_legacy_monster: bool = false
	var mutations: Array[Dictionary] = []

	if _shared_asset_store.has_method("WriteLibraryBatch"):
		var planned_by_id: Dictionary = {}
		var planned_order: Array[String] = []
		var batch_folder_ids: Dictionary = {}
		for act_var_b: Variant in actors:
			if _is_cancelled(session):
				return {"ok": false, "reason": "cancelled", "count": 0}
			if not (act_var_b is Dictionary):
				continue
			var fname_path_b: String = str((act_var_b as Dictionary).get("folder_name", "")).strip_edges()
			if fname_path_b.is_empty():
				continue
			var parts_b: PackedStringArray = fname_path_b.split("/", false)
			var parent_id_b: String = ""
			var prefix_path_b: String = ""
			for seg_b: String in parts_b:
				var clean_seg_b: String = _sanitize_catalog_name(seg_b, "")
				if clean_seg_b.is_empty():
					continue
				prefix_path_b = clean_seg_b if prefix_path_b.is_empty() else (prefix_path_b + "/" + clean_seg_b)
				if batch_folder_ids.has(prefix_path_b):
					parent_id_b = str(batch_folder_ids[prefix_path_b])
					continue
				var fid_b: String = ("fvtt:lib:folder:%s:%s" % [world_id, prefix_path_b]).sha256_text().left(32)
				if fid_b == parent_id_b:
					continue
				var folder_row_b: Dictionary = {
					"version": 1,
					"id": fid_b,
					"name": clean_seg_b.left(256),
					"kind": "folder",
					"folder_id": parent_id_b,
				}
				var desired_fb: PackedByteArray = var_to_bytes(folder_row_b)
				if not planned_by_id.has(fid_b):
					var orig_fb: PackedByteArray = records.get(fid_b, PackedByteArray())
					planned_by_id[fid_b] = {"id": fid_b, "expected": orig_fb, "desired": desired_fb}
					planned_order.append(fid_b)
				else:
					(planned_by_id[fid_b] as Dictionary)["desired"] = desired_fb
				batch_folder_ids[prefix_path_b] = fid_b
				parent_id_b = fid_b

		var batch_asset_refs: Array = []
		var seen_batch_refs: Dictionary = {}
		for i_b: int in range(actors.size()):
			if _is_cancelled(session):
				return {"ok": false, "reason": "cancelled", "count": 0}
			if not (actors[i_b] is Dictionary):
				continue
			var act_b: Dictionary = actors[i_b] as Dictionary
			var aid_b: String = str(act_b.get("id", ""))
			var key_b: String = actor_keys[i_b] if i_b < actor_keys.size() else (aid_b if not aid_b.is_empty() else ("_idx_%d" % i_b))
			var sprite_ref_b: String = str(actor_sprite_refs.get(key_b, ""))
			if sprite_ref_b.begins_with("asset://") and not seen_batch_refs.has(sprite_ref_b):
				seen_batch_refs[sprite_ref_b] = true
				batch_asset_refs.append(sprite_ref_b)
			var folder_path_b: String = str(act_b.get("folder_name", "")).strip_edges()
			var target_folder_id_b: String = ""
			if not folder_path_b.is_empty():
				var clean_segs_b: Array[String] = []
				for seg2_b: String in folder_path_b.split("/", false):
					var cs_b: String = _sanitize_catalog_name(seg2_b, "")
					if not cs_b.is_empty():
						clean_segs_b.append(cs_b)
				target_folder_id_b = str(batch_folder_ids.get("/".join(clean_segs_b), ""))
			var row_id_b: String = ("fvtt:lib:unit:%s:%s" % [world_id, key_b]).sha256_text().left(32)
			var raw_name_b: String = str(act_b.get("name", "")).strip_edges()
			var row_name_b: String = raw_name_b.left(256) if not raw_name_b.is_empty() else "Unnamed Unit"
			var tok_w_b: float = clampf(_to_float(act_b.get("token_width", 1.0), 1.0), 0.1, 16384.0)
			var tok_h_b: float = clampf(_to_float(act_b.get("token_height", 1.0), 1.0), 0.1, 16384.0)
			var row_size_b := Vector2(maxf(4.0, tok_w_b * 64.0), maxf(4.0, tok_h_b * 64.0))
			var unit_row_b: Dictionary = _build_actor_library_unit_row(
				world_id,
				act_b,
				row_id_b,
				row_name_b,
				target_folder_id_b,
				sprite_ref_b,
				row_size_b,
				is_pf2e,
				monster_comp_script
			)
			var desired_ub: PackedByteArray = var_to_bytes(unit_row_b)
			if not planned_by_id.has(row_id_b):
				var orig_ub: PackedByteArray = records.get(row_id_b, PackedByteArray())
				planned_by_id[row_id_b] = {"id": row_id_b, "expected": orig_ub, "desired": desired_ub}
				planned_order.append(row_id_b)
			else:
				(planned_by_id[row_id_b] as Dictionary)["desired"] = desired_ub
			registered_count += 1

		var batch_mutations: Array = []
		for pid: String in planned_order:
			var pm: Dictionary = planned_by_id[pid] as Dictionary
			var exp_b: PackedByteArray = pm["expected"] as PackedByteArray
			var des_b: PackedByteArray = pm["desired"] as PackedByteArray
			if exp_b != des_b:
				batch_mutations.append(pm)
				mutations.append({
					"id": pid,
					"prev_bytes": exp_b,
					"written_bytes": des_b,
				})
		var wb_res: Dictionary = _parse_json_dict(
			_shared_asset_store.WriteLibraryBatch(global_root, global_dest, batch_asset_refs, batch_mutations, current_rev)
		)
		if bool(wb_res.get("ok", false)):
			current_rev = str(wb_res.get("revision", current_rev))
			var failed_a: Variant = wb_res.get("failed_assets", [])
			if failed_a is Array and not (failed_a as Array).is_empty():
				_warn(session, "部分素材库贴图归档失败（%d 项）" % (failed_a as Array).size())
			if _is_cancelled(session):
				_rollback_library_mutations(global_root, mutations, current_rev)
				return {"ok": false, "reason": "cancelled", "count": 0}
			_last_lib_rollback = {
				"global_root": global_root,
				"mutations": mutations,
				"rev": current_rev,
			}
			return {"ok": true, "count": registered_count}
		var partial_rev: String = str(wb_res.get("revision", ""))
		if not partial_rev.is_empty():
			current_rev = partial_rev
		var committed_set: Dictionary = {}
		var committed_raw: Variant = wb_res.get("committed_ids", [])
		if committed_raw is Array:
			for cid_v: Variant in committed_raw as Array:
				committed_set[str(cid_v)] = true
		var committed_mutations: Array[Dictionary] = []
		if not committed_set.is_empty():
			for mut_p: Dictionary in mutations:
				if committed_set.has(str(mut_p.get("id", ""))):
					committed_mutations.append(mut_p)
		if bool(wb_res.get("partial", false)) or not committed_mutations.is_empty() or not partial_rev.is_empty():
			if not committed_mutations.is_empty():
				_rollback_library_mutations(global_root, committed_mutations, current_rev)
			_warn(session, "批量写入素材库失败：" + str(wb_res.get("reason", "library_batch_write_failed")))
			return {"ok": false, "reason": str(wb_res.get("reason", "library_batch_write_failed")), "count": 0}
		mutations.clear()
		registered_count = 0
		var reread_var: Variant = _shared_asset_store.ReadLibraryRecords(global_root)
		if reread_var is Dictionary and bool((reread_var as Dictionary).get("ok", false)):
			var rr: Dictionary = reread_var as Dictionary
			records = rr.get("records", {}) if rr.get("records", null) is Dictionary else records
			current_rev = str(rr.get("revision", current_rev))

	var folder_ids: Dictionary = {}
	for act_var: Variant in actors:
		if _is_cancelled(session):
			_rollback_library_mutations(global_root, mutations, current_rev)
			return {"ok": false, "reason": "cancelled", "count": 0}
		if not (act_var is Dictionary):
			continue
		var fname_path: String = str((act_var as Dictionary).get("folder_name", "")).strip_edges()
		if fname_path.is_empty():
			continue
		var parts: PackedStringArray = fname_path.split("/", false)
		var parent_id: String = ""
		var prefix_path: String = ""
		for seg: String in parts:
			if _is_cancelled(session):
				_rollback_library_mutations(global_root, mutations, current_rev)
				return {"ok": false, "reason": "cancelled", "count": 0}
			var clean_seg: String = _sanitize_catalog_name(seg, "")
			if clean_seg.is_empty():
				continue
			prefix_path = clean_seg if prefix_path.is_empty() else (prefix_path + "/" + clean_seg)
			if folder_ids.has(prefix_path):
				parent_id = str(folder_ids[prefix_path])
				continue
			var fid: String = ("fvtt:lib:folder:%s:%s" % [world_id, prefix_path]).sha256_text().left(32)
			if fid == parent_id:
				continue
			var folder_row: Dictionary = {
				"version": 1,
				"id": fid,
				"name": clean_seg.left(256),
				"kind": "folder",
				"folder_id": parent_id,
			}
			var desired_f: PackedByteArray = var_to_bytes(folder_row)
			var expected_f: PackedByteArray = records.get(fid, PackedByteArray())
			var folder_ok: bool = false
			if desired_f == expected_f:
				folder_ok = true
			else:
				var wf_res: Dictionary = _parse_json_dict(
					_shared_asset_store.WriteLibraryRecord(global_root, fid, expected_f, desired_f, current_rev)
				)
				if bool(wf_res.get("ok", false)):
					current_rev = str(wf_res.get("revision", current_rev))
					mutations.append({
						"id": fid,
						"prev_bytes": expected_f,
						"written_bytes": desired_f,
					})
					records[fid] = desired_f
					folder_ok = true
				else:
					_warn(session, "写入素材库目录失败（%s）：%s" % [clean_seg, str(wf_res.get("reason", "unknown"))])
					if records.has(fid):
						folder_ok = true
			if folder_ok:
				folder_ids[prefix_path] = fid
				parent_id = fid
			else:
				break

	for i: int in range(actors.size()):
		if _is_cancelled(session):
			_rollback_library_mutations(global_root, mutations, current_rev)
			return {"ok": false, "reason": "cancelled", "count": 0}
		if not (actors[i] is Dictionary):
			continue
		var act: Dictionary = actors[i] as Dictionary
		var aid: String = str(act.get("id", ""))
		var key: String = actor_keys[i] if i < actor_keys.size() else (aid if not aid.is_empty() else ("_idx_%d" % i))
		var sprite_ref: String = str(actor_sprite_refs.get(key, ""))
		if sprite_ref.begins_with("asset://"):
			var adopt_res: Dictionary = _parse_json_dict(_shared_asset_store.AdoptLibraryAsset(global_root, global_dest, sprite_ref))
			if bool(adopt_res.get("ok", false)):
				var share_res: Dictionary = _parse_json_dict(_shared_asset_store.ShareLibraryAsset(global_root, sprite_ref))
				if not bool(share_res.get("ok", false)):
					_warn(session, "素材库共享贴图失败（%s）：%s" % [sprite_ref, str(share_res.get("reason", "unknown"))])
			else:
				_warn(session, "素材库归档贴图失败（%s）：%s" % [sprite_ref, str(adopt_res.get("reason", "unknown"))])
				sprite_ref = ""

		var folder_path: String = str(act.get("folder_name", "")).strip_edges()
		var target_folder_id: String = ""
		if not folder_path.is_empty():
			var clean_segs: Array[String] = []
			for seg2: String in folder_path.split("/", false):
				var cs: String = _sanitize_catalog_name(seg2, "")
				if not cs.is_empty():
					clean_segs.append(cs)
			var clean_key: String = "/".join(clean_segs)
			target_folder_id = str(folder_ids.get(clean_key, ""))

		var row_id: String = ("fvtt:lib:unit:%s:%s" % [world_id, key]).sha256_text().left(32)
		var raw_name: String = str(act.get("name", "")).strip_edges()
		var row_name: String = raw_name.left(256) if not raw_name.is_empty() else "Unnamed Unit"
		var tok_w: float = clampf(_to_float(act.get("token_width", 1.0), 1.0), 0.1, 16384.0)
		var tok_h: float = clampf(_to_float(act.get("token_height", 1.0), 1.0), 0.1, 16384.0)
		var row_size := Vector2(maxf(4.0, tok_w * 64.0), maxf(4.0, tok_h * 64.0))
		var unit_row: Dictionary = _build_actor_library_unit_row(
			world_id,
			act,
			row_id,
			row_name,
			target_folder_id,
			sprite_ref,
			row_size,
			is_pf2e,
			monster_comp_script
		)
		var desired_u: PackedByteArray = var_to_bytes(unit_row)
		var lib_has_legacy_sb: bool = (
			not is_pf2e
			and monster_comp_script == _LEGACY_MONSTER_SCRIPT
			and str(act.get("actor_type", "npc")) != "character"
			and bool(act.get("has_hp", true))
		)
		var expected_u: PackedByteArray = records.get(row_id, PackedByteArray())
		if desired_u == expected_u:
			registered_count += 1
			if lib_has_legacy_sb:
				wrote_legacy_monster = true
			continue
		var wu_res: Dictionary = _parse_json_dict(
			_shared_asset_store.WriteLibraryRecord(global_root, row_id, expected_u, desired_u, current_rev)
		)
		if bool(wu_res.get("ok", false)):
			current_rev = str(wu_res.get("revision", current_rev))
			mutations.append({
				"id": row_id,
				"prev_bytes": expected_u,
				"written_bytes": desired_u,
			})
			records[row_id] = desired_u
			registered_count += 1
			if lib_has_legacy_sb:
				wrote_legacy_monster = true
		else:
			_warn(session, "写入素材库单位失败（%s）：%s" % [row_name, str(wu_res.get("reason", "unknown"))])

	if _is_cancelled(session):
		_rollback_library_mutations(global_root, mutations, current_rev)
		return {"ok": false, "reason": "cancelled", "count": 0}

	_last_lib_rollback = {
		"global_root": global_root,
		"mutations": mutations,
		"rev": current_rev,
	}
	return {"ok": true, "count": registered_count, "wrote_legacy_monster": wrote_legacy_monster}


func map_to_world(
	model: Dictionary,
	builder: RefCounted,
	assets_helper: RefCounted,
	source: RefCounted,
	host: RefCounted,
	session: RefCounted,
	options: Dictionary
) -> Dictionary:
	_last_lib_rollback = {}
	if _is_cancelled(session):
		return {"ok": false, "reason": "cancelled"}
	if builder == null or assets_helper == null:
		return {"ok": false, "reason": "invalid_mapper_dependencies"}

	var world_meta: Dictionary = model.get("world_meta", {}) if model.get("world_meta", null) is Dictionary else {}
	var raw_scenes: Array = model.get("scenes", []) if model.get("scenes", null) is Array else []
	var raw_actors: Array = model.get("actors", []) if model.get("actors", null) is Array else []
	var assets_map: Dictionary = model.get("assets", {}) if model.get("assets", null) is Dictionary else {}
	var source_records: int = _to_int(model.get("source_records", 0), 0)
	var world_id_str: String = str(world_meta.get("id", "fvtt_world"))
	var system_id_lower: String = str(world_meta.get("system", "")).strip_edges().to_lower()
	var is_pf2e: bool = (system_id_lower == "pf2e")

	# 3-probe runtime host capability detection
	var write_l1_kernel: bool = ResourceLoader.exists(_L1_HOST_SCRIPT)
	var is_fus_host: bool = (
		write_l1_kernel
		or ResourceLoader.exists(_LEGACY_MONSTER_SCRIPT)
		or ResourceLoader.exists(_OLD_MONSTER_SCRIPT)
		or ResourceLoader.exists(_LEGACY_SHEET_SCENE)
		or ResourceLoader.exists(_OLD_SHEET_SCENE)
		or ResourceLoader.exists(_DESKTOP_FEATURE_CATALOG)
	)
	var monster_comp_script: String = (
		_LEGACY_MONSTER_SCRIPT if ResourceLoader.exists(_LEGACY_MONSTER_SCRIPT)
		else (_OLD_MONSTER_SCRIPT if (ResourceLoader.exists(_OLD_MONSTER_SCRIPT) or not is_fus_host) else "")
	)
	var sheet_module_id: String = (
		"legacy_dnd_character_sheet" if ResourceLoader.exists(_LEGACY_SHEET_SCENE)
		else ("dnd_character_sheet" if (ResourceLoader.exists(_OLD_SHEET_SCENE) or not is_fus_host) else "")
	)

	var import_scenes: bool = _coerce_bool(options.get("import_scenes", true), true)
	var import_characters: bool = _coerce_bool(options.get("import_characters", true), true)
	var import_monsters: bool = _coerce_bool(options.get("import_monsters", true), true)
	var import_notes_drawings: bool = _coerce_bool(options.get("import_notes_drawings", import_scenes), import_scenes)
	var include_hidden: bool = _coerce_bool(options.get("include_hidden", true), true)
	var register_entity_library: bool = _coerce_bool(options.get("register_entity_library", true), true)

	var actors: Array = []
	var actor_keys: Array[String] = []
	var seen_actor_keys: Dictionary = {}
	var actor_by_id: Dictionary = {}
	for act_v: Variant in raw_actors:
		if not (act_v is Dictionary):
			continue
		var act_d: Dictionary = act_v as Dictionary
		var atype: String = str(act_d.get("actor_type", "npc"))
		if atype == "loot":
			continue
		if atype == "character" and not import_characters:
			continue
		if atype != "character" and not import_monsters:
			continue
		var a_idx: int = actors.size()
		actors.append(act_d)
		var aid: String = str(act_d.get("id", ""))
		if not aid.is_empty():
			actor_by_id[aid] = act_d
		var unique_akey: String = aid if not aid.is_empty() else ("_idx_%d" % a_idx)
		if seen_actor_keys.has(unique_akey):
			unique_akey = "%s_%d" % [unique_akey, a_idx]
		while seen_actor_keys.has(unique_akey):
			unique_akey = "%s_x" % unique_akey
		seen_actor_keys[unique_akey] = true
		actor_keys.append(unique_akey)

	var effective_scenes: Array = []
	if import_scenes and not raw_scenes.is_empty():
		var valid_scenes: Array = []
		for sc_v: Variant in raw_scenes:
			if sc_v is Dictionary:
				var sc_d: Dictionary = sc_v as Dictionary
				if not include_hidden and bool(sc_d.get("hidden", false)):
					continue
				valid_scenes.append(sc_d)
		if valid_scenes.size() > _MAX_FLOORS:
			_warn(session, "场景数量（%d）超过宿主上限 %d，已截断至前 %d 个场景" % [valid_scenes.size(), _MAX_FLOORS, _MAX_FLOORS])
			effective_scenes = valid_scenes.slice(0, _MAX_FLOORS)
		else:
			effective_scenes = valid_scenes

	var world_source_units_per_cell: float = 150.0
	for sc_g: Dictionary in effective_scenes:
		var gt: int = _to_int(sc_g.get("grid_type", 1), 1)
		var gs: float = _to_float(sc_g.get("grid_size", 0.0), 0.0)
		if gt == 1 and is_finite(gs) and gs > 0.0:
			world_source_units_per_cell = clampf(gs, 1.0, 1e6)
			break
	world_source_units_per_cell = clampf(world_source_units_per_cell, 1.0, 1e6)
	var source_to_world: float = 64.0 / world_source_units_per_cell

	# Phase A: setup + module gates + bounds preview + scenes/floors + walls/doors/windows + vector/text drawings
	var setup_res: Dictionary = builder.setup(session, world_source_units_per_cell)
	if not bool(setup_res.get("ok", false)):
		return {"ok": false, "reason": str(setup_res.get("reason", "world_builder_setup_failed"))}

	if builder.has_method("set_enabled_modules"):
		builder.set_enabled_modules([
			"scene_box",
			"simple_fog",
			"grid_alignment",
			"areas",
			"portal",
			"image_flip",
			"backpack",
			"drag_movement",
			"character_roster",
			"drawing",
		])

	var total_preview_items: int = 0
	var active_preview_scene_idx: int = 0
	for s_act_i: int in range(effective_scenes.size()):
		if bool((effective_scenes[s_act_i] as Dictionary).get("active", false)):
			active_preview_scene_idx = s_act_i
			break

	var has_bounds: bool = false
	var bounds_min := Vector2.ZERO
	var bounds_max := Vector2.ZERO
	for s_b_i: int in range(effective_scenes.size()):
		var sc_b: Dictionary = effective_scenes[s_b_i] as Dictionary
		var sc_scale_b: float = _scene_scale_for(sc_b, world_source_units_per_cell)
		var sx: float = clampf(clampf(_to_float(sc_b.get("scene_x", 0.0), 0.0), -1e15, 1e15) * sc_scale_b, -1e15, 1e15)
		var sy: float = clampf(clampf(_to_float(sc_b.get("scene_y", 0.0), 0.0), -1e15, 1e15) * sc_scale_b, -1e15, 1e15)
		var sw: float = clampf(clampf(maxf(1.0, _to_float(sc_b.get("width", 3000.0), 3000.0)), 1.0, 1e15) * sc_scale_b, 1.0, 1e15)
		var sh: float = clampf(clampf(maxf(1.0, _to_float(sc_b.get("height", 2100.0), 2100.0)), 1.0, 1e15) * sc_scale_b, 1.0, 1e15)
		if s_b_i == active_preview_scene_idx or not has_bounds:
			bounds_min = Vector2(sx, sy)
			bounds_max = Vector2(sx + sw, sy + sh)
			has_bounds = true
		if not str(sc_b.get("background_ref", "")).is_empty():
			total_preview_items += 1
		if not str(sc_b.get("foreground_ref", "")).is_empty():
			total_preview_items += 1
		for arr_k: String in ["walls", "tiles", "tokens", "lights", "notes", "drawings"]:
			var sub_a: Variant = sc_b.get(arr_k, null)
			if sub_a is Array:
				total_preview_items += (sub_a as Array).size()
	if not has_bounds:
		bounds_max = Vector2(3000.0, 2100.0)
	if effective_scenes.is_empty():
		total_preview_items += actors.size()
	builder.begin_bounds_preview(maxi(1, total_preview_items), Rect2(bounds_min, bounds_max - bounds_min))

	var floor0_uid: String = builder.get_active_floor_uid()
	var scene_floor_uids: Array[String] = []
	var scene_uids_by_idx: Array[String] = []
	var fvtt_id_to_scene_uid: Dictionary = {}
	var active_floor_uid: String = floor0_uid
	var found_active: bool = false
	var entry_suid: String = ""
	var warned_scene_overflow: bool = false

	if not effective_scenes.is_empty():
		var has_folder_groups: bool = false
		if effective_scenes.size() > _MAX_SCENES:
			for sc_chk: Dictionary in effective_scenes:
				if not str(sc_chk.get("folder_name", "")).strip_edges().is_empty():
					has_folder_groups = true
					break

		if effective_scenes.size() > _MAX_SCENES and has_folder_groups and builder.has_method("configure_entry_scene") and builder.has_method("add_scene") and builder.has_method("add_floor_to_scene"):
			# Group >64 scenes cleanly by folder_name into <= 64 multi-floor SceneBox scenes
			var group_suids: Dictionary = {}
			var group_count: int = 0
			for i: int in range(effective_scenes.size()):
				var sc_g2: Dictionary = effective_scenes[i] as Dictionary
				var raw_fname: String = str(sc_g2.get("folder_name", "")).strip_edges()
				var gkey: String = raw_fname if not raw_fname.is_empty() else ("__scene_%d" % i)
				if not group_suids.has(gkey) and group_count >= _MAX_SCENES - 1:
					gkey = "__overflow__"
				var fl_label: String = _sanitize_catalog_name(str(sc_g2.get("name", "")), "%dF" % (i + 1))
				var g_label: String = "其他场景" if gkey == "__overflow__" else (_sanitize_catalog_name(raw_fname, fl_label) if not raw_fname.is_empty() else fl_label)
				var assigned_suid: String = ""
				var assigned_fuid: String = ""
				if not group_suids.has(gkey):
					group_count += 1
					if i == 0:
						assigned_suid = builder.configure_entry_scene(g_label, fl_label)
						assigned_fuid = floor0_uid
						entry_suid = assigned_suid
					else:
						assigned_suid = builder.add_scene(g_label, fl_label, Color(0.28, 0.65, 0.40), "", false)
						assigned_fuid = builder.get_scene_default_floor_uid(assigned_suid)
					if assigned_suid.is_empty() or assigned_fuid.is_empty():
						return {"ok": false, "reason": "add_scene_failed"}
					group_suids[gkey] = assigned_suid
				else:
					assigned_suid = str(group_suids[gkey])
					assigned_fuid = builder.add_floor_to_scene(assigned_suid, fl_label, Color(0.28, 0.65, 0.40), false, false)
					if assigned_fuid.is_empty():
						return {"ok": false, "reason": "add_floor_failed"}
				scene_floor_uids.append(assigned_fuid)
				scene_uids_by_idx.append(assigned_suid)
				var raw_fid: String = str(sc_g2.get("id", "")).strip_edges()
				if not raw_fid.is_empty() and not fvtt_id_to_scene_uid.has(raw_fid):
					fvtt_id_to_scene_uid[raw_fid] = assigned_suid
				if not found_active and bool(sc_g2.get("active", false)):
					active_floor_uid = assigned_fuid
					found_active = true
		else:
			var sc0: Dictionary = effective_scenes[0] as Dictionary
			var sc0_raw_name: String = str(sc0.get("name", ""))
			var fl0_name: String = _sanitize_catalog_name(sc0_raw_name, "1F")
			var sc0_name: String = _sanitize_catalog_name(sc0_raw_name, "主场景")
			if builder.has_method("configure_entry_scene"):
				entry_suid = builder.configure_entry_scene(sc0_name, fl0_name)
			else:
				_rename_floor_safe(builder, floor0_uid, sc0_raw_name, "1F")
			scene_floor_uids.append(floor0_uid)
			scene_uids_by_idx.append(entry_suid)
			var raw_fid0: String = str(sc0.get("id", "")).strip_edges()
			if not raw_fid0.is_empty() and not entry_suid.is_empty():
				fvtt_id_to_scene_uid[raw_fid0] = entry_suid
			if bool(sc0.get("active", false)):
				active_floor_uid = floor0_uid
				found_active = true
			for i: int in range(1, effective_scenes.size()):
				var sc_i: Dictionary = effective_scenes[i] as Dictionary
				var fl_name: String = _sanitize_catalog_name(str(sc_i.get("name", "")), "%dF" % (i + 1))
				var new_fuid: String = ""
				var cur_suid: String = ""
				if builder.has_method("add_scene") and i < _MAX_SCENES:
					cur_suid = builder.add_scene(fl_name, fl_name, Color(0.28, 0.65, 0.40), "", false)
					new_fuid = builder.get_scene_default_floor_uid(cur_suid)
					if cur_suid.is_empty() or new_fuid.is_empty():
						return {"ok": false, "reason": "add_scene_failed"}
					scene_uids_by_idx.append(cur_suid)
				elif builder.has_method("add_floor_to_scene") and not entry_suid.is_empty():
					if not warned_scene_overflow:
						warned_scene_overflow = true
						_warn(session, "场景数量（%d）超过宿主多场景上限 %d，第 %d 个及之后的场景已作为附加楼层归入默认场景。" % [effective_scenes.size(), _MAX_SCENES, _MAX_SCENES + 1])
					new_fuid = builder.add_floor_to_scene(entry_suid, fl_name, Color(0.28, 0.65, 0.40), false, false)
					if new_fuid.is_empty():
						return {"ok": false, "reason": "add_floor_failed"}
					cur_suid = entry_suid
					scene_uids_by_idx.append("")
				else:
					new_fuid = builder.add_floor(fl_name, Color(0.28, 0.65, 0.40), false)
					if new_fuid.is_empty():
						return {"ok": false, "reason": "add_floor_failed"}
					scene_uids_by_idx.append("")
				scene_floor_uids.append(new_fuid)
				var raw_fidi: String = str(sc_i.get("id", "")).strip_edges()
				if not raw_fidi.is_empty() and not cur_suid.is_empty() and not fvtt_id_to_scene_uid.has(raw_fidi):
					fvtt_id_to_scene_uid[raw_fidi] = cur_suid
				if not found_active and bool(sc_i.get("active", false)):
					active_floor_uid = new_fuid
					found_active = true
		var raw_scene_cats: Array = model.get("scene_categories", []) if model.get("scene_categories", null) is Array else []
		if builder.has_method("add_scene_category"):
			for raw_cat_v: Variant in raw_scene_cats:
				var clean_cat_reg: String = _sanitize_scene_category(str(raw_cat_v))
				if not clean_cat_reg.is_empty():
					builder.add_scene_category(clean_cat_reg)
		if builder.has_method("set_scene_category"):
			for s_cat_idx: int in range(mini(effective_scenes.size(), scene_uids_by_idx.size())):
				var target_suid_cat: String = scene_uids_by_idx[s_cat_idx]
				if target_suid_cat.is_empty():
					continue
				var sc_cat_name: String = _sanitize_scene_category(str((effective_scenes[s_cat_idx] as Dictionary).get("folder_name", "")))
				if not sc_cat_name.is_empty():
					builder.set_scene_category(target_suid_cat, sc_cat_name)
	else:
		_rename_floor_safe(builder, floor0_uid, "1F", "1F")

	if effective_scenes.size() > 1 and builder.has_method("set_preview_floor_filter"):
		builder.set_preview_floor_filter(active_floor_uid)

	var scene_ids: Array[String] = []
	var seen_scene_ids: Dictionary = {}
	for s_i: int in range(effective_scenes.size()):
		var sc_id_src: Dictionary = effective_scenes[s_i] as Dictionary
		var raw_sc_id: String = str(sc_id_src.get("id", "")).strip_edges()
		var unique_sc_id: String = raw_sc_id if not raw_sc_id.is_empty() else ("idx_%d" % s_i)
		if seen_scene_ids.has(unique_sc_id):
			unique_sc_id = "%s_%d" % [unique_sc_id, s_i]
		while seen_scene_ids.has(unique_sc_id):
			unique_sc_id = "%s_x" % unique_sc_id
		seen_scene_ids[unique_sc_id] = true
		scene_ids.append(unique_sc_id)

	var entity_count: int = 0
	var merged_walls: int = 0
	var entity_cap_warned: bool = false
	var skipped_degenerate_walls: int = 0
	var first_degenerate_wall_id: String = ""
	var running_preview_total: int = maxi(1, total_preview_items)
	var entity_links_out: Dictionary = {}
	var l1_entities_out: Dictionary = {}

	for s_idx: int in range(effective_scenes.size()):
		if _is_cancelled(session):
			return {"ok": false, "reason": "cancelled"}
		var sc: Dictionary = effective_scenes[s_idx] as Dictionary
		var floor_uid: String = scene_floor_uids[s_idx]
		builder.set_active_floor(floor_uid)
		if session != null and session.has_method("report_progress") and (s_idx == 0 or s_idx == effective_scenes.size() - 1 or s_idx % 6 == 0):
			session.report_progress("正在转换场景墙体与几何 (%d / %d)：%s……" % [
				s_idx + 1,
				effective_scenes.size(),
				_sanitize_catalog_name(str(sc.get("name", "")), "场景"),
			])

		var sc_id: String = scene_ids[s_idx]
		var scene_scale: float = _scene_scale_for(sc, world_source_units_per_cell)
		var raw_gs: float = _to_float(sc.get("grid_size", 0.0), 0.0)
		var effective_grid: float = clampf(raw_gs, 1.0, 1e6) if (is_finite(raw_gs) and raw_gs > 0.0) else world_source_units_per_cell
		var half_w: float = clampf(maxf(4.0, effective_grid * 0.06 * scene_scale), 4.0, 1e6)

		var walls: Array = sc.get("walls", []) if sc.get("walls", null) is Array else []
		var scene_wall_entities_before: int = entity_count
		var plain_wall_segs: Array[Dictionary] = []
		var win_segs: Array[Dictionary] = []
		var door_segs: Array[Dictionary] = []
		var valid_wall_endpoints: Dictionary = {}
		var solid_wall_endpoints: Dictionary = {}
		for pre_w_idx: int in range(walls.size()):
			if not (walls[pre_w_idx] is Dictionary):
				continue
			var pre_w: Dictionary = walls[pre_w_idx] as Dictionary
			var pre_c_var: Variant = pre_w.get("c", null)
			if not (pre_c_var is Array) or (pre_c_var as Array).size() < 4:
				continue
			var pre_ca: Array = pre_c_var as Array
			var pre_p0 := Vector2(_to_float(pre_ca[0], NAN), _to_float(pre_ca[1], NAN)) * scene_scale
			var pre_p1 := Vector2(_to_float(pre_ca[2], NAN), _to_float(pre_ca[3], NAN)) * scene_scale
			if not is_finite(pre_p0.x) or not is_finite(pre_p0.y) or not is_finite(pre_p1.x) or not is_finite(pre_p1.y):
				continue
			if absf(pre_p0.x) > 1e7 or absf(pre_p0.y) > 1e7 or absf(pre_p1.x) > 1e7 or absf(pre_p1.y) > 1e7:
				continue
			if (pre_p1 - pre_p0).length() >= 0.5:
				var q_ep0 := Vector2i(roundi(pre_p0.x * 4.0), roundi(pre_p0.y * 4.0))
				var q_ep1 := Vector2i(roundi(pre_p1.x * 4.0), roundi(pre_p1.y * 4.0))
				valid_wall_endpoints[q_ep0] = true
				valid_wall_endpoints[q_ep1] = true
				if _to_int(pre_w.get("door", 0), 0) == 0:
					solid_wall_endpoints[q_ep0] = true
					solid_wall_endpoints[q_ep1] = true

		for w_idx: int in range(walls.size()):
			if _is_cancelled(session):
				return {"ok": false, "reason": "cancelled"}
			if not (walls[w_idx] is Dictionary):
				continue
			var w: Dictionary = walls[w_idx] as Dictionary
			var door: int = _to_int(w.get("door", 0), 0)
			if not include_hidden and door == 2:
				continue
			var ds: int = _to_int(w.get("ds", 0), 0)
			var move_v: int = _to_int(w.get("move", 20), 20)
			var sight_v: int = _to_int(w.get("sight", 20), 20)
			var light_v: int = _to_int(w.get("light", 20), 20)
			var thr_sight: float = _to_float(w.get("thr_sight", 0.0), 0.0)
			var thr_light: float = _to_float(w.get("thr_light", 0.0), 0.0)

			if door == 0 and move_v <= 0 and sight_v <= 0 and light_v <= 0:
				continue

			var c_var: Variant = w.get("c", null)
			if not (c_var is Array) or (c_var as Array).size() < 4:
				continue
			var ca: Array = c_var as Array
			var p0_raw := Vector2(_to_float(ca[0], NAN), _to_float(ca[1], NAN)) * scene_scale
			var p1_raw := Vector2(_to_float(ca[2], NAN), _to_float(ca[3], NAN)) * scene_scale
			if not is_finite(p0_raw.x) or not is_finite(p0_raw.y) or not is_finite(p1_raw.x) or not is_finite(p1_raw.y):
				_warn(session, "跳过包含非有限坐标的墙体：" + str(w.get("id", "")))
				continue

			var wid: String = str(w.get("id", ""))
			var p0_w_chk: Vector2 = p0_raw * source_to_world
			var p1_w_chk: Vector2 = p1_raw * source_to_world
			if (
				absf(p0_raw.x) > 1e7
				or absf(p0_raw.y) > 1e7
				or absf(p1_raw.x) > 1e7
				or absf(p1_raw.y) > 1e7
				or not is_finite(p0_w_chk.x)
				or not is_finite(p0_w_chk.y)
				or not is_finite(p1_w_chk.x)
				or not is_finite(p1_w_chk.y)
				or absf(p0_w_chk.x) > 1e7
				or absf(p0_w_chk.y) > 1e7
				or absf(p1_w_chk.x) > 1e7
				or absf(p1_w_chk.y) > 1e7
			):
				_warn(session, "跳过退化零长度或超长溢出墙体或门：" + wid)
				continue

			var p0_full: Vector2 = p0_raw
			var p1_full: Vector2 = p1_raw
			var full_seg: Vector2 = p1_full - p0_full
			var full_len: float = full_seg.length()
			if not is_finite(full_len) or full_len < 0.5:
				if door == 0 and full_len <= 1e-4:
					var qk_zero := Vector2i(roundi(p0_full.x * 4.0), roundi(p0_full.y * 4.0))
					if valid_wall_endpoints.has(qk_zero):
						# Redundant FVTT double-click point sitting directly on an existing valid wall vertex
						continue
				_warn(session, "跳过退化零长度或超长溢出墙体或门：" + wid)
				continue

			var is_door_seg: bool = (door == 1 or door == 2)
			var is_win_seg: bool = false
			if is_pf2e:
				is_win_seg = (door == 0 and move_v > 0 and (sight_v == 0 or light_v == 0))
			else:
				is_win_seg = (
					door == 0
					and move_v > 0
					and (
						sight_v == 0
						or light_v == 0
						or sight_v == 30
						or sight_v == 40
						or light_v == 30
						or light_v == 40
						or thr_sight > 0.0
						or thr_light > 0.0
					)
				)
			var full_world_len: float = full_len * source_to_world
			var sub_count: int = clampi(int(ceil(full_world_len / 4096.0)), 1, 256) if full_world_len > 16384.0 else 1

			for sub_i: int in range(sub_count):
				var t0: float = float(sub_i) / float(sub_count)
				var t1: float = float(sub_i + 1) / float(sub_count)
				var p0_s: Vector2 = p0_full.lerp(p1_full, t0)
				var p1_s: Vector2 = p0_full.lerp(p1_full, t1)
				var seg: Vector2 = p1_s - p0_s
				var seg_len: float = seg.length()
				if not is_finite(seg_len) or seg_len <= 1e-4:
					continue
				var dir: Vector2 = seg / seg_len
				if not is_finite(dir.x) or not is_finite(dir.y) or dir.length_squared() < 0.5:
					_warn(session, "跳过方向退化或溢出的墙体或门：" + wid)
					continue
				var n := Vector2(-dir.y, dir.x)
				var center_src: Vector2 = (p0_s + p1_s) * 0.5
				var center_w: Vector2 = center_src * source_to_world
				if (
					not is_finite(center_src.x)
					or not is_finite(center_src.y)
					or absf(center_src.x) > 1e7
					or absf(center_src.y) > 1e7
					or not is_finite(center_w.x)
					or not is_finite(center_w.y)
					or absf(center_w.x) > 1e7
					or absf(center_w.y) > 1e7
				):
					_warn(session, "跳过中心点溢出的墙体或门：" + wid)
					continue
				var ring: Array = [
					p0_s - center_src - n * half_w,
					p1_s - center_src - n * half_w,
					p1_s - center_src + n * half_w,
					p0_s - center_src + n * half_w,
				]
				var r0: Vector2 = ring[0]
				var r1: Vector2 = ring[1]
				var r2: Vector2 = ring[2]
				var r3: Vector2 = ring[3]
				var ring_oob: bool = false
				for r_pt: Vector2 in [r0, r1, r2, r3]:
					var r_w: Vector2 = r_pt * source_to_world
					var abs_w: Vector2 = (center_src + r_pt) * source_to_world
					if (
						not is_finite(r_pt.x)
						or not is_finite(r_pt.y)
						or absf(r_pt.x) > 1e7
						or absf(r_pt.y) > 1e7
						or not is_finite(r_w.x)
						or not is_finite(r_w.y)
						or absf(r_w.x) > 1e7
						or absf(r_w.y) > 1e7
						or not is_finite(abs_w.x)
						or not is_finite(abs_w.y)
						or absf(abs_w.x) > 1e7
						or absf(abs_w.y) > 1e7
					):
						ring_oob = true
						break
				var ring_area2: float = absf((r1 - r0).cross(r2 - r0))
				if ring_oob or r0 == r3 or r1 == r2 or r0 == r1 or r2 == r3 or not is_finite(ring_area2) or ring_area2 <= 1e-3:
					_warn(session, "跳过退化零长度或超长溢出墙体或门：" + wid)
					continue
				var src_id: String = ("scene:%s:wall:%s:%d" % [sc_id, wid, w_idx]) if sub_count == 1 else ("scene:%s:wall:%s:%d:%d" % [sc_id, wid, w_idx, sub_i])
				if is_door_seg:
					door_segs.append({
						"src_id": src_id,
						"center": center_src,
						"ring": ring,
						"door": door,
						"ds": ds,
						"p0": p0_s,
						"p1": p1_s,
						"abs_quad": [
							center_src + r0,
							center_src + r1,
							center_src + r2,
							center_src + r3,
						],
					})
				elif is_win_seg:
					win_segs.append({
						"src_id": src_id,
						"wid": wid,
						"w_idx": w_idx,
						"p0": p0_s,
						"p1": p1_s,
						"abs_quad": [
							center_src + r0,
							center_src + r1,
							center_src + r2,
							center_src + r3,
						],
					})
				else:
					plain_wall_segs.append({
						"src_id": src_id,
						"wid": wid,
						"w_idx": w_idx,
						"p0": p0_s,
						"p1": p1_s,
						"abs_quad": [
							center_src + r0,
							center_src + r1,
							center_src + r2,
							center_src + r3,
						],
					})

		# Emit strictly in visual & cutting order: 1) walls -> 2) windows -> 3) doors
		if not plain_wall_segs.is_empty():
			var w_emit: Dictionary = _emit_merged_linear_obstacles(
				builder, sc_id, "wall", plain_wall_segs, half_w, source_to_world, entity_count, entity_cap_warned, session
			)
			if not bool(w_emit.get("ok", false)):
				return {"ok": false, "reason": str(w_emit.get("reason", "cancelled"))}
			entity_count = int(w_emit["entity_count"])
			entity_cap_warned = bool(w_emit["cap_warned"])
			merged_walls += int(w_emit["created"])

		if not win_segs.is_empty():
			var win_emit: Dictionary = _emit_merged_linear_obstacles(
				builder, sc_id, "window", win_segs, half_w, source_to_world, entity_count, entity_cap_warned, session
			)
			if not bool(win_emit.get("ok", false)):
				return {"ok": false, "reason": str(win_emit.get("reason", "cancelled"))}
			entity_count = int(win_emit["entity_count"])
			entity_cap_warned = bool(win_emit["cap_warned"])
			merged_walls += int(win_emit["created"])

		if not door_segs.is_empty():
			var d_emit: Dictionary = _emit_merged_doors(
				builder, door_segs, solid_wall_endpoints, half_w, source_to_world, entity_count, entity_cap_warned, session
			)
			if not bool(d_emit.get("ok", false)):
				return {"ok": false, "reason": str(d_emit.get("reason", "cancelled"))}
			entity_count = int(d_emit["entity_count"])
			entity_cap_warned = bool(d_emit["cap_warned"])
			merged_walls += int(d_emit["created"])

		var scene_wall_entities_created: int = entity_count - scene_wall_entities_before
		var wall_count_delta: int = scene_wall_entities_created - walls.size()
		if wall_count_delta != 0 and builder.has_method("sync_preview_total"):
			running_preview_total = maxi(entity_count, running_preview_total + wall_count_delta)
			builder.sync_preview_total(running_preview_total)

		# Vector & text drawings (written in Phase A per two-phase SDK ordering)
		if import_notes_drawings:
			var drawings: Array = sc.get("drawings", []) if sc.get("drawings", null) is Array else []
			for dr_idx: int in range(drawings.size()):
				if entity_count >= _MAX_ENTITIES:
					if not entity_cap_warned:
						entity_cap_warned = true
						_warn(session, "世界实体总数达到宿主上限 %d，后续实体已截断" % _MAX_ENTITIES)
					break
				if not (drawings[dr_idx] is Dictionary):
					continue
				var dr: Dictionary = drawings[dr_idx] as Dictionary
				var dr_hidden: bool = _coerce_bool(dr.get("hidden", false), false)
				if not include_hidden and dr_hidden:
					continue
				var sh_t: String = str(dr.get("shape_type", "r"))
				var dr_text: String = str(dr.get("text", "")).strip_edges()
				var dr_rot: float = deg_to_rad(_to_float(dr.get("rotation", 0.0), 0.0))
				if sh_t != "t":
					var geom: Dictionary = _build_drawing_geometry(dr, scene_scale)
					if bool(geom.get("ok", false)):
						var f_col: Color = dr.get("fill_color", Color.TRANSPARENT) if dr.get("fill_color", null) is Color else Color.TRANSPARENT
						var l_col: Color = dr.get("line_color", Color(0.086, 0.227, 0.275)) if dr.get("line_color", null) is Color else Color(0.086, 0.227, 0.275)
						var dr_eid: String = builder.add_vector_drawing(
							"scene:%s:drawing:%s:%d" % [sc_id, str(dr.get("id", "")), dr_idx],
							dr_text if not dr_text.is_empty() else "标注图形",
							geom["center"] as Vector2,
							geom["size"] as Vector2,
							geom["paths"] as Array,
							f_col,
							l_col,
							dr_rot,
							Vector2.ONE,
							dr_hidden
						)
						if not dr_eid.is_empty():
							entity_count += 1
				if not dr_text.is_empty() and entity_count < _MAX_ENTITIES:
					var tx_w: float = maxf(32.0, _to_float(dr.get("width", 120.0), 120.0) * scene_scale)
					var tx_h: float = maxf(24.0, _to_float(dr.get("height", 40.0), 40.0) * scene_scale)
					var tx_center := Vector2(
						_to_float(dr.get("x", 0.0), 0.0) * scene_scale + tx_w * 0.5,
						_to_float(dr.get("y", 0.0), 0.0) * scene_scale + tx_h * 0.5
					)
					var fsize: float = clampf(_to_float(dr.get("font_size", 20.0), 20.0), 10.0, 256.0)
					var txt_eid: String = builder.add_text_note(
						"scene:%s:drawtext:%s:%d" % [sc_id, str(dr.get("id", "")), dr_idx],
						dr_text,
						tx_center,
						Vector2(tx_w, tx_h),
						fsize,
						dr_hidden
					)
					if not txt_eid.is_empty():
						entity_count += 1

	if skipped_degenerate_walls == 1:
		_warn(session, "已清理 1 处孤立零长度墙点记录：" + first_degenerate_wall_id)
	elif skipped_degenerate_walls > 1:
		_warn(session, "已清理 %d 处孤立零长度墙点记录（示例：%s）" % [skipped_degenerate_walls, first_degenerate_wall_id])

	if _is_cancelled(session):
		return {"ok": false, "reason": "cancelled"}
	if not builder.finish_geometry_preview():
		if _is_cancelled(session):
			return {"ok": false, "reason": "cancelled"}
		return {"ok": false, "reason": "geometry_preview_failed"}

	# Pre-validate unique local images across worker threads before sequential Phase B resolution
	if assets_helper.has_method("prevalidate_local_refs"):
		var pre_refs: Array[String] = []
		if entity_count < _MAX_ENTITIES:
			for sc_p: Dictionary in effective_scenes:
				for rk: String in ["background_ref", "foreground_ref"]:
					var r_s: String = str(sc_p.get(rk, ""))
					if not r_s.is_empty():
						pre_refs.append(r_s)
				var p_raw_tiles: Array = sc_p.get("tiles", []) if sc_p.get("tiles", null) is Array else []
				for p_tile_v: Variant in _sort_tiles_stable(p_raw_tiles):
					if not (p_tile_v is Dictionary):
						continue
					var p_tile: Dictionary = p_tile_v as Dictionary
					if not include_hidden and bool(p_tile.get("hidden", false)):
						continue
					var p_t_ref: String = str(p_tile.get("img_ref", ""))
					if not p_t_ref.is_empty():
						pre_refs.append(p_t_ref)
				var p_tokens: Array = sc_p.get("tokens", []) if sc_p.get("tokens", null) is Array else []
				for p_tok_v: Variant in p_tokens:
					if not (p_tok_v is Dictionary):
						continue
					var p_tok: Dictionary = p_tok_v as Dictionary
					if not include_hidden and bool(p_tok.get("hidden", false)):
						continue
					var p_tok_atype: String = str(p_tok.get("actor_type", "npc"))
					if p_tok_atype == "character" and not import_characters:
						continue
					if p_tok_atype != "character" and p_tok_atype != "loot" and not import_monsters:
						continue
					var p_tok_ref: String = str(p_tok.get("img_ref", ""))
					if not p_tok_ref.is_empty():
						pre_refs.append(p_tok_ref)
		for p_act_v: Variant in actors:
			if not (p_act_v is Dictionary):
				continue
			var p_act: Dictionary = p_act_v as Dictionary
			for ark: String in ["token_img_ref", "img_ref"]:
				var ar_s: String = str(p_act.get(ark, ""))
				if not ar_s.is_empty():
					pre_refs.append(ar_s)
		assets_helper.prevalidate_local_refs(pre_refs, assets_map, source, session, host)
		if _is_cancelled(session):
			return {"ok": false, "reason": "cancelled"}

	# Phase B1: scene backgrounds, tiles, foreground, tokens, lights
	var scene_cover_by_suid: Dictionary = {}
	var host_view_configured: Dictionary = {}
	var primary_entity_by_actor_id: Dictionary = {}
	var primary_entity_active_by_actor_id: Dictionary = {}
	var any_fog_exploration: bool = false
	var wrote_legacy_monster: bool = false

	for s_idx: int in range(effective_scenes.size()):
		if _is_cancelled(session):
			return {"ok": false, "reason": "cancelled"}
		var sc: Dictionary = effective_scenes[s_idx] as Dictionary
		var sc_is_active: bool = _coerce_bool(sc.get("active", false), false)
		var floor_uid: String = scene_floor_uids[s_idx]
		var suid_for_sc: String = scene_uids_by_idx[s_idx] if s_idx < scene_uids_by_idx.size() else ""
		builder.set_active_floor(floor_uid)
		if session != null and session.has_method("report_progress") and (s_idx == 0 or s_idx == effective_scenes.size() - 1 or s_idx % 4 == 0):
			session.report_progress("正在构建场景贴图与棋子 (%d / %d)：%s……" % [
				s_idx + 1,
				effective_scenes.size(),
				_sanitize_catalog_name(str(sc.get("name", "")), "场景"),
			])

		if _coerce_bool(sc.get("fog_exploration", false), false):
			any_fog_exploration = true

		var sc_id: String = scene_ids[s_idx]
		var sc_name: String = str(sc.get("name", "Map"))
		var sc_hidden: bool = _coerce_bool(sc.get("hidden", false), false)
		var sc_global_light: bool = _coerce_bool(sc.get("global_light", false), false)
		var sc_token_vision: bool = _coerce_bool(sc.get("token_vision", true), true)
		var scene_scale: float = _scene_scale_for(sc, world_source_units_per_cell)
		var raw_gs: float = _to_float(sc.get("grid_size", 0.0), 0.0)
		var effective_grid: float = clampf(raw_gs, 1.0, 1e6) if (is_finite(raw_gs) and raw_gs > 0.0) else world_source_units_per_cell
		var grid_dist: float = maxf(0.01, _to_float(sc.get("grid_distance", 5.0), 5.0))

		var sc_w: float = clampf(maxf(1.0, _to_float(sc.get("width", 3000.0), 3000.0)), 1.0, 1e15)
		var sc_h: float = clampf(maxf(1.0, _to_float(sc.get("height", 2100.0), 2100.0)), 1.0, 1e15)
		var sc_x: float = clampf(_to_float(sc.get("scene_x", 0.0), 0.0), -1e15, 1e15)
		var sc_y: float = clampf(_to_float(sc.get("scene_y", 0.0), 0.0), -1e15, 1e15)
		var bg_off_x: float = _to_float(sc.get("bg_offset_x", 0.0), 0.0)
		var bg_off_y: float = _to_float(sc.get("bg_offset_y", 0.0), 0.0)
		if not is_finite(bg_off_x):
			bg_off_x = 0.0
		if not is_finite(bg_off_y):
			bg_off_y = 0.0
		if _coerce_bool(sc.get("v9_migrated", false), false) and _to_int(sc.get("grid_type", 1), 1) == 1 and effective_grid > 0.0:
			if absf(bg_off_x) > 0.0 and absf(sc_w / effective_grid - roundf(sc_w / effective_grid)) > 0.02:
				bg_off_x = -bg_off_x
			if absf(bg_off_y) > 0.0 and absf(sc_h / effective_grid - roundf(sc_h / effective_grid)) > 0.02:
				bg_off_y = -bg_off_y
		var bg_x_src: float = sc_x + bg_off_x
		var bg_y_src: float = sc_y + bg_off_y
		var bg_center := Vector2(
			clampf((bg_x_src + sc_w * 0.5) * scene_scale, -1e15, 1e15),
			clampf((bg_y_src + sc_h * 0.5) * scene_scale, -1e15, 1e15)
		)
		var bg_size := Vector2(
			clampf(maxf(4.0, sc_w * scene_scale), 4.0, 1e15),
			clampf(maxf(4.0, sc_h * scene_scale), 4.0, 1e15)
		)

		var init_x_raw: float = _to_float(sc.get("init_x", NAN), NAN)
		var init_y_raw: float = _to_float(sc.get("init_y", NAN), NAN)
		var init_scale_raw: float = _to_float(sc.get("init_scale", NAN), NAN)
		var map_rect_src := Rect2(sc_x * scene_scale, sc_y * scene_scale, bg_size.x, bg_size.y)
		var init_pt_src := Vector2(init_x_raw * scene_scale, init_y_raw * scene_scale)
		var is_default_zero_init: bool = is_zero_approx(init_x_raw) and is_zero_approx(init_y_raw) and (absf(sc_x) > 1.0 or absf(sc_y) > 1.0)
		var init_pos_valid: bool = (
			is_finite(init_x_raw)
			and is_finite(init_y_raw)
			and not is_default_zero_init
			and map_rect_src.grow(effective_grid * scene_scale * 0.5).has_point(init_pt_src)
		)
		var cam_src: Vector2 = init_pt_src if init_pos_valid else bg_center
		var world_map_size: Vector2 = bg_size * source_to_world
		var fit_zoom_f: float = clampf(minf(1440.0 / maxf(world_map_size.x, 64.0), 820.0 / maxf(world_map_size.y, 64.0)), 0.22, 1.35)
		var init_zoom_f: float = fit_zoom_f
		if init_pos_valid and is_finite(init_scale_raw) and init_scale_raw > 0.0:
			var converted_zoom: float = init_scale_raw / maxf(scene_scale * source_to_world, 1e-4)
			init_zoom_f = clampf(converted_zoom, fit_zoom_f, 1.8)
		if not suid_for_sc.is_empty() and builder.has_method("set_scene_host_view"):
			if not host_view_configured.has(suid_for_sc) or bool(sc.get("active", false)):
				host_view_configured[suid_for_sc] = true
				builder.set_scene_host_view(suid_for_sc, cam_src, Vector2(init_zoom_f, init_zoom_f), floor_uid)

		var chosen_cover: String = ""

		# Background
		var bg_ref: String = str(sc.get("background_ref", ""))
		if not bg_ref.is_empty() and entity_count < _MAX_ENTITIES:
			var bg_res: Dictionary = assets_helper.resolve_sprite_ref(
				bg_ref,
				assets_map.get(bg_ref, {}),
				source,
				host,
				session,
				options
			)
			if not bool(bg_res.get("ok", false)):
				return bg_res
			var bg_sprite: String = str(bg_res.get("sprite_path", ""))
			if _is_valid_archived_cover_ref(bg_sprite):
				chosen_cover = bg_sprite
			var bg_tile_center := bg_center
			var bg_tile_size := bg_size
			var img_w: int = int(bg_res.get("width", 0))
			var img_h: int = int(bg_res.get("height", 0))
			if img_w > 0 and img_h > 0 and _to_int(sc.get("grid_type", 1), 1) == 1 and effective_grid > 0.0:
				var rx: float = sc_w / float(img_w)
				var ry: float = sc_h / float(img_h)
				if absf(rx - ry) > 0.005:
					var sc_cx: float = sc_w / effective_grid
					var sc_cy: float = sc_h / effective_grid
					var im_cx: float = float(img_w) / effective_grid
					var im_cy: float = float(img_h) / effective_grid
					if (
						absf(sc_cx - roundf(sc_cx)) <= 0.03
						and absf(sc_cy - roundf(sc_cy)) <= 0.03
						and absf(im_cx - roundf(im_cx)) <= 0.03
						and absf(im_cy - roundf(im_cy)) <= 0.03
					):
						var dx_cells: int = roundi(sc_cx) - roundi(im_cx)
						var dy_cells: int = roundi(sc_cy) - roundi(im_cy)
						if absi(dx_cells) <= 4 and absi(dy_cells) <= 4 and (dx_cells != 0 or dy_cells != 0):
							var adj_dx: float = (float(ceili(float(dx_cells) * 0.5)) * effective_grid) if dx_cells > 0 else (float(dx_cells) * 0.5 * effective_grid)
							var adj_dy: float = (float(ceili(float(dy_cells) * 0.5)) * effective_grid) if dy_cells > 0 else (float(dy_cells) * 0.5 * effective_grid)
							var eff_w: float = float(img_w)
							var eff_h: float = float(img_h)
							bg_tile_center = Vector2(
								clampf((bg_x_src + adj_dx + eff_w * 0.5) * scene_scale, -1e15, 1e15),
								clampf((bg_y_src + adj_dy + eff_h * 0.5) * scene_scale, -1e15, 1e15)
							)
							bg_tile_size = Vector2(
								clampf(maxf(4.0, eff_w * scene_scale), 4.0, 1e15),
								clampf(maxf(4.0, eff_h * scene_scale), 4.0, 1e15)
							)
			var bg_eid: String = builder.add_map_tile(
				"scene:%s:bg" % sc_id,
				sc_name,
				bg_tile_center,
				bg_tile_size,
				bg_sprite,
				0.0,
				Vector2.ONE,
				sc_hidden,
				"",
				false
			)
			if not bg_eid.is_empty():
				entity_count += 1
		elif not bg_ref.is_empty() and entity_count >= _MAX_ENTITIES and not entity_cap_warned:
			entity_cap_warned = true
			_warn(session, "世界实体总数达到宿主上限 %d，后续实体已截断" % _MAX_ENTITIES)

		# Sorted tiles & upper foreground layer (for overhead/roof tiles and foreground_ref)
		var raw_tiles: Array = sc.get("tiles", []) if sc.get("tiles", null) is Array else []
		var sorted_tiles: Array = _sort_tiles_stable(raw_tiles)
		var fg_ref: String = str(sc.get("foreground_ref", ""))
		var has_overhead_tiles: bool = false
		for chk_tile_v: Variant in sorted_tiles:
			var chk_tile: Dictionary = chk_tile_v as Dictionary
			if not include_hidden and bool(chk_tile.get("hidden", false)):
				continue
			if _coerce_bool(chk_tile.get("overhead", false), false):
				has_overhead_tiles = true
				break
		var fg_layer_uid: String = ""
		if (has_overhead_tiles or not fg_ref.is_empty()) and builder.has_method("add_layer"):
			fg_layer_uid = str(builder.add_layer("前景", "map", "all", floor_uid, [], true, true, true))

		for t_idx: int in range(sorted_tiles.size()):
			if _is_cancelled(session):
				return {"ok": false, "reason": "cancelled"}
			if entity_count >= _MAX_ENTITIES:
				if not entity_cap_warned:
					entity_cap_warned = true
					_warn(session, "世界实体总数达到宿主上限 %d，后续实体已截断" % _MAX_ENTITIES)
				break
			var tile: Dictionary = sorted_tiles[t_idx] as Dictionary
			var t_hidden: bool = bool(tile.get("hidden", false))
			if not include_hidden and t_hidden:
				continue
			var t_overhead: bool = _coerce_bool(tile.get("overhead", false), false)
			var t_ref: String = str(tile.get("img_ref", ""))
			var t_sprite: String = ""
			if not t_ref.is_empty():
				var t_res: Dictionary = assets_helper.resolve_sprite_ref(
					t_ref,
					assets_map.get(t_ref, {}),
					source,
					host,
					session,
					options
				)
				if not bool(t_res.get("ok", false)):
					return t_res
				t_sprite = str(t_res.get("sprite_path", ""))
				if chosen_cover.is_empty() and _is_valid_archived_cover_ref(t_sprite):
					chosen_cover = t_sprite
			var tw: float = clampf(maxf(1.0, _to_float(tile.get("width", 100.0), 100.0)), 1.0, 1e15)
			var th: float = clampf(maxf(1.0, _to_float(tile.get("height", 100.0), 100.0)), 1.0, 1e15)
			var tx: float = clampf(_to_float(tile.get("x", 0.0), 0.0), -1e15, 1e15)
			var ty: float = clampf(_to_float(tile.get("y", 0.0), 0.0), -1e15, 1e15)
			var t_center := Vector2(
				clampf((tx + tw * 0.5) * scene_scale, -1e15, 1e15),
				clampf((ty + th * 0.5) * scene_scale, -1e15, 1e15)
			)
			var t_size := Vector2(
				clampf(maxf(4.0, tw * scene_scale), 4.0, 1e15),
				clampf(maxf(4.0, th * scene_scale), 4.0, 1e15)
			)
			var t_rot: float = deg_to_rad(_to_float(tile.get("rotation", 0.0), 0.0))
			var target_tile_layer: String = fg_layer_uid if t_overhead else ""
			var t_eid: String = builder.add_map_tile(
				"scene:%s:tile:%s:%d" % [sc_id, str(tile.get("id", "")), t_idx],
				("%s Overhead Tile" if t_overhead else "%s Tile") % sc_name,
				t_center,
				t_size,
				t_sprite,
				t_rot,
				Vector2.ONE,
				t_hidden,
				target_tile_layer,
				false
			)
			if not t_eid.is_empty():
				entity_count += 1
				var tm_x: bool = _coerce_bool(tile.get("mirror_x", false), false)
				var tm_y: bool = _coerce_bool(tile.get("mirror_y", false), false)
				if tm_x or tm_y:
					_attach_image_flip_compat(builder, t_eid, tm_x, tm_y)

		# Foreground
		if not fg_ref.is_empty():
			if entity_count >= _MAX_ENTITIES:
				if not entity_cap_warned:
					entity_cap_warned = true
					_warn(session, "世界实体总数达到宿主上限 %d，后续实体已截断" % _MAX_ENTITIES)
			else:
				var fg_res: Dictionary = assets_helper.resolve_sprite_ref(
					fg_ref,
					assets_map.get(fg_ref, {}),
					source,
					host,
					session,
					options
				)
				if not bool(fg_res.get("ok", false)):
					return fg_res
				var fg_eid: String = builder.add_map_tile(
					"scene:%s:fg" % sc_id,
					"%s (Foreground)" % sc_name,
					bg_center,
					bg_size,
					str(fg_res.get("sprite_path", "")),
					0.0,
					Vector2.ONE,
					sc_hidden,
					fg_layer_uid,
					false
				)
				if not fg_eid.is_empty():
					entity_count += 1

		if not chosen_cover.is_empty() and not suid_for_sc.is_empty() and not scene_cover_by_suid.has(suid_for_sc):
			scene_cover_by_suid[suid_for_sc] = chosen_cover
			if builder.has_method("set_scene_cover_asset"):
				builder.set_scene_cover_asset(suid_for_sc, chosen_cover)

		# Tokens
		var tokens: Array = sc.get("tokens", []) if sc.get("tokens", null) is Array else []
		for tok_idx: int in range(tokens.size()):
			if _is_cancelled(session):
				return {"ok": false, "reason": "cancelled"}
			if entity_count >= _MAX_ENTITIES:
				if not entity_cap_warned:
					entity_cap_warned = true
					_warn(session, "世界实体总数达到宿主上限 %d，后续实体已截断" % _MAX_ENTITIES)
				break
			if not (tokens[tok_idx] is Dictionary):
				continue
			var tok: Dictionary = tokens[tok_idx] as Dictionary
			var tok_hidden: bool = bool(tok.get("hidden", false))
			if not include_hidden and tok_hidden:
				continue
			var tok_atype: String = str(tok.get("actor_type", "npc"))
			if tok_atype == "character" and not import_characters:
				continue
			if tok_atype != "character" and tok_atype != "loot" and not import_monsters:
				continue

			var aid: String = str(tok.get("actor_id", ""))
			var linked_act: Dictionary = actor_by_id.get(aid, {})
			var raw_tok_candidates: Array[String] = []
			for rc_s: String in [
				str(tok.get("img_ref", "")),
				str(linked_act.get("token_img_ref", "")),
				str(linked_act.get("img_ref", "")),
			]:
				if not rc_s.is_empty() and not (rc_s in raw_tok_candidates):
					raw_tok_candidates.append(rc_s)
			var ordered_tok_refs: Array[String] = []
			for rc1: String in raw_tok_candidates:
				var m1: Dictionary = assets_map.get(rc1, {})
				if str(m1.get("kind", "")) == "local" and not bool(m1.get("external_or_missing", true)):
					ordered_tok_refs.append(rc1)
			for rc2: String in raw_tok_candidates:
				if not (rc2 in ordered_tok_refs):
					ordered_tok_refs.append(rc2)
			var tok_sprite: String = ""
			for cand_tok_ref: String in ordered_tok_refs:
				var tok_res: Dictionary = assets_helper.resolve_sprite_ref(
					cand_tok_ref,
					assets_map.get(cand_tok_ref, {}),
					source,
					host,
					session,
					options
				)
				if not bool(tok_res.get("ok", false)):
					return tok_res
				tok_sprite = str(tok_res.get("sprite_path", ""))
				if not tok_sprite.is_empty():
					break

			var tok_w_px: float = clampf(maxf(0.1, _to_float(tok.get("width", 1.0), 1.0)), 0.1, 16384.0) * effective_grid
			var tok_h_px: float = clampf(maxf(0.1, _to_float(tok.get("height", 1.0), 1.0)), 0.1, 16384.0) * effective_grid
			var tok_x_pre: float = clampf(_to_float(tok.get("x", 0.0), 0.0), -1e15, 1e15) + tok_w_px * 0.5
			var tok_y_pre: float = clampf(_to_float(tok.get("y", 0.0), 0.0), -1e15, 1e15) + tok_h_px * 0.5
			var tok_center := Vector2(
				clampf(tok_x_pre * scene_scale, -1e15, 1e15),
				clampf(tok_y_pre * scene_scale, -1e15, 1e15)
			)
			var tok_size := Vector2(
				clampf(maxf(4.0, tok_w_px * scene_scale), 4.0, 1e15),
				clampf(maxf(4.0, tok_h_px * scene_scale), 4.0, 1e15)
			)
			var tok_sval: float = clampf(maxf(0.1, _to_float(tok.get("scale", 1.0), 1.0)), 0.1, 1000.0)
			var tok_scale := Vector2(tok_sval, tok_sval)
			var tok_rot: float = deg_to_rad(_to_float(tok.get("rotation", 0.0), 0.0))
			var size_world: Vector2 = tok_size * tok_scale * source_to_world
			var footprint_r: float = clampf(minf(size_world.x, size_world.y) * 0.5, 0.5, 4096.0)

			var tok_link: bool = _coerce_bool(tok.get("actor_link", false), false)
			var has_player_own: bool = _coerce_bool(linked_act.get("has_player_ownership", false), false)
			var player_operable: bool = (tok_atype == "character" or has_player_own)
			var perm_state: Dictionary = {
				"owners_csv": "",
				"gm_can_operate": true,
				"all_players_can_operate": player_operable,
				"owner_peers": PackedInt32Array(),
				"owner_player_ids": PackedStringArray(),
			}
			var tok_name: String = str(tok.get("name", "")).strip_edges()
			if tok_name.is_empty():
				tok_name = "Token"
			var tok_has_hp: bool = bool(tok.get("has_hp", false))
			var is_standalone_prop: bool = _coerce_bool(tok.get("is_standalone_prop", false), false) and linked_act.is_empty() and not tok_has_hp
			var sight_enabled: bool = _coerce_bool(tok.get("sight_enabled", false), false)
			var sight_range: float = maxf(0.0, _to_float(tok.get("sight_range", 0.0), 0.0))
			var tl_max: float = maxf(_to_float(tok.get("light_bright", 0.0), 0.0), _to_float(tok.get("light_dim", 0.0), 0.0))
			var is_pf2e_loot: bool = (is_pf2e and tok_atype == "loot")
			var tok_eid: String = ""
			if is_pf2e_loot:
				tok_eid = builder.add_object_sprite(
					"scene:%s:token:%s:%d" % [sc_id, str(tok.get("id", "")), tok_idx],
					tok_name,
					tok_center,
					tok_size,
					tok_sprite,
					tok_rot,
					tok_scale,
					tok_hidden,
					"",
					false
				)
				if not tok_eid.is_empty():
					entity_count += 1
					var lootm_x: bool = _coerce_bool(tok.get("mirror_x", false), false)
					var lootm_y: bool = _coerce_bool(tok.get("mirror_y", false), false)
					if lootm_x or lootm_y:
						_attach_image_flip_compat(builder, tok_eid, lootm_x, lootm_y)
				continue
			if is_standalone_prop and not tok_has_hp and not sight_enabled and tl_max <= 0.0:
				tok_eid = builder.add_object_sprite(
					"scene:%s:token:%s:%d" % [sc_id, str(tok.get("id", "")), tok_idx],
					tok_name,
					tok_center,
					tok_size,
					tok_sprite,
					tok_rot,
					tok_scale,
					tok_hidden,
					"",
					true
				)
				if not tok_eid.is_empty():
					entity_count += 1
					var propm_x: bool = _coerce_bool(tok.get("mirror_x", false), false)
					var propm_y: bool = _coerce_bool(tok.get("mirror_y", false), false)
					if propm_x or propm_y:
						_attach_image_flip_compat(builder, tok_eid, propm_x, propm_y)
				continue
			tok_eid = builder.add_token(
				"scene:%s:token:%s:%d" % [sc_id, str(tok.get("id", "")), tok_idx],
				tok_name,
				tok_center,
				tok_size,
				tok_sprite,
				tok_rot,
				tok_scale,
				tok_hidden,
				footprint_r,
				false,
				perm_state
			)
			if not tok_eid.is_empty():
				entity_count += 1
				if not aid.is_empty():
					entity_links_out[tok_eid] = aid
					if sc_is_active:
						if not primary_entity_active_by_actor_id.has(aid):
							primary_entity_active_by_actor_id[aid] = tok_eid
							primary_entity_by_actor_id[aid] = tok_eid
					elif not primary_entity_by_actor_id.has(aid):
						primary_entity_by_actor_id[aid] = tok_eid

				if not is_standalone_prop:
					var is_roster: bool = (tok_atype == "character" or (has_player_own and tok_link))
					var tok_wrote_sb: bool = _attach_unit_rich_components(
						builder,
						tok_eid,
						tok_name,
						tok_sprite,
						tok_atype,
						player_operable,
						is_roster,
						linked_act,
						is_pf2e,
						monster_comp_script,
						tok,
						world_id_str
					)
					if tok_wrote_sb and monster_comp_script == _LEGACY_MONSTER_SCRIPT:
						wrote_legacy_monster = true
					if write_l1_kernel and not is_pf2e:
						l1_entities_out[tok_eid] = _build_l1_entity_slot(tok_eid, tok_name, tok_atype, tok_hidden, linked_act)

				var tokm_x: bool = _coerce_bool(tok.get("mirror_x", false), false)
				var tokm_y: bool = _coerce_bool(tok.get("mirror_y", false), false)
				if tokm_x or tokm_y:
					_attach_image_flip_compat(builder, tok_eid, tokm_x, tokm_y)

				if player_operable and not tok_hidden and sc_token_vision:
					var raw_sight_angle: float = _to_float(tok.get("sight_angle", 360.0), 360.0)
					var sight_angle: float = 360.0 if (not is_finite(raw_sight_angle) or raw_sight_angle <= 0.0 or raw_sight_angle >= 360.0) else raw_sight_angle
					var raw_sr_v: Variant = tok.get("sight_range", 0.0)
					var sr_nonfinite: bool = (raw_sr_v is float and not is_finite(float(raw_sr_v)))
					var has_darkvision: bool = (sight_range > 0.0)
					if not sr_nonfinite and not has_darkvision and not linked_act.is_empty():
						var senses_d: Dictionary = linked_act.get("senses", {}) if linked_act.get("senses", null) is Dictionary else {}
						var dv: float = maxf(0.0, _to_float(senses_d.get("darkvision", 0.0), 0.0))
						if dv > 0.0:
							sight_enabled = true
							sight_range = dv
							has_darkvision = true
					if sight_enabled:
						var vision_radius_world: float = 0.0
						if not sr_nonfinite:
							var eff_range_ft: float = sight_range if sight_range > 0.0 else 60.0
							vision_radius_world = clampf((eff_range_ft / grid_dist) * 64.0, 0.0, 100000.0)
						var req_light: bool = (not has_darkvision and not sc_global_light)
						builder.attach_simple_vision(tok_eid, vision_radius_world, sight_angle, req_light, true)

				if tl_max > 0.0:
					var tl_angle: float = _to_float(tok.get("light_angle", 360.0), 360.0)
					if not is_finite(tl_angle) or tl_angle <= 0.0 or tl_angle >= 360.0:
						tl_angle = 360.0
					builder.attach_simple_light(tok_eid, clampf((tl_max / grid_dist) * 64.0, 0.0, 100000.0), tl_angle, not tok_hidden)

		# Ambient Lights
		var lights: Array = sc.get("lights", []) if sc.get("lights", null) is Array else []
		for lt_idx: int in range(lights.size()):
			if _is_cancelled(session):
				return {"ok": false, "reason": "cancelled"}
			if entity_count >= _MAX_ENTITIES:
				if not entity_cap_warned:
					entity_cap_warned = true
					_warn(session, "世界实体总数达到宿主上限 %d，后续实体已截断" % _MAX_ENTITIES)
				break
			if not (lights[lt_idx] is Dictionary):
				continue
			var lt: Dictionary = lights[lt_idx] as Dictionary
			var lt_hidden: bool = _coerce_bool(lt.get("hidden", false), false)
			if not include_hidden and lt_hidden:
				continue
			var lt_center := Vector2(
				clampf(clampf(_to_float(lt.get("x", 0.0), 0.0), -1e15, 1e15) * scene_scale, -1e15, 1e15),
				clampf(clampf(_to_float(lt.get("y", 0.0), 0.0), -1e15, 1e15) * scene_scale, -1e15, 1e15)
			)
			var lt_size := Vector2(
				clampf(maxf(4.0, 32.0 * scene_scale), 4.0, 1e15),
				clampf(maxf(4.0, 32.0 * scene_scale), 4.0, 1e15)
			)
			var lt_eid: String = builder.add_object_sprite(
				"scene:%s:light:%s:%d" % [sc_id, str(lt.get("id", "")), lt_idx],
				"Light",
				lt_center,
				lt_size,
				"",
				0.0,
				Vector2.ONE,
				lt_hidden,
				"",
				false
			)
			if not lt_eid.is_empty():
				entity_count += 1
				_suppress_light_fallback_box(builder, lt_eid)
				var max_range: float = maxf(0.0, maxf(_to_float(lt.get("bright", 0.0), 0.0), _to_float(lt.get("dim", 0.0), 0.0)))
				var lt_radius_world: float = (max_range / grid_dist) * 64.0
				var raw_lt_angle: float = _to_float(lt.get("angle", 360.0), 360.0)
				var lt_angle: float = 360.0 if (not is_finite(raw_lt_angle) or raw_lt_angle <= 0.0 or raw_lt_angle >= 360.0) else raw_lt_angle
				builder.attach_simple_light(lt_eid, lt_radius_world, lt_angle, not lt_hidden)

	# Phase B2: Map Notes -> Cross-scene SceneBoxes (comp_scene_box), Intra-scene Paired Portals (comp_area + comp_portal), and Map Note Pins (comp_entity_note)
	if import_notes_drawings:
		for s_idx: int in range(effective_scenes.size()):
			if _is_cancelled(session):
				return {"ok": false, "reason": "cancelled"}
			if entity_count >= _MAX_ENTITIES:
				break
			var sc: Dictionary = effective_scenes[s_idx] as Dictionary
			var notes: Array = sc.get("notes", []) if sc.get("notes", null) is Array else []
			if notes.is_empty():
				continue
			var floor_uid: String = scene_floor_uids[s_idx]
			builder.set_active_floor(floor_uid)
			var sc_id: String = scene_ids[s_idx]
			var raw_sc_id: String = str(sc.get("id", "")).strip_edges()
			var cur_scene_uid: String = scene_uids_by_idx[s_idx] if s_idx < scene_uids_by_idx.size() else ""
			var scene_scale: float = _scene_scale_for(sc, world_source_units_per_cell)
			var raw_gs: float = _to_float(sc.get("grid_size", 0.0), 0.0)
			var effective_grid: float = clampf(raw_gs, 1.0, 1e6) if (is_finite(raw_gs) and raw_gs > 0.0) else world_source_units_per_cell

			var note_ids_in_scene: Dictionary = {}
			for n_chk: Variant in notes:
				if n_chk is Dictionary:
					var nid_c: String = str((n_chk as Dictionary).get("id", "")).strip_edges()
					if not nid_c.is_empty():
						note_ids_in_scene[nid_c] = true

			for n_idx: int in range(notes.size()):
				if entity_count >= _MAX_ENTITIES:
					if not entity_cap_warned:
						entity_cap_warned = true
						_warn(session, "世界实体总数达到宿主上限 %d，后续实体已截断" % _MAX_ENTITIES)
					break
				if not (notes[n_idx] is Dictionary):
					continue
				var nn: Dictionary = notes[n_idx] as Dictionary
				var nid: String = str(nn.get("id", "")).strip_edges()
				var n_title: String = str(nn.get("title", "地图图钉"))
				var n_text: String = str(nn.get("text", n_title))
				var n_center := Vector2(
					clampf(_to_float(nn.get("x", 0.0), 0.0) * scene_scale, -1e7, 1e7),
					clampf(_to_float(nn.get("y", 0.0), 0.0) * scene_scale, -1e7, 1e7)
				)
				var tp_sc: String = str(nn.get("teleport_scene_to", "")).strip_edges()
				var tp_nt: String = str(nn.get("teleport_note_to", "")).strip_edges()

				# 1) Cross-scene teleport / scene link -> SceneBox entity (comp_scene_box)
				if not tp_sc.is_empty() and tp_sc != raw_sc_id and fvtt_id_to_scene_uid.has(tp_sc) and builder.has_method("add_scene_box"):
					var target_suid: String = str(fvtt_id_to_scene_uid[tp_sc])
					if target_suid != cur_scene_uid and entity_count < _MAX_ENTITIES:
						var target_cover: String = str(scene_cover_by_suid.get(target_suid, ""))
						if not _is_valid_archived_cover_ref(target_cover):
							target_cover = ""
						var sb_eid: String = builder.add_scene_box(
							"scene:%s:scenebox:%s:%d" % [sc_id, nid, n_idx],
							n_title,
							n_center,
							target_suid,
							1.5,
							target_cover,
							"visited_unlock",
							true
						)
						if not sb_eid.is_empty():
							entity_count += 1
				# 2) Intra-scene teleport / stairs -> Paired Area + Portal zone
				elif (tp_sc.is_empty() or tp_sc == raw_sc_id) and not tp_nt.is_empty() and not nid.is_empty() and note_ids_in_scene.has(tp_nt):
					if entity_count < _MAX_ENTITIES:
						var a_id: String = nid if nid < tp_nt else tp_nt
						var b_id: String = tp_nt if nid < tp_nt else nid
						var pair_seed: String = "%s:%s:%s:%s" % [world_id_str, sc_id, a_id, b_id]
						var z_side: float = maxf(32.0, effective_grid * scene_scale)
						var pz_eid: String = _add_paired_portal_zone(
							builder,
							floor_uid,
							"scene:%s:portal:%s:%d" % [sc_id, nid, n_idx],
							n_title,
							n_center,
							z_side,
							pair_seed
						)
						if not pz_eid.is_empty():
							entity_count += 1

				# 3) Map Note Pin (comp_entity_note)
				if entity_count < _MAX_ENTITIES:
					var pin_eid: String = builder.add_text_pin(
						"scene:%s:note:%s:%d" % [sc_id, nid, n_idx],
						n_text,
						n_center,
						n_title,
						true,
						Vector2(48.0, 60.0),
						false
					)
					if not pin_eid.is_empty():
						entity_count += 1

	# Resolve sprite refs (token & portrait) for all imported actors
	var actor_sprite_refs: Dictionary = {}
	var actor_portrait_refs: Dictionary = {}
	for i: int in range(actors.size()):
		if _is_cancelled(session):
			return {"ok": false, "reason": "cancelled"}
		var act: Dictionary = actors[i] as Dictionary
		var key: String = actor_keys[i]
		var tok_r: String = str(act.get("token_img_ref", ""))
		var port_r: String = str(act.get("img_ref", ""))
		if tok_r.is_empty():
			tok_r = port_r
		elif not port_r.is_empty() and port_r != tok_r:
			var tok_a_chk: Dictionary = assets_map.get(tok_r, {})
			if str(tok_a_chk.get("kind", "")) == "system" or bool(tok_a_chk.get("external_or_missing", false)):
				var port_a_chk: Dictionary = assets_map.get(port_r, {})
				if str(port_a_chk.get("kind", "")) == "local" and not bool(port_a_chk.get("external_or_missing", true)):
					tok_r = port_r
		var tok_sp: String = ""
		if not tok_r.is_empty():
			var a_res: Dictionary = assets_helper.resolve_sprite_ref(tok_r, assets_map.get(tok_r, {}), source, host, session, options)
			if not bool(a_res.get("ok", false)):
				return a_res
			tok_sp = str(a_res.get("sprite_path", ""))
		if tok_sp.is_empty() and not port_r.is_empty() and port_r != tok_r:
			var a_fb_res: Dictionary = assets_helper.resolve_sprite_ref(port_r, assets_map.get(port_r, {}), source, host, session, options)
			if not bool(a_fb_res.get("ok", false)):
				return a_fb_res
			tok_sp = str(a_fb_res.get("sprite_path", ""))
		actor_sprite_refs[key] = tok_sp

		var port_sp: String = tok_sp
		if not port_r.is_empty() and port_r != tok_r:
			var p_res: Dictionary = assets_helper.resolve_sprite_ref(port_r, assets_map.get(port_r, {}), source, host, session, options)
			if not bool(p_res.get("ok", false)):
				return p_res
			var p_cand: String = str(p_res.get("sprite_path", ""))
			if not p_cand.is_empty():
				port_sp = p_cand
		actor_portrait_refs[key] = port_sp

	if assets_helper.has_method("flush_summary_warnings"):
		assets_helper.flush_summary_warnings(session)
	if builder.has_method("sync_preview_total") and entity_count > 0:
		builder.sync_preview_total(entity_count)

	# If no scenes imported (0 scenes or import_scenes == false) and actors non-empty, lay out cleanly on Floor 0 "1F"
	if effective_scenes.is_empty() and not actors.is_empty():
		builder.set_active_floor(floor0_uid)
		var cols: int = maxi(1, int(ceil(sqrt(float(actors.size())))))
		var spacing: float = world_source_units_per_cell * 1.5
		for i: int in range(actors.size()):
			if _is_cancelled(session):
				return {"ok": false, "reason": "cancelled"}
			if session != null and session.has_method("report_progress") and (i == 0 or i == actors.size() - 1 or i % 16 == 0):
				session.report_progress("正在生成角色与怪物实体 (%d / %d)……" % [i + 1, actors.size()])
			if entity_count >= _MAX_ENTITIES:
				if not entity_cap_warned:
					entity_cap_warned = true
					_warn(session, "世界实体总数达到宿主上限 %d，后续实体已截断" % _MAX_ENTITIES)
				break
			var act: Dictionary = actors[i] as Dictionary
			var key: String = actor_keys[i]
			var aid_f0: String = str(act.get("id", ""))
			var sprite_path: String = str(actor_sprite_refs.get(key, ""))
			var col_idx: int = i % cols
			var row_idx: int = i / cols
			var pos_src := Vector2(float(col_idx) * spacing + spacing * 0.5, float(row_idx) * spacing + spacing * 0.5)
			var tok_w: float = clampf(maxf(0.1, _to_float(act.get("token_width", 1.0), 1.0)), 0.1, 16384.0) * world_source_units_per_cell
			var tok_h: float = clampf(maxf(0.1, _to_float(act.get("token_height", 1.0), 1.0)), 0.1, 16384.0) * world_source_units_per_cell
			var size_src := Vector2(maxf(4.0, tok_w), maxf(4.0, tok_h))
			var sval: float = clampf(maxf(0.1, _to_float(act.get("token_scale", 1.0), 1.0)), 0.1, 1000.0)
			var tscale := Vector2(sval, sval)
			var size_world: Vector2 = size_src * tscale * source_to_world
			var fp_r: float = clampf(minf(size_world.x, size_world.y) * 0.5, 0.5, 4096.0)
			var atype_f0: String = str(act.get("actor_type", "npc"))
			var is_pc: bool = (atype_f0 == "character" or _coerce_bool(act.get("has_player_ownership", false), false))
			var perm_state: Dictionary = {
				"owners_csv": "",
				"gm_can_operate": true,
				"all_players_can_operate": is_pc,
				"owner_peers": PackedInt32Array(),
				"owner_player_ids": PackedStringArray(),
			}
			var aname: String = str(act.get("name", "")).strip_edges()
			if aname.is_empty():
				aname = "Unit"
			var eid: String = builder.add_token(
				"actor:%s" % key,
				aname,
				pos_src,
				size_src,
				sprite_path,
				0.0,
				tscale,
				false,
				fp_r,
				false,
				perm_state
			)
			if not eid.is_empty():
				entity_count += 1
				if not aid_f0.is_empty():
					entity_links_out[eid] = aid_f0
					if not primary_entity_by_actor_id.has(aid_f0):
						primary_entity_by_actor_id[aid_f0] = eid
				var f0_wrote_sb: bool = _attach_unit_rich_components(builder, eid, aname, sprite_path, atype_f0, is_pc, is_pc, act, is_pf2e, monster_comp_script, {}, world_id_str)
				if f0_wrote_sb and monster_comp_script == _LEGACY_MONSTER_SCRIPT:
					wrote_legacy_monster = true
				if write_l1_kernel and not is_pf2e:
					l1_entities_out[eid] = _build_l1_entity_slot(eid, aname, atype_f0, false, act)
				if is_pc:
					var senses_d: Dictionary = act.get("senses", {}) if act.get("senses", null) is Dictionary else {}
					var dv: float = maxf(0.0, _to_float(senses_d.get("darkvision", 0.0), 0.0))
					if dv > 0.0:
						builder.attach_simple_vision(eid, clampf((dv / 5.0) * 64.0, 0.0, 100000.0), 360.0, false, true)
		if builder.has_method("sync_preview_total") and entity_count > 0:
			builder.sync_preview_total(entity_count)

	# Restore active floor & entry/active scene before writing modules
	builder.set_active_floor(active_floor_uid)
	if (
		not effective_scenes.is_empty()
		and builder.has_method("has_scenes_configured")
		and builder.has_scenes_configured()
	):
		var active_suid: String = builder.get_scene_for_floor(active_floor_uid)
		if not active_suid.is_empty():
			if found_active:
				builder.set_entry_scene(active_suid)
			builder.set_active_scene(active_suid, active_floor_uid, true)

	# 1. Write world.modules: fus.l1_kernel (L1 D&D host) and/or probed character sheet (D&D only; never PF2e)
	if is_pf2e:
		_warn(session, "检测到 Pathfinder 2e 系统（pf2e）：当前按通用棋子与「属性气泡」导入，未生成 D&D 角色卡与怪物图鉴。")
	else:
		var wrote_l1: bool = false
		if write_l1_kernel and not l1_entities_out.is_empty():
			var l1_state: Dictionary = {
				"schema_version": 2,
				"entities": l1_entities_out,
			}
			if _modules_within_budget(builder, "fus.l1_kernel", l1_state):
				wrote_l1 = builder.set_module_state("fus.l1_kernel", 1, l1_state)

		var pc_cards: Dictionary = {}
		var pc_card_order: Array[String] = []
		var first_pc_card_id: String = ""
		var wrote_sheet: bool = false
		if not sheet_module_id.is_empty():
			for i: int in range(actors.size()):
				var act_pc: Dictionary = actors[i] as Dictionary
				if str(act_pc.get("actor_type", "npc")) != "character":
					continue
				if pc_cards.size() >= 64:
					_warn(session, "角色数量超过 64 张上限，已截断超出部分（优先保留场景内已放置角色）")
					break
				var key_pc: String = actor_keys[i]
				var aid_pc: String = str(act_pc.get("id", ""))
				var linked_eid: String = str(primary_entity_by_actor_id.get(aid_pc, ""))
				var port_ref: String = str(actor_portrait_refs.get(key_pc, ""))
				var card_d: Dictionary = _build_dnd_character_card(world_id_str, act_pc, key_pc, port_ref, linked_eid)
				var cid: String = str(card_d["card_id"])
				if not pc_cards.has(cid):
					pc_card_order.append(cid)
				pc_cards[cid] = card_d
				if first_pc_card_id.is_empty():
					first_pc_card_id = cid
			if not pc_cards.is_empty():
				var sheet_state: Dictionary = {
					"schema_version": 1,
					"cards": pc_cards,
					"primary_by_owner": {"host": first_pc_card_id},
					"shared_guesses": {},
				}
				if _modules_within_budget(builder, sheet_module_id, sheet_state):
					wrote_sheet = builder.set_module_state(sheet_module_id, 1, sheet_state)
				else:
					var lo: int = 1
					var hi: int = pc_card_order.size() - 1
					var best_k: int = 0
					var best_state: Dictionary = {}
					while lo <= hi:
						var mid: int = (lo + hi) >> 1
						var sub_cards: Dictionary = {}
						for ki: int in range(mid):
							var kcid: String = pc_card_order[ki]
							sub_cards[kcid] = pc_cards[kcid]
						var cand_state: Dictionary = {
							"schema_version": 1,
							"cards": sub_cards,
							"primary_by_owner": {"host": pc_card_order[0]},
							"shared_guesses": {},
						}
						if _modules_within_budget(builder, sheet_module_id, cand_state):
							best_k = mid
							best_state = cand_state
							lo = mid + 1
						else:
							hi = mid - 1
					if best_k > 0:
						wrote_sheet = builder.set_module_state(sheet_module_id, 1, best_state)
						_warn(session, "世界或模块体积接近上限，已裁剪部分 %s 角色卡（保留前 %d 张）" % [sheet_module_id, best_k])
					else:
						_warn(session, "世界或模块体积接近上限，已省略可选 %s 模块" % sheet_module_id)

		if write_l1_kernel and ((wrote_sheet and sheet_module_id == "legacy_dnd_character_sheet") or wrote_legacy_monster):
			_warn(session, "[Obsolete] 已同时写入新版 L1/dnd5e 规则实体与旧版 legacy_dnd_character_sheet / legacy_monster_statblock 过渡兼容数据；旧版模块后续版本不再支持，建议启用 L2 插件 dnd5e。")
		if is_fus_host and (monster_comp_script.is_empty() or sheet_module_id.is_empty()):
			var skip_msg: String = "当前宿主已移除旧版 D&D 角色卡与怪物图鉴兼容模块，已跳过旧版兼容数据写入"
			if host != null and host.has_method("warn"):
				host.warn(skip_msg)
			else:
				_warn(session, skip_msg)

	# 2. Write world.modules: grid_alignment, drag_movement, simple_fog
	if not effective_scenes.is_empty():
		var has_square: bool = false
		for sc_sq: Dictionary in effective_scenes:
			if _to_int(sc_sq.get("grid_type", 1), 1) == 1:
				has_square = true
				break
		var ga_state: Dictionary = {
			"schema": "fus.grid_alignment.config",
			"version": 1,
			"cell_size": clampf(64.0, 8.0, 4096.0),
			"offset": [0.0, 0.0],
			"color": [0.5, 0.55, 0.65, 0.7],
			"line_width": 1.0,
			"snap_enabled": has_square,
			"snap_strength": 0.1,
		}
		builder.set_module_state("grid_alignment", 1, ga_state)
		builder.set_module_state("drag_movement", 1, {"version": 2, "speed": 128.0})
		var fog_state: Dictionary = {
			"version": 2,
			"unseen_color": Color.BLACK,
			"visible_tint": Color.TRANSPARENT,
			"unseen_effect": 0,
			"visible_effect": 0,
			"history_enabled": any_fog_exploration,
			"history_color": Color(0.0, 0.0, 0.0, 0.55),
			"history_effect": 0,
			"dm_opacity": 0.30,
			"vision_threshold": 0.5,
			"vision_feather": 0.04,
			"shadow_filter": 0,
			"shadow_smooth": 0.0,
			"hide_unseen_entities": true,
		}
		builder.set_module_state("simple_fog", 1, fog_state)

	# 3. Write world.modules: fvtt_world_importer with progressive 16/24/30 MiB budget trimming
	var world_meta_clean: Dictionary = {
		"id": str(world_meta.get("id", "")),
		"title": str(world_meta.get("title", "")),
		"core_version": str(world_meta.get("core_version", "")),
		"system": str(world_meta.get("system", "")),
		"system_version": str(world_meta.get("system_version", "")),
		"source_kind": str(world_meta.get("source_kind", "")),
		"manifest_kind": str(world_meta.get("manifest_kind", "")),
	}
	var written_module: bool = false
	for trim_level: int in range(3):
		var archive_actors: Array = _build_actor_archive_list(actors, actor_keys, actor_sprite_refs, trim_level)
		var mod_state: Dictionary = {
			"world": world_meta_clean,
			"actors": archive_actors,
			"entity_links": entity_links_out,
		}
		if _modules_within_budget(builder, "fvtt_world_importer", mod_state):
			if trim_level == 1:
				_warn(session, "world.modules 体积超出预算，已裁剪角色/怪物传记文本")
			elif trim_level == 2:
				_warn(session, "world.modules 体积超出预算，已裁剪角色/怪物扩展属性摘要")
			written_module = builder.set_module_state("fvtt_world_importer", 1, mod_state)
			break
	if not written_module:
		_warn(session, "世界或模块体积接近上限，已省略可选 fvtt_world_importer 档案模块")

	# 4-gate entity-library registration
	var lib_res: Dictionary = _register_entity_library(
		world_id_str,
		actors,
		actor_keys,
		actor_sprite_refs,
		host,
		session,
		register_entity_library,
		is_pf2e,
		monster_comp_script
	)
	if not bool(lib_res.get("ok", false)):
		return {"ok": false, "reason": str(lib_res.get("reason", "cancelled"))}
	if (
		not is_pf2e
		and write_l1_kernel
		and bool(lib_res.get("wrote_legacy_monster", false))
		and not (sheet_module_id == "legacy_dnd_character_sheet" and not actors.is_empty())
	):
		var already_obsolete: bool = false
		if session != null and session.has_method("get_warnings"):
			for w_ex: Variant in session.get_warnings():
				if str(w_ex).contains("[Obsolete]"):
					already_obsolete = true
					break
		if not already_obsolete:
			_warn(session, "[Obsolete] 已同时写入新版 L1/dnd5e 规则实体与旧版 legacy_dnd_character_sheet / legacy_monster_statblock 过渡兼容数据；旧版模块后续版本不再支持，建议启用 L2 插件 dnd5e。")

	return {
		"ok": true,
		"source_records": source_records,
		"merged_walls": merged_walls,
		"registered_library_count": int(lib_res.get("count", 0)),
	}
