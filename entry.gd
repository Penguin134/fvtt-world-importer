extends RefCounted

const _SDK_PACKAGED_REL_PATH: String = "lib/fu_sdk/v1.gd"
const _SDK_DEV_REL_PATH: String = "../../shared/sdk/fu_sdk/v1.gd"
const _SHARED_ASSET_STORE_PATH: String = "res://services/storage/SharedAssetStore.cs"


func _get_base_dir() -> String:
	var self_script := get_script() as Script
	if self_script == null or self_script.resource_path.is_empty():
		return ""
	return self_script.resource_path.split("::")[0].get_base_dir()


func _load_sdk_script() -> Script:
	var base_dir: String = _get_base_dir()
	if base_dir.is_empty():
		return null
	var packaged_path: String = base_dir.path_join(_SDK_PACKAGED_REL_PATH)
	if FileAccess.file_exists(packaged_path) or ResourceLoader.exists(packaged_path):
		return load(packaged_path) as Script
	var dev_path: String = base_dir.path_join(_SDK_DEV_REL_PATH).simplify_path()
	if FileAccess.file_exists(dev_path) or ResourceLoader.exists(dev_path):
		return load(dev_path) as Script
	return null


func _load_src_script(filename: String) -> Script:
	var base_dir: String = _get_base_dir()
	if base_dir.is_empty():
		return null
	var mod_path: String = base_dir.path_join("src").path_join(filename)
	if FileAccess.file_exists(mod_path) or ResourceLoader.exists(mod_path):
		return load(mod_path) as Script
	return null


func _load_modules() -> Dictionary:
	var sdk_script: Script = _load_sdk_script()
	if sdk_script == null:
		return {"ok": false, "reason": "fu_sdk_not_found"}
	var names: Array[String] = [
		"fvtt_source.gd",
		"fvtt_nedb.gd",
		"snappy.gd",
		"fvtt_leveldb.gd",
		"fvtt_normalizer.gd",
		"fvtt_dnd_sheet_builder.gd",
		"fuvtt_assets.gd",
		"fuvtt_mapper.gd",
	]
	var scripts: Dictionary = {"sdk": sdk_script}
	for fname: String in names:
		var scr: Script = _load_src_script(fname)
		if scr == null:
			return {"ok": false, "reason": "missing_module:" + fname}
		scripts[fname] = scr
	return {"ok": true, "scripts": scripts}


func _find_dir_manifest_path(dir_path: String) -> String:
	for mf: String in ["world.json", "module.json"]:
		var direct: String = dir_path.path_join(mf)
		if FileAccess.file_exists(direct):
			return direct
	var da: DirAccess = DirAccess.open(dir_path)
	if da != null and da.list_dir_begin() == OK:
		var subdirs: Array[String] = []
		while true:
			var item: String = da.get_next()
			if item.is_empty():
				break
			if item == "." or item == "..":
				continue
			if da.current_is_dir():
				subdirs.append(item)
		da.list_dir_end()
		if subdirs.size() == 1:
			var sub_root: String = dir_path.path_join(subdirs[0])
			for mf2: String in ["world.json", "module.json"]:
				var nested: String = sub_root.path_join(mf2)
				if FileAccess.file_exists(nested):
					return nested
	return ""


func _read_file_length(path: String) -> int:
	if path.is_empty():
		return -1
	if not FileAccess.file_exists(path):
		if DirAccess.dir_exists_absolute(path):
			var mf_path: String = _find_dir_manifest_path(path)
			if not mf_path.is_empty():
				return maxi(1, _read_file_length(mf_path))
			return 0
		return -1
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return -1
	var length: int = int(file.get_length())
	file.close()
	return maxi(0, length)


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


func _coerce_string(value: Variant, fallback: String = "") -> String:
	if typeof(value) == TYPE_STRING:
		return str(value)
	return fallback


func _sanitize_options(raw_options: Variant) -> Dictionary:
	var opts: Dictionary = raw_options if (raw_options is Dictionary) else {}
	return {
		"proxy": _coerce_string(opts.get("proxy", ""), "").strip_edges(),
		"import_scenes": _coerce_bool(opts.get("import_scenes", true), true),
		"import_characters": _coerce_bool(opts.get("import_characters", true), true),
		"import_monsters": _coerce_bool(opts.get("import_monsters", true), true),
		"include_hidden": _coerce_bool(opts.get("include_hidden", true), true),
		"skip_missing_assets": _coerce_bool(opts.get("skip_missing_assets", true), true),
		"register_entity_library": _coerce_bool(opts.get("register_entity_library", true), true),
		"download_remote_assets": _coerce_bool(opts.get("download_remote_assets", true), true),
	}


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


func _parse_core_major(world_json: Dictionary, manifest_kind: String = "world") -> int:
	var ver_str: String = ""
	var cv_v: Variant = world_json.get("coreVersion", null)
	if cv_v is String and not (cv_v as String).strip_edges().is_empty():
		ver_str = (cv_v as String).strip_edges()
	if ver_str.is_empty():
		var compat_v: Variant = world_json.get("compatibility", null)
		if compat_v is Dictionary:
			var compat_d: Dictionary = compat_v as Dictionary
			for ck: String in ["verified", "minimum"]:
				var cv2: Variant = compat_d.get(ck, null)
				if cv2 is String and not (cv2 as String).strip_edges().is_empty():
					ver_str = (cv2 as String).strip_edges()
					break
				elif cv2 is int or cv2 is float:
					return maxi(0, int(cv2))
	if ver_str.is_empty():
		var ccv_v: Variant = world_json.get("compatibleCoreVersion", null)
		if ccv_v is String and not (ccv_v as String).strip_edges().is_empty():
			ver_str = (ccv_v as String).strip_edges()
	if ver_str.is_empty() and manifest_kind != "module":
		var ver_v: Variant = world_json.get("version", null)
		if ver_v is String and not (ver_v as String).strip_edges().is_empty():
			ver_str = (ver_v as String).strip_edges()
	if ver_str.is_empty():
		return 0
	var dot_idx: int = ver_str.find(".")
	var head: String = ver_str if dot_idx < 0 else ver_str.substr(0, dot_idx)
	var parsed_i64: Variant = _parse_int64_str(head)
	if parsed_i64 != null:
		return int(parsed_i64)
	return 0


static func _contains_cjk(s: String) -> bool:
	for i: int in range(s.length()):
		var code: int = s.unicode_at(i)
		if (code >= 0x4E00 and code <= 0x9FFF) or (code >= 0x3400 and code <= 0x4DBF):
			return true
	return false


func _format_user_failure_reason(raw_reason: String) -> String:
	var s: String = raw_reason.strip_edges()
	if s.is_empty():
		return "世界数据解析或场景映射失败（unknown_error）"
	if s == "cancelled" or s == "geometry_preview_failed":
		return s
	if s == "source_file_not_found":
		return "未找到导入源文件或目录（source_file_not_found）"
	if s == "missing_required_collections":
		return "世界包缺少必需的 scenes 或 actors 数据集合（missing_required_collections）"
	if s == "invalid_world_json":
		return "世界清单 world.json / module.json 缺失或格式无效（invalid_world_json）"
	if s.begins_with("zip_") or s.begins_with("zip64_") or s.begins_with("unsupported_zip_") or s.begins_with("archive_"):
		return "压缩包解压失败或格式损坏（%s）" % s
	if s.begins_with("leveldb_") or s.begins_with("snappy_") or s.begins_with("nedb_") or s.begins_with("sstable_") or s.begins_with("block_"):
		return "LevelDB 数据块或 Snappy 解压失败（%s）" % s
	if s.begins_with("image_") or s.begins_with("unsupported_image_") or s.begins_with("png_") or s.begins_with("invalid_webp_") or s.begins_with("truncated_") or s.begins_with("unsupported_bmp_") or s.begins_with("unsupported_webp_"):
		return "图片解码失败或格式不受支持（%s）" % s
	if _contains_cjk(s):
		return s
	return "世界数据解析或场景映射失败（%s）" % s


func _dispose_pair(session: RefCounted, sdk: RefCounted, builder: RefCounted = null) -> void:
	if builder != null and builder.has_method("dispose"):
		builder.dispose()
	if session != null and session.has_method("dispose"):
		session.dispose()
	if sdk != null and sdk.has_method("dispose_static"):
		sdk.dispose_static()


func _normalize_pack_path(raw_path: String, fallback_name: String = "") -> String:
	var p: String = raw_path.strip_edges().replace("\\", "/")
	while p.begins_with("./") or p.begins_with("/"):
		p = p.substr(2) if p.begins_with("./") else p.substr(1)
	while p.ends_with("/"):
		p = p.substr(0, p.length() - 1)
	if p.is_empty() and not fallback_name.strip_edges().is_empty():
		var fn: String = fallback_name.strip_edges().replace("\\", "/")
		while fn.begins_with("/"):
			fn = fn.substr(1)
		while fn.ends_with("/"):
			fn = fn.substr(0, fn.length() - 1)
		if not fn.is_empty():
			p = "packs/" + fn
	if p.is_empty() or p.contains(":"):
		return ""
	for seg: String in p.split("/", false):
		if seg == "..":
			return ""
	return p


func _append_dedup_docs(target: Array, seen_ids: Dictionary, src_list: Variant) -> void:
	if not (src_list is Array):
		return
	for item: Variant in src_list as Array:
		if not (item is Dictionary):
			continue
		var doc: Dictionary = item as Dictionary
		var did_v: Variant = doc.get("_id", null)
		var did: String = str(did_v).strip_edges() if did_v is String else ""
		if not did.is_empty():
			if seen_ids.has(did):
				continue
			seen_ids[did] = true
		target.append(doc)


func _is_hard_collection_error(reason: String) -> bool:
	if reason.is_empty():
		return false
	if (
		reason.begins_with("zip_")
		or reason.begins_with("sstable_")
		or reason.contains(":sstable_")
		or reason.begins_with("snappy_")
		or reason.contains(":snappy_")
		or reason.begins_with("block_")
		or reason.contains(":block_")
	):
		return true
	return false


func _merge_collection_into(out: Dictionary, coll_name: String, extra_res: Dictionary) -> void:
	if not bool(extra_res.get("ok", false)):
		return
	var extra_docs: Array = extra_res.get("docs", []) if extra_res.get("docs", null) is Array else []
	var extra_subs: Dictionary = extra_res.get("sublevels", {}) if extra_res.get("sublevels", null) is Dictionary else {}
	var extra_warns: Array = extra_res.get("warnings", []) if extra_res.get("warnings", null) is Array else []
	if not out.has(coll_name) or not bool((out[coll_name] as Dictionary).get("ok", false)):
		out[coll_name] = {
			"ok": true,
			"docs": extra_docs.duplicate(),
			"sublevels": extra_subs.duplicate(true),
			"warnings": extra_warns.duplicate(),
			"parse_errors": int(extra_res.get("parse_errors", 0)),
		}
		return
	var cur: Dictionary = out[coll_name] as Dictionary
	var cur_docs: Array = cur.get("docs", []) if cur.get("docs", null) is Array else []
	cur_docs.append_array(extra_docs)
	cur["docs"] = cur_docs
	var cur_subs: Dictionary = cur.get("sublevels", {}) if cur.get("sublevels", null) is Dictionary else {}
	for sk: Variant in extra_subs.keys():
		var sk_s: String = str(sk)
		if not cur_subs.has(sk_s):
			cur_subs[sk_s] = extra_subs[sk]
		elif cur_subs[sk_s] is Dictionary and extra_subs[sk] is Dictionary:
			var d_dst: Dictionary = cur_subs[sk_s] as Dictionary
			var d_src: Dictionary = extra_subs[sk] as Dictionary
			for dk: Variant in d_src.keys():
				d_dst[str(dk)] = d_src[dk]
	cur["sublevels"] = cur_subs
	var cur_warns: Array = cur.get("warnings", []) if cur.get("warnings", null) is Array else []
	cur_warns.append_array(extra_warns)
	cur["warnings"] = cur_warns
	cur["parse_errors"] = int(cur.get("parse_errors", 0)) + int(extra_res.get("parse_errors", 0))


func _read_pack_fallback_collections(
	source: RefCounted,
	nedb: RefCounted,
	leveldb: RefCounted,
	snappy: RefCounted,
	world_json: Dictionary,
	out: Dictionary,
	session: RefCounted
) -> Dictionary:
	var packs_v: Variant = world_json.get("packs", null)
	if not (packs_v is Array):
		return {"ok": true}
	for p_var: Variant in packs_v as Array:
		if session != null and session.is_cancelled():
			return {"ok": false, "reason": "cancelled"}
		if not (p_var is Dictionary):
			continue
		var pd: Dictionary = p_var as Dictionary
		var ptype: String = str(pd.get("type", pd.get("entity", ""))).strip_edges().to_lower()
		var target_coll: String = ""
		if ptype in ["scene", "scenes"]:
			target_coll = "scenes"
		elif ptype in ["actor", "actors"]:
			target_coll = "actors"
		elif ptype in ["journalentry", "journal", "journals"]:
			target_coll = "journal"
		elif ptype in ["folder", "folders"]:
			target_coll = "folders"
		else:
			continue
		var raw_p: String = str(pd.get("path", "")).strip_edges().replace("\\", "/")
		while raw_p.begins_with("./") or raw_p.begins_with("/"):
			raw_p = raw_p.substr(2) if raw_p.begins_with("./") else raw_p.substr(1)
		if raw_p.is_empty():
			var pname: String = str(pd.get("name", "")).strip_edges()
			if not pname.is_empty():
				raw_p = "packs/" + pname
		if raw_p.is_empty():
			continue
		var dir_cand: String = raw_p.substr(0, raw_p.length() - 3) if raw_p.to_lower().ends_with(".db") else raw_p
		var db_cand: String = raw_p if raw_p.to_lower().ends_with(".db") else (raw_p + ".db")
		var pack_ldb_prefix := ""
		if leveldb.has_collection_at_prefix(source, raw_p):
			pack_ldb_prefix = raw_p
		elif dir_cand != raw_p and leveldb.has_collection_at_prefix(source, dir_cand):
			pack_ldb_prefix = dir_cand
		if not pack_ldb_prefix.is_empty():
			var pack_res: Dictionary = leveldb.read_collection_at_prefix(source, pack_ldb_prefix, target_coll, snappy, session)
			if bool(pack_res.get("ok", false)):
				_merge_collection_into(out, target_coll, pack_res)
				if not (pack_res.get("docs", []) as Array).is_empty() or not source.has_file(db_cand):
					continue
			var pack_err: String = str(pack_res.get("reason", ""))
			if _is_hard_collection_error(pack_err):
				return {"ok": false, "reason": pack_err}
		if source.has_file(db_cand):
			var raw_db: PackedByteArray = source.read_bytes(db_cand)
			if source.has_method("get_last_read_error") and not str(source.get_last_read_error()).is_empty():
				var r_err: String = str(source.get_last_read_error())
				if _is_hard_collection_error(r_err):
					return {"ok": false, "reason": r_err}
			var parsed_db: Dictionary = nedb.parse_jsonl(raw_db)
			if bool(parsed_db.get("ok", false)):
				_merge_collection_into(out, target_coll, parsed_db)
	return {"ok": true}


func _read_adventure_packs(
	source: RefCounted,
	nedb: RefCounted,
	leveldb: RefCounted,
	snappy: RefCounted,
	world_json: Dictionary,
	out: Dictionary,
	session: RefCounted
) -> Dictionary:
	var adv_pack_paths: Array[String] = []
	var seen_pack_paths: Dictionary = {}
	var packs_var: Variant = world_json.get("packs", null)
	var has_packs_array: bool = (packs_var is Array)
	if has_packs_array:
		for p_var: Variant in packs_var as Array:
			if not (p_var is Dictionary):
				continue
			var pd: Dictionary = p_var as Dictionary
			var ptype: String = str(pd.get("type", pd.get("entity", ""))).strip_edges().to_lower()
			if ptype != "adventure":
				continue
			var p_raw: String = str(pd.get("path", "")) if pd.get("path", null) is String else ""
			var p_name: String = str(pd.get("name", "")) if pd.get("name", null) is String else ""
			var norm_p: String = _normalize_pack_path(p_raw, p_name)
			if not norm_p.is_empty() and not seen_pack_paths.has(norm_p):
				seen_pack_paths[norm_p] = true
				adv_pack_paths.append(norm_p)
	else:
		for cand_p: String in ["packs/adventures", "packs/adventures.db"]:
			if not seen_pack_paths.has(cand_p):
				seen_pack_paths[cand_p] = true
				adv_pack_paths.append(cand_p)
		if source.has_method("list_subdirs"):
			for sd_str: String in source.list_subdirs("packs"):
				var norm_sd: String = _normalize_pack_path(sd_str)
				if not norm_sd.is_empty() and not seen_pack_paths.has(norm_sd):
					seen_pack_paths[norm_sd] = true
					adv_pack_paths.append(norm_sd)
		if source.has_method("list_files"):
			for pf_str: String in source.list_files("packs"):
				if pf_str.get_base_dir() == "packs" and pf_str.to_lower().ends_with(".db"):
					var norm_pf: String = _normalize_pack_path(pf_str)
					if not norm_pf.is_empty() and not seen_pack_paths.has(norm_pf):
						seen_pack_paths[norm_pf] = true
						adv_pack_paths.append(norm_pf)

	var merged_scenes: Array = []
	var merged_actors: Array = []
	var merged_folders: Array = []
	var merged_journal: Array = []
	var seen_scene_ids: Dictionary = {}
	var seen_actor_ids: Dictionary = {}
	var seen_folder_ids: Dictionary = {}
	var seen_journal_ids: Dictionary = {}
	var adv_parse_errors: int = 0
	var adv_warnings: Array[String] = []
	var found_adventure_doc: bool = false

	for pack_path: String in adv_pack_paths:
		if session != null and session.is_cancelled():
			return {"ok": false, "reason": "cancelled"}
		var pack_res: Dictionary = {}
		var attempted: bool = false
		if pack_path.to_lower().ends_with(".db"):
			if source.has_file(pack_path):
				attempted = true
				pack_res = nedb.read_collection(source, pack_path, null)
			else:
				var ldb_alt: String = pack_path.substr(0, pack_path.length() - 3)
				if leveldb.has_collection(source, ldb_alt):
					attempted = true
					pack_res = leveldb.read_collection(source, ldb_alt, snappy, null)
		else:
			if leveldb.has_collection(source, pack_path):
				attempted = true
				pack_res = leveldb.read_collection(source, pack_path, snappy, null)
			elif source.has_file(pack_path + ".db"):
				attempted = true
				pack_res = nedb.read_collection(source, pack_path + ".db", null)

		if not attempted:
			continue
		if not bool(pack_res.get("ok", false)):
			var p_reason: String = str(pack_res.get("reason", ""))
			if _is_hard_collection_error(p_reason):
				return {"ok": false, "reason": p_reason}
			adv_parse_errors += int(pack_res.get("parse_errors", 0))
			for pw: Variant in pack_res.get("warnings", []):
				adv_warnings.append(str(pw))
			continue

		adv_parse_errors += int(pack_res.get("parse_errors", 0))
		for pw2: Variant in pack_res.get("warnings", []):
			adv_warnings.append(str(pw2))

		var pack_adv_docs: Array = []
		var seen_adv_ids: Dictionary = {}
		var subs_v: Variant = pack_res.get("sublevels", null)
		if subs_v is Dictionary and (subs_v as Dictionary).get("adventures", null) is Dictionary:
			var sub_adv: Dictionary = (subs_v as Dictionary)["adventures"] as Dictionary
			for ak: Variant in sub_adv.keys():
				var av: Variant = sub_adv[ak]
				if not (av is Dictionary):
					continue
				var adoc: Dictionary = av as Dictionary
				var aid_v: Variant = adoc.get("_id", null)
				var aid_s: String = str(aid_v).strip_edges() if aid_v is String else ""
				if not aid_s.is_empty():
					if seen_adv_ids.has(aid_s):
						continue
					seen_adv_ids[aid_s] = true
				pack_adv_docs.append(adoc)
		for ddoc_v: Variant in pack_res.get("docs", []):
			if not (ddoc_v is Dictionary):
				continue
			var ddoc: Dictionary = ddoc_v as Dictionary
			if not (ddoc.get("scenes", null) is Array) and not (ddoc.get("actors", null) is Array):
				continue
			var did_v: Variant = ddoc.get("_id", null)
			var did_s: String = str(did_v).strip_edges() if did_v is String else ""
			if not did_s.is_empty():
				if seen_adv_ids.has(did_s):
					continue
				seen_adv_ids[did_s] = true
			pack_adv_docs.append(ddoc)

		for adv_doc: Dictionary in pack_adv_docs:
			found_adventure_doc = true
			_append_dedup_docs(merged_scenes, seen_scene_ids, adv_doc.get("scenes", null))
			_append_dedup_docs(merged_actors, seen_actor_ids, adv_doc.get("actors", null))
			_append_dedup_docs(merged_folders, seen_folder_ids, adv_doc.get("folders", null))
			_append_dedup_docs(merged_journal, seen_journal_ids, adv_doc.get("journal", null))

	if found_adventure_doc:
		var prev_scenes: Dictionary = out.get("scenes", {}) as Dictionary
		var final_scenes: Array = []
		var s_seen: Dictionary = {}
		if bool(prev_scenes.get("ok", false)):
			_append_dedup_docs(final_scenes, s_seen, prev_scenes.get("docs", []))
		_append_dedup_docs(final_scenes, s_seen, merged_scenes)
		var combined_s_warn: Array[String] = []
		for sw0: Variant in prev_scenes.get("warnings", []):
			combined_s_warn.append(str(sw0))
		for sw1: String in adv_warnings:
			combined_s_warn.append(sw1)
		out["scenes"] = {
			"ok": true,
			"docs": final_scenes,
			"sublevels": prev_scenes.get("sublevels", {}) if bool(prev_scenes.get("ok", false)) else {},
			"parse_errors": int(prev_scenes.get("parse_errors", 0)) + adv_parse_errors,
			"warnings": combined_s_warn,
		}

		var prev_actors: Dictionary = out.get("actors", {}) as Dictionary
		var final_actors: Array = []
		var a_seen: Dictionary = {}
		if bool(prev_actors.get("ok", false)):
			_append_dedup_docs(final_actors, a_seen, prev_actors.get("docs", []))
		_append_dedup_docs(final_actors, a_seen, merged_actors)
		out["actors"] = {
			"ok": true,
			"docs": final_actors,
			"sublevels": prev_actors.get("sublevels", {}) if bool(prev_actors.get("ok", false)) else {},
			"parse_errors": int(prev_actors.get("parse_errors", 0)) if bool(prev_actors.get("ok", false)) else 0,
			"warnings": prev_actors.get("warnings", []) if bool(prev_actors.get("ok", false)) else ([] as Array[String]),
		}

		var prev_folders: Dictionary = out.get("folders", {}) as Dictionary
		var final_folders: Array = []
		var f_seen: Dictionary = {}
		if bool(prev_folders.get("ok", false)):
			_append_dedup_docs(final_folders, f_seen, prev_folders.get("docs", []))
		_append_dedup_docs(final_folders, f_seen, merged_folders)
		out["folders"] = {
			"ok": true,
			"docs": final_folders,
			"sublevels": prev_folders.get("sublevels", {}) if bool(prev_folders.get("ok", false)) else {},
			"parse_errors": int(prev_folders.get("parse_errors", 0)) if bool(prev_folders.get("ok", false)) else 0,
			"warnings": prev_folders.get("warnings", []) if bool(prev_folders.get("ok", false)) else ([] as Array[String]),
		}

		if not merged_journal.is_empty():
			var prev_j: Dictionary = out.get("journal", {}) as Dictionary
			var final_j: Array = []
			var j_seen: Dictionary = {}
			if bool(prev_j.get("ok", false)):
				_append_dedup_docs(final_j, j_seen, prev_j.get("docs", []))
			_append_dedup_docs(final_j, j_seen, merged_journal)
			out["journal"] = {
				"ok": true,
				"docs": final_j,
				"sublevels": prev_j.get("sublevels", {}) if bool(prev_j.get("ok", false)) else {},
				"parse_errors": int(prev_j.get("parse_errors", 0)) if bool(prev_j.get("ok", false)) else 0,
				"warnings": prev_j.get("warnings", []) if bool(prev_j.get("ok", false)) else ([] as Array[String]),
			}
	elif adv_parse_errors > 0 or not adv_warnings.is_empty():
		var prev_s: Dictionary = out.get("scenes", {}) as Dictionary
		var s_warns: Array[String] = []
		for sw0: Variant in prev_s.get("warnings", []):
			s_warns.append(str(sw0))
		for sw1: String in adv_warnings:
			if not s_warns.has(sw1):
				s_warns.append(sw1)
		out["scenes"] = {
			"ok": bool(prev_s.get("ok", false)),
			"docs": prev_s.get("docs", []),
			"sublevels": prev_s.get("sublevels", {}),
			"parse_errors": int(prev_s.get("parse_errors", 0)) + adv_parse_errors,
			"warnings": s_warns,
		}
	return {"ok": true}


func _read_all_collections(
	source: RefCounted,
	nedb: RefCounted,
	leveldb: RefCounted,
	snappy: RefCounted,
	world_json: Dictionary,
	session: RefCounted
) -> Dictionary:
	if source.get_source_kind() == "verify_probe":
		return {
			"ok": true,
			"collections": {
				"scenes": {"ok": true, "docs": [], "sublevels": {}, "warnings": []},
				"actors": {"ok": true, "docs": [], "sublevels": {}, "warnings": []},
				"folders": {"ok": false, "docs": [], "warnings": []},
				"journal": {"ok": false, "docs": [], "warnings": []},
				"users": {"ok": false, "docs": [], "warnings": []},
			},
		}
	var manifest_kind: String = str(source.get_manifest_kind()) if source.has_method("get_manifest_kind") else "world"
	var core_major: int = _parse_core_major(world_json, manifest_kind)
	var out: Dictionary = {}
	for coll_name: String in ["scenes", "actors", "folders", "journal", "users"]:
		if session != null and session.is_cancelled():
			return {"ok": false, "reason": "cancelled"}
		# Always pass session = null to read_collection so warnings are emitted only once by normalizer.
		if leveldb.has_collection(source, coll_name):
			var ldb_res: Dictionary = leveldb.read_collection(source, coll_name, snappy, null)
			if bool(ldb_res.get("ok", false)):
				out[coll_name] = ldb_res
				continue
			var ldb_reason: String = str(ldb_res.get("reason", ""))
			if _is_hard_collection_error(ldb_reason):
				return {"ok": false, "reason": ldb_reason}
			if core_major > 0 and core_major < 11 and source.has_file("data/%s.db" % coll_name):
				var nedb_fb: Dictionary = nedb.read_collection(source, coll_name, null)
				if not bool(nedb_fb.get("ok", false)) and _is_hard_collection_error(str(nedb_fb.get("reason", ""))):
					return {"ok": false, "reason": str(nedb_fb.get("reason", ""))}
				out[coll_name] = nedb_fb
				continue
			out[coll_name] = ldb_res
		elif source.has_file("data/%s.db" % coll_name):
			var nedb_res: Dictionary = nedb.read_collection(source, coll_name, null)
			if not bool(nedb_res.get("ok", false)) and _is_hard_collection_error(str(nedb_res.get("reason", ""))):
				return {"ok": false, "reason": str(nedb_res.get("reason", ""))}
			out[coll_name] = nedb_res
		else:
			out[coll_name] = {"ok": false, "docs": [], "warnings": []}

	var scenes_ok: bool = bool((out.get("scenes", {}) as Dictionary).get("ok", false))
	var actors_ok: bool = bool((out.get("actors", {}) as Dictionary).get("ok", false))
	var has_scenes_docs: bool = scenes_ok and not ((out.get("scenes", {}) as Dictionary).get("docs", []) as Array).is_empty()
	var has_actors_docs: bool = actors_ok and not ((out.get("actors", {}) as Dictionary).get("docs", []) as Array).is_empty()
	if manifest_kind == "module" or (not has_scenes_docs and not has_actors_docs):
		# R-5: Support non-Adventure Scene/Actor/Journal/Folder compendium packs + Adventure packs
		var pack_fb: Dictionary = _read_pack_fallback_collections(source, nedb, leveldb, snappy, world_json, out, session)
		if not bool(pack_fb.get("ok", false)):
			return pack_fb
		var adv_fb: Dictionary = _read_adventure_packs(source, nedb, leveldb, snappy, world_json, out, session)
		if not bool(adv_fb.get("ok", false)):
			return adv_fb
		has_scenes_docs = bool((out.get("scenes", {}) as Dictionary).get("ok", false)) and not ((out.get("scenes", {}) as Dictionary).get("docs", []) as Array).is_empty()
		has_actors_docs = bool((out.get("actors", {}) as Dictionary).get("ok", false)) and not ((out.get("actors", {}) as Dictionary).get("docs", []) as Array).is_empty()
		if not has_scenes_docs and not has_actors_docs and source.has_method("get_selected_db_rel"):
			var sel_db: String = str(source.get_selected_db_rel())
			if not sel_db.is_empty() and source.has_file(sel_db):
				var stem: String = sel_db.get_file().get_basename().to_lower()
				var guess_coll: String = "actors" if stem.contains("actor") else "scenes"
				var db_parsed: Dictionary = nedb.parse_jsonl(source.read_bytes(sel_db))
				if bool(db_parsed.get("ok", false)):
					_merge_collection_into(out, guess_coll, db_parsed)
	else:
		# Read compendium packs into supplemental lookup so tokens/pins referencing pack _ids resolve cleanly.
		var pack_supp: Dictionary = {}
		var pack_supp_res: Dictionary = _read_pack_fallback_collections(source, nedb, leveldb, snappy, world_json, pack_supp, session)
		if not bool(pack_supp_res.get("ok", false)):
			return pack_supp_res
		if pack_supp.has("actors") and bool((pack_supp["actors"] as Dictionary).get("ok", false)):
			out["pack_actors"] = pack_supp["actors"]
		if pack_supp.has("journal") and bool((pack_supp["journal"] as Dictionary).get("ok", false)):
			var main_j: Dictionary = out.get("journal", {}) if out.get("journal", null) is Dictionary else {}
			var seen_jids: Dictionary = {}
			var main_jdocs: Array = main_j.get("docs", []) if main_j.get("docs", null) is Array else []
			for jd_v: Variant in main_jdocs:
				if jd_v is Dictionary:
					var jid_s: String = str((jd_v as Dictionary).get("_id", ""))
					if not jid_s.is_empty():
						seen_jids[jid_s] = true
			var supp_j: Dictionary = pack_supp["journal"] as Dictionary
			var extra_jdocs: Array = []
			for sjd_v: Variant in (supp_j.get("docs", []) if supp_j.get("docs", null) is Array else []):
				if sjd_v is Dictionary:
					var sjid: String = str((sjd_v as Dictionary).get("_id", ""))
					if not sjid.is_empty() and not seen_jids.has(sjid):
						seen_jids[sjid] = true
						extra_jdocs.append(sjd_v)
			if not extra_jdocs.is_empty():
				_merge_collection_into(out, "journal", {
					"ok": true,
					"docs": extra_jdocs,
					"sublevels": supp_j.get("sublevels", {}),
					"warnings": [],
					"parse_errors": 0,
				})

	return {"ok": true, "collections": out}


func _emit_collection_failure_diagnostics(collections: Dictionary, session: RefCounted) -> void:
	if session == null or not session.has_method("add_warning"):
		return
	var total_parse_errors: int = 0
	var seen_w: Dictionary = {}
	for cname: String in ["scenes", "actors", "folders", "journal", "users"]:
		var c_var: Variant = collections.get(cname, null)
		if not (c_var is Dictionary):
			continue
		var cd: Dictionary = c_var as Dictionary
		total_parse_errors += int(cd.get("parse_errors", 0))
		var cw_var: Variant = cd.get("warnings", [])
		if cw_var is Array:
			for w_v: Variant in cw_var as Array:
				var w_s: String = str(w_v).strip_edges()
				if not w_s.is_empty() and not seen_w.has(w_s):
					seen_w[w_s] = true
					session.add_warning(w_s)
	if total_parse_errors > 0:
		session.add_warning("集合解析共发现 %d 处解析错误，未能提取有效场景或角色数据。" % total_parse_errors)


func _u16_le(buf: PackedByteArray, off: int) -> int:
	return int(buf[off]) | (int(buf[off + 1]) << 8)


func _u32_le(buf: PackedByteArray, off: int) -> int:
	return (
		int(buf[off])
		| (int(buf[off + 1]) << 8)
		| (int(buf[off + 2]) << 16)
		| (int(buf[off + 3]) << 24)
	)


func _is_valid_utf8(bytes: PackedByteArray) -> bool:
	var n: int = bytes.size()
	var i: int = 0
	while i < n:
		var b0: int = bytes[i]
		if b0 <= 0x7F:
			i += 1
		elif (b0 & 0xE0) == 0xC0:
			if i + 1 >= n:
				return false
			var b1: int = bytes[i + 1]
			if (b1 & 0xC0) != 0x80:
				return false
			var cp2: int = ((b0 & 0x1F) << 6) | (b1 & 0x3F)
			if cp2 < 0x80:
				return false
			i += 2
		elif (b0 & 0xF0) == 0xE0:
			if i + 2 >= n:
				return false
			var b1e: int = bytes[i + 1]
			var b2e: int = bytes[i + 2]
			if (b1e & 0xC0) != 0x80 or (b2e & 0xC0) != 0x80:
				return false
			var cp3: int = ((b0 & 0x0F) << 12) | ((b1e & 0x3F) << 6) | (b2e & 0x3F)
			if cp3 < 0x800 or (cp3 >= 0xD800 and cp3 <= 0xDFFF):
				return false
			i += 3
		elif (b0 & 0xF8) == 0xF0:
			if i + 3 >= n:
				return false
			var b1f: int = bytes[i + 1]
			var b2f: int = bytes[i + 2]
			var b3f: int = bytes[i + 3]
			if (b1f & 0xC0) != 0x80 or (b2f & 0xC0) != 0x80 or (b3f & 0xC0) != 0x80:
				return false
			var cp4: int = ((b0 & 0x07) << 18) | ((b1f & 0x3F) << 12) | ((b2f & 0x3F) << 6) | (b3f & 0x3F)
			if cp4 < 0x10000 or cp4 > 0x10FFFF:
				return false
			i += 4
		else:
			return false
	return true


func _decode_zip_cd_name(fn_bytes: PackedByteArray) -> String:
	if fn_bytes.is_empty():
		return ""
	if _is_valid_utf8(fn_bytes):
		return fn_bytes.get_string_from_utf8()
	var out: String = ""
	for b: int in fn_bytes:
		out += char(b)
	return out


func _sum_zip_cd_uncompressed(zip_path: String) -> int:
	var f: FileAccess = FileAccess.open(zip_path, FileAccess.READ)
	if f == null:
		return -1
	var flen: int = int(f.get_length())
	if flen < 22:
		f.close()
		return -1
	var tail_len: int = mini(flen, 65557)
	f.seek(flen - tail_len)
	var tail: PackedByteArray = f.get_buffer(tail_len)
	var eocd_pos: int = -1
	for i: int in range(tail.size() - 22, -1, -1):
		if tail[i] == 0x50 and tail[i + 1] == 0x4B and tail[i + 2] == 0x05 and tail[i + 3] == 0x06:
			var comment_len: int = _u16_le(tail, i + 20)
			if i + 22 + comment_len == tail.size():
				eocd_pos = i
				break
	if eocd_pos < 0:
		f.close()
		return -1
	var cd_size: int = _u32_le(tail, eocd_pos + 12)
	var cd_offset: int = _u32_le(tail, eocd_pos + 16)
	if cd_size <= 0 or cd_offset < 0 or cd_offset + cd_size > flen or cd_size > 67108864:
		f.close()
		return -1
	f.seek(cd_offset)
	var cd: PackedByteArray = f.get_buffer(cd_size)
	f.close()
	if cd.size() != cd_size:
		return -1
	var total: int = 0
	var seen_norm_sizes: Dictionary = {}
	var seen_raw_sizes: Dictionary = {}
	var p: int = 0
	while p + 46 <= cd_size:
		if cd[p] != 0x50 or cd[p + 1] != 0x4B or cd[p + 2] != 0x01 or cd[p + 3] != 0x02:
			break
		var uncomp_sz: int = _u32_le(cd, p + 24)
		var fn_len: int = _u16_le(cd, p + 28)
		var ex_len: int = _u16_le(cd, p + 30)
		var cm_len: int = _u16_le(cd, p + 32)
		if p + 46 + fn_len + ex_len + cm_len > cd_size:
			break
		if uncomp_sz == 4294967295:
			return -1
		var raw_name: String = _decode_zip_cd_name(cd.slice(p + 46, p + 46 + fn_len))
		var fname: String = raw_name.replace("\\", "/")
		var is_junk: bool = fname.is_empty() or fname.ends_with("/")
		if not is_junk:
			var junk_parts: PackedStringArray = fname.split("/", false)
			for seg: String in junk_parts:
				if seg == "__MACOSX" or seg == ".DS_Store" or seg.begins_with("._"):
					is_junk = true
					break
		if not is_junk:
			var is_clean_valid: bool = false
			var norm_key: String = ""
			if not fname.begins_with("/") and not fname.contains(":"):
				var raw_parts: PackedStringArray = fname.split("/", false)
				var clean_parts: PackedStringArray = PackedStringArray()
				var has_unsafe: bool = false
				for seg: String in raw_parts:
					if seg == ".":
						continue
					if seg.is_empty() or seg == ".." or seg.contains(":"):
						has_unsafe = true
						break
					clean_parts.append(seg)
				if not has_unsafe and not clean_parts.is_empty():
					is_clean_valid = true
					norm_key = "/".join(clean_parts)
			if is_clean_valid:
				if seen_norm_sizes.has(norm_key):
					total -= int(seen_norm_sizes[norm_key])
				seen_norm_sizes[norm_key] = uncomp_sz
			else:
				if seen_raw_sizes.has(raw_name):
					total -= int(seen_raw_sizes[raw_name])
				seen_raw_sizes[raw_name] = uncomp_sz
			total += uncomp_sz
		p += 46 + fn_len + ex_len + cm_len
	return total


func _compute_zip_decoded_bytes(zip_path: String, source: RefCounted, open_res: Dictionary, session: RefCounted) -> Dictionary:
	var wj_bytes_v: Variant = open_res.get("world_json_bytes", PackedByteArray())
	var wj_len: int = (wj_bytes_v as PackedByteArray).size() if (wj_bytes_v is PackedByteArray) else 0
	var open_decoded: int = int(open_res.get("decoded_bytes", 0))
	if open_decoded > 0:
		return {"ok": true, "decoded_bytes": maxi(open_decoded, wj_len)}
	var fast_total: int = _sum_zip_cd_uncompressed(zip_path)
	if fast_total > 0:
		return {"ok": true, "decoded_bytes": maxi(fast_total, wj_len)}
	var total: int = 0
	var files: PackedStringArray = source.list_files("")
	for i: int in range(files.size()):
		if (i % 64) == 0 and session != null and session.is_cancelled():
			return {"ok": false, "reason": "cancelled"}
		var data: PackedByteArray = source.read_bytes(files[i])
		if source.has_method("get_last_read_error"):
			var read_err: String = str(source.get_last_read_error())
			if not read_err.is_empty():
				return {"ok": false, "reason": read_err}
		total += data.size()
	return {"ok": true, "decoded_bytes": maxi(total, wj_len)}


func _instantiate_shared_asset_store() -> Variant:
	if not ResourceLoader.exists(_SHARED_ASSET_STORE_PATH):
		return null
	var store_res: Variant = load(_SHARED_ASSET_STORE_PATH)
	if store_res is Script and (store_res as Script).can_instantiate():
		return (store_res as Script).new()
	return null


func inspect_import(path: String, options: Dictionary, host: RefCounted) -> Dictionary:
	var mod_load: Dictionary = _load_modules()
	if not bool(mod_load.get("ok", false)):
		return {"ok": false, "reason": str(mod_load.get("reason", "module_load_failed"))}
	var scripts: Dictionary = mod_load["scripts"]
	var sdk: RefCounted = (scripts["sdk"] as Script).new()

	var clean_options: Dictionary = _sanitize_options(options)
	var session = sdk.create_session(host, clean_options)
	if session.is_cancelled():
		var canc_init: Dictionary = session.err_cancelled()
		_dispose_pair(session, sdk)
		return canc_init

	var source_bytes: int = _read_file_length(path)
	if source_bytes < 0:
		var not_found_res: Dictionary = session.err_failed(_format_user_failure_reason("source_file_not_found"))
		_dispose_pair(session, sdk)
		return not_found_res

	session.report_progress("正在检查 FVTT 世界/地图包……")
	if session.is_cancelled():
		var canc0: Dictionary = session.err_cancelled()
		_dispose_pair(session, sdk)
		return canc0

	var source: RefCounted = (scripts["fvtt_source.gd"] as Script).new()
	var open_res: Dictionary = source.open(path)
	if not bool(open_res.get("ok", false)):
		var open_err: String = str(open_res.get("reason", "source_open_failed"))
		source.close()
		var err0: Dictionary = session.err_failed(_format_user_failure_reason(open_err))
		_dispose_pair(session, sdk)
		return err0
	if session.is_cancelled():
		source.close()
		var canc1: Dictionary = session.err_cancelled()
		_dispose_pair(session, sdk)
		return canc1

	var nedb: RefCounted = (scripts["fvtt_nedb.gd"] as Script).new()
	var snappy: RefCounted = (scripts["snappy.gd"] as Script).new()
	var leveldb: RefCounted = (scripts["fvtt_leveldb.gd"] as Script).new()
	var normalizer: RefCounted = (scripts["fvtt_normalizer.gd"] as Script).new()

	var world_json: Dictionary = open_res.get("world_json", {}) if open_res.get("world_json", null) is Dictionary else {}
	var col_wrap: Dictionary = _read_all_collections(source, nedb, leveldb, snappy, world_json, session)
	if not bool(col_wrap.get("ok", false)):
		source.close()
		var col_err: String = str(col_wrap.get("reason", "cancelled"))
		var col_out: Dictionary = session.err_cancelled() if (col_err == "cancelled" or session.is_cancelled()) else session.err_failed(_format_user_failure_reason(col_err))
		_dispose_pair(session, sdk)
		return col_out
	var collections: Dictionary = col_wrap["collections"]

	var norm_res: Dictionary = normalizer.normalize(world_json, collections, source, clean_options, null)
	if not bool(norm_res.get("ok", false)):
		_emit_collection_failure_diagnostics(collections, session)
		var norm_err: String = str(norm_res.get("reason", "normalize_failed"))
		source.close()
		var nfail: Dictionary = session.err_failed(_format_user_failure_reason(norm_err))
		_dispose_pair(session, sdk)
		return nfail
	if session.is_cancelled():
		source.close()
		var canc2: Dictionary = session.err_cancelled()
		_dispose_pair(session, sdk)
		return canc2

	var decoded_bytes: int = 0
	var skind: String = source.get_source_kind()
	if skind == "dir" or skind == "archive" or skind == "verify_probe":
		decoded_bytes = maxi(source_bytes, int(open_res.get("decoded_bytes", source_bytes)))
	else:
		var zip_sz_res: Dictionary = _compute_zip_decoded_bytes(path, source, open_res, session)
		if not bool(zip_sz_res.get("ok", false)):
			source.close()
			var sz_err: String = str(zip_sz_res.get("reason", "cancelled"))
			var sz_out: Dictionary = session.err_cancelled() if (sz_err == "cancelled" or session.is_cancelled()) else session.err_failed(_format_user_failure_reason(sz_err))
			_dispose_pair(session, sdk)
			return sz_out
		decoded_bytes = int(zip_sz_res.get("decoded_bytes", 0))

	source.close()
	if session.is_cancelled():
		var canc3: Dictionary = session.err_cancelled()
		_dispose_pair(session, sdk)
		return canc3

	var model: Dictionary = norm_res["model"]
	var world_meta: Dictionary = model.get("world_meta", {}) if model.get("world_meta", null) is Dictionary else {}
	var counts_override: Dictionary = model.get("inspect_counts", {}) if model.get("inspect_counts", null) is Dictionary else {}
	var download_remote: bool = bool(clean_options.get("download_remote_assets", true))
	var remote_assets: Dictionary = {}
	if download_remote and model.get("remote_assets", null) is Dictionary:
		remote_assets = model["remote_assets"]

	var result: Dictionary = session.ok_inspect(path, counts_override, remote_assets)
	var world_title: String = str(world_meta.get("title", "")).strip_edges()
	var world_id_m: String = str(world_meta.get("id", "")).strip_edges()
	var base_name: String = path.get_file().get_basename().strip_edges()
	var final_name: String = world_title if not world_title.is_empty() else (world_id_m if not world_id_m.is_empty() else (base_name if not base_name.is_empty() else "fvtt-world"))
	result["name"] = final_name
	result["source_bytes"] = source_bytes
	result["decoded_bytes"] = decoded_bytes
	result["unique_images"] = int(counts_override.get("images", 0))
	_dispose_pair(session, sdk)
	return result


func prepare_import(path: String, options: Dictionary, host: RefCounted) -> Dictionary:
	var mod_load: Dictionary = _load_modules()
	if not bool(mod_load.get("ok", false)):
		return {"ok": false, "reason": _format_user_failure_reason(str(mod_load.get("reason", "module_load_failed")))}
	var scripts: Dictionary = mod_load["scripts"]
	var sdk: RefCounted = (scripts["sdk"] as Script).new()

	var clean_options: Dictionary = _sanitize_options(options)
	var session = sdk.create_session(host, clean_options)
	if session.is_cancelled():
		var p_canc0: Dictionary = session.err_cancelled()
		_dispose_pair(session, sdk)
		return p_canc0
	if path.is_empty() or (not FileAccess.file_exists(path) and not DirAccess.dir_exists_absolute(path)):
		var p_nf: Dictionary = session.err_failed(_format_user_failure_reason("source_file_not_found"))
		_dispose_pair(session, sdk)
		return p_nf

	session.report_progress("正在后台解压并解析 FVTT 世界/地图包（大型包体约需数秒，请耐心等待）……")
	if session.is_cancelled():
		var p_canc1: Dictionary = session.err_cancelled()
		_dispose_pair(session, sdk)
		return p_canc1

	var source: RefCounted = (scripts["fvtt_source.gd"] as Script).new()
	var open_res: Dictionary = source.open(path)
	if not bool(open_res.get("ok", false)):
		var open_err: String = str(open_res.get("reason", "source_open_failed"))
		source.close()
		var p_open_err: Dictionary = session.err_failed(_format_user_failure_reason(open_err))
		_dispose_pair(session, sdk)
		return p_open_err
	if session.is_cancelled():
		source.close()
		var p_canc2: Dictionary = session.err_cancelled()
		_dispose_pair(session, sdk)
		return p_canc2

	if source.get_source_kind() == "dir":
		var mfile_label: String = "module.json" if (source.has_method("get_manifest_kind") and source.get_manifest_kind() == "module") else "world.json"
		session.add_warning("已从解压目录 %s 导入（宿主导入桥默认会将活动名显示为清单文件名，真实世界标题已保留在世界模块与场景盒子中）" % mfile_label)

	var nedb: RefCounted = (scripts["fvtt_nedb.gd"] as Script).new()
	var snappy: RefCounted = (scripts["snappy.gd"] as Script).new()
	var leveldb: RefCounted = (scripts["fvtt_leveldb.gd"] as Script).new()
	var normalizer: RefCounted = (scripts["fvtt_normalizer.gd"] as Script).new()
	var assets_helper: RefCounted = (scripts["fuvtt_assets.gd"] as Script).new()
	var sheet_builder: RefCounted = (scripts["fvtt_dnd_sheet_builder.gd"] as Script).new()
	var mapper: RefCounted = (scripts["fuvtt_mapper.gd"] as Script).new()
	if mapper.has_method("set_sheet_builder"):
		mapper.set_sheet_builder(sheet_builder)

	var store_inst: Variant = _instantiate_shared_asset_store()
	if store_inst != null:
		assets_helper.set_shared_asset_store(store_inst, false)
		mapper.set_shared_asset_store(store_inst, false)

	session.report_progress("正在读取场景与角色数据集合……")
	var world_json: Dictionary = open_res.get("world_json", {}) if open_res.get("world_json", null) is Dictionary else {}
	var col_wrap: Dictionary = _read_all_collections(source, nedb, leveldb, snappy, world_json, session)
	if not bool(col_wrap.get("ok", false)):
		source.close()
		assets_helper.set_shared_asset_store(null, false)
		mapper.set_shared_asset_store(null, false)
		var col_err2: String = str(col_wrap.get("reason", "cancelled"))
		var p_col_out: Dictionary = session.err_cancelled() if (col_err2 == "cancelled" or session.is_cancelled()) else session.err_failed(_format_user_failure_reason(col_err2))
		_dispose_pair(session, sdk)
		return p_col_out
	var collections: Dictionary = col_wrap["collections"]

	session.report_progress("正在校验并规范化世界数据……")
	var norm_res: Dictionary = normalizer.normalize(world_json, collections, source, clean_options, session)
	if not bool(norm_res.get("ok", false)):
		_emit_collection_failure_diagnostics(collections, session)
		var norm_err: String = str(norm_res.get("reason", "normalize_failed"))
		source.close()
		assets_helper.set_shared_asset_store(null, false)
		mapper.set_shared_asset_store(null, false)
		var p_norm_out: Dictionary = session.err_failed(_format_user_failure_reason(norm_err))
		_dispose_pair(session, sdk)
		return p_norm_out
	if session.is_cancelled():
		source.close()
		assets_helper.set_shared_asset_store(null, false)
		mapper.set_shared_asset_store(null, false)
		var p_canc3: Dictionary = session.err_cancelled()
		_dispose_pair(session, sdk)
		return p_canc3

	session.report_progress("正在构建 Fu VTT 场景盒子、角色面板与资源……")
	if session.is_cancelled():
		source.close()
		assets_helper.set_shared_asset_store(null, false)
		mapper.set_shared_asset_store(null, false)
		var p_canc4: Dictionary = session.err_cancelled()
		_dispose_pair(session, sdk)
		return p_canc4

	var builder = sdk.create_world_builder(null, 150.0)
	var map_res: Dictionary = mapper.map_to_world(
		norm_res["model"],
		builder,
		assets_helper,
		source,
		host,
		session,
		clean_options
	)
	if not bool(map_res.get("ok", false)):
		if mapper.has_method("rollback_entity_library"):
			mapper.rollback_entity_library()
		assets_helper.cleanup_published()
		source.close()
		assets_helper.set_shared_asset_store(null, false)
		mapper.set_shared_asset_store(null, false)
		var map_err: String = str(map_res.get("reason", "map_to_world_failed"))
		var p_map_out: Dictionary = session.err_cancelled() if (map_err == "cancelled" or session.is_cancelled()) else session.err_failed(_format_user_failure_reason(map_err))
		_dispose_pair(session, sdk, builder)
		return p_map_out

	if session.is_cancelled():
		if mapper.has_method("rollback_entity_library"):
			mapper.rollback_entity_library()
		assets_helper.cleanup_published()
		source.close()
		assets_helper.set_shared_asset_store(null, false)
		mapper.set_shared_asset_store(null, false)
		var p_canc5: Dictionary = session.err_cancelled()
		_dispose_pair(session, sdk, builder)
		return p_canc5

	source.close()
	var built_res: Dictionary = builder.build_result(
		int(map_res.get("source_records", 0)),
		int(map_res.get("merged_walls", 0))
	)
	assets_helper.set_shared_asset_store(null, false)
	mapper.set_shared_asset_store(null, false)
	_dispose_pair(session, sdk, builder)
	return built_res
