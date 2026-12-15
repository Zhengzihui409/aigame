extends RefCounted
## V0.8 的初始 schema 2 战局。旧版压力、掉落与迁城断言继续使用同一套已发布规则。
const Campaign = preload("res://army/sim/army_campaign.gd")


static func chapter(run_seed: int) -> Dictionary:
	var old := Campaign.new(run_seed, "default", "fog_valley").snapshot()
	for key in ["rules_version", "lord_id", "roguelike", "difficulty"]:
		old.erase(key)
	old.chapter_map = Campaign.Chapters.generate_map(old.chapter_id, run_seed, 8)
	old.city = Campaign.City.initial_state()
	old.city.erase("lord_id")
	old.wave = Campaign.Waves.chapter_wave(old.chapter_id, old.current_node, old.stage_wave, run_seed, true)
	return old
