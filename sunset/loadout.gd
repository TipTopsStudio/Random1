extends RefCounted

# Shared loadout state between Main Menu / Custom Game (Create-a-Class) and in-game (sunset/play.tscn)
static var active_class_idx := 0
static var primary_weapon := "AN-94"
static var secondary_weapon := "Desert Eagle"
static var primary_camo := "Default"
static var secondary_camo := "Default"
static var primary_attachments: Array = []
static var secondary_attachments: Array = []
static var lethal_equip := "Frag"
static var tactical_equip := "Flashbang"
static var perk1_equip := "Sleight of Hand"
static var perk2_equip := "Quickdraw"
static var perk3_equip := "Steady Aim"

# 10 Custom Class slots. settle_classes replaces what the player level has not opened yet, once.
static var custom_classes: Array[Dictionary] = DEFAULT_CLASSES.duplicate(true)
const DEFAULT_CLASSES: Array[Dictionary] = [
	{"name": "CUSTOM CLASS 1",  "primary": "AN-94",        "secondary": "Desert Eagle", "primary_camo": "Default", "secondary_camo": "Default", "lethal": "Frag",           "tactical": "Flashbang",      "perk1": "Sleight of Hand", "perk2": "Quickdraw", "perk3": "Steady Aim"},
	{"name": "CUSTOM CLASS 2",  "primary": "Honey Badger", "secondary": "P99",          "primary_camo": "Default", "secondary_camo": "Default", "lethal": "Semtex",         "tactical": "Concussion",     "perk1": "Sleight of Hand", "perk2": "Quickdraw", "perk3": "Steady Aim"},
	{"name": "CUSTOM CLASS 3",  "primary": "ACR 6.8",      "secondary": "FMG9",         "primary_camo": "Default", "secondary_camo": "Default", "lethal": "Semtex",         "tactical": "Flashbang",      "perk1": "Sleight of Hand", "perk2": "Quickdraw", "perk3": "Steady Aim"},
	{"name": "CUSTOM CLASS 4",  "primary": "M4A1",         "secondary": "M93 Raffica",  "primary_camo": "Default", "secondary_camo": "Default", "lethal": "Frag",           "tactical": "Smoke Grenade",  "perk1": "Sleight of Hand", "perk2": "Quickdraw", "perk3": "Steady Aim"},
	{"name": "CUSTOM CLASS 5",  "primary": "SCAR-H",       "secondary": "CZ75",         "primary_camo": "Default", "secondary_camo": "Default", "lethal": "C4",             "tactical": "EMP Grenade",    "perk1": "Sleight of Hand", "perk2": "Quickdraw", "perk3": "Steady Aim"},
	{"name": "CUSTOM CLASS 6",  "primary": "MP7",          "secondary": ".44 Magnum",   "primary_camo": "Default", "secondary_camo": "Default", "lethal": "Throwing Knife", "tactical": "Concussion",     "perk1": "Sleight of Hand", "perk2": "Quickdraw", "perk3": "Steady Aim"},
	{"name": "CUSTOM CLASS 7",  "primary": "MSMC",         "secondary": "M1911",        "primary_camo": "Default", "secondary_camo": "Default", "lethal": "Semtex",         "tactical": "Portable Radar", "perk1": "Sleight of Hand", "perk2": "Quickdraw", "perk3": "Steady Aim"},
	{"name": "CUSTOM CLASS 8",  "primary": "Intervention", "secondary": "Desert Eagle", "primary_camo": "Default", "secondary_camo": "Default", "lethal": "Throwing Knife", "tactical": "Trophy System",  "perk1": "Sleight of Hand", "perk2": "Quickdraw", "perk3": "Steady Aim"},
	{"name": "CUSTOM CLASS 9",  "primary": "DSR 50",       "secondary": "Model 1887",   "primary_camo": "Default", "secondary_camo": "Default", "lethal": "Claymore",       "tactical": "Scrambler",      "perk1": "Sleight of Hand", "perk2": "Quickdraw", "perk3": "Steady Aim"},
	{"name": "CUSTOM CLASS 10", "primary": "R870 MCS",     "secondary": "RPG-7",        "primary_camo": "Default", "secondary_camo": "Default", "lethal": "Bouncing Betty", "tactical": "Flashbang",      "perk1": "Sleight of Hand", "perk2": "Quickdraw", "perk3": "Steady Aim"},
]

# The only classes before Create a Class opens. They work at any level and cannot be changed.
const BASIC_CLASSES: Array[Dictionary] = [
	{"name": "ASSAULT", "primary": "M27", "secondary": "M1911", "primary_camo": "Default", "secondary_camo": "Default",
		"primary_attachments": ["reflex", "grip"], "secondary_attachments": ["xmags"],
		"lethal": "Frag", "tactical": "Flashbang", "perk1": "Sleight of Hand", "perk2": "Stopping Power", "perk3": "Steady Aim"},
	{"name": "SMG", "primary": "Vector K10", "secondary": "FMG9", "primary_camo": "Default", "secondary_camo": "Default",
		"primary_attachments": ["reflex", "longbarrel"], "secondary_attachments": ["xmags"],
		"lethal": "Semtex", "tactical": "Concussion", "perk1": "Lightweight", "perk2": "Quickdraw", "perk3": "Steady Aim"},
	{"name": "LMG", "primary": "HK21", "secondary": "Desert Eagle", "primary_camo": "Default", "secondary_camo": "Default",
		"primary_attachments": ["reflex", "fmj"], "secondary_attachments": ["fmj"],
		"lethal": "Claymore", "tactical": "Trophy System", "perk1": "Flak Jacket", "perk2": "Toughness", "perk3": "SitRep"},
	{"name": "SNIPER", "primary": "AS50", "secondary": "M93 Raffica", "primary_camo": "Default", "secondary_camo": "Default",
		"primary_attachments": ["fmj", "xmags"], "secondary_attachments": ["silencer"],
		"lethal": "Bouncing Betty", "tactical": "Portable Radar", "perk1": "Sleight of Hand", "perk2": "Ghost", "perk3": "Ninja"},
]

# Custom Game lobby settings
const MAPS := [
	{"id": "nuketown", "preview": preload("res://sunset/avenue.jpg"), "name": "NUKETOWN", "scene": "res://sunset/play.tscn", "desc": "Nevada Nuclear Test Site  •  Close-Quarters Classic"},
]
static var selected_map_idx := 0
static var return_to_lobby := false
const Party = preload("res://sunset/party_modes.gd")
const Attachments = preload("res://sunset/attachments.gd")
const Progress = preload("res://sunset/progress.gd")
const ATTACHMENT_LIMITS := {"primary": 2, "secondary": 1}
static var game_mode := "tdm"
static var score_limit_tdm := 100
static var score_limit_dom := 200
static var score_limit_ffa := 30
const MAX_TEAM_BOTS := 5
const MAX_ENEMY_BOTS := 6
const MAX_FFA_BOTS := 8
const MAX_BOTS := MAX_TEAM_BOTS + MAX_ENEMY_BOTS
static var infected_bots := 17:
	set(value):
		infected_bots = clampi(value, 0, Party.CROWD - 1)
static var mode_perks := [] # what Infected gives this player
static var team_bots := 3
static var enemy_bots := 3
static var ffa_bots := 6:
	set(value):
		ffa_bots = clampi(value, 0, MAX_FFA_BOTS)
static var match_minutes := 10
# Existing scripts can still request a balanced lobby by setting the total.
static var bot_count: int:
	get:
		if game_mode == "infected": return infected_bots
		return ffa_bots if game_mode in Party.SOLO else team_bots + enemy_bots
	set(value):
		if game_mode == "infected":
			infected_bots = value
			return
		var count := clampi(value, 0, MAX_BOTS)
		if game_mode in Party.SOLO:
			ffa_bots = count
		else:
			team_bots = count / 2
			enemy_bots = count - team_bots
static var bot_difficulty := 1 # 0=Recruit, 1=Regular, 2=Hardened, 3=Veteran
static var bots_start_enabled := true

const BOT_DIFF_NAMES := ["RECRUIT", "REGULAR", "HARDENED", "VETERAN"]

# Global Player Settings (shared between Main Menu Settings and in-game Pause Menu)
static var mouse_sens := 0.0022
static var aim_sens := 1.0
static var scoped_aim_sens := 1.0
static var fov_deg := 70.0
static var aim_toggle_mode := false # Hold by default
static var sprint_toggle_mode := false # Hold by default
static var master_volume := 0.25
static var show_fps := false
static var replay_height := 0

const MAX_REPLAY_SIZE := Vector2(2560,1440)

static func replay_scale(win: Window) -> float:
	var limit := MAX_REPLAY_SIZE
	if replay_height > 0:
		limit *= replay_height / MAX_REPLAY_SIZE.y
	var size := Vector2(win.size).max(Vector2.ONE)
	return minf(win.scaling_3d_scale, minf(limit.x / size.x,limit.y / size.y))

static func cycle_replay() -> void:
	replay_height = {0:1080,1080:1440,1440:0}[replay_height]
	save_tuning()

static func replay_label() -> String:
	return "KILLCAM     /     " + ("AUTO" if replay_height == 0 else "%dp" % replay_height)


const DEFAULT_KEYBINDS := {
	"move_forward": KEY_W,
	"move_back": KEY_S,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"jump": KEY_SPACE,
	"sprint": KEY_SHIFT,
	"crouch": KEY_C,
	"prone": KEY_Z,
	"reload": KEY_R,
	"attachment": KEY_X,
	"primary": KEY_1,
	"secondary": KEY_2,
	"swap_weapon": KEY_Q,
	"lethal": KEY_G,
	"tactical": KEY_T,
	"melee": KEY_E,
	"interact": KEY_F,
	"streak_uav": KEY_3,
	"streak_lightning": KEY_4,
	"streak_swarm": KEY_5,
	"streak_moab": KEY_6,
	"third_person": KEY_V,
	"scoreboard": KEY_TAB,
}

const KEYBIND_LABELS := [
	["move_forward", "MOVE FORWARD"],
	["move_back", "MOVE BACKWARD"],
	["move_left", "MOVE LEFT"],
	["move_right", "MOVE RIGHT"],
	["jump", "JUMP / MANTLE"],
	["sprint", "SPRINT"],
	["crouch", "CROUCH"],
	["prone", "PRONE"],
	["reload", "RELOAD"],
	["attachment", "USE ATTACHMENT"],
	["primary", "PRIMARY WEAPON"],
	["secondary", "SECONDARY WEAPON"],
	["swap_weapon", "SWITCH WEAPON"],
	["lethal", "LETHAL EQUIPMENT"],
	["tactical", "TACTICAL EQUIPMENT"],
	["melee", "MELEE / KNIFE"],
	["interact", "PICK UP / INTERACT"],
	["streak_uav", "KILLSTREAK: UAV"],
	["streak_lightning", "KILLSTREAK: LIGHTNING STRIKE"],
	["streak_swarm", "KILLSTREAK: SWARM"],
	["streak_moab", "KILLSTREAK: M.O.A.B."],
	["third_person", "THIRD PERSON VIEW"],
	["scoreboard", "SCOREBOARD"],
]

static var keybinds: Dictionary = DEFAULT_KEYBINDS.duplicate()


static func get_bind(action: String) -> int:
	return int(keybinds.get(action, DEFAULT_KEYBINDS.get(action, KEY_NONE)))


static func get_bind_label(action: String) -> String:
	var kc := get_bind(action)
	if kc == KEY_SPACE: return "SPACE"
	if kc == KEY_SHIFT: return "SHIFT"
	if kc == KEY_CTRL: return "CTRL"
	if kc == KEY_TAB: return "TAB"
	return OS.get_keycode_string(kc).to_upper()


static func set_bind(action: String, kc: int) -> void:
	keybinds[action] = kc
	save_tuning()


static func reset_keybinds() -> void:
	keybinds = DEFAULT_KEYBINDS.duplicate()
	save_tuning()

const PRIMARY_WEAPONS := [
	{"key": "an94",    "name": "AN-94",          "cat": "ASSAULT RIFLE", "game": "bo2", "glb": "res://sunset/cast/an94_viewmodel.glb",    "camo_filter": "an94_camo"},
	{"key": "tavor",   "name": "TAR-21",         "cat": "ASSAULT RIFLE", "game": "mw2", "glb": "res://sunset/cast/tavor_viewmodel.glb",   "camo_filter": "tavor"},
	{"key": "m4a1",    "name": "M4A1",           "cat": "ASSAULT RIFLE", "game": "mw2", "glb": "res://sunset/cast/m4a1_viewmodel.glb",    "camo_filter": "m4_short"},
	{"key": "f2000",   "name": "F2000",          "cat": "ASSAULT RIFLE", "game": "mw2", "glb": "res://sunset/cast/f2000_viewmodel.glb",   "camo_filter": "fn2000"},
	{"key": "ump45",   "name": "UMP45",          "cat": "SUBMACHINE GUN","game": "mw2", "glb": "res://sunset/cast/ump45_viewmodel.glb",   "camo_filter": "ump45"},
	{"key": "rpd",     "name": "RPD",            "cat": "LIGHT MACHINE GUN","game": "mw2", "glb": "res://sunset/cast/rpd_viewmodel.glb",  "camo_filter": "rpd"},
	{"key": "aug",     "name": "AUG HBAR",       "cat": "LIGHT MACHINE GUN","game": "mw2", "glb": "res://sunset/cast/aug_viewmodel.glb",  "camo_filter": "steyr"},
	{"key": "cheytac", "name": "Intervention",   "cat": "SNIPER RIFLE",  "game": "mw2", "glb": "res://sunset/cast/cheytac_viewmodel.glb", "camo_filter": "cheytac"},
	{"key": "barrett", "name": "Barrett .50cal", "cat": "SNIPER RIFLE",  "game": "mw2", "glb": "res://sunset/cast/barrett_viewmodel.glb", "camo_filter": "weapon_m82"},
	{"key": "acr",     "name": "ACR 6.8",        "cat": "ASSAULT RIFLE", "game": "mw3", "glb": "res://sunset/cast/acr_viewmodel.glb",     "camo_filter": "remington_acr"},
	{"key": "g36c",    "name": "G36C",           "cat": "ASSAULT RIFLE", "game": "mw3", "glb": "res://sunset/cast/g36c_viewmodel.glb",    "camo_filter": "g36_iw5"},
	{"key": "scarl",   "name": "SCAR-L",         "cat": "ASSAULT RIFLE", "game": "mw3", "glb": "res://sunset/cast/scarl_viewmodel.glb",   "camo_filter": "scar_l"},
	{"key": "p90",     "name": "P90",            "cat": "SUBMACHINE GUN","game": "mw3", "glb": "res://sunset/cast/p90_viewmodel.glb",     "camo_filter": "p90_iw5"},
	{"key": "pp90m1",  "name": "PP90M1",         "cat": "SUBMACHINE GUN","game": "mw3", "glb": "res://sunset/cast/pp90m1_viewmodel.glb",  "camo_filter": "pp90m1"},
	{"key": "mp7",     "name": "MP7",            "cat": "SUBMACHINE GUN","game": "mw3", "glb": "res://sunset/cast/mp7_viewmodel.glb",     "camo_filter": "mp7"},
	{"key": "msr",     "name": "MSR",            "cat": "SNIPER RIFLE",  "game": "mw3", "glb": "res://sunset/cast/msr_viewmodel.glb",     "camo_filter": "remington_msr"},
	{"key": "as50",    "name": "AS50",           "cat": "SNIPER RIFLE",  "game": "mw3", "glb": "res://sunset/cast/as50_viewmodel.glb",    "camo_filter": "as50"},
	{"key": "striker", "name": "Striker",        "cat": "SHOTGUN",       "game": "mw3", "glb": "res://sunset/cast/striker_viewmodel.glb", "camo_filter": "striker_iw5"},
	{"key": "pm9",     "name": "PM-9 (M9)",      "cat": "SUBMACHINE GUN","game": "mw3", "glb": "res://sunset/cast/pm9_viewmodel.glb",     "camo_filter": "uzi_m9"},
	{"key": "l86",     "name": "L86 LSW",        "cat": "LIGHT MACHINE GUN","game": "mw3", "glb": "res://sunset/cast/l86_viewmodel.glb",  "camo_filter": "sa80_iw5"},
	{"key": "mg36",    "name": "MG36",           "cat": "LIGHT MACHINE GUN","game": "mw3", "glb": "res://sunset/cast/mg36_viewmodel.glb", "camo_filter": "mg36"},
	{"key": "l118a",    "name": "L118A",          "cat": "SNIPER RIFLE",      "game": "mw3", "glb": "res://sunset/cast/l118a_viewmodel.glb",    "camo_filter": "l_96_a1"},
	{"key": "famas",    "name": "FAMAS",          "cat": "ASSAULT RIFLE",     "game": "bo1", "glb": "res://sunset/cast/famas_viewmodel.glb",    "camo_filter": "weapon_famas"},
	{"key": "galil",    "name": "Galil",          "cat": "ASSAULT RIFLE",     "game": "bo1", "glb": "res://sunset/cast/galil_viewmodel.glb",    "camo_filter": "weapon_galil"},
	{"key": "commando", "name": "Commando",       "cat": "ASSAULT RIFLE",     "game": "bo1", "glb": "res://sunset/cast/commando_viewmodel.glb", "camo_filter": "weapon_commando"},
	{"key": "ak47",     "name": "AK-47",          "cat": "ASSAULT RIFLE",     "game": "bo1", "glb": "res://sunset/cast/ak47_viewmodel.glb",     "camo_filter": "ak47_gunset"},
	{"key": "ak74u",    "name": "AK-74u",         "cat": "SUBMACHINE GUN",    "game": "bo1", "glb": "res://sunset/cast/ak74u_viewmodel.glb",    "camo_filter": "ak74u"},
	{"key": "mp5k",     "name": "MP5K",           "cat": "SUBMACHINE GUN",    "game": "bo1", "glb": "res://sunset/cast/mp5k_viewmodel.glb",     "camo_filter": "weapon_mp5"},
	{"key": "mpl",      "name": "MPL",            "cat": "SUBMACHINE GUN",    "game": "bo1", "glb": "res://sunset/cast/mpl_viewmodel.glb",      "camo_filter": "weapon_mpl"},
	{"key": "spas12",   "name": "SPAS-12",        "cat": "SHOTGUN",           "game": "bo1", "glb": "res://sunset/cast/spas12_viewmodel.glb",   "camo_filter": "weapon_spas"},
	{"key": "hk21",     "name": "HK21",           "cat": "LIGHT MACHINE GUN", "game": "bo1", "glb": "res://sunset/cast/hk21_viewmodel.glb",     "camo_filter": "weapon_hk21"},
	{"key": "rpk",      "name": "RPK",            "cat": "LIGHT MACHINE GUN", "game": "bo1", "glb": "res://sunset/cast/rpk_viewmodel.glb",      "camo_filter": "weapon_rpk"},
	{"key": "psg1",        "name": "PSG1",           "cat": "SNIPER RIFLE",      "game": "bo1", "glb": "res://sunset/cast/psg1_viewmodel.glb",        "camo_filter": "weapon_psg1"},
	{"key": "scarh",       "name": "SCAR-H",         "cat": "ASSAULT RIFLE",     "game": "bo2", "glb": "res://sunset/cast/scarh_viewmodel.glb",       "camo_filter": "scarh"},
	{"key": "m27",         "name": "M27",            "cat": "ASSAULT RIFLE",     "game": "bo2", "glb": "res://sunset/cast/m27_viewmodel.glb",         "camo_filter": "hk416"},
	{"key": "m8a1",        "name": "M8A1",           "cat": "ASSAULT RIFLE",     "game": "bo2", "glb": "res://sunset/cast/m8a1_viewmodel.glb",        "camo_filter": "ar_xm8"},
	{"key": "pdw57",       "name": "PDW-57",         "cat": "SUBMACHINE GUN",    "game": "bo2", "glb": "res://sunset/cast/pdw57_viewmodel.glb",       "camo_filter": "pdw57"},
	{"key": "vector",      "name": "Vector K10",     "cat": "SUBMACHINE GUN",    "game": "bo2", "glb": "res://sunset/cast/vector_viewmodel.glb",      "camo_filter": "smg_vector"},
	{"key": "msmc",        "name": "MSMC",           "cat": "SUBMACHINE GUN",    "game": "bo2", "glb": "res://sunset/cast/msmc_viewmodel.glb",        "camo_filter": "smg_msmc"},
	{"key": "peacekeeper", "name": "Peacekeeper",    "cat": "SUBMACHINE GUN",    "game": "bo2", "glb": "res://sunset/cast/peacekeeper_viewmodel.glb", "camo_filter": "peacekeeper"},
	{"key": "r870",        "name": "R870 MCS",       "cat": "SHOTGUN",           "game": "bo2", "glb": "res://sunset/cast/r870_viewmodel.glb",        "camo_filter": "870mcs"},
	{"key": "ksg",         "name": "KSG",            "cat": "SHOTGUN",           "game": "bo2", "glb": "res://sunset/cast/ksg_viewmodel.glb",         "camo_filter": "shotty_ksg"},
	{"key": "lsat",        "name": "LSAT",           "cat": "LIGHT MACHINE GUN", "game": "bo2", "glb": "res://sunset/cast/lsat_viewmodel.glb",        "camo_filter": "lmg_lsat"},
	{"key": "dsr50",       "name": "DSR 50",         "cat": "SNIPER RIFLE",      "game": "bo2", "glb": "res://sunset/cast/dsr50_viewmodel.glb",       "camo_filter": "dsr50"},
	{"key": "ballista",    "name": "Ballista",       "cat": "SNIPER RIFLE",      "game": "bo2",    "glb": "res://sunset/cast/ballista_viewmodel.glb",    "camo_filter": "ballista"},
	{"key": "honeybadger", "name": "Honey Badger",   "cat": "ASSAULT RIFLE",     "game": "ghosts", "glb": "res://sunset/cast/honeybadger_viewmodel.glb", "camo_filter": "honeybadger"},
]

const SECONDARY_WEAPONS := [
	{"key": "deagle",       "name": "Desert Eagle", "cat": "HANDGUN",        "game": "mw2", "glb": "res://sunset/cast/deagle_viewmodel.glb",       "camo_filter": "desert_eagle"},
	{"key": "coltanaconda", "name": ".44 Magnum",   "cat": "HANDGUN",        "game": "mw2", "glb": "res://sunset/cast/coltanaconda_viewmodel.glb", "camo_filter": "anaconda"},
	{"key": "model1887",    "name": "Model 1887",   "cat": "SHOTGUN",        "game": "mw2", "glb": "res://sunset/cast/model1887_viewmodel.glb",    "camo_filter": "1887"},
	{"key": "beretta393",   "name": "M93 Raffica",  "cat": "MACHINE PISTOL", "game": "mw2", "glb": "res://sunset/cast/beretta393_viewmodel.glb",   "camo_filter": "beretta"},
	{"key": "fmg9",         "name": "FMG9",         "cat": "MACHINE PISTOL", "game": "mw3", "glb": "res://sunset/cast/fmg9_viewmodel.glb",         "camo_filter": "fmg"},
	{"key": "p99",          "name": "P99",          "cat": "HANDGUN",        "game": "mw3", "glb": "res://sunset/cast/p99_viewmodel.glb",          "camo_filter": "walther_p99"},
	{"key": "rpg7",         "name": "RPG-7",           "cat": "LAUNCHER",       "game": "mw3", "glb": "res://sunset/cast/rpg7_viewmodel.glb",     "camo_filter": "rpg7_iw5"},
	{"key": "cz75",         "name": "CZ75",            "cat": "HANDGUN",        "game": "bo1", "glb": "res://sunset/cast/cz75_viewmodel.glb",     "camo_filter": "weapon_cz75"},
	{"key": "m1911",        "name": "M1911",           "cat": "HANDGUN",        "game": "bo1", "glb": "res://sunset/cast/m1911_viewmodel.glb",    "camo_filter": "weapon_m1911"},
	{"key": "bknife",       "name": "Ballistic Knife", "cat": "SPECIAL",        "game": "bo1", "glb": "res://sunset/cast/bknife_viewmodel.glb",   "camo_filter": "ballistic_knife"},
	{"key": "crossbow",     "name": "Crossbow",        "cat": "SPECIAL",        "game": "bo1", "glb": "res://sunset/cast/crossbow_viewmodel.glb", "camo_filter": "weapon_crossbow"},
]

# In the order of the menu. The place in this list is also what goes over the network, up to 24.
# tile is the size of one pattern in inches; the rest goes to sunset/camo.gdshader.
const CAMOS := [
	{"key": "",               "name": "Default",        "game": "",    "desc": "Factory finish"},
	{"key": "desert",         "name": "Desert",         "game": "MW2", "desc": "Sand and dry grass", "tile": 7.0, "contrast": 1.25},
	{"key": "arctic",         "name": "Arctic",         "game": "MW2", "desc": "Snow and bare rock", "tile": 7.0, "strength": 1.15},
	{"key": "multicam",       "name": "Multicam",       "game": "MW3", "desc": "Made for any terrain", "tile": 6.5, "contrast": 1.2},
	{"key": "digital_urban",  "name": "Digital Urban",  "game": "MW3", "desc": "City grey in pixels", "tile": 6.5, "strength": 1.15},
	{"key": "hex",            "name": "Hex",            "game": "MW3", "desc": "Steel hexagons", "tile": 5.5, "strength": 1.7, "rough": 0.42, "metal": 0.25},
	{"key": "blue_tiger",     "name": "Blue Tiger",     "game": "MW2", "desc": "Blue stripes", "tile": 7.0, "contrast": 1.6},
	{"key": "red_tiger",      "name": "Red Tiger",      "game": "MW2", "desc": "Red stripes", "tile": 7.0, "contrast": 1.5},
	{"key": "red",            "name": "Red",            "game": "MW3", "desc": "Red in pixels", "tile": 7.0, "strength": 1.1},
	{"key": "kryptek",        "name": "Kryptek",        "game": "BO2", "desc": "Typhon scales", "tile": 9.0, "strength": 2.0, "rough": 0.5},
	{"key": "fall",           "name": "Fall",           "game": "MW2", "desc": "Autumn leaves", "tile": 7.0, "contrast": 1.25},
	{"key": "cherry_blossom", "name": "Cherry Blossom", "game": "BO2", "desc": "Branches in bloom", "tile": 6.5, "contrast": 1.15},
	{"key": "carbon_fiber",   "name": "Carbon Fiber",   "game": "BO2", "desc": "Woven and lacquered", "tile": 3.2, "look": 1, "rough": 0.34, "metal": 0.35, "maps": {"pattern": "pattern", "relief": "normal"}},
	{"key": "afterlife",      "name": "Afterlife",      "game": "BO2", "desc": "Spirit light in the cracks, animated", "tile": 8.0, "look": 3, "rough": 0.4, "metal": 0.3, "maps": {"pattern": "pattern", "relief": "normal", "glow": "glow", "embers": "embers"}},
	{"key": "115",            "name": "115",            "game": "BO2", "desc": "Element 115, animated", "tile": 6.0, "look": 4, "strength": 0.55, "rough": 0.3, "maps": {"pattern": "pattern", "relief": "normal", "embers": "embers"}},
	{"key": "gold",           "name": "Gold",           "game": "MW3", "desc": "Solid gold"},
	{"key": "diamond",        "name": "Diamond",        "game": "BO2", "desc": "Set with cut stones", "tile": 3.6, "look": 2, "strength": 1.6, "rough": 0.16, "metal": 0.75, "maps": {"pattern": "pattern", "relief": "normal", "glow": "noise"}},
	{"key": "dark_matter",    "name": "Dark Matter",    "game": "BO3", "desc": "A galaxy that moves, animated", "tile": 9.0, "look": 5, "strength": 0.6, "rough": 0.22, "metal": 0.5},
]

const LETHAL_EQUIPMENT := [
	{"key": "frag",          "name": "Frag",           "cat": "LETHAL", "game": "mw3", "count": 1, "desc": "Cookable fragmentation grenade",       "vm_glb": "res://sunset/cast/equip/frag_viewmodel.glb",          "wm_glb": "res://sunset/cast/equip/frag_world.glb"},
	{"key": "semtex",        "name": "Semtex",         "cat": "LETHAL", "game": "mw3", "count": 1, "desc": "Timed sticky explosive grenade",       "vm_glb": "res://sunset/cast/equip/semtex_viewmodel.glb",        "wm_glb": "res://sunset/cast/equip/semtex_world.glb"},
	{"key": "throwingknife", "name": "Throwing Knife", "cat": "LETHAL", "game": "mw3", "count": 1, "desc": "Instant-kill retrievable blade",       "vm_glb": "res://sunset/cast/equip/throwingknife_viewmodel.glb", "wm_glb": "res://sunset/cast/equip/throwingknife_world.glb"},
	{"key": "betty",         "name": "Bouncing Betty", "cat": "LETHAL", "game": "mw3", "count": 1, "desc": "Proximity-triggered jumping mine",     "vm_glb": "res://sunset/cast/equip/betty_viewmodel.glb",         "wm_glb": "res://sunset/cast/equip/betty_world.glb"},
	{"key": "claymore",      "name": "Claymore",       "cat": "LETHAL", "game": "mw3", "count": 1, "desc": "Directional laser trip mine",          "vm_glb": "res://sunset/cast/equip/claymore_viewmodel.glb",      "wm_glb": "res://sunset/cast/equip/claymore_world.glb"},
	{"key": "c4",            "name": "C4",             "cat": "LETHAL", "game": "mw3", "count": 1, "desc": "Remote-detonated sticky satchel",      "vm_glb": "res://sunset/cast/equip/c4_viewmodel.glb",            "wm_glb": "res://sunset/cast/equip/c4_world.glb"},
]

const TACTICAL_EQUIPMENT := [
	{"key": "flash",      "name": "Flashbang",      "cat": "TACTICAL", "game": "mw3", "count": 2, "desc": "Blinds & deafens nearby enemies",      "vm_glb": "res://sunset/cast/equip/flash_viewmodel.glb",      "wm_glb": "res://sunset/cast/equip/flash_world.glb"},
	{"key": "concussion", "name": "Concussion",     "cat": "TACTICAL", "game": "mw3", "count": 2, "desc": "Disorients & slows enemy movement",    "vm_glb": "res://sunset/cast/equip/concussion_viewmodel.glb", "wm_glb": "res://sunset/cast/equip/concussion_world.glb"},
	{"key": "smoke",      "name": "Smoke Grenade",  "cat": "TACTICAL", "game": "mw3", "count": 1, "desc": "Deploys dense visual cover cloud",     "vm_glb": "res://sunset/cast/equip/smoke_viewmodel.glb",      "wm_glb": "res://sunset/cast/equip/smoke_world.glb"},
	{"key": "emp",        "name": "EMP Grenade",    "cat": "TACTICAL", "game": "mw3", "count": 2, "desc": "Disables electronics & stuns enemies", "vm_glb": "res://sunset/cast/equip/emp_viewmodel.glb",        "wm_glb": "res://sunset/cast/equip/emp_world.glb"},
	{"key": "scrambler",  "name": "Scrambler",      "cat": "TACTICAL", "game": "mw3", "count": 1, "desc": "Deployable radar jamming device",      "vm_glb": "res://sunset/cast/equip/scrambler_viewmodel.glb",  "wm_glb": "res://sunset/cast/equip/scrambler_world.glb"},
	{"key": "radar",      "name": "Portable Radar", "cat": "TACTICAL", "game": "mw3", "count": 1, "desc": "Pings nearby enemies on minimap",      "vm_glb": "res://sunset/cast/equip/radar_viewmodel.glb",      "wm_glb": "res://sunset/cast/equip/radar_world.glb"},
	{"key": "trophy",     "name": "Trophy System",  "cat": "TACTICAL", "game": "mw3", "count": 1, "desc": "Destroys incoming enemy explosives",   "vm_glb": "res://sunset/cast/equip/trophy_viewmodel.glb",     "wm_glb": "res://sunset/cast/equip/trophy_world.glb"},
]

# "desc" is the Standard effect and "pro" the Pro effect, which comes with its challenge in sunset/progress.gd.
const PERK1_LIST := [
	{"key": "sleight_of_hand", "name": "Sleight of Hand", "cat": "PERK 1", "game": "mw3", "brief": "Faster reload & swap",
		"desc": "Faster reloading.",
		"pro": "Faster weapon swapping."},
	{"key": "scavenger", "name": "Scavenger", "cat": "PERK 1", "game": "mw2", "brief": "Resupply from the dead",
		"desc": "Replenish ammunition and equipment from dead players.",
		"pro": "Spawn with additional ammunition."},
	{"key": "marathon", "name": "Marathon", "cat": "PERK 1", "game": "bo1", "brief": "Unlimited sprint",
		"desc": "Increased sprint duration.",
		"pro": "Unlimited sprint."},
	{"key": "lightweight", "name": "Lightweight", "cat": "PERK 1", "game": "bo1", "brief": "Faster movement",
		"desc": "Increased movement speed.",
		"pro": "No fall damage."},
	{"key": "flak_jacket", "name": "Flak Jacket", "cat": "PERK 1", "game": "bo1", "brief": "Less blast damage",
		"desc": "Reduced explosive damage.",
		"pro": "Immunity to fire damage and resets the fuse when throwing back grenades."},
]

const PERK2_LIST := [
	{"key": "ghost", "name": "Ghost", "cat": "PERK 2", "game": "bo1", "brief": "Hidden from UAVs",
		"desc": "Hidden from enemy Spy Planes and UAVs.",
		"pro": "Hidden from enemy aircraft, infrared scopes and Sentry Guns. Removes the red name and crosshair when targeted."},
	{"key": "hardline", "name": "Hardline", "cat": "PERK 2", "game": "mw3", "brief": "Cheaper killstreaks",
		"desc": "Killstreaks require one fewer kill.",
		"pro": "Every two assists count as one kill toward killstreaks."},
	{"key": "stopping_power", "name": "Stopping Power", "cat": "PERK 2", "game": "mw2", "brief": "More bullet damage",
		"desc": "Increased bullet damage.",
		"pro": "Increased bullet damage against enemy vehicles and aircraft."},
	{"key": "toughness", "name": "Toughness", "cat": "PERK 2", "game": "bo2", "brief": "Less flinch when hit",
		"desc": "Reduces flinch when taking damage.",
		"pro": "Further reduces flinch when taking damage."},
	{"key": "quickdraw", "name": "Quickdraw", "cat": "PERK 2", "game": "mw3", "brief": "Faster aiming",
		"desc": "Faster aiming down sights.",
		"pro": "Faster recovery after using grenades and equipment."},
]

const PERK3_LIST := [
	{"key": "steady_aim", "name": "Steady Aim", "cat": "PERK 3", "game": "mw3", "brief": "Better hip fire",
		"desc": "Improved hip-fire accuracy.",
		"pro": "Weapon becomes ready to fire faster after sprinting."},
	{"key": "ninja", "name": "Ninja", "cat": "PERK 3", "game": "bo1", "brief": "Silent movement",
		"desc": "Quieter footsteps.",
		"pro": "Completely silent movement and louder enemy footsteps."},
	{"key": "sitrep", "name": "SitRep", "cat": "PERK 3", "game": "mw3", "brief": "See enemy explosives",
		"desc": "Highlights enemy explosives and Tactical Insertions through walls.",
		"pro": "Makes enemy footsteps louder."},
	{"key": "tactical_mask", "name": "Tactical Mask", "cat": "PERK 3", "game": "bo1", "brief": "Resists flash & stun",
		"desc": "Immunity to Nova Gas.",
		"pro": "Reduces the effects of flashbangs and concussion grenades. Reveals the position of enemies affected by your tactical grenades."},
	{"key": "blast_shield", "name": "Blast Shield", "cat": "PERK 3", "game": "mw3", "brief": "Less blast damage",
		"desc": "Reduced explosive damage.",
		"pro": "Increased resistance to flashbangs and stun grenades."},
]

static var _mw2_stats_cache := {}


# A saved class as it can be used now.
static func open_class(idx: int) -> Dictionary:
	var cc: Dictionary = custom_classes[idx].duplicate(true)
	if basics(): return cc
	for slot in ["primary", "secondary"]:
		var gun := open_item(str(cc[slot]), PRIMARY_WEAPONS if slot == "primary" else SECONDARY_WEAPONS)
		if gun != cc[slot]:
			cc[slot] = gun
			cc[slot + "_camo"] = "Default"
			cc[slot + "_attachments"] = []
	for pair in [["lethal", LETHAL_EQUIPMENT], ["tactical", TACTICAL_EQUIPMENT], ["perk1", PERK1_LIST], ["perk2", PERK2_LIST], ["perk3", PERK3_LIST]]:
		if cc.has(pair[0]): cc[pair[0]] = open_item(str(cc[pair[0]]), pair[1])
	return cc


# Custom games open everything, and nothing done there counts. They start with a copy of the usual classes.
static func play_custom(on: bool) -> void:
	Progress.custom = on
	if Progress.open_all: return # scripted runs have one set
	use_set("custom" if on else "usual" if Progress.player_level() >= Progress.CLASS_LEVEL else "basic")


# custom_classes is the set in use. A match keeps the one it began with, even when the level passes 4 in it.
static func use_set(to: String) -> void:
	if kind == to: return
	sets[kind] = [custom_classes, active_class_idx]
	kind = to
	if not sets.has(to):
		sets[to] = [BASIC_CLASSES.duplicate(true), 0] if to == "basic" else [sets.usual[0].duplicate(true), sets.usual[1]]
	custom_classes = sets[to][0]
	var idx: int = sets[to][1]
	sets.erase(to)
	settle_classes()
	select_class(idx)


# Locked picks become real ones, so that a class stays as it is when something opens later. Only the player changes it.
static func settle_classes() -> void:
	if kind != "usual" or Progress.open_all or Progress.custom or Progress.player_level() < Progress.CLASS_LEVEL: return
	var changed := false
	for i in custom_classes.size():
		var open := open_class(i)
		changed = changed or open != custom_classes[i]
		custom_classes[i] = open
	if changed and tuning_loaded: save_tuning()


static func basics() -> bool:
	return kind == "basic"


# How many classes there are to choose from.
static func class_count() -> int:
	return custom_classes.size() if kind != "usual" or Progress.open_all else Progress.class_slots()


# The item itself when it is open, else the best open one of its kind.
static func open_item(title: String, list: Array) -> String:
	var at := list.find_custom(func(def): return def.name == title)
	if at < 0 or Progress.has_item(list[at].key):
		return title
	var open := list.filter(func(def): return Progress.has_item(def.key))
	var alike := open.filter(func(def): return def.cat == list[at].cat)
	return (alike if alike else open).reduce(func(a, b): return b if Progress.unlock_level(b.key) > Progress.unlock_level(a.key) else a).name


static func select_class(idx: int) -> void:
	active_class_idx = clampi(idx, 0, class_count() - 1)
	var cc := open_class(active_class_idx)
	primary_weapon = str(cc["primary"])
	secondary_weapon = str(cc["secondary"])
	primary_camo = open_camo(primary_weapon, str(cc["primary_camo"]))
	secondary_camo = open_camo(secondary_weapon, str(cc["secondary_camo"]))
	primary_attachments = clean_attachments("primary", primary_weapon, cc.get("primary_attachments", []))
	secondary_attachments = clean_attachments("secondary", secondary_weapon, cc.get("secondary_attachments", []))
	lethal_equip = str(cc.get("lethal", "Frag"))
	tactical_equip = str(cc.get("tactical", "Flashbang"))
	perk1_equip = str(cc.get("perk1", "Sleight of Hand"))
	perk2_equip = str(cc.get("perk2", "Quickdraw"))
	perk3_equip = str(cc.get("perk3", "Steady Aim"))


# Attachments belong to one rifle. Anything else is dropped, and so is what its level has not unlocked.
static func clean_attachments(slot: String, weapon: String, wanted) -> Array:
	var gun := str(get_weapon_def(weapon).key)
	var open: Array = wanted.filter(func(id): return id is String and (basics() or Progress.has_attachment(gun, id))) if wanted is Array else []
	return Attachments.clean(gun, open, ATTACHMENT_LIMITS[slot], false)


static func open_camo(weapon: String, camo: String) -> String:
	return camo if Progress.has_camo(str(get_weapon_def(weapon).key), str(get_camo_def(camo).key)) else "Default"


static func save_active_class() -> void:
	if basics(): return
	if active_class_idx >= 0 and active_class_idx < custom_classes.size():
		var saved: Dictionary = custom_classes[active_class_idx].duplicate(true)
		primary_camo = open_camo(primary_weapon, primary_camo)
		secondary_camo = open_camo(secondary_weapon, secondary_camo)
		custom_classes[active_class_idx]["primary"] = primary_weapon
		custom_classes[active_class_idx]["secondary"] = secondary_weapon
		custom_classes[active_class_idx]["primary_camo"] = primary_camo
		custom_classes[active_class_idx]["secondary_camo"] = secondary_camo
		primary_attachments = clean_attachments("primary", primary_weapon, primary_attachments)
		secondary_attachments = clean_attachments("secondary", secondary_weapon, secondary_attachments)
		custom_classes[active_class_idx]["primary_attachments"] = primary_attachments.duplicate()
		custom_classes[active_class_idx]["secondary_attachments"] = secondary_attachments.duplicate()
		custom_classes[active_class_idx]["lethal"] = lethal_equip
		custom_classes[active_class_idx]["tactical"] = tactical_equip
		custom_classes[active_class_idx]["perk1"] = perk1_equip
		custom_classes[active_class_idx]["perk2"] = perk2_equip
		custom_classes[active_class_idx]["perk3"] = perk3_equip
		_keep_locked(custom_classes[active_class_idx], saved)
		if tuning_loaded:
			save_tuning()


# Attachments and camos that wait for a weapon level stay in the saved class.
static func _keep_locked(now: Dictionary, saved: Dictionary) -> void:
	for slot in ["primary", "secondary"]:
		if saved[slot] == now[slot] and now[slot + "_attachments"] == clean_attachments(slot, now[slot], saved.get(slot + "_attachments", [])):
			now[slot + "_attachments"] = saved.get(slot + "_attachments", [])


static func has_perk(perk_key: String) -> bool:
	if game_mode in Party.MODES:
		return perk_key in (mode_perks if game_mode == "infected" else Party.PERKS)
	return get_perk_def(perk1_equip).key == perk_key or get_perk_def(perk2_equip).key == perk_key or get_perk_def(perk3_equip).key == perk_key


static func has_pro(perk_key: String) -> bool:
	return has_perk(perk_key) and (game_mode in Party.MODES or Progress.has_pro(perk_key))


static func get_perk_def(perk_name: String) -> Dictionary:
	for list in [PERK1_LIST, PERK2_LIST, PERK3_LIST]:
		for perk in list:
			if perk.name == perk_name:
				return perk
	return {"key": "none", "name": "None", "brief": "No perk equipped", "desc": "No perk equipped", "pro": "", "game": ""}


static func get_lethal_def(eq_name := "") -> Dictionary:
	var n := lethal_equip if eq_name.is_empty() else eq_name
	if n == "None": return {"key":"none","name":"None","count":0}
	for e in LETHAL_EQUIPMENT:
		if str(e["name"]) == n or str(e["key"]) == n:
			return e
	return LETHAL_EQUIPMENT[0]


static func get_tactical_def(eq_name := "") -> Dictionary:
	var n := tactical_equip if eq_name.is_empty() else eq_name
	if n == "None": return {"key":"none","name":"None","count":0}
	for e in TACTICAL_EQUIPMENT:
		if str(e["name"]) == n or str(e["key"]) == n:
			return e
	return TACTICAL_EQUIPMENT[0]


static func set_active_score_limit(limit: int) -> void:
	if game_mode in Party.MODES: return
	match game_mode:
		"dom": score_limit_dom = limit
		"ffa": score_limit_ffa = limit
		_: score_limit_tdm = limit


static func bot_teams() -> Array[int]:
	var teams: Array[int] = []
	if game_mode == "infected":
		teams.resize(infected_bots)
		teams.fill(1)
	elif game_mode in Party.SOLO:
		teams.resize(ffa_bots)
		teams.fill(0)
	else:
		# Interleave opponents and teammates so the AI update order stays balanced.
		for i in maxi(team_bots, enemy_bots):
			if i < enemy_bots:
				teams.append(2)
			if i < team_bots:
				teams.append(1)
	return teams


static func get_active_score_limit() -> int:
	if game_mode == "gun": return Party.LADDER.size()
	if game_mode in ["sticks","chamber","infected"]: return 0
	if game_mode == "dom":
		return score_limit_dom
	if game_mode in Party.SOLO:
		return score_limit_ffa
	return score_limit_tdm


static func get_mode_display_name(mode_id := "") -> String:
	var m := game_mode if mode_id.is_empty() else mode_id
	if m == "chamber": return "ONE IN THE CHAMBER"
	if m == "gun": return "GUN GAME"
	if m == "infected": return "INFECTED"
	if m == "sticks": return "STICKS AND STONES"
	if m == "dom":
		return "DOMINATION"
	if m == "ffa":
		return "FREE-FOR-ALL"
	return "TEAM DEATHMATCH"


static func get_selected_map() -> Dictionary:
	return MAPS[clampi(selected_map_idx, 0, MAPS.size() - 1)]


const LEGACY_PATH := "user://controls.cfg"
static var tuning_path := LEGACY_PATH
static var loaded_path := ""

static func account_path() -> String:
	if tuning_path != LEGACY_PATH:
		return tuning_path
	var id := preload("res://sunset/player_profile.gd").get_account_id()
	return "user://controls_%s.cfg" % id.sha256_text()

# The classes of Create a Class ("usual"), those of custom games, where everything is open ("custom"), and the basic ones.
static var kind := "usual"
static var sets := {} # the sets not in use: kind -> [classes, active]
static var tuning_loaded := false

static func get_equip_icon_path(key: String) -> String:
	return "res://assets/hud/equip/%s.png" % key


static func get_perk_icon_path(key: String) -> String:
	if key == "none" or key.is_empty():
		return ""
	return "res://assets/hud/perks/%s.png" % key


static func get_pro_icon_path(key: String) -> String:
	return get_perk_icon_path(key + "_pro") if key != "none" else ""


static func automated_run() -> bool:
	return tuning_path == LEGACY_PATH and ("--sunset-export-test" in OS.get_cmdline_user_args() or "--script" in OS.get_cmdline_args())

static func load_tuning() -> void:
	if automated_run():
		return
	var path := account_path()
	if tuning_loaded and loaded_path == path:
		return
	var before := kind
	use_set("usual")
	if not loaded_path.is_empty() and loaded_path != path:
		custom_classes = DEFAULT_CLASSES.duplicate(true)
		select_class(0)
		show_fps = false
		sprint_toggle_mode = false
		aim_toggle_mode = false
		replay_height = 0
		keybinds = DEFAULT_KEYBINDS.duplicate()
		mouse_sens = 0.0022
		aim_sens = 1.0
		scoped_aim_sens = 1.0
		fov_deg = 70.0
		master_volume = 0.25
		sets = {}
	loaded_path = path
	tuning_loaded = true
	var file := ConfigFile.new()
	var migrate := tuning_path == LEGACY_PATH and not FileAccess.file_exists(path) and FileAccess.file_exists(LEGACY_PATH) and not FileAccess.file_exists(LEGACY_PATH + ".migrated")
	if file.load(LEGACY_PATH if migrate else path) == OK:
		replay_height = int(file.get_value("controls","replay_height",0))
		if replay_height not in [0,1080,1440]:
			replay_height = 0
		mouse_sens = clampf(file.get_value("controls","sensitivity",mouse_sens),0.00044,0.0066)
		aim_sens = clampf(file.get_value("controls","aim_sensitivity",1.0),0.2,3.0)
		scoped_aim_sens = clampf(file.get_value("controls","scoped_aim_sensitivity",1.0),0.2,3.0)
		fov_deg = clampf(file.get_value("controls","fov",fov_deg),60,120)
		master_volume = clampf(file.get_value("controls","volume",master_volume),0,1)
		aim_toggle_mode = bool(file.get_value("controls","aim_toggle_mode",aim_toggle_mode))
		sprint_toggle_mode = bool(file.get_value("controls","sprint_toggle_mode",sprint_toggle_mode))
		show_fps = bool(file.get_value("controls","show_fps",show_fps))
		for act in DEFAULT_KEYBINDS.keys():
			keybinds[act] = int(file.get_value("keybinds", act, DEFAULT_KEYBINDS[act]))
		_read_classes(file, "class_%d", custom_classes)
		if file.has_section("custom_class_0"):
			sets.custom = [DEFAULT_CLASSES.duplicate(true), int(file.get_value("classes","custom_idx",0))]
			_read_classes(file, "custom_class_%d", sets.custom[0])
		sets.basic = [BASIC_CLASSES.duplicate(true), int(file.get_value("classes","basic_idx",0))]
		select_class(int(file.get_value("classes","active_idx",0)))
		if migrate and file.save(path) == OK:
			var marker := FileAccess.open(LEGACY_PATH + ".migrated",FileAccess.WRITE)
			if marker:
				marker.close()
	use_set(before)
	settle_classes()
	select_class(active_class_idx)

static func _read_classes(file: ConfigFile, section: String, into: Array) -> void:
	var catalogs := {"primary":PRIMARY_WEAPONS, "secondary":SECONDARY_WEAPONS,
		"primary_camo":CAMOS, "secondary_camo":CAMOS, "lethal":LETHAL_EQUIPMENT,
		"tactical":TACTICAL_EQUIPMENT, "perk1":PERK1_LIST, "perk2":PERK2_LIST, "perk3":PERK3_LIST}
	for ci in into.size():
		var sec := section % ci
		if not file.has_section(sec):
			continue
		var cc: Dictionary = into[ci]
		cc.name = str(file.get_value(sec,"name",cc.name))
		for field in catalogs:
			var value = file.get_value(sec,field,cc[field])
			if value is String and value == "MW3 Gold":
				value = "Gold" # its name in older saves
			if value is String and value == "None" and field.begins_with("perk"):
				cc[field] = value
			for option in catalogs[field]:
				if value is String and option.name == value:
					cc[field] = value
					break
		for slot in ATTACHMENT_LIMITS:
			cc[slot + "_attachments"] = Attachments.clean(str(get_weapon_def(cc[slot]).key), file.get_value(sec, slot + "_attachments", []), ATTACHMENT_LIMITS[slot], false)


static func save_tuning() -> void:
	if automated_run():
		return
	var file := ConfigFile.new()
	file.set_value("controls","replay_height",replay_height)
	file.set_value("controls","sensitivity",mouse_sens)
	file.set_value("controls","aim_sensitivity",aim_sens)
	file.set_value("controls","scoped_aim_sensitivity",scoped_aim_sens)
	file.set_value("controls","fov",fov_deg)
	file.set_value("controls","volume",master_volume)
	file.set_value("controls","aim_toggle_mode",aim_toggle_mode)
	file.set_value("controls","sprint_toggle_mode",sprint_toggle_mode)
	file.set_value("controls","show_fps",show_fps)
	for act in DEFAULT_KEYBINDS.keys():
		file.set_value("keybinds", act, int(keybinds.get(act, DEFAULT_KEYBINDS[act])))
	for part in [["usual", "active_idx", "class_%d"], ["custom", "custom_idx", "custom_class_%d"], ["basic", "basic_idx", ""]]:
		var of: Array = [custom_classes, active_class_idx] if kind == part[0] else sets.get(part[0], [])
		if of.is_empty(): continue
		file.set_value("classes", part[1], of[1])
		if part[2].is_empty(): continue # the basic ones never change
		for ci in of[0].size():
			var cc: Dictionary = of[0][ci]
			for field in cc:
				file.set_value(part[2] % ci, field, cc[field])
	if file.save(account_path()) != OK:
		push_warning("Could not save slider settings.")

static func apply_audio_settings() -> void:
	var db := -80.0 if master_volume <= 0.0 else linear_to_db(clampf(master_volume, 0.01, 1.0))
	AudioServer.set_bus_volume_db(0, db)


static func camo_icon(camo: Dictionary) -> Texture2D:
	return null if camo.key.is_empty() else load("res://assets/camo/%s/icon.png" % camo.key)


static func camo_index(camo_name: String) -> int:
	return maxi(0, CAMOS.find(get_camo_def(camo_name)))


static func camo_at(index: int) -> String:
	return CAMOS[index].name if index > 0 and index < CAMOS.size() else "Default"


static func get_camo_def(camo_name: String) -> Dictionary:
	for c in CAMOS:
		if str(c["name"]) == camo_name:
			return c
	return CAMOS[0]


static func get_weapon_def(weapon_name: String) -> Dictionary:
	for w in PRIMARY_WEAPONS:
		if str(w["name"]) == weapon_name or str(w["key"]) == weapon_name:
			return w
	for w in SECONDARY_WEAPONS:
		if str(w["name"]) == weapon_name or str(w["key"]) == weapon_name:
			return w
	return PRIMARY_WEAPONS[0]


static func get_mw2_stats(key: String) -> Dictionary:
	if _mw2_stats_cache.is_empty() and FileAccess.file_exists("res://assets/weapons/mw2_weapons.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://assets/weapons/mw2_weapons.json"))
		if parsed is Dictionary:
			_mw2_stats_cache = parsed
	if _mw2_stats_cache.has(key):
		return _mw2_stats_cache[key]
	return {}
