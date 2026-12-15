extends RefCounted
## 仅处理军团战局。二进制 Variant 保留整数键和浮点精度，不允许反序列化对象。
const Battle = preload("res://army/sim/army_battle.gd")
const Campaign = preload("res://army/sim/army_campaign.gd")
const PREFIX := "user://army-fog-"
const SCHEMA_VERSION := Campaign.VERSION
const MAX_BYTES := 16 * 1024 * 1024 # 字节，异常文件拒读


static func _path(slot: String) -> String:
	return PREFIX + slot + ".save" if slot.is_valid_identifier() else ""


static func _valid(snapshot: Dictionary) -> bool:
	# 保留单波实验的读写入口，禁止两种模式相互覆盖。
	if snapshot.has("schema_version"):
		return Campaign.new().restore(snapshot)
	return Battle.new().restore(snapshot)


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "missing"}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 40 or f.get_length() > MAX_BYTES:
		return {"ok": false, "reason": "corrupt"}
	var digest := f.get_buffer(32)
	var data := f.get_buffer(f.get_length() - 32)
	f.close()
	if _digest(data) != digest:
		return {"ok": false, "reason": "corrupt"}
	var payload = bytes_to_var(data)
	if not payload is Dictionary or not payload.has("schema_version"):
		return {"ok": false, "reason": "corrupt"}
	if payload.schema_version != SCHEMA_VERSION:
		return {"ok": false, "reason": "incompatible"}
	if not payload.get("snapshot") is Dictionary or not _valid(payload.snapshot):
		return {"ok": false, "reason": "incompatible"}
	return {"ok": true, "reason": "", "snapshot": payload.snapshot, "recovered": false}


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish()


static func save(snapshot: Dictionary, slot := "run") -> bool:
	var path := _path(slot)
	if path == "" or not _valid(snapshot):
		return false
	var old := _read(path)
	if old.reason == "incompatible":
		if not FileAccess.file_exists(path + ".incompatible.bak"):
			DirAccess.copy_absolute(path, path + ".incompatible.bak")
		return false
	if old.ok and old.snapshot.has("schema_version") != snapshot.has("schema_version"):
		return false
	if not old.ok and _read(path + ".bak").reason == "incompatible":
		return false
	var data := var_to_bytes({"schema_version": SCHEMA_VERSION, "snapshot": snapshot})
	if data.size() + 32 > MAX_BYTES:
		return false
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f:
		return false
	f.store_buffer(_digest(data))
	f.store_buffer(data)
	f.close()
	if not _read(tmp).ok:
		return false
	if old.ok:
		if DirAccess.rename_absolute(path, path + ".bak") != OK:
			return false
	elif old.reason == "corrupt":
		if DirAccess.rename_absolute(path, path + ".bad") != OK:
			return false
	return DirAccess.rename_absolute(tmp, path) == OK


static func load_run(slot := "run") -> Dictionary:
	var path := _path(slot)
	if path == "":
		return {"ok": false, "reason": "invalid_slot"}
	var result := _read(path)
	if not result.ok and result.reason != "incompatible":
		var backup := _read(path + ".bak")
		if backup.ok:
			backup.recovered = true
			return backup
	return result
