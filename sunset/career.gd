extends RefCounted

# Match-local counters exist only for public matchmaking. Persist once, on
# the first end frame after actual play, using the relay's final score row.
const Config = preload("res://sunset/loadout.gd")
static var path := "user://find_game_stats.cfg"
var previous_ms := -1
var elapsed_ms := 0
var finished := false
var guns := {}

static func read() -> ConfigFile:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(path) and cfg.load(path) != OK:
		push_error("Could not read Find Game stats")
		return null
	return cfg

# The old record stays beside it as a copy.
static func reset() -> bool:
	if FileAccess.file_exists(path): DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(path+".bak"))
	if ConfigFile.new().save(path) == OK: return true
	push_error("Could not reset Find Game stats")
	return false

static func ratio(kills: int, deaths: int) -> String:
	return "%.2f" % (float(kills) / maxi(1,deaths))

static func leaders(cfg: ConfigFile) -> Array:
	var rows := []
	for weapon in Config.PRIMARY_WEAPONS + Config.SECONDARY_WEAPONS:
		var key: String = weapon.key
		if cfg.has_section(key):
			rows.append({"key":key,"name":weapon.name,"kills":cfg.get_value(key,"kills",0),
				"deaths":cfg.get_value(key,"deaths",0),"ms":cfg.get_value(key,"ms",0)})
	rows.sort_custom(func(a,b):
		if a.kills != b.kills: return a.kills > b.kills
		if a.ms != b.ms: return a.ms > b.ms
		return a.name < b.name)
	return rows.slice(0,3)

func add(key: String, field: String, amount: int) -> void:
	if key.is_empty() or amount <= 0: return
	if not guns.has(key):
		guns[key] = {"kills":0,"deaths":0,"ms":0}
	guns[key][field] += amount

func observe(frame: Array, seat: int, winning_id: int, weapons: Array) -> void:
	if finished: return
	var row: Array = frame[2][seat]
	var pose: Array = row[0]
	var gun := int(pose[7]) if pose.size()==9 else -1
	var held: String = weapons[gun].key if gun >= 0 and gun < weapons.size() else ""
	if frame[0] == "play":
		var remaining := maxi(0,int(frame[1]))
		if previous_ms >= 0:
			var dt := maxi(0,previous_ms-remaining)
			elapsed_ms += dt
			if row[1] > 0: add(held,"ms",dt)
		previous_ms = remaining
	if previous_ms < 0: return
	for event in frame[5]:
		if event[0] != 2 or event[3] != 0: continue
		if event[2] == seat:
			add(held,"deaths",1)
		elif event[1] == seat:
			# Older servers only include the pose. New ones distinguish
			# equipment from weapon kills and preserve delayed projectile credit.
			var source := int(event[5]) if event.size()>5 else gun
			if source >= 0 and source < weapons.size():
				add(weapons[source].key,"kills",1)
	if frame[0] != "end": return
	complete(int(row[2]),int(row[3]),int(frame[6])==winning_id)

func complete(kills: int, deaths: int, won: bool) -> void:
	if finished: return
	finished = true
	var cfg := read()
	if cfg == null: return
	guns["career"] = {"kills":kills,"deaths":deaths,"ms":elapsed_ms,
		"matches":1,"wins":int(won)}
	for key in guns:
		for field in guns[key]:
			cfg.set_value(key,field,int(cfg.get_value(key,field,0))+guns[key][field])
	if cfg.save(path) != OK:
		push_error("Could not save Find Game stats")
