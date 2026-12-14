extends SceneTree
## Optional component stress test, not a claim that every combination can be
## drafted in one run. This bounded arena is separate from the campaign tests.
const Watch = preload("res://sim/watch.gd")
const Cards = preload("res://data/cards.gd")
var faults := 0
var samples := 0

func _verify(ok: bool, context: String) -> void:
	if not ok:
		if faults<12:
			printerr("FAIL ",context)
		faults += 1

func _supply(s: Watch, kind: String) -> int:
	var id := s._add_card(kind)
	s.deck.append(id)
	return id

func _one(kind: String, first: String, second: String, deploy: bool) -> void:
	var s := Watch.new()
	s.campaign(1214)
	s.night = 4
	s.relics.assign(["mirror","echo","mutate"])
	var desc := "%s/%s/%s/%s" % [kind,first,second,deploy]
	var host := _supply(s,kind)
	var donor := _supply(s,first)
	var plan := s.preview(host,donor)
	_verify(plan.ok,desc+" preview rejected")
	var product := s.fuse(host,donor)
	_verify(product>=0 and s.card_name(product)==plan.name and not s.cards.has(host)
		and not s.cards.has(donor) and s.trait_of(product)==first,desc+" incorrect first result")
	if not second.is_empty():
		var next := _supply(s,second)
		plan = s.preview(product,next)
		_verify(plan.ok and not plan.previous.is_empty(),desc+" no double preview")
		product = s.fuse(product,next)
		_verify(product>=0 and s.card_name(product)==plan.name and s.trait_of(product)==first
			and s.second_of(product)==second and not s.can_mutate(),desc+" incorrect second result")
		_verify(s.fuse(product,0)<0,desc+" third mutation")
	_verify(s.hand[0]==product and s.kind(product)==kind,desc+" instance not in opening hand")
	s.begin_night()
	# Force a bounded encounter with pre-existing enemies and a death on each side.
	s.arrivals = [{"at":0,"lane":0,"code":"b"},{"at":0,"lane":0,"code":"B"},
		{"at":0,"lane":0,"code":"s"},{"at":0,"lane":1,"code":"w"},{"at":0,"lane":1,"code":"B"}]
	s.step()
	s.units[0].dist=214
	s.units[1].dist=284
	s.units[2].dist=359
	s.units[3].dist=235
	s.units[4].dist=345
	_verify(s.play(product,0,deploy),desc+" cannot play")
	_verify(not s.play(product,0,deploy),desc+" duplicated play")
	_verify(s.mana == 3-Cards.cost(deploy),desc+" charge")
	s.step()
	_verify((product in s.stationed if deploy else product in s.discard),desc+" zone")
	s.units[0].hp=0
	for step in 50:
		s.step()
		_verify(s.events.size()<64 and s.units.size()<=7 and s.mana>=0 and s.mana<=8 and s.fire>=0
			and s.fire<=Watch.FIRE_MAX,desc+" bounded events")
		for u in s.units:
			_verify(is_finite(u.dist) and u.hp>0 and u.hp<=u.max_hp,desc+" illegal target")
	var zones := s.hand+s.deck+s.discard
	zones.append_array(s.stationed.keys())
	var live := s.cards.keys()
	zones.sort()
	live.sort()
	_verify(live==zones,desc+" ownership")
	samples+=1

func _initialize() -> void:
	for kind: String in Cards.BUILDINGS + Cards.FIGHTER_CODES.keys():
		for first: String in Cards.NAMES:
			for deploy: bool in [false,true]:
				_one(kind,first,"",deploy)
				for second: String in Cards.NAMES:
					if second!=first:
						_one(kind,first,second,deploy)
	print("FORGE_STRESS samples=",samples," failures=",faults)
	quit(1 if faults else 0)
