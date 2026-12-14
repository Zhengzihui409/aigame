extends RefCounted
## Deterministic, independent streams for the road, card drafts and relic drafts.
const Cards = preload("res://data/cards.gd")
const Raids = preload("res://data/raids.gd")
const NIGHTS := 5
const BOSS_NAME := "无冕骨王"
const BOSS_HP := 370
const BOSS_CAST := 4
const BOSS_BREAK := 48
const WAVES := [[0,21,42],[0,24,48],[0,27,54],[0,30,60],[0,34,68]]
# Counts by wave. The night 5 monarch is added separately.
const COUNTS := [[7,9,11],[10,12,14],[14,16,19],[17,20,23],[20,23,26]]
const RELICS := {
	"mirror":{"name":"镜像异变","effect":"钟楼响起或其他建筑每四击时，对侧复制一次"},
	"echo":{"name":"复生回声","effect":"每夜首次临时增援时，对侧空位也获一名援军"},
	"mutate":{"name":"二次异变","effect":"让一件成品再继承一种不同的能力，限一次"},
	"kit":{"name":"修补箱","effect":"每夜首次修塔免费"},
	"notes":{"name":"战术笔记","effect":"每夜前三次战术各补抽一张"},
	"lantern":{"name":"守夜灯","effect":"每夜首次普通突破免伤，回 1 灵"},
	"bounty":{"name":"悬赏令","effect":"邀敌时开局多 1 灵，守住再得 4 金"},
	"hourglass":{"name":"沙漏","effect":"每波前四秒入场的敌人减速四秒"}
}
const NEW_CARDS := [Cards.FROST,Cards.BELL,Cards.MINT,Cards.FURNACE,Cards.HEALER,Cards.RAVEN,
	Cards.BIND,Cards.CHAIN,Cards.HEAL]
const REPORT_FIELDS := ["night","fire","kills","breaches","tick","offer_id","offer_side","interrupts"]
const TRACK := ["enabled","reports","interrupts","loot_history","choices","relics","chosen_card","chosen_relic","card_id","spider_id",
	"mutated","repaired","echoed","shielded","lord_used","notes_used","first_hits"]

# Each night has a distinct cadence and a dominant lane. The invitation stream
# only overlays this schedule; randomness is consumed before the player chooses.
static func stream(seed_value: int, night: int, channel: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value,night,channel])
	return rng

static func boss_side(seed_value: int) -> int:
	return stream(seed_value,NIGHTS,9).randi_range(0,1)

static func schedule(seed_value: int, night: int, hz: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var rng := stream(seed_value,night,1)
	var side := rng.randi_range(0,1)
	var starts: Array = WAVES[night-1]
	for wave in 3:
		var count: int = COUNTS[night-1][wave]
		var span := int(starts[1])-4
		var flank := (side + wave) % 2
		if night==NIGHTS and wave==2:
			flank = 1-boss_side(seed_value)
			rows.append({"at":starts[wave]*hz,"lane":1-flank,"code":"K","invited":false})
		for i in count:
			var lane := flank if (i%5 in [0,2,4] and wave>0) else (i+flank)%2
			var code := "b"
			if i%3==1 or rng.randf()<.18:
				code = "s"
			if night>=2 and (i+wave)%7==3:
				code = "B"
			if night>=3 and i%6==2:
				code = "w"
			if night==4 and wave==1 and i%5==0:
				code = "B"
			if night>=3 and i%8==6:
				code = "B"
			if night==5 and wave==2 and i%4==0:
				code = "w"
			# Wave-local bursts break the regular march without reordering rows.
			var offset := (i*span*hz)/count
			if i>0:
				offset += rng.randi_range(0,5)
			if night>=3 and i%5==2:
				offset -= hz/2
			rows.append({"at":starts[wave]*hz+offset,"lane":lane,"code":code,"invited":false})
	return rows

static func _draft(pool: Array, rng: RandomNumberGenerator, anchor := "") -> Array[String]:
	var result: Array[String] = []
	if not anchor.is_empty() and anchor in pool:
		result.append(anchor)
		pool.erase(anchor)
	while result.size()<3 and not pool.is_empty():
		result.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return result

static func card_draft(seed_value: int, night: int, picked: Array[String]) -> Array[String]:
	var pool := NEW_CARDS.duplicate()
	for choice in picked:
		pool.erase(choice)
	var rng := stream(seed_value,night,2)
	var bands := [[Cards.FROST,Cards.BELL],[Cards.HEALER,Cards.RAVEN],[Cards.CHAIN,Cards.BIND],[Cards.FURNACE,Cards.HEAL]]
	var anchor: String = bands[night-1][rng.randi_range(0,1)]
	return _draft(pool,rng,anchor)

static func relic_draft(seed_value: int, night: int, held: Array[String]) -> Array[String]:
	var pool := RELICS.keys()
	for key in held:
		pool.erase(key)
	if night<3:
		pool.erase("mutate")
	if night==1 or night>=4:
		pool.erase("bounty")
	return _draft(pool,stream(seed_value,night,3),["mirror","bounty","mutate","hourglass"][night-1])

var enabled := false
var reports: Array[Dictionary] = []
var interrupts := 0
var loot_history: Array[String] = []
var choices: Array[String] = []
var relics: Array[String] = []
var chosen_card := ""
var chosen_relic := ""
var card_id := -1
var spider_id := -1
var mutated := false
var repaired := false
var echoed := false
var shielded := false
var lord_used := false
var notes_used := 0
var first_hits: Array[int] = []

func next_night() -> void:
	choices.append(chosen_card)
	chosen_card = ""
	chosen_relic = ""
	card_id = -1
	spider_id = -1
	repaired = false
	echoed = false
	shielded = false
	lord_used = false
	notes_used = 0
	first_hits.clear()
	interrupts = 0

func save() -> Dictionary:
	var data := {}
	for key in TRACK:
		var v: Variant = get(key)
		data[key] = v.duplicate(true) if v is Array else v
	return data

func _read_reports(rows: Array, seed_value: int, night: int, won: bool, hz: int) -> bool:
	if rows.size()!=(night-1+int(won) if enabled else 0):
		return false
	for row in rows:
		if not row is Dictionary or row.size()!=REPORT_FIELDS.size():
			return false
		for field in REPORT_FIELDS:
			if not row.get(field) is int:
				return false
		if row.night!=reports.size()+1 or row.fire<1 or row.fire>100 or row.tick<1 or row.tick>100000:
			return false
		if not Raids.valid(row.offer_id,row.offer_side) or (row.offer_id==-1 and row.offer_side!=0):
			return false
		if row.offer_id>=0 and row.night not in [3,4]:
			return false
		var waves := schedule(seed_value,row.night,hz)
		Raids.merge(waves,row.offer_id,row.offer_side,hz)
		if row.tick<=waves.back().at or row.kills<=0 or row.breaches<0 or row.kills+row.breaches!=waves.size():
			return false
		if row.interrupts<0 or row.interrupts>row.tick/(4*hz) or (row.interrupts>0 and row.night!=NIGHTS):
			return false
		reports.append(row.duplicate())
	return true

func read(raw: Variant, seed_value: int, night: int, won: bool, hz: int) -> bool:
	if not raw is Dictionary or raw.size()!=TRACK.size():
		return false
	for key in TRACK:
		if typeof(raw.get(key)) != typeof(get(key)):
			return false
		if key=="reports":
			continue
		if raw[key] is Array:
			if raw[key].size()>64:
				return false
			for item in raw[key]:
				if typeof(item)!=(TYPE_INT if key=="first_hits" else TYPE_STRING) or (key!="loot_history" and item in get(key)):
					return false
				get(key).append(item)
		else:
			set(key,raw[key])
	if not _read_reports(raw.reports,seed_value,night,won,hz):
		return false
	if not enabled:
		return save()==get_script().new().save()
	if loot_history.size()>clampi(night-3+int(won),0,2):
		return false
	for body in loot_history:
		if body not in [Cards.SPIDER,Cards.WOLF,Cards.ARMOR]:
			return false
	if choices.size()!=night-1 or relics.size()!=night-1+int(not chosen_relic.is_empty()):
		return false
	for i in choices.size():
		if choices[i] not in card_draft(seed_value,i+1,choices.slice(0,i)):
			return false
	for i in relics.size():
		if relics[i] not in relic_draft(seed_value,i+1,relics.slice(0,i)):
			return false
	if not chosen_card.is_empty():
		if not won or night==NIGHTS or chosen_card not in card_draft(seed_value,night,choices):
			return false
	if not chosen_relic.is_empty() and (not won or night==NIGHTS or relics.back()!=chosen_relic):
		return false
	if mutated and "mutate" not in relics or repaired and "kit" not in relics:
		return false
	if echoed and "echo" not in relics or shielded and "lantern" not in relics:
		return false
	if notes_used<0 or notes_used>3 or notes_used>0 and "notes" not in relics:
		return false
	return (spider_id>=0)==(won and night==1) and (card_id>=0)==(not chosen_card.is_empty())

# Reconstruct the multiset of original cards. Every crafted product accounts for
# one body and one card per trait. No sell, recall or repair may mint a card.
func valid_inventory(cards: Dictionary, night: int, won: bool, next_id: int, claimed: bool) -> bool:
	var expected := Cards.PACK.duplicate()
	expected.append_array(choices)
	expected.append_array(loot_history)
	if night>1 or won:
		expected.append(Cards.SPIDER)
	if chosen_card!="":
		expected.append(chosen_card)
	if claimed and (loot_history.is_empty() or night not in [3,4]):
		return false
	var actual := []
	for row in cards.values():
		actual.append(row.kind)
		if row.ability!="":
			actual.append(row.ability)
		if row.secondary!="":
			actual.append(row.secondary)
	actual.sort()
	expected.sort()
	return actual==expected and next_id==2*expected.size()-cards.size()
