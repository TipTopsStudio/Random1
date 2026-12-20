extends RefCounted

const LIVES := 3
const PUBLIC := ["ffa","tdm","dom"]
# Find Game lists them in this order.
const FIND := ["tdm","ffa","dom","gun","sticks","chamber","infected"]
const MODES := ["sticks","gun","chamber","infected"]
const MAX_SEATS := 12
const CROWD := 18 # Infected

static func seats(mode: String) -> int:
	return CROWD if mode == "infected" else (8 if mode in SOLO else MAX_SEATS)

# Nobody picks sides in the lobby.
static func sideless(mode: String) -> bool:
	return mode in SOLO or mode == "infected"

# Modes in which weapons have attachments and bots carry a whole class.
static func classes(mode: String) -> bool:
	return mode not in MODES or mode == "infected"

const PERKS := ["marathon","lightweight"] # everyone runs fast and forever
const SOLO := ["ffa","sticks","gun","chamber"]
const LADDER := ["m1911","deagle","coltanaconda","beretta393","r870","spas12",
	"model1887","mp7","ump45","msmc","acr","an94","honeybadger","famas",
	"rpd","cheytac","dsr50","rpg7","crossbow","bknife"]
const MELEE := -3
const THROW := -4
# Things other than weapons, in the order of their online numbers: -7, -8 and so on. Only add at the end.
const CAUSES := ["lightning", "swarm", "moab", "frag", "semtex", "claymore", "betty", "c4", "concussion", "fall"]
const CAUSE_NAMES := ["Lightning Strike", "Swarm", "M.O.A.B.", "Frag Grenade", "Semtex", "Claymore", "Bouncing Betty", "C4", "Concussion", "Fall Damage"]
const STREAKS := ["lightning", "swarm", "moab"]
const FIRST_CAUSE := -7

static func gun(stage: int) -> String:
	return LADDER[clampi(stage,0,LADDER.size()-1)]

# Scores double as completed stages in Gun Game. Late explosions cannot skip a gun.
static func scores(mode: String, attacker: int, victim: int, source: String) -> Vector2i:
	if mode == "chamber": return Vector2i(attacker+10,victim)
	if mode == "infected": return Vector2i(attacker+100,victim)
	if mode == "sticks":
		if source == "throwingknife":
			return Vector2i(attacker+5,0)
		return Vector2i(attacker+10,victim)
	if source == "melee":
		return Vector2i(attacker,maxi(0,victim-1))
	return Vector2i(attacker + int(source == gun(attacker) and attacker < LADDER.size()),victim)

static func cause(id: int, weapons: Array) -> String:
	var at := FIRST_CAUSE - id
	return CAUSES[at] if at in range(CAUSES.size()) else source(id, weapons)

static func source(id: int, weapons: Array) -> String:
	if id == THROW: return "throwingknife"
	if id == MELEE: return "melee"
	return weapons[id].key if id >= 0 and id < weapons.size() else ""
