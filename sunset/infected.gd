extends RefCounted
# Infected. Everybody starts as a survivor with the same class. 15 seconds in, somebody falls ill, and whoever an infected kills joins them.
# The first one keeps the survivors' guns until the first kill. After it, and for everybody else who is ill, there is only the knife.
# Survivors win when one of them is left at the end. Online the server decides who is ill, and from_server() follows it.

const Config = preload("res://sunset/loadout.gd")
const Play = preload("res://sunset/attachment_play.gd")
const WAIT := 15.0
const MINUTES := 10.0

# One of these per match, for every survivor. Scavenger is in all of them and in that of the infected: ammunition comes from the fallen.
const CLASSES := [
	{"primary": "ump45", "parts": ["rapid", "xmags"], "secondary": "deagle", "parts2": ["fmj"], "perks": ["scavenger", "quickdraw", "steady_aim"], "lethal": "claymore", "tactical": "concussion"},
	{"primary": "spas12", "parts": ["xmags", "longbarrel"], "secondary": "p99", "parts2": ["xmags"], "perks": ["scavenger", "toughness", "steady_aim"], "lethal": "claymore", "tactical": "flash"},
	{"primary": "rpd", "parts": ["grip", "reflex"], "secondary": "m1911", "parts2": ["xmags"], "perks": ["scavenger", "stopping_power", "sitrep"], "lethal": "frag", "tactical": "concussion"},
	{"primary": "acr", "parts": ["reflex", "xmags"], "secondary": "beretta393", "parts2": ["reflex"], "perks": ["scavenger", "quickdraw", "sitrep"], "lethal": "betty", "tactical": "flash"},
	{"primary": "striker", "parts": ["xmags", "reflex"], "secondary": "coltanaconda", "parts2": ["fmj"], "perks": ["scavenger", "toughness", "steady_aim"], "lethal": "semtex", "tactical": "concussion"},
	{"primary": "p90", "parts": ["rapid", "holo"], "secondary": "cz75", "parts2": ["xmags"], "perks": ["scavenger", "quickdraw", "ninja"], "lethal": "claymore", "tactical": "flash"},
	{"primary": "ak47", "parts": ["fmj", "xmags"], "secondary": "model1887", "parts2": ["longbarrel"], "perks": ["scavenger", "stopping_power", "steady_aim"], "lethal": "frag", "tactical": "concussion"},
	{"primary": "r870", "parts": ["longbarrel", "xmags"], "secondary": "fmg9", "parts2": ["reflex"], "perks": ["scavenger", "quickdraw", "steady_aim"], "lethal": "betty", "tactical": "concussion"},
	{"primary": "lsat", "parts": ["holo", "grip"], "secondary": "deagle", "parts2": ["xmags"], "perks": ["scavenger", "toughness", "sitrep"], "lethal": "claymore", "tactical": "flash"},
	{"primary": "msmc", "parts": ["rapid", "grip"], "secondary": "p99", "parts2": ["tactical"], "perks": ["scavenger", "stopping_power", "steady_aim"], "lethal": "throwingknife", "tactical": "concussion"},
	{"primary": "honeybadger", "parts": ["reflex", "xmags"], "secondary": "m1911", "parts2": ["fmj"], "perks": ["scavenger", "ghost", "ninja"], "lethal": "claymore", "tactical": "radar"},
	{"primary": "ksg", "parts": ["fmj", "longbarrel"], "secondary": "beretta393", "parts2": ["xmags"], "perks": ["scavenger", "toughness", "steady_aim"], "lethal": "c4", "tactical": "concussion"},
	{"primary": "vector", "parts": ["xmags", "grip"], "secondary": "model1887", "parts2": ["xmags"], "perks": ["scavenger", "quickdraw", "steady_aim"], "lethal": "semtex", "tactical": "flash"},
	{"primary": "scarh", "parts": ["grip", "holo"], "secondary": "fmg9", "parts2": ["xmags"], "perks": ["scavenger", "stopping_power", "sitrep"], "lethal": "betty", "tactical": "radar"},
	{"primary": "m8a1", "parts": ["reflex", "fmj"], "secondary": "coltanaconda", "parts2": ["fmj"], "perks": ["scavenger", "toughness", "steady_aim"], "lethal": "frag", "tactical": "flash"},
]
# An empty revolver with a tactical knife, and every perk that makes you faster. The second gun is never drawn.
const ILL := {"primary": "coltanaconda", "parts": ["tactical"], "secondary": "p99", "parts2": [], "perks": ["scavenger", "marathon", "lightweight"], "lethal": "none", "tactical": "none"}

var g
var ill := {} # bot slot, or -1 for this player
var armed := {} # the first infected, as long as the guns last
var started := false
var left := WAIT
var to_equip := false # this player turns with the next life
var to_knife := false # this player has just had the first kill
var kits := {}


func _init(game) -> void:
	g = game


func is_ill(bot) -> bool:
	return ill.has(-1 if bot == null else bot.slot)


func has_knife(bot) -> bool:
	return is_ill(bot) and not armed.has(-1 if bot == null else bot.slot)


func outfit(bot) -> Dictionary:
	return ILL if has_knife(bot) else CLASSES[absi(g.kit_seed) % CLASSES.size()]


# ---- Classes

func load_out() -> void:
	var c := outfit(null)
	Config.primary_weapon = Config.get_weapon_def(c.primary).name
	Config.secondary_weapon = Config.get_weapon_def(c.secondary).name
	Config.primary_attachments = c.parts.duplicate()
	Config.secondary_attachments = c.parts2.duplicate()
	Config.primary_camo = "Default"
	Config.secondary_camo = "Default"
	Config.lethal_equip = "None" if c.lethal == "none" else str(Config.get_lethal_def(c.lethal).name)
	Config.tactical_equip = "None" if c.tactical == "none" else str(Config.get_tactical_def(c.tactical).name)
	Config.mode_perks = c.perks
	for def in [Config.get_weapon_def(ILL.primary), Config.get_weapon_def(c.primary), Config.get_weapon_def(c.secondary)]:
		g._request_model(def.glb)
		g._request_model("res://sunset/cast/world/%s_world.glb" % def.key)
		g._request_model(Play.Parts.KIT % def.key)


# The same thing as a bot carries it. A bot only knows how to use some of the equipment.
func kit(bot) -> Dictionary:
	var c := outfit(bot)
	if not kits.has(c.primary):
		var made := {"perks": c.perks, "lethal": "claymore" if c.lethal in ["claymore", "betty"] else "frag", "tactical": "flash" if c.tactical == "flash" else "concussion"}
		for slot in [["primary", "parts"], ["secondary", "parts2"]]:
			var key: String = c[slot[0]]
			var parts: Array = c[slot[1]]
			var stats := Config.get_mw2_stats(key)
			made[slot[0]] = {"key": key, "parts": parts, "camo": 0, "code": Play.pack(key, parts, false, false) if parts else 0,
				"stats": Config.Attachments.stats(stats, key, parts) if parts else stats}
		kits[c.primary] = made
	return kits[c.primary]


func arm(bot) -> void:
	bot.kit = kit(bot)
	bot.burst_left = 0
	bot.reload_timer = 0.0
	bot.throw_timer = 0.0
	g._arm_bot(bot)
	bot.ammo = g._bot_clip(bot)


# Turns where they stand.
func arm_player() -> void:
	to_equip = false
	g._party_loadout()
	g._cancel_player_melee()
	g._clear_player_equipment()
	g.equip_active_slot = ""
	g.equip_phase = ""
	g.ads_held = false
	g.ads_toggled = false
	g.ads_alpha = 0.0
	g._equip_queued_class()


# ---- Who is ill

func count(sick: bool) -> int:
	var total := int(ill.has(-1) == sick)
	for bot in g.bots: total += int(ill.has(bot.slot) == sick)
	return total


# Teams are seen from this player, so they all change when this player falls ill.
func regroup() -> void:
	var mine: bool = ill.has(-1)
	for bot in g.bots:
		bot.team = 1 if ill.has(bot.slot) == mine else 2
		if bot.nametag: bot.nametag.text = "▼ " + bot.bot_name if bot.team == 1 else ""
	if g.online == null:
		g.allies_score = count(mine)
		g.axis_score = count(not mine)


func turn(bot, first := false) -> void:
	var slot: int = -1 if bot == null else bot.slot
	ill[slot] = true
	if first: armed[slot] = true
	else: take_guns(bot)
	regroup()


func take_guns(bot) -> void:
	armed.erase(-1 if bot == null else bot.slot)
	if bot == null:
		if g.player_dead or g.killcam_active: to_equip = true
		else: arm_player()
	else:
		arm(bot)


# Whoever dies as a survivor comes back ill, whatever killed them. The first infected has the guns until a kill.
func died(bot, killer = null, killed := false) -> void:
	if g.online: return
	if killed and killer != bot and is_ill(killer) and not has_knife(killer):
		if killer: take_guns(killer)
		else: # not in the middle of the shot
			armed.erase(-1)
			to_knife = true
	if started and not is_ill(bot):
		turn(bot)
		tell_last()


func tell_last() -> void:
	if not ill.has(-1) and count(false) == 1: say("LAST SURVIVOR")


func tell_first(bot) -> void:
	say("YOU ARE THE FIRST INFECTED   •   GET A KILL" if bot == null else "%s IS INFECTED" % bot.bot_name.to_upper())


func say(text: String) -> void:
	g.score_popup_label.text = text
	g.score_popup_timer = 3.5


# ---- The match

func tick(delta: float) -> void:
	if g.online == null and g.allies_score + g.axis_score == 0: regroup()
	if to_knife:
		to_knife = false
		take_guns(null)
	if g.online == null and not started and not g.prematch_active:
		left -= delta
		if left <= 0.0:
			started = true
			var able: Array = ([] if g.player_dead or g.killcam_active else [null]) + g.bots.filter(func(b): return b.alive)
			var first = able.pick_random()
			turn(first, true)
			tell_first(first)
	show_clock()


func show_clock() -> void:
	if g.prematch_active or g.prematch_hud_box == null: return
	var on: bool = not started and g.match_winner.is_empty()
	if not on and not g.prematch_hud_box.visible: return
	g.prematch_hud_box.visible = on
	g.prematch_hud_box.get_child(0).text = "FIRST INFECTED IN"
	var text := str(maxi(0, ceili(left)))
	if on and g.prematch_hud_num.text != text: g.prematch_hud_num.text = text


# "" while it goes on. Seen from this player, like the teams.
func result() -> String:
	if started and count(false) == 0: return "allies" if ill.has(-1) else "axis"
	if g.match_time_left <= 0.0: return "axis" if ill.has(-1) else "allies"
	return ""


# The ninth field of a row says who is ill, the first score how long the wait still is.
func from_server(frame: Array) -> void:
	var net = g.online
	var before := started
	started = frame[0] in ["play", "end"] and int(frame[3][0]) == 0
	left = float(frame[3][0])
	var changed := false
	for seat in frame[2].size():
		var row: Array = frame[2][seat]
		var state := int(row[8]) if row.size() > 8 else 0 # 1 has the knife, 2 is the first one and still has guns
		var now := state > 0
		var slot: int = -1 if seat == net.me else net.peers.find(seat)
		var bot = net.peer(seat)
		if now == ill.has(slot) and (state == 2) == armed.has(slot): continue
		changed = true
		net.team_map[seat] = 2 if now else 1
		if now: ill[slot] = true
		else: ill.erase(slot)
		if state == 2: armed[slot] = true
		else: armed.erase(slot)
		if bot == null:
			net.player_team = net.team_map[seat]
			if state == 2: pass
			elif int(row[1]) > 0 and not g.player_dead and not g.killcam_active: arm_player()
			else: to_equip = true
		elif net.ai.has(seat) and state != 2:
			arm(bot)
		if started and not before and now: tell_first(bot)
	if changed:
		regroup()
		if before: tell_last()


func side_name(team: int) -> String:
	return "INFECTED" if ill.has(-1) == (team == 1) else "SURVIVORS"
