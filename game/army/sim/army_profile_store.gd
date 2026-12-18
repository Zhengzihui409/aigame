extends RefCounted
## 独立于战局存档。前 32 字节为后续二进制 Variant 的 SHA-256，禁止反序列化对象。
const C = preload("res://army/data/config.gd")
const Starters = preload("res://army/data/starters.gd")
const Units = preload("res://army/data/units.gd")
const Organs = preload("res://army/data/organs.gd")
const Lords = preload("res://army/data/lords.gd")
const PREFIX := "user://army-meta-profile-"
const MAX_BYTES := 16 * 1024 * 1024
const DIGEST_BYTES := 32


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish()


static func _same_fields(value: Variant, shape: Dictionary) -> bool:
	if not value is Dictionary:
		return false
	for field in shape:
		if typeof(value.get(field)) != typeof(shape[field]):
			return false
	return true


static func _valid_receipt(receipt: Variant) -> bool:
	return _same_fields(receipt, {"new_units":[], "new_organs":[], "new_enemies":[],
		"new_creations":[], "new_unlocks":[], "new_medals":[]}) and receipt.get("new_lords", []) is Array \
		and receipt.get("new_difficulties", []) is Array and C.DIFFICULTIES.has_all(receipt.get("new_difficulties", []))


static func _valid(data: Dictionary, schema: Dictionary) -> bool:
	if not data.get("precise",true) is bool:
		return false
	if not _same_fields(data, schema) or not _same_fields(data.discoveries, schema.discoveries) \
			or not _same_fields(data.stats, schema.stats):
		return false
	if "default" not in data.unlocked_starters or data.selected_starter not in data.unlocked_starters \
			or not Starters.DEF.has_all(data.unlocked_starters) or not Starters.medals().has_all(data.medals):
		return false
	if "normal" not in data.unlocked_difficulties or data.selected_difficulty not in data.unlocked_difficulties \
			or not C.DIFFICULTIES.has_all(data.unlocked_difficulties):
		return false
	if not Lords.DEFS.has_all(data.unlocked_lords) or data.selected_lord not in data.unlocked_lords:
		return false
	for kind in data.discoveries.units:
		if kind not in Units.PLAYABLE:
			return false
	if not Organs.DEFS.has_all(data.discoveries.organs):
		return false
	for kind in data.discoveries.enemies:
		var counts = data.discoveries.enemies[kind]
		if (kind != "boss_monarch" and not Units.REMAINS.has(kind)) \
				or not _same_fields(counts, {"seen":0, "kills":0}) or counts.seen < counts.kills or counts.kills < 0:
			return false
	for key in data.creations:
		var entry = data.creations[key]
		if not _same_fields(entry, {"key":"", "kind":"", "name":"", "native":"", "organs":[],
				"grafts_list":[], "first_run_id":"", "first_seed":0, "first_wave":0, "created_count":0}) \
				or key != entry.key or entry.kind not in Units.PLAYABLE or not Organs.DEFS.has_all(entry.organs):
			return false
	if data.stats.total_runs != data.settled_runs.size() or data.stats.wins + data.stats.losses != data.stats.total_runs:
		return false
	for record in data.runs:
		if not _valid_receipt(record) or not _same_fields(record, {"run_id":"", "seed":0, "starter_id":"",
				"outcome":"", "waves_cleared":0, "total_ticks":0, "kills":0, "gate_hp":0, "lineup":[]}) \
				or record.run_id not in data.settled_runs:
			return false
		if record.get("rules_version",10) not in [8,9,10,C.SUPPLY_RULES,C.FLAG_RULES,C.TACTICS_RULES,C.FIELD_RULES]:
			return false
		if not record.get("furnace_built", false) is bool or not record.get("bosses_defeated", []) is Array \
				or not C.DIFFICULTIES.has(record.get("difficulty","normal")):
			return false
		for kind in record.get("bosses_defeated", []):
			if kind not in Units.BOSSES:
				return false
		for card in record.lineup:
			if not _same_fields(card, {"lane":0, "kind":"", "name":"", "organs":[]}):
				return false
	for progress in data.pending.values():
		if not _same_fields(progress, {"created_ids":[], "seen_waves":[], "receipt":{}}) \
				or not _valid_receipt(progress.receipt):
			return false
	for receipt in data.earlier_findings.values():
		if not _valid_receipt(receipt):
			return false
	return true


static func _failure(reason: String) -> Dictionary:
	return {"ok":false, "reason":reason, "data":{}, "recovered":false}


static func _read(path: String, schema: Dictionary) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _failure("missing")
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return _failure("io")
	var size := f.get_length()
	if size < DIGEST_BYTES + 8 or size > MAX_BYTES:
		return _failure("corrupt")
	var digest := f.get_buffer(DIGEST_BYTES)
	var bytes := f.get_buffer(size - DIGEST_BYTES)
	f.close()
	if bytes.size() != size - DIGEST_BYTES or digest != _digest(bytes):
		return _failure("corrupt")
	var data = bytes_to_var(bytes)
	if not data is Dictionary or not data.has("schema_version"):
		return _failure("corrupt")
	if data.schema_version != schema.schema_version:
		return _failure("incompatible")
	# schema 1 早期预留了空数组，部分老档完全没有领主字段。
	data.get_or_add("unlocked_difficulties", ["normal"])
	data.get_or_add("selected_difficulty", "normal")
	data.get_or_add("selected_lord", Lords.DEFAULT)
	var lords = data.get_or_add("unlocked_lords", [])
	if lords is Array and Lords.DEFAULT not in lords:
		lords.push_front(Lords.DEFAULT)
	if not _valid(data, schema):
		return _failure("corrupt")
	return {"ok":true, "reason":"", "data":data, "recovered":false}


static func _stage(path: String, data: Dictionary, schema: Dictionary) -> bool:
	var bytes := var_to_bytes(data)
	if bytes.size() + DIGEST_BYTES > MAX_BYTES:
		return false
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f:
		return false
	f.store_buffer(_digest(bytes))
	f.store_buffer(bytes)
	f.close()
	var check := _read(tmp, schema)
	return check.ok and check.data == data


static func _preserve_bad(path: String) -> bool:
	var bad := path + ".bad"
	if FileAccess.file_exists(bad):
		if DirAccess.rename_absolute(bad, bad + ".%d" % Time.get_ticks_usec()) != OK:
			return false
	return DirAccess.rename_absolute(path, bad) == OK


static func save(data: Dictionary, slot: String, schema: Dictionary) -> bool:
	if not slot.is_valid_identifier() or data.get("schema_version") != schema.schema_version:
		return false
	var path := PREFIX + slot + ".save"
	var old := _read(path, schema)
	if old.reason in ["incompatible","io"] or _read(path + ".bak", schema).reason in ["incompatible","io"]:
		return false
	if not _stage(path, data, schema):
		return false
	if old.ok and DirAccess.rename_absolute(path, path + ".bak") != OK:
		return false
	if old.reason == "corrupt" and not _preserve_bad(path):
		return false
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


static func load_profile(slot: String, schema: Dictionary) -> Dictionary:
	if not slot.is_valid_identifier():
		return _failure("invalid_slot")
	var path := PREFIX + slot + ".save"
	var main := _read(path, schema)
	if main.reason not in ["missing", "corrupt"]:
		return main
	var backup := _read(path + ".bak", schema)
	if not backup.ok:
		return backup if backup.reason != "missing" else main
	# 修复主档时始终保留最后一份有效备份。只读环境仍可继续使用内存中的回退档。
	if _stage(path, backup.data, schema) and (main.reason == "missing" or _preserve_bad(path)):
		DirAccess.rename_absolute(path + ".tmp", path)
	backup.recovered = true
	return backup
