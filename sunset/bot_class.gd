extends RefCounted
# The random class of a computer player. The same number gives the same class on every computer, so online nobody has to send it.

const Config = preload("res://sunset/loadout.gd")
const Play = preload("res://sunset/attachment_play.gd")

# These need a second trigger or both hands, which a bot does not use.
const UNUSED := ["gl", "shotgun", "flamer", "akimbo", "selectfire", "burst", "semi"]
const LETHALS := ["frag", "claymore"]
const TACTICALS := ["flash", "concussion"]


static func make(number: int) -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.seed = number
	var kit := {"perks": []}
	for slot in [["primary", Config.PRIMARY_WEAPONS, 2], ["secondary", Config.SECONDARY_WEAPONS, 1]]:
		var key: String = _any(dice, slot[1]).key
		var bag: Array = Config.Attachments.available(key).filter(func(id): return id not in UNUSED)
		var wanted := []
		while not bag.is_empty() and wanted.size() < 6:
			wanted.append(bag.pop_at(dice.randi() % bag.size()))
		var parts: Array = Config.Attachments.clean(key, wanted, dice.randi_range(0, slot[2]))
		var stats := Config.get_mw2_stats(key)
		# Never the last two, Diamond and Dark Matter: nobody should see them before earning them.
		kit[slot[0]] = {"key": key, "parts": parts, "camo": dice.randi() % (Config.CAMOS.size() - 2) if dice.randf() < 0.6 else 0,
			"code": Play.pack(key, parts, false, false) if parts else 0, "stats": Config.Attachments.stats(stats, key, parts) if parts else stats}
	for list in [Config.PERK1_LIST, Config.PERK2_LIST, Config.PERK3_LIST]:
		kit.perks.append(_any(dice, list).key)
	kit.lethal = _any(dice, LETHALS)
	kit.tactical = _any(dice, TACTICALS)
	return kit


static func _any(dice: RandomNumberGenerator, list: Array):
	return list[dice.randi() % list.size()]
