extends RefCounted
## Local honours only. No run-state serialization, rewards or random draws.
## Empty path gives tests and previews a memory-only profile.
const Cards = preload("res://data/cards.gd")
const Journey = preload("res://data/campaign.gd")
const Watch = preload("res://sim/watch.gd")
const PATH := "user://profile.json"
const LIMIT := 20
const ENEMY_CODES := ["b","s","B","w","K"]
const MEDALS := {
	"first_fuse":["初试缝魂","完成首次合成"],
	"invite_win":["请君入瓮","邀敌并守住当夜"],
	"tooth_for_tooth":["以牙还牙","缝入从受邀敌军提取的能力"],
	"double_mutate":["双重异变","完成一次二次异变"],
	"interrupt_king":["断其锋芒","单局打断骨王蓄力两次"],
	"full_fire":["孤火长明","以 100 城火守住一夜"],
	"five_nights":["五夜守成","通关五夜远征"],
	"flawless_city":["孤城无伤","以零突破通关五夜远征"]
}
const EMPTY := {"schema_version":1,"cards":{},"relics":{},"enemies":{},"fusions":{},
	"rare":{},"medals":{},"history":[],"active":{}}
var data := EMPTY.duplicate(true)
var path: String
var failed := false
var recovered := false
var _blocked := false

func _init(file_path := PATH) -> void:
	path = file_path
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		_blocked = true
		failed = true
		return
	var json := JSON.new()
	var ok := file.get_length() <= 2097152 and json.parse(file.get_as_text()) == OK
	file.close()
	if ok and _valid(json.data):
		data = json.data
		return
	var absolute := ProjectSettings.globalize_path(path)
	if DirAccess.rename_absolute(absolute,absolute.get_basename()+".corrupt.bak") != OK:
		_blocked = true
		failed = true
		return
	recovered = true
	save()

func reset() -> bool:
	var previous := data
	data = EMPTY.duplicate(true)
	if save():
		return true
	data = previous
	return false

func save() -> bool:
	if path.is_empty() or _blocked:
		return not _blocked
	var dest := ProjectSettings.globalize_path(path)
	var tmp := dest+".tmp"
	var file := FileAccess.open(tmp,FileAccess.WRITE)
	failed = true
	if file == null:
		return false
	var ok := file.store_string(JSON.stringify(data))
	file.flush()
	ok = ok and file.get_error()==OK
	file.close()
	if ok:
		failed = DirAccess.rename_absolute(tmp,dest)!=OK
	return not failed

static func bodies() -> Array:
	return Cards.BUILDINGS + Cards.FIGHTER_CODES.keys()

static func abilities(body: String) -> Array:
	var result := Cards.PREFIX.keys()
	# Draft-only cards occur once per campaign and cannot donate to themselves.
	if body in Journey.NEW_CARDS:
		result.erase(body)
	return result

static func _number(value: Variant, minimum := 0, maximum := 2147483647) -> bool:
	return (value is float or value is int) and value>=minimum and value<=maximum and value==int(value)

static func _recipe(key: Variant, length: int) -> bool:
	if not key is String:
		return false
	var parts: PackedStringArray = key.split("/")
	if parts.size()!=length or parts[0] not in bodies() or parts[1] not in abilities(parts[0]):
		return false
	return length==2 or (parts[2] in abilities(parts[0]) and parts[1]!=parts[2])

static func _date(value: Variant) -> bool:
	if not value is String or value.length()!=10:
		return false
	var parts: PackedStringArray = value.split("-")
	if parts.size()!=3 or parts[0].length()!=4 or parts[1].length()!=2 or parts[2].length()!=2:
		return false
	for part in parts:
		if not part.is_valid_int() or part.begins_with("+"):
			return false
	return parts[1].to_int() in range(1,13) and parts[2].to_int() in range(1,32)

static func _valid_run(row: Variant) -> bool:
	if not row is Dictionary or not _number(row.get("seed")) or not row.get("campaign") is bool:
		return false
	if not row.get("won") is bool or not _number(row.get("night"),1,5 if row.campaign else 2):
		return false
	if not _date(row.get("date")) or not _number(row.get("seconds")) or not _number(row.get("kills")):
		return false
	if not row.get("relics") is Array or row.relics.size()>4 or not row.get("stars") is Array or row.stars.size()>3:
		return false
	for relic in row.relics:
		if not relic is String or not Journey.RELICS.has(relic):
			return false
	for key in row.stars:
		if not _recipe(key,2) and not _recipe(key,3):
			return false
	return true

func _valid(raw: Variant) -> bool:
	if not raw is Dictionary or not _number(raw.get("schema_version"),1,1):
		return false
	for key in ["cards","relics","enemies","medals","fusions","rare","active"]:
		if not raw.get(key) is Dictionary:
			return false
	var pools := {"cards":Cards.NAMES.keys(),"relics":Journey.RELICS.keys(),"enemies":ENEMY_CODES}
	for group in pools:
		for key in raw[group]:
			if key not in pools[group] or not raw[group][key] is bool or not raw[group][key]:
				return false
	for group in ["fusions","rare"]:
		for key in raw[group]:
			if not _recipe(key,2 if group=="fusions" else 3) or not _number(raw[group][key],1):
				return false
	for key in raw.medals:
		if not MEDALS.has(key) or not _date(raw.medals[key]):
			return false
	if not raw.get("history") is Array or raw.history.size()>LIMIT:
		return false
	for row in raw.history:
		if not _valid_run(row):
			return false
	var active: Dictionary = raw.active
	if active.is_empty():
		return true
	if not _number(active.get("seed")) or not active.get("campaign") is bool or not active.get("finished") is bool:
		return false
	if not active.get("earned") is Array or active.earned.size()>MEDALS.size() or not active.get("nights") is Dictionary:
		return false
	for key in active.earned:
		if not key is String or not raw.medals.has(key):
			return false
	for key in active.nights:
		var report: Variant = active.nights[key]
		if key not in ["1","2","3","4","5"] or not report is Dictionary:
			return false
		for field in ["kills","tick","breaches","interrupts"]:
			if not _number(report.get(field)):
				return false
	return true

func _seen(group: String, key: String) -> void:
	if not data[group].has(key):
		data[group][key] = true
		save()

func record_card_seen(key: String) -> void:
	if Cards.NAMES.has(key):
		_seen("cards",key)

func record_relic_seen(key: String) -> void:
	if Journey.RELICS.has(key):
		_seen("relics",key)

func record_enemy_seen(code: String) -> void:
	if code in ENEMY_CODES:
		_seen("enemies",code)

func begin_run(seed_value: int, campaign: bool) -> void:
	data.active = {"seed":seed_value,"campaign":campaign,"nights":{},"earned":[],"finished":false}
	save()

func _unlock(key: String) -> void:
	if data.medals.has(key):
		return
	data.medals[key] = Time.get_date_string_from_system()
	if not data.active.is_empty():
		data.active.earned.append(key)

func record_fusion(body: String, first: String, second := "", extracted := false) -> void:
	var key := body+"/"+first
	var group := "fusions"
	if second!="":
		group = "rare"
		key += "/"+second
	if not _recipe(key,2 if second=="" else 3):
		return
	data[group][key] = int(data[group].get(key,0))+1
	for kind in key.split("/"):
		data.cards[kind] = true
	_unlock("first_fuse")
	if extracted:
		_unlock("tooth_for_tooth")
	if second!="":
		_unlock("double_mutate")
	save()

func record_night_clear(report: Dictionary) -> void:
	if report.offer_id>=0:
		_unlock("invite_win")
	if report.fire==Watch.FIRE_MAX:
		_unlock("full_fire")
	if not data.active.is_empty():
		_store_night(report)
	save()

func _store_night(report: Dictionary) -> void:
	data.active.nights[str(report.night)] = {"kills":report.kills,"tick":report.tick,
		"breaches":report.breaches,"interrupts":report.interrupts}

func record_run_finish(report: Dictionary, won: bool, stars: Array, relics: Array) -> Array[String]:
	var newly_unlocked: Array[String] = []
	var active: Dictionary = data.active
	if active.is_empty():
		return newly_unlocked
	if not active.finished:
		_store_night(report)
		var totals := {"kills":0,"tick":0,"breaches":0,"interrupts":0}
		for row in active.nights.values():
			for key in totals:
				totals[key] += int(row[key])
		if active.campaign and totals.interrupts>=2:
			_unlock("interrupt_king")
		if won and active.campaign and report.night==Journey.NIGHTS:
			_unlock("five_nights")
			if totals.breaches==0 and active.nights.size()==Journey.NIGHTS:
				_unlock("flawless_city")
		data.history.push_front({"date":Time.get_date_string_from_system(),"seed":active.seed,
			"campaign":active.campaign,"won":won,"night":report.night,"seconds":totals.tick/Watch.HZ,
			"kills":totals.kills,"stars":stars.slice(-3),"relics":relics.duplicate()})
		if data.history.size()>LIMIT:
			data.history.pop_back()
		active.finished = true
		save()
	newly_unlocked.assign(active.earned)
	return newly_unlocked

# Called only on transitions. Capture the visible draft, never the hidden next roll.
func observe(s: Watch) -> void:
	for row in s.cards.values():
		record_card_seen(row.kind)
	for key in s.relics:
		record_relic_seen(key)
	if s.phase!=Watch.Phase.WON:
		return
	var loot := s.loot()
	if not loot.is_empty() and not loot.claimed:
		record_card_seen(loot.kind)
		return
	if s.chosen_card=="":
		for key in s.card_choices():
			record_card_seen(key)
	elif s.chosen_relic=="":
		for key in s.relic_choices():
			record_relic_seen(key)

func resume(s: Watch) -> void:
	var active: Dictionary = data.active
	var final_report := s.is_final() and s.phase==Watch.Phase.WON
	if active.is_empty() or active.seed!=s.run_seed or active.campaign!=s.is_campaign or (active.finished and not final_report):
		begin_run(s.run_seed,s.is_campaign)
	for report in s.history():
		_store_night(report)
	observe(s)

func settle(s: Watch) -> Array[String]:
	var won := s.phase==Watch.Phase.WON
	var report := s._night_report()
	if won:
		record_night_clear(report)
		observe(s)
		if not s.is_final():
			return []
	var stars := []
	for row in s.cards.values():
		if row.ability!="":
			stars.append(row.kind+"/"+row.ability+("/"+row.secondary if row.secondary!="" else ""))
	return record_run_finish(report,won,stars,s.relics)
