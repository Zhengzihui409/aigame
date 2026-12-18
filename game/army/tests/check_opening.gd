extends "res://army/tests/check_army_v10.gd"
const Opening = Campaign.Opening
var seen := {}


func expedition(n: int, rules := C.OPENING_RULES) -> Campaign:
	return Campaign.start_chapter(FOG,n,"default","warden",true,"normal",rules)


func combinations() -> void:
	for starter in Campaign.Starters.DEF:
		for lord in Campaign.Lords.DEFS:
			for diff in C.DIFFICULTIES:
				for n in 32:
					var c: Campaign = Campaign.start_chapter(FOG,n,starter,lord,true,diff,C.OPENING_RULES)
					var offer := c.d.opening_offer.duplicate(true) as Dictionary
					var id: String = c.d.run_id
					var before := c.snapshot()
					check(offer.options.size()==3 and not c.start_battle(),"mandatory choice")
					for organ in offer.options:
						var hosts := c.preview_opening_organ(organ)
						check(offer.options.count(organ)==1 and organ in c.d.city.unlocked_pool.organs and hosts.size()>0,"eligible")
						seen[organ] = true
						for host in hosts:
							check(organ in hosts[host].organs and Units.DEFS[hosts[host].kind].native!=organ,"real preview")
					check(c.snapshot()==before and not c.claim_opening_organ("unknown"),"no changes on inspection")
					var organ: String = offer.options[n%3]
					check(c.claim_opening_organ(organ) and not c.claim_opening_organ(offer.options[0]),"claim once")
					check(c.d.city.materials.size()==1 and c.d.city.materials[Opening.MATERIAL]==Opening.part(organ),"one material")
					check(c.d.city.mana==before.city.mana and c.d.city.gold==before.city.gold and c.d.city.cards==before.city.cards,"free")
					check(c.retry() and c.d.run_id!=id and c.d.opening_offer==offer and c.d.city.materials.is_empty(),"retry")
					check(c.claim_opening_organ(offer.options[(n+1)%3]),"new attempt")
	check(seen.size()==Opening.POOL.size(),"all 13 appear")


func saves() -> void:
	for v in range(8,15):
		var old := expedition(1214,v)
		check(old.restore(old.snapshot()) and old.retry() and old.d.rules_version==v and not old.d.has("opening_offer") and old.start_battle(),"old retry %d"%v)
	var classic := Campaign.new()
	check(classic.restore(classic.snapshot()) and classic.retry() and not classic.opening_pending() and classic.start_battle(),"classic")
	var c := expedition(1214)
	var before := c.snapshot()
	var organ: String = before.opening_offer.options[0]
	for broken in [{},{"picked":organ,"options":before.opening_offer.options},{"picked":"","options":[organ,organ,organ]}]:
		var bad := before.duplicate(true)
		bad.opening_offer = broken
		check(not c.restore(bad),"reject broken offer")
	check(Store.save(before,slot) and c.restore(Store.load_run(slot).snapshot) and c.opening_pending(),"reload before")
	check(c.claim_opening_organ(organ) and Store.save(c.snapshot(),slot),"claim durable")
	check(c.restore(Store.load_run(slot).snapshot) and not c.claim_opening_organ(organ) and c.d.city.materials.size()==1,"reload after")
	var duplicate := c.snapshot()
	duplicate.city.materials.second = Opening.part(organ)
	check(not c.restore(duplicate),"reject duplicate provenance")
	var old_id: String = c.d.run_id
	check(c.start(541,"default",FOG,"warden",true,"normal",C.OPENING_RULES) and c.opening_pending() and c.d.run_id!=old_id and not c.d.city.materials,"fresh expedition")


func first_win(c: Campaign) -> void:
	for i in 2:
		check(City.field_issue(c.d.city,{"op":"stance","slot":i,"behavior":"attack"}).ok,"attack")
	check(c.start_battle() and not c.claim_opening_organ("web_silk"),"start")
	for i in 4000:
		if c.battle.d.result:
			break
		c.battle.step()
		if i==85:
			check(c.restore(c.snapshot()) and c.battle.paused,"resume battle")
			c.battle.paused = false
	check(c.commit_battle_result() and c.d.phase==Campaign.REWARD and c.restore(c.snapshot()),"first victory")


func streams() -> void:
	var a := expedition(1214,14)
	var b := expedition(1214)
	var offer: Array = b.d.opening_offer.options
	check(a.d.chapter_map==b.d.chapter_map and a.d.wave.plan==b.d.wave.plan,"map and enemies")
	check(b.claim_opening_organ(offer[0]) and a.d.roguelike==b.d.roguelike,"no rogue opening overwrite")
	first_win(a)
	first_win(b)
	check(a.d.reward==b.d.reward and a.d.history==b.d.history,"recruit, remains and battle unchanged")
	check(a.finish_reward(true) and b.finish_reward(true) and a.extra_choice()==b.extra_choice(),"wave two choice")
	check(not b.opening_pending() and b.d.city.materials.size()==1 and b.restore(b.snapshot()),"retained")
	print("STREAMS seed=1214 options=",offer," relic=",b.extra_choice())


func trigger() -> void:
	var c := expedition(1)
	var n := 1
	while "venom_sac" not in c.d.opening_offer.options and n<200:
		n += 1
		c = expedition(n)
	var organ := "venom_sac"
	var preview := c.preview_opening_organ(organ)
	check(c.claim_opening_organ(organ),"claim venom")
	profile.sync_campaign_progress(c.d)
	check(organ not in profile.d.discoveries.organs and not profile.d.creations,"no discovery")
	var p := c.confirm_fusion("s1",Opening.MATERIAL)
	check(p.ok and p.after==preview.s1 and c.d.city.materials.is_empty(),"same product")
	profile.sync_campaign_progress(c.d)
	check(organ in profile.d.discoveries.organs and profile.d.creations.size()==1,"record after fusion")
	check(c.restore(c.snapshot()) and not c.claim_opening_organ(organ),"no refund")
	var removed := Campaign.new()
	check(removed.restore(c.snapshot()) and Forge.detach(removed.d.city,p.product.id,organ).ok,"detach")
	check(removed.restore(removed.snapshot()) and not removed.claim_opening_organ(organ),"detached part remains unique")
	first_win(c)
	var row: Dictionary = c.d.history[0]
	print("TRIGGER seed=",n," counts=",row.organ_triggers," amount=",row.organ_amounts)
	check(row.organ_amounts.get(organ,0)>0,"real poison damage")


func _initialize() -> void:
	print("DATA ",OS.get_user_data_dir())
	combinations()
	saves()
	streams()
	trigger()
	print("OPENING checks=",checks," failures=",failures," organs=",seen.size())
	quit(int(failures>0))
