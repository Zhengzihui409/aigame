extends RefCounted
## 军团版长期档案。所有操作仅改内存，由调用方在操作边界显式 save。
const C = preload("res://army/data/config.gd")
const Units = preload("res://army/data/units.gd")
const Organs = preload("res://army/data/organs.gd")
const Starters = preload("res://army/data/starters.gd")
const Lords = preload("res://army/data/lords.gd")
const Campaign = preload("res://army/sim/army_campaign.gd")
const Storage = preload("res://army/sim/army_profile_store.gd")
const SCHEMA_VERSION := 1
const MAX_RUNS := 30
const PREFIX := Storage.PREFIX
const MAX_BYTES := Storage.MAX_BYTES

var d := initial_data()
var data: Dictionary:
	get: return d


static func initial_data() -> Dictionary:
	return {"schema_version":SCHEMA_VERSION, "selected_starter":"default",
		"unlocked_difficulties":["normal"], "selected_difficulty":"normal",
		"unlocked_starters":["default"], "unlocked_chapters":["fog_valley"],
		"unlocked_lords":[Lords.DEFAULT], "selected_lord":Lords.DEFAULT, "unlocked_blueprints":[],
		"discoveries":{"units":["skeleton","spider"], "organs":["bone_marrow","web_silk"], "enemies":{}},
		"creations":{}, "medals":[], "runs":[], "settled_runs":[],
		"stats":{"total_runs":0, "wins":0, "losses":0, "best_wave":0, "total_kills":0, "total_creations":0},
		"pending":{}, "earlier_findings":{}}


func select_starter(starter_id: String) -> bool:
	if starter_id not in d.unlocked_starters or not Starters.DEF.has(starter_id):
		return false
	d.selected_starter = starter_id
	return true


func has_starter_choice() -> bool:
	return d.unlocked_starters.size() > 1


func select_difficulty(diff: String) -> bool:
	if diff not in d.unlocked_difficulties or not C.DIFFICULTIES.has(diff):
		return false
	d.selected_difficulty = diff
	return true


func select_lord(lord_id: String) -> bool:
	if lord_id not in d.unlocked_lords or not Lords.DEFS.has(lord_id):
		return false
	d.selected_lord = lord_id
	return true


static func creation_key(kind: String, grafts_or_organs: Variant) -> String:
	if kind not in Units.PLAYABLE:
		return ""
	var ids = grafts_or_organs.keys() if grafts_or_organs is Dictionary else grafts_or_organs
	if not ids is Array and not ids is PackedStringArray:
		return ""
	var parts: Array[String] = []
	for id in ids:
		if not Organs.DEFS.has(id):
			return ""
		if id != Units.DEFS[kind].native and id not in parts:
			parts.append(id)
	parts.sort()
	return "" if parts.is_empty() else kind + "|" + ",".join(parts)


static func _receipt() -> Dictionary:
	return {"new_units":[], "new_organs":[], "new_enemies":[],
		"new_creations":[], "new_unlocks":[], "new_difficulties":[], "new_lords":[], "new_medals":[]}


# 去重游标与发现本身同档保存。即使两次落盘之间中断，也不信任战局里的旧回执。
func _progress(run_id: String) -> Dictionary:
	return d.pending.get_or_add(run_id, {"created_ids":[], "seen_waves":[], "receipt":_receipt()})


static func _grant(owned: Array, additions: Array, id: String) -> void:
	if id not in owned:
		owned.append(id)
		additions.append(id)


func _discover_card(kind: String, organs: Array, receipt: Dictionary) -> void:
	_grant(d.discoveries.units, receipt.new_units, kind)
	for id in organs:
		_grant(d.discoveries.organs, receipt.new_organs, id)


func record_creation(card_resolved: Dictionary, run_id: String, run_seed: int, wave_index: int) -> bool:
	if run_id.is_empty() or run_id in d.settled_runs or wave_index < 1:
		return false
	if not card_resolved.get("name") is String or card_resolved.get("kind") not in Units.PLAYABLE:
		return false
	var kind: String = card_resolved.kind
	var key := creation_key(kind, card_resolved.get("organs", []))
	var native: String = Units.DEFS[kind].native
	if key.is_empty() or not card_resolved.organs is Array or native not in card_resolved.organs:
		return false
	var progress := _progress(run_id)
	var id: String = card_resolved.get("id", "")
	if id != "":
		# 回退到较早的战局备份后，下一张卡可能复用编号却造出了别的兵种。
		var event := id + "|" + key
		if event in progress.created_ids:
			return false
		progress.created_ids.append(event)
	var receipt: Dictionary = progress.receipt
	var organs: Array = card_resolved.organs.duplicate()
	_discover_card(kind, organs, receipt)
	d.stats.total_creations += 1
	if d.creations.has(key):
		d.creations[key].created_count += 1
		return false
	var grafts := organs.duplicate()
	grafts.erase(native)
	d.creations[key] = {"key":key, "kind":kind, "name":card_resolved.name, "native":native,
		"organs":organs, "grafts_list":grafts, "first_run_id":run_id, "first_seed":run_seed,
		"first_wave":wave_index, "created_count":1}
	receipt.new_creations.append(key)
	_grant(d.medals, receipt.new_medals, "first_graft")
	if kind == "archer":
		_grant(d.medals, receipt.new_medals, "archer_fusion")
	if d.creations.size() >= 3:
		_grant(d.medals, receipt.new_medals, "collector_3")
	if d.creations.size() >= Lords.DEFS.stitcher.creations:
		_grant(d.unlocked_lords, receipt.new_lords, "stitcher")
	return true


func _sync_enemies(meta: Dictionary, progress: Dictionary) -> void:
	for wave in meta.seen_waves:
		# V0.7 的整数游标只与经典波号等价，不能吞掉新章节同号的第一波。
		var key: String = "classic:%d" % wave if wave is int else wave
		if key in progress.seen_waves or (key.begins_with("classic:") and key.get_slice(":", 1).to_int() in progress.seen_waves):
			continue
		var counts: Dictionary = meta.enemy_waves[wave]
		for kind in counts.seen:
			if not d.discoveries.enemies.has(kind):
				d.discoveries.enemies[kind] = {"seen":0, "kills":0}
				progress.receipt.new_enemies.append(kind)
			var enemy: Dictionary = d.discoveries.enemies[kind]
			enemy.seen += counts.seen[kind]
			enemy.kills += counts.kills.get(kind, 0)
		progress.seen_waves.append(key)


func _unlock(receipt: Dictionary, condition: String) -> void:
	for id in Starters.DEF:
		if Starters.DEF[id].requires == condition:
			_grant(d.unlocked_starters, receipt.new_unlocks, id)


func sync_campaign_progress(run_data: Dictionary) -> Dictionary:
	var delta := _receipt()
	delta.changed = false
	var run_id: String = run_data.get("run_id", "")
	if run_id.is_empty() or run_id in d.settled_runs:
		return delta
	var tracked: bool = d.pending.has(run_id)
	var progress := _progress(run_id)
	var receipt: Dictionary = progress.receipt
	var before := receipt.duplicate(true)
	var previous_waves: int = progress.seen_waves.size()
	var previous_count: int = d.stats.total_creations
	var meta: Dictionary = run_data.meta_log
	for card in run_data.city.cards.values():
		_discover_card(card.kind, [Units.DEFS[card.kind].native] + card.grafts.keys(), receipt)
	for part in run_data.city.materials.values():
		# 启程材料留在本局，真正缝魂后才随造物登记。
		if part.get("source") == Campaign.Opening.MATERIAL:
			continue
		_grant(d.discoveries.organs, receipt.new_organs, part.organ)
	for card in meta.created:
		record_creation(card, run_id, run_data.run_seed, card.wave_index)
	_sync_enemies(meta, progress)
	if meta.archer_fused_cleared:
		_unlock(receipt, "archer_fused_cleared")
	if meta.in_battle_built_barrack:
		_grant(d.medals, receipt.new_medals, "third_barrack")
	for field in before:
		delta[field] = receipt[field].slice(before[field].size())
	delta.changed = before != receipt or previous_waves != progress.seen_waves.size() \
		or previous_count != d.stats.total_creations
	if not tracked and not delta.changed:
		d.pending.erase(run_id)
		return delta
	meta.profile_receipt = receipt.duplicate(true)
	return delta


static func _record(run: Dictionary, receipt: Dictionary) -> Dictionary:
	var win: bool = run.phase == Campaign.CAMPAIGN_WIN
	var record := {"run_id":run.run_id, "rules_version":run.rules_version, "seed":run.run_seed, "starter_id":run.starter_id, "lord_id":run.lord_id,
		"outcome":"win" if win else "loss", "waves_cleared":run.history.size() - int(not win),
		"total_ticks":run.report.total_ticks, "kills":run.report.kills, "gate_hp":run.city.gate_hp,
		"lineup":[]}
	record.merge(Campaign.route_summary(run))
	record.merge(Campaign.achievements(run))
	for row in run.report.lineup:
		if not row.card.is_empty():
			record.lineup.append({"lane":row.lane, "kind":row.card.kind, "name":row.card.name,
				"organs":row.card.organs.duplicate()})
	record.merge(receipt.duplicate(true))
	return record


static func _summary(run: Dictionary, record: Dictionary, already_settled: bool) -> Dictionary:
	var receipt := _receipt()
	for field in receipt:
		receipt[field] = record[field].duplicate()
	run.meta_log.profile_receipt = receipt.duplicate(true)
	receipt.already_settled = already_settled
	receipt.record = record.duplicate(true)
	return receipt


func chapter_clears(id: String) -> int:
	# Schema 1 predates chapters. Only the monument is capped at thirty runs.
	var counts = d.stats.get("chapter_wins",{})
	if counts is Dictionary and counts.get(id) is int:
		return counts[id]
	var total := 0
	for record in d.runs:
		if record.get("chapter_id","")==id and record.outcome=="win":
			total += 1
	return total


func settle_campaign(run_data: Dictionary) -> Dictionary:
	var id: String = run_data.get("run_id", "")
	if id.is_empty() or run_data.get("phase") not in [Campaign.CAMPAIGN_WIN, Campaign.CAMPAIGN_LOSS]:
		return {}
	if id in d.settled_runs:
		for previous in d.runs:
			if previous.run_id == id:
				return _summary(run_data, previous, true)
		# 纪念碑只留 30 局。更早的同一终局仍可用原战报和首次发现清单重建摘要。
		var previous := _record(run_data, d.earlier_findings.get(id, _receipt()))
		return _summary(run_data, previous, true)
	sync_campaign_progress(run_data)
	var receipt: Dictionary = _progress(id).receipt
	if run_data.phase == Campaign.CAMPAIGN_WIN:
		_unlock(receipt, "fog_clear")
		_grant(d.unlocked_lords, receipt.new_lords, "harbinger")
		_grant(d.medals, receipt.new_medals, "fog_clear")
		if run_data.city.gate_hp == C.GATE_HP:
			_grant(d.medals, receipt.new_medals, "flawless_gate")
		if run_data.get("chapter_id") == "fog_valley" and run_data.mode == Campaign.CHAPTER:
			_grant(d.unlocked_difficulties, receipt.new_difficulties, "blood_moon")
			var slain := 0
			for kind in Units.STAGE_BOSSES:
				if d.discoveries.enemies.get(kind, {}).get("kills", 0) > 0:
					slain += 1
			if slain >= 2:
				_grant(d.medals, receipt.new_medals, "stage_hunter")
			if run_data.city.get("furnace_mana", 0) > 0:
				_grant(d.medals, receipt.new_medals, "furnace_master")
	var record := _record(run_data, receipt)
	var stats: Dictionary = d.stats
	stats.total_runs += 1
	stats.wins += int(record.outcome == "win")
	if record.mode == Campaign.CHAPTER and record.outcome == "win":
		if not stats.get("chapter_wins") is Dictionary:
			stats.chapter_wins = {}
		stats.chapter_wins[record.chapter_id] = chapter_clears(record.chapter_id) + 1
	stats.losses += int(record.outcome == "loss")
	stats.best_wave = maxi(stats.best_wave, record.waves_cleared)
	stats.total_kills += record.kills
	d.runs.push_front(record)
	if d.runs.size() > MAX_RUNS:
		var oldest: Dictionary = d.runs.pop_back()
		var findings := _receipt()
		for field in findings:
			findings[field] = oldest[field]
		if findings != _receipt():
			d.earlier_findings[oldest.run_id] = findings
	d.settled_runs.append(id)
	d.pending.erase(id)
	return _summary(run_data, record, false)


func atlas_counts() -> Dictionary:
	var found: Dictionary = d.discoveries
	return {"units":found.units.size(), "organs":found.organs.size(), "enemies":found.enemies.size(),
		"discovered":found.units.size() + found.organs.size() + found.enemies.size(),
		"total":Units.PLAYABLE.size() + Organs.DEFS.size() + Units.ENEMIES.size()}


func codex_summary() -> Dictionary:
	var view := {"units":[], "organs":[], "enemies":[]}
	for kind in Units.PLAYABLE:
		var entry := {"kind":kind, "discovered":kind in d.discoveries.units}
		if entry.discovered:
			entry.merge(Units.resolve_card(Units.card("", kind)))
		view.units.append(entry)
	for id in Organs.DEFS:
		var entry := {"id":id, "discovered":id in d.discoveries.organs}
		if entry.discovered:
			entry.merge(Organs.DEFS[id].duplicate(true))
			entry.sources = []
			for enemy in Units.REMAINS:
				if id in Units.REMAINS[enemy][1]:
					entry.sources.append(enemy)
		view.organs.append(entry)
	for kind in Units.ENEMIES:
		var entry := {"kind":kind, "discovered":d.discoveries.enemies.has(kind)}
		if entry.discovered:
			entry.merge(Units.stats(kind))
			entry.merge(d.discoveries.enemies[kind])
			var remains: Array = Units.REMAINS.get(kind, ["", []])
			entry.revive_kind = remains[0]
			entry.pool = remains[1].duplicate()
		view.enemies.append(entry)
	return view


func save(slot := "profile") -> bool:
	return Storage.save(d, slot, initial_data())


func load_profile(slot := "profile") -> Dictionary:
	var result := Storage.load_profile(slot, initial_data())
	if result.ok:
		d = result.data
		if d.creations.size() >= Lords.DEFS.stitcher.creations and "stitcher" not in d.unlocked_lords:
			d.unlocked_lords.append("stitcher")
		if d.stats.wins > 0 and "harbinger" not in d.unlocked_lords:
			d.unlocked_lords.append("harbinger")
		if chapter_clears("fog_valley") > 0 and "blood_moon" not in d.unlocked_difficulties:
			d.unlocked_difficulties.append("blood_moon")
		for progress in d.pending.values():
			progress.receipt.get_or_add("new_difficulties", [])
			progress.receipt.get_or_add("new_lords", [])
		for receipt in d.earlier_findings.values():
			receipt.get_or_add("new_lords", [])
			receipt.get_or_add("new_difficulties", [])
		# 历史战绩没有路线。补齐展示字段，不推断新解锁或追回旧收益。
		for record in d.runs:
			record.get_or_add("difficulty", "normal")
			record.get_or_add("new_difficulties", [])
			record.get_or_add("bosses_defeated", ["boss_monarch"] if record.outcome == "win" else [])
			record.get_or_add("furnace_built", false)
			record.get_or_add("lord_id", Lords.DEFAULT)
			record.get_or_add("new_lords", [])
			if not record.has("mode"):
				record.merge({"mode":Campaign.CLASSIC, "chapter_id":"", "route":[],
					"stages_cleared":"%d/%d" % [record.waves_cleared, Campaign.Waves.NAMES.size()]})
	return result
