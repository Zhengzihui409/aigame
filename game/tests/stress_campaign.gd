extends SceneTree
## Optional long test. Vary rewards and exercise cold recovery at decision
## boundaries. Victories are telemetry, not a requirement or a player win rate.
const Player = preload("res://tests/campaign_player.gd")
const Watch = preload("res://sim/watch.gd")
const SEEDS := [1214,6402,1785,144,503,619,2731,449,13,3019,13001,411,18,3333,5022,66,
	39,101,9421,256,7,4,2468,99091,903,1975,931,6630,9876,8100,166,88]
var errors := 0

class Varied extends Player:
	var offset := 0

	func settle(s: Watch) -> void:
		if not s.loot().is_empty():
			check(s.claim(s.offer_id,["revive","extract","sell"][(s.night+offset)%3]),"loot")
			restore(s)
		var card := s.card_choices()[(offset+s.night)%3]
		var choices := s.relic_choices()
		choices.erase("mirror")
		var relic := choices[(offset+s.night)%choices.size()]
		check(s.pick_relic(relic),"alternative relic")
		restore(s)
		check(s.pick_card(card),"alternative card")
		restore(s)
		check(s.advance_night(),"next night")
		restore(s)

func _initialize() -> void:
	_series(false)
	_series(true)
	print("CAMPAIGN_STRESS failures=",errors)
	quit(1 if errors>0 else 0)

func _series(varied: bool) -> void:
	var won := 0
	var losses := {}
	var observed := {}
	var seeds := SEEDS.slice(0,16 if varied else SEEDS.size())
	for run_seed: int in seeds:
		for group in 4:
			var player: Player = Varied.new() if varied else Player.new()
			player.checkpoints = true
			player.interval = 120
			player.offer = maxi(0,group-1)
			if player is Varied:
				player.offset = run_seed+group
			var s := player.run(run_seed,group>0)
			var after := Watch.new()
			var report := s.dump_state()
			if not after.restore_state(bytes_to_var(var_to_bytes(report))) or after.dump_state()!=report:
				printerr("Cold load failed: ",run_seed," group=",group," night=",s.night)
				errors+=1
			errors+=player.failures
			if s.phase==Watch.Phase.WON and s.is_final():
				won+=1
			else:
				losses[s.night] = int(losses.get(s.night,0))+1
			for item in s.relics:
				observed[item] = int(observed.get(item,0))+1
	print("CHECKPOINTS varied=",varied," total=",seeds.size()*4," wins=",won,
		" losses by night=",losses," relics=",observed)
