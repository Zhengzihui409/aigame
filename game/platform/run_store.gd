extends RefCounted
## A journal with two independent files. Never replace the most recent valid turn.
## Integer IDs, RNG state and sub-tick floats survive the roundtrip unchanged.
const MAGIC := 0x4e575303
const MAX_BYTES := 2097152
const HEADER_SIZE := 4 + 4 + 32
const FORMAT := 1

var prefix: String
var recovered := false
var broken := false
var _current := -1
var _revision := 0

func _init(path: String = "user://night-03") -> void:
	prefix = path

func _digest(data: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish()

func _file(index: int) -> String:
	return "%s-%d.sav" % [prefix, index]

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() <= HEADER_SIZE or file.get_length() > MAX_BYTES + HEADER_SIZE:
		return {}
	if file.get_32() != MAGIC:
		return {}
	var size := file.get_32()
	if size != file.get_length() - HEADER_SIZE:
		return {}
	var digest := file.get_buffer(32)
	var bytes := file.get_buffer(size)
	if bytes.size() != size or _digest(bytes) != digest:
		return {}
	var value: Variant = bytes_to_var(bytes)
	if not value is Dictionary or value.get("format") != FORMAT:
		return {}
	if not value.get("serial") is int or value.serial <= 0 or not value.get("state") is Dictionary:
		return {}
	return value

func load_latest(validate: Callable = Callable()) -> Dictionary:
	var rows: Array[Dictionary] = []
	var rejected := false
	for slot in 2:
		var row := _read(_file(slot))
		if row.is_empty():
			rejected = rejected or FileAccess.file_exists(_file(slot))
			continue
		row.slot = slot
		rows.append(row)
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.serial > b.serial)
	_current = -1
	_revision = 0
	broken = false
	recovered = false
	for row in rows:
		_revision = maxi(_revision, row.serial)
		if row.state.is_empty() or not validate.is_valid() or validate.call(row.state):
			_current = row.slot
			recovered = rejected and not row.state.is_empty()
			return row.state
		rejected = true
	broken = rejected
	return {}

func save(state: Dictionary) -> bool:
	var target := 1 if _current == 0 else 0
	var path := _file(target)
	var tmp := path + ".tmp"
	var bytes := var_to_bytes({"format":FORMAT,"serial":_revision + 1,"state":state})
	if bytes.size() > MAX_BYTES:
		return false
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_32(MAGIC)
	file.store_32(bytes.size())
	file.store_buffer(_digest(bytes))
	file.store_buffer(bytes)
	file.flush()
	var result := file.get_error()
	file.close()
	if result != OK or _read(tmp).get("serial", -1) != _revision + 1:
		return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) != OK:
		return false
	_current = target
	_revision += 1
	broken = false
	recovered = false
	return true

func finish() -> bool:
	# Tombstones keep an older backup from reviving an already finished run.
	return save({}) and save({})
