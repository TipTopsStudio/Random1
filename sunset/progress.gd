extends RefCounted
# Player rank, weapon levels, camo challenges and Pro perk challenges: the rules, what has been done and the save file.
# sunset/progress_play.gd feeds it during public matches. Create a Class and the perks ask it what is unlocked.

const MEDAL_XP := {
	"headshot": 25, "longshot": 25, "revenge": 25, "oneshot": 25, "collateral": 50, "doublekill": 50, "triplekill": 75, "furykill": 100,
	"bloodthirsty": 100, "merciless": 200, "ruthless": 300, "relentless": 400, "brutal": 500, "nuclear": 1000,
}
const KILL_XP := 100
const ASSIST_XP := 25

const MAX_LEVEL := {
	"ASSAULT RIFLE": 31, "SUBMACHINE GUN": 31, "SHOTGUN": 25, "LIGHT MACHINE GUN": 31, "SNIPER RIFLE": 31,
	"HANDGUN": 20, "MACHINE PISTOL": 20,
}
const CLASS_NAMES := {
	"ASSAULT RIFLE": "Assault Rifles", "SUBMACHINE GUN": "SMGs", "SHOTGUN": "Shotguns", "LIGHT MACHINE GUN": "LMGs",
	"SNIPER RIFLE": "Sniper Rifles", "HANDGUN": "Handguns", "MACHINE PISTOL": "Machine Pistols",
}
# Basic attachments first.
const EASE := ["ironsights", "reflex", "elbit", "holo", "grip", "silencer", "fmj", "acog", "rapid", "semi", "burst",
	"longbarrel", "selectfire", "xmags", "tactical", "hybrid", "hamr", "vzoom", "shotgun", "infrared", "thermal", "flamer", "gl", "akimbo"]
const NINE_OF_31 := [2, 4, 7, 10, 13, 16, 20, 25, 30]

const BASIC := ["desert", "arctic", "multicam", "digital_urban", "hex", "blue_tiger", "red_tiger", "red", "kryptek"]
const ADVANCED := ["fall", "cherry_blossom", "carbon_fiber", "afterlife", "115"]
const HEADSHOTS := [5, 10, 15, 20, 30, 40, 50, 75, 100]
const ONE_SHOTS := [5, 10, 25, 50, 75, 100, 150, 200, 250]
const ONE_SHOT_CLASSES := ["SHOTGUN", "SNIPER RIFLE"]
const LONGSHOT_CLASSES := ["ASSAULT RIFLE", "LIGHT MACHINE GUN", "SNIPER RIFLE"]

const PRO := {
	"sleight_of_hand": [100, "Get %s kills within 5 seconds of reloading"],
	"scavenger": [150, "Collect %s ammunition packs"],
	"marathon": [30000, "Sprint %s meters"],
	"lightweight": [150, "Get %s kills while moving"],
	"flak_jacket": [75, "Survive %s enemy explosions"],
	"ghost": [100, "Get %s kills while an enemy UAV is active"],
	"hardline": [100, "Earn %s killstreak rewards"],
	"stopping_power": [250, "Get %s weapon kills"],
	"toughness": [100, "Get %s kills while taking enemy damage"],
	"quickdraw": [100, "Get %s kills within 1 second of aiming down sights"],
	"steady_aim": [150, "Get %s hip-fire kills"],
	"ninja": [75, "Get %s kills from behind"],
	"sitrep": [50, "Destroy %s pieces of enemy equipment"],
	"tactical_mask": [75, "Kill %s enemies affected by your tactical grenades"],
	"blast_shield": [75, "Survive %s enemy flashbangs or stun grenades"],
}

# ---- The player's rank. XP at which each level starts, 1 to 80, the same for every prestige.
const RANKS := [
	0, 800, 1900, 3100, 4900, 7100, 9600, 12400, 15600, 19200,
	23100, 27500, 32400, 37800, 43700, 50100, 57000, 64400, 72300, 80700,
	89600, 99000, 108900, 119300, 130200, 141600, 153500, 165900, 178800, 192200,
	206200, 220800, 236000, 251800, 268200, 285200, 302800, 321000, 339800, 359200,
	379200, 399800, 421000, 442800, 465200, 488200, 511800, 536000, 560800, 586200,
	612350, 639250, 666900, 695300, 724450, 754350, 785000, 816400, 848550, 881450,
	915100, 949500, 984650, 1020550, 1057200, 1094600, 1132750, 1171650, 1211300, 1251700,
	1292850, 1334500, 1377150, 1420300, 1464450, 1509100, 1554750, 1600900, 1648050, 1695700,
]
const PRESTIGE_XP := 1746200 # finishes level 80
const TOP_PRESTIGE := 10
const PLAYER_XP := {
	"kill": 100, "headshot": 50, "assist": 20, "capture": 200, "longshot": 50, "revenge": 50, "oneshot": 50, "collateral": 50,
	"firstblood": 100, "doublekill": 50, "triplekill": 75, "furykill": 100,
}

# The player level that opens each thing. What is not listed is open from the start.
const UNLOCKS := {
	"m4a1": 1, "g36c": 4, "famas": 8, "tavor": 13, "f2000": 18, "m27": 23, "ak47": 28, "scarh": 33, "galil": 38, "scarl": 44,
	"commando": 50, "acr": 56, "m8a1": 62, "honeybadger": 69, "an94": 77,
	"mp5k": 1, "mpl": 5, "pm9": 10, "pp90m1": 15, "ump45": 21, "p90": 27, "vector": 34, "pdw57": 41, "peacekeeper": 48, "msmc": 55,
	"ak74u": 63, "mp7": 71,
	"rpd": 3, "rpk": 14, "hk21": 25, "aug": 36, "mg36": 47, "l86": 58, "lsat": 70,
	"l118a": 6, "as50": 16, "cheytac": 26, "psg1": 35, "barrett": 45, "ballista": 54, "msr": 64, "dsr50": 75,
	"striker": 7, "r870": 22, "spas12": 40, "ksg": 60,
	"p99": 1, "cz75": 9, "m1911": 19, "coltanaconda": 32, "deagle": 51,
	"beretta393": 11, "fmg9": 42,
	"model1887": 24, "rpg7": 17, "crossbow": 37, "bknife": 53,
	"frag": 1, "semtex": 5, "claymore": 12, "throwingknife": 20, "betty": 31, "c4": 43,
	"flash": 1, "concussion": 4, "smoke": 13, "radar": 24, "emp": 30, "trophy": 39, "scrambler": 49,
	"sleight_of_hand": 1, "scavenger": 8, "marathon": 16, "flak_jacket": 25, "lightweight": 34,
	"quickdraw": 1, "hardline": 10, "toughness": 18, "ghost": 29, "stopping_power": 46,
	"steady_aim": 1, "tactical_mask": 9, "sitrep": 20, "blast_shield": 28, "ninja": 38,
}

# Before this level there are only the basic classes, after every prestige again.
const CLASS_LEVEL := 4
const CLASS_SLOTS := 5 # and one more for each of the first five prestiges

const HOME := "user://weapon_progress.cfg"
static var path := HOME
# Scripted runs see everything unlocked unless they ask for the real rules, and leave the player's save alone.
static var scripted := "--script" in OS.get_cmdline_args() or "--sunset-export-test" in OS.get_cmdline_user_args()
static var open_all := scripted
static var custom := false # in a custom game or its lobby: everything is open and nothing counts. Config.play_custom sets it.
static var guns := {} # weapon key -> {"xp", "basic" and the five advanced camos}
static var pro := {} # perk key -> progress
static var player := {"xp": 0, "prestige": 0} # XP of this prestige. Weapon XP has nothing to do with it.
# What unlock tokens were spent on. Every prestige gives one. Weapons, perks and equipment by key, attachments as "gun/attachment".
static var permanent := {}
static var loaded_from := ""
static var dirty := false
static var classes := {} # weapon key -> its class


# ---- The save file

static func fetch() -> void:
	if loaded_from == path:
		return
	loaded_from = path
	guns = {}
	pro = {}
	player = {"xp": 0, "prestige": 0}
	permanent = {}
	dirty = false
	if scripted and path == HOME:
		return
	var cfg := ConfigFile.new()
	# A save cut short by a crash leaves the one before it.
	if not (FileAccess.file_exists(path) and cfg.load(path) == OK):
		cfg = ConfigFile.new()
		if not (FileAccess.file_exists(path + ".bak") and cfg.load(path + ".bak") == OK):
			return
	for section in cfg.get_sections():
		for field in cfg.get_section_keys(section):
			var value = cfg.get_value(section, field)
			if not (value is int or value is float) or not is_finite(value):
				continue
			if section == "pro" and PRO.has(field):
				pro[field] = maxi(0, int(value))
			elif section == "permanent" and _can_keep(field):
				permanent[field] = 1
			elif section == "player" and player.has(field):
				player[field] = clampi(int(value), 0, PRESTIGE_XP if field == "xp" else TOP_PRESTIGE)
			elif not weapon_class(section).is_empty() and field in ["xp", "basic"] + ADVANCED:
				if not guns.has(section): guns[section] = {}
				guns[section][field] = maxi(0, int(value))
	for key in permanent.keys().slice(player.prestige): permanent.erase(key)


static func save() -> void:
	if not dirty or (scripted and path == HOME):
		return
	var cfg := ConfigFile.new()
	for key in guns:
		for field in guns[key]:
			cfg.set_value(key, field, guns[key][field])
	for key in pro:
		cfg.set_value("pro", key, pro[key])
	for key in permanent:
		cfg.set_value("permanent", key, 1)
	for key in player:
		cfg.set_value("player", key, player[key])
	if cfg.save(path + ".new") != OK:
		push_error("Could not save weapon progress")
		return
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	if DirAccess.rename_absolute(path + ".new", path) != OK:
		push_error("Could not save weapon progress")
		return
	dirty = false


# ---- The player's rank

static func player_level() -> int:
	fetch()
	return RANKS.bsearch(player.xp, false)


# XP since the current level and what the next one takes. After level 80 that is the prestige.
static func player_toward() -> Array:
	var at := player_level()
	var from: int = RANKS[at - 1]
	return [player.xp - from, (RANKS[at] if at < RANKS.size() else PRESTIGE_XP) - from]


static func share(way: Array) -> float:
	return clampf(float(way[0]) / way[1], 0.0, 1.0) if way[1] else 1.0


# Everything ever earned. Only what counts towards a rank is earned, so it ends with the last level of the last prestige.
static func lifetime_xp() -> int:
	fetch()
	return player.prestige * PRESTIGE_XP + player.xp


static func unlock_level(key: String) -> int:
	return UNLOCKS.get(key, 1)


static func class_slots() -> int:
	fetch()
	return CLASS_SLOTS + mini(player.prestige, 5)


static func _can_keep(key: String) -> bool:
	return UNLOCKS.has(key) or (key.count("/") == 1 and key.get_slice("/", 1) in attachment_order(key.get_slice("/", 0)))


# Unlock tokens not spent yet.
static func tokens() -> int:
	fetch()
	return maxi(0, player.prestige - permanent.size())


# Opens something for good, whatever the level and through every prestige.
static func use_token(key: String) -> bool:
	if tokens() < 1 or permanent.has(key) or not _can_keep(key):
		return false
	permanent[key] = 1
	dirty = true
	save()
	return true


# A prestige starts at level 1 again, so it locks them all again, except what a token was spent on.
static func has_item(key: String) -> bool:
	return open_all or custom or permanent.has(key) or player_level() >= unlock_level(key)


# What opens at this level, as {"def", "icon", "type"}.
static func opens_at(level: int) -> Array:
	var config = load("res://sunset/loadout.gd")
	var out := []
	if level == CLASS_LEVEL:
		out.append({"def": {"key": "", "name": "Create a Class"}, "icon": "", "type": "MENU", "title": "%d CLASS SLOTS" % class_slots()})
	for pair in [["WEAPON", config.PRIMARY_WEAPONS + config.SECONDARY_WEAPONS], ["EQUIPMENT", config.LETHAL_EQUIPMENT + config.TACTICAL_EQUIPMENT],
			["PERK", config.PERK1_LIST + config.PERK2_LIST + config.PERK3_LIST]]:
		for def in pair[1]:
			if unlock_level(def.key) != level or permanent.has(def.key): continue
			var icon: String = "res://sunset/portraits/%s.png" % def.key if pair[0] == "WEAPON" else config.get_perk_icon_path(def.key) if pair[0] == "PERK" else config.get_equip_icon_path(def.key)
			out.append({"def": def, "icon": icon, "type": pair[0]})
	return out


# The next level that opens something, or 0.
static func next_opening() -> int:
	var later := UNLOCKS.keys().filter(func(key): return not permanent.has(key)).map(func(key): return UNLOCKS[key])
	later = (later + [CLASS_LEVEL]).filter(func(at): return at > player_level())
	return later.min() if later else 0


# The rank as one number for the other players.
static func rank() -> int:
	return player_level() + player.prestige * 100


static func valid_rank(code: int) -> bool:
	return code / 100 in range(TOP_PRESTIGE + 1) and code % 100 in range(1, RANKS.size() + 1)


static func can_prestige() -> bool:
	fetch()
	return player.xp >= PRESTIGE_XP and player.prestige < TOP_PRESTIGE


# Back to level 1, which locks weapons, perks and equipment. Weapon levels start over too, and with them the attachments.
# Camos and their challenges, Pro perks, statistics and what tokens opened stay. It gives an unlock token and, five times, a class slot.
static func prestige_up() -> bool:
	if not can_prestige():
		return false
	player = {"xp": 0, "prestige": player.prestige + 1}
	for gun in guns: guns[gun].erase("xp")
	dirty = true
	save()
	return true


static func add_player_xp(amount: int) -> Array:
	var before := player_level()
	if amount <= 0 or player.xp >= PRESTIGE_XP:
		return []
	player.xp = mini(player.xp + amount, PRESTIGE_XP)
	dirty = true
	var news := []
	if player_level() > before:
		news.append({"kind": "rank", "title": "LEVEL UP", "name": "You reached level %d" % player_level(), "icon": "", "rank": rank()})
		for at in range(before + 1, player_level() + 1):
			for item in opens_at(at):
				news.append({"kind": "item", "title": item.get("title", item.type + " UNLOCKED"), "name": item.def.name, "icon": item.icon})
	if player.xp == PRESTIGE_XP:
		news.append({"kind": "rank", "title": "PRESTIGE AVAILABLE" if player.prestige < TOP_PRESTIGE else "MAXIMUM RANK",
			"name": "Open Barracks to prestige" if player.prestige < TOP_PRESTIGE else "Prestige 10, level 80 completed", "icon": "", "rank": rank()})
	return news


# ---- Weapons

# Launchers and specials have no levels or challenges. Their class is empty here.
static func weapon_class(gun: String) -> String:
	if classes.is_empty():
		var config = load("res://sunset/loadout.gd")
		for def in config.PRIMARY_WEAPONS + config.SECONDARY_WEAPONS:
			classes[def.key] = def.cat if MAX_LEVEL.has(def.cat) else ""
	return classes.get(gun, "")


static func is_weapon(gun: String) -> bool:
	weapon_class(gun)
	return classes.has(gun)


static func of_class(cat: String) -> Array:
	weapon_class("")
	return classes.keys().filter(func(gun): return classes[gun] == cat)


static func done(gun: String, field: String) -> int:
	fetch()
	return int(guns.get(gun, {}).get(field, 0))


# XP it takes to get from the level before to this one.
static func step(level: int) -> int:
	return 1500 + (level - 2) * 1000


static func total(level: int) -> int:
	return (level - 1) * 1500 + (level - 1) * (level - 2) * 500


static func top_level(gun: String) -> int:
	return MAX_LEVEL.get(weapon_class(gun), 1)


static func level(gun: String) -> int:
	var xp := done(gun, "xp")
	var at := 1
	while at < top_level(gun) and xp >= total(at + 1):
		at += 1
	return at


# XP since the current level and the XP the next one takes. The second is 0 at the top.
static func toward(gun: String) -> Array:
	var at := level(gun)
	return [0, 0] if at >= top_level(gun) else [done(gun, "xp") - total(at), step(at + 1)]


static func level_text(gun: String) -> String:
	if custom or weapon_class(gun).is_empty():
		return ""
	var way := toward(gun)
	return "LEVEL %d / %d" % [level(gun), top_level(gun)] + ("    •    %s / %s XP" % [count(way[0]), count(way[1])] if way[1] else "    •    MAX")


static func count(n: int) -> String:
	var text := str(n)
	for i in range(text.length() - 3, 0, -3):
		text = text.insert(i, ",")
	return text


# ---- Attachments

static func attachment_order(gun: String) -> Array:
	var list: Array = load("res://sunset/attachments.gd").available(gun)
	list.sort_custom(func(a, b): return EASE.find(a) < EASE.find(b))
	return list


# The first comes at level 2 and the last one level before the top.
static func attachment_level(gun: String, id: String) -> int:
	var list := attachment_order(gun)
	var at := list.find(id)
	if at < 0 or weapon_class(gun).is_empty():
		return 1
	if list.size() == 9 and top_level(gun) == 31:
		return NINE_OF_31[at]
	return roundi(2.0 + at * (top_level(gun) - 3.0) / maxi(1, list.size() - 1))


static func has_attachment(gun: String, id: String) -> bool:
	return open_all or custom or permanent.has(gun + "/" + id) or level(gun) >= attachment_level(gun, id)


# ---- Camos

# The five after Kryptek count once Kryptek is there.
static func advanced_open(gun: String) -> bool:
	return done(gun, "basic") >= _steps(gun)[-1]


static func _steps(gun: String) -> Array:
	return ONE_SHOTS if weapon_class(gun) in ONE_SHOT_CLASSES else HEADSHOTS


static func camo_goal(gun: String, camo: String) -> int:
	var cat := weapon_class(gun)
	if camo in BASIC:
		return _steps(gun)[BASIC.find(camo)]
	match camo:
		"fall": return 10 if cat in LONGSHOT_CLASSES else 30
		"cherry_blossom", "carbon_fiber": return 50 if cat in ONE_SHOT_CLASSES else 150
		"afterlife": return 5 if cat in ONE_SHOT_CLASSES else 20
		"115": return 10
		"gold": return 14
		"diamond": return of_class(cat).size()
		"dark_matter": return MAX_LEVEL.size()
	return 0


static func camo_count(gun: String, camo: String) -> int:
	if camo in BASIC:
		return mini(done(gun, "basic"), camo_goal(gun, camo))
	if camo in ADVANCED:
		return mini(done(gun, camo), camo_goal(gun, camo))
	match camo:
		"gold": return (BASIC + ADVANCED).filter(func(c): return earned(gun, c)).size()
		"diamond": return of_class(weapon_class(gun)).filter(func(other): return earned(other, "gold")).size()
		"dark_matter": return MAX_LEVEL.keys().filter(func(cat): return earned(of_class(cat)[0], "diamond")).size()
	return 0


static func earned(gun: String, camo: String) -> bool:
	if camo.is_empty():
		return true
	# Dark Matter asks for all seven classes, so it is closed on every weapon until then.
	if weapon_class(gun).is_empty() and camo != "dark_matter":
		return true
	return camo_count(gun, camo) >= camo_goal(gun, camo)


static func has_camo(gun: String, camo: String) -> bool:
	return open_all or ((custom or earned(gun, camo)) and shows_camo(gun, camo))


# Diamond and Dark Matter are a secret until they are earned, in custom games too. Launchers have no challenges, so they wait for the first class with Diamond.
static func shows_camo(gun: String, camo: String) -> bool:
	if open_all or camo not in ["diamond", "dark_matter"]:
		return true
	if camo == "diamond" and weapon_class(gun).is_empty():
		return MAX_LEVEL.keys().any(func(cat): return earned(of_class(cat)[0], "diamond"))
	return earned(gun, camo)


static func camo_task(gun: String, camo: String) -> String:
	var cat := weapon_class(gun)
	var goal := camo_goal(gun, camo)
	if camo in BASIC:
		return ("Get %d one-shot kills" if cat in ONE_SHOT_CLASSES else "Get %d headshots") % goal
	match camo:
		"fall": return ("Earn %d Longshot medals" if cat in LONGSHOT_CLASSES else "Earn %d Revenge medals") % goal
		"cherry_blossom": return "Get %d kills with no attachments on this weapon" % goal
		"carbon_fiber": return "Get %d kills with no perks equipped" % goal
		"afterlife": return "Earn %d Double Kill medals" % goal
		"115": return "Earn %d Bloodthirsty medals" % goal
		"gold": return "Unlock the 14 camos before it"
		"diamond": return "Unlock Gold on all %d %s" % [goal, CLASS_NAMES.get(cat, "")]
		"dark_matter": return "Unlock Diamond in all seven weapon classes"
	return ""


# ---- Pro perks

static func has_pro(perk: String) -> bool:
	fetch()
	return open_all or custom or (PRO.has(perk) and int(pro.get(perk, 0)) >= PRO[perk][0])


static func pro_count(perk: String) -> int:
	fetch()
	return mini(int(pro.get(perk, 0)), PRO[perk][0]) if PRO.has(perk) else 0


static func pro_task(perk: String) -> String:
	return PRO[perk][1] % count(PRO[perk][0]) if PRO.has(perk) else ""


# ---- Adding to it. Each returns what it unlocked, as {"kind", "title", "name", "icon"}.

# A gun from the ground, from a basic class or from a party mode gets neither XP nor camos until the player has unlocked it.
static func counts(gun: String) -> bool:
	return not weapon_class(gun).is_empty() and has_item(gun)


static func add_xp(gun: String, amount: int) -> Array:
	if not counts(gun) or amount <= 0:
		return []
	var before := level(gun)
	_add(gun, "xp", amount)
	var news := []
	var config = load("res://sunset/loadout.gd")
	var parts = load("res://sunset/attachments.gd")
	var def: Dictionary = config.get_weapon_def(gun)
	for at in range(before + 1, level(gun) + 1):
		news.append({"kind": "level", "title": "WEAPON LEVEL %d" % at, "name": def.name, "icon": "res://sunset/portraits/%s.png" % gun})
		for id in attachment_order(gun):
			if attachment_level(gun, id) == at:
				news.append({"kind": "attachment", "title": "ATTACHMENT UNLOCKED", "name": "%s  •  %s" % [parts.label(gun, id), def.name], "icon": parts.ICON % [parts.GUNS[gun].game, id]})
	return news


# "basic" or one of the five advanced camos. The caller decides whether the advanced ones count yet.
static func add_camo(gun: String, field: String, amount := 1) -> Array:
	var cat := weapon_class(gun)
	if not counts(gun):
		return []
	var before := _earned_list(gun)
	var diamond := earned(gun, "diamond")
	var dark := earned(gun, "dark_matter")
	_add(gun, field, amount)
	var config = load("res://sunset/loadout.gd")
	var fresh := _earned_list(gun).filter(func(camo): return camo not in before)
	if not diamond and earned(gun, "diamond"): fresh.append("diamond")
	if not dark and earned(gun, "dark_matter"): fresh.append("dark_matter")
	return fresh.map(func(camo):
		var finish: Dictionary = config.CAMOS[config.CAMOS.find_custom(func(c): return c.key == camo)]
		var owner: String = {"diamond": "All " + CLASS_NAMES[cat], "dark_matter": "All weapons"}.get(camo, config.get_weapon_def(gun).name)
		return {"kind": "camo", "title": "CAMO UNLOCKED", "name": "%s  •  %s" % [finish.name, owner], "icon": "res://assets/camo/%s/icon.png" % camo})


static func _earned_list(gun: String) -> Array:
	return (BASIC + ADVANCED + ["gold"]).filter(func(camo): return earned(gun, camo))


static func add_pro(perk: String, amount := 1) -> Array:
	fetch()
	if not PRO.has(perk) or amount <= 0 or int(pro.get(perk, 0)) >= PRO[perk][0]:
		return []
	pro[perk] = int(pro.get(perk, 0)) + amount
	dirty = true
	if pro[perk] < PRO[perk][0]:
		return []
	var config = load("res://sunset/loadout.gd")
	for def in config.PERK1_LIST + config.PERK2_LIST + config.PERK3_LIST:
		if def.key == perk:
			return [{"kind": "pro", "title": "PRO PERK UNLOCKED", "name": def.name + " Pro", "icon": config.get_pro_icon_path(perk)}]
	return []


static func _add(gun: String, field: String, amount: int) -> void:
	fetch()
	if not guns.has(gun): guns[gun] = {}
	guns[gun][field] = int(guns[gun].get(field, 0)) + amount
	dirty = true
