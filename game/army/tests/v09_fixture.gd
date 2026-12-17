extends RefCounted
## V0.9 的 schema 2 初始战局。保留旧领主、章节内容池及八波随机流。
const Campaign = preload("res://army/sim/army_campaign.gd")


static func chapter(run_seed: int, lord := "warden", enabled := true) -> Dictionary:
	var old := Campaign.new(run_seed, "default", "fog_valley", lord, enabled, "normal", 10).snapshot()
	old.erase("difficulty")
	old.rules_version = 9
	old.chapter_map = Campaign.Chapters.generate_map(old.chapter_id, run_seed, 9)
	old.wave = Campaign.Waves.chapter_wave(old.chapter_id, old.current_node, old.stage_wave, run_seed, 9)
	return old


static func campaign(run_seed: int, lord := "warden", enabled := true) -> Campaign:
	var c := Campaign.new()
	var ok := c.restore(chapter(run_seed, lord, enabled))
	assert(ok)
	return c
