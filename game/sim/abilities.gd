extends RefCounted
## A primary hit can apply both inherited traits. Secondary damage only enters
## the hit ledger; it cannot proc a trait, duplicate a building or drop loot.
const Cards = preload("res://data/cards.gd")

static func add(damage: Dictionary, target: RefCounted, amount: int) -> void:
	damage[target.id] = int(damage.get(target.id,0)) + amount

static func foes(s: RefCounted, side: int, damage: Dictionary) -> Array:
	var result := []
	for u in s.units:
		if u.lane == side and u.kind!="guard" and u.hp > int(damage.get(u.id,0)):
			result.append(u)
	result.sort_custom(func(a: RefCounted,b: RefCounted) -> bool:
		return a.dist<b.dist or (a.dist==b.dist and a.id<b.id))
	return result

static func heal(s: RefCounted, side: int, amount: int) -> void:
	for u in s.units:
		if u.kind=="guard" and u.lane==side and u.hp>0:
			u.hp = mini(u.max_hp,u.hp+amount)
	s.events.append({"type":"restore","side":side})

static func burn(s: RefCounted, u: RefCounted) -> void:
	if u.burn_left==0:
		u.burn_next = s.tick+s.HZ
	u.burn_left = 3

static func traits(s: RefCounted, id: int, target: RefCounted, damage: Dictionary,
		volley := false, first := true) -> void:
	if id<0:
		return
	var body: String = s.kind(id)
	var side: int = target.lane
	for ability: String in [s.trait_of(id),s.second_of(id)]:
		match ability:
			"": continue
			Cards.BELL:
				if first:
					for u in foes(s,side,damage):
						add(damage,u,3)
			Cards.FROST:
				target.slow_until = maxi(target.slow_until,s.tick+s.HZ+int(not volley))
			Cards.FURNACE: burn(s,target)
			Cards.HEALER:
				if first: heal(s,side,4)
			Cards.BIND:
				target.root_until = maxi(target.root_until,s.tick+10+int(not volley))
			Cards.MINT,Cards.HEAL:
				var token := id*2 + int(ability==Cards.HEAL)
				if token not in s._journey.first_hits:
					s._journey.first_hits.append(token)
					if ability==Cards.MINT:
						s.gold+=2
					else:
						s.fire=mini(s.FIRE_MAX,s.fire+15)
					s.events.append({"type":"restore","side":side})
			Cards.RAVEN,Cards.CHAIN:
				var cross: bool = ability==Cards.CHAIN
				for u in foes(s,1-side if cross else side,damage):
					if u!=target:
						add(damage,u,5 if cross else 8)
						break
			Cards.SPIDER:
				if body==Cards.BELL:
					target.root_until=maxi(target.root_until,s.tick+2*s.HZ+int(not volley))
					s.events.append({"type":"web","unit":target})
				else:
					s._on_hit(ability,target,volley)
			Cards.TOWER:
				if Cards.is_building(body):
					add(damage,target,Cards.TOWER_DAMAGE)
			_:
				add(damage,target,s._on_hit(ability,target,volley))

static func tactic(s: RefCounted, id: int, side: int) -> void:
	var body: String = s.kind(id)
	if body==Cards.HEAL:
		heal(s,side,36)
		s.fire=mini(s.FIRE_MAX,s.fire+20)
		return
	var damage := {}
	var targets := foes(s,side,damage)
	var amount := Cards.VOLLEY_DAMAGE
	var root := 0
	match body:
		Cards.FROST:
			root=3*s.HZ
			amount=14
		Cards.BELL:
			root=2*s.HZ
			amount=26
		Cards.MINT:
			s.mana=mini(Cards.MANA_MAX,s.mana+2)
			amount=16
		Cards.FURNACE: amount=32
		Cards.PULSE: amount=Cards.PULSE_DAMAGE
		Cards.BIND:
			root=4*s.HZ
			amount=12
		Cards.CHAIN:
			targets=targets.slice(0,3)
	var pulse := body in [Cards.PULSE,Cards.BIND]
	s.events.append({"type":"burst" if pulse else "volley","side":side})
	for u in targets:
		if body==Cards.PULSE:
			u.dist=minf(s.REACH,u.dist+Cards.KNOCKBACK)
			u.next_attack=maxi(u.next_attack,s.tick+8)
		if body==Cards.FURNACE:
			burn(s,u)
		if root>0:
			u.root_until=maxi(u.root_until,s.tick+root)
		if not pulse:
			s.events.append({"type":"arrow","unit":u,"tower":null})
		traits(s,id,u,damage,true,u==targets[0])
		add(damage,u,amount)
	for u in s.units:
		if damage.has(u.id):
			u.hp-=int(damage[u.id])
			u.hurt=s.tick

static func _fire(s: RefCounted, tower: RefCounted, targets: Array, damage: Dictionary, mirror: bool) -> void:
	var body: String = s.kind(tower.id)
	var amount := Cards.TOWER_DAMAGE
	match body:
		Cards.FROST: amount=8
		Cards.BELL: amount=20
		Cards.FURNACE: amount=14
		Cards.MINT: amount=15
	for u in targets:
		if body==Cards.FROST:
			u.slow_until=maxi(u.slow_until,s.tick+2*s.HZ+1)
		if body==Cards.FURNACE:
			burn(s,u)
		traits(s,tower.id,u,damage,false,u==targets[0])
		add(damage,u,amount)
		s.events.append({"type":"arrow","unit":u,"tower":null if mirror else tower})
		if body in [Cards.TOWER,Cards.MINT]:
			break

static func fire(s: RefCounted, tower: RefCounted, targets: Array, damage: Dictionary) -> void:
	var body: String = s.kind(tower.id)
	tower.strikes+=1
	tower.next_attack=s.tick+Cards.period(body)
	_fire(s,tower,targets,damage,false)
	if "mirror" in s.relics and (body==Cards.BELL or tower.strikes%4==0):
		var other := foes(s,1-tower.lane,damage)
		if not other.is_empty():
			_fire(s,tower,other,damage,true)
			s.events.append({"type":"mirror","side":1-tower.lane})

static func bells(s: RefCounted, damage: Dictionary) -> void:
	# Snapshot the original deaths first. A bell strike never starts another scan.
	var deaths := [false,false]
	for u in s.units:
		if u.kind!="guard" and u.hp<=int(damage.get(u.id,0)):
			deaths[u.lane]=true
	for tower in s.towers:
		if s.kind(tower.id)==Cards.BELL and deaths[tower.lane] and s.tick>=tower.next_attack:
			fire(s,tower,foes(s,tower.lane,damage),damage)
			s.events.append({"type":"bell","side":tower.lane})
