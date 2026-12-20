extends Node3D

const ArenaMap = preload("res://examples/bot_arena_map.gd")
const Models = preload("res://examples/fps_models.gd")
const EntityHost = preload("res://addons/t6_runtime/entity_host.gd")
const DIFFICULTIES := ["Recruit", "Regular", "Hardened", "Veteran"]
const SPAWN := Vector3(-2.5, 0, 10.5)
const ENEMY_START := [
	Vector3(-7, 0, -3),
	Vector3(7, 0, -3),
	Vector3(-14, 0, -9),
	Vector3(14, 0, -9),
	Vector3(-14, 0, 3),
	Vector3(14, 0, 3),
]
const ENEMY_MASK := 2
const PLAYER_MASK := 4
const MAGAZINE := 18

const AN94_SCENE_PATH := "res://assets/an94/an94_viewmodel.glb"
const AN94_MOVEMENT_PATH := "res://assets/an94/an94_movement.json"
const PLAYER_SCENE_PATH := "res://assets/player/fbi_player.glb"
const AN94_FIRE_PLR_WAV := "res://assets/an94/sounds/wpn_an94_fire_plr.wav"
const AN94_FIRE_NPC_WAV := "res://assets/an94/sounds/wpn_an94_fire_npc.wav"
const AN94_MAG_OUT_WAV := "res://assets/an94/sounds/fly_an94_mag_out.wav"
const AN94_MAG_IN_WAV := "res://assets/an94/sounds/fly_an94_mag_in.wav"
const AN94_BOLT_WAV := "res://assets/an94/sounds/fly_an94_bolt_release.wav"

class Enemy:
	var body: CharacterBody3D
	var limbs: Array[Node3D]
	var anim: AnimationPlayer
	var current_anim := ""
	var shoot_anim_timer := 0.0
	var id: int
	var health := 100
	var active := true
	var sight := 8.0
	var speed := 2.65
	var path := PackedVector3Array()
	var path_index := 0
	var goal_cell := Vector2i(999, 999)
	var goal := Vector3.ZERO
	var strafe := 0
	var stride := 0.0
	var shot_kick := 0.0

@onready var arena: ArenaMap = $Map

var _vm: Object
var _host: RefCounted
var _player: CharacterBody3D
var _camera: Camera3D
enum Stance { STAND, CROUCH, PRONE, DIVE }

# BO2 engine movement constants converted via 1 inch = 0.0254 m
const GRAVITY := 20.32        # g_gravity = 800 u/s^2
const JUMP_VELOCITY := 6.345  # jump_height = 39 u -> sqrt(2 * g * h)
const BASE_G_SPEED := 4.826   # g_speed = 190 u/s
const SPRINT_MULT := 1.5      # player_sprintSpeedScale
const CROUCH_MULT := 0.65
const PRONE_MULT := 0.35
const DIVE_SPEED := 7.65
const DIVE_HOP := 3.55
const HIP_FOV := 77.0

var _weapon: Node3D
var _an94_anim: AnimationPlayer
var _an94_ads_anim: AnimationPlayer
var _an94_using_glb := false
var _an94_barrel: Node3D
var _an94_bolt: Node3D
var _an94_mag: Node3D
var _player_rig: Array[Node3D]
var _player_anim: AnimationPlayer
var _player_col: CollisionShape3D
var _stance: int = Stance.STAND
var _eye_height := 1.53
var _sprinting := false
var _dive_timer := 0.0
var _dive_left_floor := false
var _dive_dir := Vector3.ZERO
var _dive_recover := 0.0
var _vm_fire_timer := 0.0
var _vm_loco := ""
var _reload_total := 1.10
var _ads_alpha := 0.0
var _ads_held := false
var _sway := Vector2.ZERO
var _move_cfg := {
	"moveSpeedScale": 0.95,
	"adsTransInTime": 0.25,
	"adsTransOutTime": 0.25,
	"adsZoomFov1": 50.0,
	"adsBobFactor": 0.7,
	"dtpInTime": 0.15,
	"dtpLoopTime": 0.70,
	"dtpOutTime": 0.25,
	"sprintInTime": 0.20,
	"sprintOutTime": 0.20,
	"swayMaxAngle": 5.0,
	"swayLerpSpeed": 6.0,
}
var _muzzle: MeshInstance3D
var _enemies: Array[Enemy] = []
var _status: Label
var _feedback: Label
var _controls: Label
var _menu: VBoxContainer
var _crosshair: Label
var _resume_button: Button
var _difficulty: OptionButton
var _overlay: ColorRect
var _shot_sound: AudioStreamPlayer
var _enemy_sound: AudioStreamPlayer
var _reload_sound: AudioStreamPlayer
var _reload_in_sound: AudioStreamPlayer
var _reload_bolt_sound: AudioStreamPlayer
var _reload_stage := 0
var _health := 100
var _ammo := MAGAZINE
var _reserve := 72
var _kills := 0
var _rank := 0
var _think_elapsed := 0.0
var _shot_timer := 0.0
var _reload_timer := 0.0
var _hit_timer := 0.0
var _hurt_timer := 0.0
var _walk_phase := 0.0
var _paused := false
var _finished := false
var _fault := false
var _smoke := false
var _squad := false
var _local_assets := false
var _rejected_models: Dictionary = {}
var _smoke_frame := 0
var _smoke_health := 100


func _ready() -> void:
	_smoke = "--fps-range-smoke" in OS.get_cmdline_user_args()
	_squad = "--squad" in OS.get_cmdline_user_args() and not _smoke
	_local_assets = "--local-assets" in OS.get_cmdline_user_args() and not _smoke
	if not _smoke:
		get_window().focus_exited.connect(_pause_on_focus_loss)
	_load_movement_cfg()
	_make_hud()
	_make_world()
	if not ClassDB.class_exists("T6Runtime"):
		_fail("The T6 Runtime extension could not load.")
		return
	_vm = ClassDB.instantiate("T6Runtime")
	_vm.load_directory("res://gsc/arena")
	if not _vm.compile_all() or not _vm.link_all():
		_fail(str(_vm.report().diagnostics))
		return
	_host = EntityHost.new(_vm)
	_make_player()
	var spawns := _enemy_spawns()
	for point in spawns:
		var enemy := Enemy.new()
		enemy.body = _character(point, ENEMY_MASK, ArenaMap.WALL_MASK | ENEMY_MASK | PLAYER_MASK)
		_setup_character_visual(enemy.body, false, enemy)
		enemy.id = _host.register(enemy.body)
		_enemies.append(enemy)
	_restart(0)


func _exit_tree() -> void:
	if not _smoke:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _enemy_spawns() -> Array:
	return ENEMY_START if _squad else ENEMY_START.slice(0, 2)


func _pause_on_focus_loss() -> void:
	if not _finished and not _paused and not _fault and _player != null:
		_set_menu(true)


func _unhandled_input(event: InputEvent) -> void:
	if _smoke or _fault:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				if not _finished:
					_set_menu(not _paused)
			KEY_R:
				if not _paused:
					_start_reload()
			KEY_SPACE:
				if not _paused and not _finished:
					_handle_jump()
			KEY_C:
				if not _paused and not _finished:
					_handle_crouch()
			KEY_CTRL, KEY_Z:
				if not _paused and not _finished:
					_handle_prone()
			KEY_1, KEY_2, KEY_3, KEY_4:
				_restart(event.physical_keycode - KEY_1)
			KEY_ENTER:
				if _finished:
					_restart(_rank)
	if event is InputEventMouseMotion and not _paused:
		var sens := lerpf(0.0026, 0.0016, _ads_alpha)
		_player.rotate_y(-event.relative.x * sens)
		_camera.rotation.x = clampf(_camera.rotation.x - event.relative.y * sens, -1.45, 1.45)
		_sway.x = clampf(_sway.x - event.relative.x * 0.0005, -0.04, 0.04)
		_sway.y = clampf(_sway.y + event.relative.y * 0.0005, -0.04, 0.04)


func _physics_process(delta: float) -> void:
	if _fault:
		return
	if _smoke:
		_smoke_frame += 1
		_smoke_step()
		return
	if _paused:
		return

	var raw_dir := Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		0.0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var move_input := raw_dir.normalized()
	var wants_sprint := Input.is_physical_key_pressed(KEY_SHIFT) and raw_dir.z < -0.1 and absf(raw_dir.x) < 0.7 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if _stance == Stance.DIVE:
		_sprinting = false
		_ads_held = false
		_dive_timer = maxf(0.0, _dive_timer - delta)
		if not _player.is_on_floor():
			_dive_left_floor = true
		_player.velocity.x = _dive_dir.x * DIVE_SPEED
		_player.velocity.z = _dive_dir.z * DIVE_SPEED
		_player.velocity.y -= GRAVITY * delta
		_player.move_and_slide()
		if (_dive_left_floor and _player.is_on_floor()) or _dive_timer == 0.0:
			_stance = Stance.PRONE
			_dive_recover = float(_move_cfg.get("dtpOutTime", 0.25))
			_vm_loco = "d2p_out"
			_play_an94_timed("d2p_out", _dive_recover, 0.05)
	else:
		if _dive_recover > 0.0:
			_dive_recover = maxf(0.0, _dive_recover - delta)
		if wants_sprint and _reload_timer == 0.0 and _shot_timer == 0.0 and _player.is_on_floor():
			if _stance == Stance.CROUCH:
				_stance = Stance.STAND
			if _stance == Stance.STAND:
				_sprinting = true
		else:
			if _sprinting and not wants_sprint:
				_vm_loco = "sprint_out"
				_play_an94_timed("sprint_out", float(_move_cfg.get("sprintOutTime", 0.20)), 0.06)
			_sprinting = false

		var move_scale := float(_move_cfg.get("moveSpeedScale", 0.95))
		var pace := BASE_G_SPEED * move_scale
		if _sprinting:
			pace = BASE_G_SPEED * SPRINT_MULT * move_scale
		elif _stance == Stance.CROUCH:
			pace = BASE_G_SPEED * CROUCH_MULT * move_scale
		elif _stance == Stance.PRONE:
			pace = BASE_G_SPEED * PRONE_MULT * move_scale * (0.35 if _dive_recover > 0.0 else 1.0)
		if _ads_alpha > 0.25 and not _sprinting:
			pace *= 0.65

		var target_horiz := (_player.basis * move_input) * pace
		var accel := 12.0 if _player.is_on_floor() else 2.5
		_player.velocity.x = lerpf(_player.velocity.x, target_horiz.x, minf(accel * delta, 1.0))
		_player.velocity.z = lerpf(_player.velocity.z, target_horiz.z, minf(accel * delta, 1.0))
		if _player.is_on_floor():
			if _player.velocity.y < 0.0:
				_player.velocity.y = 0.0
		else:
			_player.velocity.y -= GRAVITY * delta
		_player.move_and_slide()

	_update_ads(delta)

	_update_stance(delta)
	var horiz_speed := Vector2(_player.get_real_velocity().x, _player.get_real_velocity().z).length()
	_walk_phase += horiz_speed * delta * 3.0

	_vm_fire_timer = maxf(0.0, _vm_fire_timer - delta)
	_shot_timer = maxf(0.0, _shot_timer - delta)
	_hit_timer = maxf(0.0, _hit_timer - delta)
	_hurt_timer = maxf(0.0, _hurt_timer - delta)
	if _reload_timer > 0.0:
		_reload_timer = maxf(0.0, _reload_timer - delta)
		var progress := 1.0 - (_reload_timer / maxf(_reload_total, 0.01))
		if _reload_stage == 1 and progress >= 0.45:
			_reload_stage = 2
			if _reload_in_sound != null:
				_reload_in_sound.play()
		elif _reload_stage == 2 and progress >= 0.78:
			_reload_stage = 3
			if _reload_bolt_sound != null:
				_reload_bolt_sound.play()
		if _reload_timer == 0.0:
			_finish_reload()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _stance != Stance.DIVE:
		_fire()
	_update_loco_anim(raw_dir, horiz_speed)

	_think_elapsed += delta
	if not _finished and _think_elapsed >= 0.10:
		_advance_ai(_think_elapsed)
		_think_elapsed = 0.0
	if not _finished:
		for enemy in _enemies:
			if enemy.active:
				_move_enemy(enemy, delta)
	_update_weapon()
	_update_hud()


func _restart(rank: int) -> void:
	_rank = rank
	_health = 100
	_ammo = MAGAZINE
	_reserve = 72
	_kills = 0
	_finished = false
	_think_elapsed = 0.0
	_shot_timer = 0.0
	_reload_timer = 0.0
	_hit_timer = 0.0
	_hurt_timer = 0.0
	_player.position = SPAWN
	_player.rotation = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	_camera.rotation = Vector3.ZERO
	_stance = Stance.STAND
	_sprinting = false
	_dive_timer = 0.0
	_dive_recover = 0.0
	_eye_height = 1.53
	_vm_fire_timer = 0.0
	_vm_loco = "idle"
	_ads_alpha = 0.0
	_ads_held = false
	if _an94_ads_anim != null and _an94_ads_anim.has_animation("ads_down"):
		var down_len := _an94_ads_anim.get_animation("ads_down").length
		_an94_ads_anim.play("ads_down", 0.0, 1.0)
		_an94_ads_anim.seek(down_len, true)
		_an94_ads_anim.pause()
	if _an94_anim != null and _an94_anim.has_animation("idle"):
		_an94_anim.play("idle", 0.0)
	if _player_col != null:
		var cap := _player_col.shape as CapsuleShape3D
		if cap != null:
			cap.height = 1.72
		_player_col.position.y = 0.86
	_camera.position.y = 1.53

	var spawns := _enemy_spawns()
	if not _vm.set_dvar("training_difficulty", rank):
		_fail("Could not configure the GSC difficulty.")
		return
	for index in _enemies.size():
		var enemy := _enemies[index]
		enemy.active = true
		enemy.health = 100
		enemy.body.position = spawns[index]
		enemy.body.rotation = Vector3.ZERO
		enemy.body.show()
		enemy.body.collision_layer = ENEMY_MASK
		enemy.path.clear()
		enemy.path_index = 0
		enemy.goal_cell = Vector2i(999, 999)
		enemy.strafe = 0
		enemy.shot_kick = 0.0
		enemy.shoot_anim_timer = 0.0
		enemy.current_anim = ""
		if enemy.anim != null:
			_play_loop(enemy.anim, "stand_alert")
		_vm.execute("combat", "setup", [index], enemy.id)
	_vm.tick(0.0)
	for enemy in _enemies:
		var sight = _vm.get_field(enemy.id, "sight")
		var speed = _vm.get_field(enemy.id, "speed")
		if sight == null or speed == null:
			_fail(str(_vm.report().diagnostics))
			return
		enemy.sight = float(sight)
		enemy.speed = float(speed)
	_difficulty.select(rank)
	_set_menu(false)
	_update_hud()


func _advance_ai(delta: float) -> void:
	for enemy in _enemies:
		if not enemy.active:
			continue
		var visible := arena.can_see(enemy.body.position, _player.position, enemy.sight)
		_vm.set_field(enemy.id, "goal", null)
		if _vm.execute("combat", "combat_think", [enemy.body.position, _player.position, visible], enemy.id) == 0:
			_fail(str(_vm.report().diagnostics))
			return
	_vm.tick(delta)
	for enemy in _enemies:
		if not enemy.active:
			continue
		var goal = _vm.get_field(enemy.id, "goal")
		if not goal is Vector3:
			_fail(str(_vm.report().diagnostics))
			return
		_enemy_goal(enemy, goal)
		var strafe = _vm.get_field(enemy.id, "strafe")
		enemy.strafe = int(strafe) if strafe != null else 0
		if _vm.get_field(enemy.id, "fire") != 0:
			enemy.shot_kick = 0.14
			enemy.shoot_anim_timer = 0.55
			_enemy_sound.play()
			if _vm.get_field(enemy.id, "hit") != 0:
				_health = maxi(0, _health - int(_vm.get_field(enemy.id, "damage")))
				_hurt_timer = 0.24
				if _health == 0:
					_end_match(false)
					return


func _enemy_goal(enemy: Enemy, goal: Vector3) -> void:
	enemy.goal = goal
	var cell := arena.cell_of(goal)
	if cell == enemy.goal_cell:
		return
	enemy.goal_cell = cell
	enemy.path = arena.route(enemy.body.position, goal)
	enemy.path_index = 0
	if enemy.path.size() > 1 and arena.can_travel(enemy.body.position, enemy.path[1], 0.33):
		enemy.path_index = 1


func _move_enemy(enemy: Enemy, delta: float) -> void:
	var destination := enemy.goal
	if enemy.path_index < enemy.path.size():
		destination = enemy.path[enemy.path_index]
		if enemy.body.position.distance_to(destination) < 0.08:
			enemy.path_index += 1
	var offset := destination - enemy.body.position
	offset.y = 0.0
	var to_player := _player.position - enemy.body.position
	to_player.y = 0.0
	var desired_velocity := offset.limit_length(enemy.speed * delta) / delta
	if enemy.strafe != 0 and to_player.length_squared() > 0.01:
		var side := Vector3(-to_player.z, 0.0, to_player.x).normalized() * float(enemy.strafe)
		desired_velocity += side * (enemy.speed * 0.62)
		if desired_velocity.length() > enemy.speed:
			desired_velocity = desired_velocity.normalized() * enemy.speed
	var heading := offset.normalized()
	var shoot := enemy.shot_kick > 0.0
	if shoot or enemy.strafe != 0:
		heading = to_player.normalized()
	if heading.length_squared() > 0.001:
		enemy.body.rotation.y = lerp_angle(enemy.body.rotation.y, atan2(-heading.x, -heading.z), minf(delta * 12.0, 1.0))
	enemy.body.velocity = desired_velocity
	enemy.body.move_and_slide()
	enemy.stride += enemy.body.get_real_velocity().length() * delta * 6.0
	enemy.shoot_anim_timer = maxf(0.0, enemy.shoot_anim_timer - delta)
	var vel_len := Vector2(enemy.body.get_real_velocity().x, enemy.body.get_real_velocity().z).length()
	if enemy.anim != null:
		var target_anim := "stand_alert"
		if vel_len > 3.6 and enemy.shoot_anim_timer <= 0.0:
			target_anim = "pb_sprint"
		elif vel_len > 0.25:
			target_anim = "run_forward"
		elif enemy.shoot_anim_timer > 0.0:
			target_anim = "stand_ads"
		if enemy.current_anim != target_anim and enemy.anim.has_animation(target_anim):
			enemy.current_anim = target_anim
			enemy.anim.play(target_anim, 0.16)
	elif enemy.limbs.size() >= 3:
		var step_swing := sin(enemy.stride) * 0.4 if enemy.body.velocity.length() > 0.1 else 0.0
		enemy.limbs[0].rotation.x = step_swing
		enemy.limbs[1].rotation.x = -step_swing
		enemy.limbs[2].rotation.x = (-0.95 + enemy.shot_kick * 1.1) if shoot else -0.38
		if enemy.limbs.size() > 3:
			enemy.limbs[3].rotation.x = -0.35 if shoot else -step_swing * 0.7
		if enemy.limbs.size() > 4:
			enemy.limbs[4].rotation.x = enemy.shot_kick * 0.45 if shoot else 0.0
	enemy.shot_kick = maxf(0.0, enemy.shot_kick - delta)


func _fire() -> void:
	if _finished or _shot_timer > 0.0 or _reload_timer > 0.0:
		return
	if _ammo <= 0:
		_start_reload()
		return
	_ammo -= 1
	_shot_timer = 0.11
	_vm_fire_timer = 0.20
	_vm_loco = "fire"
	_shot_sound.play()
	if _an94_anim != null:
		var fire_clip := "ads_fire" if (_ads_alpha > 0.35 and _an94_anim.has_animation("ads_fire")) else "fire"
		if _an94_anim.has_animation(fire_clip):
			_an94_anim.play(fire_clip, 0.02, 1.0)
			_an94_anim.seek(0.0, true)
	var start := _camera.global_position
	var end := start - _camera.global_basis.z * 45.0
	var query := PhysicsRayQueryParameters3D.create(start, end, ArenaMap.WALL_MASK | ENEMY_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	for enemy in _enemies:
		if enemy.active and hit.collider == enemy.body:
			enemy.health -= 34
			_hit_timer = 0.16
			if enemy.health <= 0:
				enemy.active = false
				enemy.body.collision_layer = 0
				if enemy.anim != null and enemy.anim.has_animation("death"):
					enemy.anim.play("death", 0.08)
				else:
					enemy.body.hide()
				_kills += 1
				if _kills == _enemies.size():
					_end_match(true)
			break


func _start_reload() -> void:
	if _reload_timer == 0.0 and _ammo < MAGAZINE and _reserve > 0:
		_reload_stage = 1
		_vm_loco = "reload"
		if _reload_sound != null:
			_reload_sound.play()
		if _an94_anim != null:
			var clip := "reload_empty" if _ammo == 0 and _an94_anim.has_animation("reload_empty") else "reload"
			if _an94_anim.has_animation(clip):
				var clip_len := _an94_anim.get_animation(clip).length
				var speed := 1.45
				_reload_total = clip_len / speed
				_reload_timer = _reload_total
				_an94_anim.play(clip, 0.08, speed)
				return
		_reload_total = 1.10
		_reload_timer = 1.10


func _finish_reload() -> void:
	_reload_stage = 0
	var rounds := mini(MAGAZINE - _ammo, _reserve)
	_ammo += rounds
	_reserve -= rounds


func _update_weapon() -> void:
	var moving := Vector2(_player.get_real_velocity().x, _player.get_real_velocity().z).length() > 0.2
	var stride := sin(_walk_phase * 1.7) * 0.42 if moving else 0.0
	if _player_anim != null:
		var p_anim := "stand_alert"
		if _stance == Stance.PRONE or _stance == Stance.DIVE:
			p_anim = "pb_prone_aim_ads"
		elif _stance == Stance.CROUCH:
			p_anim = "pb_crouch_alert"
		elif _sprinting:
			p_anim = "pb_sprint"
		elif moving:
			p_anim = "run_forward"
		if _player_anim.current_animation != p_anim and _player_anim.has_animation(p_anim):
			_player_anim.play(p_anim, 0.15)
	elif _player_rig.size() >= 2:
		_player_rig[0].rotation.x = stride
		_player_rig[1].rotation.x = -stride
	var bob := Vector2(sin(_walk_phase) * 0.012, absf(cos(_walk_phase)) * 0.010) if moving else Vector2.ZERO
	var kick := pow(_shot_timer / 0.17, 3.0)
	var reload_dip := sin(PI * _reload_timer / 1.10) if _reload_timer > 0.0 else 0.0
	if _an94_using_glb:
		var bob_mult := lerpf(1.0, float(_move_cfg.get("adsViewBobMult", 0.2)), _ads_alpha)
		var sway_mult := 1.0 - _ads_alpha * 0.85
		_weapon.position = Vector3(bob.x * 0.28 * bob_mult + _sway.x * sway_mult, bob.y * 0.28 * bob_mult + _sway.y * sway_mult, 0.0)
		_weapon.rotation = Vector3.ZERO
	else:
		var aimed := _ads_alpha * (1.0 - reload_dip)
		_weapon.position = Vector3(lerpf(0.21, 0.0, aimed) + bob.x * (1.0 - aimed * 0.86),
			lerpf(-0.195, -0.139, aimed) + bob.y * (1.0 - aimed * 0.86) - 0.14 * reload_dip,
			lerpf(-0.16, -0.10, aimed) + kick * 0.065)
		_weapon.rotation.x = 0.09 * kick - 0.28 * reload_dip
		_weapon.rotation.z = 0.34 * reload_dip
		if _an94_barrel != null:
			_an94_barrel.position.z = kick * 0.055
		if _an94_bolt != null:
			var bolt_pull := kick * 0.085
			if _reload_timer > 0.0 and _reload_timer < 0.28:
				bolt_pull = sin(PI * (_reload_timer / 0.28)) * 0.09
			_an94_bolt.position.z = bolt_pull
		if _an94_mag != null:
			var mag_drop := sin(PI * clampf((_reload_timer - 0.18) / 0.72, 0.0, 1.0)) if _reload_timer > 0.18 else 0.0
			_an94_mag.position = Vector3(0.018, -0.042 - mag_drop * 0.22, -0.36 + mag_drop * 0.04)
			_an94_mag.rotation.x = 0.18 + mag_drop * 0.35
	_muzzle.visible = _shot_timer > 0.136


func _end_match(won: bool) -> void:
	_finished = true
	_feedback.text = "Range cleared" if won else "You were downed"
	_resume_button.text = "Retry"
	_set_menu(true)


func _set_menu(open: bool) -> void:
	_paused = open
	_menu.visible = open
	_crosshair.visible = not open
	if not _finished:
		_resume_button.text = "Resume"
		_feedback.text = "Paused" if open else ""
	if not _smoke:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	_update_hud()


func _character(point: Vector3, layer: int, mask: int) -> CharacterBody3D:
	var actor := CharacterBody3D.new()
	actor.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	actor.collision_layer = layer
	actor.collision_mask = mask
	var collision := CollisionShape3D.new()
	var geometry := CapsuleShape3D.new()
	geometry.radius = 0.31
	geometry.height = 1.72
	collision.shape = geometry
	collision.position.y = 0.86
	actor.add_child(collision)
	add_child(actor)
	actor.position = point
	return actor


func _handle_jump() -> void:
	if _stance == Stance.DIVE:
		return
	if _stance == Stance.PRONE:
		_stance = Stance.STAND
		return
	if _stance == Stance.CROUCH:
		_stance = Stance.STAND
	if _player.is_on_floor():
		_player.velocity.y = JUMP_VELOCITY


func _handle_crouch() -> void:
	if _stance == Stance.DIVE:
		return
	if _sprinting and _player.is_on_floor():
		_start_dive()
		return
	_stance = Stance.STAND if _stance == Stance.CROUCH else Stance.CROUCH


func _handle_prone() -> void:
	if _stance == Stance.DIVE:
		return
	if _sprinting and _player.is_on_floor():
		_start_dive()
		return
	_stance = Stance.STAND if _stance == Stance.PRONE else Stance.PRONE


func _load_movement_cfg() -> void:
	if not _local_assets:
		return
	if not FileAccess.file_exists(AN94_MOVEMENT_PATH):
		return
	var text := FileAccess.get_file_as_string(AN94_MOVEMENT_PATH)
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary:
		for key in parsed:
			_move_cfg[key] = parsed[key]


func _update_ads(delta: float) -> void:
	var wants_ads := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not _sprinting and _stance != Stance.DIVE and _reload_timer == 0.0 and not _paused and not _finished
	if _an94_ads_anim != null:
		if wants_ads and not _ads_held and _an94_ads_anim.has_animation("ads_up"):
			var dur := _an94_ads_anim.get_animation("ads_up").length
			var target_time := maxf(float(_move_cfg.get("adsTransInTime", 0.25)), 0.05)
			_an94_ads_anim.play("ads_up", 0.0, dur / target_time)
			_an94_ads_anim.seek(dur * _ads_alpha, true)
		elif not wants_ads and _ads_held and _an94_ads_anim.has_animation("ads_down"):
			var dur := _an94_ads_anim.get_animation("ads_down").length
			var target_time := maxf(float(_move_cfg.get("adsTransOutTime", 0.25)), 0.05)
			_an94_ads_anim.play("ads_down", 0.0, dur / target_time)
			_an94_ads_anim.seek(dur * (1.0 - _ads_alpha), true)
	_ads_held = wants_ads
	var trans_time := float(_move_cfg.get("adsTransInTime" if wants_ads else "adsTransOutTime", 0.25))
	var step := delta / maxf(trans_time, 0.05)
	_ads_alpha = clampf(_ads_alpha + (step if wants_ads else -step), 0.0, 1.0)
	var ads_fov := float(_move_cfg.get("adsZoomFov1", 50.0))
	_camera.fov = lerpf(HIP_FOV, ads_fov, _ads_alpha)
	_crosshair.modulate.a = 1.0 - _ads_alpha
	var sway_lerp := float(_move_cfg.get("swayLerpSpeed", 6.0))
	_sway = _sway.lerp(Vector2.ZERO, minf(sway_lerp * delta, 1.0))


func _start_dive() -> void:
	_stance = Stance.DIVE
	_sprinting = false
	_reload_timer = 0.0
	_reload_stage = 0
	_dive_timer = float(_move_cfg.get("dtpLoopTime", 0.70))
	_dive_left_floor = false
	_dive_dir = (-_player.basis.z).normalized()
	_player.velocity.y = DIVE_HOP
	_vm_loco = "d2p_in"
	_play_an94_timed("d2p_in", float(_move_cfg.get("dtpInTime", 0.15)), 0.05)


func _update_stance(delta: float) -> void:
	var target_eye := 1.53
	var target_cap := 1.72
	match _stance:
		Stance.CROUCH:
			target_eye = 1.02
			target_cap = 1.15
		Stance.PRONE, Stance.DIVE:
			target_eye = 0.42
			target_cap = 0.56
	_eye_height = lerpf(_eye_height, target_eye, minf(delta * 14.0, 1.0))
	_camera.position.y = _eye_height
	if _player_col != null:
		var cap := _player_col.shape as CapsuleShape3D
		if cap != null:
			cap.height = lerpf(cap.height, target_cap, minf(delta * 14.0, 1.0))
			_player_col.position.y = cap.height * 0.5


func _update_loco_anim(raw_dir: Vector3, horiz_speed: float) -> void:
	if not _an94_using_glb or _an94_anim == null:
		return
	if _reload_timer > 0.0 or _vm_fire_timer > 0.0:
		return
	if _vm_loco in ["d2p_in", "d2p_out", "sprint_in", "sprint_out"] and _an94_anim.is_playing():
		return
	var target := "idle"
	if _stance == Stance.DIVE:
		target = "d2p_loop"
	elif _sprinting:
		target = "sprint_loop"
	elif _stance == Stance.PRONE and horiz_speed > 0.2 and not _ads_held:
		if absf(raw_dir.x) > absf(raw_dir.z):
			target = "crawl_right" if raw_dir.x > 0.0 else "crawl_left"
		elif raw_dir.z > 0.0:
			target = "crawl_back"
		else:
			target = "crawl_forward"
	if _vm_loco != target:
		if target == "sprint_loop" and _vm_loco != "sprint_in" and _an94_anim.has_animation("sprint_in"):
			_vm_loco = "sprint_in"
			_play_an94_timed("sprint_in", float(_move_cfg.get("sprintInTime", 0.20)), 0.06)
			return
		_vm_loco = target
		if target == "sprint_loop":
			_play_an94_timed("sprint_loop", float(_move_cfg.get("sprintLoopTime", 0.877)), 0.08)
		elif target == "d2p_loop":
			_play_an94_timed("d2p_loop", float(_move_cfg.get("dtpLoopTime", 0.70)), 0.06)
		else:
			_play_an94_clip(target, 0.08)


func _play_an94_clip(clip: String, blend := 0.08, speed := 1.0) -> void:
	if _an94_anim != null and _an94_anim.has_animation(clip):
		_an94_anim.play(clip, blend, speed)


func _play_an94_timed(clip: String, target_duration: float, blend := 0.08) -> void:
	if _an94_anim != null and _an94_anim.has_animation(clip):
		var dur := _an94_anim.get_animation(clip).length
		var speed := dur / maxf(target_duration, 0.05) if target_duration > 0.0 else 1.0
		_an94_anim.play(clip, blend, speed)


func _make_player() -> void:
	_player = _character(SPAWN, PLAYER_MASK, ArenaMap.WALL_MASK | ENEMY_MASK)
	_player.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	_player.floor_stop_on_slope = true
	_player_col = _player.get_child(0) as CollisionShape3D
	var body := Node3D.new()
	body.name = "PlayerModel"
	_player.add_child(body)
	_setup_character_visual(body, true, null)
	for item in body.find_children("*", "MeshInstance3D", true, false):
		item.layers = 2
	_camera = Camera3D.new()
	_camera.position.y = 1.53
	_camera.fov = 77.0
	_camera.near = 0.025
	_camera.cull_mask &= ~2
	_player.add_child(_camera)
	_camera.make_current()
	_weapon = Node3D.new()
	_camera.add_child(_weapon)
	if _local_assets and ResourceLoader.exists(AN94_SCENE_PATH):
		var packed := load(AN94_SCENE_PATH) as PackedScene
		if packed != null:
			var viewmodel := packed.instantiate()
			if not _valid_optional_model(viewmodel, AN94_SCENE_PATH):
				_make_default_weapon()
				_update_weapon()
				return
			viewmodel.rotation.y = PI * 0.5
			_weapon.add_child(viewmodel)
			_an94_using_glb = true
			_an94_anim = viewmodel.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if _an94_anim != null:
				# Dedicated second AnimationPlayer for ADS (tag_torso only) so ads_up/ads_down
				# run simultaneously with idle/ads_fire/etc., matching BO2 / Three.js AnimationMixer.
				_an94_ads_anim = AnimationPlayer.new()
				_an94_ads_anim.name = "ADSAnimationPlayer"
				_an94_anim.get_parent().add_child(_an94_ads_anim)
				_an94_ads_anim.root_node = _an94_anim.root_node
				var ads_lib := AnimationLibrary.new()
				for ads_clip in ["ads_up", "ads_down"]:
					if _an94_anim.has_animation(ads_clip):
						var anim_copy := _an94_anim.get_animation(ads_clip).duplicate() as Animation
						anim_copy.loop_mode = Animation.LOOP_NONE
						ads_lib.add_animation(ads_clip, anim_copy)
				_an94_ads_anim.add_animation_library("", ads_lib)
				for loop_clip in ["idle", "sprint_loop", "d2p_loop", "crawl_forward", "crawl_back", "crawl_left", "crawl_right"]:
					_set_loop(_an94_anim, loop_clip)
				_an94_anim.animation_finished.connect(func(finished_name: StringName):
					if _an94_anim == null:
						return
					if finished_name == &"sprint_in" and _sprinting and _an94_anim.has_animation("sprint_loop"):
						_vm_loco = "sprint_loop"
						_play_an94_timed("sprint_loop", float(_move_cfg.get("sprintLoopTime", 0.877)), 0.06)
					elif finished_name == &"d2p_in" and _stance == Stance.DIVE and _an94_anim.has_animation("d2p_loop"):
						_vm_loco = "d2p_loop"
						_play_an94_timed("d2p_loop", float(_move_cfg.get("dtpLoopTime", 0.70)), 0.06)
					elif not _sprinting and _stance != Stance.DIVE and _reload_timer == 0.0 and _an94_anim.has_animation("idle"):
						_vm_loco = "idle"
						_an94_anim.play("idle", 0.08))
				if _an94_anim.has_animation("idle"):
					_vm_loco = "idle"
					_an94_anim.play("idle")
			_muzzle = Models.block(_weapon, Vector3(0.08, -0.05, -0.78), Vector3(0.09, 0.09, 0.16), Models.material(Color("#ffd287"), true))
			_muzzle.visible = false
	if not _an94_using_glb:
		_make_default_weapon()
	_update_weapon()


func _make_default_weapon() -> void:
	_muzzle = Models.carbine(_weapon)


func _valid_optional_model(model: Node, path: String) -> bool:
	if not _rejected_models.has(path) and _model_transforms_valid(model):
		return true
	if not _rejected_models.has(path):
		push_warning("Optional model has a singular transform or scale key. Using the built-in model: " + path)
		_rejected_models[path] = true
	model.free()
	return false


func _model_transforms_valid(node: Node) -> bool:
	if node is Node3D and not _valid_transform(node.transform):
		return false
	if node is Skeleton3D:
		for bone in node.get_bone_count():
			if not _valid_scale(node.get_bone_pose_scale(bone)) or not _valid_transform(node.get_bone_rest(bone)):
				return false
	if node is AnimationPlayer:
		for name in node.get_animation_list():
			var clip: Animation = node.get_animation(name)
			for track in clip.get_track_count():
				if not clip.track_is_enabled(track):
					continue
				match clip.track_get_type(track):
					Animation.TYPE_SCALE_3D:
						for key in clip.track_get_key_count(track):
							if not _valid_scale(clip.track_get_key_value(track, key)):
								return false
					Animation.TYPE_ROTATION_3D:
						for key in clip.track_get_key_count(track):
							var rotation_key: Quaternion = clip.track_get_key_value(track, key)
							if not rotation_key.is_finite() or rotation_key.length_squared() < 0.000001:
								return false
	for child in node.get_children():
		if not _model_transforms_valid(child):
			return false
	return true


func _valid_transform(transform_value: Transform3D) -> bool:
	if not transform_value.is_finite():
		return false
	var matrix := transform_value.basis
	var volume := matrix.x.length() * matrix.y.length() * matrix.z.length()
	return volume > 0.0 and absf(matrix.determinant()) > 0.000001 * volume


func _valid_scale(scale_value: Vector3) -> bool:
	return scale_value.is_finite() and minf(absf(scale_value.x), minf(absf(scale_value.y), absf(scale_value.z))) > 0.000001


func _setup_character_visual(parent: Node3D, player_team: bool, enemy: Enemy) -> void:
	if _local_assets and not _rejected_models.has(PLAYER_SCENE_PATH) and ResourceLoader.exists(PLAYER_SCENE_PATH):
		var packed := load(PLAYER_SCENE_PATH) as PackedScene
		var model := packed.instantiate() if packed != null else null
		if model != null and _valid_optional_model(model, PLAYER_SCENE_PATH):
			model.rotation.y = PI * 0.5
			parent.add_child(model)
			var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if anim != null:
				for clip in ["stand_alert", "stand_ads", "run_forward", "pb_sprint", "pb_crouch_alert", "pb_prone_aim_ads"]:
					_set_loop(anim, clip)
				_play_loop(anim, "stand_alert")
			if enemy != null:
				enemy.anim = anim
			else:
				_player_anim = anim
			return
	var limbs := Models.operative(parent, player_team)
	if enemy != null:
		enemy.limbs = limbs
	else:
		_player_rig = limbs


func _set_loop(anim: AnimationPlayer, clip: String) -> void:
	if anim.has_animation(clip):
		var res := anim.get_animation(clip)
		if res != null:
			res.loop_mode = Animation.LOOP_LINEAR


func _play_loop(anim: AnimationPlayer, clip: String) -> void:
	if anim.has_animation(clip):
		anim.play(clip)


func _make_world() -> void:
	var env := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#3f6384")
	sky_material.sky_horizon_color = Color("#a4a9a2")
	sky_material.sky_curve = 0.28
	sky_material.ground_bottom_color = Color("#6b6355")
	sky_material.ground_horizon_color = Color("#b4906e")
	var sky := Sky.new()
	sky.sky_material = sky_material
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#adbecb")
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.25
	env.fog_enabled = true
	env.fog_light_color = Color("#b4a18b")
	env.fog_density = 0.0032
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-36.0, -52.0, 0.0)
	light.light_color = Color("#ffe0b5")
	light.light_energy = 1.30
	light.shadow_enabled = true
	add_child(light)
	var stripe := Models.material(Color("#a78f54"))
	for side in [-1.0, 1.0]:
		Models.block(self, Vector3(side * 2.35, 0.006, 5.85), Vector3(0.09, 0.012, 1.35), stripe)
		Models.block(self, Vector3(side * 3.15, 0.008, 4.6), Vector3(0.75, 0.016, 0.10), stripe)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = ArenaMap.WALL_MASK
	floor_body.collision_mask = 0
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(44.0, 0.5, 32.0)
	floor_col.shape = floor_shape
	floor_col.position = Vector3(0.0, -0.25, 0.0)
	floor_body.add_child(floor_col)
	add_child(floor_body)
	_shot_sound = _load_wav_player(AN94_FIRE_PLR_WAV, -6.0)
	if _shot_sound == null:
		_shot_sound = _make_shot_sound(235.0, -14.0)
	_enemy_sound = _load_wav_player(AN94_FIRE_NPC_WAV, -12.0)
	if _enemy_sound == null:
		_enemy_sound = _make_shot_sound(125.0, -23.0)
	_reload_sound = _load_wav_player(AN94_MAG_OUT_WAV, -8.0)
	if _reload_sound == null:
		_reload_sound = _make_reload_sound(-18.0)
	_reload_in_sound = _load_wav_player(AN94_MAG_IN_WAV, -8.0)
	_reload_bolt_sound = _load_wav_player(AN94_BOLT_WAV, -8.0)


func _load_wav_player(path: String, volume: float) -> AudioStreamPlayer:
	if not _local_assets or not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream == null:
		return null
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player


func _make_reload_sound(volume: float) -> AudioStreamPlayer:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 16000
	var total := 6400
	var samples := PackedByteArray()
	samples.resize(total * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 94
	for index in total:
		var time := float(index) / stream.mix_rate
		var click1 := exp(-absf(time - 0.05) * 140.0)
		var click2 := exp(-absf(time - 0.28) * 110.0)
		var wave := (sin(TAU * 420.0 * time) * 0.35 + noise.randf_range(-0.45, 0.45)) * (click1 + click2)
		samples.encode_s16(index * 2, clampi(int(wave * 22000.0), -32767, 32767))
	stream.data = samples
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player


func _make_shot_sound(frequency: float, volume: float) -> AudioStreamPlayer:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 16000
	var samples := PackedByteArray()
	samples.resize(1280 * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = int(frequency)
	for index in 1280:
		var time := float(index) / stream.mix_rate
		var envelope := exp(-time * 62.0)
		var wave := sin(TAU * frequency * time) * 0.43 + noise.randf_range(-0.55, 0.55)
		samples.encode_s16(index * 2, int(wave * envelope * 25000.0))
	stream.data = samples
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player


func _make_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var frame := Control.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(frame)
	_overlay = ColorRect.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.color = Color.TRANSPARENT
	var rim := MarginContainer.new()
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(rim)
	rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		rim.add_theme_constant_override("margin_" + side, 24)
	var column := VBoxContainer.new()
	rim.add_child(column)
	var header := PanelContainer.new()
	header.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#18201cdd")
	plate.border_color = Color("#d6b872")
	plate.border_width_left = 2
	plate.content_margin_left = 14
	plate.content_margin_right = 17
	plate.content_margin_top = 8
	plate.content_margin_bottom = 8
	header.add_theme_stylebox_override("panel", plate)
	column.add_child(header)
	var heading := VBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_constant_override("separation", 1)
	header.add_child(heading)
	_label(heading, "SERVICE YARD  /  TRAINING RANGE", 13).add_theme_color_override("font_color", Color("#d6b872"))
	_status = _label(heading, "", 19)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(space)
	_controls = _label(column, "WASD Move • Shift Sprint • Space Jump • C Crouch • Ctrl/Z Prone (Sprint+Ctrl/C = Dive) • RMB ADS • R Reload • Esc Menu", 15)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crosshair = _label(center, "·", 27)
	_menu = VBoxContainer.new()
	_menu.custom_minimum_size.x = 260.0
	center.add_child(_menu)
	_feedback = _label(_menu, "", 30)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_difficulty = OptionButton.new()
	for name in DIFFICULTIES:
		_difficulty.add_item(name)
	_difficulty.item_selected.connect(func(index: int): _restart(index))
	_menu.add_child(_difficulty)
	_resume_button = Button.new()
	_resume_button.text = "Resume"
	_resume_button.pressed.connect(func():
		if _finished:
			_restart(_rank)
		else:
			_set_menu(false))
	_menu.add_child(_resume_button)


func _label(parent: Control, value: String, size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_shadow_color", Color("#14222b"))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func _update_hud() -> void:
	_status.text = "%s     HP %03d     %02d / %02d     Targets %d / %d" % [DIFFICULTIES[_rank], _health, _ammo, _reserve, _kills, _enemies.size()]
	if _hit_timer > 0.0:
		_crosshair.text = "×"
	elif _reload_timer > 0.0:
		_crosshair.text = "·"
	else:
		_crosshair.text = "" if _ads_alpha > 0.88 else "+"
	var shade := Color(0.06, 0.10, 0.12, 0.72) if _paused else Color(0.68, 0.17, 0.10, _hurt_timer * 1.25)
	_overlay.color = shade


func _fail(reason: String) -> void:
	_fault = true
	push_error(reason)
	_status.text = reason
	if _smoke:
		get_tree().quit(1)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _smoke_step() -> void:
	match _smoke_frame:
		3:
			if _enemies.size() != 2 or _rank != 0 or _enemies[0].speed >= 3.0:
				_fail("Recruit and the two opponents must be initialized.")
				return
			if _valid_transform(Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)) or not _valid_transform(Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3.ZERO)):
				_fail("Model validation failed to distinguish singular transforms from small models.")
				return
			_player.position = Vector3(0, 0, 5.7)
			_enemies[0].body.position = Vector3(0, 0, -5)
		6:
			_fire()
			if _enemies[0].health != 100:
				_fail("The center wall must stop a shot.")
				return
			_player.position = Vector3(-8, 0, 2)
			_enemies[0].body.position = Vector3(-8, 0, -2)
			_enemies[1].body.position = Vector3(-8, 0, -4)
		9:
			_advance_ai(0.1)
			if _health != 100:
				_fail("Recruit bots fired before their reaction delay.")
				return
			for shot in 10:
				_advance_ai(1.8)
			if _health >= 100 or _health <= 0:
				_fail("Recruit bots did not land a shot during the test.")
				return
			_smoke_health = _health
		12, 13, 14, 17, 18, 19:
			_shot_timer = 0.0
			_fire()
		22:
			if _kills != 2 or not _finished or _ammo != MAGAZINE - 7:
				_fail("The player could not defeat both enemies in Recruit.")
				return
			var old_speed := _enemies[0].speed
			for rank in range(1, DIFFICULTIES.size()):
				_restart(rank)
				if _enemies[0].speed <= old_speed:
					_fail("Difficulty changes did not increase the bot pace.")
					return
				old_speed = _enemies[0].speed
			if _difficulty.selected != 3 or _enemies[0].speed <= 4.0 or _enemies[0].sight <= 12.0:
				_fail("Veteran settings did not reach the active bots.")
				return
			_ammo = 9
			_start_reload()
			_finish_reload()
			if _ammo != MAGAZINE or _reserve != 63:
				_fail("Reload transfer failed.")
				return
			print("PASS FPS range: wall cover, two Recruit opponents, return fire, reload and Veteran tuning; Recruit HP ", _smoke_health)
			get_tree().quit()
