extends RefCounted
## No run data here. An empty path keeps test scenes entirely in memory.
const VERSION := 1
const PATH := "user://settings.json"
const DEFAULTS := {
	"schema_version": VERSION, "music": 60, "effects": 100, "muted": false,
	"shake": true, "auto_pause": true, "remember_speed": false, "speed": 1,
	"tutorial_seen": false,
}

var values := DEFAULTS.duplicate()
var path: String
var _read_only := false

func _init(filename := PATH) -> void:
	path = filename
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) == OK and _valid(json.data):
		for key in DEFAULTS:
			if json.data.has(key):
				values[key] = int(json.data[key]) if DEFAULTS[key] is int else json.data[key]
		return
	# Never overwrite the original if we cannot secure the backup.
	var absolute := ProjectSettings.globalize_path(path)
	_read_only = DirAccess.rename_absolute(absolute,absolute+".bak") != OK

func _valid(data: Variant) -> bool:
	if not data is Dictionary or not data.has("schema_version"):
		return false
	for key in DEFAULTS:
		if not data.has(key):
			continue
		var v: Variant = data[key]
		if DEFAULTS[key] is bool:
			if not v is bool:
				return false
		elif not (v is int or v is float) or not is_finite(v) or v != floor(v):
			return false
		elif key == "schema_version" and v != VERSION:
			return false
		elif key in ["music","effects"] and (v < 0 or v > 100):
			return false
		elif key == "speed" and v != 1 and v != 2:
			return false
	return true

func save() -> bool:
	if path.is_empty():
		return true
	if _read_only or not _valid(values):
		return false
	var absolute := ProjectSettings.globalize_path(path)
	var file := FileAccess.open(absolute+".tmp",FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(values,"\t"))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok and DirAccess.rename_absolute(absolute+".tmp",absolute) == OK
