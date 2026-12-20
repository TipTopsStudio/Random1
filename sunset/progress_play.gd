extends RefCounted
# Watches a match for player XP, weapon XP, medals, camo challenges and Pro perk challenges.
# Medals show in every match. Only public matches, with or without bots, add to the saved progress.

const Config = preload("res://sunset/loadout.gd")
const Progress = preload("res://sunset/progress.gd")
const Feed = preload("res://sunset/unlock_feed.gd")

# Metres from which a kill is a longshot.
const LONGSHOT := {"ASSAULT RIFLE": 28.0, "SUBMACHINE GUN": 20.0, "SHOTGUN": 12.0, "LIGHT MACHINE GUN": 28.0,
	"SNIPER RIFLE": 34.0, "HANDGUN": 18.0, "MACHINE PISTOL": 18.0}
const PELLETS := 0.12 # seconds in which the pellets of one shell arrive from the server
const SAVE_EVERY := 15.0

var g
var feed := Feed.new()
var counting := false
var clock := 0.0
var saved_at := 0.0
var kill := {} # the kill being scored: its weapon, and whether the advanced camos count
var shots := 0 # times the trigger went off
var opened := {} # bot slot, or online seat -> how it lost its full health
var full := {} # online seat -> had full health after the last frame
var nemesis := -1
var reloaded := -99.0
var aimed := -99.0
var aiming := false
var hurt := -99.0
var lined_up := -99.0 # a bullet went through two or more enemies
var gun_kill := -99.0
var blast := -99.0 # an explosion of somebody else went off close by
var wound := -99.0 # an enemy took health with something other than a knife
var stunned := -99.0
var counted_blast := -99.0
var daze_left := 0.0
var dazed := {} # bot slot -> until when a tactical grenade of the player holds it
var metres := 0.0
var match_xp := 0 # player XP earned in this match
var bonus := 0 # the part of it for playing to the end
var caps := 0 # flags the server has credited
var first_time := -1.0 # time on the match clock when the player came in
var over := false


func _init(game) -> void:
	g = game


func classic() -> bool:
	return g.game_mode not in Config.Party.MODES


# ---- Damage

func fired() -> void:
	shots += 1


# Called before the health goes down. Full health that falls to a single shot is a one-shot kill.
func hit(bot, by_player: bool) -> void:
	if bot.hp >= g.MAX_HEALTH:
		opened[bot.slot] = shots if by_player else -1
	elif not by_player:
		opened[bot.slot] = -1


# The server only tells how much health is left, so the hits are put together here.
func hit_online(from: int, seat: int, source: int) -> void:
	if full.get(seat, true):
		opened[seat] = {"by": from, "at": clock, "hits": 0}
	full[seat] = false
	if opened.has(seat):
		opened[seat].hits += 1
		if opened[seat].by != from:
			opened[seat].by = -1
	if seat != g.online.me or from == seat or not g._are_enemies(1, g.online.peer(from).team):
		return
	hurt = clock
	var key: String = g.online.weapons[source].key if source in range(g.online.weapons.size()) else ""
	if source == -1 or source <= Config.Party.FIRST_CAUSE or key in ["rpg7", "crossbow"]:
		if not g.player_dead: survived_blast()
	elif source != Config.Party.MELEE:
		wound = clock


func one_shot_online(seat: int, gun: String) -> bool:
	var start: Dictionary = opened.get(seat, {})
	if start.get("by", -1) != g.online.me:
		return false
	return start.hits == 1 or (Progress.weapon_class(gun) == "SHOTGUN" and clock - start.at <= PELLETS)


func after_frame(rows: Array) -> void:
	for i in rows.size():
		full[i] = int(rows[i][1]) >= 100
	var now := int(rows[g.online.me][5])
	for i in range(caps, now): player("capture")
	caps = now


# One bullet of the player went through this many people.
func bullet(people: int) -> void:
	if people > 1: lined_up = clock


func hurt_by_enemy() -> void:
	hurt = clock


# Someone else took or left a seat.
func forget(slot: int, seat: int) -> void:
	opened.erase(seat)
	full.erase(seat)
	dazed.erase(slot)
	if nemesis == slot: nemesis = -1


func died(killer) -> void:
	nemesis = killer.slot if killer else -1
	daze_left = 0.0
	wound = -99.0
	Progress.save()


# ---- Kills

# gun is the weapon, or anything else for knives, equipment and killstreaks.
func killed(bot, gun: String, head: bool, one_shot: bool, by_streak := false) -> void:
	if not Progress.is_weapon(gun): gun = ""
	kill = {"gun": gun, "open": Progress.advanced_open(gun)}
	var away: Vector3 = bot.body.position - g.actor.position
	var cat := Progress.weapon_class(gun)
	player("kill")
	_xp(Progress.KILL_XP)
	if not gun.is_empty():
		if one_shot if cat in Progress.ONE_SHOT_CLASSES else head:
			_camo("basic")
		if kill.open:
			if _bare(gun): _camo("cherry_blossom")
			if classic() and _no_perks(): _camo("carbon_fiber")
	if not classic(): # no medals there, but a headshot is a headshot
		if head:
			player("headshot")
			_xp(Progress.MEDAL_XP.headshot)
		return
	if not gun.is_empty():
		# The server reports both victims of one bullet together.
		if clock - lined_up < 0.5 and clock - gun_kill < 0.05:
			lined_up = -99.0
			g._award_medal("collateral", "COLLATERAL", "ONE BULLET, TWO KILLS")
		gun_kill = clock
	if nemesis == bot.slot:
		nemesis = -1
		g._award_medal("revenge", "REVENGE", "KILLED THE ENEMY WHO KILLED YOU")
	if not gun.is_empty():
		if one_shot: g._award_medal("oneshot", "ONE SHOT, ONE KILL", "FROM FULL HEALTH")
		if LONGSHOT.has(cat) and away.length() >= LONGSHOT[cat]:
			g._award_medal("longshot", "LONGSHOT", "%d METERS" % roundi(away.length()))
	if not by_streak: _perk_kill(bot, gun, away)


# Every medal comes through here. Returns what it gave, in words.
func medal(id: String) -> String:
	if not counting:
		return ""
	var gave := PackedStringArray()
	if player(id) > 0: gave.append("+%d XP" % Progress.PLAYER_XP[id])
	var xp: int = Progress.MEDAL_XP.get(id, 0)
	if kill.is_empty() or not Progress.counts(kill.gun):
		return "".join(gave)
	_xp(xp)
	if xp > 0: gave.append("+%d WEAPON XP" % xp)
	if kill.open:
		var far: bool = Progress.weapon_class(kill.gun) in Progress.LONGSHOT_CLASSES
		match id:
			"longshot": if far: _camo("fall")
			"revenge": if not far: _camo("fall")
			"doublekill": _camo("afterlife")
			"bloodthirsty": _camo("115")
	return "  •  ".join(gave)


func assisted(gun: String) -> void:
	player("assist")
	if counting: _tell(Progress.add_xp(gun, Progress.ASSIST_XP))


# ---- The player's own rank

func player(what: String) -> int:
	return _earn(Progress.PLAYER_XP.get(what, 0))


func _earn(amount: int) -> int:
	if not counting or amount <= 0:
		return 0
	_tell(Progress.add_player_xp(amount))
	match_xp += amount
	return amount


# The match bonus grows with the minutes played and the rank. A win pays it in full, a draw three quarters, a loss half.
func match_over(winner: String) -> void:
	if over: return
	over = true
	if first_time >= 0.0:
		var share := 1.0 if winner in ["you", "allies"] else (0.75 if winner == "draw" else 0.5)
		var minutes := maxf(0.0, first_time - g.match_time_left) / 60.0
		bonus = _earn(floori(share * minutes * (3.0 + Progress.player_level() * 0.5) * 10.0))
	Progress.save()


func _xp(amount: int) -> void:
	if counting: _tell(Progress.add_xp(kill.gun, amount))


func _camo(field: String) -> void:
	if counting: _tell(Progress.add_camo(kill.gun, field))


func _bare(gun: String) -> bool:
	return not g.attach.slots.any(func(slot): return slot.get("gun", "") == gun and not slot.fitted.is_empty())


func _no_perks() -> bool:
	return [Config.perk1_equip, Config.perk2_equip, Config.perk3_equip].all(func(p): return Config.get_perk_def(p).key == "none")


# ---- Pro perks

# One step of the challenge of an equipped perk.
func perk(key: String, amount := 1) -> void:
	if counting and classic() and Config.has_perk(key):
		_tell(Progress.add_pro(key, amount))


func _perk_kill(bot, gun: String, away: Vector3) -> void:
	if not gun.is_empty():
		perk("stopping_power")
		if clock - reloaded <= 5.0: perk("sleight_of_hand")
		if aiming and clock - aimed <= 1.0: perk("quickdraw")
		if g.ads_alpha < 0.5: perk("steady_aim")
	if Vector2(g.actor.velocity.x, g.actor.velocity.z).length() > 1.0: perk("lightweight")
	if clock - hurt <= 1.5: perk("toughness")
	if not g.perks.uavs.is_empty(): perk("ghost")
	if dazed.get(bot.slot, -1.0) >= clock: perk("tactical_mask")
	away.y = 0.0
	if away.length() > 0.2 and (-bot.body.global_basis.z).dot(away.normalized()) > 0.5: perk("ninja")


func reload_done() -> void:
	reloaded = clock


func sprinted(distance: float) -> void:
	metres += distance
	if metres >= 1.0:
		perk("marathon", int(metres))
		metres = fmod(metres, 1.0)


func daze(bot, seconds := 6.0) -> void:
	dazed[bot.slot] = clock + seconds


# A flash or stun of an enemy got to the player. It counts once they have lived through it.
func dazed_by_enemy() -> void:
	stunned = clock
	if not g.player_dead: daze_left = 2.0


func survived_blast() -> void:
	hurt = clock
	if clock - counted_blast > 0.4 and clock - stunned > 0.15:
		counted_blast = clock
		perk("flak_jacket")


# An explosion the server announced. Its damage may come in the frame before or after it.
func boom(at: Vector3) -> void:
	if at.distance_to(g.actor.position) < 7.5: blast = clock


# ---- Every tick

func update(delta: float) -> void:
	clock += delta
	if first_time < 0.0 and not g.prematch_active and g.match_winner.is_empty(): first_time = g.match_time_left
	if g.ads_held and not aiming: aimed = clock
	aiming = g.ads_held
	if absf(blast - wound) < 0.15 and not g.player_dead:
		survived_blast()
		blast = -99.0
		wound = -199.0
	if daze_left > 0.0 and not g.player_dead:
		daze_left -= delta
		if daze_left <= 0.0: perk("blast_shield")
	if clock - saved_at > SAVE_EVERY:
		saved_at = clock
		Progress.save()


func _tell(news: Array) -> void:
	for item in news: feed.push(item)
