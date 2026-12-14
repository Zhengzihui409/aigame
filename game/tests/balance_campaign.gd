extends SceneTree
## Headless diagnostic only. No input is injected into the game scene. Run with
## -- --sweep to vary seeds; otherwise emit two repeatable JSONL touch plans.
const Player = preload("res://tests/campaign_player.gd")
const Watch = preload("res://sim/watch.gd")

func _initialize() -> void:
	var player := Player.new()
	if "--sweep" in OS.get_cmdline_user_args():
		_sweep(player)
	else:
		_record(player)
	print("BALANCE errors=",player.failures)
	quit(1 if player.failures else 0)

func _record(p: Player) -> void:
	var path:=ProjectSettings.globalize_path("res://../build/five-nights-1214.jsonl")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if not file:
		p.check(false,"open plan output")
		return
	p.interval=180
	for raid in [false,true]:
		var final := p.run(1214,raid)
		p.check(final.phase==Watch.Phase.WON and final.is_final(),"campaign must finish")
		print("TRIAL ",p.interval," ",raid," ",p.trail," plays=",p.used," events=",p.counters)
		for row in p.telemetry:
			file.store_line(JSON.stringify(row))
		file.flush()
		for jitter in range(10):
			var outcome:=p.replay(1214+jitter,25)
			print("DELAY ",jitter," ",outcome)
			p.check(outcome.won and outcome.interrupts>0,"delayed replay must still win")

func _sweep(p: Player) -> void:
	for rate in [100,180,300]:
		p.interval=rate
		for raid in [false,true]:
			var wins := 0
			var defeats := [0,0,0,0,0]
			var fire := 0
			var actions := 0
			var seconds := 0.0
			var trials := [1214,1785,6402,314,411,5501,100,42]
			for value in trials:
				var result := p.run(value,raid)
				if result.phase==Watch.Phase.WON and result.is_final():
					wins+=1
					fire+=result.fire
					actions+=p.used
					for night in p.telemetry:
						seconds+=night.tick*Watch.STEP
				else:
					defeats[result.night-1]+=1
					print("FAILED seed=",value," rate=",rate," raid=",raid," fire=",p.trail)
			print("SWEEP rate=",rate," raid=",raid," wins=",wins,"/",trials.size()," lost_by_night=",defeats,
				" mean_final_fire=",fire/maxi(1,wins)," mean_plays=",actions/maxi(1,wins)," sim_seconds=",seconds/maxi(1,wins))
