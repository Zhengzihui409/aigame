extends "res://army/tests/check_field_chapter.gd"
## Keep unedited snapshots from the existing chapter route for the window tests.
var dense := {}
var boss := {}
var peak := 0
var strongest := 0


func _initialize() -> void:
	_route(B,1214,"normal","elite",14)
	var out := OS.get_environment("ARMY_UI_OUT")
	check(out!="" and not dense.is_empty() and not boss.is_empty(),"natural dense and boss samples")
	if not failures:
		for sample in ["dense","boss"]:
			var data: Dictionary = dense if sample=="dense" else boss
			check(Campaign.new().restore(data),"snapshot restore")
			var file := FileAccess.open(out.path_join(sample+".bin"),FileAccess.WRITE)
			file.store_var(data)
			file.close()
			print(sample," wave=",data.wave_index," tick=",data.battle.battle.tick," units=",data.battle.battle.units.size())
	print("MAP_SAMPLES checks=",checks," failures=",failures)
	quit(int(failures>0))


func _on_battle_step(c: Campaign,tick: int) -> void:
	if tick%10:
		return
	var rows: Array = c.battle.d.units
	var engaged := rows.filter(func(a): return a.engaged).size()
	var score := engaged*2+rows.size()
	if c.d.wave_index==7 and tick<1000 and engaged and score>peak:
		peak = score
		dense = c.snapshot()
	if c.d.wave_index==10 and score>strongest and rows.any(func(a): return a.is_boss and a.hp>a.initial_max_hp*.5):
		strongest = score
		boss = c.snapshot()
