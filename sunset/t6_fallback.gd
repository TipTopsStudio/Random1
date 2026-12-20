extends RefCounted
## Pure-GDScript drop-in fallback for T6Runtime when the native DLL is not bundled
## (used for the zero-DLL Friends export so Windows Smart App Control never blocks an unsigned DLL).

var _next_id := 1
var _ents := {} # id -> Dictionary of fields
var _mode := "tdm"
var _score_limit := 100
var _allies := 0
var _axis := 0
var _winner := ""
var _dom_owner := [0, 0, 0]
var _dom_prog := [0.0, 0.0, 0.0]
var _dom_cap := [0, 0, 0]
var _dom_cont := [0, 0, 0]
var _dom_pos := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _dom_tick := 0.0

const ROUTES := [
	[Vector3(-6.0, 0.0, -10.0), Vector3(-2.0, 0.0, -4.0), Vector3(5.0, 0.0, -6.0), Vector3(2.0, 0.0, -12.0)],
	[Vector3(9.5, 0.0, -6.0), Vector3(10.0, 0.0, 2.0), Vector3(4.0, 0.0, 4.0), Vector3(4.5, 0.0, -4.0)],
	[Vector3(-9.5, 0.0, -4.0), Vector3(-9.5, 0.0, 5.0), Vector3(-4.0, 0.0, 6.0), Vector3(-4.5, 0.0, -3.0)],
	[Vector3(-11.0, 0.0, -12.0), Vector3(-5.0, 0.0, -13.0), Vector3(-3.0, 0.0, -6.0), Vector3(-9.0, 0.0, -7.0)],
	[Vector3(11.0, 0.0, -12.0), Vector3(5.0, 0.0, -13.0), Vector3(4.0, 0.0, -5.0), Vector3(10.0, 0.0, -7.0)],
	[Vector3(0.0, 0.0, -8.0), Vector3(-6.0, 0.0, 0.0), Vector3(0.0, 0.0, 5.0), Vector3(6.5, 0.0, -1.0)],
]

func load_directory(_path: String) -> void:
	pass

func compile_all() -> bool:
	return true

func link_all() -> bool:
	return true

func report() -> Dictionary:
	return {"diagnostics": []}

func create_entity() -> int:
	var id := _next_id
	_next_id += 1
	_ents[id] = {}
	return id

func destroy_entity(id: int) -> void:
	_ents.erase(id)

func tick(_delta: float) -> void:
	pass

func get_field(id: int, key: String):
	var e: Dictionary = _ents.get(id, {})
	return e.get(key, null)

func set_field(id: int, key: String, val) -> void:
	if not _ents.has(id):
		_ents[id] = {}
	_ents[id][key] = val

func execute(ns: String, fn: String, args: Array, eid: int) -> void:
	if not _ents.has(eid):
		_ents[eid] = {}
	var e: Dictionary = _ents[eid]
	if ns == "bo2_modes":
		match fn:
			"init_mode":
				_mode = str(args[0])
				_score_limit = int(args[1])
				_allies = 0; _axis = 0; _winner = ""
				_dom_owner = [0, 0, 0]; _dom_prog = [0.0, 0.0, 0.0]
				_dom_cap = [0, 0, 0]; _dom_cont = [0, 0, 0]; _dom_tick = 0.0
				e["allies_score"] = 0; e["axis_score"] = 0; e["match_winner"] = ""
				e["flag_event"] = ""; e["flag_event_team"] = 0; e["flag_event_idx"] = -1
			"register_dom_flag":
				var fi := int(args[0])
				if fi >= 0 and fi < 3:
					_dom_pos[fi] = args[1]
			"on_kill_scored":
				if _winner.is_empty() and _mode == "tdm":
					var kt := int(args[0])
					if kt == 1: _allies += 1
					elif kt == 2: _axis += 1
					if _allies >= _score_limit: _winner = "allies"
					elif _axis >= _score_limit: _winner = "axis"
				e["allies_score"] = _allies; e["axis_score"] = _axis; e["match_winner"] = _winner
			"update_dom_flag":
				e["flag_event"] = ""; e["flag_event_team"] = 0; e["flag_event_idx"] = -1
				var fi := int(args[0]); var ac := int(args[1]); var xc := int(args[2]); var dt := float(args[3])
				if _winner.is_empty() and fi >= 0 and fi < 3:
					if ac > 0 and xc > 0:
						_dom_cont[fi] = 1
					else:
						_dom_cont[fi] = 0
						var t := 1 if (ac > 0 and _dom_owner[fi] != 1) else (2 if (xc > 0 and _dom_owner[fi] != 2) else 0)
						var cnt := ac if t == 1 else xc
						if t != 0:
							if _dom_cap[fi] != t:
								_dom_cap[fi] = t
								_dom_prog[fi] = 0.0
							var mult := 2.0 if cnt >= 3 else (1.5 if cnt == 2 else 1.0)
							_dom_prog[fi] = minf(1.0, _dom_prog[fi] + (dt / 10.0) * mult)
							if _dom_prog[fi] >= 1.0:
								_dom_owner[fi] = t
								_dom_prog[fi] = 0.0
								_dom_cap[fi] = 0
								e["flag_event"] = "captured"
								e["flag_event_team"] = t
								e["flag_event_idx"] = fi
						else:
							_dom_prog[fi] = maxf(0.0, _dom_prog[fi] - dt * 0.25)
							if _dom_prog[fi] <= 0.0:
								_dom_cap[fi] = 0
				e["f_owner"] = _dom_owner[fi]; e["f_progress"] = _dom_prog[fi]
				e["f_cap_team"] = _dom_cap[fi]; e["f_contested"] = _dom_cont[fi]
			"tick_dom_scoring":
				if _winner.is_empty() and _mode == "dom":
					_dom_tick += float(args[0])
					if _dom_tick >= 5.0:
						_dom_tick -= 5.0
						for fi in 3:
							if _dom_owner[fi] == 1: _allies += 1
							elif _dom_owner[fi] == 2: _axis += 1
						if _allies >= _score_limit: _winner = "allies"
						elif _axis >= _score_limit: _winner = "axis"
				e["allies_score"] = _allies; e["axis_score"] = _axis; e["match_winner"] = _winner
			"bot_pick_dom_flag":
				var bpos: Vector3 = args[0]; var bteam := int(args[1]); var bslot := int(args[2])
				var best_fi := 1; var best_sc := -1e9
				for fi in 3:
					var d := bpos.distance_to(_dom_pos[fi])
					var sc := -d * 0.4
					if _dom_owner[fi] != bteam: sc += 26.0
					if _dom_owner[fi] == 0: sc += 10.0
					if _dom_cap[fi] != 0 and _dom_cap[fi] != bteam: sc += 18.0
					if fi == (bslot % 3): sc += 4.0
					if sc > best_sc:
						best_sc = sc; best_fi = fi
				e["dom_goal_idx"] = best_fi
				e["dom_action"] = "capture" if _dom_owner[best_fi] != bteam else "defend"
	elif ns == "bo2_bots":
		match fn:
			"setup":
				var slot := int(args[0]); var diff := int(args[1])
				var r: Array = ROUTES[slot % ROUTES.size()]
				e["route"] = r
				e["waypoint"] = 1
				e["skip_waypoint"] = false
				e["goal"] = r[1]
				e["state"] = "patrol"
				e["fire"] = 0; e["melee"] = 0; e["throw_grenade"] = 0
				e["grenade_target"] = Vector3.ZERO
				e["ads"] = 0; e["crouch"] = 0; e["strafe"] = 0
				e["strafe_until"] = 0; e["ready_at"] = 0; e["fire_until"] = 0; e["next_burst"] = 0
				match diff:
					0: # Recruit
						e["sight"] = 18.0; e["fov_dot"] = 0.70
						e["react_min"] = 950; e["react_max"] = 1350
						e["pause_min"] = 850; e["pause_max"] = 1250
						e["burst_ms"] = 240
						e["speed"] = 3.2; e["yaw_speed"] = 4.5; e["help_dist"] = 5.0
						e["spread_deg"] = 5.4; e["damage"] = 11
					1: # Regular
						e["sight"] = 24.0; e["fov_dot"] = 0.57
						e["react_min"] = 700; e["react_max"] = 950
						e["pause_min"] = 600; e["pause_max"] = 800
						e["burst_ms"] = 320
						e["speed"] = 3.6; e["yaw_speed"] = 6.0; e["help_dist"] = 6.5
						e["spread_deg"] = 3.2; e["damage"] = 14
					2: # Hardened
						e["sight"] = 30.0; e["fov_dot"] = 0.34
						e["react_min"] = 500; e["react_max"] = 800
						e["pause_min"] = 400; e["pause_max"] = 600
						e["burst_ms"] = 400
						e["speed"] = 4.2; e["yaw_speed"] = 8.0; e["help_dist"] = 9.75
						e["spread_deg"] = 1.8; e["damage"] = 18
					_: # Veteran
						e["sight"] = 36.0; e["fov_dot"] = -0.17
						e["react_min"] = 40; e["react_max"] = 70
						e["pause_min"] = 100; e["pause_max"] = 250
						e["burst_ms"] = 520
						e["speed"] = 4.6; e["yaw_speed"] = 11.0; e["help_dist"] = 14.0
						e["spread_deg"] = 1.0; e["damage"] = 22
			"bot_combat_think":
				var bpos: Vector3 = args[0]; var fwd: Vector3 = args[1]; var best_pos: Vector3 = args[2]; var best_vis: bool = bool(args[3])
				var now := Time.get_ticks_msec()
				var r: Array = e.get("route", ROUTES[0])
				var wp := int(e.get("waypoint", 0))
				if bool(e.get("skip_waypoint", false)) or bpos.distance_to(r[wp]) < 2.2:
					wp = (wp + 1) % r.size()
					e["waypoint"] = wp
					e["skip_waypoint"] = false
				e["melee"] = 0; e["throw_grenade"] = 0; e["fire"] = 0
				var can_see := best_vis
				if can_see:
					var d := bpos.distance_to(best_pos)
					var to_t := (best_pos - bpos)
					to_t.y = 0.0
					var f_flat := Vector3(fwd.x, 0.0, fwd.z).normalized()
					var in_fov := (d < 4.5) or (to_t.length_squared() < 0.01) or (f_flat.dot(to_t.normalized()) >= float(e.get("fov_dot", 0.57)))
					if d > float(e.get("sight", 24.0)) or not in_fov:
						can_see = false
				if can_see:
					var d := bpos.distance_to(best_pos)
					e["state"] = "engage"
					e["goal"] = best_pos
					if int(e.get("ready_at", 0)) == 0:
						e["ready_at"] = now + randi_range(int(e.get("react_min", 700)), int(e.get("react_max", 950)))
					if now >= int(e.get("ready_at", 0)):
						e["ads"] = 1 if d > 7.5 else 0
						e["melee"] = 1 if d < 1.78 else 0
						if now >= int(e.get("next_burst", 0)):
							if now > int(e.get("fire_until", 0)):
								e["fire_until"] = now + int(e.get("burst_ms", 320))
							e["fire"] = 1
							if now >= int(e.get("fire_until", 0)) - 16:
								e["next_burst"] = now + randi_range(int(e.get("pause_min", 600)), int(e.get("pause_max", 800)))
					if now >= int(e.get("strafe_until", 0)):
						e["strafe_until"] = now + randi_range(1600, 3200)
						e["strafe"] = [-1, 0, 1][randi() % 3]
						e["crouch"] = 1 if (d > 10.0 and randf() < 0.22) else 0
				else:
					e["ready_at"] = 0
					e["state"] = "patrol"
					e["goal"] = r[wp]
					e["ads"] = 0; e["crouch"] = 0; e["strafe"] = 0
