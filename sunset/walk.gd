extends Node3D

const EntityHost = preload("res://addons/t6_runtime/entity_host.gd")
const Profile = preload("res://sunset/player_profile.gd")
const LoadoutConfig = preload("res://sunset/loadout.gd")
const BOT_SCENE_PATH := "res://sunset/cast/fbi_player.glb"
const EXTRA_BODY_ANIMS_PATH := "res://assets/player/bot_animations/pb_01.glb"
const MANTLE_ANIM_PATH := "res://assets/player/bot_animations/mp_mantle_01.glb"
const SWITCH_ANIM_PATH := "res://sunset/cast/bo2_switch_anims.glb"
const MOVE_CFG_PATH := "res://assets/an94/an94_movement.json"
const Camo = preload("res://sunset/camo.gd")
const HUD_DIR := "res://assets/hud/bo2/"
const NUKETOWN_ASSETS_DIR := "res://assets/nuketown/"
const BO1_FX_DIR := "res://assets/fx/bo1/"
const AUDIO_DIR := "res://sunset/audio/"
const MAX_BULLET_HOLES := 140
# Exact BO1 mp_nuked.d3dbsp minimap_corner bounds converted from CoD inches to Godot meters:
# (-2574, -2214) .. (2546, 2906) -> X: -65.3796..+64.6684 m, Z: -73.8124..+56.2356 m (130.048 m square)
# Texture orientation (northyaw = 0): u=0..1 maps Z (-73.8124..+56.2356), v=0..1 maps X (+64.6684..-65.3796)
const MINIMAP_MAX_X := 64.6684
const MINIMAP_MIN_Z := -73.8124
const MINIMAP_WORLD_SIZE := 130.048
const MINIMAP_UI_SIZE := 188.0
const MINIMAP_ZOOM := 2.95
const ENEMY_MASK := 4
const WINDOW_MASK := 8
const DIFFICULTIES := ["Recruit", "Regular", "Hardened", "Veteran"]
# All 32 exact BO2 mp_dm_spawn entities extracted from mp_nuketown_2020.d3dbsp (CoD inches + yaw deg)
# Covers Green House backyard/side/house, Yellow House backyard/side/house, Cul De Sac (Yellow Car), and Street (Jeep)
const NUKETOWN_FFA_RAW_SPAWNS := [
	[Vector3(-1615.19, 1179.29, -24.0), 317.1],
	[Vector3(-1951.6, 534.0, -24.0), 0.0],
	[Vector3(-919.3, 681.8, -20.0), 290.0],
	[Vector3(-727.79, 513.67, -20.0), 329.0],
	[Vector3(-987.7, 85.4, -20.0), 25.0],
	[Vector3(-951.0, 9.5, -20.0), 340.0],
	[Vector3(1914.2, 680.3, -28.0), 220.0],
	[Vector3(1413.3, 1107.3, -20.0), 254.4],
	[Vector3(1029.14, 445.43, -20.0), 235.0],
	[Vector3(1060.8, 170.4, -20.0), 154.0],
	[Vector3(791.58, 350.97, -20.0), 228.5],
	[Vector3(-993.8, 492.2, -20.0), 340.0],
	[Vector3(1685.5, 715.5, -28.0), 180.0],
	[Vector3(-1758.7, 843.3, -24.0), 357.0],
	[Vector3(-2036.0, 348.0, -24.0), 324.4],
	[Vector3(-1392.2, 1.4, -20.0), 0.0],
	[Vector3(-1771.83, 107.89, -24.0), 34.7],
	[Vector3(-421.3, 987.2, -24.0), 295.0],
	[Vector3(44.6, 1087.4, -28.0), 273.8],
	[Vector3(499.0, 993.9, -24.0), 250.0],
	[Vector3(-721.11, 348.73, -20.0), 14.4],
	[Vector3(-918.8, 293.8, -20.0), 326.9],
	[Vector3(-691.8, 236.8, -20.0), 326.9],
	[Vector3(798.2, -8.0, -28.0), 200.0],
	[Vector3(949.7, 739.8, -20.0), 230.0],
	[Vector3(-595.5, 881.8, -20.0), 300.0],
	[Vector3(-946.0, 435.3, 120.0), 347.4],
	[Vector3(1022.0, 406.0, 120.0), 260.0],
	[Vector3(-248.59, -559.39, -24.0), 89.6],
	[Vector3(307.91, -558.89, -24.5), 89.6],
	[Vector3(2071.4, 165.7, -28.0), 175.8],
	[Vector3(1014.39, 500.53, -20.0), 158.6],
]

# Exact Nuketown porch trellis climbable ladders (Green House & Yellow House: planter -> 2nd-floor awning/balcony)
const NUKETOWN_LADDERS := [
	{"pos": Vector3(-13.20, -0.48, -5.85), "min_y": -0.70, "top_y": 1.92, "top_exit": Vector3(-13.10, 1.95, -6.60), "radius": 0.90},
	{"pos": Vector3(15.10, -0.50, 0.58), "min_y": -0.72, "top_y": 2.12, "top_exit": Vector3(15.15, 2.15, -0.55), "radius": 0.95},
]

# Exact BO1 Nuketown playable perimeter traced from compass_map_mp_nuked.png white border (world X, Z meters)
const PLAYABLE_MAP_POLY: Array[Vector2] = [
	Vector2(53.75, -4.47), Vector2(40.03, -0.15), Vector2(38.51, -1.42), Vector2(38.00, 0.10),
	Vector2(15.90, 6.45), Vector2(14.88, 4.17), Vector2(9.55, 4.93), Vector2(9.04, 15.34),
	Vector2(5.23, 15.60), Vector2(-7.98, 15.09), Vector2(-8.74, 5.94), Vector2(-14.83, 4.17),
	Vector2(-16.61, 7.21), Vector2(-36.68, 0.61), Vector2(-35.92, -3.20), Vector2(-38.71, -4.47),
	Vector2(-41.25, -0.66), Vector2(-53.95, -5.99), Vector2(-49.63, -18.69), Vector2(-41.50, -14.88),
	Vector2(-42.52, -15.65), Vector2(-41.76, -19.20), Vector2(-45.82, -21.23), Vector2(-41.76, -31.39),
	Vector2(-35.15, -28.85), Vector2(-35.66, -26.82), Vector2(-34.14, -26.06), Vector2(-31.34, -27.84),
	Vector2(-17.88, -22.25), Vector2(-16.75, -21.93), Vector2(-14.85, -23.22), Vector2(-13.34, -20.80), Vector2(-11.60, -25.30), Vector2(-9.75, -26.31), Vector2(-0.10, -29.11), Vector2(10.57, -24.54), Vector2(11.58, -26.31),
	Vector2(17.17, -24.28), Vector2(28.09, -27.33), Vector2(29.87, -23.52), Vector2(32.41, -23.77),
	Vector2(32.41, -28.09), Vector2(40.28, -30.38), Vector2(44.09, -17.68), Vector2(48.92, -17.93),
]

const BOT_SPAWNS := [
	Vector3(-6.0, -0.8, -10.0),
	Vector3(9.5, -0.8, -6.0),
	Vector3(-9.5, -0.8, -4.0),
	Vector3(-11.0, -0.8, -12.0),
	Vector3(11.0, -0.8, -12.0),
	Vector3(0.0, -0.8, -8.0),
]

class BotActor:
	var body: CharacterBody3D
	var visual: Node3D
	var scav_pack: Node3D
	var agent: NavigationAgent3D
	var anim: AnimationPlayer
	var skel: Skeleton3D
	var torso_anim: AnimationPlayer
	var torso_clip := ""
	var torso_time := 0.0
	var sound: AudioStreamPlayer3D
	var muzzle: OmniLight3D
	var id: int
	var slot: int
	var bot_name := ""
	var team := 0 # 0=FFA, 1=Allies (player team), 2=Axis (enemy team)
	var nametag: Label3D = null
	var kills := 0
	var deaths := 0
	var points := 0
	var caps := 0
	var lane_goal := Vector3.ZERO
	var lane_flag := -1
	var lane_time := 0.0
	var target_bot: BotActor = null
	var target_pos := Vector3.ZERO
	var target_vel := Vector3.ZERO
	var hp := 100
	var veryhurt := false
	var regen_delay := 0.0
	var regen_tick := 0.0
	var alive := true
	var respawn_timer := 0.0
	var sight := 18.0
	var speed := 3.0
	var yaw_speed := 4.2
	var help_dist := 6.5
	var spread_deg := 3.2
	var aim_time := 0.0 # how long it has had this target in sight
	var aim_off := Vector2.ZERO # where its sights are, in units of its usual error
	var goal := Vector3.ZERO
	var strafe := 0
	var ads := false
	var crouch := false
	var shoot_timer := 0.0
	var anim_wait := 0.0
	var hand := {} # what their hands do, see replay_hands.gd
	var marks := [] # places they chose on the tablet
	var melee_timer := 0.0 # the swing that is under way
	var melee_hit := 0.0 # until the blade arrives
	var melee_wait := 0.0 # before the next one
	var knife_out := false # what another player's pose said last
	var throw_timer := 0.0
	var throw_release_timer := 0.0
	var throw_released := true
	var throw_kind := "frag"
	var throw_target := Vector3.ZERO
	var stuck_timer := 0.0
	var muzzle_timer := 0.0
	var flinch_timer := 0.0
	var radar_ping := 0.0
	var radar_ping_pos := Vector3.ZERO
	var current_anim := ""
	var state := "patrol"
	var last_spawn := -1
	var objective := -1
	var objective_delay := 0.0
	var route_anchor := Vector3.ZERO
	var route_elapsed := 0.0
	var route_failures := 0
	var detour_duration := 0.0
	var detour_point := Vector3.ZERO
	# Momentum-driven ragdoll death state
	var fall_pose: SkeletonModifier3D
	var ragdoll_active := false
	var ragdoll_vel := Vector3.ZERO
	var ragdoll_dir := Vector3.ZERO
	var ragdoll_time := 0.0
	var ragdoll_spin := 0.0
	# Authentic BO2 combat state (360° alert, burst fire, ammo/reload, tactical strafe/jump)
	var ammo := 30
	var reload_timer := 0.0
	var burst_left := 0
	var burst_cd := 0.0
	var trigger_wait := 0.0
	var weapon := "an94"
	var alert_pos := Vector3.ZERO
	var alert_timer := 0.0
	var last_nav_goal := Vector3(1e9, 0.0, 1e9)
	var nav_repath_timer := 0.0
	var step_dist := 0.0
	var was_on_floor := true
	var prev_pos := Vector3.ZERO
	var strafe_flip_timer := 0.0
	var replay_gun := 0
	var replay_bits := 0
	var roam_to := Vector3.ZERO # where it heads while it knows of no enemy
	var roam_time := 0.0
	var roam_life := -1
	var raid := 0.0 # crossing to the enemy's yard along this side of the street, 0 when not
	var home := 1.0 # the half of the map this life began in
	var draw_wait := 0.0 # seconds until it may change weapons again
	var kit := {} # its random class, the same for the whole match. Empty for people and in the party modes.
	var replay_eye := 1.56
	var aim := 0.0 # how far it has the sights up
	var prone_blend_left := 0.0
	var aim_pitch := 0.0
	var jump_cd := 0.0

enum Stance { STAND, CROUCH, PRONE, DIVE }

# BO2 engine movement constants from t6mp.exe (1 CoD unit = 1 inch = 0.0254 m)
const GRAVITY := 20.32        # g_gravity = 800 u/s^2
const JUMP_VELOCITY := 6.345  # jump_height = 39 u -> sqrt(2 * g * h)
const BASE_G_SPEED := 4.826   # g_speed = 190 u/s
const SPRINT_MULT := 1.5      # player_sprintSpeedScale
const SPRINT_STRAFE := 0.667  # sprintStrafeScale
const CROUCH_MULT := 0.65     # duckScale
const PRONE_MULT := 0.15      # proneScale
const DIVE_SPEED := 7.45      # diveForward
const DIVE_HOP := 5.85        # higher dolphin dive arc
const DIVE_SLIDE_TIME := 0.30 # dtp_max_slide_duration
const DIVE_POST_PAUSE := 0.10 # dtp_post_move_pause
const STEP_HEIGHT := 0.32     # Clean stair/curb/patio step-up (blocks knee-high props & pizza oven)
const EYE_STAND := 1.524      # 60 in
const EYE_CROUCH := 1.016     # 40 in
const EYE_DIVE := 1.05        # airborne dive eye height
const EYE_PRONE := 0.305      # 12 in
# BO1/BO2 mantle constants (22 in .. 63 in: railings, windows, hoods, cars, crates, fences)
const MANTLE_MIN_HEIGHT := 0.56
const MANTLE_MAX_HEIGHT := 1.60
const MANTLE_RANGE := 1.10
const HIP_FOV := 75.0
const THIRD_FOV := 62.0
# ADS alignment is driven 100% by each weapon's native ads_up / ads_down Skeleton3D animations
# (tag_ads on MW2 weapons, tag_torso on BO2 weapons) — zero hardcoded per-weapon offsets.
# Exact BO2 an94_mp & MW2 deserteagle_mp weapon constants (1 CoD unit = 1 inch = 0.0254 m)
const MAG_SIZE := 30
const STUCK_TIME := 1.8 # how long STUCK! stays on the screen
const START_RESERVE := 90           # an94_mp startAmmo = 4 clips (30 + 90)
const DEAGLE_MAG_SIZE := 7
const DEAGLE_START_RESERVE := 14    # deserteagle_mp startAmmo = 21 (7 + 14)
const HYPERBURST_INTERVAL := 0.064  # an94_mp introFireTime
const AUTO_INTERVAL := 0.096        # an94_mp fireTime
const DEAGLE_FIRE_INTERVAL := 0.079 # deserteagle_mp fireTime

# Exact BO2 _healthoverlay.gsc player & enemy health constants
const MAX_HEALTH := 100
const HEALTH_OVERLAY_CUTOFF := 0.55 # ratio <= 0.55 -> veryhurt (atbrinkofdeath)
const HEALTH_REGEN_DELAY := 5.0     # level.playerhealthregentime = 5s
const HEALTH_REGEN_TICK := 0.05     # wait 0.05 loop
const HEALTH_REGEN_RATE := 0.10     # +10% maxhealth per 0.05s tick when veryhurt

@onready var cam: Camera3D = $Camera
@onready var actor: CharacterBody3D = $Player
@onready var hull: CollisionShape3D = $Player/Hull
@onready var body_anim: AnimationPlayer = $Player/Operator.find_child("AnimationPlayer", true, false)
@onready var an94_node: Node3D = $Camera/AN94
@onready var deagle_node: Node3D = $Camera/Deagle
@onready var an94_anim: AnimationPlayer = $Camera/AN94.find_child("AnimationPlayer", true, false)
@onready var deagle_anim: AnimationPlayer = $Camera/Deagle.find_child("AnimationPlayer", true, false)
var view_anim: AnimationPlayer

var player_torso_anim: AnimationPlayer
var player_skel: Skeleton3D
var player_torso_clip := ""
var player_torso_time := 0.0
var muzzle_light: OmniLight3D
var muzzle_fx_roots: Array[Node3D] = []
var muzzle_fx_tongues: Array[StandardMaterial3D] = []
var muzzle_fx_bursts: Array[StandardMaterial3D] = []
var muzzle_fx_glows: Array[StandardMaterial3D] = []
var muzzle_tongue_texs: Array[Texture2D] = []
var bo2_smoke_texs: Array[Texture2D] = []
var mw2_smoke_tex: Texture2D
var impact_spark_tex: Texture2D
var bullet_hole_mats := {}
var impact_quad := QuadMesh.new()
var bullet_holes: Array[MeshInstance3D] = []
var body_surface_map := {}
var no_vault: Array[CollisionShape3D] = []
var prompt_next := 0.0
var prompt_pos := Vector3.INF
var prompt_yaw := INF
var prompt_available := false
var player_clip_rids: Array[RID] = []
var car_glass_mat: StandardMaterial3D

var third := false
var orbit := 0.0
var pitch := 0.02
var phase := 0.0
var stride := 0.0
var spawn: Transform3D

var stance: int = Stance.STAND
var prone_blend_left := 0.0
var eye_height := EYE_STAND
var step_smooth := 0.0
var stair_climb_grace := 0.0
var step_up_debt := 0.0
const SPRINT_MAX_TIME := 4.0
const SPRINT_MIN_TIME := 1.0
var sprinting := false
var sprint_stamina := SPRINT_MAX_TIME
var sprint_exhausted := false
var sprint_up_required := false
# MW2 Knife Melee (BO2 arms)
var knife_vm_node: Node3D = null
var knife_vm_anim: AnimationPlayer = null
var player_melee_active := false
var player_melee_phase := ""
var player_melee_phase_dur := 0.0
var player_melee_timer := 0.0
var player_melee_hit_done := false
var player_melee_hit_time := 0.12
var player_melee_lunge_target: BotActor = null
var player_melee_lunge_vel := Vector3.ZERO
var player_melee_lunge_timer := 0.0
var player_melee_is_stab := false
var player_melee_cooldown := 0.0
var floor_grace := 0.0
var dive_phase := "" # "", "in", "loop", "out"
var dive_left_floor := false
var dive_dir := Vector3.ZERO
var dive_slide := 0.0
var dive_pause := 0.0
var mantling := false
var mantle_elapsed := 0.0
var mantle_dur := 0.48
var mantle_dip := 0.0
var mantle_clip := ""
var mantle_start := Vector3.ZERO
var mantle_apex := Vector3.ZERO
var mantle_end := Vector3.ZERO
var mantle_exit_vel := Vector3.ZERO
var mantle_prompt: HBoxContainer
var on_ladder := false
var active_ladder := -1
var ladder_dip := 0.0

var ads_toggled := false
var ads_held := false
var ads_alpha := 0.0
var ads_anim_cache: Array[Dictionary] = [{}, {}]
var ads_anim_active: Array[bool] = [false, false]
var sway := Vector2.ZERO
var viewkick := Vector2.ZERO
var viewkick_vel := Vector2.ZERO
var hip_spread_add := 0.0
var crosshair_spread := 0.0
var crosshair_ticks: Array[ColorRect] = []
var tracers: Array[Dictionary] = []
const BOLT_DELAY := 1.5
var embedded_bolts: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
const FLIGHT_SCENES := {
	"bknife": preload("res://sunset/cast/world/bknife_flight.glb"),
	"crossbow": preload("res://sunset/cast/world/crossbow_flight.glb"),
	"rpg7": preload("res://sunset/cast/world/rpg7_rocket.glb"),
}
var loaded_parts: Array[Node3D] = []
var fx_particles: Array[Dictionary] = []
var windows_list: Array[Dictionary] = []
var window_body_map := {}
var cars_list: Array[Dictionary] = []
var car_body_map := {}

var ammo := MAG_SIZE
var reserve := START_RESERVE
var active_weapon := 0 # 0 = AN-94 (Primary), 1 = MW2 Desert Eagle (Secondary)
var weapon_ammo := [MAG_SIZE, DEAGLE_MAG_SIZE]
var weapon_reserve := [START_RESERVE, DEAGLE_START_RESERVE]
var slot_defs: Array[Dictionary] = []
var slot_stats: Array[Dictionary] = []
var tp_an94_meshes: Array[MeshInstance3D] = []
var tp_world_nodes: Array[Node3D] = []
var sniper_scope_overlay: Control
var sniper_scope_tex: TextureRect
var _scope_tex_cache: Dictionary = {}
var _scope_tex_active_path: String = ""
var _scope_sway_t: float = 0.0
var _scope_breath_hold: float = 0.0
var sniper_bar_l: ColorRect
var sniper_bar_r: ColorRect
var burst_pending := 0
var burst_pending_timer := 0.0
var swapping := false
var swap_phase := "" # "", "out", "in"
var swap_phase_dur := 0.32
var swap_timer := 0.0
var swap_target := 0
var swap_dip := 0.0
var mp7_sprint_dip := 0.0
var trigger_released := true
var shot_timer := 0.0
var burst_count := 0
var muzzle_timer := 0.0
var left_muzzle_timer := 0.0
var vm_fire_timer := 0.0
var reloading := false
var reload_segmented := false
var reload_interrupt := false
var reload_ammo_added := false
var reload_add_time := 0.0
var reload_elapsed := 0.0
var reload_cues: Array = []
var reload_cue_idx := 0
var first_raise_elapsed := -1.0
var first_raise_cues: Array = []
var first_raise_cue_idx := 0
var vm_loco := "idle"

static var shared_sounds := {}
static var shared_groups := {}
static var level_shapes := {}
var sounds := {}
var sfx_groups: Dictionary = {}
var sound_pool: Array[AudioStreamPlayer] = []
var sound_pool_idx := 0
var sound_pool_3d: Array[AudioStreamPlayer3D] = []
var sound_pool_3d_idx := 0
var heartbeat_timer := 0.0
var was_veryhurt := false
var whizby_cd := 0.0
var player_step_dist := 0.0
var player_was_on_floor := true
var player_air_vy := 0.0
var player_prev_pos := Vector3.ZERO

var crosshair: Control
var knife_reticle := Control.new()
var hitmarker: Control
var hitmarker_max_t: float = 0.16
var blood_fx_textures: Array[Texture2D] = []
var blood_fx_mats: Array[StandardMaterial3D] = []
var shared_spark_mat: StandardMaterial3D
var shared_tracer_mesh: BoxMesh
var shared_grenade_mesh: SphereMesh
var frag_world_scene: PackedScene = null
var grenade_warn: Label
var grenade_ind_root: Control
var grenade_ind_icon: TextureRect
var grenade_ind_ptr: TextureRect
var grenade_ind_pulse := 0.0
var hud_frag_tex: Texture2D = null
var hud_flash_tex: Texture2D = null
var hud_stun_tex: Texture2D = null
var hud_emp_tex: Texture2D = null
var hurt_overlay: TextureRect
var blood_dir_pivot: Control
var blood_dir_tex: TextureRect
var blood_dir_timer := 0.0
var blood_dir_source := Vector3.ZERO
var damage_arrows: Array[Dictionary] = []
var stuck_label: Label
var stuck_timer := 0.0
var damage_dir_pivot: Control
var damage_dir_tex: TextureRect
var damage_dir_timer := 0.0
var damage_dir_source := Vector3.ZERO
var score_popup_label: Label
var score_popup_timer := 0.0
var reload_prompt_label: Label
var equip_hud_label: Label
var attach_hint_label: Label
var flash_overlay: ColorRect
var flash_blind_timer := 0.0
var concuss_timer := 0.0
var concuss_flash_timer := 0.0
var concuss_sway_t := 0.0
var equip_vm_nodes: Dictionary = {}
var equip_vm_anims: Dictionary = {}
var equip_wm_scenes: Dictionary = {}
var equip_active_slot := "" # "", "lethal", "tactical"
var equip_phase := "" # "", "putaway", "hold", "throw", "pullout"
var equip_phase_dur := 0.16
var equip_is_c4_detonate := false
var equip_cook_time := 0.0
var equip_hold_clip := ""
var equip_hold_seek := 0.0
var equip_anim_timer := 0.0
var knife_pickup_label: Label
var knife_pickup_hold := 0.0
var equip_release_timer := 0.0
var equip_released := false
var lethal_ammo := 1
var tactical_ammo := 2
var active_equipment: Array[Dictionary] = []
var ammo_label: Label
var ammo_count: Label
var ammo_reserve: Label
var equipped_name: Label
const PISTOLS := ["deagle", "coltanaconda", "beretta393", "fmg9", "p99", "cz75", "m1911"]
var last_pip_count := -1
var ammo_pips_box: HBoxContainer
var ammo_pips: Array[Control] = []
var score_left: Label
var score_right: Label
var score_caption: Label
var match_timer_label: Label
var match_time_left := float(LoadoutConfig.match_minutes * 60)
var prematch_active := false
var prematch_timer := 15.0
var prematch_class_picked := false
var prematch_last_sec := 16
var picker := preload("res://sunset/class_picker.gd").new()
var prematch_hud_box: VBoxContainer
var prematch_hud_num: Label
var prematch_music_player: AudioStreamPlayer = null
var prematch_tick_player: AudioStreamPlayer = null
const MW2_SPAWN_TRACKS := [
	"res://sunset/audio/mw2_ui/mw2_hz_mp_spawn_02.mp3",
	"res://sunset/audio/mw2_ui/mw2_hz_mp_spawn_03.mp3",
	"res://sunset/audio/mw2_ui/mw2_hz_mp_spawn_05.mp3",
	"res://sunset/audio/mw2_ui/mw2_hz_mp_spawn_09.mp3",
	"res://sunset/audio/mw2_ui/mw2_hz_mp_pgspawn_1.mp3",
	"res://sunset/audio/mw2_ui/mw2_hz_mp_nsspawn_1.mp3",
]
# BO2 Killstreaks (UAV = 3, Lightning Strike = 7, Swarm = 17, M.O.A.B. = 30 Nuclear)
var current_killstreak := 0
var gun_killstreak := 0
var streak_ready := {"uav": false, "lightning": false, "swarm": false, "moab": false}
var streak_hud_slots: Dictionary = {}
var streak_prog_fill: ColorRect = null
var moab_countdown := 0.0
var moab_last_sec := 10
var moab_audio := AudioStreamPlayer.new()
var moab_active := false
var moab_hud_box: VBoxContainer = null
var moab_hud_num: Label = null
# BO2 Medals system
var medal_queue: Array[Dictionary] = []
var medal_timer := 0.0
var medal_box: VBoxContainer = null
var medal_icon_rect: TextureRect = null
var medal_title_lbl: Label = null
var medal_sub_lbl: Label = null
var multikill_count := 0
var multikill_by_streak := false
var multikill_timer := 0.0
var first_blood_awarded := false
var uav_active_timer := 0.0
var uav_node: Node3D = null
var uav_audio: AudioStreamPlayer3D = null
var ls_tablet_open := false
var ls_tablet_panel: ColorRect
var ls_tablet_map: TextureRect
var ls_tablet_hint: Label
var ls_targets: Array[Vector3] = []
var ls_target_markers: Array[Control] = []
const FindGame = preload("res://sunset/find_game.gd")
const StreakPlay = preload("res://sunset/streak_play.gd")
var streaks: StreakPlay # what the killstreaks of everybody look like
var streak_uav_scene: PackedScene = null
var scav_pack_scene: PackedScene = null
var scav_packs: Array[Dictionary] = []
var scav_icon_rect: TextureRect
var scav_icon_timer := 0.0
var streak_vm_nodes: Dictionary = {}
var streak_vm_anims: Dictionary = {}
var streak_anim_key := ""
var streak_anim_phase := ""
var streak_anim_timer := 0.0
var streak_anim_beep_cd := 0.0
var player_score := 0
const Party = preload("res://sunset/party_modes.gd")
var game_mode := "tdm"
var party_stage := -1
const Infected = preload("res://sunset/infected.gd")
var infection: Infected # only in that mode
var party_equipped := {}

func goal_text() -> String:
	if game_mode == "chamber": return "MOST POINTS"
	if game_mode == "sticks": return "MOST POINTS"
	if game_mode == "gun": return "20 WEAPONS"
	if game_mode == "infected": return "SURVIVE"
	return "FIRST TO %d" % score_limit

func _party_loadout() -> void:
	party_stage = player_score
	if infection:
		infection.load_out()
		return
	LoadoutConfig.primary_weapon = "Crossbow" if game_mode == "sticks" else LoadoutConfig.get_weapon_def(Party.gun(player_score)).name
	if game_mode == "chamber": LoadoutConfig.primary_weapon = "Desert Eagle"
	# The weapon controller expects a second node. Keep it inaccessible in Gun Game.
	LoadoutConfig.secondary_weapon = "Ballistic Knife" if game_mode == "sticks" else "Desert Eagle"
	LoadoutConfig.primary_camo = "Default"
	LoadoutConfig.secondary_camo = "Default"
	LoadoutConfig.lethal_equip = "Throwing Knife" if game_mode == "sticks" else "None"
	LoadoutConfig.tactical_equip = "None"
	LoadoutConfig.perk1_equip = "Marathon"
	LoadoutConfig.perk2_equip = "None" # Party.PERKS lists what these modes give
	LoadoutConfig.perk3_equip = "None"
	if game_mode == "gun" and player_score+1 < Party.LADDER.size():
		_request_model(LoadoutConfig.get_weapon_def(Party.gun(player_score+1)).glb)

func _sync_stage() -> void:
	if game_mode != "gun" or party_stage == player_score or player_dead or killcam_active or player_score >= Party.LADDER.size(): return
	_party_loadout()
	_cancel_player_melee()
	ads_held = false
	ads_toggled = false
	ads_alpha = 0
	_equip_queued_class()

func _award_round(killer: BotActor) -> void:
	if killer:
		killer.ammo += 1
	elif not player_dead:
		ammo += 1
		weapon_ammo[0] = ammo

func _party_kill(killer: BotActor, victim: BotActor, source: String) -> void:
	if game_mode == "chamber": _award_round(killer)
	var score := Party.scores(game_mode,killer.points if killer else player_score,victim.points if victim else player_score,source)
	if killer:
		killer.points = score.x
	else:
		player_score = score.x
	if victim:
		victim.points = score.y
	else:
		player_score = score.y
	if game_mode == "gun" and score.x == Party.LADDER.size():
		match_winner = killer.bot_name if killer else "you"

# A knife swing of a bot takes time, so it can be seen coming and beaten. Yours lands about 0.2 s after the key.
const BOT_SWING := 0.66
const BOT_SWING_HIT := 0.35
const BOT_SWING_REST := 0.35
const BOT_REACH := 2.2

func _bot_swing(bot: BotActor) -> void:
	bot.melee_timer = BOT_SWING
	bot.melee_hit = BOT_SWING_HIT
	bot.melee_wait = BOT_SWING + BOT_SWING_REST
	bot.burst_left = 0
	_swing_effects(bot)


func _swing_effects(bot: BotActor) -> void:
	bot.torso_clip = ""
	_play_sfx_3d(["mw2_melee_h2h_knife_swing1", "mw2_melee_h2h_knife_swing2"].pick_random(), bot.body.position + Vector3.UP * 1.3, -3.0, 18.0, 3.0, 0.96, 1.04)


func _bot_faces(bot: BotActor, at: Vector3) -> bool:
	var way := at - bot.body.position
	way.y = 0.0
	return way.length() < 0.3 or (-bot.body.global_basis.z).dot(way.normalized()) > 0.5


func _bot_swing_hit(bot: BotActor) -> void:
	var other := bot.target_bot
	if other != null and other.alive:
		if bot.body.position.distance_to(other.body.position) <= BOT_REACH and _bot_faces(bot, other.body.position):
			_damage_bot(other, 100, false, bot, Vector3.ZERO, 4.2, Vector3.ZERO, false, "melee")
		return
	if player_dead or killcam_active or not _are_enemies(bot.team, 1) or bot.body.position.distance_to(actor.position) > BOT_REACH or not _bot_faces(bot, actor.position):
		return
	_play_sound(["mw2_melee_h2h_knife_slice1", "mw2_melee_h2h_knife_slice2"].pick_random(), -2.0, randf_range(0.96, 1.04))
	if online:
		online.bot_damage(bot.slot, -1, 100, false, true)
		return
	player_hp = maxi(0, player_hp - (100 if game_mode in Party.MODES else 50))
	player_hurt_timer = 0.35
	player_regen_delay = HEALTH_REGEN_DELAY
	player_regen_tick = 0.0
	_trigger_damage_indicator(bot.body.position)
	tally.hurt_by_enemy()
	if player_hp <= 0:
		_start_player_death(bot, "MELEE", false)


# The upper body's part of a swing, spread over the time the swing takes.
func _swing_torso(bot: BotActor, delta: float) -> void:
	if not bot.torso_clip.begins_with("pt_melee"):
		bot.torso_clip = "pt_melee_crouch_left2right" if bot.crouch else "pt_melee_left2right"
		bot.torso_time = 0.0
	if bot.torso_anim and bot.torso_anim.has_animation(bot.torso_clip):
		bot.torso_time += delta * bot.torso_anim.get_animation(bot.torso_clip).length / BOT_SWING


func _sync_bot_gun(b: BotActor) -> void:
	var key := _bot_weapon(b)
	if REPLAY_WEAPONS[b.replay_gun].key != key:
		b.replay_gun = REPLAY_WEAPONS.find(LoadoutConfig.get_weapon_def(key))
		b.ammo = _bot_clip(b)
		b.burst_left = 0
		b.reload_timer = 0
	b.aim = move_toward(b.aim,float(b.ads),get_physics_process_delta_time()*4.5)
	var arm := _bot_arm(b)
	b.replay_bits = int(b.ads) | int(arm.get("code",0)) << 16 | int(arm.get("camo",0)) << 26
	Online.equip_model(self,party_equipped,b.slot,b,b.replay_gun,int(arm.get("camo",0)),REPLAY_WEAPONS,int(arm.get("code",0)))
	Online.draw_knife(party_equipped.get(b.slot,{}),b,b.melee_timer > 0.0)

func _bot_weapon(b: BotActor) -> String:
	if game_mode == "chamber": return "deagle"
	if game_mode == "gun": return Party.gun(b.points)
	if game_mode == "sticks": return "crossbow" if (b.slot+b.kills)%2 == 0 else "bknife"
	return b.weapon

var kit_seed := randi() # online the server's, so every computer gives the bots the same classes

# Outside the party modes every bot has one random class for the whole match.
func _give_class(b: BotActor, seat: int) -> void:
	b.kit = infection.kit(b) if infection else BotClass.make(hash([kit_seed,seat]))

# Every life starts with the primary weapon of the class.
func _arm_bot(b: BotActor) -> void:
	if b.kit.is_empty(): _give_class(b, online.peers[b.slot] if online else b.slot)
	b.weapon = b.kit.primary.key
	for slot in ["primary","secondary"]: _request_model("res://sunset/cast/world/%s_world.glb" % b.kit[slot].key)

# The half of its class the bot is holding.
func _bot_arm(b: BotActor) -> Dictionary:
	if not Party.classes(game_mode): return {}
	for slot in ["primary","secondary"]:
		if b.kit.has(slot) and b.kit[slot].key == b.weapon: return b.kit[slot]
	return {}

func _bot_stats(b: BotActor) -> Dictionary:
	var arm := _bot_arm(b)
	return arm.stats if arm else LoadoutConfig.get_mw2_stats(_bot_weapon(b))

# This bot has nothing but its knife.
func _knife_only(b: BotActor) -> bool:
	return infection.has_knife(b) if infection else game_mode == "chamber" and b.ammo == 0

# The magazine is empty. In a fight it often draws the other weapon instead of reloading.
func _bot_empty(b: BotActor) -> void:
	b.burst_left = 0
	var arm := _bot_arm(b)
	var second: bool = arm and arm == b.kit.secondary
	if second or (arm and b.state == "engage" and randf() < 0.5):
		_bot_draw(b, "primary" if second else "secondary")
	else:
		b.reload_timer = _bot_reload_time(b)

# Take the other weapon in hand. It comes up with a full magazine.
func _bot_draw(b: BotActor, slot: String) -> void:
	b.weapon = b.kit[slot].key
	b.replay_gun = REPLAY_WEAPONS.find(LoadoutConfig.get_weapon_def(b.weapon))
	b.burst_left = 0
	b.draw_wait = 2.5
	b.reload_timer = 0.35 if perks.has(b,"sleight_of_hand") else 0.7

# Up close a sniper draws the second weapon, far away a shotgun does, and anybody may with a nearly empty magazine.
func _bot_choose(b: BotActor, away: float, delta: float) -> void:
	b.draw_wait = maxf(0.0, b.draw_wait - delta)
	var arm := _bot_arm(b)
	if arm.is_empty() or _knife_only(b) or b.draw_wait > 0.0 or b.reload_timer > 0.0 or b.burst_left > 0 or b.throw_timer > 0.0 or b.melee_timer > 0.0: return
	var fighting := b.state == "engage" or b.shoot_timer > 0.0
	if arm == b.kit.secondary:
		if not fighting: _bot_draw(b, "primary")
		return
	if not fighting or (b.kit.secondary.key == "rpg7" and away < 9.0): return
	var cat := Progress.weapon_class(b.weapon)
	var wrong := (cat == "SNIPER RIFLE" and away < 8.0) or (cat == "SHOTGUN" and away > 20.0 and Progress.weapon_class(b.kit.secondary.key) != "SHOTGUN")
	if wrong or b.ammo * 5 <= _bot_clip(b): _bot_draw(b, "secondary")

func _bot_clip(b: BotActor) -> int:
	if infection and infection.has_knife(b): return 0
	return 1 if game_mode == "chamber" else int(_bot_stats(b).get("clip_size",30))

func _bot_reload_time(b: BotActor) -> float:
	if game_mode == "chamber": return 0.0
	if not Party.classes(game_mode): return 2.15
	var st := _bot_stats(b)
	# Shotguns list the time for a single shell.
	return (2.6 if st.is_shotgun else clampf(float(st.reload_empty_time),1.6,5.0)) * (0.5 if perks.has(b,"sleight_of_hand") else 1.0)

# Shots per trigger pull, seconds between them, and the pause afterwards.
func _bot_trigger(b: BotActor) -> Array:
	var st := _bot_stats(b)
	var gap := float(st.get("fire_time",0.096))
	if game_mode == "chamber": return [1,gap,0.0]
	if not Party.classes(game_mode) or st.fire_type == "Full Auto": return [randi_range(3,5),gap,0.0]
	if st.fire_type == "3-Round Burst": return [3,gap,float(st.burst_delay)]
	# People do not fire these as fast as the weapon allows.
	if st.is_sniper: return [1,gap,maxf(gap,0.95)]
	if st.is_shotgun: return [1,gap,maxf(gap,0.45)]
	if FLIGHT_SCENES.has(b.weapon): return [1,gap,1.2]
	return [randi_range(2,4),maxf(gap,0.17),0.2]

var score_limit := 100
var allies_score := 0
var axis_score := 0
var match_winner := ""
var mode_ent_id := -1
# BO2 Nuketown flag_primary entities, trigger radii and angles.
const DOM_FLAG_DEFS := [
	{"label": "A", "pos": Vector3(-1406.5, -65.5, -342.5) * 0.0254, "radius": 160 * 0.0254, "yaw": 180},
	{"label": "B", "pos": Vector3(38.5, -68.5, -868.8) * 0.0254, "radius": 110 * 0.0254, "yaw": 270},
	{"label": "C", "pos": Vector3(1516.5, -64.8, -398.8) * 0.0254, "radius": 160 * 0.0254, "yaw": 0},
]
const FLAG_MODELS := [preload("res://sunset/flags/neutral.glb"), preload("res://sunset/flags/allies_1.glb"), preload("res://sunset/flags/axis_1.glb")]
var dom_flags: Array[Dictionary] = []
var dom_hud_root: Control
var dom_cap_box: PanelContainer
var dom_cap_label: Label
var dom_cap_bar: ColorRect
var fps_label: Label
var killfeed: VBoxContainer # kill_feed.gd

# Authentic BO2 _killcam.gsc Death Camera & Killcam Replay state
const KC_DEATH_SECONDS := 7.67
const KC_MAX_FRAMES := 2000 # 240 physics ticks/s plus event snapshots
const KC_DEATH_DELAY := 1.35 # BO2 _killcam.gsc death-to-killcam transition
var player_dead := false
var spectator = null

func _eliminated() -> bool:
	return game_mode == "chamber" and player_deaths >= Party.LIVES
var death_timer := 0.0
var waiting_after_replay := false
var death_killer: BotActor = null
var death_killer_pos := Vector3.ZERO
var death_weapon_name := "AN-94"
var death_headshot := false
var killcam_active := false
var kc_frames: Array[Dictionary] = []
var kc_pending_shots: Array[Dictionary] = []
var kc_play_frames: Array[Dictionary] = []
var kc_cursor := 0.0
var kc_last_int_frame := -1
var kc_hold_timer := 0.0
var kc_recoil := 0.0
var kc_models: Array[Node3D] = []
var kc_anims: Array[AnimationPlayer] = []
var kc_rigs: Array[Dictionary] = []
var kc_equipped := {}
var kc_operator_origin := Transform3D.IDENTITY
var kc_saved_third := false
var kc_death_played := false
var kc_hud_root: Control
var kc_death_banner: PanelContainer
var kc_death_banner_label: Label
var kc_title_label: Label
var kc_killer_label: Label
var kc_weapon_label: Label
var kc_skip_label: Label
var kc_progress_bar: ColorRect
var kc_you_marker: Control
var kc_vm: Node3D
var kc_vm_anim: AnimationPlayer
var kc_vm_muzzle: OmniLight3D
var kc_vm_ads_cache: Dictionary = {}
var kc_vm_ads := 0.0
var kc_vm_fire_t := 0.0
var kc_vm_muzzle_t := 0.0
var highlight := preload("res://sunset/highlight.gd").new()
var clip_duration := 0.0
var record_time := 0.0
var kc_views := {} # bot slot -> what that player saw lately, exactly as their computer sent it
var kc_track: Array = [] # the part that is being shown
var kc_life_time := 0.0
var kc_death_time := 0.0

const VIEW_SECONDS := 9.0

func keep_view(slot: int, pose: Array, at: float, fresh := false) -> void:
	if not finale.is_empty(): return
	var track: Array = kc_views.get_or_add(slot,[])
	if fresh or (track and track[-1].time >= at): track.clear()
	var bits := int(pose[6])
	track.append({"time":at,"eye":Vector3(pose[0],pose[1],pose[2])*0.01+Vector3.UP*clampf(pose[8]*0.01,0.35,1.8),
		"yaw":pose[3]*0.001,"pitch":pose[4]*0.001,"fov":(bits>>5&2047)*0.1,"aim":(bits>>31&127)*0.01})
	while track[0].time < at-VIEW_SECONDS: track.pop_front()

# Between two of those moments, or nothing when there are none from then.
static func view_at(track: Array, at: float) -> Dictionary:
	if track.is_empty() or at < track[0].time-0.15 or at > track[-1].time+0.4: return {}
	var i := track.size()-1
	while i > 0 and track[i].time > at: i -= 1
	var a: Dictionary = track[i]
	if i == track.size()-1 or at <= a.time: return a
	var b: Dictionary = track[i+1]
	var t: float = (at-a.time)/(b.time-a.time)
	if a.eye.distance_squared_to(b.eye) > 16.0: return a
	return {"eye":a.eye.lerp(b.eye,t),"yaw":lerp_angle(a.yaw,b.yaw,t),"pitch":lerpf(a.pitch,b.pitch,t),
		"fov":lerpf(a.fov,b.fov,t) if a.fov >= 1.0 and b.fov >= 1.0 else maxf(a.fov,b.fov),"aim":lerpf(a.aim,b.aim,t)}

# What others are told: the sights are down while the hands do something else.
func shown_aim() -> float:
	var busy := sprinting or on_ladder or swapping or reloading or mantling or stance == Stance.DIVE or player_melee_active or not equip_active_slot.is_empty()
	return 0.0 if busy else clampf(ads_alpha,0.0,1.0)


var minimap_clip: Control
var minimap_map_pivot: Control
var minimap_map_tex: TextureRect
var sweep_band: TextureRect
var sweep_phase := 0.0
var minimap_blips: Array[TextureRect] = []
var minimap_radar_overlay: Control
var minimap_radar_entries: Array[Dictionary] = []

var pause_open := false
var pause_root: Control
const Sheet = preload("res://sunset/menu_sheet.gd")
var pause_main_box := Sheet.new("MATCH IN PROGRESS","GAME MENU")
var pause_settings_box := Sheet.new("IN MATCH","SETTINGS")
var pause_fps: Button
var pause_class: Label
var change_button: Button
var queued_class := -1
var board := preload("res://sunset/match_board.gd").new()
var player_deaths := 0
var player_caps := 0
var match_hud: CanvasLayer
var last_eliminations := {}
var finale := {}
const FINISH_SECONDS := 2.0
const SCOREBOARD_SECONDS := 5.0
var finish_left := -1.0
var results_left := -1.0
var final_elapsed := 0.0
var final_fade := ColorRect.new()
var final_impact := false
var final_anim: AnimationPlayer
var final_gun: Node3D
var final_frame := -1
var recorded_fire := false
var replay_button: Button
var pause_aim_btn: Button
var sliders := preload("res://sunset/game_sliders.gd").new()
var player_fov := HIP_FOV
var mouse_sens_mult := 1.0
var aim_toggle_mode := false
var sprint_toggle_mode := false
var sprint_toggled := false
var sprint_prev_down := false
var pause_sprint_btn: Button
var pause_replay_btn: Button

var grenades: Array[Dictionary] = []

var extra_body_clips := {}
var torso_library: AnimationLibrary
var checked_scale_tracks := {}
var equipped_gear: Array = []
var equipped_guns: Array = []
var pending_models: Array[String] = []
var warm_models := {}
var effect_textures := {}

var shard_material: StandardMaterial3D
var scorch_material: StandardMaterial3D
var particle_materials := [{},{}]

func _particle_material(tex: Texture2D, additive: bool) -> StandardMaterial3D:
	var cache: Dictionary = particle_materials[int(additive)]
	if cache.has(tex): return cache[tex]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cache[tex] = mat
	return mat

func _prepare_effects() -> void:
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.albedo_color = Color(0.84, 0.93, 1.0, 0.85)
	smat.roughness = 0.08
	var sh_path := NUKETOWN_ASSETS_DIR + "glass_shatter.png"
	if ResourceLoader.exists(sh_path):
		smat.albedo_texture = _effect_texture(sh_path)
	shard_material = smat
	var scorch_path := NUKETOWN_ASSETS_DIR + "exp_scorch.png"
	smat = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	smat.albedo_texture = _effect_texture(scorch_path)
	smat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	scorch_material = smat
	for file in ResourceLoader.list_directory("res://assets/hud/medals/"):
		if file.ends_with(".png"): _effect_texture("res://assets/hud/medals/"+file)
	# Keep the first broken pane, vehicle explosion and grenade off the disk path.
	for key in ["exp_fire","exp_flame","exp_glow","exp_smoke","exp_spark"]:
		_effect_texture(NUKETOWN_ASSETS_DIR + key + ".png")
	for key in ["whitesmoke","glow_org","explosion_flash","exp_fireball_atlas","exp_spark","dark_smoke_atlas","emp_ring_wave","emp_distortion_ring","emp_explosion_flash"]:
		_effect_texture(MW3_FX + key + ".png")
	_get_soft_smoke_tex()

func _effect_texture(path: String) -> Texture2D:
	if not effect_textures.has(path):
		effect_textures[path] = load(path) if ResourceLoader.exists(path) else null
	return effect_textures[path]

# Keep only this match's models alive. Queue disk reads before the actions that need them.
func _request_model(path: String) -> void:
	if path.is_empty() or warm_models.has(path) or pending_models.has(path) or not ResourceLoader.exists(path):
		return
	if ResourceLoader.load_threaded_request(path,"PackedScene") == OK:
		pending_models.append(path)

func _warm_gear(lethal: Dictionary, tactical: Dictionary) -> void:
	for gear in [lethal,tactical]:
		_request_model(gear.get("vm_glb",""))
		_request_model(gear.get("wm_glb",""))

func _collect_models(wait := false) -> void:
	for i in range(pending_models.size()-1,-1,-1):
		var path := pending_models[i]
		if not wait and ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var model := ResourceLoader.load_threaded_get(path)
		warm_models[path]=model
		pending_models.remove_at(i)

func _prepare_actions() -> void:
	# Spread replay model setup across the countdown, away from the first killcam.
	for i in bots.size():
		if not prematch_active: break
		_replay_model(i)
		await get_tree().process_frame
		if not is_inside_tree(): return
	var queue := ["equip/mw2_knife_viewmodel","equip/frag_world","equip/bo2_scavenger_pack",
		"streaks/bo2_uav_viewmodel","streaks/bo2_uav","streaks/bo2_tablet_viewmodel",
		"streaks/bo2_fa38","streaks/bo2_bomb","streaks/bo2_swarm_viewmodel",
		"streaks/bo2_hk_drone","streaks/mw3_moab_viewmodel"].map(func(key): return "res://sunset/cast/%s.glb" % key)
	# What others throw and hold, for the moment it flies past and for killcams.
	for def in LoadoutConfig.LETHAL_EQUIPMENT + LoadoutConfig.TACTICAL_EQUIPMENT: queue.append_array([def.wm_glb, def.vm_glb])
	for path in queue:
		while not pending_models.is_empty():
			await get_tree().process_frame
			if not is_inside_tree(): return
		_request_model(path)
		while pending_models.has(path):
			await get_tree().process_frame
			if not is_inside_tree(): return
		await _show_once(path)
		if not is_inside_tree(): return
	var laser := Node3D.new()
	laser.position.z = -0.4
	laser.scale = Vector3.ONE * 0.0001
	cam.add_child(laser)
	_claymore_beams(laser)
	if ls_tablet_panel and not ls_tablet_open:
		ls_tablet_panel.modulate.a = 0.01
		ls_tablet_panel.show()
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree(): return
	laser.queue_free()
	if ls_tablet_panel:
		ls_tablet_panel.modulate.a = 1.0
		ls_tablet_panel.visible = ls_tablet_open


# Draws a model for two pictures, too small to see. Its graphics are ready from then on.
func _show_once(path: String) -> void:
	if DisplayServer.get_name() == "headless" or not warm_models.get(path): return
	var model := (warm_models[path] as PackedScene).instantiate() as Node3D
	model.process_mode = Node.PROCESS_MODE_DISABLED
	model.position.z = -0.4
	model.scale = Vector3.ONE * 0.0001
	for mesh in model.find_children("*","MeshInstance3D",true,false): mesh.extra_cull_margin = 3
	cam.add_child(model)
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(model): model.queue_free()

var nav_region: NavigationRegion3D
var nav_ready := false
var bot_vm: Object
var bot_host: RefCounted
var bots: Array[BotActor] = []
const TeamSpawns = preload("res://sunset/tdm_spawns.gd")
var team_spawns: TeamSpawns
var ffa_spawns: Array[Dictionary] = []
var ffa_deaths: Array[Dictionary] = []
var ffa_recent: Array[Dictionary] = []
var control_elapsed := 0.0
var player_last_spawn := -1
var bots_enabled := false
var bot_rank := 1
var bot_think_elapsed := 0.0
var bot_think_idx := 0
var bot_rest := false
var _skel_bone_cache: Dictionary = {}
const Online = preload("res://sunset/online_play.gd")
const Career = preload("res://sunset/career.gd")
const Progress = preload("res://sunset/progress.gd")
const ProgressPlay = preload("res://sunset/progress_play.gd")
const BotGear = preload("res://sunset/bot_gear.gd")
const BulletPath = preload("res://sunset/bullet_path.gd")
const BotClass = preload("res://sunset/bot_class.gd")
const RankBadge = preload("res://sunset/rank_badge.gd")
var solo_career: Career
var tally: ProgressPlay
var gear: BotGear
const ReplayHands = preload("res://sunset/replay_hands.gd")
var hands: ReplayHands
var solo_seconds := 0.0
var online: Online
const AttachmentPlay = preload("res://sunset/attachment_play.gd")
const WeaponDrops = preload("res://sunset/weapon_drops.gd")
const PerkPlay = preload("res://sunset/perk_play.gd")
const MELEE_RANGE := 2.45
var attach: AttachmentPlay
var drops: WeaponDrops
var perks: PerkPlay
var player_hp := MAX_HEALTH:
	set(value):
		if online and not online.applying:
			if value < player_hp:
				online.damage(-1,player_hp-value,false,1)
			return
		if match_winner.is_empty():
			player_hp = value
var player_veryhurt := false
var player_hurt_timer := 0.0
var player_regen_delay := 0.0
var player_regen_tick := 0.0
var hitmarker_timer := 0.0
var player_kills := 0

var move_cfg := {
	"moveSpeedScale": 0.95,
	"adsTransInTime": 0.25,
	"adsTransOutTime": 0.25,
	"adsZoomFov1": 50.0,
	"adsBobFactor": 0.7,
	"adsViewBobMult": 0.2,
	"dtpInTime": 0.15,
	"dtpLoopTime": 0.70,
	"dtpOutTime": 0.25,
	"sprintInTime": 0.20,
	"sprintLoopTime": 0.877,
	"sprintOutTime": 0.20,
	"swayLerpSpeed": 6.0,
}


var display_page := preload("res://sunset/display_panel.gd").new()

var original_step_limit := 0

func _ready() -> void:
	# At 240 Hz the default eight-step ceiling slows game time below 30 FPS.
	attach = AttachmentPlay.new(self)
	drops = WeaponDrops.new(self)
	perks = PerkPlay.new(self)
	tally = ProgressPlay.new(self)
	gear = BotGear.new(self)
	streaks = StreakPlay.new(self)
	hands = ReplayHands.new(self)
	original_step_limit = Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = maxi(original_step_limit,ceili(Engine.physics_ticks_per_second / 15.0))
	get_node("/root/VideoConfig").start()
	game_mode = LoadoutConfig.game_mode
	score_limit = LoadoutConfig.get_active_score_limit()
	bots_enabled = LoadoutConfig.bots_start_enabled and LoadoutConfig.bot_count > 0
	if not Online.pending.is_empty():
		online=Online.new(self)
	elif get_node("/root/VideoConfig").solo_find_game:
		solo_career = Career.new()
	# Matchmaking uses Regular regardless of the host's Custom Game selection.
	var matchmaking: bool = online.find_game if online else get_node("/root/VideoConfig").solo_find_game
	tally.counting = matchmaking
	bot_rank = DIFFICULTIES.find("Regular") if matchmaking else LoadoutConfig.bot_difficulty
	get_node("/root/VideoConfig").solo_find_game = false
	Profile.read()
	LoadoutConfig.load_tuning()
	LoadoutConfig.play_custom(not matchmaking)
	if game_mode in Party.MODES:
		if game_mode == "sticks": match_time_left = 300.0
		if game_mode == "infected":
			infection = Infected.new(self)
			match_time_left = Infected.MINUTES * 60.0
		_party_loadout()
	player_fov = LoadoutConfig.fov_deg
	mouse_sens_mult = clampf(LoadoutConfig.mouse_sens / 0.0022, 0.2, 3.0)
	aim_toggle_mode = LoadoutConfig.aim_toggle_mode
	sprint_toggle_mode = LoadoutConfig.sprint_toggle_mode
	LoadoutConfig.apply_audio_settings()
	for slot in [LoadoutConfig.primary_weapon,LoadoutConfig.secondary_weapon]:
		var def := LoadoutConfig.get_weapon_def(slot)
		if def.key not in ["an94","deagle"]:
			_request_model(def.glb)
			_request_model("res://sunset/cast/world/%s_world.glb" % def.key)
	_warm_attachments(LoadoutConfig.primary_weapon, LoadoutConfig.primary_attachments)
	_warm_gear(LoadoutConfig.get_lethal_def(),LoadoutConfig.get_tactical_def())
	if game_mode not in Party.MODES: _request_model("res://sunset/cast/streaks/mw3_moab_viewmodel.glb") # the largest one
	_load_movement_cfg()
	dress()
	spawn = actor.transform
	cam.near = 0.018
	cam.set_cull_mask_value(AttachmentPlay.HEAT_LAYER, false)
	actor.floor_max_angle = deg_to_rad(50.0)
	actor.floor_snap_length = 0.42
	actor.floor_constant_speed = true
	actor.safe_margin = 0.004
	for mesh in $Player/Operator.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = 2
		mesh.extra_cull_margin = 3
	_load_audio()
	_collect_models(true)
	_init_loadout_weapons()
	view_anim = an94_anim
	an94_node.visible = true
	deagle_node.visible = false
	_setup_animations()
	_init_equipment()
	_setup_muzzle_light()
	_prepare_effects()
	_setup_hud()
	_setup_pause_menu()
	_setup_prematch_ui()
	_setup_killstreak_tablet_ui()
	add_child(highlight)
	build_collision()
	_collect_player_clips()
	_build_windows()
	_setup_bots()
	if game_mode in ["tdm", "dom"]:
		team_spawns = TeamSpawns.new(game_mode == "dom")
		_place_starting_teams()
		call_deferred("_verify_team_starts")
	else:
		_init_ffa_spawns()
	if game_mode == "dom":
		_setup_domination_flags()
	perspective(false)
	var is_automated := ("--script" in OS.get_cmdline_args()) or DisplayServer.get_name().to_lower().contains("headless") or ("--sunset-export-test" in OS.get_cmdline_user_args())
	if is_automated and not online:
		_start_first_raise()
	else:
		_begin_prematch()
		_prepare_actions()
	if "--sunset-export-test" in OS.get_cmdline_user_args():
		_verify_export.call_deferred()


func _verify_export() -> void:
	for i in 270:
		await get_tree().process_frame
		if i > 90 and vm_loco == "idle":
			break
	print("Ready ",vm_loco," ",slot_defs[1].key)
	var ok := nav_ready and not move_cfg.is_empty() and match_hud != null
	if game_mode in Party.SOLO:
		ok = ok and bots.size() == 8 and ffa_spawns.size() >= 9 and team_spawns == null
	else:
		ok = ok and bots.size() == 11 and bots.filter(func(b): return b.team == 1).size() == 5
	ok = ok and score_limit == 85 and match_time_left > 410.0 and match_time_left <= 420.0
	ok = ok and not windows_list.is_empty() and not slot_stats[1].is_empty()
	ok = ok and sounds.has("bo1_crossbow_fire") and sounds.has("mw3_rpg7_fire")
	ok = ok and bot_vm != null and (game_mode != "dom" or dom_flags.size() == 3)
	if ok and game_mode == "ffa":
		if "--capture-ffa" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OS.get_executable_path().get_base_dir().path_join("ffa-check.png"))
		for i in 180:
			await get_tree().process_frame
		ok = match_hud.visible and match_time_left < 418 and bots.size() == 8
		if ok and "--verify-replay" in OS.get_cmdline_user_args():
			_save_elimination(null,bots[0])
			match_winner = "you"
			for i in 165:
				await get_tree().process_frame
			ok = clip_duration > 2.0 and highlight.index > 0 and highlight.view.visible
			ok = ok and highlight.clip.front().size == highlight._resolution()
			print("Recorded replay ", highlight.frame_size, " ",highlight.clip.size()," frames, ",clip_duration," seconds")
	elif ok:
		_start_weapon_switch()
		for i in 115:
			await get_tree().process_frame
		ok = active_weapon == 1 and ammo == 1
		_fire()
		ok = ok and projectiles.size() == 1
		for i in 280:
			await get_tree().process_frame
		ok = ok and ammo == 1 and reserve == 2
	print("Export check ", game_mode, " bots=", bots.size(), " nav=", nav_ready, " windows=", windows_list.size(), " audio=", sounds.size(), " ammo=", ammo, "/", reserve)
	if ok:
		print("PASS Sunset export ", game_mode)
	get_tree().quit(0 if ok else 1)


func _load_movement_cfg() -> void:
	if not FileAccess.file_exists(MOVE_CFG_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MOVE_CFG_PATH))
	if parsed is Dictionary:
		for k in parsed:
			move_cfg[k] = parsed[k]


func _sanitize_zero_scales(root_node: Node, anim_player: AnimationPlayer) -> void:
	var eps := Vector3(0.0001, 0.0001, 0.0001)
	for sk in root_node.find_children("*", "Skeleton3D", true, false):
		var skel := sk as Skeleton3D
		if skel == null:
			continue
		for bi in skel.get_bone_count():
			var rest := skel.get_bone_rest(bi)
			if rest.basis.get_scale().length_squared() < 0.000001:
				rest.basis = Basis.IDENTITY.scaled(eps)
				skel.set_bone_rest(bi, rest)
			if skel.get_bone_pose_scale(bi).length_squared() < 0.000001:
				skel.set_bone_pose_scale(bi, eps)
	if anim_player == null:
		return
	for clip in anim_player.get_animation_list():
		var anim := anim_player.get_animation(clip)
		if anim == null or checked_scale_tracks.has(anim.get_instance_id()):
			continue
		checked_scale_tracks[anim.get_instance_id()] = true
		for ti in anim.get_track_count():
			if anim.track_get_type(ti) != Animation.TYPE_SCALE_3D:
				continue
			for ki in anim.track_get_key_count(ti):
				var v: Vector3 = anim.track_get_key_value(ti, ki)
				if v.length_squared() < 0.000001:
					anim.track_set_key_value(ti, ki, eps)


func _load_extra_body_clips() -> void:
	if not extra_body_clips.is_empty():
		return
	# Generated by tools/bake_match_data.gd. Keep the source path for new builds.
	var path := "res://sunset/operator_clips.res"
	if not "--bake-match-data" in OS.get_cmdline_user_args() and ResourceLoader.exists(path):
		var library := load(path) as AnimationLibrary
		if library and not library.get_animation_list().is_empty():
			for key in library.get_animation_list():
				extra_body_clips[str(key)] = library.get_animation(key)
			return
	if ResourceLoader.exists(EXTRA_BODY_ANIMS_PATH):
		var packed := load(EXTRA_BODY_ANIMS_PATH) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if ap != null:
				for clip_name in ["pb_combatrun_back", "pb_combatrun_forward", "pb_combatrun_left", "pb_combatrun_right"]:
					if ap.has_animation(clip_name):
						var anim_copy := ap.get_animation(clip_name).duplicate() as Animation
						anim_copy.loop_mode = Animation.LOOP_LINEAR
						extra_body_clips[clip_name] = anim_copy
			inst.queue_free()
	if ResourceLoader.exists(MANTLE_ANIM_PATH):
		var mpacked := load(MANTLE_ANIM_PATH) as PackedScene
		if mpacked != null:
			var minst := mpacked.instantiate()
			var map := minst.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if map != null:
				for clip_name in map.get_animation_list():
					if clip_name != "RESET":
						var mcopy := map.get_animation(clip_name).duplicate() as Animation
						mcopy.loop_mode = Animation.LOOP_NONE
						extra_body_clips[clip_name] = mcopy
			minst.queue_free()
	if ResourceLoader.exists(SWITCH_ANIM_PATH):
		var spacked := load(SWITCH_ANIM_PATH) as PackedScene
		if spacked != null:
			var sinst := spacked.instantiate()
			var sap := sinst.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if sap != null:
				for clip_name in sap.get_animation_list():
					if clip_name != "RESET":
						var scopy := sap.get_animation(clip_name).duplicate() as Animation
						scopy.loop_mode = Animation.LOOP_NONE
						extra_body_clips[clip_name] = scopy
			sinst.queue_free()
	var throw_sources := [
		["res://assets/player/bot_animations/pt_01.glb", ["pt_grenade_stand_throw", "pt_crouch_grenade_throw", "pt_grenade_stand_prime", "pt_grenade_crouch_prime", "pt_grenade_prone_prime"]],
		["res://assets/player/bot_animations/pt_03.glb", ["pt_prone_grenade_throw"]],
		["res://assets/player/bot_animations/pt_04.glb", ["pt_tomahawk_stand_throw", "pt_tomahawk_crouch_throw", "pt_tomahawk_prone_throw"]],
	]
	for src in throw_sources:
		var tp_path: String = str(src[0])
		if ResourceLoader.exists(tp_path):
			var tpacked := load(tp_path) as PackedScene
			if tpacked != null:
				var tinst := tpacked.instantiate()
				var tap := tinst.find_child("AnimationPlayer", true, false) as AnimationPlayer
				if tap != null:
					for clip_name in src[1]:
						if tap.has_animation(clip_name):
							var tcopy := tap.get_animation(clip_name).duplicate() as Animation
							tcopy.loop_mode = Animation.LOOP_NONE
							extra_body_clips[clip_name] = tcopy
				tinst.queue_free()
	for file: String in ["pb_01", "pb_03", "pb_05", "pt_01", "pt_02"]:
		var source := "res://assets/player/bot_animations/%s.glb" % file
		if not ResourceLoader.exists(source):
			continue
		var both := (load(source) as PackedScene).instantiate()
		var clips := both.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for clip: String in PAIR_POSES.values() + PAIR_ARMS.values():
			if clips.has_animation(clip):
				var moves := clips.get_animation(clip).duplicate() as Animation
				# These files hold the left grip relative to its resting place. The right one is already settled.
				for i in moves.get_track_count():
					if moves.track_get_type(i) == Animation.TYPE_POSITION_3D and str(moves.track_get_path(i)).ends_with(":tag_weapon_left"):
						for k in moves.track_get_key_count(i):
							moves.track_set_key_value(i, k, moves.track_get_key_value(i, k) + LEFT_GRIP_REST)
				extra_body_clips[clip] = moves
		both.free()


func _inject_extra_body_clips(anim_player: AnimationPlayer) -> void:
	if anim_player == null or extra_body_clips.is_empty():
		return
	var lib := anim_player.get_animation_library("")
	if lib == null:
		lib = AnimationLibrary.new()
		anim_player.add_animation_library("", lib)
	for clip_name in extra_body_clips:
		if not lib.has_animation(clip_name):
			lib.add_animation(clip_name, extra_body_clips[clip_name])


func _configure_body_loops(anim_player: AnimationPlayer) -> void:
	if anim_player == null:
		return
	_inject_extra_body_clips(anim_player)
	for clip in anim_player.get_animation_list():
		if clip != "RESET":
			var is_loop: bool = clip in [
				"stand_alert", "stand_ads", "run_forward", "pb_sprint",
				"pb_stand_alert_pistol", "pb_stand_ads_pistol", "pb_crouch_ads_pistol", "pb_sprint_pistol",
				"pb_prone_aim_ads_pistol", "pb_combatrun_left_loop_pistol", "pb_combatrun_right_loop_pistol",
				"pb_combatrun_back", "pb_combatrun_forward", "pb_combatrun_left", "pb_combatrun_right",
				"pb_stand_shoot_walk_left", "pb_stand_shoot_walk_right",
				"pb_crouch_alert", "pb_crouch_ads", "pb_crouch_run_forward", "pb_crouch_run_back",
				"pb_crouch_run_left", "pb_crouch_run_right", "pb_crouch_shoot_run_left", "pb_crouch_shoot_run_right",
				"pb_prone_aim", "pb_prone_aim_ads", "pb_prone_crawl", "pb_prone_crawl_back",
				"pb_prone_crawl_left", "pb_prone_crawl_right", "pb_dive_prone",
			] or (clip in PAIR_POSES.values() and clip != "pb_dw_standjump_takeoff")
			anim_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if is_loop else Animation.LOOP_NONE


func _create_torso_anim(visual: Node, base_anim: AnimationPlayer) -> AnimationPlayer:
	if visual == null or base_anim == null:
		return null
	var skel := visual.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return null
	# Collect upper-body bones (j_spinelower and all its descendants: spine, arms, hands, neck, head, weapon)
	var upper_bones := {}
	var spine_idx := skel.find_bone("j_spinelower")
	if spine_idx < 0:
		return null
	var stack: Array[int] = [spine_idx]
	while not stack.is_empty():
		var bi: int = stack.pop_back()
		upper_bones[skel.get_bone_name(bi)] = true
		for child_idx in skel.get_bone_children(bi):
			stack.append(child_idx)

	var torso := AnimationPlayer.new()
	torso.name = "TorsoAnimationPlayer"
	base_anim.get_parent().add_child(torso)
	torso.root_node = base_anim.root_node
	torso.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# All operators use the same rig. Playback state stays on each AnimationPlayer.
	if torso_library:
		torso.add_animation_library("",torso_library)
		return torso
	var lib := AnimationLibrary.new()
	var pt_clips: Array[String] = [
		"pt_reload_stand_rifle", "pt_reload_crouch_rifle", "pt_reload_prone_auto",
		"pt_reload_stand_pistol", "pt_reload_crouch_pistol", "pt_reload_prone_pistol",
		"pt_stand_shoot_ads", "pt_crouch_shoot_ads", "pt_prone_ads_shoot",
		"pt_stand_shoot_ads_pistol", "pt_crouch_shoot_ads_pistol", "pt_prone_ads_shoot_pistol",
		"pt_rifle_stand_putaway", "pt_rifle_stand_raise",
		"pt_rifle_crouch_putaway", "pt_rifle_crouch_raise",
		"pt_rifle_prone_putaway", "pt_rifle_prone_raise",
		"pt_pistol_stand_putaway", "pt_pistol_stand_raise",
		"pt_pistol_crouch_putaway", "pt_pistol_crouch_raise",
		"pt_pistol_prone_putaway", "pt_pistol_prone_raise",
		"pt_grenade_stand_throw", "pt_crouch_grenade_throw", "pt_prone_grenade_throw",
		"pt_grenade_stand_prime", "pt_grenade_crouch_prime", "pt_grenade_prone_prime",
		"pt_tomahawk_stand_throw", "pt_tomahawk_crouch_throw", "pt_tomahawk_prone_throw",
		"pt_melee_left2right", "pt_melee_crouch_left2right", "pt_stand_flinch_forward",
	]
	for clip: String in PAIR_ARMS.values():
		if clip not in pt_clips:
			pt_clips.append(clip)
	for clip_name in pt_clips:
		if not base_anim.has_animation(clip_name):
			continue
		var dup := base_anim.get_animation(clip_name).duplicate() as Animation
		dup.loop_mode = Animation.LOOP_NONE
		# Strip all lower-body / leg / pelvis / root tracks so legs stay driven by base_anim
		for ti in range(dup.get_track_count() - 1, -1, -1):
			var p := str(dup.track_get_path(ti))
			var bone_name := p.get_slice(":", 1)
			if not upper_bones.has(bone_name):
				dup.remove_track(ti)
			elif clip_name.begins_with("pt_melee") and bone_name in ["j_neck", "j_head"] and dup.track_get_type(ti) == Animation.TYPE_POSITION_3D:
				dup.remove_track(ti) # counted from the resting place, which pulled the head into the chest
		lib.add_animation(clip_name, dup)
	torso_library = lib
	torso.add_animation_library("", lib)
	return torso


func _apply_torso_overlay(torso: AnimationPlayer, clip: String, t: float) -> void:
	if torso == null or clip.is_empty() or not torso.has_animation(clip):
		return
	var dur := torso.get_animation(clip).length
	if torso.current_animation != clip:
		torso.play(clip, 0.0, 0.0)
	torso.seek(clampf(t, 0.0, maxf(dur - 0.001, 0.0)), true)


const LEFT_GRIP_REST := Vector3(-9.4655, 40.1549, -23.4287)

# The same moves with a gun in each hand.
const PAIR_POSES := {
	"stand_alert": "pb_dw_botharms_idle_v1", "stand_ads": "pb_dw_botharms_idle_v1", "run_forward": "pb_dw_run_forward",
	"pb_combatrun_forward": "pb_dw_run_forward", "pb_combatrun_back": "pb_dw_run_back",
	"pb_combatrun_left": "pb_dw_run_left", "pb_combatrun_right": "pb_dw_run_right",
	"pb_stand_shoot_walk_left": "pb_dw_run_left", "pb_stand_shoot_walk_right": "pb_dw_run_right", "pb_sprint": "pb_dw_sprint",
	"pb_standjump_takeoff": "pb_dw_standjump_takeoff", "pb_dive_prone": "pb_dw_dive_prone",
	"pb_crouch_alert": "pb_crouch_dw_idle_v1", "pb_crouch_ads": "pb_crouch_dw_idle_v1",
	"pb_crouch_run_forward": "pb_crouch_dw_run_forward", "pb_crouch_run_back": "pb_crouch_dw_run_back",
	"pb_crouch_run_left": "pb_crouch_dw_run_left", "pb_crouch_run_right": "pb_crouch_dw_run_right",
	"pb_crouch_shoot_run_left": "pb_crouch_dw_run_left", "pb_crouch_shoot_run_right": "pb_crouch_dw_run_right",
	"pb_prone_aim": "pb_prone_dw_idle_v1", "pb_prone_aim_ads": "pb_prone_dw_idle_v1", "pb_prone_crawl": "pb_prone_dw_crawl_forward",
	"pb_prone_crawl_back": "pb_prone_dw_crawl_back", "pb_prone_crawl_left": "pb_prone_dw_crawl_left", "pb_prone_crawl_right": "pb_prone_dw_crawl_right",
	"pb_stand_alert_pistol": "pb_dw_botharms_idle_v1", "pb_stand_ads_pistol": "pb_dw_botharms_idle_v1", "pb_sprint_pistol": "pb_dw_sprint",
	"pb_combatrun_left_loop_pistol": "pb_dw_run_left", "pb_combatrun_right_loop_pistol": "pb_dw_run_right",
	"pb_crouch_ads_pistol": "pb_crouch_dw_idle_v1", "pb_prone_aim_ads_pistol": "pb_prone_dw_idle_v1",
}
const PAIR_ARMS := {
	"pt_reload_stand_rifle": "pt_dw_botharms_reload", "pt_reload_crouch_rifle": "pt_crouch_dw_botharms_reload", "pt_reload_prone_auto": "pt_prone_dw_botharms_reload",
	"pt_stand_shoot_ads": "pt_dw_botharms_fire", "pt_crouch_shoot_ads": "pt_crouch_dw_botharms_fire", "pt_prone_ads_shoot": "pt_prone_dw_botharms_fire",
	"pt_rifle_stand_putaway": "pt_dw_full_putaway", "pt_rifle_stand_raise": "pt_dw_full_pullout",
	"pt_rifle_crouch_putaway": "pt_crouch_dw_putaway", "pt_rifle_crouch_raise": "pt_crouch_dw_raise",
	"pt_rifle_prone_putaway": "pt_prone_dw_putaway", "pt_rifle_prone_raise": "pt_prone_dw_raise",
	"pt_reload_stand_pistol": "pt_dw_botharms_reload", "pt_reload_crouch_pistol": "pt_crouch_dw_botharms_reload", "pt_reload_prone_pistol": "pt_prone_dw_botharms_reload",
	"pt_stand_shoot_ads_pistol": "pt_dw_botharms_fire", "pt_crouch_shoot_ads_pistol": "pt_crouch_dw_botharms_fire", "pt_prone_ads_shoot_pistol": "pt_prone_dw_botharms_fire",
	"pt_pistol_stand_putaway": "pt_dw_full_putaway", "pt_pistol_stand_raise": "pt_dw_full_pullout",
	"pt_pistol_crouch_putaway": "pt_crouch_dw_putaway", "pt_pistol_crouch_raise": "pt_crouch_dw_raise",
	"pt_pistol_prone_putaway": "pt_prone_dw_putaway", "pt_pistol_prone_raise": "pt_prone_dw_raise",
}

func _pair_arms() -> void:
	var clip: String = PAIR_ARMS.get(player_torso_clip, "")
	if player_torso_anim and player_torso_anim.has_animation(clip) and player_torso_anim.has_animation(player_torso_clip):
		player_torso_time *= player_torso_anim.get_animation(clip).length / player_torso_anim.get_animation(player_torso_clip).length
		player_torso_clip = clip


func _pick_body_anim(local_vel: Vector3, cur_stance: int, is_sprinting: bool, is_ads: bool, is_shooting: bool, _is_reloading: bool, on_floor: bool, is_pistol: bool = false) -> String:
	var horiz_spd := Vector2(local_vel.x, local_vel.z).length()
	var moving := horiz_spd > 0.25
	var strafe_dominant := absf(local_vel.x) > absf(local_vel.z) * 0.85

	if cur_stance == Stance.DIVE:
		return "pb_dive_prone"
	if not on_floor and cur_stance == Stance.STAND:
		return "pb_standjump_takeoff"

	if cur_stance == Stance.PRONE:
		if moving:
			if strafe_dominant:
				return "pb_prone_crawl_right" if local_vel.x > 0.0 else "pb_prone_crawl_left"
			return "pb_prone_crawl_back" if local_vel.z > 0.0 else "pb_prone_crawl"
		if is_pistol:
			return "pb_prone_aim_ads_pistol"
		return "pb_prone_aim_ads" if (is_ads or is_shooting) else "pb_prone_aim"

	if cur_stance == Stance.CROUCH:
		if moving:
			if strafe_dominant:
				if is_ads or is_shooting:
					return "pb_crouch_shoot_run_right" if local_vel.x > 0.0 else "pb_crouch_shoot_run_left"
				return "pb_crouch_run_right" if local_vel.x > 0.0 else "pb_crouch_run_left"
			return "pb_crouch_run_back" if local_vel.z > 0.0 else "pb_crouch_run_forward"
		if is_pistol:
			return "pb_crouch_ads_pistol"
		return "pb_crouch_ads" if (is_ads or is_shooting) else "pb_crouch_alert"

	if moving:
		if is_sprinting and local_vel.z < -0.5:
			return "pb_sprint_pistol" if is_pistol else "pb_sprint"
		if strafe_dominant:
			if is_pistol:
				return "pb_combatrun_right_loop_pistol" if local_vel.x > 0.0 else "pb_combatrun_left_loop_pistol"
			if is_ads or is_shooting:
				return "pb_stand_shoot_walk_right" if local_vel.x > 0.0 else "pb_stand_shoot_walk_left"
			return "pb_combatrun_right" if local_vel.x > 0.0 else "pb_combatrun_left"
		if local_vel.z > 0.25:
			return "pb_combatrun_back"
		return "run_forward"

	if is_pistol:
		return "pb_stand_ads_pistol" if (is_ads or is_shooting) else "pb_stand_alert_pistol"
	return "stand_ads" if (is_ads or is_shooting) else "stand_alert"


# A weapon taken from the ground replaces that slot until the next life. The saved class stays as it is.
var carried: Array[Dictionary] = [{}, {}]

func _carry(idx: int) -> Dictionary:
	if carried[idx]:
		return carried[idx]
	if idx == 0:
		return {"name": LoadoutConfig.primary_weapon, "camo": LoadoutConfig.primary_camo, "parts": LoadoutConfig.primary_attachments, "limit": LoadoutConfig.ATTACHMENT_LIMITS.primary}
	return {"name": LoadoutConfig.secondary_weapon, "camo": LoadoutConfig.secondary_camo, "parts": LoadoutConfig.secondary_attachments, "limit": LoadoutConfig.ATTACHMENT_LIMITS.secondary}

func _gun_selection() -> Array:
	return [_carry(0).name,_carry(1).name,_carry(0).camo,_carry(1).camo,attach.chosen(0),attach.chosen(1)]

# The weapon in a slot as it would lie on the ground. Rounds under the barrel are kept apart.
func _held_gun(idx: int) -> Dictionary:
	var rounds := [ammo, reserve] if idx == active_weapon else [weapon_ammo[idx], weapon_reserve[idx]]
	var under: Array = attach.slots[idx].get("stowed", [0, 0]).duplicate()
	if attach.is_under(idx):
		var other := rounds
		rounds = under
		under = other
	return {"key": slot_defs[idx].key, "camo": _carry(idx).camo, "parts": attach.fitted(idx).duplicate(),
		"mag": rounds[0], "reserve": rounds[1], "under": under}

func _hold_gun(idx: int, gun: Dictionary) -> void:
	var other := 1 - idx
	attach.put_away(idx)
	var kept := attach.slots[other]
	var rounds := [weapon_ammo[other], weapon_reserve[other]]
	var flying := attach.rounds.duplicate()
	attach.rounds.clear()
	carried[idx] = {"name": LoadoutConfig.get_weapon_def(gun.key).name, "camo": gun.camo, "parts": gun.parts, "limit": 2}
	ads_toggled = false
	ads_held = false
	ads_alpha = 0.0
	sprinting = false
	burst_pending = 0
	burst_count = 0
	vm_fire_timer = 0.0
	shot_timer = 0.0
	_rebuild_guns()
	attach.rounds.assign(flying)
	attach.slots[other].stowed = kept.stowed
	attach.slots[other].in_left = kept.in_left
	if kept.flipped or kept.fire:
		attach.slots[other].flipped = kept.flipped
		attach.slots[other].fire = kept.fire
		attach._apply(other)
	weapon_ammo[other] = rounds[0]
	weapon_reserve[other] = rounds[1]
	weapon_ammo[idx] = mini(int(gun.mag), _slot_clip_size(idx))
	weapon_reserve[idx] = int(gun.reserve)
	if gun.get("under", []):
		attach.slots[idx].stowed = gun.under.duplicate()
	active_weapon = idx
	ammo = weapon_ammo[idx]
	reserve = weapon_reserve[idx]
	perspective(third)
	swapping = true
	swap_target = idx
	_raise_weapon()

func _init_loadout_weapons() -> void:
	equipped_guns = _gun_selection()
	slot_defs.clear()
	slot_stats.clear()
	var prim_def := LoadoutConfig.get_weapon_def(_carry(0).name)
	var sec_def := LoadoutConfig.get_weapon_def(_carry(1).name)
	slot_defs.append(prim_def)
	slot_defs.append(sec_def)
	slot_stats.append(LoadoutConfig.get_mw2_stats(str(prim_def["key"])))
	slot_stats.append(LoadoutConfig.get_mw2_stats(str(sec_def["key"])))

	# Reuse the scene defaults on first load. Subsequent spawns may change either slot.
	for idx in 2:
		var def: Dictionary = slot_defs[idx]
		var old := an94_node if idx == 0 else deagle_node
		if is_instance_valid(old) and not old.is_queued_for_deletion():
			if def.key == ("an94" if idx == 0 else "deagle"):
				continue
			old.hide()
			old.queue_free()
		var inst := (load(def.glb) as PackedScene).instantiate() as Node3D
		inst.rotation_degrees = Vector3(0,90,0)
		cam.add_child(inst)
		if idx == 0:
			an94_node = inst
			an94_anim = inst.find_child("AnimationPlayer",true,false)
		else:
			deagle_node = inst
			deagle_anim = inst.find_child("AnimationPlayer",true,false)
	attach.mount(0, an94_node, an94_anim)
	attach.mount(1, deagle_node, deagle_anim)
	for idx in 2:
		slot_stats[idx] = attach.stats(idx)

	for wn in [an94_node, deagle_node]:
		if wn == null:
			continue
		for mesh in wn.find_children("*", "MeshInstance3D", true, false):
			var mi := mesh as MeshInstance3D
			if mi == null or mi.has_meta("attachment"):
				continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 3
			var mn: String = mi.name.to_lower()
			if "silencer" in mn or "suppressor" in mn or "knife" in mn or "bolo" in mn or "usp" in mn:
				mi.visible = false
			# Fix MW2 optic lenses (clear glass) and red dot reticles (glowing unshaded additive red, e.g. TAR-21 MARS sight)
			if mi.mesh != null:
				for s in mi.mesh.get_surface_count():
					var orig := mi.mesh.surface_get_material(s)
					if orig == null:
						continue
					var mlow := orig.resource_name.to_lower()
					if "red_dot" in mlow or "red_cross" in mlow or "reticle" in mlow:
						var rmat := StandardMaterial3D.new()
						rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
						rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
						rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
						rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
						rmat.albedo_color = Color(1.0, 0.14, 0.06, 1.0)
						if orig is StandardMaterial3D and orig.albedo_texture != null:
							rmat.albedo_texture = orig.albedo_texture
							# As much smaller as the marks of the attachments.
							rmat.texture_repeat = false
							rmat.uv1_scale = Vector3.ONE / 0.62
							rmat.uv1_offset = Vector3(0.5, 0.5, 0.0) * (1.0 - 1.0 / 0.62)
						mi.set_surface_override_material(s, rmat)
					elif "lens" in mlow or "lense" in mlow:
						var lmat := StandardMaterial3D.new()
						lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						lmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
						lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
						lmat.albedo_color = Color(0.35, 0.55, 0.65, 0.14)
						lmat.roughness = 0.06
						lmat.metallic = 0.15
						mi.set_surface_override_material(s, lmat)

	Camo.paint(an94_node, prim_def["camo_filter"], _carry(0).camo)
	Camo.paint(deagle_node, sec_def["camo_filter"], _carry(1).camo)

	weapon_ammo = [1,0] if game_mode == "chamber" else [0,0] if infection and infection.has_knife(null) else [_slot_clip_size(0), _slot_clip_size(1)]
	weapon_reserve = [0,0] if game_mode == "chamber" or (infection and infection.has_knife(null)) else [_slot_start_ammo(0), _slot_start_ammo(1)]
	ammo = weapon_ammo[0]
	reserve = weapon_reserve[0]
	_setup_ads_anim_cache()
	_setup_third_person_weapons()
	_setup_special_viewmodel(str(prim_def.key),an94_node,an94_anim)
	_setup_special_viewmodel(str(sec_def.key),deagle_node,deagle_anim)


var rpg_roughness: Texture2D

func _finish_rpg_surface(mesh: MeshInstance3D) -> void:
	if mesh.get_surface_override_material(0) != null:
		return # Keep custom camos.
	var source := mesh.mesh.surface_get_material(0) as StandardMaterial3D
	if source == null:
		return
	if rpg_roughness == null:
		var gloss := preload("res://assets/fx/mw3/rpg_gloss.png").get_image()
		if gloss.is_compressed():
			gloss.decompress()
		gloss.convert(Image.FORMAT_L8)
		var data := gloss.get_data()
		for i in data.size():
			data[i] = clampi(205 - data[i], 65, 205)
		var rough := Image.create_from_data(gloss.get_width(), gloss.get_height(), false, Image.FORMAT_L8, data)
		rough.generate_mipmaps()
		rpg_roughness = ImageTexture.create_from_image(rough)
	var finish := source.duplicate() as StandardMaterial3D
	finish.roughness_texture = rpg_roughness
	finish.roughness = 1.0
	finish.metallic = 0.18
	# A subtle fill preserves the original surface color in deep shadow.
	finish.emission_enabled = true
	finish.emission_texture = finish.albedo_texture
	finish.emission = Color.BLACK
	finish.emission_energy_multiplier = 0.48
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mesh.set_surface_override_material(0, finish)


func _setup_special_viewmodel(key: String, model: Node3D, anim: AnimationPlayer) -> void:
	if not FLIGHT_SCENES.has(key):
		return
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	anim.play("idle")
	anim.advance(0.0)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var material := mesh.mesh.surface_get_material(0)
		if material == null:
			continue
		var mat_name := material.resource_name
		if key == "crossbow" and ("explosive_arrow" in mat_name or ("weapon_crossbow" in mat_name and mesh.mesh.get_aabb().size.x > 15 and mesh.mesh.get_aabb().size.z < 2)):
			loaded_parts.append(mesh)
		if key == "rpg7" and "rpg7" in mat_name:
			if mesh.mesh.get_aabb().size.x < 30:
				loaded_parts.append(mesh)
			_finish_rpg_surface(mesh)
		if key == "bknife" and "sog_knife" in mat_name:
			# Rebind the existing offhand mesh to the animated palm.
			var arrays := mesh.mesh.surface_get_arrays(0)
			arrays[Mesh.ARRAY_BONES] = null
			arrays[Mesh.ARRAY_WEIGHTS] = null
			var rigid := ArrayMesh.new()
			rigid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			rigid.surface_set_material(0, material)
			var grip := BoneAttachment3D.new()
			skel.add_child(grip)
			grip.bone_name = "j_wrist_le"
			var hand := skel.get_bone_global_pose(skel.find_bone("j_wrist_le"))
			var index := skel.get_bone_global_pose(skel.find_bone("j_index_le_1")).origin
			var pinky := skel.get_bone_global_pose(skel.find_bone("j_pinky_le_1")).origin
			var center := hand.origin.lerp((index + pinky) * 0.5, 0.74)
			var axis := (pinky - index).normalized()
			var up := axis.cross((center - hand.origin).normalized()).normalized()
			var basis := Basis(axis, up, axis.cross(up)).scaled(Vector3.ONE * hand.basis.x.length())
			var knife := MeshInstance3D.new()
			knife.mesh = rigid
			knife.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			grip.add_child(knife)
			knife.transform = hand.affine_inverse() * Transform3D(basis, center - basis * Vector3(0, 0, mesh.mesh.get_aabb().get_center().z))
			mesh.visible = false
	if key == "bknife":
		var anchor := BoneAttachment3D.new()
		skel.add_child(anchor)
		anchor.bone_name = "tag_clip"
		var blade := (FLIGHT_SCENES[key] as PackedScene).instantiate() as Node3D
		anchor.add_child(blade)
		blade.rotation.x = PI * 0.5
		loaded_parts.append(blade)


func _extract_ads_tracks(anim: Animation, skel: Skeleton3D) -> Array[Dictionary]:
	var tracks: Array[Dictionary] = []
	if anim == null or skel == null:
		return tracks
	for ti in range(anim.get_track_count()):
		var ttype := anim.track_get_type(ti)
		if ttype != Animation.TYPE_POSITION_3D and ttype != Animation.TYPE_ROTATION_3D:
			continue
		var tp := anim.track_get_path(ti)
		if tp.get_subname_count() == 0:
			continue
		var bname := String(tp.get_subname(0))
		var bidx := skel.find_bone(bname)
		if bidx < 0:
			continue
		var kcnt := anim.track_get_key_count(ti)
		if kcnt <= 0:
			continue
		var moves := kcnt > 1
		if not moves:
			# Single-key track: keep only if it actually differs from bone rest pose
			var rest := skel.get_bone_rest(bidx)
			if ttype == Animation.TYPE_POSITION_3D:
				moves = anim.position_track_interpolate(ti, 0.0).distance_to(rest.origin) > 0.001
			else:
				var rq := rest.basis.orthonormalized().get_rotation_quaternion() if absf(rest.basis.determinant()) > 1e-8 else Quaternion.IDENTITY
				moves = absf(anim.rotation_track_interpolate(ti, 0.0).dot(rq)) < 0.9999
		if moves:
			tracks.append({"track": ti, "bone": bidx, "type": ttype})
	return tracks


func _setup_ads_anim_cache() -> void:
	ads_anim_active = [false, false]
	ads_anim_cache = [_ads_cache(an94_node, an94_anim), _ads_cache(deagle_node, deagle_anim)]


func _ads_cache(wn: Node3D, ap: AnimationPlayer) -> Dictionary:
	if wn == null or ap == null:
		return {}
	# Ensure AnimationPlayer always evaluates BEFORE walk.gd._process() applies the ADS overlay
	ap.process_priority = -10
	var skel: Skeleton3D = wn.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return {}
	var up_anim: Animation = ap.get_animation("ads_up") if ap.has_animation("ads_up") else null
	var dn_anim: Animation = ap.get_animation("ads_down") if ap.has_animation("ads_down") else null
	var up_tracks := _extract_ads_tracks(up_anim, skel)
	var dn_tracks := _extract_ads_tracks(dn_anim, skel)
	var rest_bones: Array[Dictionary] = []
	var seen := {}
	for tr in up_tracks + dn_tracks:
		var bidx: int = tr["bone"]
		if not seen.has(bidx):
			seen[bidx] = true
			var rest := skel.get_bone_rest(bidx)
			rest_bones.append({"bone": bidx, "pos": rest.origin, "rot": rest.basis.get_rotation_quaternion()})
	return {
		"skel": skel,
		"up_anim": up_anim,
		"dn_anim": dn_anim,
		"up_tracks": up_tracks,
		"dn_tracks": dn_tracks,
		"rest_bones": rest_bones,
	}


func _rest_ads_bones(slot: int) -> void:
	if slot >= ads_anim_cache.size() or ads_anim_cache[slot].is_empty():
		return
	var skel: Skeleton3D = ads_anim_cache[slot].skel
	for rb in ads_anim_cache[slot].rest_bones:
		skel.set_bone_pose_position(rb.bone, rb.pos)
		skel.set_bone_pose_rotation(rb.bone, rb.rot)
	ads_anim_active[slot] = false


# Where the aiming bones are right now.
func _ads_pose(slot: int) -> Dictionary:
	var pose := {}
	if slot < ads_anim_cache.size() and not ads_anim_cache[slot].is_empty():
		var skel: Skeleton3D = ads_anim_cache[slot].skel
		for rb in ads_anim_cache[slot].rest_bones:
			pose[rb.bone] = [skel.get_bone_pose_position(rb.bone), skel.get_bone_pose_rotation(rb.bone)]
	return pose


func _apply_ads_animation() -> void:
	if (killcam_active or (not finale.is_empty() and finale.get("k",-1) >= 0)) and kc_vm != null and not kc_vm_ads_cache.is_empty():
		var kskel: Skeleton3D = kc_vm_ads_cache.get("skel")
		if kskel != null and is_instance_valid(kskel):
			var ku_anim: Animation = kc_vm_ads_cache.get("up_anim")
			var ku_tracks: Array = kc_vm_ads_cache.get("up_tracks", [])
			if kc_vm_ads > 0.001 and ku_anim != null and not ku_tracks.is_empty():
				var kt := clampf(kc_vm_ads, 0.0, 1.0) * ku_anim.length
				for tr in ku_tracks:
					var ti: int = tr["track"]
					var bidx: int = tr["bone"]
					if int(tr["type"]) == Animation.TYPE_POSITION_3D:
						kskel.set_bone_pose_position(bidx, ku_anim.position_track_interpolate(ti, kt))
					else:
						kskel.set_bone_pose_rotation(bidx, ku_anim.rotation_track_interpolate(ti, kt))
			elif not hands.acting:
				for rb in kc_vm_ads_cache.get("rest_bones", []):
					var bidx: int = rb["bone"]
					kskel.set_bone_pose_position(bidx, rb["pos"])
					kskel.set_bone_pose_rotation(bidx, rb["rot"])
		return
	if active_weapon < 0 or active_weapon >= ads_anim_cache.size():
		return
	var data: Dictionary = ads_anim_cache[active_weapon]
	if data.is_empty():
		return
	var skel: Skeleton3D = data.get("skel")
	if skel == null or not is_instance_valid(skel):
		return
	var block_ads := sprinting or on_ladder or swapping or reloading or mantling or stance == Stance.DIVE or not equip_active_slot.is_empty() or vm_loco in ["sprint", "sprint_in"]
	var frac := clampf(ads_alpha, 0.0, 1.0)
	if frac > 0.0001 and not block_ads:
		var up_anim: Animation = data.get("up_anim")
		var dn_anim: Animation = data.get("dn_anim")
		var use_down := (not ads_held) and dn_anim != null and not (data.get("dn_tracks", []) as Array).is_empty()
		var anim: Animation = dn_anim if use_down else up_anim
		var tracks: Array = data.get("dn_tracks", []) if use_down else data.get("up_tracks", [])
		if anim != null and not tracks.is_empty():
			var t := ((1.0 - frac) if use_down else frac) * anim.length
			for tr in tracks:
				var ti: int = tr["track"]
				var bidx: int = tr["bone"]
				if int(tr["type"]) == Animation.TYPE_POSITION_3D:
					skel.set_bone_pose_position(bidx, anim.position_track_interpolate(ti, t))
				else:
					skel.set_bone_pose_rotation(bidx, anim.rotation_track_interpolate(ti, t))
			attach.blend_aim(active_weapon, get_physics_process_delta_time())
			ads_anim_active[active_weapon] = true
	elif ads_anim_active[active_weapon]:
		# Cleanly restore ADS bones to rest pose once when returning to hip / sprint / reload
		for rb in data.get("rest_bones", []):
			var bidx: int = rb["bone"]
			skel.set_bone_pose_position(bidx, rb["pos"])
			skel.set_bone_pose_rotation(bidx, rb["rot"])
		ads_anim_active[active_weapon] = false


func _setup_third_person_weapons() -> void:
	tp_an94_meshes.clear()
	tp_world_nodes.clear()
	var op := get_node_or_null("Player/Operator")
	if op == null:
		return
	var skel: Skeleton3D = op.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	for n in op.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var is_an94 := "world_mag" in mi.name.to_lower()
		if not is_an94 and mi.mesh.get_surface_count() > 0:
			var m := mi.mesh.surface_get_material(0)
			if m != null and "an94" in m.resource_name.to_lower():
				is_an94 = true
		if is_an94:
			tp_an94_meshes.append(mi)

	var mount := BoneAttachment3D.new()
	mount.name = "ThirdPersonWeaponAttach"
	mount.bone_name = "tag_weapon_right" if skel.find_bone("tag_weapon_right") >= 0 else "tag_weapon"
	skel.add_child(mount)

	# fbi_player.glb's root bone (tag_origin) already applies -90deg X (Z-up -> Y-up) and 0.0254 (in -> m),
	# so tag_weapon_right is in CoD Z-up inch space. Each *_world.glb ALSO has -90deg X and 0.0254 on its
	# root node, so undo both (+90deg X and 1/0.0254) to match the baked AN-94 1-to-1.
	const INV_INCH_TO_METER := 1.0 / 0.0254

	for idx in slot_defs.size():
		var wdef: Dictionary = slot_defs[idx]
		var wkey: String = str(wdef["key"])
		var cname: String = _carry(idx).camo
		if wkey == "an94":
			for mi in tp_an94_meshes:
				Camo.paint(mi, "an94_camo", cname)
			tp_world_nodes.append(AttachmentPlay.Parts.fit_world(mount, wkey, attach.fitted(idx), null, 2))
			continue
		var wpath := "res://sunset/cast/world/%s_world.glb" % wkey
		if not ResourceLoader.exists(wpath):
			tp_world_nodes.append(null)
			continue
		var wps: PackedScene = load(wpath)
		if wps == null:
			tp_world_nodes.append(null)
			continue
		var winst: Node3D = wps.instantiate() as Node3D
		winst.name = "TP_" + wkey
		winst.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		winst.scale = Vector3(INV_INCH_TO_METER, INV_INCH_TO_METER, INV_INCH_TO_METER)
		mount.add_child(winst)
		for wn in winst.find_children("*", "MeshInstance3D", true, false):
			var wmi := wn as MeshInstance3D
			if wmi != null:
				wmi.layers = 2
				wmi.extra_cull_margin = 3
		Camo.paint(winst, wdef["camo_filter"], cname)
		var extras := AttachmentPlay.Parts.fit_world(mount, wkey, attach.fitted(idx), null, 2)
		if extras:
			Camo.paint(extras, wdef["camo_filter"], cname)
			extras.reparent(winst)
		if attach.paired(idx) and skel.find_bone("tag_weapon_left") >= 0:
			var left_mount := BoneAttachment3D.new()
			left_mount.name = "ThirdPersonLeftAttach"
			left_mount.bone_name = "tag_weapon_left"
			skel.add_child(left_mount)
			left_mount.add_child(winst.duplicate())
			winst.set_meta("left", left_mount)
			left_mount.hide()
		winst.visible = false
		tp_world_nodes.append(winst)

	_sync_third_person_weapon()


func _sync_third_person_weapon() -> void:
	var active_key := str(slot_defs[active_weapon]["key"]) if active_weapon < slot_defs.size() else "an94"
	var hide_for_throw := equip_phase in ["hold", "throw"] or (player_dead and not killcam_active and drops.enabled())
	var show_an94 := (active_key == "an94") and (not hide_for_throw)
	for mi in tp_an94_meshes:
		if is_instance_valid(mi):
			mi.visible = show_an94
	for idx in tp_world_nodes.size():
		var wn := tp_world_nodes[idx]
		if wn != null and is_instance_valid(wn):
			wn.visible = (idx == active_weapon) and (not hide_for_throw)
			if wn.has_meta("left"):
				wn.get_meta("left").visible = wn.visible


func _slot_clip_size(idx: int) -> int:
	if idx < slot_stats.size() and not slot_stats[idx].is_empty():
		return int(slot_stats[idx].get("clip_size", MAG_SIZE))
	return DEAGLE_MAG_SIZE if idx == 1 else MAG_SIZE


func _slot_start_ammo(idx: int) -> int:
	if idx < slot_stats.size() and not slot_stats[idx].is_empty():
		var given := int(slot_stats[idx].get("start_ammo", START_RESERVE))
		# Scavenger Pro: two more magazines from the start.
		return given + 2 * _slot_clip_size(idx) if LoadoutConfig.has_pro("scavenger") else given
	return DEAGLE_START_RESERVE if idx == 1 else START_RESERVE


func _slot_is_full_auto(idx: int) -> bool:
	if idx < slot_stats.size() and not slot_stats[idx].is_empty():
		return str(slot_stats[idx].get("fire_type", "Full Auto")) == "Full Auto"
	return idx == 0


func _slot_is_sniper(idx: int) -> bool:
	if idx < slot_stats.size() and not slot_stats[idx].is_empty():
		return bool(slot_stats[idx].get("is_sniper", false))
	return false


func _get_cached_bone(skel: Skeleton3D, bname: String) -> int:
	var sid := skel.get_instance_id()
	var bmap: Dictionary = _skel_bone_cache.get(sid, {})
	if bmap.has(bname):
		return int(bmap[bname])
	var bi := skel.find_bone(bname)
	bmap[bname] = bi
	_skel_bone_cache[sid] = bmap
	return bi


func _apply_aim_pitch(skel: Skeleton3D, body_node: Node3D, aim_pitch: float) -> void:
	if skel == null or body_node == null or absf(aim_pitch) < 0.002:
		return
	var clamped := clampf(aim_pitch, -1.15, 1.15)
	var right_world := body_node.global_basis.x
	for pair in [["j_spinelower", 0.30], ["j_spineupper", 0.35], ["j_spine4", 0.35]]:
		var bi := _get_cached_bone(skel, pair[0])
		if bi < 0:
			continue
		var bone_basis := (skel.global_basis * skel.get_bone_global_pose(bi).basis).orthonormalized()
		var local_right := (bone_basis.inverse() * right_world).normalized()
		if local_right.length_squared() > 0.5:
			var rot := skel.get_bone_pose_rotation(bi)
			skel.set_bone_pose_rotation(bi, rot * Quaternion(local_right, clamped * float(pair[1])))


func _setup_animations() -> void:
	_load_extra_body_clips()
	_sanitize_zero_scales($Player/Operator, body_anim)
	player_skel = $Player/Operator.find_child("Skeleton3D", true, false) as Skeleton3D
	if body_anim != null:
		_configure_body_loops(body_anim)
		player_torso_anim = _create_torso_anim($Player/Operator, body_anim)
		body_anim.mixer_applied.connect(func():
			_apply_torso_overlay(player_torso_anim, player_torso_clip, player_torso_time)
			if not mantling and stance != Stance.DIVE:
				var true_pitch := clampf(pitch + viewkick.x, -1.42, 1.42) - (0.23 if third else 0.0)
				_apply_aim_pitch(player_skel, actor, true_pitch))
		if body_anim.has_animation("stand_alert"):
			body_anim.play("stand_alert")

	_setup_view_animations()


func _setup_view_animations() -> void:
	_prepare_clips(an94_node, an94_anim)
	_prepare_clips(deagle_node, deagle_anim)
	for ap: AnimationPlayer in [an94_anim, deagle_anim]:
		if ap != null:
			ap.animation_finished.connect(_on_vm_anim_finished.bind(ap))


func _prepare_clips(node: Node3D, ap: AnimationPlayer) -> void:
	_sanitize_zero_scales(node, ap)
	if ap == null:
		return
	# Alias MW2/MW3 "sprint_loop" -> "sprint" so every weapon plays its real looping sprint animation
	if ap.has_animation("sprint_loop") and not ap.has_animation("sprint"):
		var vlib: AnimationLibrary = ap.get_animation_library("")
		if vlib != null:
			vlib.add_animation("sprint", ap.get_animation("sprint_loop").duplicate())
	_smooth_sprint_loop(ap)
	for clip in ap.get_animation_list():
		if clip != "RESET":
			var is_loop: bool = clip in ["idle", "sprint", "d2p", "crawl_forward", "crawl_back", "crawl_left", "crawl_right"]
			ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if is_loop else Animation.LOOP_NONE


func _smooth_sprint_loop(ap: AnimationPlayer) -> void:
	if ap == null or not ap.has_animation("sprint"):
		return
	var anim: Animation = ap.get_animation("sprint")
	if anim == null or anim.length < 0.25:
		return
	var dur := anim.length
	var blend_win := minf(0.18, dur * 0.22)
	var t_start_blend := dur - blend_win
	for ti in anim.get_track_count():
		var ttype := anim.track_get_type(ti)
		var kc := anim.track_get_key_count(ti)
		if kc < 2:
			continue
		if ttype == Animation.TYPE_ROTATION_3D:
			var q0: Quaternion = anim.track_get_key_value(ti, 0)
			var ql: Quaternion = anim.track_get_key_value(ti, kc - 1)
			# Skip tracks that already loop seamlessly (e.g. exact IK-locked sprint loops)
			if absf(q0.dot(ql)) > 0.999:
				continue
			for ki in kc:
				var kt := anim.track_get_key_time(ti, ki)
				if kt >= t_start_blend:
					var w := clampf((kt - t_start_blend) / blend_win, 0.0, 1.0)
					var w_smooth := w * w * (3.0 - 2.0 * w)
					var qk: Quaternion = anim.track_get_key_value(ti, ki)
					if qk.dot(q0) < 0.0:
						qk = -qk
					anim.track_set_key_value(ti, ki, qk.slerp(q0, w_smooth))
			var last_t := anim.track_get_key_time(ti, kc - 1)
			if last_t < dur - 0.005:
				anim.rotation_track_insert_key(ti, dur, q0)
			else:
				anim.track_set_key_value(ti, kc - 1, q0)
		elif ttype == Animation.TYPE_POSITION_3D:
			var p0: Vector3 = anim.track_get_key_value(ti, 0)
			for ki in kc:
				var kt := anim.track_get_key_time(ti, ki)
				if kt >= t_start_blend:
					var w := clampf((kt - t_start_blend) / blend_win, 0.0, 1.0)
					var w_smooth := w * w * (3.0 - 2.0 * w)
					var pk: Vector3 = anim.track_get_key_value(ti, ki)
					anim.track_set_key_value(ti, ki, pk.lerp(p0, w_smooth))
			var last_t := anim.track_get_key_time(ti, kc - 1)
			if last_t < dur - 0.005:
				anim.position_track_insert_key(ti, dur, p0)
			else:
				anim.track_set_key_value(ti, kc - 1, p0)


func _load_audio() -> void:
	if shared_sounds.is_empty():
		_load_sound_bank()
		shared_sounds = sounds
		shared_groups = sfx_groups
	else:
		sounds = shared_sounds
		sfx_groups = shared_groups
	_create_audio_players()

func _load_sound_bank() -> void:
	var names: Array[String] = [
		"wpn_an94_fire_plr",
		"wpn_an94_lfe",
		"wpn_an94_fire_plr_decay_outdoor",
		"wpn_an94_dryfire_plr",
		"wpn_an94_1straise_plr",
		"wpn_an94_pickup_plr_00",
		"fly_an94_mag_out",
		"fly_an94_mag_in",
		"fly_an94_bolt_back",
		"fly_an94_bolt_release",
		"fly_an94_charge",
		"wpn_an94_fire_npc",
		"weap_deserteagle_slst_2",
		"wpfoly_de50_reload_clipout_v1",
		"wpfoly_de50_reload_clipin_v1",
		"wpfoly_de50_reload_chamber_v1",
		"glass_window_break_med1",
		"car_exp_pcm",
		"car_debris_pcm",
		"cod_hitmarker",
		"cod_headshot",
		"cod_headshot_2",
		"cod_flesh_impact",
		"cod_flesh_impact_2",
	]
	for n in names:
		var path: String = AUDIO_DIR + n + ".wav"
		if ResourceLoader.exists(path):
			sounds[n] = load(path)
	# Load all MW2, MW3, BO1, BO2, Ghosts weapon sounds + MW3 equipment + BO2 Nuketown soundscape
	for sub: String in ["mw2", "mw3", "bo1", "bo2", "ghosts", "bo2_sfx", "mw3_equip", "bo2_streaks", "mw2_melee", "attachments"]:
		var sdir := DirAccess.open(AUDIO_DIR + sub)
		if sdir != null:
			sdir.list_dir_begin()
			var fname := sdir.get_next()
			while fname != "":
				fname = fname.trim_suffix(".remap").trim_suffix(".import")
				if fname.ends_with(".wav"):
					var base := fname.trim_suffix(".wav")
					var full: String = AUDIO_DIR + sub + "/" + fname
					var skey := base if sub == "attachments" else sub + "_" + base
					if ResourceLoader.exists(full) and not sounds.has(skey):
						sounds[skey] = load(full)
						if sub == "bo2_sfx":
							var u_idx := base.rfind("_")
							var grp := base.substr(0, u_idx) if u_idx > 0 else base
							if not sfx_groups.has(grp):
								sfx_groups[grp] = []
							(sfx_groups[grp] as Array).append(skey)
				fname = sdir.get_next()
			sdir.list_dir_end()
	for cue in ["bo1_crossbow_alert", "bo1_crossbow_blast", "mw3_rpg7_impact", "mw3_rpg7_debris", "fly_an94_bolt_release"]:
		sfx_groups[cue] = [cue]

func _create_audio_players() -> void:
	add_child(moab_audio)
	for i in 20:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sound_pool.append(p)
	# Pre-allocated 16-channel 3D spatial audio pool (BO2 bullet whizbys, surface impacts, 3D bot footsteps — zero runtime stutter)
	for i in 16:
		var p3 := AudioStreamPlayer3D.new()
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.max_db = 0.0
		p3.unit_size = 4.5
		p3.max_distance = 32.0
		add_child(p3)
		sound_pool_3d.append(p3)


func _play_sfx_group(group: String, volume_db := -6.0, pitch_min := 0.95, pitch_max := 1.05) -> void:
	if not sfx_groups.has(group):
		return
	var arr: Array = sfx_groups[group]
	if arr.is_empty():
		return
	var key: String = arr[randi() % arr.size()]
	_play_sound(key, volume_db, randf_range(pitch_min, pitch_max))


func _play_sfx_3d(group: String, world_pos: Vector3, volume_db := -4.0, max_dist := 26.0, unit_sz := 4.0, pitch_min := 0.94, pitch_max := 1.06) -> void:
	if not sfx_groups.has(group) or sound_pool_3d.is_empty():
		return
	var arr: Array = sfx_groups[group]
	if arr.is_empty():
		return
	var key: String = arr[randi() % arr.size()]
	if not sounds.has(key):
		return
	var p3 := sound_pool_3d[sound_pool_3d_idx]
	sound_pool_3d_idx = (sound_pool_3d_idx + 1) % sound_pool_3d.size()
	p3.stop()
	p3.global_position = world_pos
	p3.stream = sounds[key]
	p3.volume_db = volume_db
	p3.max_distance = max_dist
	p3.unit_size = unit_sz
	p3.pitch_scale = randf_range(pitch_min, pitch_max)
	p3.play()


func _get_footstep_surface(pos: Vector3) -> String:
	# Fast Nuketown surface lookup (houses = wood/carpet, vehicles = metal, yards = grass/dirt, street = concrete)
	if pos.y > 0.65:
		# Upstairs houses or on top of bus/truck/porch awning
		if absf(pos.x) < 10.5 and pos.z > -16.0 and pos.z < 5.0:
			return "metal"
		return "wood"
	# Inside Green House (-X) or Yellow House (+X)
	if absf(pos.x) > 13.5 and absf(pos.x) < 28.5 and pos.z > -18.5 and pos.z < 5.0:
		return "carpet" if (absf(pos.x) > 16.5 and absf(pos.x) < 24.5) else "wood"
	# Backyards & side lawns
	if absf(pos.x) > 28.5 or pos.z < -20.5 or (absf(pos.x) > 12.5 and pos.z > 5.0):
		return "grass" if (pos.z < -12.0 or absf(pos.x) > 33.0) else "dirt"
	return "concrete"


func _play_bullet_impact_3d(hit_pos: Vector3, hit_normal: Vector3, collider: Object) -> void:
	var surf := "concrete"
	if car_body_map.has(collider):
		surf = "metal"
	elif body_surface_map.has(collider):
		var bs := str(body_surface_map[collider])
		if bs == "metal" or bs == "wood" or bs == "glass":
			surf = bs
		elif bs == "asphalt" or bs == "plaster" or bs == "concrete":
			surf = "concrete"
	else:
		if hit_normal.y > 0.78:
			var fs := _get_footstep_surface(hit_pos)
			surf = "dirt" if (fs == "grass" or fs == "dirt") else ("wood" if (fs == "wood" or fs == "carpet") else ("metal" if fs == "metal" else "concrete"))
		elif absf(hit_pos.x) > 12.0 and absf(hit_pos.x) < 30.0:
			surf = "wood"
	var grp := "imp_" + surf
	if not sfx_groups.has(grp):
		grp = "imp_concrete"
	_play_sfx_3d(grp, hit_pos, -5.5, 28.0, 4.5, 0.92, 1.08)


func _check_bullet_whizby(start: Vector3, end_pt: Vector3) -> void:
	if player_dead or killcam_active or whizby_cd > 0.0:
		return
	var seg := end_pt - start
	var seg_len2 := seg.length_squared()
	if seg_len2 < 1.0:
		return
	var p_eye := actor.position + Vector3.UP * eye_height
	var t := clampf((p_eye - start).dot(seg) / seg_len2, 0.0, 1.0)
	var closest := start + seg * t
	var d := closest.distance_to(p_eye)
	if d <= 3.8 and t > 0.05:
		whizby_cd = 0.075
		var vol := lerpf(-1.5, -13.0, clampf(d / 3.8, 0.0, 1.0))
		_play_sfx_3d("bullet_crack", closest, vol, 14.0, 2.8, 0.94, 1.08)
		if d < 2.2 and randf() < 0.35:
			_play_sfx_3d("bullet_ricochet", closest, vol - 4.0, 16.0, 3.0, 0.92, 1.08)


func _update_player_footsteps(delta: float) -> void:
	var has_ninja: bool = LoadoutConfig.has_pro("ninja")
	var hush := PerkPlay.QUIET if LoadoutConfig.has_perk("ninja") else 0.0
	var on_flr := actor.is_on_floor() or floor_grace > 0.08
	if not on_flr:
		player_air_vy = minf(player_air_vy, actor.velocity.y)
	elif not player_was_on_floor and player_air_vy < -2.6 and stance != Stance.DIVE:
		# Authentic BO2 landing thud + surface step scaled by fall speed (silenced by Ninja unless hard fall)
		var surf := _get_footstep_surface(actor.position)
		var hard := player_air_vy < -6.8
		var land_vol := lerpf(-15.0, -8.0, clampf((-player_air_vy - 2.6) / 6.5, 0.0, 1.0)) + hush
		if not has_ninja:
			_play_sfx_group("land_impact", land_vol, 0.94, 1.06)
			_play_sfx_group("step_" + surf, land_vol - 1.5, 0.90, 1.02)
		var soft_landing := LoadoutConfig.has_pro("lightweight")
		if hard and not soft_landing:
			_play_sfx_group("land_damage", -9.5, 0.96, 1.04)
		# CoD fall damage on high drops
		if player_air_vy < -9.2 and not soft_landing and not player_dead and not killcam_active:
			var fdmg := int(round(lerpf(18.0, 85.0, clampf((-player_air_vy - 9.2) / 7.5, 0.0, 1.0))))
			if online: online.damage(-1, fdmg, false, 1, "fall")
			else: player_hp = maxi(0, player_hp - fdmg)
			player_hurt_timer = 0.35
			player_regen_delay = HEALTH_REGEN_DELAY
			player_regen_tick = 0.0
			if player_hp <= 0:
				_start_player_death(null, "FALL DAMAGE", false)
		player_air_vy = 0.0
		player_step_dist = 0.0
	else:
		player_air_vy = 0.0
	player_was_on_floor = on_flr

	var move_h := Vector2(actor.position.x - player_prev_pos.x, actor.position.z - player_prev_pos.z).length()
	player_prev_pos = actor.position
	if sprinting and on_flr and move_h < 2.0: tally.sprinted(move_h)
	if has_ninja or not on_flr or on_ladder or mantling or stance == Stance.DIVE or move_h < 0.002 or move_h > 2.0:
		return
	player_step_dist += move_h
	var stride := 1.85 if sprinting else (0.95 if stance == Stance.PRONE else (1.28 if stance == Stance.CROUCH else 1.55))
	if player_step_dist >= stride:
		player_step_dist = fmod(player_step_dist, stride)
		var surf := _get_footstep_surface(actor.position)
		if stance == Stance.PRONE:
			_play_sfx_group("prone_drag", -15.5 + hush, 0.94, 1.06)
		else:
			var step_vol := -11.5 if sprinting else (-19.0 if stance == Stance.CROUCH else -15.5)
			_play_sfx_group("step_" + surf, step_vol + hush, 0.94, 1.06)


func _play_sound(key: String, volume_db := -4.0, pitch_scale := 1.0, from_sec := 0.0) -> void:
	if not sounds.has(key) or sound_pool.is_empty():
		return
	var p := sound_pool[sound_pool_idx]
	sound_pool_idx = (sound_pool_idx + 1) % sound_pool.size()
	p.stop()
	p.stream = sounds[key]
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play(from_sec)


func _setup_muzzle_light() -> void:
	muzzle_light = OmniLight3D.new()
	muzzle_light.position = Vector3(0.08, -0.04, -0.75)
	muzzle_light.light_color = Color(1.0, 0.76, 0.38)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 5.0
	cam.add_child(muzzle_light)
	_setup_muzzle_fx()
	_setup_bullet_hole_mats()


func _load_fx_tex(filename: String) -> Texture2D:
	return _effect_texture(BO1_FX_DIR + filename)


func _left_gun(idx: int) -> Node3D:
	return attach.slots[idx].left.model if attach.paired(idx) else null


func _setup_muzzle_fx() -> void:
	muzzle_tongue_texs.clear()
	for fname in ["muz_tongue_1.png", "muz_tongue_2.png"]:
		var t := _load_fx_tex(fname)
		if t != null:
			muzzle_tongue_texs.append(t)
	var burst_tex := _load_fx_tex("muz_burst.png")
	var glow_tex := _load_fx_tex("muz_glow.png")
	bo2_smoke_texs.clear()
	for p in ["res://assets/fx/bo2/bo2_whisp_1.png", "res://assets/fx/bo2/bo2_whisp_2.png"]:
		if ResourceLoader.exists(p):
			bo2_smoke_texs.append(_effect_texture(p))
	if ResourceLoader.exists("res://assets/fx/mw2/mw2_barrel_smoke.png"):
		mw2_smoke_tex = load("res://assets/fx/mw2/mw2_barrel_smoke.png") as Texture2D
	impact_spark_tex = _load_fx_tex("impact_spark_single.png")

	muzzle_fx_roots.clear()
	muzzle_fx_tongues.clear()
	muzzle_fx_bursts.clear()
	muzzle_fx_glows.clear()

	# The last two belong to the left gun of an akimbo pair.
	for wnode in [an94_node, deagle_node, _left_gun(0), _left_gun(1)]:
		if wnode == null and muzzle_fx_roots.size() >= 2:
			muzzle_fx_roots.append(null)
			muzzle_fx_tongues.append(null)
			muzzle_fx_bursts.append(null)
			muzzle_fx_glows.append(null)
			continue
		var fx_root := Node3D.new()
		fx_root.name = "MuzzleFlashFX"
		fx_root.visible = false
		var attached := false
		if wnode != null:
			var skel: Skeleton3D = wnode.find_child("Skeleton3D", true, false)
			if skel != null and skel.find_bone("tag_flash") >= 0:
				var ba := BoneAttachment3D.new()
				ba.name = "TagFlashAttach"
				ba.bone_name = "tag_flash"
				skel.add_child(ba)
				ba.add_child(fx_root)
				attached = true
		if not attached:
			cam.add_child(fx_root)
			fx_root.position = Vector3(0.08, -0.05, -0.65)

		# 3 crossed longitudinal BO1 flame tongue planes (0, 60, 120 deg around barrel +X axis)
		var tmat := StandardMaterial3D.new()
		tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		tmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		tmat.albedo_color = Color(1.0, 0.90, 0.70, 1.0)
		if not muzzle_tongue_texs.is_empty():
			tmat.albedo_texture = muzzle_tongue_texs[0]
		for ang_deg: float in [0.0, 60.0, 120.0]:
			var qm := QuadMesh.new()
			qm.size = Vector2(0.095, 0.22)
			qm.material = tmat
			var mi := MeshInstance3D.new()
			mi.mesh = qm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Rotate vertical tongue (+Y) to point forward along barrel +X, then roll around +X
			mi.rotation_degrees = Vector3(ang_deg, 0.0, -90.0)
			mi.position = Vector3(0.10, 0.0, 0.0)
			fx_root.add_child(mi)

		# Front starburst plane facing the camera / barrel axis
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bmat.albedo_color = Color(1.0, 0.82, 0.45, 1.0)
		if burst_tex != null:
			bmat.albedo_texture = burst_tex
		var bqm := QuadMesh.new()
		bqm.size = Vector2(0.20, 0.20)
		bqm.material = bmat
		var bmi := MeshInstance3D.new()
		bmi.mesh = bqm
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bmi.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		bmi.position = Vector3(0.03, 0.0, 0.0)
		fx_root.add_child(bmi)

		# Warm core bloom glow
		var gmat := StandardMaterial3D.new()
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		gmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		gmat.albedo_color = Color(1.0, 0.65, 0.22, 0.85)
		if glow_tex != null:
			gmat.albedo_texture = glow_tex
		var gqm := QuadMesh.new()
		gqm.size = Vector2(0.28, 0.28)
		gqm.material = gmat
		var gmi := MeshInstance3D.new()
		gmi.mesh = gqm
		gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gmi.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		gmi.position = Vector3(0.02, 0.0, 0.0)
		fx_root.add_child(gmi)

		muzzle_fx_roots.append(fx_root)
		muzzle_fx_tongues.append(tmat)
		muzzle_fx_bursts.append(bmat)
		muzzle_fx_glows.append(gmat)


# Draw the actual shot geometry at subpixel size during loading. Sprite3D
# and QuadMesh use different vertex layouts even with identical materials.
func _warm_combat_effects() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var batch := Node3D.new()
	cam.add_child(batch)
	batch.position = Vector3(0,0,-0.4)
	batch.scale = Vector3.ONE * 0.0001
	for part in muzzle_fx_roots[0].get_children():
		var plane := MeshInstance3D.new()
		plane.mesh = part.mesh
		batch.add_child(plane)
	for group in bullet_hole_mats.values():
		var mark := MeshInstance3D.new()
		mark.mesh = impact_quad
		mark.material_override = group[0]
		batch.add_child(mark)
	if shared_spark_mat:
		batch.add_child(_impact_sprite(impact_spark_tex,shared_spark_mat))
	for i in blood_fx_mats.size():
		batch.add_child(_impact_sprite(blood_fx_textures[i],blood_fx_mats[i]))
	for tex in bo2_smoke_texs + [mw2_smoke_tex]:
		if tex: batch.add_child(_barrel_smoke(tex))
	for mat in [shard_material,scorch_material]:
		var surface := MeshInstance3D.new()
		surface.mesh = impact_quad
		surface.material_override = mat
		batch.add_child(surface)
	for additive in [false,true]:
		var tex := _effect_texture(NUKETOWN_ASSETS_DIR + ("exp_fire.png" if additive else "exp_smoke.png"))
		var sprite := _impact_sprite(tex,_particle_material(tex,additive))
		sprite.pixel_size = 0.000001
		batch.add_child(sprite)
	# The first rocket, bolt, knife and explosion must not stop the picture.
	for key in FLIGHT_SCENES:
		var flying: Node3D = FLIGHT_SCENES[key].instantiate()
		for part in flying.find_children("*","MeshInstance3D",true,false):
			if key == "rpg7": _finish_rpg_surface(part)
			var sample := MeshInstance3D.new()
			sample.mesh = part.mesh
			sample.set_surface_override_material(0,part.get_surface_override_material(0))
			sample.scale = Vector3.ONE*0.001
			batch.add_child(sample)
		flying.free()
	for name in ["explosion_flash","exp_fireball_atlas","dark_smoke_atlas","whitesmoke","glow_org","emp_explosion_flash","emp_distortion_ring"]:
		for additive in [false,true]:
			var puff := _effect_texture(MW3_FX+name+".png")
			if puff: batch.add_child(_tiny(_impact_sprite(puff,_particle_material(puff,additive))))
	for name in ["exp_glow","exp_fireball","exp_spark"]:
		var puff := _effect_texture(NUKETOWN_ASSETS_DIR+name+".png")
		if puff: batch.add_child(_tiny(_impact_sprite(puff,_particle_material(puff,true))))
	var spark := MeshInstance3D.new()
	spark.mesh = shared_tracer_mesh
	batch.add_child(spark)
	# One of each explosion, too small to see, so that its shaders are ready.
	var flares: Array[Node] = []
	hands.quiet += 1
	for kind in ["grenade","rpg7","crossbow","emp"]:
		var before := [fx_particles.size(),tracers.size()]
		var at := cam.global_position - cam.global_basis.z * 0.4
		if kind == "emp": _draw_emp_blast(at)
		else: _draw_blast(at,kind)
		for group in [fx_particles,tracers]:
			while group.size() > before[0 if group == fx_particles else 1]: flares.append(group.pop_back().node)
	_spawn_fx_sprite("__soft_smoke__",cam.global_position - cam.global_basis.z * 0.4,Vector3.ZERO,0.1,0.1,0.1,false,0.0,1,Color.WHITE,true)
	flares.append(fx_particles.pop_back().node)
	hands.quiet -= 1
	for flare in flares:
		if flare is Light3D: flare.light_color = Color.BLACK
		elif flare is Sprite3D: flare.pixel_size = 0.000001
		else: flare.scale = Vector3.ONE * 0.0001
		flare.visible = true
	get_tree().create_timer(0.6).timeout.connect(func():
		for flare in flares:
			if is_instance_valid(flare): flare.queue_free())
	# Prime thrown equipment without running gameplay logic or using ammunition.
	for scene in equip_wm_scenes.values():
		if not scene: continue
		var model: Node3D = scene.instantiate()
		for part in model.find_children("*","MeshInstance3D",true,false):
			var sample := MeshInstance3D.new()
			sample.mesh = part.mesh
			sample.scale = Vector3.ONE*0.001
			batch.add_child(sample)
		model.free()
	for node in batch.get_children():
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if is_instance_valid(batch): batch.queue_free()

func _tiny(sprite: Sprite3D) -> Sprite3D:
	sprite.pixel_size = 0.000001
	return sprite

func _impact_sprite(tex: Texture2D, mat: Material) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.pixel_size = 0.0022
	sp.material_override = mat
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sp

func _barrel_smoke(tex: Texture2D) -> Sprite3D:
	var sm := Sprite3D.new()
	sm.texture = tex
	sm.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sm.shaded = false
	sm.render_priority = 2
	sm.pixel_size = 0.0005
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sm

func _setup_bullet_hole_mats() -> void:
	impact_quad.size = Vector2.ONE
	bullet_hole_mats.clear()
	var groups := {
		"concrete": ["bh_concrete_1.png", "bh_concrete_2.png"],
		"asphalt": ["bh_asphalt_1.png", "bh_asphalt_2.png"],
		"metal": ["bh_metal_1.png", "bh_metal_2.png"],
		"wood": ["bh_wood_1.png", "bh_wood_2.png", "bh_wood_3.png"],
		"plaster": ["bh_plaster_1.png", "bh_plaster_2.png"],
		"glass": ["bh_glass_1.png", "bh_glass_2.png"],
		"generic": ["bh_generic_1.png", "bh_generic_2.png"],
	}
	for surf_key in groups.keys():
		var arr: Array[StandardMaterial3D] = []
		for fname in groups[surf_key]:
			var tex := _load_fx_tex(fname)
			if tex == null:
				continue
			var sm := StandardMaterial3D.new()
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			sm.albedo_texture = tex
			sm.roughness = 0.88
			sm.metallic = 0.15 if surf_key == "metal" else 0.0
			arr.append(sm)
		if not arr.is_empty():
			bullet_hole_mats[surf_key] = arr


func _trigger_muzzle_flash(hidden := false, left := false) -> void:
	if left:
		left_muzzle_timer = 0.0 if hidden else 0.055
	else:
		muzzle_timer = 0.0 if hidden else 0.055
	var wi := active_weapon + (2 if left else 0)
	if wi < 0 or wi >= muzzle_fx_roots.size():
		return
	var fx := muzzle_fx_roots[wi]
	if not is_instance_valid(fx):
		return
	if not muzzle_tongue_texs.is_empty():
		muzzle_fx_tongues[wi].albedo_texture = muzzle_tongue_texs[randi() % muzzle_tongue_texs.size()]
	var base_sc := 1.25 if wi == 1 else 0.95
	var sc := base_sc * randf_range(0.85, 1.18)
	fx.scale = Vector3(sc, sc, sc)
	fx.rotation = Vector3(randf_range(0.0, TAU), 0.0, 0.0)
	fx.visible = not third and not hidden
	if muzzle_light != null:
		muzzle_light.global_position = fx.global_position
	# Per-game authentic barrel smoke: BO2 (fxt_smk_whisp) for BO2 guns, MW2 (whisp_spiral) for MW2 guns
	var is_mw2_gun := (wi < slot_defs.size() and str(slot_defs[wi].get("game", "bo2")) == "mw2") or wi == 1
	var smk_tex: Texture2D = null
	if is_mw2_gun:
		smk_tex = mw2_smoke_tex
	elif not bo2_smoke_texs.is_empty():
		smk_tex = bo2_smoke_texs[randi() % bo2_smoke_texs.size()]
	if smk_tex != null and not third:
		var sm := _barrel_smoke(smk_tex)
		var sm_tint := Color(0.92, 0.92, 0.94, 0.28) if wi == 1 else Color(0.85, 0.87, 0.90, 0.24)
		sm.modulate = sm_tint
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sm)
		var fwd_cam := -cam.global_basis.z
		sm.global_position = fx.global_position + fwd_cam * 0.08
		fx_particles.append({
			"node": sm,
			"vel": Vector3(randf_range(-0.08, 0.08), 0.42 if wi == 1 else 0.36, randf_range(-0.08, 0.08)) + fwd_cam * 0.65,
			"grav": -0.25,
			"age": 0.0,
			"ttl": 0.40 if wi == 1 else 0.34,
			"s0": 0.07 if wi == 1 else 0.06,
			"s1": 0.28 if wi == 1 else 0.22,
			"grid": 1,
			"tint": sm_tint,
			"spin": 0.0,
		})


func _classify_surface_type(obj: MeshInstance3D) -> String:
	var nlow := obj.name.to_lower()
	var mlow := ""
	if obj.mesh != null and obj.mesh.get_surface_count() > 0:
		var mat := obj.mesh.surface_get_material(0)
		if mat != null:
			mlow = mat.resource_name.to_lower()
	var combined := nlow + " " + mlow
	if "glass" in combined or "window" in combined:
		return "glass"
	if "metal" in combined or "tiara" in combined or "jeep" in combined or "car" in combined or "bus" in combined or "truck" in combined or "steel" in combined or "iron" in combined or "chainlink" in combined or "trashcan" in combined or "mailbox" in combined or "fridge" in combined or "refrigerator" in combined:
		return "metal"
	if "wood" in combined or "fence" in combined or "plank" in combined or "cardboard" in combined or "box" in combined or "bench" in combined or "door" in combined or "desk" in combined or "table" in combined or "tree" in combined:
		return "wood"
	if "asphalt" in combined or "road" in combined or "street" in combined:
		return "asphalt"
	if "plaster" in combined or "vinyl" in combined or "siding" in combined or "drywall" in combined or "wallpaper" in combined:
		return "plaster"
	if "concrete" in combined or "brick" in combined or "stone" in combined or "rock" in combined or "cement" in combined:
		return "concrete"
	return "generic"


func _spawn_bullet_hole(hit_pos: Vector3, hit_normal: Vector3, collider: Object) -> void:
	if bullet_hole_mats.is_empty():
		return
	var surf := ""
	if car_body_map.has(collider):
		surf = "metal"
	elif body_surface_map.has(collider):
		surf = str(body_surface_map[collider])
	else:
		# World BSP surface heuristic: flat ground -> asphalt/concrete, walls -> plaster/concrete
		if hit_normal.y > 0.78:
			surf = "asphalt" if (absf(hit_pos.x) < 15.0 and hit_pos.z > -22.0) else "concrete"
		else:
			surf = "plaster" if (absf(hit_pos.x) > 10.0 and absf(hit_pos.x) < 33.0 and hit_pos.y > -1.3) else "concrete"
	if not bullet_hole_mats.has(surf):
		surf = "generic"
	var mats: Array = bullet_hole_mats.get(surf, [])
	if mats.is_empty():
		return
	var mat: StandardMaterial3D = mats[randi() % mats.size()]
	var sz := 0.135 if active_weapon == 1 else 0.105
	var dec := MeshInstance3D.new()
	dec.mesh = impact_quad
	dec.material_override = mat
	dec.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dec)
	var nrm := hit_normal.normalized()
	var up_ref := Vector3.FORWARD if absf(nrm.y) > 0.95 else Vector3.UP
	var x_axis := up_ref.cross(nrm).normalized()
	var y_axis := nrm.cross(x_axis).normalized()
	var spin := Basis(nrm, randf_range(0.0, TAU))
	dec.global_transform = Transform3D((spin * Basis(x_axis, y_axis, nrm)).scaled(Vector3.ONE * sz), hit_pos + nrm * 0.006)
	if car_body_map.has(collider):
		dec.set_meta("vehicle",car_body_map[collider])
	bullet_holes.append(dec)
	get_tree().create_timer(15.0,false,false,true).timeout.connect(_expire_mark.bind(weakref(dec)))
	if bullet_holes.size() > MAX_BULLET_HOLES:
		var old: MeshInstance3D = bullet_holes.pop_front()
		if is_instance_valid(old):
			old.queue_free()


func _expire_mark(ref: WeakRef) -> void:
	var mark := ref.get_ref() as MeshInstance3D
	if mark:
		bullet_holes.erase(mark)
		mark.queue_free()

func _load_hud_tex(filename: String) -> Texture2D:
	var path := HUD_DIR + filename
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _make_hud_panel(bg := Color(0.04, 0.05, 0.07, 0.72), border := Color(0.45, 0.72, 0.88, 0.55), top_w := 2, left_w := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_top = top_w
	s.border_width_left = left_w
	s.border_width_bottom = 0
	s.border_width_right = 0
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	match_hud = layer
	add_child(layer)
	var root := Control.new()
	root.theme = preload("res://sunset/interface.gd").make_theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# 1. Authentic Black Ops 2 Low-Health Blood Overlay
	hurt_overlay = TextureRect.new()
	hurt_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hurt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hurt_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	hurt_overlay.texture = load("res://assets/hud/mw2_blood_splatter.png") as Texture2D
	hurt_overlay.modulate = Color(1.0, 1.0, 1.0, 0.0)
	root.add_child(hurt_overlay)

	flash_overlay = ColorRect.new()
	flash_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_overlay.color = Color(1.0, 0.99, 0.96, 0.0)
	root.add_child(flash_overlay)

	equip_hud_label = _make_label(root, "[G] FRAG x1   •   [T] FLASHBANG x2", 13)
	equip_hud_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	equip_hud_label.offset_left = -360
	equip_hud_label.offset_right = -24
	equip_hud_label.offset_top = -132
	equip_hud_label.offset_bottom = -108
	equip_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	equip_hud_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.42))

	# What the attachment key does right now, left of the killstreak boxes.
	attach_hint_label = _make_label(root, "", 13)
	attach_hint_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	attach_hint_label.offset_left = -420
	attach_hint_label.offset_right = -122
	attach_hint_label.offset_top = -158
	attach_hint_label.offset_bottom = -134
	attach_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# BO2 Stacked Square Killstreak HUD (matching BO2 right-side icon boxes + vertical progress bar + kills needed)
	var ks_wrap := HBoxContainer.new()
	ks_wrap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ks_wrap.offset_left = -108
	ks_wrap.offset_right = -24
	ks_wrap.offset_top = -362
	ks_wrap.offset_bottom = -138
	ks_wrap.add_theme_constant_override("separation", 5)
	ks_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ks_wrap)

	var prog_bg := ColorRect.new()
	prog_bg.custom_minimum_size = Vector2(7, 224)
	prog_bg.color = Color(0.05, 0.07, 0.09, 0.72)
	prog_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ks_wrap.visible = game_mode not in Party.MODES
	ks_wrap.add_child(prog_bg)
	streak_prog_fill = ColorRect.new()
	streak_prog_fill.color = Color(0.95, 0.96, 0.98, 0.92)
	streak_prog_fill.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	streak_prog_fill.offset_top = 0
	streak_prog_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_bg.add_child(streak_prog_fill)

	var ks_box := VBoxContainer.new()
	ks_box.add_theme_constant_override("separation", 4)
	ks_box.alignment = BoxContainer.ALIGNMENT_END
	ks_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ks_wrap.add_child(ks_box)
	for kspec in [
		["moab", "streak_moab", 30, "res://assets/hud/streaks/moab.png"],
		["swarm", "streak_swarm", 17, "res://assets/hud/streaks/swarm.png"],
		["lightning", "streak_lightning", 7, "res://assets/hud/streaks/lightning.png"],
		["uav", "streak_uav", 3, "res://assets/hud/streaks/uav.png"],
	]:
		var kid: String = str(kspec[0])
		var kbind: String = str(kspec[1])
		var kreq: int = int(kspec[2])
		var kicon_p: String = str(kspec[3])
		var kp := PanelContainer.new()
		kp.custom_minimum_size = Vector2(64, 52)
		kp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kp.add_theme_stylebox_override("panel", _make_hud_panel(Color(0.03, 0.05, 0.06, 0.62), Color(0.55, 0.62, 0.68, 0.55), 1, 2))
		ks_box.add_child(kp)
		var slot_root := Control.new()
		slot_root.custom_minimum_size = Vector2(58, 46)
		slot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kp.add_child(slot_root)
		var ic := TextureRect.new()
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 4
		ic.offset_right = -4
		ic.offset_top = 2
		ic.offset_bottom = -8
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if ResourceLoader.exists(kicon_p):
			ic.texture = load(kicon_p) as Texture2D
		ic.modulate = Color(0.76, 0.80, 0.84, 0.65)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(ic)
		var kl := Label.new()
		kl.text = "[%s]" % LoadoutConfig.get_bind_label(kbind)
		kl.add_theme_font_size_override("font_size", 10)
		kl.add_theme_color_override("font_color", Color(0.85, 0.90, 0.95, 0.90))
		kl.add_theme_constant_override("outline_size", 2)
		kl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		kl.position = Vector2(2, 0)
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(kl)
		var kc := Label.new()
		kc.text = "%d" % kreq
		kc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		kc.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		kc.offset_top = -14
		kc.offset_right = -2
		kc.add_theme_font_size_override("font_size", 11)
		kc.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98, 0.95))
		kc.add_theme_constant_override("outline_size", 2)
		kc.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		kc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_root.add_child(kc)
		if kid == "moab":
			kp.visible = false
		streak_hud_slots[kid] = {"panel": kp, "icon": ic, "label": kl, "count": kc, "req": kreq, "bind": kbind}

	# BO2 Top-Center Medal Popup Banner
	medal_box = VBoxContainer.new()
	medal_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	medal_box.offset_top = 86
	medal_box.offset_left = -200
	medal_box.offset_right = 200
	medal_box.alignment = BoxContainer.ALIGNMENT_CENTER
	medal_box.add_theme_constant_override("separation", 2)
	medal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal_box.visible = false
	root.add_child(medal_box)
	if tally.counting: root.add_child(RankBadge.new())
	root.add_child(tally.feed)
	tally.feed.chime.stream = load("res://sunset/audio/mw2_ui/mw2_ui_in.wav")
	tally.feed.blocked = func() -> bool: return killcam_active or pause_open or not finale.is_empty()
	medal_icon_rect = TextureRect.new()
	medal_icon_rect.custom_minimum_size = Vector2(74, 74)
	medal_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	medal_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	medal_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal_box.add_child(medal_icon_rect)
	medal_title_lbl = _make_label(medal_box, "", 20)
	medal_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	medal_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	medal_title_lbl.add_theme_constant_override("outline_size", 4)
	medal_title_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	medal_sub_lbl = _make_label(medal_box, "", 12)
	medal_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	medal_sub_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	medal_sub_lbl.add_theme_constant_override("outline_size", 3)
	medal_sub_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))

	# MW3 M.O.A.B. 10-Second Countdown Banner
	moab_hud_box = VBoxContainer.new()
	moab_hud_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	moab_hud_box.offset_top = 188
	moab_hud_box.offset_left = -220
	moab_hud_box.offset_right = 220
	moab_hud_box.alignment = BoxContainer.ALIGNMENT_CENTER
	moab_hud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moab_hud_box.visible = false
	root.add_child(moab_hud_box)
	var mhdr := _make_label(moab_hud_box, "⚠  TACTICAL M.O.A.B. INBOUND  ⚠", 17)
	mhdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mhdr.add_theme_color_override("font_color", Color(1.0, 0.32, 0.16))
	mhdr.add_theme_constant_override("outline_size", 4)
	mhdr.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	moab_hud_num = _make_label(moab_hud_box, "10.0", 38)
	moab_hud_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	moab_hud_num.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24))
	moab_hud_num.add_theme_constant_override("outline_size", 5)
	moab_hud_num.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	# Preload authentic BO2/BO1 3D blood burst & splatter VFX textures + shared materials (zero mid-combat shader stutters!)
	for bpath: String in [
		"res://assets/fx/blood/bo2_blood_burst_2.png",
		"res://assets/fx/blood/bo2_blood_gush.png",
		"res://assets/fx/blood/bo2_blood_drops.png",
		"res://assets/fx/blood/blood_splat_01.png",
		"res://assets/fx/blood/blood_splat_02.png",
		"res://assets/fx/blood/blood_splat_03.png",
	]:
		if ResourceLoader.exists(bpath):
			var bt := load(bpath) as Texture2D
			if bt != null:
				blood_fx_textures.append(bt)
				var bmat := StandardMaterial3D.new()
				bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				bmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
				bmat.vertex_color_use_as_albedo = true
				bmat.albedo_texture = bt
				bmat.albedo_color = Color(0.88, 0.05, 0.04, 1.0)
				blood_fx_mats.append(bmat)
	# Pre-build shared tracer, impact spark, and grenade meshes/materials once at load
	shared_tracer_mesh = BoxMesh.new()
	shared_tracer_mesh.size = Vector3(0.020, 0.020, 1.0)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(1.0, 0.85, 0.45)
	tmat.emission_enabled = true
	tmat.emission = Color(1.0, 0.72, 0.28)
	tmat.emission_energy_multiplier = 4.5
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shared_tracer_mesh.material = tmat
	shared_grenade_mesh = SphereMesh.new()
	shared_grenade_mesh.radius = 0.08
	shared_grenade_mesh.height = 0.16
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.22, 0.28, 0.20)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.25, 0.12)
	gmat.emission_energy_multiplier = 2.5
	shared_grenade_mesh.material = gmat
	if impact_spark_tex != null:
		shared_spark_mat = StandardMaterial3D.new()
		shared_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shared_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		shared_spark_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		shared_spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		shared_spark_mat.albedo_texture = impact_spark_tex
		shared_spark_mat.albedo_color = Color(1.0, 0.84, 0.48, 0.95)
	# Preload equipped sniper scope reticles so first ADS has zero disk hitch
	for st_i in slot_stats:
		var srp: String = str(st_i.get("scope_reticle", ""))
		if not srp.is_empty() and ResourceLoader.exists(srp) and not _scope_tex_cache.has(srp):
			_scope_tex_cache[srp] = load(srp) as Texture2D
	_ensure_killcam_viewmodel()
	if kc_vm != null:
		kc_vm.visible = false
	_warm_combat_effects()

	# 2. Crosshair + BO2 Hitmarker (damage_feedback.png) + Directional Damage Arc
	crosshair = Control.new()
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	knife_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	knife_reticle.hide()
	knife_reticle.draw.connect(_draw_knife_reticle)
	crosshair.add_child(knife_reticle)
	for rect_def in [
		[Vector2(-14, -1), Vector2(9, 2)],
		[Vector2(5, -1), Vector2(9, 2)],
		[Vector2(-1, -14), Vector2(2, 9)],
		[Vector2(-1, 5), Vector2(2, 9)],
	]:
		var tick := ColorRect.new()
		tick.color = Color(1, 1, 1, 0.88)
		tick.position = rect_def[0]
		tick.size = rect_def[1]
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crosshair.add_child(tick)
		crosshair_ticks.append(tick)

	var center_anchor := Control.new()
	center_anchor.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center_anchor)

	var hm_tex := TextureRect.new()
	hm_tex.texture = load("res://assets/hud/cod_hitmarker.png") as Texture2D if ResourceLoader.exists("res://assets/hud/cod_hitmarker.png") else _load_hud_tex("damage_feedback.png")
	hm_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hm_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hm_tex.size = Vector2(34, 34)
	hm_tex.position = Vector2(-17, -17)
	hm_tex.pivot_offset = Vector2(17, 17)
	hm_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hm_tex.modulate = Color(1, 1, 1, 0)
	center_anchor.add_child(hm_tex)
	hitmarker = hm_tex

	# Where the last hits came from: bold arcs around the crosshair (tools/build_hit_arc.py)
	var bo2_arc_tex: Texture2D = preload("res://assets/hud/hit_arc.png")
	damage_arrows.clear()
	for ai in 4:
		var dp := Control.new()
		dp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center_anchor.add_child(dp)
		var dt := TextureRect.new()
		dt.texture = bo2_arc_tex
		dt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		dt.size = Vector2(208, 72)
		dt.position = Vector2(-104, -200)
		dt.pivot_offset = Vector2(104, 30)
		dt.modulate = Color(1.0, 1.0, 1.0, 0.0)
		dt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dp.add_child(dt)
		damage_arrows.append({"pivot": dp, "tex": dt, "timer": 0.0, "max_t": 1.10, "source": Vector3.ZERO})
		if ai == 0:
			damage_dir_pivot = dp
			damage_dir_tex = dt

	# Domination HUD overlay root (floating A/B/C badges + BO2 capture progress bar) & optional FPS counter
	dom_hud_root = Control.new()
	dom_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dom_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dom_hud_root)

	dom_cap_box = PanelContainer.new()
	dom_cap_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	dom_cap_box.offset_left = -150
	dom_cap_box.offset_right = 150
	dom_cap_box.offset_top = 86
	dom_cap_box.offset_bottom = 134
	dom_cap_box.add_theme_stylebox_override("panel", _make_hud_panel(Color(0.05, 0.07, 0.11, 0.42), Color(0.32, 0.70, 0.98, 0.9), 2, 0))
	dom_cap_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dom_cap_box.visible = false
	root.add_child(dom_cap_box)
	var cap_vb := VBoxContainer.new()
	cap_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_vb.add_theme_constant_override("separation", 5)
	dom_cap_box.add_child(cap_vb)
	dom_cap_label = _make_label(cap_vb, "CAPTURING B", 14)
	dom_cap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cap_bg := ColorRect.new()
	cap_bg.color = Color(0.14, 0.18, 0.24, 0.9)
	cap_bg.custom_minimum_size = Vector2(260, 8)
	cap_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_vb.add_child(cap_bg)
	dom_cap_bar = ColorRect.new()
	dom_cap_bar.color = Color(0.28, 0.72, 1.0, 0.98)
	dom_cap_bar.size = Vector2(4, 8)
	dom_cap_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_bg.add_child(dom_cap_bar)

	fps_label = null

	stuck_label = _make_label(center_anchor, "STUCK!", 46)
	stuck_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stuck_label.size = Vector2(300, 60)
	stuck_label.position = Vector2(-150, -142)
	stuck_label.pivot_offset = Vector2(150, 30)
	stuck_label.add_theme_color_override("font_outline_color", Color(0.12, 0.0, 0.0, 0.95))
	stuck_label.add_theme_constant_override("outline_size", 10)
	stuck_label.hide()

	score_popup_label = _make_label(center_anchor, "+100", 24)
	score_popup_label.position = Vector2(38, -22)
	score_popup_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25))
	score_popup_label.modulate.a = 0.0

	reload_prompt_label = _make_label(center_anchor, "[R] RELOAD", 16)
	reload_prompt_label.position = Vector2(-52, 54)
	reload_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
	reload_prompt_label.visible = false

	scav_icon_rect = TextureRect.new()
	if ResourceLoader.exists("res://assets/hud/perks/scavenger_pickup.png"):
		scav_icon_rect.texture = load("res://assets/hud/perks/scavenger_pickup.png") as Texture2D
	scav_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scav_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	scav_icon_rect.size = Vector2(68, 34)
	scav_icon_rect.position = Vector2(-34, 24)
	scav_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scav_icon_rect.visible = false
	center_anchor.add_child(scav_icon_rect)

	mantle_prompt = HBoxContainer.new()
	mantle_prompt.position = Vector2(-68, 96)
	mantle_prompt.add_theme_constant_override("separation", 8)
	mantle_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mantle_prompt.visible = false
	center_anchor.add_child(mantle_prompt)
	var mantle_icon := TextureRect.new()
	mantle_icon.texture = _load_hud_tex("hint_mantle.png")
	mantle_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mantle_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mantle_icon.custom_minimum_size = Vector2(28, 28)
	mantle_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mantle_prompt.add_child(mantle_icon)
	var mantle_lbl := _make_label(mantle_prompt, "[SPACE] MANTLE", 15)
	mantle_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0))

	# 3. Top-Left: Authentic BO2 Nuketown 2025 Minimap Radar
	var map_panel := PanelContainer.new()
	map_panel.position = Vector2(20, 18)
	map_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var map_style := StyleBoxFlat.new()
	map_style.bg_color = Color(0.025, 0.04, 0.05, 0.72)
	map_style.set_border_width_all(1)
	map_style.border_color = Color(0.8, 0.9, 0.95, 0.38)
	map_panel.add_theme_stylebox_override("panel", map_style)
	root.add_child(map_panel)

	var map_vbox := VBoxContainer.new()
	map_vbox.add_theme_constant_override("separation", 4)
	map_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_panel.add_child(map_vbox)

	minimap_clip = Control.new()
	minimap_clip.custom_minimum_size = Vector2(MINIMAP_UI_SIZE, MINIMAP_UI_SIZE)
	minimap_clip.clip_contents = true
	minimap_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_vbox.add_child(minimap_clip)

	var map_bg := ColorRect.new()
	map_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_bg.color = Color(0.05, 0.08, 0.11, 0.90)
	map_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_clip.add_child(map_bg)

	minimap_map_pivot = Control.new()
	minimap_map_pivot.position = Vector2(MINIMAP_UI_SIZE * 0.5, MINIMAP_UI_SIZE * 0.5)
	minimap_map_pivot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_clip.add_child(minimap_map_pivot)

	minimap_map_tex = TextureRect.new()
	minimap_map_tex.texture = _load_hud_tex("compass_map_mp_nuked.png")
	minimap_map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap_map_tex.stretch_mode = TextureRect.STRETCH_SCALE
	var map_px := MINIMAP_UI_SIZE * MINIMAP_ZOOM
	minimap_map_tex.size = Vector2(map_px, map_px)
	minimap_map_tex.modulate = Color(0.92, 0.96, 1.0, 0.88)
	minimap_map_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_map_pivot.add_child(minimap_map_tex)

	# Soft radar trail ending in a bright, narrow leading edge.
	var sweep_tex := GradientTexture2D.new()
	sweep_tex.fill_to = Vector2.DOWN
	sweep_tex.gradient = Gradient.new()
	sweep_tex.gradient.offsets = PackedFloat32Array([0, 0.78, 0.94, 0.975, 1])
	sweep_tex.gradient.colors = PackedColorArray([Color("70eed900"), Color("70eed91b"), Color("92fff83c"), Color("c2fffebf"), Color("92fff800")])
	sweep_band = TextureRect.new()
	sweep_band.texture = sweep_tex
	sweep_band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sweep_band.size = Vector2(MINIMAP_UI_SIZE, 36)
	sweep_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_clip.add_child(sweep_band)

	# Portable Radar coverage & sonar pulse overlay on minimap
	minimap_radar_overlay = Control.new()
	minimap_radar_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	minimap_radar_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_radar_overlay.draw.connect(_draw_minimap_radar_overlay)
	minimap_clip.add_child(minimap_radar_overlay)

	# Match the alternating team slots assigned by _setup_bots.
	var enemy_blip_tex := _load_hud_tex("compassping_enemyfiring.png")
	for blip_index in LoadoutConfig.MAX_BOTS:
		var blip := TextureRect.new()
		if game_mode not in Party.SOLO and blip_index % 2 == 1:
			var arrow := Polygon2D.new()
			arrow.polygon = PackedVector2Array([Vector2(7, 1), Vector2(12, 12), Vector2(7, 9), Vector2(2, 12)])
			blip.add_child(arrow)
		else:
			blip.texture = enemy_blip_tex
		blip.pivot_offset = Vector2(7, 7)
		blip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		blip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		blip.size = Vector2(14, 14)
		blip.modulate = Color(1.0, 0.22, 0.18, 0.0)
		blip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		minimap_clip.add_child(blip)
		minimap_blips.append(blip)

	# Player center arrow (compassping_player.png)
	var plr_arrow := TextureRect.new()
	plr_arrow.texture = _load_hud_tex("compassping_player.png")
	plr_arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plr_arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plr_arrow.size = Vector2(18, 18)
	plr_arrow.position = Vector2(MINIMAP_UI_SIZE * 0.5 - 9.0, MINIMAP_UI_SIZE * 0.5 - 9.0)
	plr_arrow.modulate = Color(1.0, 0.88, 0.28, 1.0)
	plr_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_clip.add_child(plr_arrow)

	# Top-center grenade warning & subtle status strip
	var top_center := VBoxContainer.new()
	top_center.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top_center.offset_left = -166
	top_center.offset_right = 166
	top_center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top_center.offset_top = 18
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_center)

	var strip := PanelContainer.new()
	var strip_style := _make_hud_panel(Color(0.015, 0.027, 0.035, 0.32), Color.TRANSPARENT, 0, 0)
	strip_style.content_margin_top = 3
	strip_style.content_margin_bottom = 3
	strip.add_theme_stylebox_override("panel", strip_style)
	top_center.add_child(strip)
	var scores := HBoxContainer.new()
	scores.add_theme_constant_override("separation", 18)
	strip.add_child(scores)
	score_left = _make_label(scores, "", 18)
	match_timer_label = _make_label(scores, "%02d:00" % LoadoutConfig.match_minutes, 20)
	score_right = _make_label(scores, "", 18)
	for side in [score_left, score_right]:
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	score_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_left.add_theme_color_override("font_color", Color("94dbff"))
	score_right.add_theme_color_override("font_color", Color("ffa68d"))
	match_timer_label.custom_minimum_size.x = 72
	match_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_caption = _make_label(top_center, "", 12)
	score_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_caption.add_theme_constant_override("outline_size", 3)
	score_caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	grenade_warn = _make_label(top_center, "[ ! ] FRAG GRENADE", 20)
	grenade_warn.add_theme_color_override("font_color", Color(1.0, 0.30, 0.18))
	grenade_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grenade_warn.visible = false

	# Authentic Black Ops II Directional Grenade Danger Indicator (grenadeicon_32 + grenadepointer)
	grenade_ind_root = Control.new()
	grenade_ind_root.size = Vector2(64, 64)
	grenade_ind_root.pivot_offset = Vector2(32, 32)
	grenade_ind_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grenade_ind_root.visible = false
	root.add_child(grenade_ind_root)

	grenade_ind_ptr = TextureRect.new()
	grenade_ind_ptr.texture = load("res://assets/hud/bo2_grenade_pointer.png") as Texture2D if ResourceLoader.exists("res://assets/hud/bo2_grenade_pointer.png") else _load_hud_tex("bo2_grenade_pointer.png")
	grenade_ind_ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grenade_ind_ptr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	grenade_ind_ptr.size = Vector2(42, 22)
	grenade_ind_ptr.pivot_offset = Vector2(21, 32)
	grenade_ind_ptr.position = Vector2(11, 0)
	grenade_ind_ptr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grenade_ind_root.add_child(grenade_ind_ptr)

	hud_frag_tex = load("res://assets/hud/bo2_grenade_icon.png") as Texture2D if ResourceLoader.exists("res://assets/hud/bo2_grenade_icon.png") else _load_hud_tex("bo2_grenade_icon.png")
	hud_flash_tex = load("res://assets/hud/bo2_flash_icon.png") as Texture2D if ResourceLoader.exists("res://assets/hud/bo2_flash_icon.png") else hud_frag_tex
	hud_stun_tex = load("res://assets/hud/bo2_stun_icon.png") as Texture2D if ResourceLoader.exists("res://assets/hud/bo2_stun_icon.png") else hud_frag_tex
	hud_emp_tex = load("res://assets/hud/bo2_emp_icon.png") as Texture2D if ResourceLoader.exists("res://assets/hud/bo2_emp_icon.png") else hud_frag_tex
	grenade_ind_icon = TextureRect.new()
	grenade_ind_icon.texture = hud_frag_tex
	grenade_ind_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grenade_ind_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	grenade_ind_icon.size = Vector2(34, 34)
	grenade_ind_icon.position = Vector2(15, 15)
	grenade_ind_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grenade_ind_root.add_child(grenade_ind_icon)

	# Hold [F] Throwing Knife pickup prompt (bottom-center above stance/ammo)
	knife_pickup_label = Label.new()
	knife_pickup_label.text = "HOLD [F] TO PICK UP THROWING KNIFE"
	knife_pickup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	knife_pickup_label.add_theme_font_size_override("font_size", 17)
	knife_pickup_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.95))
	knife_pickup_label.add_theme_constant_override("outline_size", 4)
	knife_pickup_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	knife_pickup_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	knife_pickup_label.offset_top = -148
	knife_pickup_label.offset_bottom = -120
	knife_pickup_label.offset_left = -220
	knife_pickup_label.offset_right = 220
	knife_pickup_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	knife_pickup_label.visible = false
	root.add_child(knife_pickup_label)

	# MW2 Sniper Scope overlay (exact HxH centered square + left/right black bars sized directly from viewport rect)
	sniper_scope_overlay = Control.new()
	sniper_scope_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sniper_scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sniper_scope_overlay.visible = false
	root.add_child(sniper_scope_overlay)
	root.move_child(sniper_scope_overlay, 0)

	sniper_bar_l = ColorRect.new()
	sniper_bar_l.color = Color.BLACK
	sniper_bar_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sniper_scope_overlay.add_child(sniper_bar_l)

	sniper_bar_r = ColorRect.new()
	sniper_bar_r.color = Color.BLACK
	sniper_bar_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sniper_scope_overlay.add_child(sniper_bar_r)

	sniper_scope_tex = TextureRect.new()
	sniper_scope_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sniper_scope_tex.stretch_mode = TextureRect.STRETCH_SCALE
	sniper_scope_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/hud/mw2_sniper_scope.png"):
		sniper_scope_tex.texture = load("res://assets/hud/mw2_sniper_scope.png") as Texture2D
	sniper_scope_overlay.add_child(sniper_scope_tex)

	var bl_wrap := VBoxContainer.new()
	bl_wrap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bl_wrap.offset_left = 20
	bl_wrap.offset_bottom = -20
	bl_wrap.offset_top = -230
	bl_wrap.offset_right = 330
	bl_wrap.alignment = BoxContainer.ALIGNMENT_END
	bl_wrap.add_theme_constant_override("separation", 8)
	bl_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bl_wrap)

	killfeed = preload("res://sunset/kill_feed.gd").new()
	bl_wrap.add_child(killfeed)

	# Ammunition is drawn directly over the scene.
	var ammo_stack := VBoxContainer.new()
	ammo_stack.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ammo_stack.offset_right = -30
	ammo_stack.offset_bottom = -24
	ammo_stack.offset_left = -468
	ammo_stack.offset_top = -86
	ammo_stack.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ammo_stack.alignment = BoxContainer.ALIGNMENT_END
	ammo_stack.add_theme_constant_override("separation", 1)
	ammo_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ammo_stack)
	var ammo_row := HBoxContainer.new()
	ammo_row.alignment = BoxContainer.ALIGNMENT_END
	ammo_row.add_theme_constant_override("separation", 12)
	ammo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_stack.add_child(ammo_row)
	ammo_label = _make_label(ammo_row, "AMMO", 15)
	ammo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ammo_pips_box = HBoxContainer.new()
	ammo_pips_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ammo_pips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_row.add_child(ammo_pips_box)
	ammo_count = _make_label(ammo_row, "", 26)
	ammo_reserve = _make_label(ammo_row, "", 17)
	ammo_reserve.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ammo_reserve.add_theme_color_override("font_color", Color("cedbe4"))
	equipped_name = _make_label(ammo_stack, "", 15)
	equipped_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for label in [ammo_label, ammo_count, ammo_reserve, equipped_name]:
		label.add_theme_constant_override("outline_size", 3)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))

	_setup_killcam_hud(layer)


func _setup_killcam_hud(layer: CanvasLayer) -> void:
	# 1. Brief Death Banner (shown during the 1.35s BO2 killcam_delay before killcam starts)
	kc_death_banner = PanelContainer.new()
	kc_death_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	kc_death_banner.offset_left = -220
	kc_death_banner.offset_right = 220
	kc_death_banner.offset_top = -150
	kc_death_banner.offset_bottom = -92
	kc_death_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kc_death_banner.add_theme_stylebox_override("panel", _make_hud_panel(Color(0.08, 0.02, 0.02, 0.44), Color(0.95, 0.22, 0.16, 0.92), 3, 0))
	kc_death_banner.visible = false
	layer.add_child(kc_death_banner)
	kc_death_banner_label = _make_label(kc_death_banner, "KILLED BY WOODS  •  AN-94", 20)
	kc_death_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kc_death_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kc_death_banner_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.90))

	# 2. Full BO2 Killcam Overlay (letterbox bars, KILLCAM header, killer card, progress bar, YOU marker, skip prompt)
	kc_hud_root = Control.new()
	kc_hud_root.theme = preload("res://sunset/interface.gd").make_theme()
	kc_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kc_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kc_hud_root.visible = false
	layer.add_child(kc_hud_root)

	# Subtle warm cinematic vignette tint
	var kc_tint := ColorRect.new()
	kc_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kc_tint.color = Color(0.06, 0.02, 0.01, 0.14)
	kc_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kc_hud_root.add_child(kc_tint)

	# Top letterbox bar
	var top_bar := ColorRect.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_bottom = 72
	top_bar.color = Color(0.02, 0.02, 0.03, 0.42)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kc_hud_root.add_child(top_bar)

	var top_accent := ColorRect.new()
	top_accent.anchor_left = 0.0
	top_accent.anchor_right = 1.0
	top_accent.anchor_top = 0.0
	top_accent.anchor_bottom = 0.0
	top_accent.offset_top = 70
	top_accent.offset_bottom = 71
	top_accent.color = Color(0.92, 0.24, 0.14, 0.95)
	top_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kc_hud_root.add_child(top_accent)

	kc_title_label = _make_label(top_bar, "KILLCAM", 32)
	kc_title_label.position = Vector2(28, 16)
	kc_title_label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.94))

	var kc_sub := _make_label(top_bar, LoadoutConfig.get_mode_display_name(game_mode), 13)
	kc_sub.position = Vector2(182, 30)
	kc_sub.add_theme_color_override("font_color", Color(0.95, 0.52, 0.28))

	# Bottom letterbox bar
	var bot_bar := ColorRect.new()
	bot_bar.anchor_left = 0.0
	bot_bar.anchor_right = 1.0
	bot_bar.anchor_top = 1.0
	bot_bar.anchor_bottom = 1.0
	bot_bar.offset_top = -78
	bot_bar.color = Color(0.02, 0.02, 0.03, 0.42)
	bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kc_hud_root.add_child(bot_bar)

	var prog_bg := ColorRect.new()
	prog_bg.anchor_left = 0.0
	prog_bg.anchor_right = 1.0
	prog_bg.anchor_top = 0.0
	prog_bg.anchor_bottom = 0.0
	prog_bg.offset_bottom = 3
	prog_bg.color = Color(0.22, 0.16, 0.16, 0.85)
	prog_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_bar.add_child(prog_bg)

	kc_progress_bar = ColorRect.new()
	kc_progress_bar.anchor_left = 0.0
	kc_progress_bar.anchor_right = 0.0
	kc_progress_bar.anchor_top = 0.0
	kc_progress_bar.anchor_bottom = 0.0
	kc_progress_bar.offset_bottom = 3
	kc_progress_bar.color = Color(0.96, 0.30, 0.16, 1.0)
	kc_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_bar.add_child(kc_progress_bar)

	# BO2 Killer Calling Card (bottom-left)
	var card := PanelContainer.new()
	card.position = Vector2(28, 12)
	card.custom_minimum_size = Vector2(310, 54)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _make_hud_panel(Color(0.09, 0.04, 0.04, 0.48), Color(0.94, 0.32, 0.18, 0.92), 0, 4))
	bot_bar.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 1)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(cv)
	kc_killer_label = _make_label(cv, "KILLED BY  [BOT] WOODS", 17)
	kc_killer_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.90))
	kc_weapon_label = _make_label(cv, "AN-94  •  ASSAULT RIFLE", 12)
	kc_weapon_label.add_theme_color_override("font_color", Color(0.96, 0.68, 0.34))

	# Skip prompt (bottom-right)
	kc_skip_label = _make_label(bot_bar, "PRESS [SPACE] OR [F] TO SKIP", 16)
	kc_skip_label.anchor_left = 1.0
	kc_skip_label.anchor_right = 1.0
	kc_skip_label.anchor_top = 0.0
	kc_skip_label.anchor_bottom = 1.0
	kc_skip_label.offset_left = -320
	kc_skip_label.offset_right = -28
	kc_skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kc_skip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kc_skip_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))

	# Floating "YOU" indicator projected over victim's head during killcam
	kc_you_marker = Control.new()
	kc_you_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kc_you_marker.visible = false
	kc_hud_root.add_child(kc_you_marker)
	var you_lbl := _make_label(kc_you_marker, "YOU\n▼", 15)
	you_lbl.position = Vector2(-24, -44)
	you_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	you_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24))


func _draw_round(icon: Control) -> void:
	var w := icon.size.x
	var shade := Color(0, 0, 0, 0.72)
	icon.draw_rect(Rect2(-1, 3, w + 2, 14), shade)
	icon.draw_colored_polygon(PackedVector2Array([Vector2(0, 4), Vector2(w * 0.5, 0), Vector2(w, 4), Vector2(w, 13), Vector2(0, 13)]), Color.WHITE)
	icon.draw_rect(Rect2(0, 14, w, 2), Color.WHITE)


func _make_label(parent: Control, text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(l)
	return l


func _apply_tuning() -> void:
	mouse_sens_mult = LoadoutConfig.mouse_sens / 0.0022
	player_fov = LoadoutConfig.fov_deg
	if not third and cam != null:
		var ads_scale := (65.0 / HIP_FOV) if active_weapon == 1 else (float(move_cfg.get("adsZoomFov1", 50.0)) / HIP_FOV)
		cam.fov = lerpf(player_fov, player_fov * ads_scale, ads_alpha)


func _show_classes() -> void:
	if game_mode in Party.MODES: return
	pause_root.hide()
	picker.open(false,queued_class)

func _dismiss_picker() -> void:
	if picker.before_match:
		_pick_prematch_class(LoadoutConfig.active_class_idx)
	else:
		_show_pause_settings(false)
		change_button.grab_focus()


func _preview_loadout(index: int) -> void:
	# Skip transient focus while scrolling past multiple classes.
	await get_tree().create_timer(0.09,true,false,true).timeout
	if picker.visible and picker.selected==index and index!=LoadoutConfig.active_class_idx:
		_warm_class(index)

func _warm_class(index: int) -> void:
	var cc := LoadoutConfig.open_class(index)
	_warm_attachments(cc.primary, cc.get("primary_attachments", []))
	for slot in ["primary","secondary"]:
		var weapon := LoadoutConfig.get_weapon_def(cc[slot])
		_request_model(weapon.glb)
		_request_model("res://sunset/cast/world/%s_world.glb" % weapon.key)
	_warm_gear(LoadoutConfig.get_lethal_def(cc.lethal),LoadoutConfig.get_tactical_def(cc.tactical))

func _warm_attachments(weapon: String, wanted: Array) -> void:
	var gun: String = LoadoutConfig.get_weapon_def(weapon).key
	if Party.classes(game_mode) and not AttachmentPlay.Parts.clean(gun, wanted).is_empty():
		_request_model(AttachmentPlay.Parts.KIT % gun)

func _queue_class(index: int) -> void:
	_warm_class(index)
	queued_class = index
	_set_pause_open(false)
	score_popup_label.text = "NEXT SPAWN    /    " + str(LoadoutConfig.custom_classes[index].name)
	score_popup_timer = 2.0


func _equip_queued_class() -> void:
	if game_mode not in Party.MODES:
		LoadoutConfig.select_class(queued_class)
		LoadoutConfig.save_tuning()
	queued_class = -1
	if reloading:
		_cancel_reload()
	swapping = false
	burst_pending = 0
	vm_fire_timer = 0
	shot_timer = 0
	active_weapon = 0
	if equipped_guns != _gun_selection():
		_rebuild_guns()
	else:
		attach.reset()
	_init_equipment()
	view_anim = an94_anim
	vm_loco = "idle"
	_start_first_raise()
	perspective(third)
	_update_killstreak_hud()

func _rebuild_guns() -> void:
	attach.clear()
	loaded_parts.clear()
	for fx in muzzle_fx_roots:
		if is_instance_valid(fx) and fx.get_parent()==cam: fx.queue_free()
	for old in [an94_node, deagle_node]:
		old.get_parent().remove_child(old)
		old.queue_free()
	for mount in $Player/Operator.find_children("ThirdPerson*Attach*", "BoneAttachment3D", true, false):
		mount.get_parent().remove_child(mount)
		mount.queue_free()
	_init_loadout_weapons()
	_setup_view_animations()
	_setup_muzzle_fx()


func _show_pause_settings(show_settings: bool) -> void:
	if picker.visible and not picker.before_match:
		picker.hide()
		pause_root.show()
	if pause_main_box != null:
		pause_main_box.visible = not show_settings
	if pause_settings_box != null:
		pause_settings_box.visible = show_settings
		if pause_open:
			var target := pause_settings_box if show_settings else pause_main_box
			target.rail.get_child(0).grab_focus()


func _setup_prematch_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 18
	add_child(layer)

	# 1. On-screen countdown number (visible once class is picked while frozen in starting spawn)
	prematch_hud_box = VBoxContainer.new()
	prematch_hud_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	prematch_hud_box.offset_top = 124
	prematch_hud_box.offset_left = -220
	prematch_hud_box.offset_right = 220
	prematch_hud_box.alignment = BoxContainer.ALIGNMENT_CENTER
	prematch_hud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prematch_hud_box.visible = false
	layer.add_child(prematch_hud_box)

	var hdr := _make_label(prematch_hud_box, "MATCH STARTING IN", 15)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98, 0.92))
	hdr.add_theme_constant_override("outline_size", 4)
	hdr.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.78))

	prematch_hud_num = _make_label(prematch_hud_box, "15", 46)
	prematch_hud_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prematch_hud_num.add_theme_color_override("font_color", Color(1.0, 0.82, 0.24, 1.0))
	prematch_hud_num.add_theme_constant_override("outline_size", 6)
	prematch_hud_num.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))

	picker.hide()
	layer.add_child(picker)
	picker.dismissed.connect(_dismiss_picker)
	picker.previewed.connect(_preview_loadout)
	picker.chosen.connect(func(index: int):
		if picker.before_match:
			_pick_prematch_class(index)
		else:
			_queue_class(index))


func _begin_prematch() -> void:
	prematch_active = true
	prematch_timer = 15.0
	prematch_class_picked = false
	prematch_last_sec = 16
	if an94_node != null:
		an94_node.visible = false
	if deagle_node != null:
		deagle_node.visible = false
	picker.open(true)
	if prematch_hud_box != null:
		prematch_hud_box.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if game_mode in Party.MODES:
		_pick_prematch_class(LoadoutConfig.active_class_idx)
	# Play authentic MW2 Hans Zimmer round-start / spawn music during countdown
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var track_path: String = MW2_SPAWN_TRACKS[randi() % MW2_SPAWN_TRACKS.size()]
		if ResourceLoader.exists(track_path):
			var st := load(track_path) as AudioStream
			if st != null:
				if prematch_music_player == null:
					prematch_music_player = AudioStreamPlayer.new()
					add_child(prematch_music_player)
				prematch_music_player.stream = st
				prematch_music_player.volume_db = -6.0
				prematch_music_player.play()
		if prematch_tick_player == null and ResourceLoader.exists("res://sunset/audio/mw2_ui/mw2_countdown_tick.wav"):
			prematch_tick_player = AudioStreamPlayer.new()
			prematch_tick_player.stream = load("res://sunset/audio/mw2_ui/mw2_countdown_tick.wav") as AudioStream
			add_child(prematch_tick_player)


func _pick_prematch_class(index: int) -> void:
	prematch_class_picked = true
	picker.hide()
	if prematch_hud_box != null:
		prematch_hud_box.visible = prematch_active
	if not DisplayServer.get_name().to_lower().contains("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if index!=LoadoutConfig.active_class_idx: _warm_class(index)
	queued_class = index
	_equip_queued_class()


func _update_prematch(delta: float) -> void:
	if not prematch_active:
		return
	prematch_timer = maxf(0.0, prematch_timer - delta)
	var sec := ceili(prematch_timer)
	if sec != prematch_last_sec:
		prematch_last_sec = sec
		picker.countdown(sec)
		if prematch_hud_num != null:
			prematch_hud_num.text = str(sec)
		if sec <= 5 and sec >= 1:
			if prematch_tick_player != null and prematch_tick_player.stream != null:
				prematch_tick_player.volume_db = -6.5
				prematch_tick_player.pitch_scale = 1.12 if sec == 1 else 1.0
				prematch_tick_player.play()
			else:
				_play_sound("mw3_equip_semtex_beep", -10.0, 1.15 if sec == 1 else 0.92)
	if prematch_timer <= 0.0:
		prematch_active = false
		if not prematch_class_picked:
			_pick_prematch_class(LoadoutConfig.active_class_idx)
		if prematch_hud_box != null:
			prematch_hud_box.visible = false
		if prematch_music_player != null and prematch_music_player.playing:
			var tw := create_tween()
			tw.tween_property(prematch_music_player, "volume_db", -40.0, 2.5)
			tw.tween_callback(prematch_music_player.stop)
		_play_sound("wpn_an94_pickup_plr_00", -6.0, 1.25)
		if score_popup_label != null:
			score_popup_label.text = LoadoutConfig.get_mode_display_name(game_mode) + "  —  GO!"
			score_popup_timer = 1.6


func _setup_pause_menu() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	board.game = self
	board.hide()
	layer.add_child(board)
	final_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	final_fade.color = Color(0, 0, 0, 0)
	board.add_child(final_fade)
	final_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.visibility_changed.connect(func():
		if board.final_title.is_empty() and is_instance_valid(match_hud):
			match_hud.visible = not board.visible)

	pause_root = Control.new()
	pause_root.theme = preload("res://sunset/interface.gd").make_theme()
	pause_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_root.visible = false
	layer.add_child(pause_root)

	var blur := ColorRect.new()
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://sunset/class_blur.gdshader")
	blur.material = glass
	pause_root.add_child(blur)
	pause_root.add_child(pause_main_box)
	var page := pause_main_box
	page.action("RESUME GAME    [ESC]",_set_pause_open.bind(false))
	change_button = page.action("CHANGE CLASS",_show_classes)
	change_button.visible = game_mode not in Party.MODES
	replay_button = page.action("REPLAY LAST KILL",highlight.preview)
	page.action("SETTINGS",_show_pause_settings.bind(true))
	page.rail.add_child(HSeparator.new())
	page.action("MAIN MENU",func():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file("res://sunset/main_menu.tscn"))
	page.action("QUIT GAME",func(): get_tree().quit(),true)
	page.heading(LoadoutConfig.get_mode_display_name(game_mode))
	var location := Label.new()
	location.text = LoadoutConfig.get_selected_map().name.to_upper()
	location.add_theme_font_size_override("font_size",30)
	location.add_theme_stylebox_override("normal",Sheet.surface())
	location.custom_minimum_size.y = 64
	location.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	page.body.add_child(location)
	page.body.add_child(HSeparator.new())
	pause_class = Label.new()
	pause_class.add_theme_stylebox_override("normal",Sheet.surface())
	pause_class.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pause_class.custom_minimum_size.y = 52
	page.body.add_child(pause_class)

	pause_settings_box.hide()
	pause_root.add_child(pause_settings_box)
	display_page.hide()
	pause_root.add_child(display_page)
	var options := pause_settings_box.settings(sliders,display_page,_show_pause_settings.bind(false),_toggle_match_aim,_toggle_match_fps,_toggle_match_sprint,_cycle_replay)
	pause_aim_btn = options[0]
	pause_fps = options[1]
	pause_sprint_btn = options[2]
	pause_replay_btn = options[3]
	sliders.tuning_changed.connect(_apply_tuning)
	_refresh_pause_menu()

func _toggle_match_aim() -> void:
	aim_toggle_mode = not aim_toggle_mode
	LoadoutConfig.aim_toggle_mode = aim_toggle_mode
	LoadoutConfig.save_tuning()
	ads_toggled = false
	_refresh_pause_menu()

func _toggle_match_fps() -> void:
	LoadoutConfig.show_fps = not LoadoutConfig.show_fps
	LoadoutConfig.save_tuning()
	_refresh_pause_menu()

func _cycle_replay() -> void:
	LoadoutConfig.cycle_replay()
	_refresh_pause_menu()

func _toggle_match_sprint() -> void:
	sprint_toggle_mode = not sprint_toggle_mode
	LoadoutConfig.sprint_toggle_mode = sprint_toggle_mode
	LoadoutConfig.save_tuning()
	sprint_toggled = false
	_refresh_pause_menu()


func _refresh_pause_menu() -> void:
	if pause_aim_btn != null:
		pause_aim_btn.text = "AIM DOWN SIGHTS     /     " + ("TOGGLE" if aim_toggle_mode else "HOLD")
		pause_fps.text = "FPS COUNTER     /     " + ("ON" if LoadoutConfig.show_fps else "OFF")
		if pause_sprint_btn != null:
			pause_replay_btn.text = LoadoutConfig.replay_label()
			pause_sprint_btn.text = "SPRINT     /     " + ("TOGGLE" if sprint_toggle_mode else "HOLD")
		var cc := LoadoutConfig.open_class(LoadoutConfig.active_class_idx)
		pause_class.text = "%s     /     %s    +    %s" % [cc.name,cc.primary,cc.secondary]
		if game_mode in Party.MODES:
			pause_class.text = LoadoutConfig.get_mode_display_name(game_mode) + "    /    " + LoadoutConfig.primary_weapon
		if queued_class >= 0:
			pause_class.text += "     /     NEXT   %02d" % (queued_class+1)


func _set_pause_open(open: bool) -> void:
	board.hide()
	pause_open = open
	if open:
		sprint_toggled = false
	if not open and not picker.before_match:
		picker.hide()
	if pause_root != null:
		pause_root.visible = pause_open
	if pause_open:
		replay_button.disabled = highlight.clip.is_empty()
		_show_pause_settings(false)
		_refresh_pause_menu()
		ads_toggled = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		if not "--script" in OS.get_cmdline_args() and not DisplayServer.get_name().to_lower().contains("headless"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _start_first_raise() -> void:
	if view_anim != null and view_anim.has_animation("first_raise"):
		vm_loco = "first_raise"
		view_anim.play("first_raise", 0.0, 1.0)
		first_raise_elapsed = 0.0
		first_raise_cue_idx = 0
		first_raise_cues = [
			[0.0, "wpn_an94_1straise_plr", -6.0],
			[26.0 / 30.0, "fly_an94_bolt_back", -5.0],
			[33.0 / 30.0, "fly_an94_bolt_release", -4.5],
		]
	elif view_anim != null and view_anim.has_animation("idle"):
		vm_loco = "idle"
		view_anim.play("idle")


func build_collision() -> void:
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NuketownNav"
	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nav_mesh.filter_baking_aabb = AABB(Vector3(-58.0, -4.0, -34.0), Vector3(116.0, 12.0, 54.0))
	var nav_map_id := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(nav_map_id, 0.20)
	NavigationServer3D.map_set_cell_height(nav_map_id, 0.20)
	nav_mesh.cell_size = 0.20
	nav_mesh.cell_height = 0.20
	nav_mesh.agent_radius = 0.40
	nav_mesh.agent_height = 1.80
	nav_mesh.agent_max_climb = 0.40
	nav_mesh.agent_max_slope = 50.0
	nav_region.navigation_mesh = nav_mesh
	add_child(nav_region)

	var level := Node3D.new()
	level.name = "LevelCollision"
	nav_region.add_child(level)
	var cache := {}
	for group in [$Neighborhood, $SetDressing]:
		var pieces: Array = group.find_children("*", "MeshInstance3D", true, false)
		if group is MeshInstance3D:
			pieces.append(group)
		for obj in pieces:
			if group == $SetDressing:
				# Bolts, hinges and door handles: nobody sees their shadows, or them from the other end of the map.
				var across: float = (obj.get_aabb().size * obj.global_basis.get_scale().abs()).length()
				if "noshadow" in obj.name or across < 0.8: obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if across < 0.45: obj.visibility_range_end = maxf(20.0, across * 180.0)
				# The blue-house flag has invisible faces across the doorway at eye height.
				if obj.name == &"mp_flag_american_vertical_0":
					continue
				# These two overlapping leaf meshes share a single movement-only clip.
				if obj.name in ["t5_foliage_hedge_rounded01_27","t5_foliage_hedge_rounded01_272"]:
					continue
				if "military_police_car" in obj.name.to_lower():
					obj.visible = false
					continue
				if "tiara" in obj.name.to_lower() or "nuked_jeep" in obj.name.to_lower():
					if not _classify_car_mesh(obj):
						continue
				if obj.global_position.length() > 72 or "grass" in obj.name or "gobo" in obj.name or "foliage_plants" in obj.name.to_lower() or "foliage_shrub" in obj.name.to_lower() or "potted_plant" in obj.name.to_lower() or "pottedplant" in obj.name.to_lower():
					continue
				var size: Vector3 = obj.get_aabb().size * obj.global_basis.get_scale().abs()
				if size.y < 0.21 or size.length() < 0.48:
					continue
			if not cache.has(obj.mesh):
				cache[obj.mesh] = _level_shape(obj.mesh)
				BulletPath.learn(cache[obj.mesh], obj.mesh, obj.name)
			var col := CollisionShape3D.new()
			col.shape = cache[obj.mesh]
			var solid := StaticBody3D.new()
			solid.add_child(col)
			level.add_child(solid)
			solid.global_transform = obj.global_transform
			_apply_vehicle_glass(obj)
			if group == $SetDressing:
				_register_car_body(obj, solid)
				body_surface_map[solid] = _classify_surface_type(obj)
	var nav_path := "res://sunset/nuketown_nav.res"
	var baked: NavigationMesh
	if scene_file_path=="res://sunset/play.tscn" and not "--bake-match-data" in OS.get_cmdline_user_args() and ResourceLoader.exists(nav_path):
		baked = load(nav_path) as NavigationMesh
	if baked and baked.get_polygon_count()>0:
		nav_region.navigation_mesh = baked
	else:
		nav_region.bake_navigation_mesh(false)
		_trim_navmesh_to_playable(nav_region)
	_prepare_wrecks(level)
	nav_ready = true


# Reuse immutable geometry across rounds, never the collision bodies.
func _level_shape(mesh: Mesh) -> ConcavePolygonShape3D:
	var key := mesh.resource_path
	var shape: ConcavePolygonShape3D = level_shapes.get(key)
	if not shape:
		shape = mesh.create_trimesh_shape()
		shape.backface_collision = true
		if not key.is_empty():
			level_shapes[key] = shape
	return shape


# Build the collision from the same chassis that is revealed at detonation.
# Keep it out of the nav bake and avoid reading mesh data during a blast.
func _prepare_wrecks(level: Node3D) -> void:
	for ci in cars_list.size():
		var car: Dictionary = cars_list[ci]
		var main_wreck: MeshInstance3D = null
		var max_tris := -1
		for m in car["destroyed"]:
			var mi := m as MeshInstance3D
			if is_instance_valid(mi) and mi.mesh != null and mi.mesh.get_surface_count() > 0:
				# Read counts from mesh metadata without downloading GPU vertex buffers.
				var cnt: int = (mi.mesh as ArrayMesh).surface_get_array_index_len(0) if mi.mesh is ArrayMesh else 0
				if cnt <= 0 and mi.mesh is ArrayMesh:
					cnt = (mi.mesh as ArrayMesh).surface_get_array_len(0)
				if cnt > max_tris:
					max_tris = cnt
					main_wreck = mi
		if main_wreck == null:
			continue
		var col := CollisionShape3D.new()
		col.shape = _level_shape(main_wreck.mesh)
		BulletPath.learn(col.shape, main_wreck.mesh, "wreck")
		var body := StaticBody3D.new()
		body.collision_layer = 0
		body.collision_mask = 0
		body.add_child(col)
		level.add_child(body)
		body.global_transform = main_wreck.global_transform
		car.wreck = main_wreck
		car.wreck_body = body
		car_body_map[body] = ci
		body_surface_map[body] = "metal"


func _point_in_playable_map(x: float, z: float) -> bool:
	var inside := false
	var n := PLAYABLE_MAP_POLY.size()
	var j := n - 1
	for i in n:
		var pi := PLAYABLE_MAP_POLY[i]
		var pj := PLAYABLE_MAP_POLY[j]
		if ((pi.y > z) != (pj.y > z)) and (x < (pj.x - pi.x) * (z - pi.y) / (pj.y - pi.y) + pi.x):
			inside = not inside
		j = i
	return inside


func _trim_navmesh_to_playable(region: NavigationRegion3D) -> void:
	var src: NavigationMesh = region.navigation_mesh
	if src == null or src.get_polygon_count() == 0:
		return
	var src_verts: PackedVector3Array = src.get_vertices()
	var trimmed := NavigationMesh.new()
	trimmed.agent_radius = src.agent_radius
	trimmed.agent_height = src.agent_height
	trimmed.agent_max_climb = src.agent_max_climb
	trimmed.agent_max_slope = src.agent_max_slope
	trimmed.cell_size = src.cell_size
	trimmed.cell_height = src.cell_height
	trimmed.set_vertices(src_verts)
	for i in src.get_polygon_count():
		var poly: PackedInt32Array = src.get_polygon(i)
		if poly.is_empty():
			continue
		var cx := 0.0
		var cz := 0.0
		for idx in poly:
			var v := src_verts[idx]
			cx += v.x
			cz += v.z
		cx /= float(poly.size())
		cz /= float(poly.size())
		if _point_in_playable_map(cx, cz):
			trimmed.add_polygon(poly)
	region.navigation_mesh = trimmed


func _get_or_create_car(obj: MeshInstance3D) -> int:
	var car_key := "%.1f_%.1f" % [obj.global_position.x, obj.global_position.z]
	for ci in cars_list.size():
		if cars_list[ci]["key"] == car_key:
			return ci
	var idx := cars_list.size()
	cars_list.append({
		"key": car_key,
		"intact": [],
		"glass": [],
		"shattered": [],
		"damage": [],
		"destroyed": [],
		"bodies": [],
		"glass_bodies": [],
		"wreck": null,
		"wreck_body": null,
		"center": obj.global_position,
		"hp": 250.0,
		"windows_broken": false,
		"burning": false,
		"exploded": false,
		"fuse": -1.0,
		"smoke_cd": 0.0,
		"fire_light": null,
	})
	return idx


func _get_car_glass_mat() -> StandardMaterial3D:
	if car_glass_mat == null:
		car_glass_mat = StandardMaterial3D.new()
		car_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		car_glass_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		car_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		car_glass_mat.albedo_color = Color(0.28, 0.38, 0.40, 0.26)
		car_glass_mat.roughness = 0.08
		car_glass_mat.metallic = 0.20
	return car_glass_mat


func _apply_vehicle_glass(obj: MeshInstance3D) -> void:
	if obj == null or obj.mesh == null:
		return
	var gmat := _get_car_glass_mat()
	for s in obj.mesh.get_surface_count():
		var mat := obj.mesh.surface_get_material(s)
		if mat == null:
			continue
		var mlow := mat.resource_name.to_lower()
		if "mtl_bus_window" in mlow or ("veh_" in mlow and "glass" in mlow) or ("tiara" in mlow and "glass" in mlow) or ("jeep" in mlow and "glass" in mlow) or ("truck" in mlow and ("glass" in mlow or "window" in mlow)):
			obj.set_surface_override_material(s, gmat)


func _classify_car_mesh(obj: MeshInstance3D) -> bool:
	var ci := _get_or_create_car(obj)
	var mname := ""
	if obj.mesh != null and obj.mesh.get_surface_count() > 0:
		var mat := obj.mesh.surface_get_material(0)
		if mat != null:
			mname = mat.resource_name.to_lower()
	# Separate BO1 destructibledef layers so intact and destroyed cars NEVER overlap
	if "destroyed" in mname:
		obj.visible = false
		cars_list[ci]["destroyed"].append(obj)
		return false
	elif "shattered" in mname:
		obj.visible = false
		cars_list[ci]["shattered"].append(obj)
		return false
	elif "damage_parts" in mname:
		obj.visible = false
		cars_list[ci]["damage"].append(obj)
		return false
	elif "glass" in mname or "windshield" in mname or "window" in mname:
		obj.visible = true
		var gmat := _get_car_glass_mat()
		if obj.mesh != null:
			for s in obj.mesh.get_surface_count():
				obj.set_surface_override_material(s, gmat)
		cars_list[ci]["glass"].append(obj)
		return true
	else:
		obj.visible = true
		cars_list[ci]["intact"].append(obj)
		return true


func _register_car_body(obj: MeshInstance3D, solid: StaticBody3D) -> void:
	var low := obj.name.to_lower()
	if not ("tiara" in low or "nuked_jeep" in low):
		return
	var ci := _get_or_create_car(obj)
	solid.collision_mask = 0
	car_body_map[solid] = ci
	cars_list[ci].bodies.append(solid)
	if obj in cars_list[ci].glass:
		cars_list[ci].glass_bodies.append(solid)


func _collect_player_clips() -> void:
	player_clip_rids.clear()
	no_vault = [$PlayerClips/TownSign/Shape,$PlayerClips/TallBushClips/BushClip_t5_foliage_hedge_rounded01_27/Shape]
	var pc := get_node_or_null("PlayerClips")
	if pc == null:
		return
	for n in pc.find_children("*", "StaticBody3D", true, false):
		var sb := n as StaticBody3D
		if sb != null:
			player_clip_rids.append(sb.get_rid())


func _build_windows() -> void:
	var win_path := NUKETOWN_ASSETS_DIR + "windows.json"
	if not FileAccess.file_exists(win_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(win_path))
	if not (parsed is Array):
		return
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_mat.albedo_color = Color(0.76, 0.88, 0.96, 0.42)
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.12
	var gtex_path := NUKETOWN_ASSETS_DIR + "glass_window.png"
	if ResourceLoader.exists(gtex_path):
		glass_mat.albedo_texture = load(gtex_path) as Texture2D

	var win_root := Node3D.new()
	win_root.name = "BO1Windows"
	add_child(win_root)
	for entry in parsed:
		var pos_arr: Array = entry.get("pos", [])
		var uv_arr: Array = entry.get("uv", [])
		if pos_arr.size() < 9:
			continue
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		var norms := PackedVector3Array()
		var center := Vector3.ZERO
		var tri_count := pos_arr.size() / 9
		for t in tri_count:
			var i0 := t * 9
			var v0 := Vector3(float(pos_arr[i0]), float(pos_arr[i0 + 1]), float(pos_arr[i0 + 2]))
			var v1 := Vector3(float(pos_arr[i0 + 3]), float(pos_arr[i0 + 4]), float(pos_arr[i0 + 5]))
			var v2 := Vector3(float(pos_arr[i0 + 6]), float(pos_arr[i0 + 7]), float(pos_arr[i0 + 8]))
			var n := (v1 - v0).cross(v2 - v0).normalized()
			if n.length_squared() < 0.1:
				n = Vector3.UP
			verts.append(v0); verts.append(v1); verts.append(v2)
			norms.append(n); norms.append(n); norms.append(n)
			center += v0 + v1 + v2
			var u0 := t * 6
			if u0 + 5 < uv_arr.size():
				uvs.append(Vector2(float(uv_arr[u0]), float(uv_arr[u0 + 1])))
				uvs.append(Vector2(float(uv_arr[u0 + 2]), float(uv_arr[u0 + 3])))
				uvs.append(Vector2(float(uv_arr[u0 + 4]), float(uv_arr[u0 + 5])))
		center /= float(verts.size())

		var amesh := ArrayMesh.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		if uvs.size() == verts.size():
			arrays[Mesh.ARRAY_TEX_UV] = uvs
		amesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		amesh.surface_set_material(0, glass_mat)

		var mi := MeshInstance3D.new()
		mi.mesh = amesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		win_root.add_child(mi)

		var body := StaticBody3D.new()
		body.collision_layer = WINDOW_MASK
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		col.shape = amesh.create_trimesh_shape()
		body.add_child(col)
		win_root.add_child(body)

		var idx := windows_list.size()
		windows_list.append({"mesh": mi, "body": body, "center": center, "broken": false})
		body.set_meta("win_idx", idx)
		window_body_map[body] = idx


var soft_smoke_tex: Texture2D = null


func _get_soft_smoke_tex() -> Texture2D:
	if soft_smoke_tex != null:
		return soft_smoke_tex
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var lobes: Array[Vector3] = [
		Vector3(0.50, 0.50, 0.44),
		Vector3(0.36, 0.44, 0.28),
		Vector3(0.64, 0.46, 0.27),
		Vector3(0.47, 0.35, 0.26),
		Vector3(0.54, 0.63, 0.27),
		Vector3(0.38, 0.60, 0.23),
		Vector3(0.63, 0.59, 0.22),
	]
	for y in sz:
		var fy := (float(y) + 0.5) / float(sz)
		for x in sz:
			var fx := (float(x) + 0.5) / float(sz)
			var acc := 0.0
			for lb: Vector3 in lobes:
				var dx: float = fx - lb.x
				var dy: float = fy - lb.y
				var d: float = sqrt(dx * dx + dy * dy) / lb.z
				if d < 1.0:
					var w: float = 1.0 - d * d
					acc = maxf(acc, w * w)
			var edge_d := sqrt((fx - 0.5) * (fx - 0.5) + (fy - 0.5) * (fy - 0.5)) * 2.0
			var mask := clampf(1.0 - edge_d * edge_d, 0.0, 1.0)
			var alpha := clampf(acc * mask * 0.92, 0.0, 1.0)
			# Subtle top-lit volumetric shading inside the cloud puff
			var shade := clampf(0.86 + (0.5 - fy) * 0.22 + acc * 0.08, 0.72, 1.0)
			img.set_pixel(x, y, Color(shade, shade, shade * 1.01, alpha))
	img.generate_mipmaps()
	soft_smoke_tex = ImageTexture.create_from_image(img)
	return soft_smoke_tex


func _spawn_fx_sprite(tex_name: String, pos: Vector3, vel: Vector3, start_size: float, end_size: float, ttl: float, additive := false, gravity := 0.0, grid := 1, tint := Color(1, 1, 1, 1), soft_fade := false) -> void:
	var sp := Sprite3D.new()
	var tex: Texture2D = null
	if tex_name == "__soft_smoke__":
		tex = _get_soft_smoke_tex()
	else:
		var tpath := tex_name if tex_name.begins_with("res://") else NUKETOWN_ASSETS_DIR + tex_name
		tex = _effect_texture(tpath)
	sp.texture = tex
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = false
	sp.shaded = false
	sp.modulate = tint
	if grid > 1:
		sp.hframes = grid
		sp.vframes = grid
		sp.frame = 0
	if additive: sp.render_priority = 4
	sp.material_override = _particle_material(tex, additive)
	sp.pixel_size = start_size / maxf(float(tex.get_width() / grid) if tex != null else 128.0, 1.0)
	add_child(sp)
	sp.global_position = pos
	fx_particles.append({
		"node": sp,
		"vel": vel,
		"grav": gravity,
		"age": 0.0,
		"ttl": ttl,
		"s0": start_size,
		"s1": end_size,
		"grid": grid,
		"tint": tint,
		"spin": 0.0,
		"soft_fade": soft_fade,
	})
	if hands.note("sprite",[[tex_name,pos,vel,start_size,end_size,ttl,additive,gravity,grid,tint,soft_fade],fx_particles.back()]): sp.layers = 0


func _update_fx_particles(delta: float) -> void:
	for i in range(fx_particles.size() - 1, -1, -1):
		var fx: Dictionary = fx_particles[i]
		fx["age"] += delta
		var t: float = float(fx["age"]) / maxf(float(fx["ttl"]), 0.01)
		var n: Node3D = fx["node"]
		if t >= 1.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			fx_particles.remove_at(i)
			continue
		if fx.age < 0.0:
			continue
		var vel: Vector3 = fx["vel"]
		if fx.has("burst"):
			n.visible = true
			vel *= exp(-2.15 * delta)
		if fx.has("ember"):
			vel *= exp(-1.85 * delta)
			n.look_at(n.global_position+vel)
			var thickness := 1.12 * (1.0-t*t)
			n.scale = Vector3(thickness,thickness,vel.length()*0.031*(1.0-t))
		vel.y -= float(fx["grav"]) * delta
		if bool(fx.get("soft_fade", false)):
			vel *= maxf(0.0, 1.0 - delta * 1.35)
		fx["vel"] = vel
		n.global_position += vel * delta
		if absf(float(fx["spin"])) > 0.01:
			n.rotate_x(float(fx["spin"]) * delta)
			n.rotate_z(float(fx["spin"]) * 0.7 * delta)
		if fx.has("emp_mat"):
			var emat: StandardMaterial3D = fx["emp_mat"]
			var eased_t := 1.0 - pow(1.0 - t, 2.2)
			var sz_e := lerpf(float(fx["s0"]), float(fx["s1"]), eased_t)
			if bool(fx.get("emp_ring", false)):
				n.scale = Vector3(sz_e, 0.24, sz_e)
			else:
				n.scale = Vector3.ONE * sz_e
			var bt: Color = fx["tint"]
			emat.albedo_color = Color(bt.r, bt.g, bt.b, bt.a * (1.0 - t * t))
		elif n is Sprite3D:
			var sp := n as Sprite3D
			var growth := 1.0 - pow(1.0-t,3.0) if fx.has("burst") else t
			var sz := lerpf(float(fx["s0"]), float(fx["s1"]), growth)
			var g := int(fx["grid"])
			if sp.texture != null:
				sp.pixel_size = sz / maxf(float(sp.texture.get_width() / g), 1.0)
			if g > 1 and not fx.has("fixed_tile"):
				sp.frame = mini(g * g - 1, int(floor(t * float(g * g))))
			var base_tint: Color = fx["tint"]
			if fx.has("cloud"):
				var shade := Color(0.97,0.52,0.23).lerp(base_tint,smoothstep(0.0,0.23,t))
				shade.a = base_tint.a*smoothstep(0.0,0.14,t)*(1.0-smoothstep(0.26,1.0,t))
				sp.modulate = shade
			elif bool(fx.get("soft_fade", false)):
				var fade_in := clampf(t / 0.18, 0.0, 1.0)
				var fade_out := clampf((1.0 - t) / 0.42, 0.0, 1.0)
				sp.modulate = Color(base_tint.r, base_tint.g, base_tint.b, base_tint.a * fade_in * fade_out)
			else:
				sp.modulate = Color(base_tint.r, base_tint.g, base_tint.b, base_tint.a * (1.0 - t * t))


# Keep one emitter per cue per physics tick. A single blast can break many
# panes together, so let only the nearest pane play the shared glass sample.
var destruction_frame := -1
var destruction_emitters := {}

func _play_destruction(key: String, origin: Vector3, peak_db: float, reach: float, near_range: float) -> void:
	if not sounds.has(key):
		return
	var tick := Engine.get_physics_frames()
	if tick != destruction_frame:
		destruction_frame = tick
		destruction_emitters.clear()
	var source := destruction_emitters.get(key) as AudioStreamPlayer3D
	if is_instance_valid(source):
		if cam.global_position.distance_squared_to(origin) < cam.global_position.distance_squared_to(source.global_position):
			source.global_position = origin
		return
	source = AudioStreamPlayer3D.new()
	source.stream = sounds[key]
	source.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	source.unit_size = near_range
	source.max_distance = reach
	source.volume_db = peak_db
	source.max_db = peak_db
	source.pitch_scale = randf_range(0.96, 1.04)
	source.finished.connect(source.queue_free)
	add_child(source)
	source.global_position = origin
	destruction_emitters[key] = source
	source.play()


func _shatter_window(widx: int, impact_dir := Vector3.ZERO) -> void:
	if widx < 0 or widx >= windows_list.size():
		return
	var w: Dictionary = windows_list[widx]
	if w["broken"]:
		return
	if online and not online.applying: online.send([3,online.lives[online.me],widx,1])
	w["broken"] = true
	var mi: MeshInstance3D = w["mesh"]
	var body: StaticBody3D = w["body"]
	if is_instance_valid(mi):
		mi.visible = false
	if is_instance_valid(body):
		body.collision_layer = 0
	_play_destruction("glass_window_break_med1", w.center, -2.0, 42.0, 6.0)
	var center: Vector3 = w["center"]
	var smat := shard_material
	for _s in 14:
		var shard := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(randf_range(0.08, 0.19), randf_range(0.08, 0.19))
		qm.material = smat
		shard.mesh = qm
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shard)
		shard.global_position = center + Vector3(randf_range(-0.42, 0.42), randf_range(-0.42, 0.42), randf_range(-0.42, 0.42))
		shard.rotation = Vector3(randf_range(0, TAU), randf_range(0, TAU), randf_range(0, TAU))
		var svel := impact_dir * randf_range(2.2, 5.2) + Vector3(randf_range(-1.8, 1.8), randf_range(0.4, 2.4), randf_range(-1.8, 1.8))
		fx_particles.append({
			"node": shard,
			"vel": svel,
			"grav": 13.5,
			"age": 0.0,
			"ttl": randf_range(0.55, 0.95),
			"s0": 1.0,
			"s1": 1.0,
			"grid": 1,
			"tint": Color.WHITE,
			"spin": randf_range(-11.0, 11.0),
		})


# streak is the killstreak that did it, so its victims are not counted as yours.
func _damage_car(car_idx: int, dmg: float, streak := "") -> void:
	if car_idx < 0 or car_idx >= cars_list.size():
		return
	var car: Dictionary = cars_list[car_idx]
	if car["exploded"]:
		return
	if online and not online.applying:
		online.send([4,online.lives[online.me],car_idx,int(dmg)])
		return
	car["cause"] = streak if not streak.is_empty() else "car"
	car["hp"] = maxf(0.0, float(car["hp"]) - dmg)
	if float(car["hp"]) <= 180.0 and not car["windows_broken"]:
		car["windows_broken"] = true
		for body in car.glass_bodies:
			body.collision_layer = 0
		for m in car["glass"]:
			if is_instance_valid(m): m.visible = false
		for m in car["shattered"]:
			if is_instance_valid(m): m.visible = true
		for m in car["damage"]:
			if is_instance_valid(m): m.visible = true
		_play_destruction("glass_window_break_med1", car.center, -15.0, 30.0, 3.0)
	if float(car["hp"]) <= 125.0 and not car["burning"]:
		car["burning"] = true
		var fl := OmniLight3D.new()
		fl.light_color = Color(1.0, 0.45, 0.12)
		fl.light_energy = 5.5
		fl.omni_range = 6.5
		add_child(fl)
		fl.global_position = Vector3(car["center"]) + Vector3.UP * 1.15
		car["fire_light"] = fl
	if float(car["hp"]) <= 0.0 and float(car["fuse"]) < 0.0:
		car["fuse"] = 0.70


func _update_cars(delta: float) -> void:
	for ci in cars_list.size():
		var car: Dictionary = cars_list[ci]
		if car["burning"] and not car["exploded"]:
			if is_instance_valid(car["fire_light"]):
				var fl: OmniLight3D = car["fire_light"]
				fl.light_energy = 4.5 + 2.5 * absf(sin(float(Time.get_ticks_msec()) * 0.018 + float(ci)))
			car["smoke_cd"] -= delta
			if float(car["smoke_cd"]) <= 0.0:
				car["smoke_cd"] = 0.18
				var cpos: Vector3 = car["center"]
				_spawn_fx_sprite("exp_flame.png", cpos + Vector3(randf_range(-0.6, 0.6), 0.9, randf_range(-0.6, 0.6)), Vector3(0, 1.2, 0), 0.95, 1.35, 0.45, true, 0.0, 2, Color(1.0, 0.85, 0.45, 0.92))
				_spawn_fx_sprite("exp_smoke.png", cpos + Vector3(randf_range(-0.5, 0.5), 1.2, randf_range(-0.5, 0.5)), Vector3(randf_range(-0.3, 0.3), 2.1, randf_range(-0.3, 0.3)), 1.0, 2.6, 1.6, false, 0.0, 1, Color(0.25, 0.24, 0.23, 0.55))
		if not car["exploded"] and float(car["fuse"]) >= 0.0:
			car["fuse"] -= delta
			if float(car["fuse"]) <= 0.0:
				_explode_car(ci)


func _explode_car(car_idx: int) -> void:
	var car: Dictionary = cars_list[car_idx]
	if car["exploded"]:
		return
	car["exploded"] = true
	for body in car.glass_bodies:
		body.collision_layer = 0
	for mark in bullet_holes.duplicate():
		if is_instance_valid(mark) and mark.get_meta("vehicle",-1) == car_idx:
			_expire_mark(weakref(mark))
	var cpos: Vector3 = car["center"]
	if is_instance_valid(car["fire_light"]):
		car["fire_light"].queue_free()
		car["fire_light"] = null

	_play_destruction("car_exp_pcm", cpos, -10.0, 75.0, 5.0)
	_play_destruction("car_debris_pcm", cpos, -17.0, 42.0, 3.5)

	# 1:1 BO1 model swap:
	# - For tiara sedans: show ONLY the main charred chassis (largest destroyed mesh, hiding detached doors/hood)
	# - For nuked_jeep (no separate destroyed mesh): hide glass & char body/tires black
	if car.wreck != null:
		for key in ["intact", "glass", "shattered", "damage"]:
			for m in car[key]:
				if is_instance_valid(m):
					m.visible = false
		for body in car.bodies:
			body.collision_layer = 0
		car.wreck.visible = true
		car.wreck_body.collision_layer = 1
	else:
		for m in car["glass"]:
			if is_instance_valid(m):
				m.visible = false
		var charred := StandardMaterial3D.new()
		charred.albedo_color = Color(0.075, 0.07, 0.068, 1.0)
		charred.roughness = 0.92
		charred.metallic = 0.18
		for m in car["intact"]:
			var mi := m as MeshInstance3D
			if is_instance_valid(mi) and mi.mesh != null:
				for s in mi.mesh.get_surface_count():
					mi.set_surface_override_material(s, charred)

	# BO1 ground scorch decal (glo_dec_blast_round_c.png — white background multiply decal, so use BLEND_MODE_MUL + unshaded white)
	var scorch_path := NUKETOWN_ASSETS_DIR + "exp_scorch.png"
	if ResourceLoader.exists(scorch_path):
		var dec := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(5.4, 5.4)
		qm.material = scorch_material
		dec.mesh = qm
		dec.rotation_degrees.x = -90.0
		dec.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dec)
		dec.global_position = Vector3(cpos.x, cpos.y + 0.03, cpos.z)

	# BO1 animated explosion fireball (fxt_exp_fire.png 2x2), glow (fxt_exp_glow.png), smoke plume, sparks & debris
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.58, 0.18)
	flash.light_energy = 26.0
	flash.omni_range = 18.0
	add_child(flash)
	flash.global_position = cpos + Vector3.UP * 1.4
	tracers.append({"node": flash, "ttl": 0.35})

	_spawn_fx_sprite("exp_glow.png", cpos + Vector3.UP * 1.2, Vector3(0, 0.5, 0), 3.2, 6.8, 0.38, true, 0.0, 1, Color(1.0, 0.72, 0.25, 0.95))
	for fb in 3:
		var off := Vector3(randf_range(-0.9, 0.9), 0.8 + float(fb) * 0.45, randf_range(-0.9, 0.9))
		_spawn_fx_sprite("exp_fire.png", cpos + off, Vector3(off.x * 1.2, 2.2 + float(fb) * 0.7, off.z * 1.2), 1.8, 5.2, 0.68, true, 0.0, 2, Color(1.0, 0.88, 0.55, 0.98))
	for sm in 6:
		var soff := Vector3(randf_range(-1.1, 1.1), 1.0 + float(sm) * 0.3, randf_range(-1.1, 1.1))
		_spawn_fx_sprite("exp_smoke.png", cpos + soff, Vector3(randf_range(-0.7, 0.7), randf_range(2.2, 3.8), randf_range(-0.7, 0.7)), 1.6, 5.4, randf_range(2.6, 4.2), false, 0.0, 1, Color(0.18, 0.17, 0.16, 0.72))
	for spk in 10:
		var sdir := Vector3(randf_range(-1.0, 1.0), randf_range(0.5, 1.4), randf_range(-1.0, 1.0)).normalized()
		_spawn_fx_sprite("exp_spark.png", cpos + Vector3.UP * 1.0, sdir * randf_range(5.5, 11.0), 0.35, 0.12, randf_range(0.6, 1.1), true, 14.0, 1, Color(1.0, 0.75, 0.30, 1.0))

	# Exact BO1 destructible_car_mp radial damage: 256 u (6.50 m) radius, 300 inner -> 75 outer + camera shake
	var exp_radius := 6.50
	for bot in bots:
		if online and not online.is_bot_slot(bot.slot):
			continue
		if not bot.alive:
			if online:
				continue
			continue
		var d := cpos.distance_to(bot.body.position + Vector3.UP * 0.7)
		if d <= exp_radius:
			var dmg := int(lerpf(300.0, 75.0, d / exp_radius))
			if not online: _damage_bot(bot, dmg, false, null, Vector3.ZERO, 4.2, Vector3.ZERO, false, str(cars_list[car_idx].get("cause", "car")))
	var pd := cpos.distance_to(actor.position + Vector3.UP * 0.7)
	if pd <= 15.0:
		var shake := clampf(1.0 - pd / 15.0, 0.0, 1.0)
		viewkick_vel.x += deg_to_rad(6.0 * shake)
		viewkick_vel.y += deg_to_rad(randf_range(-4.0, 4.0) * shake)
	if pd <= exp_radius and not player_dead and not killcam_active:
		var pdmg := perks.blast(lerpf(300.0, 75.0, pd / exp_radius))
		player_hp = maxi(0, player_hp - pdmg)
		player_hurt_timer = 0.65
		player_regen_delay = HEALTH_REGEN_DELAY
		player_regen_tick = 0.0
		_trigger_damage_indicator(cpos)
		if player_hp <= 0:
			player_hp = MAX_HEALTH
			reset_player(true)


func _active_vm_node() -> Node3D:
	return deagle_node if active_weapon == 1 else an94_node


func _current_mag_size() -> int:
	return _slot_clip_size(active_weapon)


func perspective(outside: bool) -> void:
	third = outside
	orbit = 0.0
	cam.set_cull_mask_value(2, third)
	var hiding_gun_for_equip := (equip_phase in ["hold", "throw"]) or (not streak_anim_key.is_empty() and streak_anim_phase != "putaway") or (player_melee_active and player_melee_phase == "knife") or (prematch_active and not prematch_class_picked)
	an94_node.visible = (not third) and (active_weapon == 0) and (not hiding_gun_for_equip)
	deagle_node.visible = (not third) and (active_weapon == 1) and (not hiding_gun_for_equip)
	if (equip_phase in ["hold", "throw"]) and equip_vm_nodes.has(equip_active_slot) and is_instance_valid(equip_vm_nodes[equip_active_slot]):
		(equip_vm_nodes[equip_active_slot] as Node3D).visible = not third
	if not streak_anim_key.is_empty() and streak_anim_phase != "putaway" and streak_vm_nodes.has(streak_anim_key) and is_instance_valid(streak_vm_nodes[streak_anim_key]):
		(streak_vm_nodes[streak_anim_key] as Node3D).visible = not third
	if knife_vm_node != null and is_instance_valid(knife_vm_node):
		knife_vm_node.visible = (not third) and player_melee_active and player_melee_phase == "knife"
	var ads_scale := (65.0 / HIP_FOV) if active_weapon == 1 else (float(move_cfg.get("adsZoomFov1", 50.0)) / HIP_FOV)
	cam.fov = THIRD_FOV if third else lerpf(player_fov, player_fov * ads_scale, ads_alpha)
	position_camera()


func _input(event: InputEvent) -> void:
	if not finale.is_empty() or not match_winner.is_empty():
		return
	if event is InputEventKey and (event.keycode == LoadoutConfig.get_bind("scoreboard") or event.physical_keycode == LoadoutConfig.get_bind("scoreboard")):
		board.visible = event.pressed and not pause_open
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if picker.visible:
			_dismiss_picker()
			get_viewport().set_input_as_handled()
			return
		if pause_open and display_page.visible:
			display_page.back()
		elif pause_open and pause_settings_box.visible:
			_show_pause_settings(false)
		else:
			_set_pause_open(not pause_open)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if picker.visible or pause_open or not finale.is_empty():
		return
	if not match_winner.is_empty() and (player_dead or killcam_active):
		return
	if killcam_active:
		if (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_SPACE, KEY_F, KEY_ENTER]) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			_end_killcam_and_respawn()
		return
	if _eliminated():
		if spectator and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			spectator.cycle(self,1 if event.button_index==MOUSE_BUTTON_LEFT else -1)
		return
	if player_dead:
		if waiting_after_replay: return
		if death_timer < KC_DEATH_DELAY - 0.35:
			if (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_SPACE, KEY_F]) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
				_end_killcam_and_respawn()
		return
	var pair := attach.paired(active_weapon)
	if event is InputEventMouseButton and event.pressed:
		if ls_tablet_open:
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if stance != Stance.DIVE and not reloading and vm_loco != "first_raise":
				if aim_toggle_mode and not pair:
					ads_toggled = not ads_toggled
					if ads_toggled:
						sprint_toggled = false
						sprinting = false
				else:
					sprinting = false
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not ls_tablet_open:
		var concuss_look := lerpf(1.0, 0.03, smoothstep(0.0, 0.75, concuss_timer))
		var magnified: bool = active_weapon < slot_stats.size() and not str(slot_stats[active_weapon].get("thermal", "")).is_empty()
		var covered := attach.covered(active_weapon)
		var ads_mult := LoadoutConfig.scoped_aim_sens if covered or magnified else LoadoutConfig.aim_sens
		if magnified and not (covered and _slot_is_sniper(active_weapon)):
			ads_mult *= 0.7
		ads_mult *= attach.zoom_aim(active_weapon)
		var sens := lerpf(0.0022, 0.0013 * ads_mult, ads_alpha) * mouse_sens_mult * concuss_look
		var rx: float = event.relative.x
		var ry: float = event.relative.y
		if concuss_timer > 0.35:
			rx = clampf(rx, -26.0, 26.0)
			ry = clampf(ry, -26.0, 26.0)
		if third and event.alt_pressed:
			orbit = wrapf(orbit - rx * 0.004 * concuss_look, -PI, PI)
		else:
			actor.rotation.y -= rx * sens
		pitch = clampf(pitch - ry * sens, -1.35, 1.3)
		sway.x = clampf(sway.x - rx * 0.00045, -0.035, 0.035)
		sway.y = clampf(sway.y + ry * 0.00045, -0.035, 0.035)
	if event is InputEventKey and event.pressed and not event.echo:
		var pk: int = (event as InputEventKey).physical_keycode
		if ls_tablet_open:
			if pk == KEY_ESCAPE:
				_close_lightning_tablet(false)
			return
		if not match_winner.is_empty() and pk in [KEY_HOME, KEY_B, KEY_L]:
			return
		if prematch_active:
			if pk == LoadoutConfig.get_bind("third_person") and prematch_class_picked:
				perspective(not third)
			return
		if pk == LoadoutConfig.get_bind("primary"):
			_select_weapon_slot(0)
		elif pk == LoadoutConfig.get_bind("secondary"):
			_select_weapon_slot(1)
		elif pk == LoadoutConfig.get_bind("swap_weapon"):
			_start_weapon_switch()
		elif pk == LoadoutConfig.get_bind("streak_uav"):
			_activate_killstreak("uav")
		elif pk == LoadoutConfig.get_bind("streak_lightning"):
			_activate_killstreak("lightning")
		elif pk == LoadoutConfig.get_bind("streak_swarm"):
			_activate_killstreak("swarm")
		elif pk == LoadoutConfig.get_bind("streak_moab"):
			_activate_killstreak("moab")
		elif pk == LoadoutConfig.get_bind("third_person"):
			perspective(not third)
		elif pk == LoadoutConfig.get_bind("reload"):
			_start_reload()
		elif pk == LoadoutConfig.get_bind("attachment"):
			attach.toggle()
		elif pk == LoadoutConfig.get_bind("interact") and (perks.throw_back() or drops.grab()):
			pass
		elif pk == LoadoutConfig.get_bind("lethal"):
			_start_equip_use("lethal")
		elif pk == LoadoutConfig.get_bind("tactical"):
			_start_equip_use("tactical")
		elif pk == LoadoutConfig.get_bind("melee"):
			_start_player_melee()
		elif pk == LoadoutConfig.get_bind("jump"):
			_handle_jump()
		elif pk == LoadoutConfig.get_bind("crouch"):
			_handle_crouch()
		elif pk == LoadoutConfig.get_bind("prone") or pk == KEY_CTRL:
			_handle_prone()
		elif (online or game_mode == "chamber") and pk in [KEY_HOME,KEY_B,KEY_L]:
			return
		elif pk == KEY_HOME:
			reset_player()
		elif pk == KEY_B:
			_toggle_bots()
		elif pk == KEY_L:
			$Sun.rotation_degrees = Vector3(-14, -22, 0) if $Sun.rotation_degrees.y < -80 else Vector3(-12, -119, 0)


func reset_player(record_death_site := false) -> void:
	prone_blend_left = 0.0
	sprint_toggled = false
	_detach_bolts(null)
	actor.collision_layer = 2
	_cancel_reload()
	swapping = false
	swap_phase = ""
	swap_timer = 0.0
	swap_target = 0
	shot_timer = 0.0
	vm_fire_timer = 0.0
	burst_pending = 0
	burst_count = 0
	step_smooth = 0.0
	active_weapon = 0
	if carried[0] or carried[1]:
		carried = [{}, {}]
		if queued_class < 0: _rebuild_guns()
	if view_anim: view_anim.stop()
	view_anim = an94_anim
	vm_loco = "idle"
	if view_anim and view_anim.has_animation("idle"):
		view_anim.play("idle",0.0)
		view_anim.advance(0)
	if infection and infection.to_equip:
		infection.arm_player()
		infection.say("YOU ARE INFECTED")
	if queued_class >= 0:
		_equip_queued_class()
	if record_death_site:
		_record_spawn_death(actor.position, 1)
	var sp := _pick_respawn(player_last_spawn, null)
	if not sp.is_empty():
		player_last_spawn = int(sp["idx"])
		actor.position = sp["pos"]
		actor.rotation = Vector3(0.0, float(sp["yaw"]), 0.0)
	else:
		actor.transform = spawn
	actor.velocity = Vector3.ZERO
	pitch = 0.02
	stance = Stance.STAND
	sprinting = false
	sprint_stamina = SPRINT_MAX_TIME
	sprint_exhausted = false
	sprint_up_required = false
	_cancel_player_melee()
	dive_phase = ""
	dive_slide = 0.0
	dive_pause = 0.0
	mantling = false
	mantle_dip = 0.0
	mantle_clip = ""
	on_ladder = false
	active_ladder = -1
	ladder_dip = 0.0
	eye_height = EYE_STAND
	ads_toggled = false
	ads_held = false
	ads_alpha = 0.0
	viewkick = Vector2.ZERO
	viewkick_vel = Vector2.ZERO
	hip_spread_add = 0.0
	player_hp = MAX_HEALTH
	player_veryhurt = false
	was_veryhurt = false
	heartbeat_timer = 0.0
	player_hurt_timer = 0.0
	blood_dir_timer = 0.0
	damage_dir_timer = 0.0
	stuck_timer = 0.0
	for d_entry: Dictionary in damage_arrows:
		d_entry["timer"] = 0.0
	player_prev_pos = actor.position
	player_step_dist = 0.0
	player_air_vy = 0.0
	player_regen_delay = 0.0
	player_regen_tick = 0.0
	attach.reset()
	perks.reset()
	weapon_ammo = [1,0] if game_mode == "chamber" else [0,0] if infection and infection.has_knife(null) else [_slot_clip_size(0), _slot_clip_size(1)]
	weapon_reserve = [0,0] if game_mode == "chamber" or (infection and infection.has_knife(null)) else [_slot_start_ammo(0), _slot_start_ammo(1)]
	ammo = weapon_ammo[active_weapon]
	reserve = weapon_reserve[active_weapon]
	lethal_ammo = int(LoadoutConfig.get_lethal_def().get("count", 1))
	tactical_ammo = int(LoadoutConfig.get_tactical_def().get("count", 2))
	equip_active_slot = ""
	equip_phase = ""
	equip_cook_time = 0.0
	equip_anim_timer = 0.0
	knife_pickup_hold = 0.0
	if knife_pickup_label != null:
		knife_pickup_label.visible = false
	_sync_third_person_weapon()
	flash_blind_timer = 0.0
	concuss_timer = 0.0
	concuss_flash_timer = 0.0
	concuss_sway_t = 0.0
	for k in equip_vm_nodes.keys():
		if is_instance_valid(equip_vm_nodes[k]):
			(equip_vm_nodes[k] as Node3D).visible = false
	perspective(third)
	actor.reset_physics_interpolation()
	cam.reset_physics_interpolation()


# Bodies of others move their bones 60 times a second or more often, in turns, not for every picture.
var anim_turn := 0

func _animate_bodies(delta: float) -> void:
	anim_turn += 1
	var every := 3 if delta < 0.0055 else (2 if delta < 0.0085 else 1)
	for bot in bots:
		if bot.anim == null: continue
		bot.anim_wait += delta
		if (anim_turn + bot.slot) % every == 0:
			bot.anim.advance(bot.anim_wait)
			bot.anim_wait = 0.0


func _process(_delta: float) -> void:
	_animate_bodies(_delta)
	if not pending_models.is_empty(): _collect_models()
	if finale.is_empty():
		highlight.advance(_delta, bots_enabled and not (prematch_active or pause_open or player_dead or killcam_active or board.visible))
		_apply_ads_animation()
	elif finale.get("k",-1) >= 0:
		_apply_ads_animation() # after the animation player has posed the arms


func _physics_process(delta: float) -> void:
	if online and not online.tick(delta):
		return
	if match_winner.is_empty(): _sync_stage()
	if finale.is_empty():
		_update_prematch(delta)
		if infection: infection.tick(delta)
		# Online the match goes on behind a killcam.
		if (online or not killcam_active) and not prematch_active:
			record_time += delta
		if not prematch_active and not online:
			if match_winner.is_empty():
				match_time_left = maxf(0.0, match_time_left - delta)
				if solo_career:
					solo_seconds += delta
					var total_ms := roundi(solo_seconds*1000)
					if not player_dead:
						solo_career.add(slot_defs[active_weapon].key,"ms",total_ms-solo_career.elapsed_ms)
					solo_career.elapsed_ms = total_ms
			_check_result(delta)
		elif online and not match_winner.is_empty():
			_check_result(delta)
	if not finale.is_empty():
		_play_final(delta)
		return
	# Run normal gameplay through the two-second finish. The result is locked.
	if killcam_active:
		_update_killcam(delta)
		return
	if player_dead and _eliminated():
		if spectator == null:
			spectator = preload("res://sunset/chamber_view.gd").new()
			score_popup_timer = 0
			hitmarker_timer = 0
			blood_dir_timer = 0
			for arrow in damage_arrows: arrow.timer = 0
			_cancel_player_melee()
			actor.collision_layer = 0
			actor.collision_mask = 0
			actor.hide()
			cam.set_cull_mask_value(2,false)
			kc_death_banner.hide()
			deagle_node.hide()
		_update_tracers(delta)
		_update_fx_particles(delta)
		_update_cars(delta)
		_update_bots(delta)
		_record_killcam_frame()
		spectator.follow(self,delta)
		return
	if player_dead:
		_update_player_death(delta)
		return
	var axes := Vector3.ZERO
	var wants_sprint := false
	if not pause_open and not prematch_active and not ls_tablet_open:
		axes = Vector3(
			int(Input.is_physical_key_pressed(LoadoutConfig.get_bind("move_right"))) - int(Input.is_physical_key_pressed(LoadoutConfig.get_bind("move_left"))),
			0,
			int(Input.is_physical_key_pressed(LoadoutConfig.get_bind("move_back"))) - int(Input.is_physical_key_pressed(LoadoutConfig.get_bind("move_forward"))))
		var shift_down := Input.is_physical_key_pressed(LoadoutConfig.get_bind("sprint"))
		if not shift_down:
			sprint_up_required = false
		var holding_aim := (not aim_toggle_mode) and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		var blocked := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or holding_aim or mantling or on_ladder or player_melee_active
		if sprint_toggle_mode:
			if shift_down and not sprint_prev_down and not blocked and axes.z < 0:
				sprint_toggled = not sprint_toggled
			if axes.z >= 0 or blocked or sprint_exhausted:
				sprint_toggled = false
			wants_sprint = sprint_toggled
		else:
			sprint_toggled = false
			wants_sprint = shift_down and not sprint_up_required and axes.z < 0 and not blocked
		sprint_prev_down = shift_down
		if wants_sprint:
			ads_toggled = false
	if pause_open or not Input.is_key_pressed(KEY_ALT):
		orbit = move_toward(orbit, 0.0, delta * 6.0)
	move_player(delta, axes, wants_sprint)


func _check_ladder_attach(axes: Vector3) -> void:
	if on_ladder or mantling or stance == Stance.DIVE or stance == Stance.PRONE or axes.z >= 0:
		return
	for li in NUKETOWN_LADDERS.size():
		var lad: Dictionary = NUKETOWN_LADDERS[li]
		var lpos: Vector3 = lad["pos"]
		var hdist := Vector2(actor.global_position.x - lpos.x, actor.global_position.z - lpos.z).length()
		if hdist <= float(lad["radius"]) and actor.global_position.y >= float(lad["min_y"]) and actor.global_position.y <= float(lad["top_y"]) - 0.15:
			on_ladder = true
			active_ladder = li
			sprinting = false
			ads_toggled = false
			stance = Stance.STAND
			if reloading:
				_cancel_reload()
			actor.velocity = Vector3.ZERO
			return


func _update_ladder(delta: float, axes: Vector3) -> void:
	if active_ladder < 0 or active_ladder >= NUKETOWN_LADDERS.size():
		on_ladder = false
		return
	var lad: Dictionary = NUKETOWN_LADDERS[active_ladder]
	var lpos: Vector3 = lad["pos"]
	var top_y: float = float(lad["top_y"])
	var min_y: float = float(lad["min_y"])
	var climb_vel := 0.0
	if axes.z < 0:
		climb_vel = 3.1
	elif axes.z > 0:
		climb_vel = -2.8
	# Gently center on the trellis face while climbing
	var to_lad := Vector2(lpos.x - actor.global_position.x, lpos.z - actor.global_position.z)
	actor.velocity = Vector3(to_lad.x * 4.0, climb_vel, to_lad.y * 4.0)
	actor.move_and_slide()
	if actor.global_position.y >= top_y - 0.05 and axes.z < 0:
		actor.global_position = lad["top_exit"]
		actor.velocity = Vector3.ZERO
		on_ladder = false
		active_ladder = -1
		floor_grace = 0.18
	elif actor.global_position.y <= min_y + 0.05 and axes.z > 0:
		on_ladder = false
		active_ladder = -1
		actor.velocity = Vector3.ZERO
	elif Vector2(actor.global_position.x - lpos.x, actor.global_position.z - lpos.z).length() > float(lad["radius"]) + 0.35:
		on_ladder = false
		active_ladder = -1


func move_player(delta: float, axes: Vector3, wants_sprint: bool) -> void:
	ladder_dip = move_toward(ladder_dip, 1.0 if on_ladder else 0.0, delta * 7.0)
	stair_climb_grace = maxf(0.0, stair_climb_grace - delta)
	if not on_ladder:
		_check_ladder_attach(axes)
	if on_ladder:
		_update_ladder(delta, axes)
	elif mantling:
		_update_mantle(delta)
	elif stance == Stance.DIVE:
		sprinting = false
		if not actor.is_on_floor():
			dive_left_floor = true
		actor.velocity.x = dive_dir.x * DIVE_SPEED
		actor.velocity.z = dive_dir.z * DIVE_SPEED
		actor.velocity.y -= GRAVITY * delta
		actor.move_and_slide()
		if dive_left_floor and actor.is_on_floor():
			stance = Stance.PRONE
			dive_phase = "out"
			dive_slide = DIVE_SLIDE_TIME
			dive_pause = DIVE_POST_PAUSE
			vm_loco = "d2p_out"
			# Authentic BO2 dive-to-prone surface landing thud + d2p_out
			var dsurf := _get_footstep_surface(actor.position)
			var dgrp := "dive_land_" + ("wood" if (dsurf == "wood" or dsurf == "carpet") else ("dirt" if (dsurf == "grass" or dsurf == "dirt") else "concrete"))
			_play_sfx_group(dgrp, -6.5, 0.95, 1.05)
			_play_vm_timed("d2p_out", float(move_cfg.get("dtpOutTime", 0.25)), 0.04)
	elif dive_slide > 0.0:
		dive_slide = maxf(0.0, dive_slide - delta)
		var slide_frac := dive_slide / DIVE_SLIDE_TIME
		actor.velocity.x = dive_dir.x * DIVE_SPEED * 0.55 * slide_frac
		actor.velocity.z = dive_dir.z * DIVE_SPEED * 0.55 * slide_frac
		actor.velocity.y -= GRAVITY * delta
		actor.move_and_slide()
	else:
		if actor.is_on_floor():
			floor_grace = 0.18
		else:
			floor_grace = maxf(0.0, floor_grace - delta)
		if dive_pause > 0.0:
			dive_pause = maxf(0.0, dive_pause - delta)
		# MW2 sprint stamina (player_sprintTime = 4.0s, player_sprintMinTime = 1.0s); Marathon doubles it, its Pro has no end
		var has_marathon: bool = LoadoutConfig.has_pro("marathon")
		if has_marathon:
			sprint_stamina = SPRINT_MAX_TIME
			sprint_exhausted = false
		var can_sprint_stamina: bool = has_marathon or (not sprint_exhausted and sprint_stamina > 0.0)
		if wants_sprint and can_sprint_stamina and shot_timer == 0.0 and dive_pause == 0.0 and floor_grace > 0.0 and vm_loco != "first_raise" and equip_active_slot.is_empty() and concuss_timer <= 0.35:
			if reloading:
				_cancel_reload()
			if stance != Stance.STAND:
				stance = Stance.STAND
			if not sprinting and eye_height >= EYE_CROUCH:
				sprinting = true
				vm_loco = "sprint_in"
				_play_vm_timed("sprint_in", float(move_cfg.get("sprintInTime", 0.20)), 0.08)
		else:
			if sprinting:
				sprinting = false
				if not reloading and stance != Stance.PRONE:
					vm_loco = "sprint_out"
					# The weapon has to come up again before it fires. Steady Aim Pro halves that.
					perks.sprint_ready = float(move_cfg.get("sprintOutTime", 0.20)) * (0.5 if LoadoutConfig.has_pro("steady_aim") else 1.0)
					_play_vm_timed("sprint_out", perks.sprint_ready, 0.08)
		if not has_marathon:
			if sprinting:
				sprint_stamina = maxf(0.0, sprint_stamina - delta * (0.5 if LoadoutConfig.has_perk("marathon") else 1.0))
				if sprint_stamina <= 0.0:
					sprint_exhausted = true
			else:
				sprint_stamina = minf(SPRINT_MAX_TIME, sprint_stamina + delta * 1.15)
				if sprint_exhausted and sprint_stamina >= SPRINT_MIN_TIME:
					sprint_exhausted = false

		var move_scale := 1.00 if active_weapon == 1 else float(move_cfg.get("moveSpeedScale", 0.95))
		if active_weapon < slot_stats.size() and not slot_stats[active_weapon].is_empty():
			move_scale = float(slot_stats[active_weapon].get("move_scale", move_scale))
		var pace := BASE_G_SPEED * move_scale
		if sprinting:
			pace = BASE_G_SPEED * SPRINT_MULT * move_scale
		elif stance == Stance.CROUCH:
			pace = BASE_G_SPEED * CROUCH_MULT * move_scale
		elif stance == Stance.PRONE:
			pace = BASE_G_SPEED * PRONE_MULT * move_scale
		if LoadoutConfig.has_perk("lightweight"):
			pace *= PerkPlay.LIGHT
		if ads_alpha > 0.25 and not sprinting:
			pace *= 0.45
		if concuss_timer > 0.0:
			pace *= lerpf(1.0, 0.28, clampf(concuss_timer / 2.2, 0.0, 1.0))
		if dive_pause > 0.0:
			pace = 0.0

		var move_vec := axes
		if sprinting:
			move_vec.x *= SPRINT_STRAFE
		elif axes.z > 0:
			move_vec.z *= 0.7
		elif axes.x != 0 and axes.z == 0:
			move_vec.x *= 0.8
		var desired := actor.basis * (move_vec.normalized() if move_vec.length_squared() > 1.0 else move_vec) * pace
		_walk(desired, delta)

	if actor.position.y < -9 or Vector2(actor.position.x, actor.position.z).length() > 66:
		reset_player()

	_update_stance(delta)
	_update_player_footsteps(delta)
	whizby_cd = maxf(0.0, whizby_cd - delta)
	_update_weapon_switch(delta)
	_update_ads(delta)
	_update_cues(delta)
	_update_tracers(delta)
	_update_fx_particles(delta)
	_update_cars(delta)
	_update_grenades(delta)
	_update_player_equipment(delta)
	_update_player_melee(delta)
	_update_killstreaks(delta)
	_update_scavenger_packs(delta)
	_update_bots(delta)
	perks.update(delta)
	tally.update(delta)
	gear.update(delta)
	if game_mode == "dom" and match_winner.is_empty():
		_update_domination(delta)
	_record_killcam_frame()

	hitmarker_timer = maxf(0.0, hitmarker_timer - delta)
	player_hurt_timer = maxf(0.0, player_hurt_timer - delta)
	# Exact BO2 _healthoverlay.gsc::playerhealthregen()
	if not online and player_hp < MAX_HEALTH and player_hp > 0:
		if float(player_hp) / float(MAX_HEALTH) <= HEALTH_OVERLAY_CUTOFF:
			player_veryhurt = true
		player_regen_delay = maxf(0.0, player_regen_delay - delta)
		if player_regen_delay <= 0.0:
			if player_veryhurt:
				player_regen_tick += delta
				while player_regen_tick >= HEALTH_REGEN_TICK and player_hp < MAX_HEALTH:
					player_regen_tick -= HEALTH_REGEN_TICK
					player_hp = mini(MAX_HEALTH, player_hp + int(round(float(MAX_HEALTH) * HEALTH_REGEN_RATE)))
			else:
				player_hp = MAX_HEALTH
	else:
		player_veryhurt = false
		player_regen_tick = 0.0

	shot_timer = maxf(0.0, shot_timer - delta)
	vm_fire_timer = maxf(0.0, vm_fire_timer - delta)
	muzzle_timer = maxf(0.0, muzzle_timer - delta)
	left_muzzle_timer = maxf(0.0, left_muzzle_timer - delta)
	attach.cool_down(delta)
	if muzzle_light != null:
		muzzle_light.light_energy = 4.8 * clampf(maxf(muzzle_timer, left_muzzle_timer) / 0.055, 0.0, 1.0)
	for wi in muzzle_fx_roots.size():
		var fx := muzzle_fx_roots[wi]
		if not is_instance_valid(fx):
			continue
		var lit := left_muzzle_timer if wi >= 2 else muzzle_timer
		if wi % 2 == active_weapon and lit > 0.0 and not third:
			fx.visible = true
			var m_frac := clampf(lit / 0.055, 0.0, 1.0)
			var intensity := clampf(m_frac * 1.4, 0.0, 1.0)
			muzzle_fx_tongues[wi].albedo_color = Color(1.0, 0.90, 0.68, intensity)
			muzzle_fx_bursts[wi].albedo_color = Color(1.0, 0.82, 0.45, intensity)
			muzzle_fx_glows[wi].albedo_color = Color(1.0, 0.65, 0.22, intensity * 0.85)
		else:
			fx.visible = false

	if ammo == 0 and reserve > 0 and not reloading and not swapping and equip_active_slot.is_empty() and not sprinting and not mantling and not on_ladder and vm_loco != "first_raise" and shot_timer <= 0.0 and vm_fire_timer <= 0.0:
		_start_reload()
	if burst_pending > 0:
		burst_pending_timer -= delta
		if burst_pending_timer <= 0.0 and not reloading and not swapping and equip_active_slot.is_empty() and ammo > 0:
			burst_pending -= 1
			var bf_t: float = 0.064
			if active_weapon < slot_stats.size() and not slot_stats[active_weapon].is_empty():
				bf_t = float(slot_stats[active_weapon].get("fire_time", 0.064))
			burst_pending_timer = bf_t
			shot_timer = 0.0
			_fire(true)

	attach.pair_bursts(delta)
	var pair := attach.paired(active_weapon)
	var left_down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var right_down := pair and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if not pause_open and not prematch_active and not ls_tablet_open and streak_anim_key.is_empty() and not player_melee_active and (left_down or right_down) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if stance != Stance.DIVE and not mantling and not on_ladder and vm_loco != "first_raise" and not swapping and equip_active_slot.is_empty() and perks.sprint_ready <= 0.0:
			if pair:
				attach.pair_triggers(left_down, right_down)
			elif _slot_is_full_auto(active_weapon) or trigger_released:
				_fire(false)
				trigger_released = false
	else:
		burst_count = 0
		trigger_released = true
		attach.loose = [true, true]

	var speed := Vector2(actor.get_real_velocity().x, actor.get_real_velocity().z).length()
	var moving := speed > 0.25 and actor.is_on_floor()
	stride = move_toward(stride, 1.0 if moving else 0.0, delta * 7.0)
	phase += delta * speed * 2.25

	_update_body_anim(delta, moving)
	_update_loco_anim(axes, speed)
	_update_crosshair(delta, speed)
	position_camera()
	_update_hud(delta)


# One tick on foot at the speed the player asks for.
func _walk(desired: Vector3, delta: float) -> void:
	var along := desired
	# Against a wall or a bump only the part along it counts. Aiming for the full speed would brake the slide to a halt.
	if actor.is_on_wall():
		var out := actor.get_wall_normal()
		out.y = 0.0
		out = out.normalized()
		if along.dot(out) < 0.0:
			along = along.slide(out)
			var full := desired.length()
			along = along.normalized() * full * pow(along.length() / full, 0.7) # glance off rather than scrape
	var accel := 30.0 if actor.is_on_floor() else 6.0
	actor.velocity.x = move_toward(actor.velocity.x, along.x, delta * accel)
	actor.velocity.z = move_toward(actor.velocity.z, along.z, delta * accel)
	if player_melee_active and player_melee_lunge_timer > 0.0:
		actor.velocity.x = player_melee_lunge_vel.x
		actor.velocity.z = player_melee_lunge_vel.z
		desired = Vector3.ZERO
	actor.velocity.y -= GRAVITY * delta
	_move_with_step_up(actor, delta, true, desired)


# wish: where the player wants to go. The velocity no longer shows it once a wall or a step has stopped it.
var step_probe_wait := 0.0 # a wall that is no step is not tried again at once

func _move_with_step_up(body: CharacterBody3D, delta: float, is_player: bool, wish := Vector3.ZERO) -> void:
	if is_player:
		step_probe_wait = maxf(0.0, step_probe_wait - delta)
	var strict_on_floor := body.is_on_floor()
	var was_on_floor := strict_on_floor or (is_player and floor_grace > 0.0)
	var pre_pos := body.global_position
	var orig_vel := body.velocity
	# Pay back any extra horizontal distance from clearing a stair nosing so stair speed == flat speed
	if is_player and step_up_debt > 0.0:
		var h_spd := Vector2(orig_vel.x, orig_vel.z).length()
		if h_spd > 0.2 and was_on_floor:
			var step_tick := h_spd * delta
			var pay := minf(step_up_debt, step_tick * 0.45)
			step_up_debt -= pay
			var scale_down := clampf(1.0 - (pay / maxf(step_tick, 0.0001)), 0.55, 1.0)
			body.velocity.x *= scale_down
			body.velocity.z *= scale_down
		else:
			step_up_debt = maxf(0.0, step_up_debt - delta * 2.0)
	var pre_vel := body.velocity
	body.move_and_slide()
	if is_player and step_up_debt > 0.0:
		body.velocity.x = orig_vel.x
		body.velocity.z = orig_vel.z
	if not was_on_floor or pre_vel.y > 0.6:
		return
	var wish_h := Vector3(orig_vel.x, 0.0, orig_vel.z)
	if body.is_on_wall() and wish.length_squared() > wish_h.length_squared():
		wish_h = Vector3(wish.x, 0.0, wish.z)
	var wish_spd := wish_h.length()
	if wish_spd < 0.2:
		return
	var wish_dir := wish_h / wish_spd
	var moved_h := Vector3(body.global_position.x - pre_pos.x, 0.0, body.global_position.z - pre_pos.z)
	var expected_dist := wish_spd * delta

	# Smooth step-down onto stairs/curbs so going downstairs sticks to every single step unless you jump
	if (strict_on_floor or (is_player and floor_grace > 0.0)) and pre_vel.y <= 0.5:
		var moved_y := body.global_position.y - pre_pos.y
		if not body.is_on_floor():
			var cur_xf := Transform3D(body.global_transform.basis, body.global_position)
			var snap_col := KinematicCollision3D.new()
			if body.test_move(cur_xf, Vector3.DOWN * 0.52, snap_col):
				var drop := snap_col.get_travel()
				if drop.y < -0.004 and snap_col.get_normal().y >= 0.55:
					body.global_position += drop
					body.velocity.y = 0.0
					body.apply_floor_snap()
					if is_player:
						step_smooth = clampf(step_smooth - (body.global_position.y - pre_pos.y), -STEP_HEIGHT, STEP_HEIGHT)
						floor_grace = 0.18
					return
		elif moved_y < -0.02 and is_player:
			step_smooth = clampf(step_smooth - moved_y, -STEP_HEIGHT, STEP_HEIGHT)

	# The continuous ramp already follows the floor. Stair probes would add
	# extra forward travel and camera compensation on each sloped contact.
	if body.is_on_floor() and body.get_floor_normal().y < 0.985 and moved_h.dot(wish_dir) > expected_dist * 0.5:
		return
	var moved_y_up := body.global_position.y - pre_pos.y
	if is_player and moved_y_up > 0.004 and body.is_on_floor():
		stair_climb_grace = 0.40
	if moved_h.dot(wish_dir) >= expected_dist * 0.85:
		return

	if is_player:
		if step_probe_wait > 0.0:
			return
		step_probe_wait = 0.04 # taken back below when there is a step
	var base_xf := Transform3D(body.global_transform.basis, pre_pos)
	var step_dist := maxf(expected_dist, 0.025)
	var probe_dists: Array[float] = [step_dist]
	var probe_heights: Array[float] = [0.18, 0.32, 0.46]
	if not is_player:
		probe_dists = [step_dist, 0.10, 0.23, 0.36]
	if is_player:
		probe_dists = [step_dist, 0.055, 0.085, 0.13]
		probe_heights = [0.16, 0.26, STEP_HEIGHT]
	# Probe from lowest to highest step height so stairs under doorways/overhangs still step cleanly
	for try_h: float in probe_heights:
		var lift_xf := base_xf
		# If a stair nosing / deck lip overhangs directly above pre_pos, back off 3 cm before lifting
		if body.test_move(lift_xf, Vector3.UP * try_h):
			var backed_xf := base_xf.translated(-wish_dir * 0.03)
			if body.test_move(base_xf, -wish_dir * 0.03) or body.test_move(backed_xf, Vector3.UP * try_h):
				continue
			lift_xf = backed_xf
		var lifted_xf := lift_xf.translated(Vector3.UP * try_h)
		for dist_try: float in probe_dists:
			var step_motion: Vector3 = wish_dir * dist_try
			if body.test_move(lifted_xf, step_motion):
				continue
			var forward_xf := lifted_xf.translated(step_motion)
			var down_col := KinematicCollision3D.new()
			if body.test_move(forward_xf, Vector3.DOWN * (try_h + 0.06), down_col):
				var hit_pos := forward_xf.origin + down_col.get_travel()
				var climb := hit_pos.y - pre_pos.y
				if climb > 0.001 and climb <= (STEP_HEIGHT + 0.02 if is_player else 0.46) and down_col.get_normal().y >= 0.72:
					# Place solidly on the tread so next tick never snaps back down; pay back any extra forward distance smoothly
					body.global_position = hit_pos + Vector3(0.0, 0.002, 0.0)
					body.velocity.x = orig_vel.x
					body.velocity.z = orig_vel.z
					body.velocity.y = 0.0
					body.apply_floor_snap()
					if is_player:
						step_probe_wait = 0.0
						var actual_h := Vector3(hit_pos.x - pre_pos.x, 0.0, hit_pos.z - pre_pos.z).dot(wish_dir)
						if actual_h > expected_dist:
							step_up_debt = minf(step_up_debt + (actual_h - expected_dist), 0.18)
						step_smooth = clampf(step_smooth - climb, -STEP_HEIGHT, STEP_HEIGHT)
						floor_grace = 0.18
						if climb >= 0.03:
							stair_climb_grace = 0.45
					return


func _mantle_hint(delta: float) -> bool:
	prompt_next -= delta
	if pause_open or prematch_active or mantling or player_dead or on_ladder or stair_climb_grace > 0 or stance in [Stance.PRONE,Stance.DIVE]:
		prompt_next = -1
		return false
	if prompt_next <= 0:
		# Test the static map only after the view or position has changed.
		if prompt_pos.distance_squared_to(actor.position) > 0.0016 or absf(actor.rotation.y-prompt_yaw) > 0.025 or prompt_next < -0.25:
			prompt_pos = actor.position
			prompt_yaw = actor.rotation.y
			prompt_available = not _find_mantle_target().is_empty()
			prompt_next = 0.075
	return prompt_available

func _crosses_no_vault(from: Vector3, to: Vector3) -> bool:
	for col in no_vault:
		var extent := (col.shape as BoxShape3D).size * 0.5
		var box := AABB(-extent,extent*2).grow(0.18)
		if box.intersects_segment(col.to_local(from),col.to_local(to)) != null:
			return true
	return false

func _find_mantle_target() -> Dictionary:
	if not is_inside_tree() or stance == Stance.DIVE or stance == Stance.PRONE or mantling or on_ladder or stair_climb_grace > 0.0:
		return {}
	var space := get_world_3d().direct_space_state
	var fwd := Vector3(-sin(actor.rotation.y), 0.0, -cos(actor.rotation.y)).normalized()
	var right := Vector3(fwd.z, 0.0, -fwd.x).normalized()

	var chest := actor.global_position + Vector3.UP * 0.8
	if _crosses_no_vault(chest,chest + fwd * MANTLE_RANGE):
		return {}

	# 1. CoD-style wide forward sweep across all heights (does not stop on first height if top surface is higher)
	var wall_hits: Array[Dictionary] = []
	for h_off: float in [0.55, 0.90, 1.20, 0.35]:
		var best_h := {}
		var best_d := 999.0
		for lat: float in [0.0, -0.18, 0.18]:
			var orig := actor.global_position + right * lat + Vector3.UP * h_off
			# Start ray 0.22m behind center so standing nose-to-nose against thin railings/trims still detects cleanly
			var ray_from := orig - fwd * 0.22
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(ray_from, orig + fwd * MANTLE_RANGE, 1))
			if not h.is_empty():
				var d := ray_from.distance_to(h.position)
				if d < best_d:
					best_d = d
					best_h = h
		if not best_h.is_empty():
			wall_hits.append(best_h)
	if wall_hits.is_empty():
		return {}

	# 2 & 3. Sweep downward across multiple depths & start heights, verifying apex clearance on each candidate
	# (so a car fender/door under a roof doesn't hide the climbable hood/roof, and close-range mantles never drop out)
	var hit_pt := Vector3.ZERO
	var top_hit := {}
	var apex := Vector3.ZERO
	var vault_cap := CapsuleShape3D.new()
	vault_cap.radius = 0.20
	vault_cap.height = 0.80
	var sq_apex := PhysicsShapeQueryParameters3D.new()
	sq_apex.shape = vault_cap
	sq_apex.collision_mask = 1
	var max_probe_y := actor.global_position.y + MANTLE_MAX_HEIGHT + 0.25
	var tested := {}
	for wh in wall_hits:
		var cand_pt: Vector3 = wh.position
		for start_y: float in [minf(max_probe_y, cand_pt.y + 0.35), minf(max_probe_y, cand_pt.y + 0.75), max_probe_y]:
			for depth: float in [0.14, 0.28, 0.44, 0.05, 0.60]:
				for lat: float in [0.0, -0.18, 0.18]:
					var probe_xz := Vector3(cand_pt.x + fwd.x * depth + right.x * lat, start_y, cand_pt.z + fwd.z * depth + right.z * lat)
					var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe_xz, Vector3(probe_xz.x, actor.global_position.y + MANTLE_MIN_HEIGHT - 0.05, probe_xz.z), 1))
					if not h.is_empty() and h.normal.y >= 0.55:
						var cand_h: float = h.position.y - actor.global_position.y
						if cand_h >= MANTLE_MIN_HEIGHT and cand_h <= MANTLE_MAX_HEIGHT:
							var sample: Vector3 = h.position.snapped(Vector3.ONE * 0.02)
							if tested.has(sample):
								continue
							tested[sample] = true
							var base_apex := Vector3(h.position.x, h.position.y + 0.04, h.position.z)
							for apex_try: Vector3 in [
								base_apex,
								base_apex + Vector3.UP * 0.08,
								Vector3(h.position.x + fwd.x * 0.22, h.position.y + 0.06, h.position.z + fwd.z * 0.22),
								base_apex + right * 0.16,
								base_apex - right * 0.16,
							]:
								sq_apex.transform = Transform3D(Basis.IDENTITY, apex_try + Vector3.UP * 0.42)
								if space.intersect_shape(sq_apex, 1).is_empty():
									top_hit = h
									hit_pt = cand_pt
									apex = apex_try
									break
							if not top_hit.is_empty():
								break
				if not top_hit.is_empty():
					break
			if not top_hit.is_empty():
				break
		if not top_hit.is_empty():
			break
	if top_hit.is_empty():
		return {}
	var top_y: float = top_hit.position.y
	var height := top_y - actor.global_position.y

	# Reject staircases: require 2 distinct rising intermediate steps strictly between player and top_hit
	# (so a single car bumper/curb never blocks close-range mantling, while real stairs are still rejected)
	var top_hdist := Vector2(top_hit.position.x - actor.global_position.x, top_hit.position.z - actor.global_position.z).length()
	if top_hdist > MANTLE_RANGE + 0.12:
		return {}
	if top_hdist > 0.55:
		var prev_step_h := -1.0
		var rising_steps := 0
		for frac: float in [0.28, 0.50, 0.72]:
			var mid_xz: Vector3 = actor.global_position.lerp(top_hit.position, frac)
			var mid_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(mid_xz.x, top_y - 0.06, mid_xz.z), Vector3(mid_xz.x, actor.global_position.y + 0.06, mid_xz.z), 1))
			if not mid_hit.is_empty() and mid_hit.normal.y >= 0.72:
				var mid_h: float = mid_hit.position.y - actor.global_position.y
				if mid_h >= 0.10 and mid_h <= height - 0.12:
					if prev_step_h < 0.0 or mid_h > prev_step_h + 0.08:
						rising_steps += 1
						prev_step_h = mid_h
		if rising_steps >= 2:
			return {}

	var stand_cap := CapsuleShape3D.new()
	stand_cap.radius = 0.29
	stand_cap.height = 1.72
	var fast := sprinting
	var end_pos := Vector3.ZERO
	var is_over := false
	var exit_vel := Vector3.ZERO

	# 4. Check far side for vault-over (windows, railings, fences) across multiple depths
	for far_d: float in [0.95, 1.20, 0.75, 1.40]:
		var far_xz := Vector2(hit_pt.x + fwd.x * far_d, hit_pt.z + fwd.z * far_d)
		var far_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(far_xz.x, top_y + 0.45, far_xz.y), Vector3(far_xz.x, top_y - 8.0, far_xz.y), 1))
		var far_drop: float = 99.0 if far_hit.is_empty() else (top_y - far_hit.position.y)
		if far_drop >= 0.28:
			var landing_y: float = (top_y - 0.15) if far_drop > 0.95 else (far_hit.position.y + 0.02)
			var far_pos := Vector3(far_xz.x, landing_y, far_xz.y)
			var sq_far := PhysicsShapeQueryParameters3D.new()
			sq_far.collision_mask = 1
			var use_vault_shape := far_drop > 0.95
			sq_far.shape = vault_cap if use_vault_shape else stand_cap
			sq_far.transform = Transform3D(Basis.IDENTITY, far_pos + Vector3.UP * (0.46 if use_vault_shape else 0.90))
			var far_ok := space.intersect_shape(sq_far, 1).is_empty()
			if not far_ok and not use_vault_shape:
				# Allow tucked/crouched vault landing through tight house windows
				sq_far.shape = vault_cap
				sq_far.transform = Transform3D(Basis.IDENTITY, far_pos + Vector3.UP * 0.46)
				far_ok = space.intersect_shape(sq_far, 1).is_empty()
			if far_ok:
				end_pos = far_pos
				is_over = true
				if far_drop > 0.95:
					exit_vel = fwd * 3.6 + Vector3.DOWN * 0.5
				break

	# 5. Otherwise climb onto top (cars, boxes, roofs, ledges) — try 0.38m and 0.62m past edge
	if not is_over:
		var found_climb := false
		for climb_d: float in [0.38, 0.62, 0.24, 0.12]:
			var cand_xz := Vector2(top_hit.position.x + fwd.x * climb_d, top_hit.position.z + fwd.z * climb_d)
			var land_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(cand_xz.x, top_y + 0.55, cand_xz.y), Vector3(cand_xz.x, top_y - 0.5, cand_xz.y), 1))
			var land_y: float = land_hit.position.y if (not land_hit.is_empty() and land_hit.normal.y >= 0.55) else top_y
			var cand_pos := Vector3(cand_xz.x, land_y + 0.02, cand_xz.y)
			var sq_up := PhysicsShapeQueryParameters3D.new()
			sq_up.shape = stand_cap
			sq_up.collision_mask = 1
			sq_up.transform = Transform3D(Basis.IDENTITY, cand_pos + Vector3.UP * 0.90)
			if space.intersect_shape(sq_up, 1).is_empty():
				end_pos = cand_pos
				found_climb = true
				break
		if not found_climb:
			return {}

	# 6. Never allow mantling/vaulting outside the playable map boundary or straight through a FenceWall / BushClip
	if not _point_in_playable_map(end_pos.x, end_pos.z) or not _point_in_playable_map(apex.x, apex.z):
		return {}
	if _crosses_no_vault(chest,Vector3(end_pos.x,chest.y,end_pos.z)):
		return {}
	var path_y: float = maxf(apex.y + 0.45, actor.global_position.y + 1.20)
	var ray_a := Vector3(actor.global_position.x, path_y, actor.global_position.z)
	var ray_b := Vector3(end_pos.x, path_y, end_pos.z)
	var block_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(ray_a, ray_b, 1))
	if not block_hit.is_empty():
		return {}
	# Also verify full head clearance above the ledge apex (prevents mantling through bus walls/roof)
	var head_clear := space.intersect_ray(PhysicsRayQueryParameters3D.create(apex + Vector3.UP * 0.25, apex + Vector3.UP * 1.45, 1))
	if not head_clear.is_empty():
		return {}
	if top_hit.collider != null:
		var tname := str(top_hit.collider.name).to_lower()
		if "bus" in tname or "school" in tname:
			return {}

	var height_in := height / 0.0254
	var clip := ""
	if is_over:
		clip = "mp_mantle_over_low" if height_in < 33.0 else ("mp_mantle_over_mid" if height_in < 46.0 else "mp_mantle_over_high")
	else:
		var best_h := 21
		var best_diff := 999.0
		for h_in in [21, 27, 33, 39, 45, 51, 57]:
			var d := absf(height_in - float(h_in))
			if d < best_diff:
				best_diff = d
				best_h = h_in
		clip = "mp_mantle_up_%d" % best_h
	if fast:
		clip += "_fast"
	var dur := 0.34 if is_over else lerpf(0.32, 0.56, clampf((height - MANTLE_MIN_HEIGHT) / (MANTLE_MAX_HEIGHT - MANTLE_MIN_HEIGHT), 0.0, 1.0))
	if body_anim != null and body_anim.has_animation(clip):
		dur = body_anim.get_animation(clip).length
	if fast and not is_over:
		dur *= 0.88
	return {"start": actor.global_position, "apex": apex, "end": end_pos, "clip": clip, "dur": dur, "exit_vel": exit_vel}


func _start_mantle(target: Dictionary) -> void:
	if target.is_empty():
		return
	var mapex: Vector3 = target.get("apex", actor.global_position)
	var mfwd := (Vector3(target.get("end", mapex)) - Vector3(target.get("start", actor.global_position))).normalized()
	for wi in windows_list.size():
		if not windows_list[wi]["broken"] and mapex.distance_to(windows_list[wi]["center"]) < 1.35:
			_shatter_window(wi, mfwd)
	if reloading:
		_cancel_reload()
	ads_toggled = false
	sprinting = false
	stance = Stance.STAND
	mantling = true
	mantle_elapsed = 0.0
	mantle_dur = float(target["dur"])
	mantle_start = target["start"]
	mantle_apex = target["apex"]
	mantle_end = target["end"]
	mantle_exit_vel = target["exit_vel"]
	mantle_clip = String(target["clip"])
	mantle_dip = 0.0
	actor.velocity = Vector3.ZERO
	for wi in windows_list.size():
		if not windows_list[wi]["broken"] and Vector3(windows_list[wi]["center"]).distance_to(mantle_apex) < 1.15:
			_shatter_window(wi)
	_play_sound("wpn_an94_pickup_plr_00", -8.0, 1.08)
	if body_anim != null and body_anim.has_animation(mantle_clip):
		body_anim.play(mantle_clip, 0.05, body_anim.get_animation(mantle_clip).length / maxf(mantle_dur, 0.1))


func _update_mantle(delta: float) -> void:
	mantle_elapsed += delta
	var t := clampf(mantle_elapsed / maxf(mantle_dur, 0.1), 0.0, 1.0)
	var smooth := t * t * (3.0 - 2.0 * t)
	if smooth < 0.5:
		var u := smooth * 2.0
		actor.global_position = mantle_start.lerp(mantle_apex, u)
	else:
		var u := (smooth - 0.5) * 2.0
		actor.global_position = mantle_apex.lerp(mantle_end, u)
	mantle_dip = sin(t * PI)
	actor.velocity = Vector3.ZERO
	if t >= 1.0:
		actor.global_position = mantle_end
		actor.velocity = mantle_exit_vel
		mantling = false
		mantle_dip = 0.0
		mantle_clip = ""


func _handle_jump() -> void:
	if on_ladder:
		on_ladder = false
		active_ladder = -1
		actor.velocity = actor.basis.z * 2.5 + Vector3.UP * (JUMP_VELOCITY * 0.85)
		floor_grace = 0.0
		return
	if stance == Stance.DIVE or mantling:
		return
	if stance == Stance.PRONE:
		stance = Stance.STAND
		if view_anim != null and view_anim.has_animation("crawl_out") and not reloading:
			vm_loco = "crawl_out"
			view_anim.play("crawl_out", 0.06)
		return
	if stance == Stance.CROUCH:
		stance = Stance.STAND
		return
	var mantle_tgt := _find_mantle_target()
	if not mantle_tgt.is_empty():
		_start_mantle(mantle_tgt)
		return
	if actor.is_on_floor():
		actor.velocity.y = JUMP_VELOCITY
		floor_grace = 0.0


func _handle_crouch() -> void:
	if stance == Stance.DIVE:
		return
	if sprinting and actor.is_on_floor():
		_start_dive()
		return
	if stance == Stance.PRONE:
		stance = Stance.CROUCH
		if view_anim != null and view_anim.has_animation("crawl_out") and not reloading:
			vm_loco = "crawl_out"
			view_anim.play("crawl_out", 0.06)
		return
	stance = Stance.STAND if stance == Stance.CROUCH else Stance.CROUCH


func _handle_prone() -> void:
	if stance == Stance.DIVE:
		return
	if sprinting and actor.is_on_floor():
		_start_dive()
		return
	if stance == Stance.PRONE:
		stance = Stance.STAND
		if view_anim != null and view_anim.has_animation("crawl_out") and not reloading:
			vm_loco = "crawl_out"
			view_anim.play("crawl_out", 0.06)
	else:
		stance = Stance.PRONE
		if view_anim != null and view_anim.has_animation("crawl_in") and not reloading and not ads_held:
			vm_loco = "crawl_in"
			view_anim.play("crawl_in", 0.06)


func _start_dive() -> void:
	if reloading:
		_cancel_reload()
	ads_toggled = false
	stance = Stance.DIVE
	sprinting = false
	sprint_up_required = true
	sprint_toggled = false
	dive_phase = "in"
	dive_left_floor = false
	dive_slide = 0.0
	dive_pause = 0.0
	dive_dir = (-actor.basis.z).normalized()
	actor.velocity.x = dive_dir.x * DIVE_SPEED
	actor.velocity.z = dive_dir.z * DIVE_SPEED
	actor.velocity.y = DIVE_HOP
	vm_loco = "d2p_in"
	_play_vm_timed("d2p_in", float(move_cfg.get("dtpInTime", 0.15)), 0.04)


func _update_stance(delta: float) -> void:
	var target_eye := EYE_STAND
	var target_cap := 1.77
	var eye_rate := 2.54  # 20 in / 0.2 s
	match stance:
		Stance.CROUCH:
			target_eye = EYE_CROUCH
			target_cap = 1.18
			eye_rate = 2.54
		Stance.DIVE:
			target_eye = EYE_DIVE
			target_cap = 0.72
			eye_rate = 4.2
		Stance.PRONE:
			target_eye = EYE_PRONE
			target_cap = 0.56
			eye_rate = 1.84 if dive_phase != "out" else 5.5
	eye_height = move_toward(eye_height, target_eye, eye_rate * delta)
	step_smooth = move_toward(step_smooth, 0.0, maxf(absf(step_smooth) * 14.0, 2.2) * delta)
	if hull != null:
		if hull.shape is CapsuleShape3D:
			var cap := hull.shape as CapsuleShape3D
			cap.height = lerpf(cap.height, target_cap, minf(delta * 14.0, 1.0))
			hull.position.y = cap.height * 0.5
		elif hull.shape is CylinderShape3D:
			var cyl := hull.shape as CylinderShape3D
			cyl.height = lerpf(cyl.height, target_cap, minf(delta * 14.0, 1.0))
			hull.position.y = cyl.height * 0.5


func _select_weapon_slot(target_slot: int) -> void:
	if target_slot != 0 and target_slot != 1:
		return
	if active_weapon == target_slot and not swapping:
		return
	_start_weapon_switch()


func _start_weapon_switch() -> void:
	if game_mode in ["gun","chamber"] or (infection and infection.has_knife(null)): return
	if stance == Stance.DIVE or vm_loco == "first_raise" or player_dead or killcam_active or not equip_active_slot.is_empty():
		return
	if reloading:
		_cancel_reload()
	ads_toggled = false
	sprinting = false
	# Authentic CoD YY / instant swap cancel: allow interrupting mid-putaway or mid-pullout immediately!
	if swapping and swap_phase == "alt":
		swapping = false
	if swapping:
		if swap_phase == "out":
			# Cancel putaway and pull the current weapon right back up (instant YY cancel!)
			swap_target = active_weapon
			swap_phase = "in"
			swap_dip = 0.0
			var quick_draw := 0.22 * _swap_pace()
			if view_anim != null and view_anim.has_animation("pullout"):
				vm_loco = "pullout"
				_play_vm_timed("pullout", quick_draw, 0.04)
				view_anim.seek(view_anim.get_animation("pullout").length * 0.45, true)
			swap_timer = quick_draw * 0.55
			swap_phase_dur = maxf(swap_timer, 0.08)
			return
		elif swap_phase == "in":
			# Interrupt pullout and immediately swap back to the other weapon
			swap_target = 1 - active_weapon
			swap_phase = "out"
			var quick_drop := 0.14 * _swap_pace()
			if view_anim != null and view_anim.has_animation("putaway"):
				vm_loco = "putaway"
				_play_vm_timed("putaway", quick_drop, 0.03)
				view_anim.seek(0.0, true)
			swap_timer = quick_drop
			swap_phase_dur = quick_drop
			return
	swapping = true
	swap_target = 1 - active_weapon
	swap_phase = "out"
	var drop_dur := 0.24
	if active_weapon < slot_stats.size() and not slot_stats[active_weapon].is_empty():
		drop_dur = float(slot_stats[active_weapon].get("drop_time", 0.24))
	drop_dur *= _swap_pace()
	if view_anim != null and view_anim.has_animation("putaway"):
		vm_loco = "putaway"
		_play_vm_timed("putaway", drop_dur, 0.04)
		view_anim.seek(0.0, true)
		swap_timer = drop_dur
		swap_phase_dur = drop_dur
	else:
		swap_timer = minf(drop_dur, 0.20 * _swap_pace())
		swap_phase_dur = swap_timer


# Sleight of Hand Pro
func _swap_pace() -> float:
	return 0.5 if LoadoutConfig.has_pro("sleight_of_hand") else 1.0


func _update_weapon_switch(delta: float) -> void:
	if not swapping:
		swap_dip = move_toward(swap_dip, 0.0, delta * 3.5)
		return
	swap_timer -= delta
	if swap_phase == "out":
		if view_anim == null or not view_anim.has_animation("putaway"):
			swap_dip = clampf(1.0 - swap_timer / 0.22, 0.0, 1.0)
		if swap_timer <= 0.0:
			if view_anim != null:
				view_anim.stop()
			weapon_ammo[active_weapon] = ammo
			weapon_reserve[active_weapon] = reserve
			attach.put_away(active_weapon)
			active_weapon = swap_target
			ammo = weapon_ammo[active_weapon]
			reserve = weapon_reserve[active_weapon]
			_raise_weapon()
	elif swap_phase in ["in", "alt"]:
		if swap_timer <= 0.0:
			swapping = false
			swap_phase = ""
			vm_loco = "idle"
			if view_anim != null and view_anim.has_animation("idle"):
				view_anim.play("idle", 0.08)


# Bring the weapon of the active slot into view.
func _raise_weapon() -> void:
	view_anim = deagle_anim if active_weapon == 1 else an94_anim
	var hide_for_streak := ((not streak_anim_key.is_empty()) and streak_anim_phase != "putaway") or (player_melee_active and player_melee_phase == "knife")
	an94_node.visible = (not third) and (active_weapon == 0) and (not hide_for_streak)
	deagle_node.visible = (not third) and (active_weapon == 1) and (not hide_for_streak)
	_sync_third_person_weapon()
	swap_phase = "in"
	swap_dip = 0.0
	match slot_defs[active_weapon].key:
		"crossbow": _play_sound("bo1_crossbow_futz", -8.0)
		"rpg7": _play_sound("mw3_rpg7_clip_out", -8.0)
		_: _play_sound("wpn_an94_pickup_plr_00", -7.0, 1.18 if active_weapon == 1 else 1.0)
	var draw_dur := 0.55 if active_weapon == 1 else 0.72
	if active_weapon < slot_stats.size() and not slot_stats[active_weapon].is_empty():
		draw_dur = float(slot_stats[active_weapon].get("raise_time", draw_dur))
	draw_dur *= _swap_pace()
	if view_anim != null and view_anim.has_animation("pullout"):
		vm_loco = "pullout"
		_play_vm_timed("pullout", draw_dur, 0.0)
		view_anim.seek(0.0, true)
		swap_timer = draw_dur
		swap_phase_dur = draw_dur
	else:
		swap_timer = 0.20 * _swap_pace()
		swap_phase_dur = swap_timer


var shown_ads_fov := 50.0

func _update_ads(delta: float) -> void:
	var aim_input := ads_toggled if aim_toggle_mode else Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var wants_ads := aim_input and not attach.paired(active_weapon) and not pause_open and not prematch_active and not ls_tablet_open and streak_anim_key.is_empty() and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or LoadoutConfig.automated_run()) and not sprinting and not mantling and stance != Stance.DIVE and not reloading and not swapping and equip_active_slot.is_empty() and vm_loco != "first_raise"
	ads_held = wants_ads
	var default_ads_t := 0.15 if active_weapon == 1 else float(move_cfg.get("adsTransInTime" if wants_ads else "adsTransOutTime", 0.25))
	if active_weapon < slot_stats.size() and not slot_stats[active_weapon].is_empty():
		default_ads_t = float(slot_stats[active_weapon].get("ads_in_time" if wants_ads else "ads_out_time", 0.25))
	if LoadoutConfig.has_perk("quickdraw"):
		default_ads_t /= PerkPlay.QUICKDRAW
	var step := delta / maxf(default_ads_t, 0.05)
	ads_alpha = clampf(ads_alpha + (step if wants_ads else -step), 0.0, 1.0)
	var eased := ads_alpha * ads_alpha * (3.0 - 2.0 * ads_alpha)
	var st_ads: Dictionary = slot_stats[active_weapon] if active_weapon < slot_stats.size() else {}
	var heat_scope: bool = str(st_ads.get("thermal", "")) == "full"
	var scoped_now := (not third) and attach.covered(active_weapon) and ads_alpha >= 0.90
	if sniper_scope_overlay != null:
		sniper_scope_overlay.visible = scoped_now
		if scoped_now and sniper_scope_tex != null:
			var rpath: String = ""
			if active_weapon < slot_stats.size():
				rpath = str(slot_stats[active_weapon].get("scope_reticle", ""))
				if rpath == "" and heat_scope:
					rpath = "res://assets/hud/scopes/scope_mw2_thermal.png"
			if rpath == "" or not ResourceLoader.exists(rpath):
				rpath = "res://assets/hud/scopes/scope_m40a3.png"
			if rpath != _scope_tex_active_path:
				_scope_tex_active_path = rpath
				if not _scope_tex_cache.has(rpath) and ResourceLoader.exists(rpath):
					_scope_tex_cache[rpath] = load(rpath) as Texture2D
				if _scope_tex_cache.has(rpath):
					sniper_scope_tex.texture = _scope_tex_cache[rpath] as Texture2D
			# CoD sniper breathing sway + Hold Shift to steady breath (3.5s max)
			var holding_breath: bool = Input.is_key_pressed(KEY_SHIFT) and _scope_breath_hold < 3.5
			if holding_breath:
				_scope_breath_hold += delta
			else:
				_scope_breath_hold = maxf(0.0, _scope_breath_hold - delta * 1.4)
			_scope_sway_t += delta
			var sway_amp: float = 1.5 if holding_breath else 11.0
			var sway_off := Vector2(sin(_scope_sway_t * 1.35) * sway_amp, cos(_scope_sway_t * 2.1) * sway_amp * 0.65)
			var kick_px := Vector2(viewkick.y * 420.0, -viewkick.x * 420.0)
			var vp := get_viewport().get_visible_rect().size
			var sq := minf(vp.x, vp.y) * 1.04
			var side := maxf(0.0, (vp.x - sq) * 0.5)
			var off := sway_off + kick_px
			sniper_scope_tex.position = Vector2(side, (vp.y - sq) * 0.5) + off
			sniper_scope_tex.size = Vector2(sq, sq)
			sniper_bar_l.position = Vector2(minf(0.0, off.x) - 32.0, -32.0)
			sniper_bar_l.size = Vector2(side + 36.0 + maxf(0.0, off.x), vp.y + 64.0)
			sniper_bar_r.position = Vector2(side + sq - 4.0 + off.x, -32.0)
			sniper_bar_r.size = Vector2(side + 64.0 + absf(off.x), vp.y + 64.0)
			sniper_scope_overlay.modulate.a = clampf((ads_alpha - 0.88) / 0.12, 0.0, 1.0)
	else:
		_scope_breath_hold = 0.0
	var active_vm := deagle_node if active_weapon == 1 else an94_node
	if active_vm != null and not third:
		active_vm.visible = (not scoped_now) and (equip_phase not in ["hold", "throw"]) and (not (prematch_active and not prematch_class_picked))
	if third:
		cam.fov = lerpf(THIRD_FOV, 48.0, eased)
	elif scoped_now:
		cam.fov = attach.scope_fov(st_ads) if heat_scope else attach.sniper_fov(active_weapon, delta)
	else:
		var ads_fov_deg := 65.0 if active_weapon == 1 else float(move_cfg.get("adsZoomFov1", 50.0))
		if active_weapon < slot_stats.size() and not slot_stats[active_weapon].is_empty():
			ads_fov_deg = clampf(float(slot_stats[active_weapon].get("ads_zoom_fov", ads_fov_deg)), 20.0 if not attach.fitted(active_weapon).is_empty() else 35.0, 68.0)
			if not attach.fitted(active_weapon).is_empty() and attach.covered(active_weapon) and _slot_is_sniper(active_weapon):
				ads_fov_deg = attach.sniper_fov(active_weapon, delta)
		# Flipping a sight aside while aiming eases between its two zooms.
		if attach.aim_blend < 1.0 and ads_alpha > 0.9:
			shown_ads_fov = move_toward(shown_ads_fov, ads_fov_deg, delta * 110.0)
		else:
			shown_ads_fov = ads_fov_deg
		var ads_scale := shown_ads_fov / HIP_FOV
		cam.fov = lerpf(player_fov, player_fov * ads_scale, eased)
	if crosshair != null:
		crosshair.modulate.a = 1.0 if attach.aims_from_hip(active_weapon) else clampf(1.0 - ads_alpha * 1.4, 0.0, 1.0)
	attach.update_thermal()
	var sway_lerp := float(move_cfg.get("swayLerpSpeed", 6.0))
	sway = sway.lerp(Vector2.ZERO, minf(sway_lerp * delta, 1.0))
	hip_spread_add = move_toward(hip_spread_add, 0.0, delta * 3.5)

	# Smooth CoD recoil: crisp kick toward viewkick_target, monotonic recenter at centerSpeed (zero oscillation/shake)
	var cs_deg := 6.0 if active_weapon == 1 else 15.0
	if active_weapon < slot_stats.size() and not slot_stats[active_weapon].is_empty():
		cs_deg = clampf(float(slot_stats[active_weapon].get("center_speed", 1400.0)) * 0.01, 5.0, 20.0)
	var recenter_rad := deg_to_rad(cs_deg)
	viewkick_vel = viewkick_vel.move_toward(Vector2.ZERO, recenter_rad * delta)
	viewkick = viewkick.lerp(viewkick_vel, minf(delta * 28.0, 1.0))
	if viewkick.length_squared() < 0.0000001 and viewkick_vel.length_squared() < 0.0000001:
		viewkick = Vector2.ZERO
		viewkick_vel = Vector2.ZERO


const HIT_ZONE_BONES := [
	["j_head", "head"],
	["j_neck", "neck"],
	["j_spine4", "torso_upper"],
	["j_spineupper", "torso_upper"],
	["j_spinelower", "torso_lower"],
	["pelvis", "torso_lower"],
	["j_shoulder_le", "arm"], ["j_shoulder_ri", "arm"],
	["j_elbow_le", "arm"], ["j_elbow_ri", "arm"],
	["j_wrist_le", "arm"], ["j_wrist_ri", "arm"],
	["j_hip_le", "leg"], ["j_hip_ri", "leg"],
	["j_knee_le", "leg"], ["j_knee_ri", "leg"],
	["j_ankle_le", "leg"], ["j_ankle_ri", "leg"],
]


func _classify_hit_zone(skel: Skeleton3D, base_pos: Vector3, is_crouch: bool, hit_pos: Vector3) -> String:
	if skel != null and is_instance_valid(skel):
		var head_idx := skel.find_bone("j_head")
		var upper_idx := skel.find_bone("j_spineupper")
		var lower_idx := skel.find_bone("j_spinelower")
		var pelvis_idx := skel.find_bone("pelvis")
		if head_idx >= 0:
			var head_pos := (skel.global_transform * skel.get_bone_global_pose(head_idx)).origin
			if hit_pos.distance_to(head_pos) <= 0.115 or (hit_pos.y >= head_pos.y - 0.01 and Vector2(hit_pos.x - head_pos.x, hit_pos.z - head_pos.z).length() <= 0.14):
				return "head"
		if upper_idx >= 0:
			var upper_y := (skel.global_transform * skel.get_bone_global_pose(upper_idx)).origin.y
			var lower_y := (skel.global_transform * skel.get_bone_global_pose(lower_idx)).origin.y if lower_idx >= 0 else (upper_y - 0.16)
			var pelvis_y := (skel.global_transform * skel.get_bone_global_pose(pelvis_idx)).origin.y if pelvis_idx >= 0 else (lower_y - 0.14)
			# Upper body (chest, shoulders, arms, neck) sits above mid-torso -> always upper torso (OSK for snipers)
			if hit_pos.y >= (upper_y + lower_y) * 0.5:
				return "torso_upper"
			if hit_pos.y >= pelvis_y - 0.04:
				return "torso_lower"
			return "leg"
	# Fallback height bands when skeleton is unavailable
	var rel_y := hit_pos.y - base_pos.y
	var h_scale := 0.68 if is_crouch else 1.0
	if rel_y >= 1.50 * h_scale:
		return "head"
	if rel_y >= 1.02 * h_scale:
		return "torso_upper"
	if rel_y >= 0.78 * h_scale:
		return "torso_lower"
	return "leg"


func _calc_weapon_damage(weapon_idx: int, dist_m: float, hit_zone: String = "torso_upper") -> int:
	# MW2 Stopping Power (specialty_bulletdamage): 1.40x bullet damage
	var sp_mult: float = 1.40 if LoadoutConfig.has_perk("stopping_power") else 1.0
	if weapon_idx < slot_stats.size() and not slot_stats[weapon_idx].is_empty():
		var st := slot_stats[weapon_idx]
		var d_max := float(st.get("damage", 40))
		var d_min := float(st.get("min_damage", 30))
		var r_max := float(st.get("max_range_m", 25.0))
		var r_min := float(st.get("min_range_m", 45.0))
		var base_d := d_max
		if dist_m >= r_min:
			base_d = d_min
		elif dist_m > r_max and r_min > r_max:
			base_d = lerpf(d_max, d_min, (dist_m - r_max) / (r_min - r_max))
		var mult := float(st.get("loc_" + hit_zone, 1.0))
		return int(round(base_d * mult * sp_mult))
	var base := 40.0
	var is_head := (hit_zone == "head")
	if weapon_idx == 1:
		if dist_m <= 8.89:
			base = 50.0
		elif dist_m >= 30.48:
			base = 30.0
		else:
			var t := (dist_m - 8.89) / (30.48 - 8.89)
			base = lerpf(50.0, 30.0, t)
		if is_head:
			base *= 1.4
	else:
		if dist_m <= 33.02:
			base = 40.0
		elif dist_m <= 57.15:
			base = 33.0
		else:
			base = 24.0
		if is_head:
			base *= 1.4
	return int(round(base * sp_mult))


func _fire(is_burst_followup := false, left := false) -> void:
	if player_dead: return
	if reloading and reload_segmented and ammo > 0:
		reload_interrupt = true
		return
	if shot_timer > 0.0 or reloading or swapping or not equip_active_slot.is_empty():
		return
	if ammo <= 0:
		if reserve > 0:
			return
		shot_timer = 0.28
		var dry_cues := {"crossbow":"bo1_crossbow_dry", "rpg7":"mw3_rpg7_dry"}
		_play_sound(dry_cues.get(slot_defs[active_weapon].key, "wpn_an94_dryfire_plr"), -6.0)
		return

	sprinting = false
	recorded_fire = true
	tally.fired()
	if online:
		online.send_pose()
		online.send([1,online.lives[online.me]])
	if left:
		attach.slots[active_weapon].in_left = attach.in_left(active_weapon) - 1
	ammo -= 1
	weapon_ammo[active_weapon] = ammo
	burst_count += 1
	if ammo == 0:
		burst_pending = 0
	var st: Dictionary = slot_stats[active_weapon] if active_weapon < slot_stats.size() else {}
	var silenced: bool = st.get("silenced", false)
	if not FLIGHT_SCENES.has(slot_defs[active_weapon].key) and not st.has("flame"):
		_trigger_muzzle_flash(silenced or st.has("projectile"), left)
	vm_loco = "fire"

	var p := randf_range(0.985, 1.015)
	var pellets := 1
	if not st.is_empty():
		var wkey := str(st.get("key", ""))
		var ftype := str(st.get("fire_type", "Full Auto"))
		var ftime := float(st.get("fire_time", 0.085))
		var intro_ft := float(st.get("intro_fire_time", 0.0))
		if ftype.ends_with("-Round Burst"):
			if not is_burst_followup:
				burst_pending = int(ftype.left(1)) - 1
				burst_pending_timer = ftime
				ftime = float(st.get("burst_delay", 0.24))
			elif burst_pending == 0:
				ftime = float(st.get("burst_delay", 0.24))
		elif intro_ft > 0.0 and burst_count <= 2:
			ftime = intro_ft
		pellets = int(st.get("pellets", 1))
		shot_timer = ftime
		vm_fire_timer = minf(maxf(ftime, 0.20), 0.35)
		var cue := str(st.get("fire_sound", "wpn_an94_fire_plr"))
		if wkey == "crossbow":
			cue = ["bo1_crossbow_fire", "bo1_crossbow_shot_01", "bo1_crossbow_shot_02"].pick_random()
		_play_sound(cue, -5.0 if silenced else -2.5, p)
		if silenced or st.has("flame") or st.has("projectile"):
			pass
		elif wkey == "honeybadger":
			_play_sound("ghosts_honeybadger_fire_mech", -8.0, p)
		elif not FLIGHT_SCENES.has(wkey):
			_play_sound("wpn_an94_lfe", -9.5, 0.85)
		if wkey == "an94" and not silenced:
			_play_sound("wpn_an94_fire_plr_decay_outdoor", -10.5, p)
		elif wkey == "cheytac":
			_play_sound("mw2_cheytac_bolt", -4.5, 1.0)
		elif wkey == "msr":
			_play_sound("mw3_msr_bolt", -4.5, 1.0)
		elif wkey == "l118a":
			_play_sound("mw3_l118a_bolt", -4.5, 1.0)
		elif wkey == "dsr50":
			_play_sound("bo2_dsr50_bolt", -4.5, 1.0)
		elif wkey == "ballista":
			_play_sound("bo2_ballista_bolt", -4.5, 1.0)
		var kick_mult := 0.05 if (wkey == "an94" and burst_count == 1 and ads_alpha > 0.5) else 1.0
		var kp := randf_range(float(st.get("kick_pitch_min", 35.0)), float(st.get("kick_pitch_max", 55.0))) * 0.030 * kick_mult
		var ky := randf_range(float(st.get("kick_yaw_min", -35.0)), float(st.get("kick_yaw_max", 35.0))) * 0.015 * kick_mult
		viewkick_vel.x = clampf(viewkick_vel.x + deg_to_rad(absf(kp)), 0.0, deg_to_rad(14.0))
		viewkick_vel.y = clampf(viewkick_vel.y + deg_to_rad(ky), deg_to_rad(-8.0), deg_to_rad(8.0))
		hip_spread_add = minf(hip_spread_add + 0.75, 3.5)
		crosshair_spread = minf(crosshair_spread + 7.5, 26.0)
	elif active_weapon == 1 or slot_defs[active_weapon].key == "deagle":
		# Exact MW2 deserteagle_mp: fireTime 0.079s, viewKickPitch 60..80, viewKickYaw -50..-40, centerSpeed 600
		shot_timer = DEAGLE_FIRE_INTERVAL
		vm_fire_timer = 0.26
		_play_sound("weap_deserteagle_slst_2", -2.0, p)
		_play_sound("wpn_an94_lfe", -10.0, 0.78)
		viewkick_vel.x = clampf(viewkick_vel.x + deg_to_rad(randf_range(60.0, 80.0) * 0.042), 0.0, deg_to_rad(14.0))
		viewkick_vel.y = clampf(viewkick_vel.y + deg_to_rad(randf_range(-50.0, -40.0) * 0.025), deg_to_rad(-8.0), deg_to_rad(8.0))
		hip_spread_add = minf(hip_spread_add + 1.0, 2.0)
		crosshair_spread = minf(crosshair_spread + 10.0, 26.0)
	else:
		# Exact BO2 an94_mp: introFireTime 0.064s (2-round hyperburst) -> fireTime 0.096s
		shot_timer = HYPERBURST_INTERVAL if burst_count <= 2 else AUTO_INTERVAL
		vm_fire_timer = 0.20
		_play_sound("wpn_an94_fire_plr", -3.5, p)
		_play_sound("wpn_an94_lfe", -7.5, p)
		_play_sound("wpn_an94_fire_plr_decay_outdoor", -10.5, p)
		var kick_mult := 0.05 if (burst_count == 1 and ads_alpha > 0.5) else 1.0
		viewkick_vel.x = clampf(viewkick_vel.x + deg_to_rad(randf_range(30.0, 47.5) * 0.028) * kick_mult, 0.0, deg_to_rad(10.0))
		viewkick_vel.y = clampf(viewkick_vel.y + deg_to_rad(randf_range(-50.0, 50.0) * 0.012) * kick_mult, deg_to_rad(-6.0), deg_to_rad(6.0))
		hip_spread_add = minf(hip_spread_add + 0.6, 3.75)
		crosshair_spread = minf(crosshair_spread + 6.0, 22.0)

	var fired_key := str(st.get("key", ""))
	if fired_key in ["rpg7", "crossbow", "bknife"]:
		_spawn_special_projectile(fired_key)
	elif st.has("projectile"):
		attach.launch(st)
	elif st.has("flame"):
		attach.flame(st)
	else:
		for _pel in pellets:
			_fire_raycast(pellets > 1)

	if left:
		attach.slots[active_weapon].left.shoot(attach.in_left(active_weapon) > 0)
		if view_anim.current_animation.begins_with("sprint"):
			view_anim.play("idle", 0.08)
		return
	if view_anim != null:
		var clip := "ads_fire" if (ads_alpha > 0.35 and view_anim.has_animation("ads_fire")) else "fire"
		if view_anim.has_animation(clip):
			if view_anim.has_animation("rechamber"):
				vm_fire_timer = maxf(vm_fire_timer, view_anim.get_animation(clip).length + 0.08)
			if st.has("flame") and view_anim.current_animation == clip and view_anim.is_playing():
				return # The hose keeps running, so let the hands finish their shake.
			view_anim.play(clip, 0.02, 1.0)
			view_anim.seek(0.0, true)


func _fire_raycast(is_buckshot := false) -> void:
	var start := cam.global_position
	# Exact weapon-file hipfire & ADS spread (adsSpread = 0.0 deg for rifles/pistols; buckshot spread for shotguns)
	var hip_min := 3.0
	var hip_max := 6.75
	if active_weapon < slot_stats.size() and not slot_stats[active_weapon].is_empty():
		hip_min = float(slot_stats[active_weapon].get("hip_min", 2.5))
		hip_max = float(slot_stats[active_weapon].get("hip_max", 6.5))
	elif active_weapon == 1:
		if stance == Stance.PRONE:
			hip_min = 1.0; hip_max = 2.0
		elif stance == Stance.CROUCH:
			hip_min = 1.5; hip_max = 3.0
		else:
			hip_min = 2.0; hip_max = 4.0
	elif _slot_is_sniper(active_weapon):
		if stance == Stance.PRONE:
			hip_min = 5.0; hip_max = 8.5
		elif stance == Stance.CROUCH:
			hip_min = 7.0; hip_max = 11.5
		else:
			hip_min = 9.5; hip_max = 15.0
	else:
		if stance == Stance.PRONE:
			hip_min = 2.0; hip_max = 5.0
		elif stance == Stance.CROUCH:
			hip_min = 2.5; hip_max = 5.75
		else:
			hip_min = 3.0; hip_max = 6.75
	# MW2 Steady Aim (specialty_bulletaccuracy / perk_weapSpreadMultiplier = 0.65)
	var steady_mult: float = 0.65 if LoadoutConfig.has_perk("steady_aim") else 1.0
	var hip_deg := minf(hip_min + hip_spread_add, hip_max) * steady_mult
	var spread_rad := deg_to_rad(lerpf(5.2 * steady_mult, 3.6, ads_alpha) if is_buckshot else lerpf(hip_deg, 0.0, ads_alpha))
	var dir := (-cam.global_basis.z + cam.global_basis.x * randf_range(-spread_rad, spread_rad) + cam.global_basis.y * randf_range(-spread_rad, spread_rad)).normalized()
	_trace_bullet(start, dir, is_buckshot)


# One bullet of the player: it goes through thin walls and everyone in its way, with less force each time.
func _trace_bullet(start: Vector3, dir: Vector3, is_buckshot := false) -> void:
	var st: Dictionary = slot_stats[active_weapon] if active_weapon < slot_stats.size() else {}
	var cat := "SHOTGUN" if is_buckshot else Progress.weapon_class(str(slot_defs[active_weapon].key))
	var path := BulletPath.follow(get_world_3d().direct_space_state, start, dir, 160.0, ENEMY_MASK, WINDOW_MASK, player_clip_rids, BulletPath.power(cat, st.get("fmj", false)))
	tally.bullet(0 if is_buckshot else path.filter(func(m): return m.kind == "person").size())
	var cars := {}
	var first := true
	for met: Dictionary in path:
		var hit_pos: Vector3 = met.position
		match met.kind:
			"glass":
				if window_body_map.has(met.collider): _shatter_window(int(window_body_map[met.collider]), dir)
			"out":
				_spawn_bullet_hole(hit_pos, met.normal, met.collider)
			"in":
				if car_body_map.has(met.collider) and not cars.has(car_body_map[met.collider]):
					cars[car_body_map[met.collider]] = true
					_damage_car(int(car_body_map[met.collider]), float(_calc_weapon_damage(active_weapon, met.dist, "torso_upper")) * met.force * perks.vehicle())
				if met.collider.has_meta("enemy_uav"):
					perks.hit_uav(int(met.collider.get_meta("enemy_uav")), float(_calc_weapon_damage(active_weapon, met.dist)) * met.force)
					return
				if gear.shot(met.collider): return
				_spawn_bullet_hole(hit_pos, met.normal, met.collider)
				if first: # the far side of a wall makes no second noise
					first = false
					if online: online.effect(6, hit_pos, met.normal)
					_play_bullet_impact_3d(hit_pos, met.normal, met.collider)
				# BO1 impact spark sprite on world surfaces using pre-built shared material (zero stutter)
				if impact_spark_tex != null and shared_spark_mat != null:
					var sp := _impact_sprite(impact_spark_tex,shared_spark_mat)
					add_child(sp)
					sp.global_position = hit_pos + met.normal * 0.03
					tracers.append({"node": sp, "ttl": 0.08})
			"person":
				if met.collider.has_meta("enemy_uav"):
					perks.hit_uav(int(met.collider.get_meta("enemy_uav")), float(_calc_weapon_damage(active_weapon, met.dist)) * met.force)
					return
				if gear.shot(met.collider): return
				if met.collider.has_meta("equip_node"):
					_destroy_equipment_by_node(met.collider.get_meta("equip_node") as Node3D)
					hitmarker_max_t = 0.18
					hitmarker_timer = 0.18
					_play_sound("cod_hitmarker", -11.0, 1.05)
					continue
				for bot in bots:
					if bot.alive and met.collider == bot.body:
						if _are_enemies(1, bot.team): _bullet_hits(bot, met, dir, is_buckshot)
						break


func _bullet_hits(bot: BotActor, met: Dictionary, dir: Vector3, is_buckshot: bool) -> void:
	var zone := _classify_hit_zone(bot.skel, bot.body.position, bot.crouch, met.position)
	var dmg := maxi(1, roundi(_calc_weapon_damage(active_weapon, met.dist, zone) * met.force))
	if game_mode == "chamber": dmg = MAX_HEALTH
	_spawn_blood_burst(met.position, met.normal, zone == "head", bot.hp - dmg <= 0)
	var push := 7.8 if (_slot_is_sniper(active_weapon) or is_buckshot) else (4.4 if dmg >= 20 else 3.2)
	_damage_bot(bot, dmg, zone == "head", null, dir, push, actor.position, true)


func _spawn_special_projectile(key: String, shooter: BotActor = null, origin := Vector3.ZERO, aim := Vector3.ZERO) -> void:
	var dir := aim if shooter else -cam.global_basis.z.normalized()
	var start := origin if shooter else cam.global_position
	var node := Node3D.new()
	var model := (FLIGHT_SCENES[key] as PackedScene).instantiate() as Node3D
	model.rotation.y = PI * 0.5
	if key != "rpg7":
		model.scale = Vector3.ONE * 0.0254
	node.add_child(model)
	if key == "rpg7":
		var glow := OmniLight3D.new()
		glow.light_color = Color("ffab56")
		glow.light_energy = 4.0
		glow.omni_range = 3.0
		glow.position.z = 0.4
		node.add_child(glow)
		for mesh in model.find_children("*", "MeshInstance3D", true, false):
			_finish_rpg_surface(mesh)
	add_child(node)
	node.global_position = start
	if key == "rpg7":
		for cue in ["mw3_rpg7_flight", "mw3_rpg7_whistle"]:
			var audio := AudioStreamPlayer3D.new()
			audio.stream = sounds.get(cue)
			audio.volume_db = -8 if cue.ends_with("flight") else -15
			audio.unit_size = 6
			node.add_child(audio)
			audio.play()
	node.visible = false
	var speed := 36.0 if key == "rpg7" else (76.0 if key == "crossbow" else 48.0)
	projectiles.append({"node": node, "key": key, "slot": active_weapon, "shooter":shooter,
		"pos": start, "vel": dir * speed, "ttl": 4.5, "smoke_t": 0.0,
		"offset": Vector3.ZERO if shooter else cam.global_basis.x * 0.11 - cam.global_basis.y * 0.105})


func _embed_bolt(node: Node3D, point: Vector3, direction: Vector3, target: BotActor, shooter: BotActor = null, on_player := false) -> void:
	node.global_position = point - direction * 0.11
	# Store the hit relative to the closest animated body segment.
	var bone := -1
	var local := node.global_transform
	if target != null:
		var best := INF
		if target.skel != null:
			for zone in HIT_ZONE_BONES:
				var idx := target.skel.find_bone(zone[0])
				if idx < 0:
					continue
				var pose := target.skel.global_transform * target.skel.get_bone_global_pose(idx)
				var distance := pose.origin.distance_squared_to(point)
				if distance < best:
					best = distance
					bone = idx
		local = _bolt_anchor(target, bone).affine_inverse() * node.global_transform
	if on_player: local = actor.global_transform.affine_inverse() * node.global_transform
	embedded_bolts.append({"node":node, "shooter":shooter, "on_player":on_player, "target":target, "bone":bone, "local":local, "remaining":BOLT_DELAY, "alert":0.0})


func _bolt_anchor(target: BotActor, bone: int) -> Transform3D:
	if bone >= 0:
		return (target.skel.global_transform * target.skel.get_bone_global_pose(bone)).orthonormalized()
	return target.body.global_transform


# Keep the fuse running at the old hit position, independent of the next life.
func _detach_bolts(victim: BotActor) -> void:
	for bolt in embedded_bolts:
		if (victim != null and bolt.target == victim) or (victim == null and bolt.on_player):
			bolt.target = null
			bolt.on_player = false
			bolt.bone = -1

func _update_embedded_bolts(delta: float) -> void:
	for i in range(embedded_bolts.size() - 1, -1, -1):
		var bolt := embedded_bolts[i]
		var node: Node3D = bolt.node
		var target: BotActor = bolt.target
		if target != null and is_instance_valid(target.body):
			node.global_transform = _bolt_anchor(target, bolt.bone) * bolt.local
		if bolt.get("on_player",false): node.global_transform = actor.global_transform * bolt.local
		bolt.remaining -= delta
		bolt.alert -= delta
		if bolt.remaining <= 0.0:
			embedded_bolts.remove_at(i)
			_detonate_projectile(node.global_position, true, target,bolt.get("shooter"))
			node.queue_free()
		elif bolt.alert <= 0.0:
			_play_sfx_3d("bo1_crossbow_alert", node.global_position, -6, 32, 7, 1, 1)
			bolt.alert = 0.13 + bolt.remaining * 0.18


func _update_projectiles(delta: float) -> void:
	_update_embedded_bolts(delta)
	for i in range(projectiles.size() - 1, -1, -1):
		var r := projectiles[i]
		var node: Node3D = r.node
		var key: String = r.key
		var vel: Vector3 = r.vel
		vel.y -= (1.6 if key == "rpg7" else (3.6 if key == "bknife" else 5.0)) * delta
		r.vel = vel
		r.ttl -= delta
		var start: Vector3 = r.pos
		var next := start + vel * delta
		var shooter: BotActor = r.get("shooter")
		var side := shooter.team if shooter else 1
		var query := PhysicsRayQueryParameters3D.create(start, next, 1 | ENEMY_MASK | WINDOW_MASK | (2 if shooter else 0))
		if shooter:
			query.exclude = [shooter.body.get_rid()]
		else:
			query.exclude = player_clip_rids
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		node.look_at(node.global_position + vel, Vector3.UP)
		node.visible = true
		if not hit.is_empty():
			projectiles.remove_at(i)
			var point: Vector3 = hit.position
			if key == "rpg7":
				_detonate_projectile(point + hit.normal * 0.15,false,null,shooter)
				node.queue_free()
				continue
			if window_body_map.has(hit.collider):
				_shatter_window(int(window_body_map[hit.collider]), vel.normalized())
				node.queue_free()
				continue
			if key == "crossbow":
				var target: BotActor = null
				for bot in bots:
					if bot.body == hit.collider:
						target = bot
						break
				_embed_bolt(node, point, vel.normalized(), target,shooter,hit.collider==actor)
				gear.stuck(target, shooter, hit.collider == actor)
				if target != null and target.alive and _are_enemies(side, target.team):
					_damage_bot(target, 10, false, shooter, vel.normalized(),4.2,Vector3.ZERO,false,key)
				continue
			if shooter and hit.collider == actor:
				if _are_enemies(shooter.team, 1): _bot_projectile_hit(shooter,150,key,true)
				node.queue_free()
				continue
			var struck := false
			for bot in bots:
				if bot.body != hit.collider:
					continue
				struck = true
				if bot.alive and _are_enemies(side, bot.team):
					var head := _classify_hit_zone(bot.skel, bot.body.position, bot.crouch, point) == "head"
					var dmg := 150 if shooter else _calc_weapon_damage(r.slot, actor.position.distance_to(point), "head" if head else "torso_upper")
					_spawn_blood_burst(point, hit.normal, head, dmg >= bot.hp)
					_damage_bot(bot, dmg, head, shooter, vel.normalized(),4.2,Vector3.ZERO,false,key)
				break
			if struck:
				node.queue_free()
			else:
				node.global_position = point - vel.normalized() * 0.125
				_play_bullet_impact_3d(point, hit.normal, hit.collider)
				tracers.append({"node": node, "ttl": 18.0})
			continue
		if r.ttl <= 0.0:
			node.queue_free()
			projectiles.remove_at(i)
			continue
		r.pos = next
		r.offset = (r.offset as Vector3).move_toward(Vector3.ZERO, delta * 0.72)
		node.global_position = next + r.offset
		node.visible = r.ttl < 4.486
		if key == "rpg7":
			var axis := vel.normalized()
			var exhaust := node.global_position - axis * 0.41
			# Space puffs along the actual flight path, including between frames.
			var length := start.distance_to(next)
			var step := float(r.smoke_t)
			while step < length:
				var pos := exhaust - axis * (length - step)
				var camera_distance := pos.distance_to(cam.global_position)
				if camera_distance > 1.2:
					var drift := Vector3(randf_range(-0.34,0.34),randf_range(0.12,0.45),randf_range(-0.34,0.34))
					var width := randf_range(0.36,0.53)
					# Blend wispy exhaust with denser, broken-up curls farther out.
					var curl := randf() < 0.38
					var texture := "dark_smoke_atlas.png" if curl else "whitesmoke.png"
					var density := (0.38 if curl else 0.64)*smoothstep(1.2,3.8,camera_distance)
					_spawn_fx_sprite(MW3_FX+texture,pos+drift*0.1,drift,width,width*(3.0 if curl else 4.0),randf_range(0.83,1.38),false,-0.2,2 if curl else 1,Color(1,0.98,0.94,density))
					var puff: Dictionary = fx_particles.back()
					if curl:
						puff.fixed_tile = true
						puff.node.frame = randi_range(0,3)
					puff.node.flip_h = randf() > 0.5
					puff.node.flip_v = randf() > 0.5
				step += randf_range(0.19,0.26)
			r.smoke_t = step - length
			if exhaust.distance_to(cam.global_position) > 0.8 and r.ttl <= float(r.get("next_glow",4.5)):
				r.next_glow = r.ttl - 0.016
				_spawn_fx_sprite(MW3_FX + "glow_org.png", exhaust, Vector3.ZERO, 0.88, 0.08, 0.08, true)


const MW3_FX := "res://assets/fx/mw3/"

# Presentation only. Damage, falloff and hit checks stay with the caller.
func _blast_visual(pos: Vector3, kind: String) -> void:
	if hands.note("blast",[pos,kind]): return
	hands.quiet += 1
	_draw_blast(pos,kind)
	hands.quiet -= 1

func _draw_blast(pos: Vector3, kind: String) -> void:
	var rocket := kind == "rpg7"
	var bolt := kind == "crossbow"
	var size := 1.28 if rocket else (0.71 if bolt else 0.95)
	var center := pos + Vector3.UP * (0.12 if bolt else 0.24)
	var heat := Color(1, 0.84, 0.57) if bolt else Color(1, 0.7, 0.36)
	var flash := OmniLight3D.new()
	flash.light_color = heat
	flash.light_energy = 14.0 * size
	flash.omni_range = 11.0 * size
	add_child(flash)
	flash.global_position = center
	create_tween().tween_property(flash,"light_energy",0.0,0.28 * size).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tracers.append({"node":flash,"ttl":0.4})
	_spawn_fx_sprite(MW3_FX+"explosion_flash.png",center,Vector3.ZERO,2.8*size,6.0*size,0.13,true)
	_spawn_fx_sprite("exp_glow.png",center,Vector3.UP,2.0*size,4.6*size,0.32*size,true,0,1,heat)

	# Offset ignition and expansion so separate tongues of fire roll into the plume.
	var phase := randf() * TAU
	for i in (7 if rocket else 4):
		var radial := Vector3.RIGHT.rotated(Vector3.UP,phase+i*2.4)
		var push := (radial*randf_range(0.65,2.7)+Vector3.UP*randf_range(0.5,3.0))*size
		if i == 0: push = Vector3.UP * size
		_spawn_fx_sprite(MW3_FX+"exp_fireball_atlas.png",center+push*0.05,push,1.1*size,randf_range(3.4,4.8)*size,randf_range(0.48,0.72)*size,true,-0.5,4)
		var fire: Dictionary = fx_particles.back()
		fire.burst = true
		fire.age = -i*0.018
		fire.node.visible = i == 0
		fire.node.flip_h = i%2 == 1
		var rise := Vector3.UP*(1.65 if rocket else 0.95)
		_blast_cloud(center+push*0.09,push*0.58+rise,randf_range(2.1,3.25)*size,randf_range(1.45,2.05)*size,Color(0.32,0.30,0.29,0.85))

	# Only kick up a skirt of dust where the blast is close to the ground.
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center,center-Vector3.UP*1.15,1))
	if not floor_hit.is_empty() and floor_hit.normal.y > 0.55:
		var ground: Vector3 = floor_hit.position + Vector3.UP*0.14
		for i in (4 if bolt else 8):
			var radial := Vector3.RIGHT.rotated(Vector3.UP,phase+i*TAU/(4 if bolt else 8))
			_blast_cloud(ground+radial*0.19,radial*randf_range(4.0,6.5)*size,1.85*size,randf_range(0.72,1.12),Color(0.64,0.55,0.44,0.48))

		if kind == "grenade":
			# Dense, narrow sprays of dirt above the lower dust front.
			for i in 5:
				var spray := Vector3.RIGHT.rotated(Vector3.UP,phase+i*TAU/5)*randf_range(2.0,4.0)
				spray.y = randf_range(4.0,8.0)
				for j in 3:
					_blast_cloud(ground,spray*(0.52+j*0.24),1.05-j*0.24,0.65+j*0.11,Color(0.38,0.31,0.24,0.81))

	# Hot fragments follow short gravity arcs and shrink as they cool.
	for i in (24 if rocket else (16 if bolt else 19)):
		var dir := Vector3.RIGHT.rotated(Vector3.UP, phase+i*2.4)
		dir.y = randf_range(-0.65 if bolt else 0.08,1.75)
		var velocity := dir.normalized()*randf_range(6.0,15.0)*(1.0 if bolt else size)
		var spark := MeshInstance3D.new()
		spark.mesh = shared_tracer_mesh
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(spark)
		spark.global_position = center + velocity*0.012
		spark.look_at(spark.global_position+velocity)
		spark.scale = Vector3(1.12,1.12,velocity.length()*0.031)
		fx_particles.append({"node":spark,"age":0.0,"ttl":randf_range(0.22,0.64),"vel":velocity,"grav":12.0,"spin":0.0,"ember":true})


func _blast_cloud(pos: Vector3, velocity: Vector3, width: float, lifetime: float, color: Color) -> void:
	_spawn_fx_sprite(MW3_FX+"dark_smoke_atlas.png",pos,velocity,0.38,width,lifetime,false,-0.52,2,color)
	var cloud: Dictionary = fx_particles.back()
	cloud.burst = true
	# The four smoke tiles are separate clouds, not consecutive animation frames.
	cloud.node.frame = randi_range(0,3)
	cloud.node.flip_h = randf() > 0.5
	cloud.node.modulate.a = 0.0
	cloud.fixed_tile = true
	cloud.cloud = true


func _bot_projectile_hit(shooter: BotActor, amount: int, key: String, direct := false) -> void:
	if player_dead or killcam_active: return
	if not direct: amount = perks.blast(amount)
	if online:
		online.bot_damage(shooter.slot,-1,amount,false,false,key)
		return
	player_hp = maxi(0,player_hp-amount)
	player_hurt_timer = 0.35
	player_regen_delay = HEALTH_REGEN_DELAY
	if player_hp == 0:
		_start_player_death(shooter,LoadoutConfig.get_weapon_def(key).name,false)
	else:
		tally.survived_blast()

func _detonate_projectile(blast_pos: Vector3, bolt := false, attached: BotActor = null, shooter: BotActor = null) -> void:
	var kind := "crossbow" if bolt else "rpg7"
	if online: online.effect(5,blast_pos,Vector3.RIGHT if bolt else Vector3.UP)
	var size := 0.59 if bolt else 1.0
	if bolt:
		_play_sfx_3d("bo1_crossbow_blast", blast_pos, 0, 65, 13)
	else:
		_play_sfx_3d("mw3_rpg7_impact", blast_pos, 0, 95, 18)
		_play_sfx_3d("mw3_rpg7_debris", blast_pos, -7, 52, 8)
	_blast_visual(blast_pos,kind)
	for bot in bots:
		if not bot.alive or not bots_enabled or not _are_enemies(shooter.team if shooter else 1, bot.team):
			continue
		var d := blast_pos.distance_to(bot.body.position + Vector3.UP * 0.9)
		if bot == shooter: continue
		if bot == attached:
			_damage_bot(bot, 200, false, shooter,Vector3.ZERO,4.2,Vector3.ZERO,false,kind)
		elif d < 6.5 * size:
			var dmg := int(round(lerpf(220.0, 45.0, clampf(d / (6.5 * size), 0.0, 1.0))))
			_damage_bot(bot, perks.blast_on(bot, dmg), false, shooter,Vector3.ZERO,4.2,Vector3.ZERO,false,kind)
	if shooter == null:
		perks.blast_uavs(blast_pos, 200.0 if bolt else 700.0)
		gear.blast(blast_pos, 5.0 * size)
	for ci in cars_list.size():
		if not cars_list[ci]["exploded"]:
			var cd := blast_pos.distance_to(cars_list[ci]["center"])
			if cd < 7.5 * size:
				_damage_car(ci, 220.0)
	for wi in windows_list.size():
		if not windows_list[wi]["broken"] and blast_pos.distance_to(windows_list[wi]["center"]) < 7.0 * size:
			_shatter_window(wi)
	var self_d := blast_pos.distance_to(actor.position + Vector3.UP * 0.9)
	if shooter:
		if self_d < 6.5 * size and _are_enemies(shooter.team, 1):
			_bot_projectile_hit(shooter,roundi(lerpf(220.0,45.0,self_d/(6.5*size))),kind)
		return
	if self_d < 4.5 * size and not player_dead and not killcam_active:
		var sdmg := perks.blast(lerpf(95.0, 18.0, clampf(self_d / (4.5 * size), 0.0, 1.0)))
		player_hp = maxi(0, player_hp - sdmg)
		player_hurt_timer = 0.35
		player_regen_delay = HEALTH_REGEN_DELAY
		player_regen_tick = 0.0
		_trigger_damage_indicator(blast_pos)
		if player_hp <= 0:
			_start_player_death(null, "Crossbow" if bolt else "RPG-7", false)


func _spawn_blood_burst(hit_pos: Vector3, hit_normal: Vector3, headshot: bool, lethal: bool) -> void:
	if blood_fx_textures.is_empty() or blood_fx_mats.is_empty():
		return
	var nrm := hit_normal.normalized() if hit_normal.length_squared() > 0.01 else Vector3.UP
	var count := 8 if (headshot or lethal) else 5
	var scale_mult := 1.85 if (headshot or lethal) else 1.35
	for bi in count:
		var sp := Sprite3D.new()
		var tidx := (bi % blood_fx_textures.size()) if bi < 3 else (randi() % blood_fx_textures.size())
		sp.texture = blood_fx_textures[tidx]
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.pixel_size = (0.00125 if bi < 2 else randf_range(0.00075, 0.00115)) * scale_mult
		sp.material_override = blood_fx_mats[tidx]
		var alpha0 := 0.96 if bi < 2 else randf_range(0.82, 0.96)
		sp.modulate = Color(1.0, 1.0, 1.0, alpha0)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sp)
		sp.global_position = hit_pos + nrm * randf_range(0.02, 0.09) + Vector3(randf_range(-0.05, 0.05), randf_range(-0.05, 0.05), randf_range(-0.05, 0.05))
		var vel := (nrm * randf_range(1.4, 3.8) + Vector3(randf_range(-1.8, 1.8), randf_range(0.25, 1.9), randf_range(-1.8, 1.8))) * (1.28 if headshot else 1.0)
		var ttl := randf_range(0.30, 0.52) if (headshot or lethal) else randf_range(0.22, 0.36)
		tracers.append({
			"node": sp,
			"ttl": ttl,
			"max_ttl": ttl,
			"vel": vel,
			"gravity": 5.4 if bi > 1 else 1.5,
			"grow": (3.1 if bi < 2 else 1.85) * scale_mult,
			"alpha0": alpha0,
		})


func _update_tracers(delta: float) -> void:
	_update_projectiles(delta)
	attach.update(delta)
	for i in range(tracers.size() - 1, -1, -1):
		var tr: Dictionary = tracers[i]
		tr["ttl"] = float(tr["ttl"]) - delta
		var n: Node = tr["node"]
		if float(tr["ttl"]) <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			tracers.remove_at(i)
		elif tr.has("vel") and n is Node3D:
			var v: Vector3 = tr["vel"]
			v.y -= float(tr.get("gravity", 4.0)) * delta
			tr["vel"] = v
			(n as Node3D).global_position += v * delta
			var frac: float = clampf(float(tr["ttl"]) / maxf(0.01, float(tr.get("max_ttl", 0.25))), 0.0, 1.0)
			var sc: float = 1.0 + (1.0 - frac) * float(tr.get("grow", 1.5))
			(n as Node3D).scale = Vector3.ONE * sc
			if n is Sprite3D:
				(n as Sprite3D).modulate.a = float(tr.get("alpha0", 0.85)) * frac


var throwing_reticle := false

func _draw_knife_reticle() -> void:
	if throwing_reticle:
		for side in [-1,1]:
			for axis in [Vector2.RIGHT,Vector2.DOWN]:
				var start: Vector2 = axis * side * 3
				var end: Vector2 = axis * side * (21 if axis == Vector2.DOWN else 13)
				knife_reticle.draw_line(start,end,Color(0,0,0,0.65),3.5,true)
				knife_reticle.draw_line(start,end,Color(1,1,1,0.88),1.5,true)
		return
	# Open arcs with a thin outline so both arms read against sky or shadow.
	for stroke in [3.1, 1.35]:
		var color := Color(0,0,0,0.8) if stroke > 2 else Color(1,1,1,0.96)
		for side in [-1.0, 1.0]:
			var angle := 0.0 if side > 0 else PI
			knife_reticle.draw_arc(Vector2.ZERO,5.5,angle-0.98,angle+0.98,18,color,stroke,true)
			knife_reticle.draw_line(Vector2(side*5.5,0),Vector2(side*18,0),color,stroke,true)


func _update_crosshair(delta: float, speed: float) -> void:
	var knife: bool = active_weapon < slot_stats.size() and slot_stats[active_weapon].get("key","") == "bknife"
	var throwing: bool = equip_active_slot == "lethal" and equip_phase == "hold" and LoadoutConfig.get_lethal_def().key == "throwingknife"
	if throwing != throwing_reticle:
		throwing_reticle = throwing
		knife_reticle.queue_redraw()
	knife = knife or throwing
	if knife_reticle.visible != knife:
		knife_reticle.visible = knife
		for tick in crosshair_ticks:
			tick.visible = not knife
	if knife:
		return
	var is_snip := _slot_is_sniper(active_weapon)
	var base := 34.0 if is_snip else 6.0
	if stance == Stance.CROUCH:
		base = 24.0 if is_snip else 4.0
	elif stance == Stance.PRONE:
		base = 16.0 if is_snip else 2.5
	elif not actor.is_on_floor():
		base = 56.0 if is_snip else 16.0
	var target_spread := base + speed * (3.2 if is_snip else 1.4)
	if LoadoutConfig.has_perk("steady_aim"):
		target_spread *= 0.65
	crosshair_spread = lerpf(crosshair_spread, target_spread, minf(12.0 * delta, 1.0))
	if crosshair_ticks.size() == 4:
		var g := crosshair_spread
		crosshair_ticks[0].position = Vector2(-9.0 - g, -1.0)
		crosshair_ticks[1].position = Vector2(g, -1.0)
		crosshair_ticks[2].position = Vector2(-1.0, -9.0 - g)
		crosshair_ticks[3].position = Vector2(-1.0, g)


func _start_reload() -> void:
	if game_mode == "chamber": return
	if reloading or swapping or not equip_active_slot.is_empty() or ammo >= _current_mag_size() or reserve <= 0 or stance == Stance.DIVE:
		return
	ads_toggled = false
	reloading = true
	reload_interrupt = false
	reload_ammo_added = false
	reload_add_time = 0.0
	reload_segmented = (view_anim != null and view_anim.has_animation("reload_start") and view_anim.has_animation("reload_end"))
	sprinting = false
	reload_elapsed = 0.0
	reload_cue_idx = 0
	attach.stop_flame()
	var empty := ammo == 0
	if attach.paired(active_weapon):
		empty = attach.in_hand(active_weapon, true) == 0 or attach.in_hand(active_weapon, false) == 0
	var soh_mult := 0.5 if LoadoutConfig.has_perk("sleight_of_hand") else 1.0
	if reload_segmented:
		vm_loco = "reload_start"
		reload_cues = []
		var st_seg: Dictionary = slot_stats[active_weapon] if active_weapon < slot_stats.size() else {}
		_play_sound(str(st_seg.get("clip_out_sound", "mw2_model1887_clip_out")), -3.5)
		view_anim.play("reload_start", 0.06, 1.0 / soh_mult)
		return
	var clip := "reload_empty" if (empty and view_anim != null and view_anim.has_animation("reload_empty")) else "reload"
	vm_loco = clip
	var st_rel: Dictionary = slot_stats[active_weapon] if active_weapon < slot_stats.size() else {}
	var target_rld := 0.0
	if not st_rel.is_empty():
		target_rld = float(st_rel.get("reload_empty_time" if empty else "reload_time", 2.4)) * soh_mult
		var rkey := str(st_rel.get("key", ""))
		if st_rel.has("cues"):
			reload_cues = []
			for cue: Array in st_rel.cues:
				reload_cues.append([target_rld * float(cue[0]), cue[1], -4.0])
		elif rkey == "crossbow":
			reload_cues = [[target_rld * 0.08, "bo1_crossbow_clip_out", -3.5],
				[target_rld * 0.29, "bo1_crossbow_latch", -4.0],
				[target_rld * 0.41, "bo1_crossbow_futz", -5.0],
				[target_rld * 0.72, "bo1_crossbow_reload", -3.0]]
		elif rkey == "rpg7":
			reload_cues = [[target_rld * 0.16, "mw3_rpg7_clip_out", -4.0],
				[target_rld * 0.57, "mw3_rpg7_reload", -3.0],
				[target_rld * 0.74, "mw3_rpg7_twist", -4.0]]
		elif rkey == "an94":
			reload_cues = [
				[target_rld * 0.28, "fly_an94_mag_out", -4.5],
				[target_rld * 0.62, "fly_an94_mag_in", -4.0],
			]
			if empty:
				reload_cues.append([target_rld * 0.80, "fly_an94_bolt_back", -4.5])
				reload_cues.append([target_rld * 0.90, "fly_an94_bolt_release", -4.0])
		elif rkey == "deagle":
			reload_cues = [
				[target_rld * 0.22, "wpfoly_de50_reload_clipout_v1", -4.0],
				[target_rld * 0.62, "wpfoly_de50_reload_clipin_v1", -3.5],
			]
			if empty:
				reload_cues.append([target_rld * 0.82, "wpfoly_de50_reload_chamber_v1", -3.5])
		else:
			reload_cues = [
				[target_rld * 0.22, str(st_rel.get("clip_out_sound", "fly_an94_mag_out")), -4.0],
				[target_rld * 0.62, str(st_rel.get("reload_sound", "fly_an94_mag_in")), -3.5],
			]
	elif active_weapon == 1:
		if empty:
			reload_cues = [
				[0.36, "wpfoly_de50_reload_clipout_v1", -4.0],
				[1.16, "wpfoly_de50_reload_clipin_v1", -3.5],
				[1.60, "wpfoly_de50_reload_chamber_v1", -3.5],
			]
		else:
			reload_cues = [
				[0.36, "wpfoly_de50_reload_clipout_v1", -4.0],
				[1.16, "wpfoly_de50_reload_clipin_v1", -3.5],
			]
	elif empty:
		reload_cues = [
			[22.0 / 30.0, "fly_an94_mag_out", -4.5],
			[47.0 / 30.0, "fly_an94_mag_in", -4.0],
			[72.0 / 30.0, "fly_an94_bolt_back", -4.5],
			[84.0 / 30.0, "fly_an94_bolt_release", -4.0],
		]
	else:
		reload_cues = [
			[22.0 / 30.0, "fly_an94_mag_out", -4.5],
			[47.0 / 30.0, "fly_an94_mag_in", -4.0],
		]
	if view_anim != null and view_anim.has_animation(clip):
		var eff_dur := target_rld if target_rld > 0.25 else (view_anim.get_animation(clip).length * soh_mult)
		# Authentic CoD reloadAddTime: mag seats & ammo refills before the final recovery frames finish
		reload_add_time = eff_dur * (0.70 if empty else 0.60)
		if target_rld > 0.25:
			_play_vm_timed(clip, target_rld, 0.08)
		else:
			view_anim.play(clip, 0.08, 1.0 / soh_mult)


func _cancel_reload() -> void:
	reloading = false
	reload_segmented = false
	reload_interrupt = false
	reload_ammo_added = false
	reload_add_time = 0.0
	reload_cues.clear()


func _apply_reload_ammo() -> void:
	if reload_ammo_added:
		return
	reload_ammo_added = true
	tally.reload_done()
	var need := mini(_current_mag_size() - ammo, reserve)
	var in_right := attach.in_hand(active_weapon, false)
	ammo += need
	if attach.paired(active_weapon):
		attach.split_reload(active_weapon, in_right)
	reserve -= need
	weapon_ammo[active_weapon] = ammo
	weapon_reserve[active_weapon] = reserve


func _finish_reload() -> void:
	if not reloading:
		return
	_apply_reload_ammo()
	reloading = false
	reload_ammo_added = false
	reload_add_time = 0.0


func _update_cues(delta: float) -> void:
	if reloading:
		reload_elapsed += delta
		if not reload_segmented and not reload_ammo_added and reload_add_time > 0.0 and reload_elapsed >= reload_add_time:
			_apply_reload_ammo()
		while reload_cue_idx < reload_cues.size() and reload_elapsed >= reload_cues[reload_cue_idx][0]:
			var c = reload_cues[reload_cue_idx]
			_play_sound(c[1], c[2])
			reload_cue_idx += 1
	if first_raise_elapsed >= 0.0:
		first_raise_elapsed += delta
		while first_raise_cue_idx < first_raise_cues.size() and first_raise_elapsed >= first_raise_cues[first_raise_cue_idx][0]:
			var fc = first_raise_cues[first_raise_cue_idx]
			_play_sound(fc[1], fc[2])
			first_raise_cue_idx += 1
		if first_raise_cue_idx >= first_raise_cues.size():
			first_raise_elapsed = -1.0


# Visual timing shared by the local operator and replicated players.
const PRONE_FROM_STAND := 0.90
const PRONE_FROM_CROUCH := 0.55

func _play_body_pose(anim: AnimationPlayer, pose: String, left: float, delta: float, fallback: float) -> float:
	var current := anim.current_animation
	var prone := pose.begins_with("pb_prone_")
	var entering := prone and not current.begins_with("pb_prone_")
	left = maxf(0.0, left - delta) if prone else 0.0
	# An aim change or a crawl starting mid-descent must not cut the blend short.
	if current == pose or (left > 0.0 and not entering) or not anim.has_animation(pose):
		return left
	if entering and current != "pb_dive_prone":
		left = PRONE_FROM_CROUCH if current.begins_with("pb_crouch_") else PRONE_FROM_STAND
	anim.play(pose, maxf(left, fallback))
	return left


func _update_body_anim(delta: float, _moving: bool) -> void:
	if body_anim == null:
		return
	if mantling and not mantle_clip.is_empty() and body_anim.has_animation(mantle_clip):
		if body_anim.current_animation != mantle_clip:
			body_anim.play(mantle_clip, 0.06, body_anim.get_animation(mantle_clip).length / maxf(mantle_dur, 0.1))
		player_torso_clip = ""
		player_torso_time = 0.0
		return
	var cur_key := str(slot_defs[active_weapon]["key"]) if active_weapon < slot_defs.size() else "an94"
	var is_pistol := cur_key in PISTOLS
	var local_vel := actor.global_basis.inverse() * actor.get_real_velocity()
	var pose := _pick_body_anim(local_vel, stance, sprinting, ads_held, vm_fire_timer > 0.0, reloading, floor_grace > 0.0, is_pistol)
	var pair := attach.paired(active_weapon)
	if pair:
		pose = PAIR_POSES.get(pose, pose)
	prone_blend_left = _play_body_pose(body_anim, pose, prone_blend_left, delta, 0.14)
	# Upper-body torso layer (pt_*) runs on top of moving legs
	if player_melee_active:
		var wtype_m := "pistol" if is_pistol else "rifle"
		var stname_m := "prone" if stance == Stance.PRONE else ("crouch" if stance == Stance.CROUCH else "stand")
		if player_melee_phase == "putaway":
			var pclip_m := "pt_%s_%s_putaway" % [wtype_m, stname_m]
			player_torso_clip = pclip_m
			if player_torso_anim != null and player_torso_anim.has_animation(pclip_m):
				var pt_dur := player_torso_anim.get_animation(pclip_m).length
				var frac := clampf(1.0 - (player_melee_timer / maxf(player_melee_phase_dur, 0.04)), 0.0, 1.0)
				player_torso_time = frac * pt_dur
		elif player_melee_phase in ["knife", "tactical"]:
			var mclip := "pt_melee_crouch_left2right" if stance != Stance.STAND else "pt_melee_left2right"
			player_torso_clip = mclip
			if player_torso_anim != null and player_torso_anim.has_animation(mclip):
				var pt_dur := player_torso_anim.get_animation(mclip).length
				var frac := clampf(1.0 - (player_melee_timer / maxf(player_melee_phase_dur, 0.05)), 0.0, 1.0)
				player_torso_time = frac * pt_dur
		elif player_melee_phase == "pullout":
			var rclip_m := "pt_%s_%s_raise" % [wtype_m, stname_m]
			player_torso_clip = rclip_m
			if player_torso_anim != null and player_torso_anim.has_animation(rclip_m):
				var pt_dur := player_torso_anim.get_animation(rclip_m).length
				var frac := clampf(1.0 - (player_melee_timer / maxf(player_melee_phase_dur, 0.05)), 0.0, 1.0)
				player_torso_time = frac * pt_dur
	elif not equip_active_slot.is_empty():
		var wtype_e := "pistol" if is_pistol else "rifle"
		var stname_e := "prone" if stance == Stance.PRONE else ("crouch" if stance == Stance.CROUCH else "stand")
		if equip_phase == "putaway":
			var pclip_e := "pt_%s_%s_putaway" % [wtype_e, stname_e]
			player_torso_clip = pclip_e
			if player_torso_anim != null and player_torso_anim.has_animation(pclip_e):
				var pt_dur := player_torso_anim.get_animation(pclip_e).length
				var frac := clampf(1.0 - (equip_anim_timer / maxf(equip_phase_dur, 0.05)), 0.0, 1.0)
				player_torso_time = frac * pt_dur
		elif equip_phase == "hold":
			var hclip_e := "pt_grenade_prone_prime" if stance == Stance.PRONE else ("pt_grenade_crouch_prime" if stance == Stance.CROUCH else "pt_grenade_stand_prime")
			player_torso_clip = hclip_e
			if player_torso_anim != null and player_torso_anim.has_animation(hclip_e):
				var pt_dur := player_torso_anim.get_animation(hclip_e).length
				player_torso_time = minf(equip_cook_time, maxf(pt_dur - 0.05, 0.0))
		elif equip_phase == "throw":
			var edef_tp := LoadoutConfig.get_lethal_def() if equip_active_slot == "lethal" else LoadoutConfig.get_tactical_def()
			var ekey_tp := str(edef_tp["key"])
			var tclip_e := ""
			if ekey_tp == "throwingknife":
				tclip_e = "pt_tomahawk_%s_throw" % stname_e
			elif stance == Stance.PRONE:
				tclip_e = "pt_prone_grenade_throw"
			elif stance == Stance.CROUCH:
				tclip_e = "pt_crouch_grenade_throw"
			else:
				tclip_e = "pt_grenade_stand_throw"
			player_torso_clip = tclip_e
			if player_torso_anim != null and player_torso_anim.has_animation(tclip_e):
				var pt_dur := player_torso_anim.get_animation(tclip_e).length
				var frac := clampf(1.0 - (equip_anim_timer / maxf(equip_phase_dur, 0.05)), 0.0, 1.0)
				player_torso_time = frac * pt_dur
		elif equip_phase == "pullout":
			var rclip_e := "pt_%s_%s_raise" % [wtype_e, stname_e]
			player_torso_clip = rclip_e
			if player_torso_anim != null and player_torso_anim.has_animation(rclip_e):
				var pt_dur := player_torso_anim.get_animation(rclip_e).length
				var frac := clampf(1.0 - (equip_anim_timer / maxf(equip_phase_dur, 0.05)), 0.0, 1.0)
				player_torso_time = frac * pt_dur
	elif swapping and swap_phase in ["out", "in"]:
		var wtype := "pistol" if is_pistol else "rifle"
		var stname := "prone" if stance == Stance.PRONE else ("crouch" if stance == Stance.CROUCH else "stand")
		var act := "putaway" if swap_phase == "out" else "raise"
		var sclip := "pt_%s_%s_%s" % [wtype, stname, act]
		player_torso_clip = sclip
		if player_torso_anim != null and player_torso_anim.has_animation(sclip):
			var pt_dur := player_torso_anim.get_animation(sclip).length
			var frac := clampf(1.0 - (swap_timer / maxf(swap_phase_dur, 0.05)), 0.0, 1.0)
			player_torso_time = frac * pt_dur
	elif reloading:
		var rclip := ("pt_reload_prone_pistol" if stance == Stance.PRONE else ("pt_reload_crouch_pistol" if stance == Stance.CROUCH else "pt_reload_stand_pistol")) if is_pistol else ("pt_reload_prone_auto" if stance == Stance.PRONE else ("pt_reload_crouch_rifle" if stance == Stance.CROUCH else "pt_reload_stand_rifle"))
		player_torso_clip = rclip
		if player_torso_anim != null and player_torso_anim.has_animation(rclip):
			var vm_dur := view_anim.get_animation(vm_loco).length if (view_anim != null and view_anim.has_animation(vm_loco)) else 2.8
			var pt_dur := player_torso_anim.get_animation(rclip).length
			player_torso_time = (reload_elapsed / maxf(vm_dur, 0.1)) * pt_dur
	elif vm_fire_timer > 0.0:
		var fclip := ("pt_prone_ads_shoot_pistol" if stance == Stance.PRONE else ("pt_crouch_shoot_ads_pistol" if stance == Stance.CROUCH else "pt_stand_shoot_ads_pistol")) if is_pistol else ("pt_prone_ads_shoot" if stance == Stance.PRONE else ("pt_crouch_shoot_ads" if stance == Stance.CROUCH else "pt_stand_shoot_ads"))
		if pair and player_torso_anim and player_torso_anim.has_animation(PAIR_ARMS[fclip]):
			fclip = PAIR_ARMS[fclip]
		if player_torso_clip != fclip:
			player_torso_clip = fclip
			player_torso_time = 0.0
		player_torso_time += delta
	else:
		player_torso_clip = ""
		player_torso_time = 0.0
	if pair:
		_pair_arms()


func _update_loco_anim(axes: Vector3, speed: float) -> void:
	if view_anim == null or reloading or swapping or not equip_active_slot.is_empty() or player_melee_active or vm_fire_timer > 0.0:
		return
	if vm_loco in ["first_raise", "alt", "pullout", "putaway", "fire", "rechamber", "d2p_in", "d2p_out", "sprint_in", "sprint_out", "crawl_in", "crawl_out"] and view_anim.is_playing():
		return
	var target := "idle"
	if stance == Stance.DIVE:
		target = "d2p"
	elif sprinting:
		target = "sprint"
	elif stance == Stance.PRONE and speed > 0.2 and not ads_held:
		if absf(axes.x) > absf(axes.z):
			target = "crawl_right" if axes.x > 0.0 else "crawl_left"
		elif axes.z > 0.0:
			target = "crawl_back"
		else:
			target = "crawl_forward"
	if vm_loco != target or (target == "sprint" and (view_anim.current_animation != "sprint" or not view_anim.is_playing())):
		if target == "sprint" and vm_loco != "sprint_in" and vm_loco != "sprint" and view_anim.has_animation("sprint_in"):
			vm_loco = "sprint_in"
			_play_vm_timed("sprint_in", float(move_cfg.get("sprintInTime", 0.20)), 0.06)
			return
		vm_loco = target
		if target == "sprint":
			_play_vm_timed("sprint", float(move_cfg.get("sprintLoopTime", 0.877)), 0.08)
		elif target == "d2p":
			_play_vm_timed("d2p", float(move_cfg.get("dtpLoopTime", 0.70)), 0.06)
		elif view_anim.has_animation(target):
			view_anim.play(target, 0.08)


func _play_vm_timed(clip: String, target_duration: float, blend := 0.08) -> void:
	if view_anim != null and view_anim.has_animation(clip):
		var dur := view_anim.get_animation(clip).length
		var speed := dur / maxf(target_duration, 0.05) if target_duration > 0.0 else 1.0
		view_anim.play(clip, blend, speed)


func _load_shell() -> void:
	if attach.paired(active_weapon):
		attach.load_shells(active_weapon)
	else:
		ammo += 1
		reserve -= 1
	weapon_ammo[active_weapon] = ammo
	weapon_reserve[active_weapon] = reserve


func _pump_sound(idx: int) -> void:
	if str(slot_stats[idx].get("key", "")) in ["model1887", "shotgun"]:
		_play_sound(str(slot_stats[idx].get("clip_out_sound", "mw2_model1887_clip_out")), -3.5)


func _on_vm_anim_finished(finished_name: StringName, source_ap: AnimationPlayer = null) -> void:
	if view_anim == null or (source_ap != null and source_ap != view_anim) or swapping:
		return
	if finished_name == &"reload_start" and reloading and reload_segmented:
		# MW2 model1887_mp has reloadStartAdd = 1: reload_start opens the lever AND inserts the first shell
		if ammo < _current_mag_size() and reserve > 0:
			_load_shell()
		if ammo < _current_mag_size() and reserve > 0 and not reload_interrupt:
			vm_loco = "reload"
			var st_s: Dictionary = slot_stats[active_weapon] if active_weapon < slot_stats.size() else {}
			_play_sound(str(st_s.get("reload_sound", "mw2_model1887_reload")), -3.0)
			view_anim.play("reload", 0.04, 1.0)
		else:
			vm_loco = "reload_end"
			var st_se: Dictionary = slot_stats[active_weapon] if active_weapon < slot_stats.size() else {}
			_play_sound(str(st_se.get("clip_out_sound", "mw2_model1887_clip_out")), -3.5)
			view_anim.play("reload_end", 0.04, 1.0)
	elif finished_name == &"reload" and reloading and reload_segmented:
		if ammo < _current_mag_size() and reserve > 0:
			_load_shell()
		if ammo < _current_mag_size() and reserve > 0 and not reload_interrupt:
			var st_s2: Dictionary = slot_stats[active_weapon] if active_weapon < slot_stats.size() else {}
			_play_sound(str(st_s2.get("reload_sound", "mw2_model1887_reload")), -3.0)
			view_anim.play("reload", 0.02, 1.0)
			view_anim.seek(0.0, true)
		else:
			vm_loco = "reload_end"
			var st_e: Dictionary = slot_stats[active_weapon] if active_weapon < slot_stats.size() else {}
			_play_sound(str(st_e.get("clip_out_sound", "mw2_model1887_clip_out")), -3.5)
			view_anim.play("reload_end", 0.04, 1.0)
	elif finished_name == &"reload_end" and reloading and reload_segmented:
		tally.reload_done()
		reloading = false
		reload_segmented = false
		reload_interrupt = false
		vm_loco = "idle"
		if view_anim.has_animation("idle"):
			view_anim.play("idle", 0.08)
	elif finished_name == &"reload" or finished_name == &"reload_empty":
		_finish_reload()
		vm_loco = "idle"
		if view_anim.has_animation("idle"):
			view_anim.play("idle", 0.08)
	elif (finished_name == &"fire" or finished_name == &"ads_fire") and (attach.in_hand(active_weapon, false) if attach.paired(active_weapon) else ammo) > 0 and view_anim.has_animation("rechamber") and not reloading and not sprinting:
		var rclip := "rechamber_ads" if (ads_alpha > 0.35 and view_anim.has_animation("rechamber_ads")) else "rechamber"
		vm_loco = "rechamber"
		var rdur := view_anim.get_animation(rclip).length
		vm_fire_timer = maxf(vm_fire_timer, rdur)
		if not attach.paired(active_weapon): # each hand keeps its own time
			shot_timer = maxf(shot_timer, rdur * 0.92)
		if active_weapon < slot_stats.size():
			_pump_sound(active_weapon)
		view_anim.play(rclip, 0.04, 1.0)
	elif finished_name == &"sprint_in" and sprinting:
		vm_loco = "sprint"
		_play_vm_timed("sprint", float(move_cfg.get("sprintLoopTime", 0.877)), 0.06)
	elif finished_name == &"d2p_in" and stance == Stance.DIVE:
		dive_phase = "loop"
		vm_loco = "d2p"
		_play_vm_timed("d2p", float(move_cfg.get("dtpLoopTime", 0.70)), 0.04)
	elif finished_name == &"d2p_out":
		dive_phase = ""
		vm_loco = "idle"
		if view_anim.has_animation("idle"):
			view_anim.play("idle", 0.08)
	elif not sprinting and stance != Stance.DIVE and not reloading:
		vm_loco = "idle"
		if view_anim.has_animation("idle"):
			view_anim.play("idle", 0.08)


func position_camera() -> void:
	var eye := actor.position + Vector3.UP * (eye_height + step_smooth)
	cam.rotation = Vector3(clampf(pitch + viewkick.x, -1.42, 1.42) - (0.23 if third else 0.0) - mantle_dip * 0.06, actor.rotation.y + orbit + viewkick.y, mantle_dip * 0.045)
	cam.position = eye
	if third:
		var shoulder := Vector3(0.56, 0.11, 2.85).lerp(Vector3(0.42, 0.08, 1.85), ads_alpha)
		var offset := cam.basis * shoulder
		var query := PhysicsRayQueryParameters3D.create(eye, eye + offset, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		cam.position = eye + offset if hit.is_empty() else hit.position - offset.normalized() * 0.16
	else:
		var eased := ads_alpha * ads_alpha * (3.0 - 2.0 * ads_alpha)
		var hip := 1.0 - eased
		var bob_mult := lerpf(1.0, float(move_cfg.get("adsViewBobMult", 0.2)), eased)
		cam.position.y += sin(phase * 2.0) * 0.016 * stride * bob_mult
		# Do not add manual gun bob during sprint or dive — sprint_loop/d2p already animate the gun 1-to-1
		var gun_bob := 0.0 if (sprinting or mantling or on_ladder or stance == Stance.DIVE or dive_phase == "out") else 1.0
		var hip_z := (0.020 if active_weapon == 1 else 0.035) * hip
		var hip_pos := Vector3(
			(sin(phase) * 0.015 * stride * gun_bob + sway.x) * hip - mantle_dip * 0.06,
			(absf(cos(phase)) * -0.012 * stride * gun_bob + sway.y) * hip - swap_dip * 0.24 - mantle_dip * 0.22 - ladder_dip * 0.22,
			hip_z + (0.010 * stride * gun_bob) * hip - mantle_dip * 0.05)
		var vm_node := _active_vm_node()
		if slot_defs[active_weapon].key == "rpg7" and game_mode not in Party.MODES:
			hip_pos += Vector3(0.015, -0.016, -0.064) * hip
		var wants_mp7_dip: bool = sprinting and active_weapon < slot_defs.size() and str(slot_defs[active_weapon].get("key", "")) == "mp7"
		mp7_sprint_dip = move_toward(mp7_sprint_dip, 1.0 if wants_mp7_dip else 0.0, get_physics_process_delta_time() * 5.5)
		if mp7_sprint_dip > 0.001:
			hip_pos.y -= mp7_sprint_dip * 0.068
		vm_node.position = hip_pos
		vm_node.rotation = Vector3(
			cos(phase * 2.0) * 0.012 * stride * gun_bob * hip - swap_dip * 0.35 - mantle_dip * 0.48 - ladder_dip * 0.45,
			PI * 0.5 + sin(phase) * 0.022 * stride * gun_bob * hip,
			sin(phase) * 0.018 * stride * gun_bob * hip + mantle_dip * 0.32)
		_apply_ads_animation()


func _trigger_damage_indicator(source_pos: Vector3) -> void:
	damage_dir_source = source_pos
	damage_dir_timer = 1.15
	blood_dir_source = source_pos
	blood_dir_timer = 0.85
	# Pick matching or oldest slot in the 4-arrow MW2 directional indicator pool
	if not damage_arrows.is_empty():
		var best_slot := 0
		var best_t := 999.0
		for ai in damage_arrows.size():
			var d_entry: Dictionary = damage_arrows[ai]
			if float(d_entry["timer"]) > 0.0 and (d_entry["source"] as Vector3).distance_squared_to(source_pos) < 6.25:
				best_slot = ai
				break
			if float(d_entry["timer"]) < best_t:
				best_t = float(d_entry["timer"])
				best_slot = ai
		damage_arrows[best_slot]["source"] = source_pos
		damage_arrows[best_slot]["timer"] = 1.8
		damage_arrows[best_slot]["max_t"] = 1.8
	# Authentic MW2 directional view-flinch on hit (crisp upward/lateral jolt)
	var to_src := source_pos - actor.position
	to_src.y = 0.0
	var side_sign := 0.0
	if to_src.length_squared() > 0.01:
		var local_src := actor.global_basis.inverse() * to_src.normalized()
		side_sign = clampf(-local_src.x, -1.0, 1.0)
	var jolt: float = perks.flinch()
	viewkick.x = clampf(viewkick.x + randf_range(0.022, 0.036) * jolt, -0.14, 0.14)
	viewkick.y = clampf(viewkick.y + side_sign * randf_range(0.014, 0.026) * jolt, -0.10, 0.10)
	# Authentic BO2 getting-shot flesh impact + pain layer (balanced volume)
	_play_sfx_group("plr_hit_flesh", -10.0, 0.94, 1.06)
	_play_sfx_group("plr_pain_hit", -12.0, 0.95, 1.05)


# An explosive of an enemy hangs on the player.
func _show_stuck() -> void:
	if player_dead or killcam_active: return
	stuck_timer = STUCK_TIME
	_play_sound("mw3_equip_semtex_stick", -2.0, 1.0)


func _push_killfeed(msg: String, col := Color(0.95, 0.96, 0.98)) -> void:
	if killfeed != null: killfeed.note(msg, col)


# [name, colour] for the kill feed. A null bot is nobody in particular, unless it is the player.
func _feed_name(bot: BotActor, me := false) -> Array:
	if me: return [Profile.display(), killfeed.YOU]
	if bot == null: return []
	return [bot.bot_name if not bot.bot_name.is_empty() else "Bot %d" % (bot.slot + 1), killfeed.ENEMY if _are_enemies(1, bot.team) else killfeed.FRIEND]


# The kill feed key of what killed the player, from the words of the death screen.
func _cause_of(label: String) -> String:
	match label:
		"MELEE": return "melee"
		"FALL DAMAGE": return "fall"
		"Grenade Launcher": return "gl"
		"BOUNCING BETTY": return "betty"
	for list in [REPLAY_WEAPONS, LoadoutConfig.LETHAL_EQUIPMENT, LoadoutConfig.TACTICAL_EQUIPMENT]:
		for def in list:
			if str(def.name).to_upper() == label.to_upper(): return def.key
	return "frag"


func _update_minimap(delta: float) -> void:
	if minimap_map_pivot == null or minimap_map_tex == null:
		return
	var map_px := MINIMAP_UI_SIZE * MINIMAP_ZOOM
	# BO1 compass_map_mp_nuked.png has +X (Yellow House) at UP (v=0) and -Z (Cul De Sac) at LEFT (u=0)
	var radar_actor: Node3D = spectator.target.body if spectator and spectator.target else actor
	var u := (radar_actor.position.z - MINIMAP_MIN_Z) / MINIMAP_WORLD_SIZE
	var v := (MINIMAP_MAX_X - radar_actor.position.x) / MINIMAP_WORLD_SIZE
	minimap_map_tex.position = Vector2(-u * map_px, -v * map_px)
	minimap_map_pivot.rotation = radar_actor.rotation.y + PI * 0.5

	# Enemy blips in player-local space (+X = Right, -Z = Up on radar)
	var uav_on := uav_active_timer > 0.0 or perks.friendly_uav()
	sweep_band.visible = uav_on
	var previous := sweep_phase
	if uav_on:
		sweep_phase = fmod(sweep_phase + delta / 2.4, 1.0)
		var sweep_y := sweep_phase * (MINIMAP_UI_SIZE + 36.0)
		sweep_band.position.y = sweep_y - 36.0
	var px_per_m := map_px / MINIMAP_WORLD_SIZE
	var inv_basis := radar_actor.global_basis.inverse()
	var half := MINIMAP_UI_SIZE * 0.5
	var bidx := 0
	for bot in bots:
		if bidx >= minimap_blips.size():
			break
		var blip := minimap_blips[bidx]
		bidx += 1
		if bot.body == radar_actor or not bot.alive or not bots_enabled:
			blip.modulate.a = 0.0
			continue
		bot.radar_ping = maxf(0.0, bot.radar_ping - delta)
		var live_rel := inv_basis * (bot.body.position - radar_actor.position)
		var live_by := clampf(half + live_rel.z * px_per_m, 6.0, MINIMAP_UI_SIZE - 6.0)
		if uav_on and _are_enemies(1, bot.team) and not perks.has(bot, "ghost"):
			var crossing := live_by / (MINIMAP_UI_SIZE + 36.0)
			var passed := previous < crossing and crossing <= sweep_phase
			if sweep_phase < previous:
				passed = crossing > previous or crossing <= sweep_phase
			if passed:
				bot.radar_ping = maxf(bot.radar_ping, 2.2)
				bot.radar_ping_pos = bot.body.position
		var show_pos: Vector3 = bot.body.position if bot.team == 1 else (bot.radar_ping_pos if bot.radar_ping_pos != Vector3.ZERO else bot.body.position)
		var local_rel := inv_basis * (show_pos - radar_actor.position)
		var bx := clampf(half + local_rel.x * px_per_m, 6.0, MINIMAP_UI_SIZE - 6.0)
		var by := clampf(half + local_rel.z * px_per_m, 6.0, MINIMAP_UI_SIZE - 6.0)
		blip.position = Vector2(bx - 7.0, by - 7.0)
		if bot.team == 1:
			blip.rotation = radar_actor.rotation.y - bot.body.rotation.y
		blip.modulate = Color("6cd7ff") if bot.team == 1 else Color(1.0, 0.22, 0.18, clampf(bot.radar_ping / 1.4, 0.0, 1.0))
	while bidx < minimap_blips.size():
		minimap_blips[bidx].modulate.a = 0.0
		bidx += 1

	# Portable Radar icon + synced expanding sonar pulse on the minimap
	if minimap_radar_overlay != null:
		minimap_radar_entries.clear()
		for eq in active_equipment:
			if str(eq.get("key", "")) != "radar" or not bool(eq.get("armed", false)):
				continue
			var rn: Node3D = eq["node"]
			if not is_instance_valid(rn):
				continue
			var rel_r := inv_basis * (rn.global_position - radar_actor.position)
			var rx := half + rel_r.x * px_per_m
			var ry := half + rel_r.z * px_per_m
			var cov_px := 9.0 * px_per_m
			var p_frac := clampf(float(eq.get("radar_pulse_t", 0.0)) / 1.15, 0.0, 1.0)
			minimap_radar_entries.append({
				"pos": Vector2(rx, ry),
				"radius": cov_px,
				"pulse": p_frac,
			})
		minimap_radar_overlay.queue_redraw()


func _draw_minimap_radar_overlay() -> void:
	if minimap_radar_overlay == null:
		return
	for entry in minimap_radar_entries:
		var c: Vector2 = entry["pos"]
		var rad: float = float(entry["radius"])
		var p: float = float(entry["pulse"])
		# Subtle coverage area fill + outer boundary ring
		minimap_radar_overlay.draw_circle(c, rad, Color(0.22, 0.96, 0.56, 0.07))
		minimap_radar_overlay.draw_arc(c, rad, 0.0, TAU, 48, Color(0.28, 1.0, 0.60, 0.32), 1.25, true)
		# Expanding MW3 sonar pulse ring synced to the 3D world pulse
		if p < 1.0:
			var pr := lerpf(3.0, rad, p)
			var pa := (1.0 - p) * 0.85
			minimap_radar_overlay.draw_arc(c, pr, 0.0, TAU, 48, Color(0.38, 1.0, 0.68, pa), 2.0, true)
		# Crisp Portable Radar icon (diamond + bright center)
		var sz := 5.0
		var pts := PackedVector2Array([
			c + Vector2(0.0, -sz),
			c + Vector2(sz, 0.0),
			c + Vector2(0.0, sz),
			c + Vector2(-sz, 0.0),
		])
		minimap_radar_overlay.draw_colored_polygon(pts, Color(0.25, 1.0, 0.58, 0.95))
		minimap_radar_overlay.draw_circle(c, 2.0, Color(0.95, 1.0, 0.98, 1.0))


func _update_hud(delta: float) -> void:
	_update_minimap(delta)

	if match_timer_label != null:
		var mins := ceili(match_time_left) / 60
		var secs := ceili(match_time_left) % 60
		match_timer_label.text = "%02d:%02d" % [mins, secs]
		if game_mode == "chamber":
			var left := maxi(0,Party.LIVES-player_deaths)
			match_timer_label.text = "1 LIFE" if left == 1 else "%d LIVES" % left

	if game_mode in Party.SOLO:
		var watched: BotActor = spectator.target if spectator else null
		var lead_name := "YOU"
		var mine := player_score if game_mode in Party.MODES else player_kills
		var lead_kills := mine
		for b in bots:
			var value := b.points if game_mode in Party.MODES else b.kills
			if bots_enabled and value > lead_kills:
				lead_kills = value
				lead_name = b.bot_name.to_upper()
		score_left.text = "%s    %d" % [Profile.display(),mine]
		if watched and lead_name == "YOU": lead_name = Profile.display()
		var leading := watched.points >= lead_kills if watched else mine >= lead_kills
		score_right.text = "LEADING" if leading else "%d    %s" % [lead_kills, lead_name]
		score_caption.text = LoadoutConfig.get_mode_display_name(game_mode) + "     /     " + goal_text()
	else:
		score_left.text = "%s    %d" % [side_name(1),allies_score]
		score_right.text = "%d    %s" % [axis_score,side_name(2)]
		score_caption.text = "%s     /     %s" % [LoadoutConfig.get_mode_display_name(game_mode), goal_text()]
		if infection and infection.is_ill(null): score_caption.text = "INFECTED     /     " + ("KNIFE THE SURVIVORS" if infection.has_knife(null) else "GET A KILL TO TAKE THE KNIFE")
		if game_mode == "dom":
			for flag: Dictionary in dom_flags:
				var owner := int(flag.owner)
				score_caption.text += "   %s%s" % [flag.label, "●" if owner == 1 else ("▲" if owner == 2 else "○")]
	if equip_hud_label != null:
		var ldef_h := LoadoutConfig.get_lethal_def()
		var tdef_h := LoadoutConfig.get_tactical_def()
		equip_hud_label.text = "[G] %s x%d   •   [T] %s x%d" % [str(ldef_h["name"]).to_upper(), lethal_ammo, str(tdef_h["name"]).to_upper(), tactical_ammo]
		attach_hint_label.text = attach.hint(active_weapon)
		if infection and infection.has_knife(null): equip_hud_label.text = "KNIFE ONLY"
		if game_mode == "gun": equip_hud_label.text = "WEAPON   %02d / 20" % mini(20,player_score+1)
		if game_mode == "chamber": equip_hud_label.text = "MELEE TO EARN A ROUND" if ammo == 0 else "ONE HIT KILL"
		if game_mode == "sticks": equip_hud_label.text = "[G] THROWING KNIFE x%d" % lethal_ammo
	if concuss_flash_timer > 0.0:
		concuss_flash_timer = maxf(0.0, concuss_flash_timer - delta)
	if flash_overlay != null:
		if flash_blind_timer > 0.0:
			flash_blind_timer = maxf(0.0, flash_blind_timer - delta)
			# Full pure whiteout while > 1.5 s remaining, then smooth fade out
			flash_overlay.color = Color(1.0, 0.99, 0.96, clampf(flash_blind_timer / 1.5, 0.0, 1.0))
		elif concuss_flash_timer > 0.0:
			# Brief sharp white pop from concussion detonation that quickly fades back to clear
			flash_overlay.color = Color(1.0, 0.99, 0.98, clampf(concuss_flash_timer / 0.38, 0.0, 0.96))
		elif concuss_timer > 0.0:
			var ca := clampf(concuss_timer / 2.5, 0.0, 1.0)
			flash_overlay.color = Color(0.76, 0.86, 1.0, ca * 0.22 * (0.75 + 0.25 * sin(concuss_sway_t)))
		else:
			flash_overlay.color.a = 0.0
	if concuss_timer > 0.0:
		concuss_timer = maxf(0.0, concuss_timer - delta)
		concuss_sway_t += delta * (TAU / 0.75)
		if not player_dead and not killcam_active:
			var ca_roll := clampf(concuss_timer / 2.0, 0.0, 1.0)
			cam.rotation.z += sin(concuss_sway_t) * deg_to_rad(3.2) * ca_roll
	if fps_label != null:
		fps_label.visible = LoadoutConfig.show_fps
		if fps_label.visible:
			fps_label.text = "FPS %d" % Engine.get_frames_per_second()

	if not loaded_parts.is_empty():
		for part in loaded_parts:
			if not _active_vm_node().is_ancestor_of(part): continue
			part.visible = ammo > 0 or (reloading and reload_elapsed > reload_add_time * 0.42)
	# Ammo & bullet pips
	var mag_max := maxi(1,spectator.target.ammo) if spectator and spectator.target else maxi(1,ammo) if game_mode == "chamber" else _current_mag_size()
	var low_ammo := ammo < mag_max and ammo <= int(floor(float(mag_max) * 0.25))
	if last_pip_count != mag_max:
		last_pip_count = mag_max
		var pitch_px := minf(8.0, 244.0 / maxi(mag_max, 1))
		ammo_pips_box.add_theme_constant_override("separation", 1 if pitch_px < 6 else 3)
		while ammo_pips.size() < mag_max:
			var icon := Control.new()
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.draw.connect(_draw_round.bind(icon))
			ammo_pips_box.add_child(icon)
			ammo_pips.append(icon)
		for icon in ammo_pips:
			icon.custom_minimum_size = Vector2(maxf(1, floorf(pitch_px) - (1 if pitch_px < 6 else 3)), 16)
	ammo_label.modulate = Color("ff735a") if low_ammo else Color.WHITE
	ammo_count.modulate = ammo_label.modulate
	var pair := attach.paired(active_weapon)
	var hands := [attach.in_hand(active_weapon, true), attach.in_hand(active_weapon, false)] if pair else [ammo, 0]
	ammo_count.text = "%d  |  %d" % hands if pair else str(ammo)
	ammo_reserve.text = "" if game_mode == "chamber" else "/ %d" % reserve
	equipped_name.text = attach.title(active_weapon)
	if reload_prompt_label != null:
		reload_prompt_label.visible = low_ammo and ammo > 0 and reserve > 0 and not reloading
		if reload_prompt_label.visible:
			reload_prompt_label.modulate.a = 0.55 + 0.45 * absf(sin(float(Time.get_ticks_msec()) * 0.008))
	if mantle_prompt != null:
		mantle_prompt.visible = _mantle_hint(delta)
	for pi in ammo_pips.size():
		var pip := ammo_pips[pi]
		pip.visible = pi < mag_max
		if pip.visible:
			if (pi % (mag_max / 2) < hands[pi * 2 / mag_max]) if pair else pi < ammo:
				pip.modulate = Color("ff735a") if low_ammo else Color("f5f8fa")
			else:
				pip.modulate = Color(0.6, 0.67, 0.7, 0.38)



	# Authentic CoD Hitmarker pop-in & fade (white on hit, crimson red on kill, gold-red on headshot)
	if hitmarker != null:
		var hm_a := clampf(hitmarker_timer / maxf(0.05, hitmarker_max_t), 0.0, 1.0)
		hitmarker.visible = hm_a > 0.001
		hitmarker.modulate.a = hm_a
		var pop := 1.0 + pow(hm_a, 2.0) * 0.42
		hitmarker.scale = Vector2(pop, pop)

	# BO2 Kill Score Popup (+100 / +150 HEADSHOT)
	if score_popup_timer > 0.0:
		score_popup_timer = maxf(0.0, score_popup_timer - delta)
	if score_popup_label != null:
		score_popup_label.modulate.a = clampf(score_popup_timer / 0.35, 0.0, 1.0)

	if stuck_timer > 0.0:
		stuck_timer = 0.0 if player_dead or killcam_active else maxf(0.0, stuck_timer - delta)
		var since := STUCK_TIME - stuck_timer
		stuck_label.scale = Vector2.ONE * (1.0 + 0.9 * pow(clampf(1.0 - since / 0.16, 0.0, 1.0), 2.0))
		stuck_label.modulate = Color("ff3a26") if fmod(since, 0.3) < 0.18 else Color("ffd34a")
		stuck_label.modulate.a = clampf(stuck_timer / 0.3, 0.0, 1.0)
	stuck_label.visible = stuck_timer > 0.0

	# Hit direction arcs. They stay at full strength for most of their time.
	damage_dir_timer = maxf(0.0, damage_dir_timer - delta)
	for d_entry: Dictionary in damage_arrows:
		var dt_rem := maxf(0.0, float(d_entry["timer"]) - delta)
		d_entry["timer"] = dt_rem
		var dp: Control = d_entry["pivot"]
		var dtex: TextureRect = d_entry["tex"]
		if dt_rem > 0.0:
			var to_src := (d_entry["source"] as Vector3) - actor.position
			to_src.y = 0.0
			if to_src.length_squared() > 0.01:
				var local_src := actor.global_basis.inverse() * to_src.normalized()
				dp.rotation = atan2(local_src.x, -local_src.z)
			var frac := clampf(dt_rem / maxf(0.1, float(d_entry["max_t"])), 0.0, 1.0)
			dtex.visible = true
			dtex.modulate.a = clampf(frac * 2.4, 0.0, 1.0)
			var sc := 1.0 + pow(clampf((frac - 0.86) / 0.14, 0.0, 1.0), 2.0) * 0.3
			dtex.scale = Vector2(sc, sc)
		else:
			dtex.visible = false
			dtex.modulate.a = 0.0

	# Authentic MW2 Directional Blood Splatter Burst on hit side
	if blood_dir_timer > 0.0:
		blood_dir_timer = maxf(0.0, blood_dir_timer - delta)
		if blood_dir_pivot != null and blood_dir_tex != null:
			var b_src := blood_dir_source - actor.position
			b_src.y = 0.0
			if b_src.length_squared() > 0.01:
				var l_bsrc := actor.global_basis.inverse() * b_src.normalized()
				blood_dir_pivot.rotation = atan2(l_bsrc.x, -l_bsrc.z)
			blood_dir_tex.visible = true
			blood_dir_tex.modulate.a = clampf((blood_dir_timer / 0.85) * 0.82, 0.0, 0.85)
	elif blood_dir_tex != null:
		blood_dir_tex.visible = false
		blood_dir_tex.modulate.a = 0.0

	# Authentic BO2 Low-Health Blood Overlay + Heartbeat & Recovery Exhale
	if hurt_overlay != null:
		var low_hp := clampf(float(MAX_HEALTH - player_hp) / 115.0, 0.0, 0.80)
		if player_veryhurt:
			low_hp *= 0.85 + 0.15 * sin(float(Time.get_ticks_msec()) * 0.010)
		var target_alpha := clampf(maxf(low_hp, player_hurt_timer * 1.15), 0.0, 0.88)
		hurt_overlay.modulate.a = move_toward(hurt_overlay.modulate.a, target_alpha, delta * (8.0 if target_alpha > hurt_overlay.modulate.a else 1.2))
	if player_veryhurt and not player_dead and not killcam_active:
		was_veryhurt = true
		heartbeat_timer -= delta
		if heartbeat_timer <= 0.0:
			heartbeat_timer = 0.72
			_play_sfx_group("plr_heartbeat", -12.5, 0.96, 1.04)
	elif was_veryhurt and not player_dead and not killcam_active:
		was_veryhurt = false
		heartbeat_timer = 0.0
		_play_sfx_group("plr_pain_out", -13.0, 0.96, 1.04)

	# Killfeed fadeout
	killfeed.update(delta)


func _are_enemies(team_a: int, team_b: int) -> bool:
	if game_mode in Party.SOLO:
		return true
	return team_a != team_b


func _setup_domination_flags() -> void:
	dom_flags.clear()
	for fi in DOM_FLAG_DEFS.size():
		var fdef: Dictionary = DOM_FLAG_DEFS[fi]
		var flabel: String = str(fdef["label"])
		var fpos: Vector3 = fdef["pos"]
		var root_n := Node3D.new()
		root_n.name = "DomFlag_%s" % flabel
		add_child(root_n)
		root_n.global_position = fpos

		var models: Array[Node3D] = []
		for packed in FLAG_MODELS:
			var model := packed.instantiate() as Node3D
			root_n.add_child(model)
			model.scale = Vector3.ONE * 0.0254
			model.rotation_degrees.y = float(fdef.yaw)
			model.visible = models.is_empty()
			models.append(model)
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = float(fdef.radius) - 0.09
		ring_mesh.outer_radius = float(fdef.radius) + 0.03
		ring_mesh.rings = 48
		ring_mesh.ring_segments = 8
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.albedo_color = Color(0.92, 0.94, 0.98, 0.55)
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.material_override = rmat
		ring.position = Vector3(0.0, 0.08, 0.0)
		root_n.add_child(ring)

		var badge: PanelContainer = null
		var badge_lbl: Label = null
		if dom_hud_root != null:
			badge = PanelContainer.new()
			badge.size = Vector2(36, 36)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.add_theme_stylebox_override("panel", _make_hud_panel(Color(0.08, 0.10, 0.14, 0.82), Color(0.92, 0.94, 0.98, 0.95), 2, 2))
			dom_hud_root.add_child(badge)
			badge_lbl = _make_label(badge, flabel, 16)
			badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

		dom_flags.append({
			"idx": fi,
			"label": flabel,
			"pos": fpos,
			"node": root_n,
			"models": models,
			"radius": fdef.radius,
			"ring_mat": rmat,
			"badge": badge,
			"badge_lbl": badge_lbl,
			"owner": 0,
			"progress": 0.0,
			"cap_team": 0,
			"contested": false,
		})
		if bot_vm != null and mode_ent_id >= 0:
			bot_vm.execute("bo2_modes", "register_dom_flag", [fi, fpos], mode_ent_id)
	if bot_vm != null and mode_ent_id >= 0:
		bot_vm.tick(0.0)


func _update_domination(delta: float) -> void:
	if bot_vm == null or mode_ent_id < 0 or dom_flags.is_empty():
		return
	var player_on_flag := -1
	var vp_size := get_viewport().get_visible_rect().size
	for fi in dom_flags.size():
		var df: Dictionary = dom_flags[fi]
		var fpos: Vector3 = df["pos"]
		var allies_cnt := 0
		var axis_cnt := 0
		if not player_dead and not killcam_active:
			var pd := Vector2(actor.position.x - fpos.x, actor.position.z - fpos.z).length()
			if pd <= float(df.radius) and absf(actor.position.y - fpos.y) < 2.2:
				allies_cnt += 1
				player_on_flag = fi
		if bots_enabled:
			for b in bots:
				if not b.alive:
					continue
				var bd := Vector2(b.body.position.x - fpos.x, b.body.position.z - fpos.z).length()
				if bd <= float(df.radius) and absf(b.body.position.y - fpos.y) < 2.2:
					if b.team == 1:
						allies_cnt += 1
					elif b.team == 2:
						axis_cnt += 1
		var ow:=0
		var pr:=0.0
		var ct:=0
		var co:=false
		var fev:=""
		if online:
			if online.flags.size()!=3: continue
			var state: Array=online.flags[fi]
			ow=online.relative(int(state[0]))
			pr=float(state[1])/5000.0
			ct=online.relative(int(state[2]))
			co=state[3]
			if online.is_bot_host() and [ow,pr,ct,co] != df.get("told",[]):
				df["told"] = [ow,pr,ct,co]
				bot_vm.execute("bo2_modes", "set_dom_flag", [fi, ow, pr, ct, int(co)], mode_ent_id)
				bot_vm.tick(0.0)
		else:
			bot_vm.execute("bo2_modes", "update_dom_flag", [fi, allies_cnt, axis_cnt, delta], mode_ent_id)
			bot_vm.tick(0.0)
			ow = int(bot_vm.get_field(mode_ent_id, "f_owner"))
			pr = float(bot_vm.get_field(mode_ent_id, "f_progress"))
			ct = int(bot_vm.get_field(mode_ent_id, "f_cap_team"))
			co = int(bot_vm.get_field(mode_ent_id, "f_contested")) != 0
			fev = str(bot_vm.get_field(mode_ent_id, "flag_event"))
		df["owner"] = ow
		df["progress"] = pr
		df["cap_team"] = ct
		df["contested"] = co

		if fev == "captured":
			var fteam: int = int(bot_vm.get_field(mode_ent_id, "flag_event_team"))
			var flbl: String = str(df["label"])
			for b in bots:
				if b.alive and b.team == fteam and b.body.position.distance_to(fpos) <= float(df.radius):
					b.caps += 1
					b.points += 200
			if fteam == 1:
				if player_on_flag == fi:
					player_caps += 1
					player_score += 200
					tally.player("capture")
					if score_popup_label != null:
						score_popup_label.text = "+200  CAPTURED %s" % flbl
						score_popup_timer = 1.8
				_push_killfeed("ALLIES captured Flag %s!" % flbl, Color(0.38, 0.78, 1.0))
			else:
				_push_killfeed("AXIS captured Flag %s!" % flbl, Color(1.0, 0.40, 0.36))

		var col := Color(0.92, 0.94, 0.98) if ow == 0 else (Color(0.24, 0.66, 1.0) if ow == 1 else Color(0.96, 0.24, 0.22))
		var rmat: StandardMaterial3D = df["ring_mat"]
		for index in df.models.size():
			df.models[index].visible = index == ow
		if rmat != null:
			rmat.albedo_color = Color(col.r, col.g, col.b, 0.65 if pr > 0.01 else 0.45)

		# Project floating 2D HUD [A]/[B]/[C] marker
		var badge: PanelContainer = df["badge"]
		if badge != null and cam != null:
			var world_pt := fpos + Vector3.UP * 3.45
			var is_behind := cam.is_position_behind(world_pt)
			if not is_behind:
				var sp := cam.unproject_position(world_pt)
				badge.visible = sp.x >= 0 and sp.x <= vp_size.x and sp.y >= 0 and sp.y <= vp_size.y
				badge.position = sp - Vector2(18, 18)
				var bcol := col
				if co:
					bcol = Color(1.0, 0.80, 0.20)
				badge.add_theme_stylebox_override("panel", _make_hud_panel(Color(0.06, 0.08, 0.12, 0.82), bcol, 2, 2))
			else:
				badge.visible = false

	if not online:
		# BO2 5-second Domination score tick
		bot_vm.execute("bo2_modes", "tick_dom_scoring", [delta], mode_ent_id)
		bot_vm.tick(0.0)
		allies_score = int(bot_vm.get_field(mode_ent_id, "allies_score"))
		axis_score = int(bot_vm.get_field(mode_ent_id, "axis_score"))
		var mw := str(bot_vm.get_field(mode_ent_id, "match_winner"))
		if not mw.is_empty() and match_winner.is_empty():
			match_winner = mw
			if score_popup_label != null:
				score_popup_label.text = ("VICTORY!  DOM %d - %d" % [allies_score, axis_score]) if mw == "allies" else ("DEFEAT  —  DOM %d - %d" % [allies_score, axis_score])
				score_popup_timer = 6.0

	# Drive BO2 center-top Capture Progress Bar when player stands on an uncapped/contested flag
	if dom_cap_box != null:
		if player_on_flag >= 0:
			var df_p: Dictionary = dom_flags[player_on_flag]
			var show_bar := bool(df_p["contested"]) or int(df_p["owner"]) != 1
			dom_cap_box.visible = show_bar
			if show_bar:
				var flbl_p: String = str(df_p["label"])
				if bool(df_p["contested"]):
					dom_cap_label.text = "FLAG %s  —  CONTESTED" % flbl_p
					dom_cap_bar.color = Color(1.0, 0.78, 0.20, 0.98)
				else:
					dom_cap_label.text = "CAPTURING %s  •  %d%%" % [flbl_p, int(round(float(df_p["progress"]) * 100.0))]
					dom_cap_bar.color = Color(0.28, 0.72, 1.0, 0.98)
				dom_cap_bar.size.x = maxf(4.0, 260.0 * clampf(float(df_p["progress"]), 0.0, 1.0))
		else:
			dom_cap_box.visible = false


func _setup_bots() -> void:
	if not ResourceLoader.exists(BOT_SCENE_PATH):
		return
	if ClassDB.class_exists("T6Runtime"):
		bot_vm = ClassDB.instantiate("T6Runtime")
	else:
		bot_vm = preload("res://sunset/t6_fallback.gd").new()
	bot_vm.load_directory("res://gsc/sunset")
	if not bot_vm.compile_all() or not bot_vm.link_all():
		push_error("BO2 bot GSC failed: " + str(bot_vm.report().diagnostics))
		bot_vm = null
		return
	bot_host = EntityHost.new(bot_vm)
	mode_ent_id = bot_host.register(self)
	bot_vm.execute("bo2_modes", "init_mode", ["ffa" if game_mode in Party.MODES else game_mode, score_limit], mode_ent_id)
	bot_vm.tick(0.0)
	var packed := load(BOT_SCENE_PATH) as PackedScene
	if packed == null:
		return
	const BO2_BOT_NAMES := ["Mason", "Woods", "Hudson", "Harper", "Salazar", "Section", "Menendez", "Farid", "Hendricks", "Crosby", "Anderson", "Weaver", "Bowman", "Lynch", "Briggs", "Reyes", "Foster"]
	var roster := online.teams() if online else LoadoutConfig.bot_teams()
	for i in roster.size():
		var bot := BotActor.new()
		bot.slot = i
		bot.bot_name = BO2_BOT_NAMES[i % BO2_BOT_NAMES.size()]
		if online:
			bot.bot_name=online.names[online.peers[i]]
		bot.team = roster[i]
		bot.body = CharacterBody3D.new()
		bot.body.name = "BO2Bot_%d" % i
		bot.body.collision_layer = ENEMY_MASK
		bot.body.collision_mask = 1 | 2 | ENEMY_MASK
		bot.body.floor_snap_length = 0.28
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.255
		cap.height = 1.72
		col.shape = cap
		col.position.y = 0.86
		bot.body.add_child(col)
		var visual := packed.instantiate()
		visual.rotation_degrees.y = 90.0
		bot.body.add_child(visual)
		bot.visual = visual
		bot.anim = visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
		bot.skel = visual.find_child("Skeleton3D", true, false) as Skeleton3D
		_sanitize_zero_scales(visual, bot.anim)
		if bot.anim != null:
			_configure_body_loops(bot.anim)
			bot.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			bot.torso_anim = _create_torso_anim(visual, bot.anim)
			bot.anim.mixer_applied.connect(func():
				if bot.alive:
					_apply_torso_overlay(bot.torso_anim, bot.torso_clip, bot.torso_time)
					if online: _apply_aim_pitch(bot.skel,bot.body,bot.aim_pitch))
			if bot.anim.has_animation("stand_alert"):
				bot.anim.play("stand_alert")
		# Blue friendly nametag over Allied teammates in TDM & Domination
		if bot.team == 1 or infection:
			var nt := preload("res://sunset/name_tag.gd").new()
			nt.text = "▼ " + bot.bot_name
			nt.position = Vector3(0.0, 2.08, 0.0)
			nt.behind_walls = infection == null
			bot.body.add_child(nt)
			bot.nametag = nt
		bot.sound = AudioStreamPlayer3D.new()
		if sounds.has("wpn_an94_fire_npc"):
			bot.sound.stream = sounds["wpn_an94_fire_npc"]
		bot.sound.unit_size = 10.0
		bot.sound.max_distance = 65.0
		bot.sound.volume_db = -3.0
		bot.sound.position.y = 1.45
		bot.body.add_child(bot.sound)
		bot.muzzle = OmniLight3D.new()
		bot.muzzle.position = Vector3(0.18, 1.38, -0.55)
		bot.muzzle.light_color = Color(1.0, 0.78, 0.42)
		bot.muzzle.light_energy = 0.0
		bot.muzzle.omni_range = 4.0
		bot.body.add_child(bot.muzzle)
		bot.agent = NavigationAgent3D.new()
		bot.agent.path_desired_distance = 0.55
		bot.agent.target_desired_distance = 0.65
		bot.agent.path_postprocessing = NavigationPathQueryParameters3D.PATH_POSTPROCESSING_CORRIDORFUNNEL
		bot.agent.radius = 0.36
		bot.body.add_child(bot.agent)
		add_child(bot.body)
		bot.body.position = BOT_SPAWNS[i % BOT_SPAWNS.size()]
		bot.prev_pos = bot.body.position
		bot.body.visible = bots_enabled and not online
		bot.body.collision_layer = ENEMY_MASK if bots_enabled and not online else 0
		bot.id = bot_host.register(bot.body)
		bots.append(bot)
		if Party.classes(game_mode) and (not online or online.is_bot_slot(i)):
			_give_class(bot, online.peers[i] if online else i)
			_arm_bot(bot)
	_set_bot_difficulty(bot_rank)


func _verify_team_starts() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		team_spawns.verify(space)
		for flag in dom_flags:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(flag.pos + Vector3.UP, flag.pos + Vector3.DOWN * 2.0, 1))
			if not hit.is_empty():
				flag.pos = hit.position
				flag.node.global_position = flag.pos
				if bot_vm != null:
					bot_vm.execute("bo2_modes", "register_dom_flag", [flag.idx, flag.pos], mode_ent_id)
					bot_vm.tick(0.0)
		_place_starting_teams()


func _place_starting_teams() -> void:
	for team in [1, 2]:
		var members := ([null] if team == 1 else []) + bots.filter(func(b): return b.team == team)
		var spots: Array = team_spawns.grid(team, members.size())
		spots.shuffle()
		for i in mini(members.size(), spots.size()): _put_at_start(members[i], spots[i])


func _put_at_start(member: BotActor, point: Dictionary) -> void:
	var body: Node3D = member.body if member else actor
	body.position = point.pos
	body.rotation.y = point.yaw
	body.reset_physics_interpolation()
	if member: member.prev_pos = point.pos
	else: spawn = actor.transform


func _update_spawn_control(delta: float) -> void:
	if team_spawns == null or not bots_enabled:
		return
	var positions := [[], [], []]
	var sizes := [0, 1, 0]
	if not player_dead and not killcam_active:
		positions[1].append(actor.position)
	for b in bots:
		sizes[b.team] += 1
		if b.alive:
			positions[b.team].append(b.body.position)
	if team_spawns.update_control(positions, sizes, dom_flags, delta):
		for b in bots:
			b.objective_delay = 0.0
			b.lane_flag = -1


func _pick_respawn(last_idx: int, bot: BotActor) -> Dictionary:
	if team_spawns == null:
		return _pick_ffa_spawn(last_idx, bot)
	_update_spawn_control(0.0)
	var team := 1 if bot == null else bot.team
	var friends: Array[Node3D] = []
	var enemies: Array[Node3D] = []
	if bot != null and not player_dead and not killcam_active:
		(friends if team == 1 else enemies).append(actor)
	for other in bots:
		if bots_enabled and other != bot and other.alive:
			(friends if other.team == team else enemies).append(other.body)
	return team_spawns.choose(team, last_idx, actor if bot == null else bot.body,
		friends, enemies, grenades, -match_time_left, dom_flags)


func _init_ffa_spawns() -> void:
	ffa_spawns.clear()
	for entry in NUKETOWN_FFA_RAW_SPAWNS:
		var c: Vector3 = entry[0]
		var cod_yaw: float = float(entry[1])
		var godot_yaw := deg_to_rad(cod_yaw - 90.0)
		# Exact CoD inches -> Godot meters (1 in = 0.0254 m); drop from CoD spawn z (~36 in above floor)
		var est_y := 2.02 if c.z > 50.0 else -1.52
		var pos := Vector3(c.x * 0.0254, est_y, -c.y * 0.0254)
		# Nudge the 4 perimeter spawns that clip BO1-vs-BO2 backyard/street props slightly inward along facing dir
		var fwd := Vector3(-sin(godot_yaw), 0.0, -cos(godot_yaw))
		if absf(pos.x) > 49.0 or (pos.x < -34.0 and pos.x > -37.0 and absf(pos.z) < 1.5) or (pos.x > 6.5 and pos.z > 13.0):
			pos += fwd * 1.15
		ffa_spawns.append({"idx":ffa_spawns.size(), "pos":pos, "yaw":godot_yaw, "valid":true})
	_place_ffa_starts()
	call_deferred("_verify_ffa_spawn_floors")


func _place_ffa_starts() -> void:
	# Only count participants already placed, never placeholder scene positions.
	ffa_recent.clear()
	var occupied: Array[Vector3] = []
	for member in [null] + bots:
		var point := _choose_ffa(-1, occupied, true)
		if point.is_empty():
			return
		var body: Node3D = actor if member == null else member.body
		body.position = point.pos
		body.rotation.y = point.yaw
		occupied.append(point.pos)
		if member == null:
			player_last_spawn = point.idx
			spawn = actor.transform
		else:
			member.last_spawn = point.idx
			member.prev_pos = point.pos


func _verify_ffa_spawn_floors() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.31
	cap.height = 1.77
	for i in ffa_spawns.size():
		ffa_spawns[i].valid = false
		var pos: Vector3 = ffa_spawns[i]["pos"]
		var yaw: float = float(ffa_spawns[i]["yaw"])
		var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
		for step in 5:
			var test_pos := pos + fwd * (float(step) * 0.55)
			var rq := PhysicsRayQueryParameters3D.create(test_pos + Vector3.UP * 1.4, test_pos + Vector3.DOWN * 3.0, 1)
			var hit := space.intersect_ray(rq)
			if hit.is_empty():
				continue
			var floor_pos := Vector3(test_pos.x, float(hit.position.y) + 0.04, test_pos.z)
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = cap
			sq.collision_mask = 1
			sq.transform = Transform3D(Basis.IDENTITY, floor_pos + Vector3.UP * 0.92)
			if space.intersect_shape(sq, 1).is_empty():
				ffa_spawns[i]["pos"] = floor_pos
				ffa_spawns[i].valid = true
				break
	# Reuse the initial positions unless a floor query rejected a spot.
	var retry := false
	for member in [null] + bots:
		var idx: int = player_last_spawn if member == null else member.last_spawn
		if idx < 0 or not ffa_spawns[idx].valid:
			retry = true
			break
	if retry:
		_place_ffa_starts()
	else:
		actor.position = ffa_spawns[player_last_spawn].pos
		spawn = actor.transform
		for bot in bots:
			bot.body.position = ffa_spawns[bot.last_spawn].pos


func _record_spawn_death(pos: Vector3, team: int) -> void:
	if team_spawns != null:
		team_spawns.record_death(team, pos, -match_time_left)
		return
	ffa_deaths.push_front({"pos":pos, "time":-match_time_left})
	if ffa_deaths.size() > 7:
		ffa_deaths.pop_back()


func _pick_ffa_spawn(last_idx: int, exclude_bot: BotActor) -> Dictionary:
	var enemies: Array[Vector3] = []
	if exclude_bot != null and not player_dead and not killcam_active:
		enemies.append(actor.position)
	for b in bots:
		if b != exclude_bot and b.alive and bots_enabled:
			enemies.append(b.body.position)
	return _choose_ffa(last_idx, enemies, false)


# Score the full set synchronously. The runtime may yield after 256 instructions,
# so reading a script result after a single tick could reuse another bot's pick.
func _choose_ffa(last: int, enemies: Array[Vector3], opening: bool) -> Dictionary:
	var now := -match_time_left
	var space := get_world_3d().direct_space_state
	var candidates: Array[Dictionary] = []
	var best_gap := 0.0
	for point in ffa_spawns:
		if not point.valid:
			continue
		var pos: Vector3 = point.pos
		var gap := 100.0
		var score := randf_range(0.0,1.0)
		# BO2 getspawnpoint_dm distance terms, in meters, plus Nuketown influences.
		for enemy in enemies:
			var d := Vector2(pos.x-enemy.x,pos.z-enemy.z).length()
			gap = minf(gap,d)
			score -= 60.0 * absf(d-40.64) / (40.64 * enemies.size())
			score -= 120.0 * maxf(0,1.0-d/30.48)
			score -= 150.0 * maxf(0,1.0-d/40.64)
		for g in grenades:
			if is_instance_valid(g.node) and pos.distance_to(g.node.global_position) < 6.35:
				gap = 0.0
				score -= 100000.0
		best_gap = maxf(best_gap,gap)
		candidates.append({"point":point,"gap":gap,"score":score})
	var best := -INF
	var chosen := {}
	# On a crowded map fall back to the most separated usable position.
	var minimum := minf(14.0, best_gap)
	for item in candidates:
		if item.gap < minimum:
			continue
		var point: Dictionary = item.point
		var pos: Vector3 = point.pos
		var score: float = item.score + item.gap * (42.0 if opening else 10.0)
		if point.idx == last:
			score -= 850.0
		for recent in ffa_recent:
			var age: float = now - recent.time
			if age < 7.0 and pos.distance_to(recent.pos) < 25.4:
				score -= 400.0 * (1.0 - age/7.0)
			if age < 3.0 and point.idx == recent.idx:
				score -= 1400.0
		for death in ffa_deaths:
			if now - death.time < 8.0:
				score -= 100.0 * pow(maxf(0.0,1.0-pos.distance_to(death.pos)/33.02),2)
		var eye := Vector3.UP * 1.27
		for enemy in enemies:
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(pos+eye,enemy+eye,1)).is_empty():
				score -= 3000.0 if not opening else 450.0
		if score > best:
			best = score
			chosen = point
	if not chosen.is_empty():
		ffa_recent.push_front({"idx":chosen.idx, "pos":chosen.pos, "time":now})
		if ffa_recent.size() > 12:
			ffa_recent.pop_back()
	return chosen


func _set_bot_difficulty(rank: int) -> void:
	bot_rank = clampi(rank, 0, DIFFICULTIES.size() - 1)
	if bot_vm == null:
		return
	for bot in bots:
		bot_vm.execute("bo2_bots", "setup", [bot.slot, bot_rank], bot.id)
	bot_vm.tick(0.0)
	for bot in bots:
		var s = bot_vm.get_field(bot.id, "sight")
		var sp = bot_vm.get_field(bot.id, "speed")
		var ys = bot_vm.get_field(bot.id, "yaw_speed")
		var hd = bot_vm.get_field(bot.id, "help_dist")
		var sd = bot_vm.get_field(bot.id, "spread_deg")
		if s != null:
			bot.sight = float(s)
		if sp != null:
			bot.speed = float(sp)
		if ys != null:
			bot.yaw_speed = float(ys)
		if hd != null:
			bot.help_dist = float(hd)
		if sd != null:
			bot.spread_deg = float(sd)


func _damage_bot(bot: BotActor, dmg: int, headshot := false, killer_bot: BotActor = null, hit_dir := Vector3.ZERO, hit_force := 4.2, attacker_pos := Vector3.ZERO, bullet := false, projectile := "") -> void:
	if online:
		if killer_bot:
			online.bot_damage(killer_bot.slot,bot.slot,dmg,headshot,projectile=="melee",projectile)
		elif projectile == "throwingknife":
			online.damage(bot.slot,dmg,headshot,Party.THROW)
		else:
			online.damage(bot.slot,dmg,headshot,(-1 if player_melee_active else 0) if bullet else 1,projectile)
		return
	if not bot.alive or not match_winner.is_empty():
		return
	if game_mode == "chamber" and bullet: dmg = MAX_HEALTH
	var gun := str(slot_defs[active_weapon].key) if bullet and not player_melee_active else projectile
	tally.hit(bot, killer_bot == null)
	bot.hp -= dmg
	if killer_bot == null: perks.hit_by_player(bot, dmg, gun)
	bot.regen_delay = HEALTH_REGEN_DELAY
	bot.regen_tick = 0.0
	# Instant 360-degree BO2 bot reaction when shot from flank/behind
	var src_pos := attacker_pos if attacker_pos != Vector3.ZERO else (killer_bot.body.position if killer_bot != null else actor.position)
	bot.alert_pos = src_pos
	bot.alert_timer = 3.6
	if float(bot.hp) / float(MAX_HEALTH) <= HEALTH_OVERLAY_CUTOFF:
		bot.veryhurt = true
	if killer_bot == null:
		var is_kill := bot.hp <= 0
		hitmarker_max_t = 0.24 if is_kill else 0.16
		hitmarker_timer = hitmarker_max_t
		if hitmarker != null:
			if is_kill:
				hitmarker.modulate = Color(1.0, 0.14, 0.12, 1.0)
			elif headshot:
				hitmarker.modulate = Color(1.0, 0.72, 0.18, 1.0)
			else:
				hitmarker.modulate = Color(1.0, 1.0, 1.0, 1.0)
		# Authentic CoD hitmarker tick + flesh thud + headshot metallic crunch (balanced volume)
		_play_sound("cod_hitmarker", -9.5 if is_kill else -11.0, 1.06 if is_kill else randf_range(0.97, 1.03))
		_play_sound("cod_flesh_impact" if (randi() % 2 == 0) else "cod_flesh_impact_2", -14.0, randf_range(0.94, 1.06))
		if headshot:
			_play_sound("cod_headshot" if (randi() % 2 == 0) else "cod_headshot_2", -9.0, randf_range(0.97, 1.04))
	if bot.hp <= 0:
		perks.bot_died(bot, killer_bot == null)
		if killer_bot: perks.bot_scored(killer_bot)
		_save_elimination(killer_bot, bot)
		if game_mode in Party.MODES:
			var source := projectile
			if source.is_empty():
				if killer_bot: source = _bot_weapon(killer_bot)
				elif bullet: source = "melee" if player_melee_active else str(slot_defs[active_weapon].key)
			_party_kill(killer_bot,bot,source)
		bot.deaths += 1
		_detach_bolts(bot)
		bot.alive = false
		bot.body.collision_layer = 0
		bot.respawn_timer = 3.5
		bot.muzzle.light_energy = 0.0
		bot.reload_timer = 0.0
		bot.burst_left = 0
		# Launch momentum-driven ragdoll physics along impact vector!
		var impulse_dir := hit_dir if hit_dir.length_squared() > 0.01 else (bot.body.position - src_pos).normalized()
		impulse_dir.y = 0.0
		if impulse_dir.length_squared() < 0.01:
			impulse_dir = bot.body.global_basis.z
		impulse_dir = impulse_dir.normalized()
		var launch := hit_force * (1.35 if headshot else 1.0)
		bot.ragdoll_active = true
		bot.ragdoll_time = 0.0
		bot.ragdoll_dir = impulse_dir
		bot.ragdoll_vel = impulse_dir * launch + Vector3(0.0, randf_range(1.6, 2.8) * (1.25 if headshot else 1.0), 0.0) + bot.body.velocity * 0.45
		bot.ragdoll_spin = randf_range(-4.5, 4.5) * (1.4 if headshot else 1.0)
		if bot.nametag != null:
			bot.nametag.visible = false
		if _are_enemies(1, bot.team):
			_spawn_scavenger_pack(bot.body.position,bot)
		if drops.enabled():
			drops.from_bot(bot)
			Online.empty_hands(party_equipped.get(bot.slot, {}))
			_arm_bot(bot)
		if bot.skel != null:
			if bot.fall_pose == null:
				bot.fall_pose = preload("res://sunset/fall_pose.gd").new()
				bot.skel.add_child(bot.fall_pose)
			bot.fall_pose.elapsed = 0.0
			bot.fall_pose.headshot = headshot
			bot.fall_pose.seed_value = randf_range(-1.0, 1.0)
			bot.fall_pose.active = true
		if killer_bot == null:
			player_kills += 1
			var by_streak := gun in Party.STREAKS
			if solo_career and gun not in Party.CAUSES and gun != "car":
				solo_career.add(gun,"kills",1)
			tally.killed(bot, gun, headshot, tally.opened.get(bot.slot, -1) == tally.shots, by_streak)
			_on_player_killstreak_progress(headshot, bullet and not player_melee_active, by_streak)
			if game_mode == "ffa" and player_kills >= score_limit:
				match_winner = "you"
			var pts := 150 if headshot else 100
			if game_mode == "chamber": pts = 10
			elif infection: pts = 100
			elif game_mode == "sticks": pts = 5 if projectile == "throwingknife" else 10
			elif game_mode not in Party.MODES: player_score += pts
			if score_popup_label != null:
				score_popup_label.text = "+%d  HEADSHOT" % pts if headshot else "+%d" % pts
				if game_mode == "gun": score_popup_label.text = "DEMOTION" if player_melee_active else "WEAPON ADVANCED"
				elif infection and infection.is_ill(null): score_popup_label.text = "+100   •   INFECTED"
				elif game_mode == "chamber": score_popup_label.text = "+10   •   +1 ROUND"
				elif game_mode == "sticks": score_popup_label.text = "+5   BANKRUPT" if pts == 5 else "+10"
				score_popup_timer = 1.4
			var cause := "gl" if attach.blasting else gun
			if cause.is_empty(): cause = "melee" if bullet else "frag"
			killfeed.kill(_feed_name(null, true), _feed_name(bot), cause, headshot)
			if game_mode == "tdm" and bot_vm != null and mode_ent_id >= 0:
				bot_vm.execute("bo2_modes", "on_kill_scored", [1], mode_ent_id)
				bot_vm.tick(0.0)
				allies_score = int(bot_vm.get_field(mode_ent_id, "allies_score"))
				axis_score = int(bot_vm.get_field(mode_ent_id, "axis_score"))
				var mw := str(bot_vm.get_field(mode_ent_id, "match_winner"))
				if not mw.is_empty() and match_winner.is_empty():
					match_winner = mw
					if score_popup_label != null:
						score_popup_label.text = "VICTORY!  TDM %d - %d" % [allies_score, axis_score]
						score_popup_timer = 6.0
			elif game_mode == "ffa" and player_kills >= score_limit and score_popup_label != null:
				score_popup_label.text = "VICTORY!  FFA %d / %d" % [player_kills, score_limit]
				score_popup_timer = 5.0
		else:
			if game_mode not in Party.MODES: killer_bot.points += 150 if headshot else 100
			killer_bot.kills += 1
			if game_mode == "ffa" and killer_bot.kills >= score_limit:
				match_winner = killer_bot.bot_name
			var kname := killer_bot.bot_name if not killer_bot.bot_name.is_empty() else ("Bot %d" % (killer_bot.slot + 1))
			killfeed.kill(_feed_name(killer_bot), _feed_name(bot), projectile if not projectile.is_empty() else str(REPLAY_WEAPONS[killer_bot.replay_gun].key), headshot)
			if game_mode == "tdm" and bot_vm != null and mode_ent_id >= 0:
				bot_vm.execute("bo2_modes", "on_kill_scored", [killer_bot.team], mode_ent_id)
				bot_vm.tick(0.0)
				allies_score = int(bot_vm.get_field(mode_ent_id, "allies_score"))
				axis_score = int(bot_vm.get_field(mode_ent_id, "axis_score"))
				var mw2 := str(bot_vm.get_field(mode_ent_id, "match_winner"))
				if not mw2.is_empty() and match_winner.is_empty():
					match_winner = mw2
					if score_popup_label != null:
						score_popup_label.text = ("VICTORY!  TDM %d - %d" % [allies_score, axis_score]) if mw2 == "allies" else ("DEFEAT  —  TDM %d - %d" % [allies_score, axis_score])
						score_popup_timer = 6.0
			elif game_mode == "ffa" and killer_bot.kills >= score_limit and score_popup_label != null:
				score_popup_label.text = "DEFEAT  —  %s WINS (%d / %d)" % [kname.to_upper(), score_limit, score_limit]
				score_popup_timer = 5.0
		_record_spawn_death(bot.body.position, bot.team)
		if infection: infection.died(bot,killer_bot,true)
		if bot.anim != null:
			var death_clips: Array[String] = ["death", "pb_death_faceplant", "pb_death_armslegsforward", "pb_death_run_forward_crumple"]
			if headshot:
				death_clips = ["pb_death_headshot_front", "death"]
			elif bot.crouch:
				death_clips = ["pb_crouch_death_clutchchest", "pb_crouch_death_falltohands", "death"]
			var chosen: String = death_clips[randi() % death_clips.size()]
			if not bot.anim.has_animation(chosen):
				chosen = "death"
			if bot.anim.has_animation(chosen):
				bot.current_anim = chosen
				bot.anim.play(chosen, 0.08)
	else:
		bot.flinch_timer = 0.11 if perks.has(bot,"toughness") else 0.22
		if bot.anim != null and bot.anim.has_animation("pt_stand_flinch_forward"):
			bot.current_anim = "pt_stand_flinch_forward"
			bot.anim.play("pt_stand_flinch_forward", 0.05)


func _bot_shot_damage(bot: BotActor, distance: float, zone: String) -> int:
	if game_mode == "chamber": return MAX_HEALTH
	var st := _bot_stats(bot)
	var near_m := float(st.get("max_range_m",25))
	var far_m := float(st.get("min_range_m",45))
	var falloff := clampf((distance-near_m)/maxf(far_m-near_m,0.01),0,1)
	var damage := lerpf(st.get("damage",40),st.get("min_damage",30),falloff)
	# One AI trace represents the spread. Fewer pellets land at range.
	var pellets := lerpf(st.get("pellets",1),1.0,clampf(distance/15.0,0,1))
	return roundi(damage * pellets * float(st.get("loc_"+zone,1.0)) * (1.4 if perks.has(bot,"stopping_power") else 1.0))

# Where a bot's shot goes beside its target, in metres to the right and up. Regular is 1, spread_deg of the difficulty scales it.
# Like a person it is off when it first sees somebody and settles on them, stays behind whoever runs across,
# and a spray wanders instead of every bullet being a new guess.
const BOT_AIM_NEAR := 0.19 # metres, at any distance
const BOT_AIM_FAR := 0.021 # more for every metre
const BOT_AIM_FIRST := 1.9 # times as much at first sight
const BOT_AIM_SETTLE := 1.0 # seconds
const BOT_AIM_LAG := 0.12 # seconds behind a runner

func _bot_aim_error(bot: BotActor, right: Vector3, velocity: Vector3, dist: float) -> Vector2:
	var skill := bot.spread_deg / 3.2
	bot.aim_off = bot.aim_off.lerp(Vector2(randfn(0.0, 1.0), randfn(0.0, 0.7)) * 1.4, 0.45)
	var size := (BOT_AIM_NEAR + BOT_AIM_FAR * dist) * lerpf(BOT_AIM_FIRST, 1.0, clampf(bot.aim_time / (BOT_AIM_SETTLE * maxf(skill, 0.3)), 0.0, 1.0))
	if not bot.ads: size *= 1.15 if perks.has(bot,"steady_aim") else 1.4
	return (bot.aim_off * size - Vector2(velocity.dot(right), velocity.y) * BOT_AIM_LAG * randf_range(0.3, 1.5)) * skill


# Other players lie down too. Their hitbox knows it.
func _bot_height(b: BotActor) -> float:
	return ((b.body.get_child(0) as CollisionShape3D).shape as CapsuleShape3D).height


func _bot_fire_raycast(bot: BotActor, _dmg: int) -> void:
	var start := bot.body.position + Vector3.UP * (1.02 if bot.crouch else 1.45)
	var target_pos := actor.position + Vector3.UP * (eye_height * 0.78)
	var tall := eye_height
	var target_vel := actor.get_real_velocity()
	if bot.target_bot != null and bot.target_bot.alive:
		var tb := bot.target_bot
		tall = _bot_height(tb) - 0.18
		target_pos = tb.body.position + Vector3.UP * minf(0.95 if tb.crouch else 1.25, tall * 0.78)
		target_vel = tb.body.get_real_velocity()
	var to_target := (target_pos - start).normalized()
	var right := to_target.cross(Vector3.UP).normalized()
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	var up := right.cross(to_target).normalized()
	var off := _bot_aim_error(bot, right, target_vel, start.distance_to(target_pos))
	# The sights follow how low somebody lies, or nearly every bullet would pass over them.
	if tall < 0.8: off.y *= 0.3
	var dir := (target_pos + right * off.x + up * off.y - start).normalized()
	var end := start + dir * 65.0
	var skip: Array[RID] = [bot.body.get_rid()]
	skip.append_array(player_clip_rids)
	var gun := _bot_weapon(bot)
	var path := BulletPath.follow(get_world_3d().direct_space_state, start, dir, 65.0, 2 | ENEMY_MASK, 0, skip, BulletPath.power(Progress.weapon_class(gun), _bot_stats(bot).get("fmj", false)))
	var end_pt: Vector3 = path[-1].position if not path.is_empty() else end
	var hit_player_now := path.any(func(m): return m.collider == actor)
	var lethal_headshot := false
	var killed_player_now := false
	# Record before damage callbacks can finalize either a player or a bot kill.
	kc_pending_shots.append({"bot_slot":bot.slot,"start":start,"end":end_pt,
		"hit_player":hit_player_now})
	if online and online.is_bot_host():
		online.send([13, online.peers[bot.slot]])
	if FLIGHT_SCENES.has(gun):
		_spawn_special_projectile(gun,bot,start,dir)
		bot.ammo = 0
		return
	hit_player_now = false
	var first := true
	for met: Dictionary in path:
		if met.kind == "out":
			_spawn_bullet_hole(met.position, met.normal, met.collider)
		elif met.kind == "in":
			if first: _play_bullet_impact_3d(met.position, met.normal, met.collider)
			first = false
		elif met.collider == actor:
			if player_dead or killcam_active or killed_player_now or not _are_enemies(bot.team, 1): continue
			hit_player_now = true
			var p_zone := _classify_hit_zone(player_skel, actor.position, stance == Stance.CROUCH, met.position)
			var shot_damage := maxi(1, roundi(_bot_shot_damage(bot,met.dist,p_zone) * met.force))
			if online and online.is_bot_host():
				online.bot_damage(bot.slot, -1, shot_damage, p_zone == "head")
			else:
				player_hp = maxi(0, player_hp - shot_damage)
				player_hurt_timer = 0.25
				player_regen_delay = HEALTH_REGEN_DELAY
				player_regen_tick = 0.0
				_trigger_damage_indicator(bot.body.position)
				tally.hurt_by_enemy()
				if player_hp <= 0:
					killed_player_now = true
					lethal_headshot = (p_zone == "head")
		else:
			for other in bots:
				if other != bot and other.alive and met.collider == other.body and _are_enemies(bot.team, other.team):
					var b_zone := _classify_hit_zone(other.skel, other.body.position, other.crouch, met.position)
					var b_dmg := maxi(1, roundi(_bot_shot_damage(bot,met.dist,b_zone) * met.force))
					if online and online.is_bot_host():
						online.bot_damage(bot.slot, other.slot, b_dmg, b_zone == "head")
					else:
						_damage_bot(other, b_dmg, b_zone == "head", bot)
					break
	# BO2 Supersonic Bullet Crack / Whizby whenever an enemy bullet passes close to your head!
	if not hit_player_now:
		_check_bullet_whizby(start, end_pt)
	if killed_player_now:
		_start_player_death(bot, LoadoutConfig.get_weapon_def(_bot_weapon(bot)).name, lethal_headshot)
	# Brief visible bullet tracer from bot muzzle using shared mesh/material (zero stutter)
	var mid := start.lerp(end_pt, 0.5)
	var length := start.distance_to(end_pt)
	if length > 0.4 and shared_tracer_mesh != null:
		var beam := MeshInstance3D.new()
		beam.mesh = shared_tracer_mesh
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
		beam.global_position = mid
		beam.look_at(end_pt, Vector3.UP)
		beam.scale = Vector3(1.0, 1.0, minf(length, 28.0))
		tracers.append({"node": beam, "ttl": 0.055})


func _init_equipment() -> void:
	var selection := [LoadoutConfig.lethal_equip, LoadoutConfig.tactical_equip]
	if equipped_gear == selection:
		lethal_ammo = int(LoadoutConfig.get_lethal_def().get("count",1))
		tactical_ammo = int(LoadoutConfig.get_tactical_def().get("count",2))
		return
	equipped_gear = selection
	for k in equip_vm_nodes.keys():
		if is_instance_valid(equip_vm_nodes[k]):
			(equip_vm_nodes[k] as Node).queue_free()
	equip_vm_nodes.clear()
	equip_vm_anims.clear()
	equip_wm_scenes.clear()
	var defs := {"lethal": LoadoutConfig.get_lethal_def(), "tactical": LoadoutConfig.get_tactical_def()}
	for slot_k in defs.keys():
		var edef: Dictionary = defs[slot_k]
		var wm_p: String = str(edef.get("wm_glb", ""))
		var made := _make_equip_vm(edef)
		if made:
			equip_vm_nodes[slot_k] = made
			var made_anim := made.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if made_anim: equip_vm_anims[slot_k] = made_anim
		if not wm_p.is_empty() and ResourceLoader.exists(wm_p):
			equip_wm_scenes[slot_k] = load(wm_p) as PackedScene
	lethal_ammo = int(defs["lethal"].get("count", 1))
	tactical_ammo = int(defs["tactical"].get("count", 2))


# Equipment in first person hands, hidden under the camera.
func _make_equip_vm(edef: Dictionary) -> Node3D:
	var vm_p := str(edef.get("vm_glb", ""))
	var wm_p := str(edef.get("wm_glb", ""))
	if vm_p.is_empty() or not ResourceLoader.exists(vm_p): return null
	var inst := (load(vm_p) as PackedScene).instantiate() as Node3D
	inst.rotation = Vector3(0.0, PI * 0.5, 0.0)
	inst.visible = false
	cam.add_child(inst)
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_sanitize_zero_scales(inst, ap)
	var ekey_init := str(edef.get("key", ""))
	var eskel := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	# Hide the left arm completely in 1P on right-handed thrown grenades/tacticals so it never twists in view
	# (Note: Throwing Knife throws with the LEFT hand in MW3, so keep j_shoulder_le visible for it!)
	if ekey_init in ["frag", "semtex", "flash", "concussion", "smoke", "emp"] and eskel != null:
		_hide_viewmodel_arm(eskel, ap, &"j_shoulder_le")
	elif ekey_init == "throwingknife" and eskel != null:
		# Hide the static knife mesh bound to stationary tag_weapon (-2.25m behind camera)
		# and attach throwingknife_world.glb directly to j_wrist_le so the left hand holds & throws it!
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi != null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
				var mat := mi.mesh.surface_get_material(0)
				if mat != null and "viewarm" not in mat.resource_name.to_lower():
					mi.visible = false
					mi.set_meta("skip_equip_vis", true)
		var wl_idx := eskel.find_bone("j_wrist_le")
		if wl_idx >= 0 and not wm_p.is_empty() and ResourceLoader.exists(wm_p):
			var ba := BoneAttachment3D.new()
			ba.name = "ThrowingKnifeHandAttach"
			ba.bone_name = "j_wrist_le"
			eskel.add_child(ba)
			var tk_ps := load(wm_p) as PackedScene
			if tk_ps != null:
				var tk_inst := tk_ps.instantiate() as Node3D
				if tk_inst != null:
					tk_inst.position = Vector3(0.06, -0.02, 0.02)
					tk_inst.rotation_degrees = Vector3(0.0, 0.0, -90.0)
					ba.add_child(tk_inst)
	elif ekey_init == "c4" and eskel != null and ap != null:
		# Align C4 clicker (tag_clip2 / j_button) cleanly inside the right hand on every frame of detonate
		var c2_idx := eskel.find_bone("tag_clip2")
		var jb_idx := eskel.find_bone("j_button")
		var th_idx := eskel.find_bone("j_thumb_ri_2")
		var c4_pack_meshes: Array[MeshInstance3D] = []
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi != null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
				var mat := mi.mesh.surface_get_material(0)
				if mat != null and "weapon_c4" in mat.resource_name.to_lower():
					c4_pack_meshes.append(mi)
		if c2_idx >= 0 and jb_idx >= 0 and th_idx >= 0:
			var align_c4 := func() -> void:
				if not is_instance_valid(eskel) or not is_instance_valid(ap):
					return
				var is_det := (ap.current_animation == "detonate")
				for pm in c4_pack_meshes:
					if is_instance_valid(pm):
						pm.visible = not is_det
				if is_det:
					var gp_c2 := eskel.get_bone_global_pose(c2_idx)
					var gp_jb := eskel.get_bone_global_pose(jb_idx)
					var gp_th := eskel.get_bone_global_pose(th_idx)
					var target_jb := gp_th.origin + Vector3(0.012, -0.012, 0.004)
					var delta_sk := target_jb - gp_jb.origin
					var p_idx := eskel.get_bone_parent(c2_idx)
					var parent_gp := eskel.get_bone_global_pose(p_idx) if p_idx >= 0 else Transform3D.IDENTITY
					var new_local := parent_gp.affine_inverse() * Transform3D(gp_c2.basis, gp_c2.origin + delta_sk)
					eskel.set_bone_pose_position(c2_idx, new_local.origin)
			ap.mixer_applied.connect(align_c4)
	return inst


func _has_planted_c4() -> bool:
	for eq in active_equipment:
		if str(eq.get("key", "")) == "c4":
			return true
	return false


func _detonate_all_c4() -> bool:
	var any_c4 := false
	for i in range(active_equipment.size() - 1, -1, -1):
		var eq: Dictionary = active_equipment[i]
		if str(eq.get("key", "")) == "c4":
			any_c4 = true
			_play_sound("mw3_equip_c4_click", -3.0, 1.0)
			_explode_equipment(eq, 210.0, 45.0, 7.2, "C4")
			if is_instance_valid(eq["node"]):
				(eq["node"] as Node).queue_free()
			active_equipment.remove_at(i)
	return any_c4


func _start_equip_use(slot_k: String) -> void:
	if game_mode in ["gun","chamber"] or (infection and infection.has_knife(null)) or (game_mode == "sticks" and slot_k == "tactical"): return
	if pause_open or prematch_active or player_dead or killcam_active or not equip_active_slot.is_empty():
		return
	var edef := LoadoutConfig.get_lethal_def() if slot_k == "lethal" else LoadoutConfig.get_tactical_def()
	var ekey := str(edef["key"])
	# Press [G] with C4 planted: put gun away -> play MW3 C4 clicker "detonate" animation -> pull gun back out!
	if slot_k == "lethal" and ekey == "c4" and _has_planted_c4():
		if reloading:
			_cancel_reload()
		swapping = false
		swap_phase = ""
		burst_pending = 0
		ads_toggled = false
		ads_held = false
		sprinting = false
		equip_active_slot = slot_k
		equip_is_c4_detonate = true
		equip_released = false
		equip_phase = "putaway"
		equip_phase_dur = 0.14
		equip_anim_timer = equip_phase_dur
		for k in equip_vm_nodes.keys():
			if is_instance_valid(equip_vm_nodes[k]):
				(equip_vm_nodes[k] as Node3D).visible = false
		if view_anim != null and view_anim.has_animation("putaway"):
			vm_loco = "putaway"
			_play_vm_timed("putaway", equip_phase_dur, 0.04)
			view_anim.seek(0.0, true)
		else:
			swap_dip = 0.0
		return
	equip_is_c4_detonate = false
	var cur_ammo := lethal_ammo if slot_k == "lethal" else tactical_ammo
	if cur_ammo <= 0:
		return
	if slot_k == "lethal":
		lethal_ammo -= 1
	else:
		tactical_ammo -= 1
	if reloading:
		_cancel_reload()
	swapping = false
	swap_phase = ""
	burst_pending = 0
	ads_toggled = false
	ads_held = false
	sprinting = false
	equip_active_slot = slot_k
	equip_released = false
	# Phase 1: Put away the equipped weapon cleanly before bringing out the grenade/equipment
	equip_phase = "putaway"
	equip_phase_dur = 0.16
	equip_anim_timer = equip_phase_dur
	for k in equip_vm_nodes.keys():
		if is_instance_valid(equip_vm_nodes[k]):
			(equip_vm_nodes[k] as Node3D).visible = false
	if view_anim != null and view_anim.has_animation("putaway"):
		vm_loco = "putaway"
		_play_vm_timed("putaway", equip_phase_dur, 0.04)
		view_anim.seek(0.0, true)
	else:
		swap_dip = 0.0


func _set_equip_hand_meshes_visible(slot_k: String, vis: bool) -> void:
	if not equip_vm_nodes.has(slot_k) or not is_instance_valid(equip_vm_nodes[slot_k]):
		return
	_show_held(equip_vm_nodes[slot_k], vis)


# The thing in the hands, without the hands.
func _show_held(root_vm: Node3D, vis: bool) -> void:
	for m in root_vm.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi == null or mi.get_meta("skip_equip_vis", false) or mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var mat := mi.mesh.surface_get_material(0)
		var mname := mat.resource_name.to_lower() if mat != null else ""
		if "viewarm" not in mname:
			mi.visible = vis


func _clear_player_equipment() -> void:
	for i in range(active_equipment.size() - 1, -1, -1):
		var eq: Dictionary = active_equipment[i]
		var ek := str(eq.get("key", ""))
		if ek in ["betty", "claymore", "scrambler", "radar", "trophy", "c4", "throwingknife"]:
			if is_instance_valid(eq["node"]):
				(eq["node"] as Node).queue_free()
			active_equipment.remove_at(i)


func _is_equip_key_held(slot_k: String) -> bool:
	if pause_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	return Input.is_physical_key_pressed(LoadoutConfig.get_bind("lethal" if slot_k == "lethal" else "tactical"))


func _has_blast_los(from_pos: Vector3, to_pos: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var origin := from_pos + Vector3.UP * 0.14
	for offset_y: float in [0.90, 1.45]:
		var tgt := to_pos + Vector3.UP * offset_y
		if origin.distance_squared_to(tgt) < 0.04:
			return true
		var q := PhysicsRayQueryParameters3D.create(origin, tgt, 1)
		q.exclude = player_clip_rids
		if space.intersect_ray(q).is_empty():
			return true
	return false


func _begin_equip_throw_phase() -> void:
	var slot_k := equip_active_slot
	var edef := LoadoutConfig.get_lethal_def() if slot_k == "lethal" else LoadoutConfig.get_tactical_def()
	var ekey := str(edef["key"])
	swap_dip = 0.0
	equip_cook_time = 0.0
	equip_hold_clip = ""
	equip_hold_seek = 0.0
	if equip_vm_anims.has(slot_k):
		equip_vm_anims[slot_k].speed_scale = 1.0
	if view_anim != null:
		view_anim.stop()
	if an94_node != null:
		an94_node.visible = false
	if deagle_node != null:
		deagle_node.visible = false
	equip_release_timer = 0.22
	equip_anim_timer = 0.56
	var can_hold := (not equip_is_c4_detonate) and (ekey in ["frag", "semtex", "throwingknife", "flash", "concussion", "smoke", "emp"])
	if equip_vm_nodes.has(slot_k) and is_instance_valid(equip_vm_nodes[slot_k]):
		(equip_vm_nodes[slot_k] as Node3D).visible = not third
		_set_equip_hand_meshes_visible(slot_k, true)
		if equip_vm_anims.has(slot_k):
			var ap: AnimationPlayer = equip_vm_anims[slot_k]
			var clip := "detonate" if (equip_is_c4_detonate and ap.has_animation("detonate")) else ("fire" if ap.has_animation("fire") else ("raise" if ap.has_animation("raise") else "idle"))
			if ap.has_animation(clip):
				var spd := 1.25 if equip_is_c4_detonate else 1.0
				var clen := ap.get_animation(clip).length
				equip_hold_clip = clip
				if can_hold and _is_equip_key_held(slot_k):
					# Hold [G]/[T]: play authentic MW3 pullpin/hold animation cleanly to its cocked hold pose!
					equip_phase = "hold"
					_sync_third_person_weapon()
					equip_hold_clip = clip
					equip_hold_seek = 0.0
					if ap.has_animation("pullpin"):
						var p_spd: float = 1.55 if ekey != "throwingknife" else 1.0
						ap.play("pullpin", 0.03, p_spd)
						ap.seek(0.0, true)
					else:
						ap.play(clip, 0.02, 1.0)
						ap.seek(0.0, true)
						ap.pause()
					equip_anim_timer = 0.0
					equip_phase_dur = 1.0
					if ekey in ["frag", "semtex", "flash", "concussion", "smoke", "emp"]:
						_play_sound("mw3_equip_pin_pull", -5.5, randf_range(0.96, 1.04))
					return
				ap.play(clip, 0.02, spd)
				ap.seek(0.0, true)
				equip_anim_timer = clampf(clen / spd, 0.42, 0.85)
				equip_release_timer = (equip_anim_timer * 0.42) if equip_is_c4_detonate else ((equip_anim_timer * 0.65) if ekey in ["trophy", "claymore", "scrambler"] else minf(0.24, equip_anim_timer * 0.45))
	equip_phase = "throw"
	_sync_third_person_weapon()
	equip_phase_dur = equip_anim_timer
	if equip_is_c4_detonate:
		pass
	elif ekey in ["frag", "semtex", "flash", "concussion", "smoke", "emp"]:
		_play_sound("mw3_equip_pin_pull", -5.5, randf_range(0.96, 1.04))
	elif ekey == "throwingknife":
		_play_sound("mw3_equip_throw_whoosh", -4.5, 1.12)
	elif ekey == "claymore":
		_play_sound("mw3_equip_claymore_plant", -5.0, 1.0)
	elif ekey == "c4":
		_play_sound("mw3_equip_throw_whoosh", -6.0, 0.92)
	else:
		_play_sound("mw3_equip_device_plant", -6.0, 1.0)


func _release_held_equipment() -> void:
	var slot_k := equip_active_slot
	var edef := LoadoutConfig.get_lethal_def() if slot_k == "lethal" else LoadoutConfig.get_tactical_def()
	var ekey := str(edef["key"])
	equip_phase = "throw"
	_sync_third_person_weapon()
	equip_release_timer = 0.21 # Quickdraw Pro shortens what follows the release
	equip_anim_timer = 0.44
	if equip_vm_anims.has(slot_k):
		var ap: AnimationPlayer = equip_vm_anims[slot_k]
		var throw_clip: String = "fire" if ap.has_animation("fire") else equip_hold_clip
		if not throw_clip.is_empty() and ap.has_animation(throw_clip):
			var clen := ap.get_animation(throw_clip).length
			ap.play(throw_clip, 0.05, 1.05)
			ap.seek(0.0, true)
			equip_anim_timer = clampf(clen / 1.05, 0.34, 0.65)
			equip_release_timer = minf(0.21, equip_anim_timer * 0.52)
	equip_phase_dur = equip_anim_timer
	if ekey == "throwingknife":
		_play_sound("mw3_equip_throw_whoosh", -4.5, 1.12)


func _spawn_equipment_projectile(slot_k: String) -> void:
	var edef := LoadoutConfig.get_lethal_def() if slot_k == "lethal" else LoadoutConfig.get_tactical_def()
	var ekey := str(edef["key"])
	# Hide the held grenade/knife mesh in 1P hand as soon as it is released
	_set_equip_hand_meshes_visible(slot_k, false)
	var dir := (-cam.global_basis.z).normalized()
	var start_pos := cam.global_position + dir * 0.55 - cam.global_basis.y * 0.08
	if third:
		# In 3P, spawn directly from the operator's right hand aimed toward the crosshair target point
		var aim_target := cam.global_position + dir * 40.0
		var aim_q := PhysicsRayQueryParameters3D.create(cam.global_position + dir * 1.2, aim_target, 1 | ENEMY_MASK)
		aim_q.exclude = player_clip_rids
		var aim_hit := get_world_3d().direct_space_state.intersect_ray(aim_q)
		if not aim_hit.is_empty():
			aim_target = aim_hit.position
		var hand_pos := actor.global_position + Vector3.UP * maxf(eye_height - 0.14, 0.45) + actor.global_basis.x * 0.26 - actor.global_basis.z * 0.32
		var op_skel := $Player/Operator.find_child("Skeleton3D", true, false) as Skeleton3D
		if op_skel != null:
			var hb := op_skel.find_bone("tag_weapon_right")
			if hb < 0:
				hb = op_skel.find_bone("j_wrist_ri")
			if hb >= 0:
				hand_pos = (op_skel.global_transform * op_skel.get_bone_global_pose(hb)).origin + dir * 0.14
		start_pos = hand_pos
		var to_aim := aim_target - start_pos
		if to_aim.length_squared() > 0.25:
			dir = to_aim.normalized()
	var root_n := Node3D.new()
	if equip_wm_scenes.has(slot_k) and equip_wm_scenes[slot_k] != null:
		var wm: Node3D = (equip_wm_scenes[slot_k] as PackedScene).instantiate() as Node3D
		if wm != null:
			# CoD XModels face +X; rotate +90 deg Y so front/blade faces Godot -Z (matches player forward & lasers)
			if ekey in ["claymore", "scrambler", "trophy", "radar", "betty", "throwingknife", "c4"]:
				wm.rotation.y = PI * 0.5
			root_n.add_child(wm)
	else:
		var fallback := MeshInstance3D.new()
		fallback.mesh = shared_grenade_mesh
		root_n.add_child(fallback)
	add_child(root_n)
	root_n.global_position = start_pos
	root_n.rotation.y = actor.rotation.y

	var speed := 16.5
	var up_boost := 3.2
	# Exact MW3 weapon-file fuseTime values: frag=3.5s (minus any cook time), semtex=2.0s, flash=1.5s, concussion=1.0s, smoke=1.0s, emp=1.0s
	var fuse := maxf(0.15, 3.5 - equip_cook_time) if ekey == "frag" else 3.5
	var sticky := false
	var plantable := false
	if ekey == "throwingknife":
		speed = 26.0
		up_boost = 1.4
		fuse = 999999.0
	elif ekey == "semtex":
		speed = 17.5
		up_boost = 3.0
		fuse = 2.0
		sticky = true
	elif ekey == "c4":
		speed = 10.5
		up_boost = 2.4
		fuse = 999999.0
		sticky = true
	elif ekey in ["betty", "claymore", "scrambler", "radar", "trophy"]:
		speed = 5.5
		up_boost = 1.2
		fuse = 999999.0
		plantable = true
	elif ekey == "flash":
		fuse = 1.5
	elif ekey == "concussion":
		fuse = 1.0
	elif ekey == "smoke":
		fuse = 1.0
	elif ekey == "emp":
		fuse = 1.0

	if ekey in ["betty", "claymore", "scrambler", "radar", "trophy", "c4"]:
		# Shootable hitbox so players & explosions can destroy planted equipment
		var eq_body := StaticBody3D.new()
		eq_body.collision_layer = ENEMY_MASK
		eq_body.collision_mask = 0
		eq_body.set_meta("equip_node", root_n)
		var eq_col := CollisionShape3D.new()
		var eq_box := BoxShape3D.new()
		if ekey == "trophy":
			eq_box.size = Vector3(0.65, 1.0, 0.65)
			eq_col.position = Vector3(0.0, 0.50, 0.0)
		elif ekey == "scrambler":
			eq_box.size = Vector3(0.35, 0.65, 0.35)
			eq_col.position = Vector3(0.0, 0.32, 0.0)
		elif ekey in ["claymore", "radar"]:
			eq_box.size = Vector3(0.40, 0.42, 0.40)
			eq_col.position = Vector3(0.0, 0.21, 0.0)
		else:
			eq_box.size = Vector3(0.38, 0.24, 0.38)
			eq_col.position = Vector3(0.0, 0.12, 0.0)
		eq_col.shape = eq_box
		eq_body.add_child(eq_col)
		root_n.add_child(eq_body)

	var led: OmniLight3D = null
	if ekey in ["semtex", "scrambler", "radar", "trophy"]:
		led = OmniLight3D.new()
		led.light_color = Color(0.20, 0.85, 1.0) if ekey in ["trophy", "scrambler"] else (Color(0.25, 1.0, 0.45) if ekey == "radar" else Color(1.0, 0.16, 0.12))
		led.light_energy = 0.45 if ekey in ["trophy", "scrambler"] else 1.4
		led.omni_range = 1.0 if ekey in ["trophy", "scrambler"] else 2.2
		led.position = Vector3(0.0, 0.14, 0.0)
		root_n.add_child(led)

	if ekey == "claymore":
		_claymore_beams(root_n)

	if ekey not in ["claymore", "betty", "scrambler", "radar", "trophy"]:
		_play_sound("mw3_equip_throw_whoosh", -5.5, randf_range(0.95, 1.06))

	var vel := dir * speed + Vector3.UP * up_boost
	var init_stuck := false
	var init_armed := false
	var flat_fwd := Vector3(-sin(actor.rotation.y), 0.0, -cos(actor.rotation.y)).normalized()
	if ekey in ["trophy", "claymore", "scrambler"]:
		# Place Trophy System, Claymore, and Scrambler directly upright on the ground in front of the player (never thrown)
		var place_dist := 0.95 if ekey == "trophy" else 0.85
		var foot_lift := 0.055 if ekey == "trophy" else (0.062 if ekey == "claymore" else 0.046)
		var place_xz := actor.global_position + flat_fwd * place_dist
		var pq := PhysicsRayQueryParameters3D.create(place_xz + Vector3.UP * 1.1, place_xz - Vector3.UP * 2.5, 1)
		pq.exclude = player_clip_rids
		var phit := get_world_3d().direct_space_state.intersect_ray(pq)
		if not phit.is_empty():
			root_n.global_position = phit.position + Vector3.UP * foot_lift
		else:
			root_n.global_position = actor.global_position + flat_fwd * place_dist + Vector3.UP * foot_lift
		root_n.rotation = Vector3(0.0, actor.rotation.y, 0.0)
		vel = Vector3.ZERO
		init_stuck = true
		init_armed = true
		_play_sound("mw3_equip_claymore_plant" if ekey == "claymore" else "mw3_equip_device_plant", -5.0, 1.0)
	active_equipment.append({
		"key": ekey,
		"name": str(edef["name"]).to_upper(),
		"node": root_n,
		"led": led,
		"vel": vel,
		"fuse": fuse,
		"age": 0.0,
		"stuck": init_stuck,
		"stuck_bot": null,
		"stuck_offset": Vector3.ZERO,
		"sticky": sticky,
		"plantable": plantable,
		"armed": init_armed,
		"triggered": false,
		"pop_timer": 0.0,
		"beep_t": 0.0,
		"smoke_left": 0.0,
		"smoke_cd": 0.0,
		"charges": 2,
		"fwd": flat_fwd,
		"radar_pulse_t": 2.0,
		"radar_ring": null,
		"radar_ring_mat": null,
	})


# Twin MW3 red laser trip beams originating from the front corners and fanning forward along -Z
func _claymore_beams(node: Node3D) -> void:
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = Color(1.0, 0.12, 0.10, 0.32)
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var l_half := 1.1
	var l_ang := 0.26
	for sgn in [-1.0, 1.0]:
		var lmesh := BoxMesh.new()
		lmesh.size = Vector3(0.008, 0.008, l_half * 2.0)
		lmesh.material = lmat
		var lm := MeshInstance3D.new()
		lm.mesh = lmesh
		lm.position = Vector3(sgn * (0.08 + l_half * sin(l_ang)), 0.16, -0.04 - l_half * cos(l_ang))
		lm.rotation.y = -sgn * l_ang
		node.add_child(lm)


# A frag from the player's hand that was not his own.
func _launch_frag(from: Vector3, velocity: Vector3, fuse: float) -> void:
	var node := Node3D.new()
	var path := "res://sunset/cast/equip/frag_world.glb"
	for lethal in LoadoutConfig.LETHAL_EQUIPMENT:
		if lethal.key == "frag": path = lethal.wm_glb
	if ResourceLoader.exists(path):
		node.add_child((load(path) as PackedScene).instantiate())
	add_child(node)
	node.global_position = from
	active_equipment.append({
		"key": "frag", "name": "FRAG GRENADE", "node": node, "led": null, "vel": velocity, "fuse": fuse, "age": 0.0,
		"stuck": false, "stuck_bot": null, "stuck_offset": Vector3.ZERO, "sticky": false, "plantable": false,
		"armed": false, "triggered": false, "pop_timer": 0.0, "beep_t": 0.0, "smoke_left": 0.0, "smoke_cd": 0.0,
		"charges": 2, "fwd": -actor.global_basis.z, "radar_pulse_t": 2.0, "radar_ring": null, "radar_ring_mat": null,
	})


func _destroy_equipment_by_node(target_node: Node3D) -> void:
	if target_node == null or not is_instance_valid(target_node):
		return
	for i in range(active_equipment.size() - 1, -1, -1):
		var eq: Dictionary = active_equipment[i]
		if eq["node"] == target_node:
			var ek := str(eq.get("key", ""))
			var pos := target_node.global_position
			active_equipment.remove_at(i)
			if ek in ["claymore", "betty", "c4"]:
				_explode_equipment(eq, 200.0, 50.0, 6.0, str(eq.get("name", ek.to_upper())))
			else:
				_play_sound("mw3_equip_trophy_zap", -3.5, randf_range(0.92, 1.08))
				for _sp in 8:
					var sv := Vector3(randf_range(-3.5, 3.5), randf_range(1.2, 4.0), randf_range(-3.5, 3.5))
					_spawn_fx_sprite("__soft_smoke__", pos + Vector3.UP * 0.18, sv, 0.16, 0.04, 0.32, true, 6.0, 1, Color(0.55, 0.90, 1.0, 0.9), false)
				_spawn_fx_sprite("__soft_smoke__", pos + Vector3.UP * 0.22, Vector3(0, 0.6, 0), 0.45, 1.25, 0.55, false, -0.1, 1, Color(0.75, 0.78, 0.80, 0.55), true)
			target_node.queue_free()
			return


func _explode_equipment(eq: Dictionary, max_dmg: float, min_dmg: float, radius: float, kill_tag: String, force_self_hit := false, betty_plane := false) -> void:
	var blast_pos: Vector3 = (eq["node"] as Node3D).global_position
	if online: online.effect(5,blast_pos)
	_play_sound("mw3_equip_explode", -1.5, randf_range(0.94, 1.06))
	_play_sound("mw3_equip_explode_lfe", 0.5, 0.95)
	_blast_visual(blast_pos,"grenade")
	gear.blast(blast_pos, radius)
	for bot in bots:
		if not bot.alive or not _are_enemies(1, bot.team):
			continue
		if betty_plane:
			var bot_top_y := bot.body.position.y + (1.05 if bot.crouch else 1.68)
			if bot_top_y < blast_pos.y - 0.15:
				continue
		var d := blast_pos.distance_to(bot.body.position + Vector3.UP * 0.9)
		if d <= radius and _has_blast_los(blast_pos, bot.body.position):
			var dmg := int(round(lerpf(max_dmg, min_dmg, clampf(d / radius, 0.0, 1.0))))
			var push := (bot.body.position - blast_pos).normalized()
			_damage_bot(bot, perks.blast_on(bot, dmg, eq.get("stuck_bot") == bot), false, null, push, 8.5, blast_pos, false, str(eq.get("key", "frag")))
	for ci in cars_list.size():
		if not cars_list[ci]["exploded"] and blast_pos.distance_to(cars_list[ci]["center"]) < radius + 1.0:
			_damage_car(ci, 160.0)
	for wi in windows_list.size():
		if not windows_list[wi]["broken"] and blast_pos.distance_to(windows_list[wi]["center"]) < radius + 1.0:
			_shatter_window(wi)
	var self_d := blast_pos.distance_to(actor.position + Vector3.UP * 0.9)
	var self_r := radius
	var dodged_betty := betty_plane and (stance == Stance.PRONE or stance == Stance.DIVE or (actor.position.y + eye_height + 0.16) < blast_pos.y - 0.15)
	if self_d < self_r and not dodged_betty and not player_dead and not killcam_active and (force_self_hit or _has_blast_los(blast_pos, actor.position)):
		var sdmg := perks.blast(lerpf(185.0, 25.0, clampf(self_d / self_r, 0.0, 1.0)))
		player_hp = maxi(0, player_hp - sdmg)
		player_hurt_timer = 0.45
		player_regen_delay = HEALTH_REGEN_DELAY
		player_regen_tick = 0.0
		_trigger_damage_indicator(blast_pos)
		if player_hp <= 0:
			_start_player_death(null, kill_tag, false)


func _update_player_equipment(delta: float) -> void:
	# 1. Drive 3-phase 1P equipment sequence: putaway gun -> throw/plant on BO2 arms -> pullout gun
	if not equip_active_slot.is_empty():
		equip_anim_timer -= delta
		if equip_phase == "putaway":
			if view_anim == null or not view_anim.has_animation("putaway"):
				swap_dip = clampf(1.0 - equip_anim_timer / maxf(equip_phase_dur, 0.05), 0.0, 1.0)
			if equip_anim_timer <= 0.0:
				_begin_equip_throw_phase()
		elif equip_phase == "hold":
			if an94_node != null:
				an94_node.visible = false
			if deagle_node != null:
				deagle_node.visible = false
			var prev_cook := equip_cook_time
			equip_cook_time += delta
			var edef_h := LoadoutConfig.get_lethal_def() if equip_active_slot == "lethal" else LoadoutConfig.get_tactical_def()
			var ekey_h := str(edef_h["key"])
			# Authentic BO2 crosshair cook pulse on each 1-second fuse tick
			if ekey_h == "frag" and int(floor(equip_cook_time)) > int(floor(prev_cook)):
				hip_spread_add = minf(hip_spread_add + 0.55, 1.0)
			# Overcooking a Frag Grenade past 3.5 s detonates it in your hand!
			if ekey_h == "frag" and equip_cook_time >= 3.5:
				if equip_vm_nodes.has(equip_active_slot) and is_instance_valid(equip_vm_nodes[equip_active_slot]):
					(equip_vm_nodes[equip_active_slot] as Node3D).visible = false
				equip_active_slot = ""
				equip_phase = ""
				equip_cook_time = 0.0
				var hand_blast := Node3D.new()
				add_child(hand_blast)
				hand_blast.global_position = actor.global_position + Vector3.UP * 1.15
				_explode_equipment({"node": hand_blast}, 200.0, 75.0, 6.5, "FRAG GRENADE", true)
				hand_blast.queue_free()
			elif not _is_equip_key_held(equip_active_slot):
				_release_held_equipment()
		elif equip_phase == "throw":
			# Keep weapon viewmodels strictly hidden throughout the throw animation
			if an94_node != null:
				an94_node.visible = false
			if deagle_node != null:
				deagle_node.visible = false
			if not equip_released:
				equip_release_timer -= delta
				if equip_release_timer <= 0.0:
					equip_released = true
					if LoadoutConfig.has_pro("quickdraw"):
						equip_anim_timer *= 0.5
						if equip_vm_anims.has(equip_active_slot):
							equip_vm_anims[equip_active_slot].speed_scale = 2.0
					if equip_is_c4_detonate:
						_detonate_all_c4()
					else:
						_spawn_equipment_projectile(equip_active_slot)
			if equip_anim_timer <= 0.0:
				if equip_vm_nodes.has(equip_active_slot) and is_instance_valid(equip_vm_nodes[equip_active_slot]):
					(equip_vm_nodes[equip_active_slot] as Node3D).visible = false
				if not equip_released:
					equip_released = true
					if equip_is_c4_detonate:
						_detonate_all_c4()
					else:
						_spawn_equipment_projectile(equip_active_slot)
				equip_is_c4_detonate = false
				# Phase 3: Pull the equipped weapon back out cleanly
				equip_phase = "pullout"
				equip_phase_dur = 0.13 if LoadoutConfig.has_pro("quickdraw") else 0.26
				equip_anim_timer = equip_phase_dur
				_sync_third_person_weapon()
				if not third:
					if an94_node != null:
						an94_node.visible = (active_weapon == 0)
					if deagle_node != null:
						deagle_node.visible = (active_weapon == 1)
				if view_anim != null and view_anim.has_animation("pullout"):
					vm_loco = "pullout"
					_play_vm_timed("pullout", equip_phase_dur, 0.0)
					view_anim.seek(0.0, true)
					swap_dip = 0.0
				else:
					swap_dip = 1.0
		elif equip_phase == "pullout":
			if view_anim == null or not view_anim.has_animation("pullout"):
				swap_dip = clampf(equip_anim_timer / maxf(equip_phase_dur, 0.05), 0.0, 1.0)
			if equip_anim_timer <= 0.0:
				swap_dip = 0.0
				equip_active_slot = ""
				equip_phase = ""
				vm_loco = "idle"
				if view_anim != null and view_anim.has_animation("idle"):
					view_anim.play("idle", 0.08)

	# 2. Simulate all active thrown / planted MW3 equipment
	var space := get_world_3d().direct_space_state
	var near_knife_idx := -1
	var near_knife_dist := 2.1
	for i in range(active_equipment.size() - 1, -1, -1):
		var eq: Dictionary = active_equipment[i]
		var n: Node3D = eq["node"]
		if not is_instance_valid(n):
			active_equipment.remove_at(i)
			continue
		var ekey: String = str(eq["key"])
		eq["age"] = float(eq["age"]) + delta
		eq["fuse"] = float(eq["fuse"]) - delta

		# Active smoke cloud emitter (dense billowing volumetric CoD smoke screen)
		if float(eq["smoke_left"]) > 0.0:
			eq["smoke_left"] = float(eq["smoke_left"]) - delta
			eq["smoke_cd"] = float(eq["smoke_cd"]) - delta
			if float(eq["smoke_cd"]) <= 0.0:
				eq["smoke_cd"] = 0.11
				for _sp_i in 2:
					var ang := randf() * TAU
					var rad := randf_range(0.25, 2.35)
					var spos := n.global_position + Vector3(cos(ang) * rad, randf_range(0.35, 1.35), sin(ang) * rad)
					var sv := Vector3(cos(ang) * randf_range(0.6, 1.8), randf_range(0.55, 1.35), sin(ang) * randf_range(0.6, 1.8))
					var s_shade := randf_range(0.84, 0.93)
					_spawn_fx_sprite("__soft_smoke__", spos, sv, randf_range(1.9, 2.6), randf_range(4.4, 5.8), randf_range(2.6, 3.4), false, -0.08, 1, Color(s_shade, s_shade, s_shade * 1.02, 0.44), true)
			if float(eq["smoke_left"]) <= 0.0:
				n.queue_free()
				active_equipment.remove_at(i)
			continue

		# Track stuck bot (Semtex)
		if eq["stuck_bot"] != null:
			var sb: BotActor = eq["stuck_bot"]
			if sb != null and is_instance_valid(sb.body):
				n.global_position = sb.body.global_position + (eq["stuck_offset"] as Vector3)

		# Projectile flight physics
		if not bool(eq["stuck"]):
			var vel: Vector3 = eq["vel"]
			vel.y -= GRAVITY * delta
			var next_pos := n.global_position + vel * delta
			var mask := 1 | ENEMY_MASK if ekey in ["throwingknife", "semtex"] else 1
			var q := PhysicsRayQueryParameters3D.create(n.global_position, next_pos, mask)
			q.exclude = player_clip_rids
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var hit_bot: BotActor = null
				for b in bots:
					if b.alive and hit.collider == b.body and _are_enemies(1, b.team):
						hit_bot = b
						break
				if ekey == "throwingknife" and hit_bot != null:
					_play_sound("mw3_equip_knife_hit", -3.0, 1.0)
					_spawn_blood_burst(hit.position, hit.normal, false, true)
					_damage_bot(hit_bot, 250, false, null, vel.normalized(), 5.5, actor.position,false,"throwingknife")
					# Drop the throwing knife onto the ground at the kill spot so the player can pick it back up
					var drop_q := PhysicsRayQueryParameters3D.create(hit.position + Vector3.UP * 0.2, hit.position - Vector3.UP * 2.5, 1)
					drop_q.exclude = player_clip_rids
					var drop_hit := space.intersect_ray(drop_q)
					n.global_position = (drop_hit.position + Vector3.UP * 0.04) if not drop_hit.is_empty() else hit.position
					n.rotation = Vector3(0.0, n.rotation.y, 0.0)
					eq["stuck"] = true
					eq["vel"] = Vector3.ZERO
					continue
				if bool(eq["sticky"]):
					eq["stuck"] = true
					eq["vel"] = Vector3.ZERO
					n.global_position = hit.position + hit.normal * 0.05
					if ekey == "c4":
						# Lay C4 pack cleanly flat against whatever floor or wall it sticks to
						var hn: Vector3 = hit.normal.normalized()
						var ref_fwd := Vector3(-sin(actor.rotation.y), 0.0, -cos(actor.rotation.y))
						if absf(hn.dot(ref_fwd)) > 0.92:
							ref_fwd = Vector3.UP
						var bx := ref_fwd.cross(hn).normalized()
						var bz := bx.cross(hn).normalized()
						n.global_basis = Basis(bx, hn, bz)
					if hit_bot != null:
						eq["stuck_bot"] = hit_bot
						eq["stuck_offset"] = hit.position - hit_bot.body.global_position
						gear.stuck(hit_bot)
					_play_sound("mw3_equip_semtex_stick" if ekey == "semtex" else "mw3_equip_c4_plant", -5.0, 1.0)
				elif bool(eq["plantable"]) or ekey == "throwingknife":
					eq["stuck"] = true
					eq["vel"] = Vector3.ZERO
					n.global_position = hit.position + hit.normal * 0.04
					if ekey == "throwingknife":
						if vel.length_squared() > 0.2:
							var kdir := vel.normalized()
							var kup := Vector3.UP if absf(kdir.y) < 0.92 else Vector3.RIGHT
							n.look_at(n.global_position + kdir, kup)
						_play_sound("mw3_equip_bounce_metal", -6.0, 1.15)
					else:
						n.rotation.x = 0.0
						n.rotation.z = 0.0
						if ekey == "radar":
							n.global_position = hit.position + hit.normal * 0.06
						elif ekey == "betty":
							n.global_position = hit.position + hit.normal * 0.01
						eq["armed"] = true
						_play_sound("mw3_equip_claymore_plant" if ekey == "claymore" else "mw3_equip_device_plant", -5.5, 1.0)
				else:
					n.global_position = hit.position + hit.normal * 0.06
					vel = vel.bounce(hit.normal) * 0.44
					if vel.length() > 1.8:
						_play_sound("mw3_equip_bounce_earth", -7.5, randf_range(0.92, 1.10))
					if vel.length() < 0.8 and hit.normal.y > 0.7:
						eq["stuck"] = true
						vel = Vector3.ZERO
			else:
				n.global_position = next_pos
				if ekey == "throwingknife":
					n.rotation.x += delta * 18.0
				elif not bool(eq["plantable"]):
					n.rotation.x += delta * 6.0
			eq["vel"] = vel

		# Blinking LED / Semtex accelerating beep
		if eq["led"] != null and is_instance_valid(eq["led"]):
			var led: OmniLight3D = eq["led"]
			if ekey in ["scrambler", "trophy"]:
				led.light_energy = lerpf(0.10, 0.50, 0.5 + 0.5 * sin(float(eq["age"]) * 1.6 * PI))
			else:
				var blink_hz := 9.0 if ekey == "semtex" else 2.0
				led.light_energy = 1.8 if sin(float(eq["age"]) * blink_hz * PI) > 0.0 else 0.15
		if ekey == "semtex":
			eq["beep_t"] = float(eq["beep_t"]) - delta
			if float(eq["beep_t"]) <= 0.0:
				eq["beep_t"] = clampf(float(eq["fuse"]) * 0.22, 0.10, 0.35)
				_play_sound("mw3_equip_semtex_beep", -9.0, lerpf(1.35, 0.95, clampf(float(eq["fuse"]) / 2.0, 0.0, 1.0)))

		# Track nearest recoverable planted/stuck equipment for Hold [F] pickup
		if ekey in ["throwingknife", "claymore", "betty", "c4", "scrambler", "trophy", "radar"] and bool(eq["stuck"]) and not bool(eq["triggered"]) and float(eq["age"]) > 0.35 and not player_dead and not killcam_active:
			var is_lethal_pk := ekey in ["throwingknife", "claymore", "betty", "c4"]
			var cur_eq_key := str((LoadoutConfig.get_lethal_def() if is_lethal_pk else LoadoutConfig.get_tactical_def()).get("key", ""))
			var cur_eq_max := maxi(int((LoadoutConfig.get_lethal_def() if is_lethal_pk else LoadoutConfig.get_tactical_def()).get("count", 1)), 2)
			var cur_eq_cnt := lethal_ammo if is_lethal_pk else tactical_ammo
			if cur_eq_key == ekey and cur_eq_cnt < cur_eq_max:
				var kd := n.global_position.distance_to(actor.position + Vector3.UP * 0.6)
				if kd < near_knife_dist:
					near_knife_dist = kd
					near_knife_idx = i

		# Planted devices: Bouncing Betty, Claymore, Portable Radar, Trophy System
		if bool(eq["armed"]):
			if ekey == "betty":
				if bool(eq["triggered"]):
					eq["pop_timer"] = float(eq["pop_timer"]) - delta
					# Authentic MW3 Bouncing Betty slower pop-up spin animation so players have time to drop prone underneath
					n.global_position.y += delta * 1.85
					n.rotation.y += delta * 16.0
					if float(eq["pop_timer"]) <= 0.0:
						_explode_equipment(eq, 235.0, 65.0, 6.8, "BOUNCING BETTY", false, true)
						n.queue_free()
						active_equipment.remove_at(i)
						continue
				elif float(eq["age"]) > 0.55:
					for b in bots:
						if b.alive and _are_enemies(1, b.team):
							var db_flat := Vector2(b.body.position.x - n.global_position.x, b.body.position.z - n.global_position.z).length()
							if db_flat < 3.8 and absf(b.body.position.y - n.global_position.y) < 1.8:
								eq["triggered"] = true
								eq["pop_timer"] = 0.78
								_play_sound("mw3_equip_claymore_alert", -2.5, 1.35)
								for _bp in 6:
									var bsv := Vector3(randf_range(-2.2, 2.2), randf_range(0.8, 2.6), randf_range(-2.2, 2.2))
									_spawn_fx_sprite("__soft_smoke__", n.global_position + Vector3.UP * 0.08, bsv, 0.14, 0.04, 0.28, true, 5.0, 1, Color(1.0, 0.72, 0.25, 0.95), false)
								break
			elif ekey == "claymore":
				if bool(eq["triggered"]):
					eq["pop_timer"] = float(eq["pop_timer"]) - delta
					if float(eq["pop_timer"]) <= 0.0:
						_explode_equipment(eq, 225.0, 65.0, 6.4, "CLAYMORE")
						n.queue_free()
						active_equipment.remove_at(i)
						continue
				elif float(eq["age"]) > 0.50:
					var cfwd: Vector3 = eq["fwd"]
					for b in bots:
						if b.alive and _are_enemies(1, b.team):
							var to_b := b.body.position - n.global_position
							var dy_c := absf(to_b.y)
							to_b.y = 0.0
							if to_b.length() < 2.35 and dy_c < 1.5 and (to_b.length() < 0.35 or to_b.normalized().dot(cfwd) > 0.55):
								eq["triggered"] = true
								eq["pop_timer"] = 0.18
								_play_sound("mw3_equip_claymore_alert", -2.5, 1.0)
								break
			elif ekey == "radar":
				# Portable Radar: minimap-only sonar pulse every 2.0 s (9.0 m radius)
				var pt := float(eq.get("radar_pulse_t", 2.0)) + delta
				if pt >= 2.0:
					pt = 0.0
					if n.global_position.distance_to(actor.position) < 20.0:
						_play_sound("mw3_equip_semtex_beep", -15.0, 1.48)
				eq["radar_pulse_t"] = pt
				var p_frac := clampf(pt / 1.15, 0.0, 1.0)
				var wave_r := lerpf(0.35, 9.0, p_frac)
				for b in bots:
					if b.alive and _are_enemies(1, b.team):
						var bd_r := n.global_position.distance_to(b.body.position)
						if bd_r < 9.0 and ((p_frac < 1.0 and absf(bd_r - wave_r) < 2.2) or pt < 0.15):
							b.radar_ping = maxf(b.radar_ping, 2.2)
							b.radar_ping_pos = b.body.position
			elif ekey == "trophy" and int(eq["charges"]) > 0:
				for gi in range(grenades.size() - 1, -1, -1):
					var gn: Node3D = grenades[gi]["node"]
					if is_instance_valid(gn) and gn.global_position.distance_to(n.global_position) < 6.5:
						_play_sound("mw3_equip_trophy_zap", -3.0, 1.1)
						var zflash := OmniLight3D.new()
						zflash.light_color = Color(0.30, 0.85, 1.0)
						zflash.light_energy = 10.0
						zflash.omni_range = 6.0
						add_child(zflash)
						zflash.global_position = gn.global_position
						tracers.append({"node": zflash, "ttl": 0.12})
						gn.queue_free()
						grenades.remove_at(gi)
						eq["charges"] = int(eq["charges"]) - 1
						break

		# Fuse detonation
		if float(eq["fuse"]) <= 0.0:
			var pos := n.global_position
			if online and ekey in ["flash","smoke","emp","concussion"]:
				online.effect({"flash":7,"smoke":9,"emp":10,"concussion":11}[ekey],pos)
			if ekey == "frag" or ekey == "semtex":
				# Exact BO2/MW3 256-inch (6.5 m) frag/semtex blast radius (200 inner -> 75 outer dmg)
				_explode_equipment(eq, 200.0, 75.0, 6.5, str(eq["name"]))
				n.queue_free()
				active_equipment.remove_at(i)
			elif ekey == "flash":
				_play_sound("mw3_equip_flash_explode", -0.5, 1.0)
				var fl := OmniLight3D.new()
				fl.light_color = Color(1.0, 0.99, 0.96)
				fl.light_energy = 32.0
				fl.omni_range = 20.0
				add_child(fl)
				fl.global_position = pos + Vector3.UP * 0.3
				tracers.append({"node": fl, "ttl": 0.28})
				for b in bots:
					if b.alive and _are_enemies(1, b.team):
						var bd := pos.distance_to(b.body.position)
						if bd < 14.5 and _has_blast_los(pos, b.body.position):
							var blind_t := lerpf(5.0, 2.2, clampf(bd / 14.5, 0.0, 1.0))
							blind_t *= perks.numb(b)
							b.flinch_timer = maxf(b.flinch_timer, blind_t)
							perks.dazed(b)
							b.burst_left = 0
							b.shoot_timer = 0.0
							b.reload_timer = maxf(b.reload_timer, blind_t * 0.55)
							hitmarker_max_t = 0.18
							hitmarker_timer = 0.18
							_play_sound("cod_hitmarker", -11.0, 1.0)
				var pd_fl := pos.distance_to(actor.position)
				if pd_fl < 12.5 and _has_blast_los(pos, actor.position):
					flash_blind_timer = maxf(flash_blind_timer, lerpf(3.6, 1.1, clampf(pd_fl / 12.5, 0.0, 1.0)) * perks.daze())
					viewkick_vel.x += deg_to_rad(4.5 * clampf(1.0 - pd_fl / 12.5, 0.2, 1.0))
					_play_sound("mw3_equip_shellshock_ring", lerpf(-12.0, -5.0, clampf(1.0 - pd_fl / 12.5, 0.1, 1.0)), 1.0)
				n.queue_free()
				active_equipment.remove_at(i)
			elif ekey == "concussion":
				_play_sound("mw3_equip_stun_explode", -2.0, 1.0)
				var sl := OmniLight3D.new()
				sl.light_color = Color(0.82, 0.92, 1.0)
				sl.light_energy = 16.0
				sl.omni_range = 12.0
				add_child(sl)
				sl.global_position = pos + Vector3.UP * 0.3
				tracers.append({"node": sl, "ttl": 0.18})
				for b in bots:
					if b.alive and _are_enemies(1, b.team) and pos.distance_to(b.body.position) < 10.0 and _has_blast_los(pos, b.body.position):
						b.flinch_timer = 3.6 * perks.numb(b)
						perks.dazed(b)
						b.burst_left = 0
						b.reload_timer = maxf(b.reload_timer, 2.0 * perks.numb(b))
						_damage_bot(b, 15, false, null, (b.body.position - pos).normalized(), 2.0, pos, false, "concussion")
				var pd_st := pos.distance_to(actor.position)
				if pd_st < 11.5 and not player_dead and not killcam_active and _has_blast_los(pos, actor.position):
					var stun_f := clampf(1.0 - (pd_st / 11.5), 0.18, 1.0)
					concuss_timer = maxf(concuss_timer, lerpf(1.6, 4.4, stun_f) * perks.daze())
					concuss_flash_timer = maxf(concuss_flash_timer, lerpf(0.28, 0.52, stun_f) * perks.daze())
					viewkick_vel.x += deg_to_rad(5.5 * stun_f)
					_play_sound("mw3_equip_shellshock_ring", lerpf(-13.0, -5.0, stun_f), 1.0)
				n.queue_free()
				active_equipment.remove_at(i)
			elif ekey == "smoke":
				_play_sound("mw3_equip_smoke_pop", -3.0, 1.0)
				# Initial dense billowing burst so the smoke screen forms immediately
				for _sb in 14:
					var sang := (float(_sb) / 14.0) * TAU + randf_range(-0.2, 0.2)
					var srad := randf_range(0.15, 1.6)
					var bpos := pos + Vector3(cos(sang) * srad, randf_range(0.3, 1.2), sin(sang) * srad)
					var bvel := Vector3(cos(sang) * randf_range(1.4, 3.2), randf_range(0.7, 1.7), sin(sang) * randf_range(1.4, 3.2))
					var ssh := randf_range(0.85, 0.94)
					_spawn_fx_sprite("__soft_smoke__", bpos, bvel, randf_range(1.6, 2.4), randf_range(4.2, 5.6), randf_range(2.8, 3.8), false, -0.06, 1, Color(ssh, ssh, ssh * 1.02, 0.46), true)
				eq["smoke_left"] = 11.0
				eq["smoke_cd"] = 0.0
				eq["fuse"] = 99.0
			elif ekey == "emp":
				_play_sound("mw3_equip_emp_blast", -1.0, 1.0)
				_spawn_emp_blast(pos)
				gear.blast(pos, 11.5)
				for b in bots:
					if b.alive and _are_enemies(1, b.team) and pos.distance_to(b.body.position) < 11.5:
						b.flinch_timer = 2.6
						perks.dazed(b)
						b.burst_left = 0
						hitmarker_max_t = 0.18
						hitmarker_timer = 0.18
						_play_sound("cod_hitmarker", -11.0, 1.0)
				n.queue_free()
				active_equipment.remove_at(i)
			else:
				n.queue_free()
				active_equipment.remove_at(i)

	# 3. Hold [F] to pick up nearby recoverable equipment (Throwing Knife, Claymore, Bouncing Betty, C4, Scrambler, Trophy, Portable Radar)
	if near_knife_idx >= 0 and near_knife_idx < active_equipment.size() and not pause_open:
		var pk_eq: Dictionary = active_equipment[near_knife_idx]
		var pk_key := str(pk_eq.get("key", ""))
		var pk_name := str(pk_eq.get("name", pk_key.to_upper()))
		var pk_key_lbl := LoadoutConfig.get_bind_label("interact")
		if knife_pickup_label != null:
			knife_pickup_label.visible = true
			if Input.is_physical_key_pressed(LoadoutConfig.get_bind("interact")):
				knife_pickup_hold += delta
				var pct := int(round(clampf(knife_pickup_hold / 0.25, 0.0, 1.0) * 100.0))
				knife_pickup_label.text = "PICKING UP %s... %d%%" % [pk_name, pct]
				if knife_pickup_hold >= 0.25:
					if pk_key in ["throwingknife", "claymore", "betty", "c4"]:
						lethal_ammo += 1
					else:
						tactical_ammo += 1
					_play_sound("wpn_an94_pickup_plr_00", -6.0, 1.35)
					var kn: Node3D = pk_eq["node"]
					if is_instance_valid(kn):
						kn.queue_free()
					active_equipment.remove_at(near_knife_idx)
					knife_pickup_hold = 0.0
					knife_pickup_label.visible = false
			else:
				knife_pickup_hold = 0.0
				knife_pickup_label.text = "HOLD [%s] TO PICK UP %s" % [pk_key_lbl, pk_name]
	else:
		knife_pickup_hold = 0.0
		if knife_pickup_label != null:
			knife_pickup_label.visible = false


func _spawn_emp_blast(pos: Vector3) -> void:
	if hands.note("emp",[pos]): return
	hands.quiet += 1
	_draw_emp_blast(pos)
	hands.quiet -= 1

func _draw_emp_blast(pos: Vector3) -> void:
	var core := pos + Vector3.UP * 0.25
	# Authentic MW3 explosions/emp_grenade using exported MW3 textures (emp_ring_wave, emp_explosion_flash, emp_distortion_ring)
	var el := OmniLight3D.new()
	el.light_color = Color(0.28, 0.82, 1.0)
	el.light_energy = 6.5
	el.omni_range = 9.0
	add_child(el)
	el.global_position = core
	tracers.append({"node": el, "ttl": 0.18})

	# 1. Central MW3 electric core flash sprite
	_spawn_fx_sprite("res://assets/fx/mw3/emp_explosion_flash.png", core, Vector3.ZERO, 0.6, 3.8, 0.24, true, 0.0, 1, Color(0.55, 0.90, 1.0, 0.95), false)
	# 2. Fast expanding MW3 distortion/shock ring sprite
	_spawn_fx_sprite("res://assets/fx/mw3/emp_distortion_ring.png", core, Vector3.ZERO, 0.4, 7.5, 0.34, true, 0.0, 1, Color(0.45, 0.88, 1.0, 0.72), false)
	# 3. MW3 emp_ring_wave horizontal + angled expanding wave quads
	var wave_tex := load("res://assets/fx/mw3/emp_ring_wave.png") as Texture2D if ResourceLoader.exists("res://assets/fx/mw3/emp_ring_wave.png") else null
	if wave_tex != null:
		for wi in 2:
			var qm := QuadMesh.new()
			qm.size = Vector2(2.0, 2.0)
			var wmat := StandardMaterial3D.new()
			wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			wmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			wmat.albedo_texture = wave_tex
			wmat.albedo_color = Color(0.32, 0.84, 1.0, 0.88 if wi == 0 else 0.55)
			qm.material = wmat
			var wmi := MeshInstance3D.new()
			wmi.mesh = qm
			wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(wmi)
			wmi.global_position = core + Vector3.UP * (0.08 if wi == 0 else 0.22)
			wmi.rotation_degrees = Vector3(-90.0, 0.0, 0.0) if wi == 0 else Vector3(-62.0, randf_range(0.0, 360.0), 0.0)
			fx_particles.append({
				"node": wmi, "vel": Vector3.ZERO, "grav": 0.0, "age": 0.0, "ttl": 0.42 if wi == 0 else 0.34,
				"s0": 0.35, "s1": 7.2 if wi == 0 else 5.8, "grid": 1, "tint": wmat.albedo_color,
				"spin": 0.0, "emp_mat": wmat, "emp_ring": false,
			})
	# 4. Crisp electric cyan spark burst
	for _sk in 8:
		var sv := Vector3(randf_range(-4.2, 4.2), randf_range(1.0, 3.6), randf_range(-4.2, 4.2))
		_spawn_fx_sprite("res://assets/fx/mw3/emp_explosion_flash.png", core, sv, 0.18, 0.04, randf_range(0.20, 0.34), true, 6.5, 1, Color(0.65, 0.94, 1.0, 0.90), false)


func _spawn_bot_grenade(from_pos: Vector3, target_pos: Vector3, thrower: BotActor = null, kind := "frag") -> void:
	if frag_world_scene == null and ResourceLoader.exists("res://sunset/cast/equip/frag_world.glb"):
		frag_world_scene = load("res://sunset/cast/equip/frag_world.glb") as PackedScene
	var g_node := Node3D.new()
	var tactical_glb := str(LoadoutConfig.get_tactical_def(kind).wm_glb) if kind != "frag" else ""
	if ResourceLoader.exists(tactical_glb):
		g_node.add_child((load(tactical_glb) as PackedScene).instantiate())
	elif frag_world_scene != null:
		var fw := frag_world_scene.instantiate() as Node3D
		if fw != null:
			g_node.add_child(fw)
	elif shared_grenade_mesh != null:
		var fm := MeshInstance3D.new()
		fm.mesh = shared_grenade_mesh
		g_node.add_child(fm)
	add_child(g_node)
	g_node.global_position = from_pos
	var flat := target_pos - from_pos
	flat.y = 0.0
	var flight_t := clampf(flat.length() / 11.5, 0.55, 1.35)
	var vel := Vector3(flat.x / flight_t, (target_pos.y - from_pos.y + 0.5 * GRAVITY * flight_t * flight_t) / flight_t, flat.z / flight_t)
	# Exact MW3 frag_grenade_mp fuseTime = 3.5 s; track thrower team so friendly grenades never hurt teammates
	var g_team := thrower.team if thrower != null else 2
	grenades.append({"node": g_node, "vel": vel, "fuse": BotGear.FUSES[kind], "stuck": false, "thrower": thrower, "team": g_team, "kind": kind})


func _update_grenades(delta: float) -> void:
	var nearby := false
	for i in range(grenades.size() - 1, -1, -1):
		var g: Dictionary = grenades[i]
		var n: Node3D = g["node"]
		if not is_instance_valid(n):
			grenades.remove_at(i)
			continue
		g["fuse"] -= delta
		if not bool(g.get("stuck", false)):
			var vel: Vector3 = g["vel"]
			vel.y -= GRAVITY * delta
			var next_pos := n.global_position + vel * delta
			var q := PhysicsRayQueryParameters3D.create(n.global_position, next_pos, 1)
			q.exclude = player_clip_rids
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				n.global_position = hit.position + hit.normal * 0.06
				vel = vel.bounce(hit.normal) * 0.44
				if vel.length() > 1.8 and n.global_position.distance_to(actor.position) < 22.0:
					_play_sound("mw3_equip_bounce_earth", -8.0, randf_range(0.92, 1.10))
				if vel.length() < 0.8 and hit.normal.y > 0.7:
					g["stuck"] = true
					vel = Vector3.ZERO
			else:
				n.global_position = next_pos
				n.rotation.x += delta * 6.5
			g["vel"] = vel
		if n.global_position.distance_to(actor.position) <= 6.5:
			nearby = true
		if g["fuse"] <= 0.0:
			var blast_pos := n.global_position
			if g.get("kind", "frag") != "frag":
				gear.pop(g.kind, blast_pos, g.get("thrower"), int(g.team))
				n.queue_free()
				grenades.remove_at(i)
				continue
			_play_sound("mw3_equip_explode", -1.5, randf_range(0.94, 1.06))
			_play_sound("mw3_equip_explode_lfe", 0.5, 0.95)
			_blast_visual(blast_pos,"grenade")
			if online: online.effect(5,blast_pos)
			var g_team: int = int(g.get("team", 2))
			var tb: BotActor = g.get("thrower", null)
			# Damage opposing bots only (never teammates of the thrower)
			for bot in bots:
				if not bot.alive or not _are_enemies(g_team, bot.team):
					continue
				var bd := blast_pos.distance_to(bot.body.position + Vector3.UP * 0.9)
				if bd <= 6.5 and _has_blast_los(blast_pos, bot.body.position):
					var bdmg := int(round(lerpf(200.0, 75.0, clampf(bd / 6.5, 0.0, 1.0))))
					var push := (bot.body.position - blast_pos).normalized()
					_damage_bot(bot, perks.blast_on(bot, bdmg), false, tb, push, 8.5, blast_pos, false, "frag" if tb and not online else "")
			# Damage player only if thrown by an enemy (never by a teammate)
			var d := blast_pos.distance_to(actor.position + Vector3.UP * 0.6)
			if d <= 6.5 and _are_enemies(g_team, 1) and not player_dead and not killcam_active and _has_blast_los(blast_pos, actor.position):
				_bot_blast_hit(tb, perks.blast(lerpf(185.0, 55.0, d / 6.5)), blast_pos, "FRAG GRENADE")
			n.queue_free()
			grenades.remove_at(i)
	if grenade_warn != null:
		grenade_warn.visible = false
	_update_bo2_grenade_indicator(delta)


# An explosion of a bot's grenade or claymore reaches the player.
func _bot_blast_hit(bot: BotActor, amount: int, from: Vector3, label: String) -> void:
	if online and bot:
		online.bot_damage(bot.slot, -1, amount, false, false, "frag")
		return
	player_hp = maxi(0, player_hp - amount)
	player_hurt_timer = 0.45
	player_regen_delay = HEALTH_REGEN_DELAY
	player_regen_tick = 0.0
	_trigger_damage_indicator(from)
	if player_hp <= 0:
		_start_player_death(bot, label, false)
	else:
		tally.survived_blast()


func _update_bo2_grenade_indicator(delta: float) -> void:
	if grenade_ind_root == null:
		return
	if player_dead or killcam_active or pause_open:
		grenade_ind_root.visible = false
		return
	var vp := get_viewport().get_visible_rect().size
	var center := vp * 0.5
	# 1. Cooking a Frag Grenade in hand: BO2 blinking fuse warning right below the crosshair
	if equip_phase == "hold" and equip_active_slot == "lethal" and str(LoadoutConfig.get_lethal_def().get("key", "")) == "frag":
		var rem_fuse := maxf(0.0, 3.5 - equip_cook_time)
		grenade_ind_root.visible = true
		grenade_ind_icon.texture = hud_frag_tex
		if grenade_ind_ptr != null:
			grenade_ind_ptr.visible = false
		grenade_ind_root.position = center + Vector2(0.0, 58.0) - grenade_ind_root.size * 0.5
		var blink_hz := lerpf(26.0, 5.5, clampf(rem_fuse / 2.2, 0.0, 1.0))
		grenade_ind_pulse += delta * blink_hz
		var flash_on := sin(grenade_ind_pulse) > 0.0
		var urgent := rem_fuse < 1.6
		var col_h := Color(1.0, 0.18 if flash_on else 0.92, 0.14 if flash_on else 0.88, 1.0 if (not urgent or flash_on) else 0.25) if urgent else Color(1.0, 0.96, 0.92, 0.88)
		grenade_ind_icon.modulate = col_h
		var sc_h := (1.16 if flash_on else 0.96) if urgent else 1.0
		grenade_ind_root.scale = Vector2(sc_h, sc_h)
		return

	# 2. Nearby live grenades (enemy bot frags + live frag/semtex + tactical flash/concussion/emp; never C4/claymore/betty)
	var nearest_dist := 7.8
	var nearest_pos := Vector3.ZERO
	var nearest_fuse := 9.0
	var nearest_kind := "frag"
	var found := false
	for g in grenades:
		if not _are_enemies(int(g.get("team", 2)), 1):
			continue
		var gn: Node3D = g["node"]
		if not is_instance_valid(gn):
			continue
		var gd := gn.global_position.distance_to(actor.position + Vector3.UP * 0.6)
		if gd < nearest_dist:
			nearest_dist = gd
			nearest_pos = gn.global_position
			nearest_fuse = float(g.get("fuse", 3.5))
			nearest_kind = str(g.get("kind", "frag"))
			found = true
	for eq in active_equipment:
		var ek: String = str(eq.get("key", ""))
		if ek not in ["frag", "semtex", "flash", "concussion", "emp"]:
			continue
		var en: Node3D = eq["node"]
		if not is_instance_valid(en):
			continue
		var ed := en.global_position.distance_to(actor.position + Vector3.UP * 0.6)
		if ed < nearest_dist:
			nearest_dist = ed
			nearest_pos = en.global_position
			nearest_fuse = float(eq.get("fuse", 3.5))
			nearest_kind = ek
			found = true
	if not found:
		grenade_ind_root.visible = false
		return
	grenade_ind_root.visible = true
	match nearest_kind:
		"flash": grenade_ind_icon.texture = hud_flash_tex
		"concussion": grenade_ind_icon.texture = hud_stun_tex
		"emp": grenade_ind_icon.texture = hud_emp_tex
		_: grenade_ind_icon.texture = hud_frag_tex
	if grenade_ind_ptr != null:
		grenade_ind_ptr.visible = true
	var rel := actor.global_basis.inverse() * (nearest_pos - actor.position)
	var dir2 := Vector2(rel.x, rel.z)
	var ang := atan2(dir2.x, -dir2.y) if dir2.length_squared() > 0.0001 else 0.0
	var orbit_r := minf(vp.x, vp.y) * 0.16
	var ind_center := center + Vector2(sin(ang), -cos(ang)) * orbit_r
	grenade_ind_root.position = ind_center - grenade_ind_root.size * 0.5
	if grenade_ind_ptr != null:
		grenade_ind_ptr.rotation = ang
	var danger := clampf(1.0 - (nearest_dist / 7.8), 0.20, 1.0)
	var about_to_blow := nearest_fuse < 1.6
	var blink_rate := lerpf(26.0, 9.0, clampf(nearest_fuse / 1.6, 0.0, 1.0)) if about_to_blow else 6.0
	grenade_ind_pulse += delta * blink_rate
	var blink_on := sin(grenade_ind_pulse) > 0.0
	var col: Color
	if about_to_blow:
		col = Color(1.0, 0.16 if blink_on else 0.94, 0.12 if blink_on else 0.90, clampf(danger * 1.3, 0.45, 1.0) if blink_on else 0.22)
	elif nearest_dist < 4.5:
		col = Color(1.0, 0.35 if blink_on else 0.88, 0.28 if blink_on else 0.84, clampf(danger * 1.25, 0.40, 1.0))
	else:
		col = Color(1.0, 0.96, 0.92, clampf(danger * 1.15, 0.32, 0.95))
	grenade_ind_icon.modulate = col
	grenade_ind_ptr.modulate = col
	var sc := lerpf(0.92, 1.14, danger) * (1.10 if (about_to_blow and blink_on) else 1.0)
	grenade_ind_root.scale = Vector2(sc, sc)


func _toggle_bots() -> void:
	bots_enabled = not bots_enabled
	for bot in bots:
		bot.body.visible = bots_enabled
		bot.body.collision_layer = ENEMY_MASK if (bots_enabled and bot.alive) else 0
		if not bots_enabled:
			bot.muzzle.light_energy = 0.0
	if not bots_enabled:
		player_hp = 100
		player_hurt_timer = 0.0


func _update_bot_ragdoll(bot: BotActor, delta: float) -> void:
	if not bot.ragdoll_active:
		return
	bot.ragdoll_time += delta
	# Momentum knockback + gravity + floor friction sliding across Nuketown
	bot.ragdoll_vel.y -= GRAVITY * 1.15 * delta
	if bot.body.is_on_floor():
		var damp := maxf(0.0, 1.0 - delta * 6.5)
		bot.ragdoll_vel.x *= damp
		bot.ragdoll_vel.z *= damp
		bot.ragdoll_spin *= maxf(0.0, 1.0 - delta * 5.5)
	bot.body.velocity = bot.ragdoll_vel
	bot.body.move_and_slide()
	if bot.body.is_on_floor() and bot.ragdoll_vel.y < -1.5:
		# Subtle ragdoll thud bounce on impact
		bot.ragdoll_vel.y = -bot.ragdoll_vel.y * 0.18
	elif bot.body.is_on_floor():
		bot.ragdoll_vel.y = 0.0
	if absf(bot.ragdoll_spin) > 0.05 and bot.ragdoll_time < 0.75:
		bot.body.rotation.y += bot.ragdoll_spin * delta
	if bot.fall_pose != null:
		bot.fall_pose.elapsed = bot.ragdoll_time
	if bot.body.is_on_floor() and bot.ragdoll_time >= 0.75 and bot.ragdoll_vel.length_squared() < 0.01:
		bot.body.velocity = Vector3.ZERO
		bot.ragdoll_active = false
		_clear_pack_from_body(bot)


func _clear_pack_from_body(bot: BotActor) -> void:
	var pack := bot.scav_pack
	if not is_instance_valid(pack) or pack.is_queued_for_deletion(): return
	var feet := bot.body.global_position
	if feet.distance_to(pack.global_position) > 0.65: return
	var space := get_world_3d().direct_space_state
	var start := feet + Vector3.UP * 0.35
	for side in [bot.body.global_basis.x,-bot.body.global_basis.x,bot.body.global_basis.z,-bot.body.global_basis.z]:
		var end: Vector3 = start + side * 0.82
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,1)).is_empty(): continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(end,end-Vector3.UP*0.65,1))
		if hit.is_empty() or hit.normal.y < 0.75: continue
		pack.global_position = hit.position
		pack.quaternion = Quaternion(Vector3.UP,hit.normal)
		return


func _save_elimination(killer: BotActor, victim: BotActor) -> void:
	if not match_winner.is_empty() or not finale.is_empty():
		return
	var team := killer.team if killer else 1
	var key := ("allies" if team == 1 else "axis") if game_mode not in Party.SOLO else (killer.bot_name if killer else "you")
	if infection: key = infection.side_name(team)
	_record_killcam_frame()
	if killer == null:
		highlight.mark()
		replay_button.disabled = highlight.clip.is_empty()
	last_eliminations[key] = {
		"when":record_time,
		"frames":_recent_kc(highlight.BEFORE),
		"k":killer.slot if killer else -1, "v":victim.slot if victim else -1,
		"name":killer.bot_name if killer else Profile.display(),
		"weapon":slot_defs[active_weapon].key,
		"victim":victim.bot_name if victim else Profile.display(),
		"world":hands.track.duplicate() if killer else [] as Array[Dictionary],
		"notes":hands.notes.duplicate() if killer else [] as Array[Dictionary],
		"views":kc_views.get(killer.slot,[]).duplicate() if killer else [],
		"sound":LoadoutConfig.get_mw2_stats(REPLAY_WEAPONS[killer.replay_gun].key).get("fire_sound","wpn_an94_fire_npc") if killer else slot_stats[active_weapon].get("fire_sound","wpn_an94_fire_plr")
	}


var previous_replay_scale := -1.0

func _set_replay_scale(enabled: bool) -> void:
	var win := get_window()
	if previous_replay_scale > 0:
		win.scaling_3d_scale = previous_replay_scale
		previous_replay_scale = -1.0
	if enabled:
		var target := LoadoutConfig.replay_scale(win)
		if target < win.scaling_3d_scale:
			previous_replay_scale = win.scaling_3d_scale
			win.scaling_3d_scale = target

func _exit_tree() -> void:
	if game_mode in Party.MODES:
		LoadoutConfig.select_class(LoadoutConfig.active_class_idx)
	if original_step_limit > 0:
		Engine.max_physics_steps_per_frame = original_step_limit
	_set_replay_scale(false)
	_collect_models(true)
	Progress.save()
	if online: online.close()

func _check_result(delta: float) -> void:
	if finish_left > 0:
		finish_left = maxf(0,finish_left - delta)
		if finish_left > 0:
			return
	if match_winner.is_empty():
		if game_mode in Party.SOLO:
			var best := player_score if game_mode in Party.MODES else player_kills
			var winner := "you"
			for b in bots:
				var value := b.points if game_mode in Party.MODES else b.kills
				if value > best:
					winner = b.bot_name
					best = value
				elif value == best:
					winner = "draw"
			if game_mode == "chamber":
				var remaining := int(player_deaths < Party.LIVES)
				for b in bots:
					if b.deaths < Party.LIVES: remaining += 1
				if remaining <= 1: match_winner = winner
			elif (game_mode != "sticks" and best >= score_limit) or match_time_left <= 0:
				match_winner = winner
		elif infection:
			match_winner = infection.result()
		elif match_time_left <= 0 or maxi(allies_score,axis_score) >= score_limit:
			match_winner = "draw" if allies_score == axis_score else ("allies" if allies_score > axis_score else "axis")
	if match_winner.is_empty():
		return
	tally.match_over(match_winner)
	if solo_career and not solo_career.finished:
		solo_career.complete(player_kills,player_deaths,match_winner in ["allies","you"])
	var winner_clip: Dictionary = last_eliminations.get(side_name(1 if match_winner == "allies" else 2) if infection else match_winner, {"frames":[]})
	# Keep two seconds of normal gameplay after a fresh winning elimination.
	if finish_left < 0 and record_time - float(winner_clip.get("when",-10.0)) < 0.15:
		board.hide()
		finish_left = FINISH_SECONDS
		return
	if spectator:
		spectator.stop(self)
		spectator = null
	finale = winner_clip
	highlight.stop()
	if finale.get("k",-2) == -1 and not highlight.clip.is_empty():
		for node in find_children("*","AudioStreamPlayer",true,false) + find_children("*","AudioStreamPlayer3D",true,false):
			node.stop()
		clip_duration = highlight.play_clip()
	var result := "VICTORY" if match_winner in ["allies","you"] else ("DRAW" if match_winner == "draw" else "DEFEAT")
	board.final_title = result
	board.replay_name = "MATCH COMPLETE"
	if not finale.frames.is_empty():
		board.final_title += "     /     FINAL KILLCAM"
		board.replay_name = "%s     ›     %s" % [finale.name.to_upper(),finale.victim.to_upper()]
	_set_pause_open(false)
	match_hud.hide()
	board.show()
	if clip_duration > 0:
		return
	_set_replay_scale(not finale.frames.is_empty())
	cam.set_cull_mask_value(2,true)
	cam.fov = 72
	an94_node.hide()
	deagle_node.hide()
	if ls_tablet_open: _close_lightning_tablet(false)
	_cancel_streak_anim()
	equip_active_slot = ""
	equip_phase = ""
	for shown in equip_vm_nodes.values() + [knife_vm_node]:
		if is_instance_valid(shown): shown.hide()
	an94_node.hide()
	deagle_node.hide()
	if kc_vm:
		kc_vm.hide()
	if not finale.frames.is_empty():
		if finale.k >= 0:
			hands.begin(finale.frames[0].time)
			_replay_weapon(finale.frames[0].bots[finale.k])
			final_gun = kc_vm
			final_anim = kc_vm_anim
		else:
			for slot in slot_defs.size():
				if slot_defs[slot].key == finale.weapon:
					final_gun = an94_node if slot == 0 else deagle_node
					final_anim = an94_anim if slot == 0 else deagle_anim
		if final_gun:
			final_gun.show()
			final_gun.rotation = Vector3(0, PI * 0.5, 0)
			final_gun.position = Vector3.ZERO
		if final_anim and final_anim.has_animation("idle"):
			final_anim.play("idle")
	for b in bots:
		if b.nametag:
			b.nametag.hide()
		if b.fall_pose:
			b.fall_pose.active = false
		b.muzzle.light_energy = 0
	attach.clear()
	for group in [projectiles,embedded_bolts,tracers,fx_particles]:
		for item in group:
			if is_instance_valid(item.node):
				item.node.queue_free()
		group.clear()


func _play_final(delta: float) -> void:
	if results_left >= 0:
		results_left -= delta
		final_fade.color.a = 1.0 - smoothstep(0.0, 0.4, SCOREBOARD_SECONDS - results_left)
		if results_left <= 0:
			set_physics_process(false)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			LoadoutConfig.return_to_lobby = true
			if online: online.keep_lobby()
			elif solo_career: FindGame.again = {"mode":game_mode,"bots":true}
			get_tree().change_scene_to_file.call_deferred("res://sunset/main_menu.tscn")
		return
	var frames: Array = finale.frames
	var duration := clip_duration if clip_duration > 0 else _span(frames)
	var hold := 0.85 if clip_duration > 0 else (1.45 if not frames.is_empty() else 3.0)
	if final_elapsed < duration:
		var midpoint := final_elapsed + 0.5 * delta * highlight.final_rate(final_elapsed, duration)
		delta *= highlight.final_rate(midpoint, duration)
	final_elapsed += delta
	# Cover the switch back to live 3D, then reveal the results underneath.
	final_fade.color.a = smoothstep(hold - 0.65, hold, final_elapsed - duration)
	if clip_duration > 0:
		highlight.show_time(final_elapsed)
	board.progress = minf(1.0,final_elapsed / maxf(duration,0.001))
	if final_elapsed >= duration + hold:
		results_left = SCOREBOARD_SECONDS
		if clip_duration > 0:
			highlight.close_preview()
		board.final_title = ""
		board.queue_redraw()
		_show_scope(0.0)
		return
	if clip_duration > 0 or frames.is_empty():
		return
	var idx := _frame_at(frames,final_elapsed,final_frame)
	var frame: Dictionary = frames[idx]
	if finale.k >= 0:
		var shooter_pose: Dictionary = frame.bots[finale.k]
		_replay_weapon(shooter_pose)
		final_gun = kc_vm
		final_anim = kc_vm_anim
		var next_pose: Dictionary = frames[mini(idx+1,frames.size()-1)].bots[finale.k]
		var span := maxf(0.00001,frames[mini(idx+1,frames.size()-1)].time-frame.time)
		kc_track = finale.get("views",[])
		_replay_view(shooter_pose,next_pose,clampf((frames[0].time+final_elapsed-frame.time)/span,0,1),frames[0].time+minf(final_elapsed,duration))
		_replay_thermal(bots.map(func(b): return b.visual) + [$Player/Operator])
		_apply_ads_animation()
		hands.show_world(frames[0].time+minf(final_elapsed,duration),delta,finale.get("world",[] as Array[Dictionary]),finale.get("notes",[] as Array[Dictionary]))
		if _replay_knife(shooter_pose): hands.put_away()
		elif not hands.show_hands(shooter_pose,delta): _replay_locomotion(shooter_pose,delta)
	for event_index in range(final_frame+1,idx+1):
		var event_frame: Dictionary = frames[event_index]
		final_frame = event_index
		var fire_now: bool = event_frame.get("fired",false) if finale.k == -1 else event_frame.shots.any(func(shot): return shot.bot_slot == finale.k)
		if fire_now:
			if _replay_left(kc_fit if finale.k >= 0 else attach.slots[0 if final_anim == an94_anim else 1]):
				pass
			elif final_anim and final_anim.has_animation("fire"):
				final_anim.play("fire",0.02)
			kc_vm_fire_t = 0.28
			_play_sound(kc_sound if finale.k >= 0 else finale.sound,-5)
			kc_recoil = 0.022
	kc_recoil = move_toward(kc_recoil,0.0,delta * 0.19)
	if final_gun:
		final_gun.position.z = kc_recoil
	actor.position = frame.p_pos
	actor.rotation.y = frame.p_yaw
	actor.visible = finale.k != -1 and (frame.get("p_alive",true) or finale.v == -1)
	if body_anim and not (final_impact and finale.v == -1):
		_seek_recorded(body_anim,frame.p_anim,frame.p_time)
	for b in bots:
		var pose: Dictionary = frame.bots[b.slot]
		b.body.position = pose.pos
		b.body.rotation.y = pose.yaw
		b.body.visible = pose.alive and b.slot != finale.k
		if b.anim and not (final_impact and finale.v == b.slot):
			_seek_recorded(b.anim,pose.anim,pose.anim_time)
		b.muzzle.light_energy = 1.7 if pose.muzzle and not final_impact else 0.0
	var eye: Vector3 = frame.p_pos + Vector3.UP * frame.p_eye
	var target: Vector3 = eye - Vector3.UP * 0.24
	if finale.k >= 0:
		var shooter: Dictionary = frame.bots[finale.k]
		eye = shooter.pos + Vector3.UP * (1.08 if shooter.crouch else 1.57)
	if finale.v >= 0:
		var victim: Dictionary = frame.bots[finale.v]
		target = victim.pos + Vector3.UP * (0.85 if victim.crouch else 1.27)
	if finale.k < 0:
		cam.global_transform = frame.camera
		cam.fov = frame.fov
	if idx == frames.size()-1 and not final_impact:
		final_impact = true
		_spawn_blood_burst(target,(eye-target).normalized(),false,true)
		var ap: AnimationPlayer = body_anim if finale.v == -1 else bots[finale.v].anim
		if ap and ap.has_animation("death"):
			ap.play("death",0.04,0.75)
		elif finale.v >= 0:
			var victim_bot: BotActor = bots[finale.v]
			if victim_bot.fall_pose:
				victim_bot.fall_pose.active = true
				victim_bot.fall_pose.elapsed = 0
	if final_impact and finale.v >= 0 and bots[finale.v].fall_pose:
		bots[finale.v].fall_pose.elapsed = final_elapsed - duration
	_update_fx_particles(delta)
	_update_tracers(delta)


func _span(frames: Array) -> float:
	return 0.0 if frames.is_empty() else float(frames.back().time - frames.front().time)

func _frame_at(frames: Array,elapsed: float,last: int) -> int:
	var idx := maxi(last,0)
	while idx+1 < frames.size() and frames[idx+1].time <= frames[0].time + elapsed:
		idx += 1
	return idx

func _recent_kc(seconds: float) -> Array[Dictionary]:
	var start := 0
	while start < kc_frames.size() and kc_frames[start].time < record_time - seconds:
		start += 1
	return kc_frames.slice(start)

func _record_killcam_frame() -> void:
	if not bots_enabled or (killcam_active and not online) or prematch_active:
		return
	hands.record(get_physics_process_delta_time())
	var bot_snaps: Array[Dictionary] = []
	for b in bots:
		var eye := b.body.position + Vector3.UP * (b.replay_eye if online else (1.02 if b.crouch else 1.45))
		var pov := Transform3D(Basis.from_euler(Vector3(b.aim_pitch,b.body.rotation.y,0)),eye)
		for event in kc_pending_shots:
			if event.bot_slot == b.slot and event.start.distance_squared_to(event.end) > 0.0001:
				pov = Transform3D(Basis.IDENTITY,event.start).looking_at(event.end,Vector3.UP)
		bot_snaps.append({
			"gun":b.replay_gun,
			"bits":b.replay_bits | (6 if b.melee_timer > 0.0 else 0), # both of these mean the knife
			"camera":pov,
			"anim_time":b.anim.current_animation_position if b.anim and b.anim.is_playing() else 0.0,
			"pos": b.body.position,
			"yaw": b.body.rotation.y,
			"pitch": b.aim_pitch,
			"crouch": b.crouch,
			"alive": b.alive,
			"ads": (b.replay_bits & 1) != 0 if online else b.ads,
			"aim": b.aim,
			"firing": (b.shoot_timer > 0.0 or b.burst_left > 0),
			"muzzle": b.muzzle_timer > 0.0,
			"anim": b.current_anim,
			"hand": hands.of(b),
		})
	var p_anim_cur: String = String(body_anim.current_animation) if body_anim != null else "stand_alert"
	kc_frames.append({
		"time": record_time,
		"camera": cam.global_transform,
		"fov": cam.fov,
		"p_time":body_anim.current_animation_position if body_anim and body_anim.is_playing() else 0.0,
		"fired": recorded_fire,
		"p_pos": actor.position,
		"p_alive": not player_dead and not killcam_active,
		"p_yaw": actor.rotation.y,
		"p_vel": actor.get_real_velocity(),
		"p_eye": eye_height,
		"p_stance": stance,
		"p_sprint": sprinting,
		"p_ads": ads_held,
		"p_floor": floor_grace > 0.0,
		"p_anim": p_anim_cur,
		"bots": bot_snaps,
		"shots": kc_pending_shots.duplicate(),
	})
	recorded_fire = false
	kc_pending_shots.clear()
	while kc_frames.size() > KC_MAX_FRAMES:
		kc_frames.pop_front()


func _start_player_death(killer_bot: BotActor, weapon_name: String, headshot: bool) -> void:
	if player_dead or killcam_active or not match_winner.is_empty():
		return
	if not online: player_deaths += 1
	if solo_career: solo_career.add(slot_defs[active_weapon].key,"deaths",1)
	if killer_bot != null and not online:
		_save_elimination(killer_bot,null)
		if game_mode in Party.MODES:
			_party_kill(killer_bot,null,"melee" if weapon_name=="MELEE" else str(LoadoutConfig.get_weapon_def(weapon_name).key))
	player_dead = true
	kc_death_time = record_time
	if not online: drops.spawn(_held_gun(active_weapon), actor.position)
	_sync_third_person_weapon()
	actor.collision_layer = 0
	_detach_bolts(null)
	current_killstreak = 0
	gun_killstreak = 0
	perks.player_died()
	tally.died(killer_bot)
	if killer_bot: perks.bot_scored(killer_bot)
	if ls_tablet_open:
		_close_lightning_tablet(false)
	_cancel_streak_anim()
	_update_killstreak_hud()
	concuss_timer = 0.0
	concuss_flash_timer = 0.0
	_clear_player_equipment()
	waiting_after_replay = false
	death_timer = KC_DEATH_DELAY
	death_killer = killer_bot
	if killer_bot:
		_request_model(REPLAY_WEAPONS[killer_bot.replay_gun].glb)
	death_killer_pos = killer_bot.body.position if killer_bot != null else actor.position + actor.global_basis.z * 4.0
	death_weapon_name = weapon_name
	death_headshot = headshot
	if reloading:
		_cancel_reload()
	ads_toggled = false
	ads_held = false
	ads_alpha = 0.0
	sprinting = false
	swapping = false
	if sniper_scope_overlay != null:
		sniper_scope_overlay.visible = false
	var kname := killer_bot.bot_name if (killer_bot != null and not killer_bot.bot_name.is_empty()) else "ENEMY"
	if killer_bot != null and not online:
		if game_mode not in Party.MODES: killer_bot.points += 150 if headshot else 100
		killer_bot.kills += 1
		if game_mode == "ffa" and killer_bot.kills >= score_limit:
			match_winner = killer_bot.bot_name
		if game_mode == "tdm" and bot_vm != null and mode_ent_id >= 0:
			bot_vm.execute("bo2_modes", "on_kill_scored", [killer_bot.team], mode_ent_id)
			bot_vm.tick(0.0)
			allies_score = int(bot_vm.get_field(mode_ent_id, "allies_score"))
			axis_score = int(bot_vm.get_field(mode_ent_id, "axis_score"))
			var mw_d := str(bot_vm.get_field(mode_ent_id, "match_winner"))
			if not mw_d.is_empty() and match_winner.is_empty():
				match_winner = mw_d
	if not online: killfeed.kill(_feed_name(killer_bot), _feed_name(null, true), _cause_of(weapon_name), headshot)
	_record_spawn_death(actor.position, 1)
	if infection: infection.died(null,killer_bot,killer_bot != null)
	if kc_death_banner != null and kc_death_banner_label != null:
		kc_death_banner_label.text = "KILLED BY %s  •  %s%s" % [kname.to_upper(), weapon_name, " (HEADSHOT)" if headshot else ""]
		kc_death_banner.visible = true
	if body_anim != null and body_anim.has_animation("death"):
		body_anim.play("death", 0.06)
	# _save_elimination already recorded the lethal frame and shot.

# The bodies of the killcam get their weapons one after another while the camera falls.
func _dress_replay(i: int) -> void:
	_replay_model(i)
	var pose: Dictionary = kc_frames[-1].bots[i]
	Online.equip_model(self,kc_equipped,i,kc_rigs[i],pose.gun,int(pose.bits)>>26&31,REPLAY_WEAPONS,int(pose.bits)>>16&1023)


func _update_player_death(delta: float) -> void:
	death_timer -= delta
	_update_tracers(delta)
	_update_fx_particles(delta)
	_update_scavenger_packs(delta)
	_update_bots(delta)
	if online: _update_cars(delta)
	if online: _record_killcam_frame()
	_update_streak_world(delta)
	perks.fly_on(delta)
	if waiting_after_replay: return
	if death_killer and kc_frames: _dress_replay(Engine.get_physics_frames() % bots.size())
	# Drop camera smoothly & turn to face the killer (BO2 death cam)
	var t := clampf(1.0 - (death_timer / KC_DEATH_DELAY), 0.0, 1.0)
	var drop_eye := lerpf(eye_height, 0.42, t * t)
	var look_tgt := (death_killer.body.position if (death_killer != null and death_killer.alive) else death_killer_pos) + Vector3.UP * 1.25
	cam.position = actor.position + Vector3.UP * drop_eye
	if cam.position.distance_to(look_tgt) > 0.2:
		var target_xf := cam.global_transform.looking_at(look_tgt, Vector3.UP)
		cam.global_transform = cam.global_transform.interpolate_with(target_xf, minf(delta * 5.0, 1.0))
	cam.rotation.z = lerpf(cam.rotation.z, 0.24, minf(delta * 5.0, 1.0))
	if an94_node != null:
		an94_node.visible = false
	if deagle_node != null:
		deagle_node.visible = false
	for k in equip_vm_nodes.keys():
		if is_instance_valid(equip_vm_nodes[k]):
			(equip_vm_nodes[k] as Node3D).visible = false
	equip_active_slot = ""
	equip_phase = ""
	if hurt_overlay != null:
		hurt_overlay.modulate.a = lerpf(0.75, 0.35, t)
	if death_timer <= 0.0 and match_winner.is_empty() and not waiting_after_replay:
		if kc_death_banner != null:
			kc_death_banner.visible = false
		if death_killer != null and _span(_death_frames(3.0)) >= 0.25:
			_begin_killcam()
		else:
			_end_killcam_and_respawn()


const REPLAY_WEAPONS := LoadoutConfig.PRIMARY_WEAPONS + LoadoutConfig.SECONDARY_WEAPONS
var kc_weapon_id := -1
var kc_camo := 0
var kc_sound := ""

var kc_code := 0
var kc_stats := {}
var kc_fit := {}

func _ensure_killcam_viewmodel(gun := 0, camo := 0, code := 0) -> void:
	if gun < 0 or gun >= REPLAY_WEAPONS.size():
		gun = 0
	if kc_vm != null and kc_weapon_id == gun and kc_camo == camo and kc_code == code:
		return
	var def: Dictionary = REPLAY_WEAPONS[gun]
	var kc_ps := load(def.glb) as PackedScene
	if kc_ps == null:
		return
	if kc_vm:
		kc_vm.hide()
		kc_vm.queue_free()
		kc_vm_muzzle.queue_free()
	kc_vm_ads_cache.clear()
	kc_weapon_id = gun
	kc_camo = camo
	kc_code = code
	kc_stats = AttachmentPlay.seen_stats(def.key, code)
	kc_sound = kc_stats.get("fire_sound","weap_deserteagle_slst_2" if def.key == "deagle" else "wpn_an94_fire_plr")
	kc_vm_fire_t = 0.0
	kc_vm_ads = 0.0
	kc_vm = kc_ps.instantiate() as Node3D
	kc_vm.name = "Killcam_" + str(def.key)
	kc_vm.position = Vector3.ZERO
	kc_vm.rotation_degrees = Vector3(0, 90, 0)
	cam.add_child(kc_vm)
	var seen := AttachmentPlay.unpack(def.key, code)
	var seen_anim := kc_vm.find_child("AnimationPlayer", true, false) as AnimationPlayer
	kc_fit = AttachmentPlay.Parts.fit(kc_vm, seen_anim, def.key, seen.fitted)
	if kc_fit:
		seen_anim.remove_animation_library("")
		seen_anim.add_animation_library("", kc_fit.sets[AttachmentPlay.Parts.mode_name(seen.under, seen.flipped)])
		_prepare_clips(kc_vm, seen_anim)
		if kc_fit.has("left"):
			_prepare_clips(kc_fit.left.model, kc_fit.left.hand)
	for mesh in kc_vm.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		if mi == null:
			continue
		if not str(kc_stats.get("thermal", "")).is_empty():
			mi.layers = 1 << (AttachmentPlay.GUN_LAYER - 1)
		if mi.has_meta("attachment"):
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 3
		var mn: String = mi.name.to_lower()
		if "silencer" in mn or "suppressor" in mn or "knife" in mn or "bolo" in mn or "usp" in mn:
			mi.visible = false
	Camo.paint(kc_vm, def.camo_filter, LoadoutConfig.camo_at(camo))
	kc_vm_anim = kc_vm.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if kc_vm_anim != null:
		kc_vm_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
		_sanitize_zero_scales(kc_vm, kc_vm_anim)
		var kskels := kc_vm.find_children("*", "Skeleton3D", true, false)
		var kskel: Skeleton3D = (kskels[0] as Skeleton3D) if not kskels.is_empty() else null
		if kskel != null and kc_vm_anim.has_animation("ads_up"):
			var ku_a := kc_vm_anim.get_animation("ads_up")
			var ku_t := _extract_ads_tracks(ku_a, kskel)
			var rb_list: Array[Dictionary] = []
			var seen_b := {}
			for tr in ku_t:
				var bi: int = int(tr["bone"])
				if not seen_b.has(bi):
					seen_b[bi] = true
					var rp := kskel.get_bone_rest(bi)
					rb_list.append({"bone": bi, "pos": rp.origin, "rot": rp.basis.get_rotation_quaternion()})
			kc_vm_ads_cache = {"skel": kskel, "up_anim": ku_a, "up_tracks": ku_t, "rest_bones": rb_list}
	kc_vm_muzzle = OmniLight3D.new()
	kc_vm_muzzle.light_color = Color(1.0, 0.78, 0.38)
	kc_vm_muzzle.omni_range = 4.5
	kc_vm_muzzle.light_energy = 0.0
	kc_vm_muzzle.position = Vector3(0.06, -0.04, -0.58)
	cam.add_child(kc_vm_muzzle)


func _replay_weapon(pose: Dictionary) -> void:
	_ensure_killcam_viewmodel(int(pose.get("gun",0)), int(pose.get("bits",0)) >> 26 & 31, int(pose.get("bits",0)) >> 16 & 1023)

func _replay_thermal(bodies: Array) -> void:
	var kind := str(kc_stats.get("thermal", "")) if kc_vm_ads > 0.85 else ""
	attach.show_thermal(kind, cam.fov, kc_fit.get("screens", []), bodies)
	var shade := clampf((kc_vm_ads-0.88)/0.12,0.0,1.0) if _scoped_gun() and kc_vm_ads >= 0.9 and not kc_knife else 0.0
	_show_scope(shade)
	if kc_vm:
		kc_vm.visible = kind != "full" and shade <= 0.0

# Replay visuals never rewind physics bodies or AI.
func _replay_model(index: int) -> Node3D:
	while kc_models.size() <= index:
		var model := (load(BOT_SCENE_PATH) as PackedScene).instantiate() as Node3D
		model.process_mode = Node.PROCESS_MODE_DISABLED
		model.hide()
		add_child(model)
		var anim := model.find_child("AnimationPlayer",true,false) as AnimationPlayer
		if anim:
			_sanitize_zero_scales(model,anim)
			_configure_body_loops(anim)
		kc_rigs.append({"body":model,"skel":model.find_child("Skeleton3D",true,false),"sound":null})
		kc_models.append(model)
		kc_anims.append(anim)
	return kc_models[index]

# The last seconds of this life, without the death camera.
func _death_frames(seconds: float) -> Array[Dictionary]:
	var from := maxf(kc_life_time,kc_death_time - seconds)
	return kc_frames.filter(func(f): return f.time >= from and f.time <= kc_death_time + 0.001)


# The killer's eyes: where they looked, how far they aimed and their zoom.
func _replay_view(kb0: Dictionary, kb1: Dictionary, frac: float, at: float) -> void:
	var view := view_at(kc_track,at)
	if view:
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(view.pitch,view.yaw,0)),view.eye)
		kc_vm_ads = view.aim
	else:
		cam.global_transform = kb0.camera.interpolate_with(kb1.camera,frac)
		kc_vm_ads = lerpf(kb0.get("aim",float(kb0.ads)),kb1.get("aim",float(kb1.ads)),frac)
	cam.fov = view.fov if view.get("fov",0.0) >= 1.0 else _gun_fov()


func _scoped_gun() -> bool:
	return (kc_stats.get("is_sniper",false) and not kc_stats.get("open_sight",false)) or str(kc_stats.get("thermal","")) == "full"


# The view through the sights of somebody who does not send it, such as a bot.
func _gun_fov() -> float:
	if _scoped_gun() and kc_vm_ads >= 0.9:
		return 22.0 if kc_stats.get("is_sniper",false) else 15.0
	var zoom := clampf(float(kc_stats.get("ads_zoom_fov",50.0)),20.0,68.0)
	return lerpf(70.0,70.0 * zoom / HIP_FOV,smoothstep(0.0,1.0,kc_vm_ads))


# The scope picture in a replay, as the shooter saw it.
func _show_scope(shade: float) -> void:
	if sniper_scope_overlay == null: return
	sniper_scope_overlay.visible = shade > 0.0
	if shade <= 0.0: return
	if not finale.is_empty() and sniper_scope_overlay.get_parent() is not CanvasLayer:
		var layer := CanvasLayer.new() # the rest of the HUD is hidden by now
		layer.layer = 0
		add_child(layer)
		sniper_scope_overlay.reparent(layer,false)
		sniper_scope_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var path := str(kc_stats.get("scope_reticle",""))
	if path.is_empty() and str(kc_stats.get("thermal","")) == "full": path = "res://assets/hud/scopes/scope_mw2_thermal.png"
	if path.is_empty() or not ResourceLoader.exists(path): path = "res://assets/hud/scopes/scope_m40a3.png"
	if path != _scope_tex_active_path:
		_scope_tex_active_path = path
		sniper_scope_tex.texture = load(path)
	var vp := get_viewport().get_visible_rect().size
	var sq := minf(vp.x,vp.y) * 1.04
	var side := maxf(0.0,(vp.x-sq)*0.5)
	sniper_scope_tex.position = Vector2(side,(vp.y-sq)*0.5)
	sniper_scope_tex.size = Vector2(sq,sq)
	sniper_bar_l.position = Vector2(-32.0,-32.0)
	sniper_bar_l.size = Vector2(side+36.0,vp.y+64.0)
	sniper_bar_r.position = Vector2(side+sq-4.0,-32.0)
	sniper_bar_r.size = Vector2(side+64.0,vp.y+64.0)
	sniper_scope_overlay.modulate.a = shade


func _begin_killcam() -> void:
	killcam_active = true
	_sync_third_person_weapon()
	_set_replay_scale(true)
	kc_death_played = false
	kc_hold_timer = 0.0
	kc_recoil = 0.0
	kc_last_int_frame = -1
	kc_saved_third = third
	# Leave time before the server's 4.5 s respawn for the impact.
	var duration := 2.85 if online else 3.0
	kc_play_frames = _death_frames(duration)
	kc_track = kc_views.get(death_killer.slot,[]).duplicate()
	kc_cursor = 0.0
	if kc_play_frames: hands.begin(kc_play_frames[0].time)
	kc_operator_origin = $Player/Operator.transform
	for b in bots:
		b.visual.hide()
		if b.nametag: b.nametag.hide()
	# Show player's own 3rd-person Operator body during killcam so you see yourself moving & getting eliminated!
	cam.set_cull_mask_value(2, true)
	if an94_node != null:
		an94_node.visible = false
	if deagle_node != null:
		deagle_node.visible = false
	if not kc_play_frames.is_empty():
		_replay_weapon(kc_play_frames[0].bots[death_killer.slot])
	if kc_vm != null:
		kc_vm.visible = true
		kc_vm.position = Vector3.ZERO
		kc_vm.rotation_degrees = Vector3(0, 90, 0)
		kc_vm_ads = 0.0
		kc_vm_fire_t = 0.0
		kc_vm_muzzle_t = 0.0
		if kc_vm_anim != null and kc_vm_anim.has_animation("idle"):
			kc_vm_anim.play("idle", 0.02)
	if crosshair != null:
		crosshair.visible = false
	if hurt_overlay != null:
		hurt_overlay.modulate.a = 0.0
	if kc_hud_root != null:
		var kname := death_killer.bot_name.to_upper() if (death_killer != null and not death_killer.bot_name.is_empty()) else "ENEMY"
		var is_ai: bool = (not online) or (death_killer != null and online.is_bot_slot(death_killer.slot))
		kc_killer_label.text = ("KILLED BY  [BOT] %s" if is_ai else "KILLED BY  %s") % kname
		kc_weapon_label.text = "%s%s" % [death_weapon_name, "  •  HEADSHOT" if death_headshot else "  •  KILLCAM"]
		kc_hud_root.visible = true
		if kc_you_marker != null:
			kc_you_marker.visible = true


func _seek_recorded(anim: AnimationPlayer,clip: String,at: float) -> void:
	if clip.is_empty() or not anim.has_animation(clip):
		return
	if anim.current_animation != clip:
		anim.play(clip,0.0)
	anim.seek(at,true,true)

func _span_to(idx: int) -> float:
	return kc_play_frames[idx].time - kc_play_frames[0].time

# Recordings do not say which hand fired, so an akimbo pair takes turns.
var replay_turn := false

func _replay_left(guns: Dictionary) -> bool:
	if not guns.has("left"):
		return false
	replay_turn = not replay_turn
	if replay_turn:
		guns.left.shoot()
	return replay_turn

# The killer's knife in a replay.
var kc_knife := false

func _replay_knife(pose: Dictionary) -> bool:
	var on := (int(pose.get("bits", 0)) & 6) == 6
	if on:
		_ensure_knife_vm()
		if not kc_knife:
			_play_sound("mw2_melee_h2h_knife_swing1", -3.5)
			knife_vm_anim.stop()
			knife_vm_anim.play("slice", 0.0, knife_vm_anim.get_animation("slice").length / BOT_SWING)
		knife_vm_node.show()
		kc_vm.hide()
	elif kc_knife:
		_put_replay_knife_away()
		kc_vm.show()
	kc_knife = on
	return on


func _put_replay_knife_away() -> void:
	if kc_knife and knife_vm_node:
		knife_vm_node.hide()
	kc_knife = false


func _replay_locomotion(pose: Dictionary, delta: float) -> void:
	kc_vm_fire_t = maxf(0.0,kc_vm_fire_t - delta)
	if not kc_vm_anim or kc_vm_fire_t > 0: return
	var flags := int(pose.get("bits",0))
	var clip := "idle"
	if (flags & 4) and kc_vm_anim.has_animation("reload"):
		clip = "reload"
	elif (flags & 2) and not pose.ads and kc_vm_anim.has_animation("sprint"):
		clip = "sprint"
	if kc_vm_anim.has_animation(clip) and kc_vm_anim.current_animation != clip:
		kc_vm_anim.play(clip,0.08)

func _update_killcam(delta: float) -> void:
	if kc_play_frames.is_empty() or death_killer == null:
		_end_killcam_and_respawn()
		return
	var total := kc_play_frames.size()
	var duration := _span(kc_play_frames)
	# The host continues simulating bots while watching a recording.
	if online:
		_update_bots(delta)
		_update_cars(delta)
		_update_streak_world(delta)
		perks.fly_on(delta)
		_record_killcam_frame()
	kc_pending_shots.clear()
	_update_scavenger_packs(delta)
	# Use recorded timestamps at 1x. Only _play_final retimes playback.
	_update_tracers(delta)
	_update_fx_particles(delta)
	kc_cursor = minf(kc_cursor + delta,duration)
	var idx := _frame_at(kc_play_frames,kc_cursor,kc_last_int_frame)
	var next_idx := mini(idx+1,total-1)
	var frac := 0.0
	if idx != next_idx:
		frac = clampf((kc_cursor - _span_to(idx)) / maxf(0.00001,_span_to(next_idx)-_span_to(idx)),0,1)
	var f0: Dictionary = kc_play_frames[idx]
	var f1: Dictionary = kc_play_frames[next_idx]

	# Replay player's 3P Operator body at recorded position/yaw AND true velocity-driven locomotion animation!
	var p_pos: Vector3 = (f0["p_pos"] as Vector3).lerp(f1["p_pos"] as Vector3, frac)
	var p_yaw: float = lerp_angle(float(f0["p_yaw"]), float(f1["p_yaw"]), frac)
	$Player/Operator.global_transform = Transform3D(Basis(Vector3.UP,p_yaw),p_pos) * kc_operator_origin
	if body_anim != null:
		body_anim.speed_scale = 1.0
	if idx == total - 1 and not kc_death_played:
		kc_death_played = true
		if body_anim != null and body_anim.has_animation("death"):
			body_anim.play("death", 0.05)
		_spawn_blood_burst(p_pos + Vector3.UP * (float(f0["p_eye"]) * (0.95 if death_headshot else 0.75)), (p_pos - cam.position).normalized(), death_headshot, true)
	elif not kc_death_played and body_anim != null:
		_seek_recorded(body_anim,f0.p_anim,f0.p_time)

	# Replay all other bots at their recorded poses AND recorded animations
	var b0_arr: Array = f0["bots"]
	var b1_arr: Array = f1["bots"]
	var kslot := death_killer.slot
	for bi in mini(bots.size(), mini(b0_arr.size(), b1_arr.size())):
		var b0: Dictionary = b0_arr[bi]
		var b1: Dictionary = b1_arr[bi]
		if bi == kslot or not b0.alive:
			if bi < kc_models.size(): kc_models[bi].hide()
			continue
		var model := _replay_model(bi)
		model.position = (b0.pos as Vector3).lerp(b1.pos,frac)
		model.rotation.y = lerp_angle(b0.yaw,b1.yaw,frac) + PI * 0.5
		model.show()
		Online.equip_model(self,kc_equipped,bi,kc_rigs[bi],b0.gun,int(b0.bits)>>26&31,REPLAY_WEAPONS,int(b0.bits)>>16&1023)
		if kc_anims[bi]:
			_seek_recorded(kc_anims[bi],b0.anim if not b0.anim.is_empty() else "stand_alert",b0.anim_time)

	if kslot < b0_arr.size() and kslot < b1_arr.size():
		var kb0: Dictionary = b0_arr[kslot]
		var kb1: Dictionary = b1_arr[kslot]
		var k_ads: bool = kb0.ads
		kc_recoil = move_toward(kc_recoil, 0.0, delta * 0.14)
		_replay_weapon(kb0)
		_replay_view(kb0,kb1,frac,kc_play_frames[0].time + kc_cursor)
		_replay_thermal(kc_models + [$Player/Operator])
		hands.show_world(kc_play_frames[0].time + kc_cursor,delta,hands.track,hands.notes)
		if _replay_knife(kb0):
			hands.put_away()
		elif hands.show_hands(kb0,delta):
			kc_vm_fire_t = 0.0
		elif online:
			_replay_locomotion(kb0,delta)
		else:
			kc_vm_fire_t = maxf(0.0,kc_vm_fire_t-delta)
		kc_vm_muzzle_t = maxf(0.0, kc_vm_muzzle_t - delta)
		if kc_vm != null:
			kc_vm.position = Vector3(0.0, 0.0, kc_recoil * 0.05)
			kc_vm.rotation = Vector3(0.0, PI * 0.5, kc_recoil * 0.10)
			if kc_vm_anim != null:
				kc_vm_anim.speed_scale = 1.0
				if not online and kc_vm_fire_t <= 0.0 and not hands.acting:
					var k_spd := (kb1["pos"] as Vector3).distance_to(kb0["pos"] as Vector3) / maxf(0.00001, f1.time - f0.time)
					var kc_clip := "sprint" if (k_spd > 4.2 and not k_ads and kc_vm_anim.has_animation("sprint")) else "idle"
					if kc_vm_anim.has_animation(kc_clip) and kc_vm_anim.current_animation != kc_clip:
						kc_vm_anim.play(kc_clip, 0.08)
		if kc_vm_muzzle != null:
			kc_vm_muzzle.light_energy = 4.5 if kc_vm_muzzle_t > 0.0 else 0.0

	# Replay recorded shots (audio + tracers + hitmarker on hits!)
	if idx > kc_last_int_frame:
		for fi in range(maxi(kc_last_int_frame + 1, 0), idx + 1):
			var sh_list: Array = kc_play_frames[fi].get("shots", [])
			for sh in sh_list:
				var s_slot := int(sh.get("bot_slot", -1))
				if s_slot == kslot:
					var kp := 1.0
					_play_sound(kc_sound, -4.0, kp)
					kc_recoil = minf(kc_recoil + 0.009, 0.022)
					kc_vm_fire_t = 0.28
					kc_vm_muzzle_t = 0.0 if kc_stats.get("silenced", false) else 0.065
					if _replay_left(kc_fit):
						pass
					elif kc_vm_anim != null:
						var fc := "ads_fire" if (kc_vm_ads > 0.3 and kc_vm_anim.has_animation("ads_fire")) else "fire"
						if kc_vm_anim.has_animation(fc):
							kc_vm_anim.play(fc, 0.01)
							kc_vm_anim.seek(0.0, true)
					if impact_spark_tex != null and shared_spark_mat != null:
						var mf := Sprite3D.new()
						mf.texture = impact_spark_tex
						mf.billboard = BaseMaterial3D.BILLBOARD_ENABLED
						mf.pixel_size = 0.0024
						mf.material_override = shared_spark_mat
						mf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						add_child(mf)
						mf.global_position = cam.global_position + (-cam.global_basis.z) * 0.65 - cam.global_basis.y * 0.03
						tracers.append({"node": mf, "ttl": 0.05})
					if bool(sh.get("hit_player", false)):
						hitmarker_max_t = 0.20
						hitmarker_timer = 0.16
						_play_sound("cod_hitmarker", -12.0, 1.0)
						if hitmarker != null:
							hitmarker.modulate = Color(1.0, 0.16, 0.14, 1.0) if (fi >= total - 4) else Color(1.0, 1.0, 1.0, 1.0)
				var s_start: Vector3 = (cam.global_position + (-cam.global_basis.z) * 0.65 - cam.global_basis.y * 0.04) if s_slot == kslot else (sh["start"] as Vector3)
				var s_end: Vector3 = sh["end"]
				var slen := s_start.distance_to(s_end)
				if slen > 0.4 and shared_tracer_mesh != null:
					var beam := MeshInstance3D.new()
					beam.mesh = shared_tracer_mesh
					beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(beam)
					beam.global_position = s_start.lerp(s_end, 0.5)
					beam.look_at(s_end, Vector3.UP)
					beam.scale = Vector3(1.0, 1.0, minf(slen, 28.0))
					tracers.append({"node": beam, "ttl": 0.07})
		kc_last_int_frame = idx

	# Project floating "YOU" marker over victim's head
	if kc_you_marker != null:
		var head_w := p_pos + Vector3.UP * (float(f0["p_eye"]) + 0.28)
		if not cam.is_position_behind(head_w):
			kc_you_marker.visible = true
			kc_you_marker.position = cam.unproject_position(head_w)
		else:
			kc_you_marker.visible = false

	# Update killcam progress bar
	if kc_progress_bar != null:
		var vp_w := get_viewport().get_visible_rect().size.x
		kc_progress_bar.size.x = vp_w * clampf(kc_cursor / maxf(duration,0.001), 0.0, 1.0)
	if hitmarker_timer > 0.0:
		hitmarker_timer = maxf(0.0, hitmarker_timer - delta)
		if hitmarker != null:
			hitmarker.visible = true
	elif hitmarker != null:
		hitmarker.visible = false

	if idx >= total - 1:
		kc_hold_timer += delta
		if kc_hold_timer >= 0.55:
			_end_killcam_and_respawn()


func _end_killcam_and_respawn() -> void:
	if _eliminated(): return
	if killcam_active:
		$Player/Operator.transform = kc_operator_origin
		for model in kc_models: model.hide()
		_put_replay_knife_away()
		hands.end()
		for b in bots:
			b.visual.show()
			if b.nametag: b.nametag.visible = b.alive
	var waiting_online_respawn := online != null and not online.applying and player_hp <= 0
	waiting_after_replay = waiting_online_respawn
	player_dead = waiting_online_respawn
	killcam_active = false
	_set_replay_scale(false)
	if not waiting_online_respawn:
		death_killer = null
		kc_life_time = record_time
	kc_play_frames.clear()
	kc_pending_shots.clear()
	if kc_hud_root != null:
		kc_hud_root.visible = false
	_show_scope(0.0)
	if kc_vm != null:
		kc_vm.visible = false
	if kc_vm_muzzle != null:
		kc_vm_muzzle.light_energy = 0.0
	if kc_death_banner != null:
		kc_death_banner.visible = false
	if kc_you_marker != null:
		kc_you_marker.visible = false
	if crosshair != null:
		crosshair.visible = not waiting_online_respawn
	if body_anim != null:
		body_anim.speed_scale = 1.0
		if not waiting_online_respawn and body_anim.has_animation("stand_alert"):
			body_anim.play("stand_alert", 0.05)
	for b in bots:
		if b.anim != null:
			b.anim.speed_scale = 1.0
	if waiting_online_respawn:
		online.ask_respawn()
		cam.set_cull_mask_value(2,false)
		cam.fov = player_fov
		cam.position = actor.position + Vector3.UP * eye_height
		cam.rotation = Vector3(0,actor.rotation.y,0)
		if kc_death_banner:
			kc_death_banner_label.text = "RESPAWNING…"
			kc_death_banner.show()
	else:
		reset_player(false)


func _respawn_online_bot(bot: BotActor) -> void:
	var sp := _pick_respawn(bot.last_spawn, bot)
	bot.last_spawn = int(sp["idx"])
	bot.body.position = sp["pos"]
	bot.body.rotation.y = float(sp["yaw"])
	bot.body.reset_physics_interpolation()
	bot.body.velocity = Vector3.ZERO
	bot.prev_pos = bot.body.position
	bot.nav_repath_timer = 0.0
	bot.burst_left = 0
	bot.reload_timer = 0.0
	bot.ammo = _bot_clip(bot)
	bot.current_anim = ""
	if bot.anim != null and bot.anim.has_animation("stand_alert"):
		bot.anim.play("stand_alert", 0.05)


var roam_spots: Array[Vector3] = []
const RAID_SIDES := [[13.0, 13.0, 1.0], [-25.0, -25.0, -13.0]] # z: where to cross the street. The two halves mostly pass each other.

# With no enemy known a bot walks from place to place. In Team Deathmatch half of the walks end in the enemy's yard or house.
func _roam(bot: BotActor) -> Vector3:
	if bot.roam_life != bot.deaths:
		bot.roam_life = bot.deaths
		bot.roam_time = 0.0
		bot.home = 1.0 if bot.body.position.x > 0.0 else -1.0
	if bot.raid != 0.0 and bot.roam_time > 0.0 and bot.body.position.x * bot.home > -4.0:
		return Vector3(-6.0 * bot.home, -1.55, bot.raid)
	var gap := bot.roam_to - bot.body.position
	if bot.roam_time > 0.0 and Vector2(gap.x, gap.z).length() > 1.8:
		return bot.roam_to
	if roam_spots.is_empty():
		for point in (ffa_spawns if team_spawns == null else team_spawns.points):
			if point.valid: roam_spots.append(point.pos)
		for x in [-10.0, -3.0, 4.0, 11.0]:
			for z in [-12.0, -5.0, 3.0]: roam_spots.append(Vector3(x, -1.52, z))
	var where := randf()
	var fits := roam_spots.filter(func(p: Vector3):
		var side: float = p.x * bot.home
		if where < 0.25: return absf(p.x) < 15.0
		if game_mode != "tdm": return true
		return side < -18.0 if where < 0.8 else side > 15.0)
	bot.roam_to = (fits if not fits.is_empty() else roam_spots).pick_random()
	bot.roam_time = randf_range(16.0, 24.0)
	# Straight across the street few arrive, so the raids go round it.
	bot.raid = RAID_SIDES[int((bot.home > 0.0) == (randf() < 0.85))].pick_random() if game_mode == "tdm" and bot.roam_to.x * bot.home < -18.0 else 0.0
	if bot.raid != 0.0: bot.roam_time = 32.0
	return _roam(bot) if bot.raid != 0.0 and bot.body.position.x * bot.home > -4.0 else bot.roam_to


func side_name(team: int) -> String:
	if infection: return infection.side_name(team)
	return "ALLIES" if team == 1 else "AXIS"


func _update_bots(delta: float) -> void:
	if online and not online.is_bot_host(): return
	if online and online.phase != "play": return
	if not bots_enabled or bot_vm == null or bots.is_empty():
		return
	if prematch_active:
		# Keep all teammates & enemy bots frozen in their starting spawns in idle alert pose during countdown
		for bot in bots:
			if bot.alive and bot.anim != null and bot.current_anim != "stand_alert" and bot.anim.has_animation("stand_alert"):
				bot.current_anim = "stand_alert"
				bot.anim.play("stand_alert", 0.1)
		return
	control_elapsed += delta
	if control_elapsed >= 0.1:
		_update_spawn_control(control_elapsed)
		control_elapsed = 0.0
	# Advance the shared VM clock once per physics frame, including dead bot turns.
	bot_vm.tick(delta)
	# Stagger bot AI thinking: 1 bot per physics tick (round-robin = ~10 Hz per bot, zero multi-bot raycast/repath spike)
	var think_bot: BotActor = bots[bot_think_idx % bots.size()]
	bot_rest = not bot_rest
	if bot_rest: return _move_bots(delta)
	bot_think_idx = (bot_think_idx + 1) % bots.size()
	if think_bot.alive and (not online or online.is_bot_slot(think_bot.slot)):
		var player_eye := actor.position + Vector3.UP * eye_height
		var bot := think_bot
		var bot_eye := bot.body.position + Vector3.UP * 1.45
		var space := get_world_3d().direct_space_state
		# BO2 Team-Aware target selection (FFA = everyone, TDM/DOM = opposing team only!)
		var best_pos := actor.position
		var best_vis := false
		var best_bot: BotActor = null
		var best_dist := INF
		if not player_dead and not killcam_active and _are_enemies(bot.team, 1):
			var pd := bot_eye.distance_to(player_eye)
			if pd <= bot.sight:
				var pq := PhysicsRayQueryParameters3D.create(bot_eye, player_eye, 1)
				if space.intersect_ray(pq).is_empty():
					best_vis = true
					best_dist = pd
					best_pos = actor.position
					best_bot = null
		for other in bots:
			if other == bot or not other.alive or not _are_enemies(bot.team, other.team):
				continue
			var other_eye := other.body.position + Vector3.UP * minf(1.02 if other.crouch else 1.45, _bot_height(other) - 0.1)
			var od := bot_eye.distance_to(other_eye)
			if od <= bot.sight and od < best_dist:
				var oq := PhysicsRayQueryParameters3D.create(bot_eye, other_eye, 1)
				if space.intersect_ray(oq).is_empty():
					best_vis = true
					best_dist = od
					best_pos = other.body.position
					best_bot = other
		if not best_vis:
			# No enemy in LOS: track nearest enemy combatant (or Domination flag objective!)
			best_dist = bot.body.position.distance_to(actor.position) if (not player_dead and not killcam_active and _are_enemies(bot.team, 1)) else INF
			best_pos = actor.position if best_dist < INF else bot.body.position + Vector3(1.0, 0.0, 0.0)
			best_bot = null
			for other in bots:
				if other == bot or not other.alive or not _are_enemies(bot.team, other.team):
					continue
				var od2 := bot.body.position.distance_to(other.body.position)
				if od2 < best_dist:
					best_dist = od2
					best_pos = other.body.position
					best_bot = other
		if not best_vis or best_bot != bot.target_bot: bot.aim_time = 0.0
		bot.target_bot = best_bot
		bot.target_pos = best_pos
		var fwd := (-bot.body.global_basis.z).normalized()
		bot_vm.execute("bo2_bots", "bot_combat_think", [bot.body.position, fwd, best_pos, best_vis, bot.hp], bot.id)
		bot_vm.tick(0.0)
		# The setup of a bot is not finished yet when _set_bot_difficulty reads it.
		var skill = bot_vm.get_field(bot.id, "spread_deg")
		if skill != null: bot.spread_deg = float(skill)
		var g = bot_vm.get_field(bot.id, "goal")
		var nav_map := get_world_3d().navigation_map if nav_ready else RID()
		var nav_synced := nav_ready and NavigationServer3D.map_get_iteration_id(nav_map) > 0
		if game_mode == "dom" and not dom_flags.is_empty() and mode_ent_id >= 0:
			var cur_on_flag := false
			if bot.objective >= 0 and bot.objective < dom_flags.size():
				var cur_df: Dictionary = dom_flags[bot.objective]
				var cur_d2d := Vector2(bot.body.position.x - (cur_df.pos as Vector3).x, bot.body.position.z - (cur_df.pos as Vector3).z).length()
				cur_on_flag = cur_d2d < float(cur_df.radius) * 0.92
				# BO2 _bot_dom.gsc: if we were capping/targeting a flag and our team just captured it, immediately re-think & leave!
				if cur_df.owner == bot.team and not bool(cur_df.contested) and float(cur_df.progress) < 0.05:
					bot.objective_delay = 0.0
			if bot.objective_delay <= 0.0:
				bot_vm.execute("bo2_modes", "bot_pick_dom_flag", [bot.body.position, bot.team, bot.slot, team_spawns.home_flag(bot.team), bot.objective, 1 if cur_on_flag else 0], bot.id)
				for batch in 4:
					bot_vm.tick(0.0)
				var choice = bot_vm.get_field(bot.id, "dom_goal_idx")
				var act_s := str(bot_vm.get_field(bot.id, "dom_action"))
				bot.objective = int(choice) if (choice != null and int(choice) >= 0 and int(choice) < dom_flags.size()) else -1
				if act_s == "cancel":
					bot.crouch = false
					bot.lane_flag = -1
					bot.lane_time = 0.0
					bot.nav_repath_timer = 0.0
				bot.objective_delay = randf_range(0.5, 1.5)
			if bot.objective >= 0 and bot.objective < dom_flags.size():
				var objective: Dictionary = dom_flags[bot.objective]
				var dir := Vector3.FORWARD.rotated(Vector3.UP, float(bot.slot) * 2.4)
				var on_flag := Vector2(bot.body.position.x - (objective.pos as Vector3).x, bot.body.position.z - (objective.pos as Vector3).z).length() < float(objective.radius) * 0.90
				if on_flag and objective.owner != bot.team:
					g = bot.body.position
					# BO2 _bot_dom.gsc::bot_capture_flag: crouch while capturing unowned flag
					bot.crouch = true
				elif not best_vis or bot_vm.get_field(bot.id, "state") != "engage":
					var cap_pt: Vector3 = objective.pos + dir * float(objective.radius) * 0.45
					g = NavigationServer3D.map_get_closest_point(nav_map, cap_pt) if nav_synced else cap_pt
					# Split long cross-map approaches between backyard, mid-street, and cul-de-sac lanes
					if bot.lane_flag != bot.objective:
						bot.lane_flag = bot.objective
						bot.lane_time = 0.0
						var gap: float = objective.pos.x - bot.body.position.x
						if nav_synced and absf(gap) > 19.0:
							var lane := (int(bot.slot / 2) + bot.deaths + bot.objective) % 3
							var via := Vector3(bot.body.position.x + signf(gap) * 15.0, -1.55, [-20.0, -8.0, 1.0][lane])
							bot.lane_goal = NavigationServer3D.map_get_closest_point(nav_map, via)
							bot.lane_time = 5.5
					if bot.lane_time > 0.0 and bot.body.position.distance_to(bot.lane_goal) > 2.2 and bot.route_failures == 0:
						g = bot.lane_goal
					else:
						bot.lane_time = 0.0
		var on_way := str(bot_vm.get_field(bot.id, "state"))
		if game_mode != "dom" and (on_way == "patrol" or (on_way == "search" and bot.raid != 0.0)):
			g = _roam(bot)
		var rush := _knife_only(bot)
		if rush: g = best_pos
		if bot.detour_duration > 0.0 and (rush or bot_vm.get_field(bot.id, "state") != "engage"):
			g = bot.detour_point
		if g is Vector3:
			var snapped_g: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, g) if nav_synced else g
			bot.goal = snapped_g
			if nav_synced and bot.agent != null:
				if bot.nav_repath_timer <= 0.0 or snapped_g.distance_squared_to(bot.last_nav_goal) > 0.5625:
					bot.agent.target_position = snapped_g
					bot.last_nav_goal = snapped_g
					bot.nav_repath_timer = 0.35
		var st = bot_vm.get_field(bot.id, "strafe")
		bot.strafe = int(st) if st != null else 0
		var ad = bot_vm.get_field(bot.id, "ads")
		bot.ads = (ad != null and int(ad) != 0)
		var cr = bot_vm.get_field(bot.id, "crouch")
		bot.crouch = (cr != null and int(cr) != 0)
		var sn = bot_vm.get_field(bot.id, "state")
		bot.state = str(sn) if sn != null else "patrol"
		if rush:
			bot.strafe = 0
			bot.ads = false
			bot.crouch = false
			bot.state = "patrol"
		if bot.melee_wait <= 0.0 and bot.throw_timer <= 0.0 and (bot_vm.get_field(bot.id, "melee") != 0 or (rush and best_vis and best_dist < 2.0)) and _bot_faces(bot, best_pos):
			_bot_swing(bot)
		if Party.classes(game_mode) and not rush and bot_vm.get_field(bot.id, "throw_grenade") != 0 and bot.throw_timer <= 0.0:
			var gt = bot_vm.get_field(bot.id, "grenade_target")
			if gt is Vector3:
				bot.throw_timer = 0.78
				bot.throw_release_timer = 0.32
				bot.throw_released = false
				bot.throw_target = gt
				bot.throw_kind = gear.pick(bot)
				bot.burst_left = 0
		elif Party.classes(game_mode) and not rush and bot.throw_timer <= 0.0 and bot.state == "patrol" and not best_vis and gear.guards(bot):
			bot.throw_timer = 0.78
			bot.throw_release_timer = 0.32
			bot.throw_released = false
			bot.throw_target = bot.body.position - bot.body.global_basis.z * 3.0
			bot.throw_kind = "claymore"
			bot.burst_left = 0
		if bot_vm.get_field(bot.id, "fire") != 0 and not rush and bot.reload_timer <= 0.0:
			if bot.ammo <= 0:
				_bot_empty(bot)
				bot.state = "reload"
			elif bot.burst_left <= 0:
				bot.burst_left = _bot_trigger(bot)[0]
				bot.burst_cd = bot.trigger_wait
				bot.shoot_timer = 0.65
	_move_bots(delta)


# What every bot does in every tick.
func _move_bots(delta: float) -> void:
	for bot in bots:
		if online and not online.is_bot_slot(bot.slot): continue
		if bot.alive: _sync_bot_gun(bot)
		bot.trigger_wait = maxf(0.0, bot.trigger_wait - delta)
		bot.aim_time += delta
		bot.lane_time = maxf(0, bot.lane_time - delta)
		bot.roam_time = maxf(0.0, bot.roam_time - delta)
		bot.objective_delay = maxf(0.0, bot.objective_delay - delta)
		bot.detour_duration = maxf(0.0, bot.detour_duration - delta)
		bot.nav_repath_timer = maxf(0.0, bot.nav_repath_timer - delta)
		if not bot.alive:
			_update_bot_ragdoll(bot, delta)
			if online or (game_mode == "chamber" and bot.deaths >= Party.LIVES): continue
			bot.respawn_timer -= delta
			if bot.respawn_timer <= 0.0:
				bot.alive = true
				bot.lane_flag = -1
				bot.objective = -1
				bot.route_elapsed = 0.0
				bot.detour_duration = 0.0
				_finish_bot_life(bot)
				if bot.nametag != null:
					bot.nametag.visible = not killcam_active
				bot.hp = MAX_HEALTH
				bot.ammo = _bot_clip(bot)
				bot.reload_timer = 0.0
				bot.burst_left = 0
				bot.alert_timer = 0.0
				bot.veryhurt = false
				bot.regen_delay = 0.0
				bot.regen_tick = 0.0
				var bsp := _pick_respawn(bot.last_spawn, bot)
				if not bsp.is_empty():
					bot.last_spawn = int(bsp["idx"])
					bot.body.position = bsp["pos"]
					bot.body.rotation.y = float(bsp["yaw"])
				else:
					bot.body.position = BOT_SPAWNS[bot.slot % BOT_SPAWNS.size()]
				bot.body.velocity = Vector3.ZERO
				bot.body.collision_layer = ENEMY_MASK
				bot.body.reset_physics_interpolation()
				bot.body.show()
				bot_vm.execute("bo2_bots", "setup", [bot.slot, bot_rank], bot.id)
				bot_vm.tick(0.0)
			continue
		bot.shoot_timer = maxf(0.0, bot.shoot_timer - delta)
		bot.melee_timer = maxf(0.0, bot.melee_timer - delta)
		bot.melee_wait = maxf(0.0, bot.melee_wait - delta)
		if bot.melee_hit > 0.0:
			bot.melee_hit -= delta
			if bot.melee_hit <= 0.0:
				_bot_swing_hit(bot)
		if bot.throw_timer > 0.0:
			bot.throw_timer = maxf(0.0, bot.throw_timer - delta)
			if not bot.throw_released:
				bot.throw_release_timer -= delta
				if bot.throw_release_timer <= 0.0:
					bot.throw_released = true
					var hand_p := bot.body.position + Vector3.UP * 1.48
					if bot.skel != null and is_instance_valid(bot.skel):
						var hb := _get_cached_bone(bot.skel, "tag_weapon_right")
						if hb < 0:
							hb = _get_cached_bone(bot.skel, "j_wrist_ri")
						if hb >= 0:
							hand_p = (bot.skel.global_transform * bot.skel.get_bone_global_pose(hb)).origin
					if bot.throw_kind == "claymore":
						gear.plant(bot, bot.throw_target)
					else:
						_spawn_bot_grenade(hand_p, bot.throw_target, bot, bot.throw_kind)
		bot.muzzle_timer = maxf(0.0, bot.muzzle_timer - delta)
		bot.flinch_timer = maxf(0.0, bot.flinch_timer - delta)
		bot.alert_timer = maxf(0.0, bot.alert_timer - delta)
		bot.jump_cd = maxf(0.0, bot.jump_cd - delta)
		# Authentic BO2 bot reload timer
		if bot.reload_timer > 0.0:
			bot.reload_timer -= delta
			bot.state = "reload"
			if bot.reload_timer <= 0.0:
				bot.ammo = _bot_clip(bot)
				bot.state = "patrol"
		# Authentic BO2 controlled 3-5 round burst firing at real rifle cadence!
		if bot.burst_left > 0 and bot.ammo > 0 and bot.reload_timer <= 0.0 and bot.melee_timer <= 0.0:
			bot.burst_cd -= delta
			if bot.burst_cd <= 0.0:
				bot.burst_left -= 1
				var trigger := _bot_trigger(bot)
				bot.burst_cd = trigger[1]
				bot.trigger_wait = trigger[2]
				bot.ammo = maxi(0, bot.ammo - 1)
				bot.shoot_timer = 0.55
				if not _bot_stats(bot).get("silenced",false):
					bot.muzzle_timer = 0.055
					bot.radar_ping = 2.4
					bot.radar_ping_pos = bot.body.position
				if bot.sound != null and bot.sound.stream != null:
					bot.sound.pitch_scale = randf_range(0.96, 1.04)
					bot.sound.play()
				var dmg := int(bot_vm.get_field(bot.id, "damage"))
				_bot_fire_raycast(bot, dmg)
				if bot.ammo <= 0: _bot_empty(bot)
		# Exact BO2 _healthoverlay.gsc health regen for enemy bots
		if bot.hp < MAX_HEALTH and bot.hp > 0:
			bot.regen_delay = maxf(0.0, bot.regen_delay - delta)
			if bot.regen_delay <= 0.0:
				if bot.veryhurt:
					bot.regen_tick += delta
					while bot.regen_tick >= HEALTH_REGEN_TICK and bot.hp < MAX_HEALTH:
						bot.regen_tick -= HEALTH_REGEN_TICK
						bot.hp = mini(MAX_HEALTH, bot.hp + int(round(float(MAX_HEALTH) * HEALTH_REGEN_RATE)))
				else:
					bot.hp = MAX_HEALTH
		else:
			bot.veryhurt = false
			bot.regen_tick = 0.0
		bot.muzzle.light_energy = 4.0 if bot.muzzle_timer > 0.0 else 0.0

		var steer_target := bot.goal
		if nav_ready and bot.agent != null and not bot.agent.is_navigation_finished():
			steer_target = bot.agent.get_next_path_position()
		var offset := steer_target - bot.body.position
		offset.y = 0.0
		var live_target := bot.target_bot.body.position if (bot.target_bot != null and bot.target_bot.alive) else actor.position
		if bot.alert_timer > 0.0 and bot.state != "engage" and bot.shoot_timer <= 0.0:
			live_target = bot.alert_pos
		var to_target := live_target - bot.body.position
		var dist_3d := to_target.length()
		var dy_tgt := to_target.y
		_bot_choose(bot, dist_3d, delta)
		to_target.y = 0.0
		# Authentic BO2 movement: sprint across lanes when patrolling, tactical ADS strafe in combat, occasional crouch/jump-peek
		var is_patrolling := (bot.state != "engage" and bot.shoot_timer <= 0.0 and bot.reload_timer <= 0.0 and not bot.crouch)
		var eff_speed := (bot.speed * 1.65) if is_patrolling else (bot.speed * (0.65 if bot.crouch else 1.0))
		if is_patrolling and bot.raid != 0.0: eff_speed = maxf(eff_speed, BASE_G_SPEED * SPRINT_MULT)
		if perks.has(bot,"lightweight"): eff_speed *= PerkPlay.LIGHT
		var move_vel := Vector3.ZERO
		if offset.length() > 0.35:
			move_vel = offset.normalized() * eff_speed
		# Periodic BO2 combat strafe reversals + tactical dropshot when hurt
		if bot.state == "engage" or bot.shoot_timer > 0.0:
			bot.strafe_flip_timer -= delta
			if bot.strafe_flip_timer <= 0.0:
				bot.strafe_flip_timer = randf_range(0.55, 1.35)
				if bot.strafe == 0:
					bot.strafe = -1 if (randi() % 2 == 0) else 1
				else:
					bot.strafe = -bot.strafe
			if bot.hp < 45 and not bot.crouch and randf() < delta * 1.6:
				bot.crouch = true
			if bot.jump_cd <= 0.0 and bot.body.is_on_floor() and dist_3d < 12.0 and randf() < delta * 0.45:
				bot.body.velocity.y = JUMP_VELOCITY * 0.85
				bot.jump_cd = randf_range(3.5, 6.5)
		var holding: bool = game_mode == "dom" and bot.objective >= 0 and dom_flags[bot.objective].owner != bot.team and bot.body.position.distance_to(dom_flags[bot.objective].pos) < float(dom_flags[bot.objective].radius) * 0.9
		if holding:
			move_vel = Vector3.ZERO
		elif bot.strafe != 0 and to_target.length_squared() > 0.1:
			var side := Vector3(-to_target.z, 0.0, to_target.x).normalized() * float(bot.strafe)
			move_vel += side * (bot.speed * 0.72)
			if move_vel.length() > eff_speed:
				move_vel = move_vel.normalized() * eff_speed
		if not holding and bot.state != "engage" and bot.detour_duration <= 0.0 and (bot.state == "patrol" or Vector2(bot.body.position.x - bot.goal.x, bot.body.position.z - bot.goal.z).length() > 1.3):
			var travel := bot.body.position - bot.route_anchor
			travel.y = 0.0
			if travel.length() > 0.85:
				bot.route_failures = 0
				bot.route_anchor = bot.body.position
				bot.route_elapsed = 0.0
			bot.route_elapsed += delta
			if bot.route_elapsed > 0.85:
				bot.route_failures += 1
				bot.route_elapsed = 0.0
				bot.lane_time = 0.0
				var nmap_u := get_world_3d().navigation_map if nav_ready else RID()
				var nav_u_ok := nav_ready and NavigationServer3D.map_get_iteration_id(nmap_u) > 0
				if bot.route_failures >= 2 and nav_u_ok:
					# Corner-proof recovery: route to a verified open Nuketown lane hub on the NavMesh
					const OPEN_HUBS := [
						Vector3(-24.0, -1.52, -12.0),
						Vector3(-10.0, -1.52, -6.0),
						Vector3(0.0, -1.52, -14.0),
						Vector3(0.0, -1.52, -2.5),
						Vector3(10.0, -1.52, -6.0),
						Vector3(24.0, -1.52, -12.0),
					]
					var hub: Vector3 = OPEN_HUBS[(bot.slot + bot.route_failures + randi()) % OPEN_HUBS.size()]
					bot.detour_point = NavigationServer3D.map_get_closest_point(nmap_u, hub)
					bot.detour_duration = 1.6
					bot.agent.target_position = bot.detour_point
					bot.last_nav_goal = bot.detour_point
					bot.nav_repath_timer = 0.35
					bot.route_failures = 0
					if bot.state == "patrol":
						bot_vm.set_field(bot.id, "skip_waypoint", true)
				else:
					var toward := bot.goal - bot.body.position
					toward.y = 0.0
					if toward.length_squared() < 0.01:
						toward = Vector3.FORWARD
					var side_sign := 1.0 if randf() < 0.5 else -1.0
					var picked_detour := false
					for angle in [1.57, -1.57, 2.35, -2.35, 3.14]:
						var cand: Vector3 = bot.body.position + toward.normalized().rotated(Vector3.UP, angle * side_sign) * 2.0
						if nav_u_ok:
							cand = NavigationServer3D.map_get_closest_point(nmap_u, cand)
						if cand.distance_squared_to(bot.body.position) > 0.64:
							bot.detour_point = cand
							bot.detour_duration = 0.95
							if nav_u_ok and bot.agent != null:
								bot.agent.target_position = cand
								bot.last_nav_goal = cand
							bot.nav_repath_timer = 0.25
							picked_detour = true
							break
					if not picked_detour and nav_u_ok:
						bot.detour_point = NavigationServer3D.map_get_closest_point(nmap_u, Vector3(0.0, -1.52, -6.0))
						bot.detour_duration = 1.2
						bot.agent.target_position = bot.detour_point
						bot.nav_repath_timer = 0.25
		else:
			bot.route_elapsed = 0.0
		var engage_look := (holding or bot.melee_timer > 0.0 or bot.state == "engage" or bot.shoot_timer > 0.0 or bot.alert_timer > 0.0)
		var look_dir := to_target.normalized() if engage_look else offset.normalized()
		if look_dir.length_squared() > 0.01:
			var target_yaw := atan2(-look_dir.x, -look_dir.z)
			var turn_spd := bot.yaw_speed * (2.2 if bot.alert_timer > 0.0 else 1.45)
			bot.body.rotation.y = lerp_angle(bot.body.rotation.y, target_yaw, minf(delta * turn_spd, 1.0))
		# Vertical aim pitch so bots aim up/down at windows and balconies!
		var horiz_d := maxf(0.5, to_target.length())
		var want_pitch := clampf(atan2(dy_tgt, horiz_d), -0.85, 0.85) if engage_look else 0.0
		bot.aim_pitch = lerpf(bot.aim_pitch, want_pitch, minf(delta * 8.0, 1.0))
		if bot.skel != null and is_instance_valid(bot.skel):
			_apply_aim_pitch(bot.skel, bot.body, bot.aim_pitch)
		bot.body.velocity.x = move_toward(bot.body.velocity.x, move_vel.x, delta * 24.0)
		bot.body.velocity.z = move_toward(bot.body.velocity.z, move_vel.z, delta * 24.0)
		# Auto-hop over low curbs/obstacles when stuck while trying to move
		var real_spd := Vector2(bot.body.get_real_velocity().x, bot.body.get_real_velocity().z).length()
		if move_vel.length() > 1.0 and real_spd < 0.25 and bot.body.is_on_floor():
			bot.stuck_timer += delta
			if bot.stuck_timer >= 0.55:
				bot.stuck_timer = 0.0
				bot.body.velocity.y = JUMP_VELOCITY * 0.78
		else:
			bot.stuck_timer = 0.0
		bot.body.velocity.y -= GRAVITY * delta
		_move_with_step_up(bot.body, delta, false)
		# Authentic BO2 3D Spatial Bot Footsteps & Landing Foley (clean surface steps, no gear jingle)
		var b_on_flr := bot.body.is_on_floor()
		if b_on_flr and not bot.was_on_floor and bot.body.position.distance_squared_to(actor.position) < 484.0:
			var bsurf_l := _get_footstep_surface(bot.body.position)
			_play_sfx_3d("step_" + bsurf_l, bot.body.position, -11.5 + perks.step_gain(bot)[0], 22.0, 4.0, 0.90, 1.04)
		bot.was_on_floor = b_on_flr
		if b_on_flr:
			var b_hmove := Vector2(bot.body.position.x - bot.prev_pos.x, bot.body.position.z - bot.prev_pos.z).length()
			if b_hmove > 0.002 and b_hmove < 2.0:
				bot.step_dist += b_hmove
				var b_stride := 1.75 if is_patrolling else (1.25 if bot.crouch else 1.50)
				if bot.step_dist >= b_stride:
					bot.step_dist = fmod(bot.step_dist, b_stride)
					var gain: Array = perks.step_gain(bot)
					if bot.body.position.distance_to(actor.position) < gain[1]:
						var bsurf := _get_footstep_surface(bot.body.position)
						var bvol := -9.5 if is_patrolling else (-17.5 if bot.crouch else -12.5)
						_play_sfx_3d("step_" + bsurf, bot.body.position, bvol + gain[0], gain[1], 4.2, 0.92, 1.08)
		bot.prev_pos = bot.body.position
		if bot.body.position.y < -9.0:
			var fsp := _pick_respawn(bot.last_spawn, bot)
			if not fsp.is_empty():
				bot.last_spawn = fsp.idx
				bot.body.position = fsp.pos
				bot.body.rotation.y = fsp.yaw
			else:
				bot.body.position = BOT_SPAWNS[bot.slot % BOT_SPAWNS.size()]
			bot.body.velocity = Vector3.ZERO

		if bot.anim != null:
			var local_vel := bot.body.global_basis.inverse() * bot.body.get_real_velocity()
			var bot_stance := Stance.CROUCH if bot.crouch else Stance.STAND
			var bot_sprint := Vector2(local_vel.x, local_vel.z).length() > 3.8 and bot.shoot_timer <= 0.0 and not bot.crouch
			var target_anim := _pick_body_anim(local_vel, bot_stance, bot_sprint, bot.ads, bot.shoot_timer > 0.0, bot.state == "reload", bot.body.is_on_floor(), _bot_weapon(bot) in PISTOLS)
			if bot.current_anim != target_anim and bot.anim.has_animation(target_anim):
				bot.current_anim = target_anim
				bot.anim.play(target_anim, 0.14)
			# Upper-body torso layer for bots (throw grenade, melee, flinch, reload) while legs keep moving
			if bot.throw_timer > 0.0:
				var gclip := "pt_crouch_grenade_throw" if bot.crouch else "pt_grenade_stand_throw"
				if bot.torso_clip != gclip:
					bot.torso_clip = gclip
					bot.torso_time = 0.0
				bot.torso_time += delta
			elif bot.melee_timer > 0.0:
				_swing_torso(bot, delta)
			elif bot.flinch_timer > 0.0:
				if bot.torso_clip != "pt_stand_flinch_forward":
					bot.torso_clip = "pt_stand_flinch_forward"
					bot.torso_time = 0.0
				bot.torso_time += delta
			elif bot.state == "reload":
				var brclip := "pt_reload_crouch_rifle" if bot.crouch else "pt_reload_stand_rifle"
				if bot.torso_clip != brclip:
					bot.torso_clip = brclip
					bot.torso_time = 0.0
				bot.torso_time += delta
			else:
				bot.torso_clip = ""
				bot.torso_time = 0.0


func dress() -> void:
	get_viewport().use_taa = true
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	var seen := {}
	for obj in find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = obj.mesh
		if seen.has(mesh):
			continue
		seen[mesh] = true
		for i in mesh.get_surface_count():
			var mat = mesh.surface_get_material(i)
			if not mat is StandardMaterial3D:
				continue
			var title: String = mat.resource_name.to_lower()
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if "asphalt" in title:
				var rain := ShaderMaterial.new()
				rain.shader = preload("res://sunset/pavement.gdshader")
				rain.set_shader_parameter("road", mat.albedo_texture)
				obj.set_surface_override_material(i, rain)
			if "street_light_bulb" in title:
				mat.emission_enabled = true
				mat.emission = Color(1, 0.53, 0.16)
				mat.emission_energy_multiplier = 10.0
	for pos in [Vector3(9.12, 2.76, 4.96), Vector3(-4.29, 2.76, 15.73), Vector3(6.17, 2.76, 18.37), Vector3(-5.97, 0.2, -11.6)]:
		var lamp := OmniLight3D.new()
		add_child(lamp)
		lamp.position = pos
		lamp.light_color = Color(1, 0.57, 0.26)
		lamp.light_energy = 6.0
		lamp.omni_range = 7.0
		lamp.omni_attenuation = 1.5
		lamp.light_volumetric_fog_energy = 3.0
	for pos in [Vector3(4.36, -0.393, 0.235), Vector3(5.916, -0.393, -0.181)]:
		var lens := MeshInstance3D.new()
		var glass := SphereMesh.new()
		glass.radius = 0.109
		glass.height = 0.218
		var bulb := StandardMaterial3D.new()
		bulb.emission_enabled = true
		bulb.emission = Color(1, 0.65, 0.29)
		bulb.emission_energy_multiplier = 16.0
		glass.material = bulb
		lens.mesh = glass
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lens)
		lens.position = pos
		lens.rotation.y = 0.262
		lens.scale.z = 0.28
		var beam := SpotLight3D.new()
		add_child(beam)
		beam.position = pos
		beam.look_at(pos + Vector3(0.26, -0.22, 0.966))
		beam.spot_range = 12
		beam.spot_angle = 27
		beam.light_color = Color(1, 0.72, 0.43)
		beam.light_energy = 7.5
		beam.light_volumetric_fog_energy = 3.0


# ==============================================================================
# AUTHENTIC BLACK OPS II KILLSTREAKS (UAV 3, LIGHTNING STRIKE 7, SWARM 17)
# ==============================================================================
func _setup_killstreak_tablet_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 19
	add_child(layer)

	ls_tablet_panel = ColorRect.new()
	ls_tablet_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ls_tablet_panel.color = Color(0.01, 0.03, 0.05, 0.22)
	ls_tablet_panel.visible = false
	layer.add_child(ls_tablet_panel)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ls_tablet_panel.add_child(cc)

	var bezel := PanelContainer.new()
	bezel.custom_minimum_size = Vector2(436, 492)
	bezel.add_theme_stylebox_override("panel", _make_hud_panel(Color(0.04, 0.07, 0.11, 0.88), Color(0.24, 0.74, 1.0, 0.85), 2, 10))
	cc.add_child(bezel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	bezel.add_child(vb)

	var hdr := _make_label(vb, "LIGHTNING STRIKE  //  TACTICAL TABLET", 16)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0))

	ls_tablet_hint = _make_label(vb, "CLICK 3 TARGET LOCATIONS ON NUKETOWN  (0 / 3)   •   [ESC] CANCEL", 12)
	ls_tablet_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ls_tablet_hint.add_theme_color_override("font_color", Color(1.0, 0.82, 0.28))

	ls_tablet_map = TextureRect.new()
	ls_tablet_map.texture = _load_hud_tex("compass_map_mp_nuked.png")
	ls_tablet_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ls_tablet_map.stretch_mode = TextureRect.STRETCH_SCALE
	ls_tablet_map.custom_minimum_size = Vector2(400, 400)
	ls_tablet_map.mouse_filter = Control.MOUSE_FILTER_STOP
	ls_tablet_map.gui_input.connect(_on_ls_map_input)
	vb.add_child(ls_tablet_map)


func _award_medal(icon_key: String, title: String, subtitle := "") -> void:
	var earned := tally.medal(icon_key)
	if not earned.is_empty():
		subtitle = earned if subtitle.is_empty() else subtitle + "  •  " + earned
	medal_queue.append({"icon": "res://assets/hud/medals/%s.png" % icon_key, "title": title, "sub": subtitle})


func _streak_req(base_req: int) -> int:
	# MW2 Hardline (specialty_hardline): killstreaks require 1 fewer kill
	return maxi(1, base_req - (1 if LoadoutConfig.has_perk("hardline") else 0))


# Kills of a killstreak (by_streak) get their medals, but bring no other killstreak closer.
func _on_player_killstreak_progress(headshot: bool, gun_kill: bool, by_streak := false) -> void:
	if game_mode in Party.MODES: return
	if not by_streak: current_killstreak += 1
	# 1. BO2 Combat & Multi-Kill Medals
	if not first_blood_awarded:
		first_blood_awarded = true
		_award_medal("firstblood", "FIRST BLOOD", "FIRST KILL OF THE MATCH")
	if headshot:
		_award_medal("headshot", "HEADSHOT")
	# They are counted apart, so a killstreak never helps a weapon to a double kill.
	if by_streak != multikill_by_streak:
		multikill_by_streak = by_streak
		multikill_timer = 0.0
	if multikill_timer > 0.0:
		multikill_count += 1
	else:
		multikill_count = 1
	multikill_timer = 4.0
	match multikill_count:
		2: _award_medal("doublekill", "DOUBLE KILL", "2 RAPID KILLS")
		3: _award_medal("triplekill", "TRIPLE KILL", "3 RAPID KILLS")
		4: _award_medal("furykill", "QUAD KILL", "4 RAPID KILLS")
		5: _award_medal("frenzykill", "FRENZY KILL", "5 RAPID KILLS")
		6: _award_medal("superkill", "SUPER KILL", "6 RAPID KILLS")
		7: _award_medal("megakill", "MEGA KILL", "7 RAPID KILLS")
		8: _award_medal("ultrakill", "ULTRA KILL", "8 RAPID KILLS")
		_:
			if multikill_count >= 9:
				_award_medal("killchain", "KILL CHAIN", "%d RAPID KILLS" % multikill_count)

	if by_streak: return
	if gun_kill:
		_advance_gun_streak()

	_streak_rewards()


# Every kill that was not made by a killstreak counts here.
func _streak_rewards() -> void:
	if current_killstreak == _streak_req(3) and not bool(streak_ready["uav"]):
		streak_ready["uav"] = true
		tally.perk("hardline")
		_play_sound("bo2_streaks_uav_start", -4.0, 1.0)
		if score_popup_label != null:
			score_popup_label.text = "UAV READY  —  PRESS [%s]" % LoadoutConfig.get_bind_label("streak_uav")
			score_popup_timer = 2.6
	elif current_killstreak == _streak_req(7) and not bool(streak_ready["lightning"]):
		streak_ready["lightning"] = true
		tally.perk("hardline")
		_play_sound("bo2_streaks_tablet_beep", -4.0, 1.15)
		if score_popup_label != null:
			score_popup_label.text = "LIGHTNING STRIKE READY  —  PRESS [%s]" % LoadoutConfig.get_bind_label("streak_lightning")
			score_popup_timer = 2.8
	elif current_killstreak == _streak_req(17) and not bool(streak_ready["swarm"]):
		streak_ready["swarm"] = true
		tally.perk("hardline")
		_play_sound("bo2_streaks_hk_launch", -3.0, 1.0)
		if score_popup_label != null:
			score_popup_label.text = "SWARM READY  —  PRESS [%s]" % LoadoutConfig.get_bind_label("streak_swarm")
			score_popup_timer = 3.2
	_update_killstreak_hud()


func _advance_gun_streak() -> void:
	gun_killstreak += 1
	# 2. BO2 Streak Medals (5 Bloodthirsty -> 10 Merciless -> 15 Ruthless -> 20 Relentless -> 25 Brutal -> 30 Nuclear -> 31+ Unstoppable)
	match gun_killstreak:
		5:  _award_medal("bloodthirsty", "BLOODTHIRSTY", "5 KILLS WITHOUT DYING")
		10: _award_medal("merciless", "MERCILESS", "10 KILLS WITHOUT DYING")
		15: _award_medal("ruthless", "RUTHLESS", "15 KILLS WITHOUT DYING")
		20: _award_medal("relentless", "RELENTLESS", "20 KILLS WITHOUT DYING")
		25: _award_medal("brutal", "BRUTAL", "25 KILLS WITHOUT DYING")
		30: _award_medal("nuclear", "NUCLEAR", "30 KILLS WITHOUT DYING")
		_:
			if gun_killstreak > 30:
				_award_medal("unstoppable", "UNSTOPPABLE", "%d KILL STREAK" % gun_killstreak)

	if gun_killstreak == _streak_req(30) and not bool(streak_ready["moab"]):
		streak_ready["moab"] = true
		tally.perk("hardline")
		_play_sound("bo2_streaks_moab_keypad", -8.0, 0.88)
		if score_popup_label != null:
			score_popup_label.text = "M.O.A.B. READY  —  PRESS [%s]" % LoadoutConfig.get_bind_label("streak_moab")
			score_popup_timer = 4.0


func _update_killstreak_hud() -> void:
	var max_bar_req: float = float(_streak_req(17))
	if streak_prog_fill != null:
		var prog := clampf(float(current_killstreak) / max_bar_req, 0.0, 1.0)
		streak_prog_fill.offset_top = -int(round(prog * 224.0))
		streak_prog_fill.color = Color(1.0, 0.84, 0.28, 0.96) if current_killstreak >= _streak_req(3) else Color(0.92, 0.95, 0.98, 0.88)
	for kid in streak_hud_slots.keys():
		var slot: Dictionary = streak_hud_slots[kid]
		var ready: bool = bool(streak_ready.get(kid, false))
		var req: int = _streak_req(int(slot["req"]))
		var kp: PanelContainer = slot["panel"]
		var ic: TextureRect = slot["icon"]
		var kl: Label = slot["label"]
		var kc: Label = slot["count"]
		kl.text = "[%s]" % LoadoutConfig.get_bind_label(str(slot["bind"]))
		if kid == "moab":
			kp.visible = ready or gun_killstreak >= _streak_req(25)
		if ready:
			kp.add_theme_stylebox_override("panel", _make_hud_panel(Color(0.18, 0.14, 0.03, 0.88), Color(1.0, 0.82, 0.24, 0.98), 2, 2))
			ic.modulate = Color(1.0, 0.92, 0.45, 1.0)
			kc.text = "READY"
			kc.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36))
		else:
			kp.add_theme_stylebox_override("panel", _make_hud_panel(Color(0.03, 0.05, 0.06, 0.62), Color(0.55, 0.62, 0.68, 0.55), 1, 2))
			ic.modulate = Color(0.76, 0.80, 0.84, 0.65)
			var rem := maxi(0, req - (gun_killstreak if kid == "moab" else current_killstreak))
			kc.text = "%d" % (rem if rem > 0 else req)
			kc.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98, 0.95))


# Both arms share skinned surfaces. Mask only this instance's unused shoulder
# after animation blending, leaving the other hand and device tracks intact.
func _hide_viewmodel_arm(skel: Skeleton3D, ap: AnimationPlayer, shoulder: StringName) -> void:
	if skel == null:
		return
	var bone := skel.find_bone(shoulder)
	if bone < 0:
		return
	var hide_arm := func() -> void:
		if is_instance_valid(skel):
			skel.set_bone_pose_position(bone, Vector3(-2.0, -3.0, 2.0))
			skel.set_bone_pose_scale(bone, Vector3.ONE * 0.0001)
	hide_arm.call()
	if ap != null:
		ap.mixer_applied.connect(hide_arm)


func _ensure_streak_vm(key: String) -> void:
	if streak_vm_nodes.has(key) and is_instance_valid(streak_vm_nodes[key]):
		return
	var paths := {
		"uav": "res://sunset/cast/streaks/bo2_uav_viewmodel.glb",
		"lightning": "res://sunset/cast/streaks/bo2_tablet_viewmodel.glb",
		"swarm": "res://sunset/cast/streaks/bo2_swarm_viewmodel.glb",
		"moab": "res://sunset/cast/streaks/mw3_moab_viewmodel.glb",
	}
	var p: String = str(paths.get(key, ""))
	if p.is_empty() or not ResourceLoader.exists(p):
		return
	var ps := load(p) as PackedScene
	if ps == null:
		return
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return
	inst.rotation = Vector3(0.0, PI * 0.5, 0.0)
	inst.visible = false
	cam.add_child(inst)
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_sanitize_zero_scales(inst, ap)
	if key in ["uav", "swarm"]:
		var skel := inst.find_child("Skeleton3D", true, false) as Skeleton3D
		_hide_viewmodel_arm(skel, ap, &"j_shoulder_le" if key == "uav" else &"j_shoulder_ri")
	streak_vm_nodes[key] = inst
	if ap != null:
		streak_vm_anims[key] = ap


func _cancel_streak_anim() -> void:
	streak_anim_key = ""
	streak_anim_phase = ""
	streak_anim_timer = 0.0
	streak_anim_beep_cd = 0.0
	swap_dip = 0.0
	for k in streak_vm_nodes.keys():
		if is_instance_valid(streak_vm_nodes[k]):
			(streak_vm_nodes[k] as Node3D).visible = false
	if an94_node != null and deagle_node != null:
		var hiding := (equip_phase in ["hold", "throw"]) or player_melee_active or (prematch_active and not prematch_class_picked)
		an94_node.visible = (not third) and (active_weapon == 0) and (not hiding)
		deagle_node.visible = (not third) and (active_weapon == 1) and (not hiding)


func _ensure_knife_vm() -> void:
	if knife_vm_node != null and is_instance_valid(knife_vm_node):
		return
	var p := "res://sunset/cast/equip/mw2_knife_viewmodel.glb"
	if not ResourceLoader.exists(p):
		return
	var ps := load(p) as PackedScene
	if ps == null:
		return
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return
	inst.rotation = Vector3(0.0, PI * 0.5, 0.0)
	inst.visible = false
	cam.add_child(inst)
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_sanitize_zero_scales(inst, ap)
	knife_vm_node = inst
	knife_vm_anim = ap


func _cancel_player_melee() -> void:
	player_melee_active = false
	player_melee_phase = ""
	player_melee_phase_dur = 0.0
	player_melee_timer = 0.0
	player_melee_hit_done = false
	player_melee_lunge_target = null
	player_melee_lunge_vel = Vector3.ZERO
	player_melee_lunge_timer = 0.0
	player_melee_is_stab = false
	swap_dip = 0.0
	if knife_vm_node != null and is_instance_valid(knife_vm_node):
		knife_vm_node.visible = false
	if an94_node != null and deagle_node != null:
		var hiding := (equip_phase in ["hold", "throw"]) or (not streak_anim_key.is_empty() and streak_anim_phase != "putaway") or (prematch_active and not prematch_class_picked)
		an94_node.visible = (not third) and (active_weapon == 0) and (not hiding)
		deagle_node.visible = (not third) and (active_weapon == 1) and (not hiding)


func _find_melee_target(max_range: float) -> BotActor:
	var start: Vector3 = cam.global_position
	var fwd: Vector3 = (-cam.global_basis.z).normalized()
	var best: BotActor = null
	var best_score: float = 999.0
	var space := get_world_3d().direct_space_state
	for bot in bots:
		if not bot.alive or not _are_enemies(1, bot.team):
			continue
		var tgt_pos: Vector3 = bot.body.global_position + Vector3(0.0, 1.15 if not bot.crouch else 0.78, 0.0)
		var to_tgt: Vector3 = tgt_pos - start
		var dist: float = to_tgt.length()
		if dist > max_range or dist < 0.05:
			continue
		var dot_val: float = fwd.dot(to_tgt / dist)
		if dot_val < 0.55:
			continue
		var q := PhysicsRayQueryParameters3D.create(start, tgt_pos, 1)
		q.exclude = player_clip_rids
		var wall := space.intersect_ray(q)
		if not wall.is_empty():
			continue
		var score: float = dist * (1.35 - dot_val)
		if score < best_score:
			best_score = score
			best = bot
	return best


func _start_player_melee() -> void:
	if player_dead or killcam_active or prematch_active or pause_open or ls_tablet_open:
		return
	if player_melee_active or player_melee_cooldown > 0.0 or not streak_anim_key.is_empty() or not equip_active_slot.is_empty():
		return
	if mantling or on_ladder or stance == Stance.DIVE:
		return
	_ensure_knife_vm()
	if reloading:
		_cancel_reload()
	sprinting = false
	ads_toggled = false
	ads_held = false
	burst_pending = 0

	var max_range := MELEE_RANGE
	var target: BotActor = _find_melee_target(max_range)
	player_melee_lunge_target = target
	player_melee_active = true
	player_melee_hit_done = false
	player_melee_is_stab = (target != null and cam.global_position.distance_to(target.body.global_position) > 1.35)

	if target != null:
		var delta_xz: Vector3 = Vector3(target.body.global_position.x - actor.position.x, 0.0, target.body.global_position.z - actor.position.z)
		var dist_xz: float = delta_xz.length()
		if dist_xz > 0.95:
			var lunge_dist: float = maxf(0.0, dist_xz - 0.90)
			player_melee_lunge_timer = 0.16
			player_melee_lunge_vel = (delta_xz / dist_xz) * (lunge_dist / player_melee_lunge_timer)
		else:
			player_melee_lunge_timer = 0.0
			player_melee_lunge_vel = Vector3.ZERO
	else:
		player_melee_lunge_timer = 0.0
		player_melee_lunge_vel = Vector3.ZERO

	if view_anim != null and slot_stats[active_weapon].has("melee_time") and view_anim.has_animation("melee"):
		# The tactical knife is already out: the gun stays in the other hand.
		player_melee_phase = "tactical"
		player_melee_phase_dur = float(slot_stats[active_weapon].melee_time)
		player_melee_timer = player_melee_phase_dur
		player_melee_hit_time = player_melee_phase_dur - 0.079
		swap_dip = 0.0
		vm_loco = "melee"
		vm_fire_timer = 0.0
		_play_vm_timed("melee", player_melee_phase_dur, 0.03)
		view_anim.seek(0.0, true)
		_play_sound("mw2_melee_h2h_knife_swing1" if randf() < 0.5 else "mw2_melee_h2h_knife_swing2", -3.5, randf_range(0.96, 1.04))
		return

	# Phase 1: Put the gun away quickly, then swipe/stab with MW2 knife, then pull gun back out
	player_melee_phase = "putaway"
	player_melee_phase_dur = 0.09
	player_melee_timer = player_melee_phase_dur
	if view_anim != null and view_anim.has_animation("putaway"):
		vm_loco = "putaway"
		_play_vm_timed("putaway", player_melee_phase_dur, 0.0)
		view_anim.seek(0.0, true)
		swap_dip = 0.0
	else:
		swap_dip = 0.0
	if knife_vm_node != null and is_instance_valid(knife_vm_node):
		knife_vm_node.visible = false


func _begin_player_melee_knife_phase() -> void:
	player_melee_phase = "knife"
	var clip_name: String = "stab" if player_melee_is_stab else "slice"
	player_melee_phase_dur = 0.56 if player_melee_is_stab else 0.44
	player_melee_timer = player_melee_phase_dur
	player_melee_hit_time = player_melee_timer - (0.12 if player_melee_is_stab else 0.09)
	swap_dip = 0.0
	if an94_node != null:
		an94_node.visible = false
	if deagle_node != null:
		deagle_node.visible = false
	if knife_vm_node != null and is_instance_valid(knife_vm_node):
		knife_vm_node.visible = not third
		if knife_vm_anim != null:
			var play_clip: String = clip_name if knife_vm_anim.has_animation(clip_name) else ("slice" if knife_vm_anim.has_animation("slice") else "")
			if not play_clip.is_empty():
				knife_vm_anim.stop()
				knife_vm_anim.play(play_clip, 0.0, 1.40)
	var swing_snd: String = "mw2_melee_h2h_knife_swing1" if randf() < 0.5 else "mw2_melee_h2h_knife_swing2"
	_play_sound(swing_snd, -3.5, randf_range(0.96, 1.04))


func _update_player_melee(delta: float) -> void:
	if player_melee_cooldown > 0.0:
		player_melee_cooldown = maxf(0.0, player_melee_cooldown - delta)
	if not player_melee_active:
		return
	if player_dead or killcam_active:
		_cancel_player_melee()
		return

	if player_melee_lunge_timer > 0.0:
		player_melee_lunge_timer = maxf(0.0, player_melee_lunge_timer - delta)

	player_melee_timer -= delta
	if player_melee_phase == "putaway":
		if view_anim == null or not view_anim.has_animation("putaway"):
			swap_dip = clampf(1.0 - player_melee_timer / maxf(player_melee_phase_dur, 0.04), 0.0, 1.0)
		if player_melee_timer <= 0.0:
			_begin_player_melee_knife_phase()
		return

	if player_melee_phase in ["knife", "tactical"]:
		# Strictly keep gun viewmodels hidden throughout the knife animation
		if player_melee_phase == "knife":
			if an94_node != null:
				an94_node.visible = false
			if deagle_node != null:
				deagle_node.visible = false
			if knife_vm_node != null and is_instance_valid(knife_vm_node):
				knife_vm_node.visible = not third
		if not player_melee_hit_done and player_melee_timer <= player_melee_hit_time:
			player_melee_hit_done = true
			var max_range := MELEE_RANGE
			var hit_bot: BotActor = null
			if player_melee_lunge_target != null and player_melee_lunge_target.alive and _are_enemies(1, player_melee_lunge_target.team):
				if cam.global_position.distance_to(player_melee_lunge_target.body.global_position + Vector3(0, 1.0, 0)) <= max_range + 0.9:
					hit_bot = player_melee_lunge_target
			if hit_bot == null:
				hit_bot = _find_melee_target(max_range)
			if hit_bot != null:
				var hit_pos: Vector3 = hit_bot.body.global_position + Vector3(0.0, 1.15 if not hit_bot.crouch else 0.78, 0.0)
				var hit_dir: Vector3 = (hit_pos - cam.global_position).normalized()
				_spawn_blood_burst(hit_pos, -hit_dir, false, true)
				_damage_bot(hit_bot, 150, false, null, hit_dir, 6.8, actor.position, true)
				var hit_snd: String = ("mw2_melee_h2h_knife_stab1" if randf() < 0.5 else "mw2_melee_h2h_knife_stab2") if player_melee_is_stab else ("mw2_melee_h2h_knife_slice1" if randf() < 0.5 else "mw2_melee_h2h_knife_slice2")
				_play_sound(hit_snd, -2.0, randf_range(0.96, 1.04))
			else:
				var start: Vector3 = cam.global_position
				var dir: Vector3 = (-cam.global_basis.z).normalized()
				var q := PhysicsRayQueryParameters3D.create(start, start + dir * 2.2, 1 | WINDOW_MASK)
				q.exclude = player_clip_rids
				var wall := get_world_3d().direct_space_state.intersect_ray(q)
				if not wall.is_empty():
					if window_body_map.has(wall.collider):
						_shatter_window(int(window_body_map[wall.collider]), dir)
					else:
						_play_sound("mw2_melee_h2h_knife_impact_other1", -4.0, randf_range(0.95, 1.05))
		if player_melee_timer <= 0.0 and player_melee_phase == "tactical":
			_cancel_player_melee()
			player_melee_cooldown = 0.05
		elif player_melee_timer <= 0.0:
			if knife_vm_node != null and is_instance_valid(knife_vm_node):
				knife_vm_node.visible = false
			player_melee_phase = "pullout"
			player_melee_phase_dur = 0.22
			player_melee_timer = player_melee_phase_dur
			if not third:
				if an94_node != null:
					an94_node.visible = (active_weapon == 0)
				if deagle_node != null:
					deagle_node.visible = (active_weapon == 1)
			if view_anim != null and view_anim.has_animation("pullout"):
				vm_loco = "pullout"
				_play_vm_timed("pullout", player_melee_phase_dur, 0.0)
				view_anim.seek(0.0, true)
				swap_dip = 0.0
			else:
				swap_dip = 1.0
		return

	if player_melee_phase == "pullout":
		if view_anim == null or not view_anim.has_animation("pullout"):
			swap_dip = clampf(player_melee_timer / maxf(player_melee_phase_dur, 0.05), 0.0, 1.0)
		if player_melee_timer <= 0.0:
			_cancel_player_melee()
			player_melee_cooldown = 0.14


func _start_streak_anim(key: String) -> void:
	_ensure_streak_vm(key)
	if not streak_vm_nodes.has(key) or not is_instance_valid(streak_vm_nodes[key]):
		if key == "uav":
			streak_ready["uav"] = false
			_update_killstreak_hud()
			_launch_uav()
		elif key == "lightning":
			_open_lightning_tablet()
		elif key == "swarm":
			streak_ready["swarm"] = false
			_update_killstreak_hud()
			_launch_swarm()
		elif key == "moab":
			streak_ready["moab"] = false
			_update_killstreak_hud()
			_launch_moab()
		return
	ads_toggled = false
	ads_held = false
	sprinting = false
	reloading = false
	swapping = false
	streak_anim_key = key
	streak_anim_phase = "putaway"
	streak_anim_beep_cd = 0.45 if key == "moab" else 0.0
	for k in streak_vm_nodes.keys():
		if is_instance_valid(streak_vm_nodes[k]):
			(streak_vm_nodes[k] as Node3D).visible = false
	var put_dur := 0.20
	if view_anim != null and view_anim.has_animation("putaway"):
		vm_loco = "putaway"
		_play_vm_timed("putaway", put_dur, 0.03)
	streak_anim_timer = put_dur


func _begin_streak_raise(key: String) -> void:
	streak_anim_phase = "raise"
	swap_dip = 0.0
	if view_anim != null:
		view_anim.stop()
	if an94_node != null:
		an94_node.visible = false
	if deagle_node != null:
		deagle_node.visible = false
	for k in streak_vm_nodes.keys():
		if is_instance_valid(streak_vm_nodes[k]):
			(streak_vm_nodes[k] as Node3D).visible = (k == key) and (not third)
	var ap: AnimationPlayer = streak_vm_anims.get(key, null)
	if ap != null and ap.has_animation("raise"):
		var spd := 1.35 if key == "lightning" else (1.15 if key in ["swarm", "uav"] else 1.0)
		ap.play("raise", 0.04, spd)
		streak_anim_timer = ap.get_animation("raise").length / spd
	else:
		streak_anim_timer = 0.65
	if key == "moab":
		_play_sound("bo2_streaks_moab_keypad", -9.0)
	else:
		_play_sound("bo2_streaks_tablet_beep", -6.0, 1.05)


func _finish_streak_drop(key: String) -> void:
	streak_anim_phase = "drop"
	var ap: AnimationPlayer = streak_vm_anims.get(key, null)
	if ap != null and ap.has_animation("drop"):
		var spd := 1.25 if key == "moab" else (1.45 if key == "uav" else 1.20)
		ap.play("drop", 0.05, spd)
		streak_anim_timer = ap.get_animation("drop").length / spd
	else:
		streak_anim_timer = 0.25


func _update_streak_anim(delta: float) -> void:
	if streak_anim_key.is_empty():
		return
	var key := streak_anim_key
	var ap: AnimationPlayer = streak_vm_anims.get(key, null)
	if streak_anim_phase == "putaway":
		streak_anim_timer -= delta
		if view_anim == null or not view_anim.has_animation("putaway"):
			swap_dip = clampf(1.0 - streak_anim_timer / 0.20, 0.0, 1.0)
		if streak_anim_timer <= 0.0:
			_begin_streak_raise(key)
		return
	# Keep primary/secondary gun strictly hidden while streak device is out
	if an94_node != null:
		an94_node.visible = false
	if deagle_node != null:
		deagle_node.visible = false
	if streak_vm_nodes.has(key) and is_instance_valid(streak_vm_nodes[key]):
		(streak_vm_nodes[key] as Node3D).visible = not third
	if streak_anim_phase == "raise":
		if key == "moab":
			streak_anim_beep_cd -= delta
			if streak_anim_beep_cd <= 0.0 and streak_anim_timer > 0.35:
				streak_anim_beep_cd = 0.24
				_play_sound("bo2_streaks_moab_keypad", -10.0, randf_range(0.96, 1.08))
		streak_anim_timer -= delta
		if streak_anim_timer <= 0.0:
			if key == "uav":
				streak_ready["uav"] = false
				_update_killstreak_hud()
				_launch_uav()
				# viewmodel_uav_radio_raise already completes the single click; skip drop to avoid double-clicking!
				_cancel_streak_anim()
				if view_anim != null and view_anim.has_animation("pullout"):
					vm_loco = "pullout"
					_play_vm_timed("pullout", 0.34, 0.04)
			elif key == "lightning":
				streak_anim_phase = "hold"
				if ap != null and ap.has_animation("idle"):
					ap.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
					ap.play("idle", 0.08, 1.0)
				_open_lightning_tablet()
			elif key == "swarm":
				streak_ready["swarm"] = false
				_update_killstreak_hud()
				_launch_swarm()
				_finish_streak_drop(key)
			elif key == "moab":
				streak_ready["moab"] = false
				_update_killstreak_hud()
				_launch_moab()
				_finish_streak_drop(key)
	elif streak_anim_phase == "drop":
		streak_anim_timer -= delta
		if streak_anim_timer <= 0.0:
			_cancel_streak_anim()
			if view_anim != null and view_anim.has_animation("pullout"):
				vm_loco = "pullout"
				_play_vm_timed("pullout", 0.34, 0.04)


func _activate_killstreak(kid: String) -> void:
	if game_mode in Party.MODES: return
	if pause_open or prematch_active or player_dead or killcam_active or ls_tablet_open or not streak_anim_key.is_empty():
		return
	if not bool(streak_ready.get(kid, false)):
		return
	if kid in ["uav", "lightning", "swarm", "moab"]:
		_start_streak_anim(kid)


# The countdown and blast must survive rapid gunfire cycling the shared pool.
func _moab_cue(key: String, db: float, pitch := 1.0) -> void:
	moab_audio.stream = sounds.get(key)
	moab_audio.volume_db = db
	moab_audio.pitch_scale = pitch
	if moab_audio.stream:
		moab_audio.play()


func _launch_moab() -> void:
	if moab_countdown > 0.0:
		return
	moab_countdown = 10.0
	moab_last_sec = 10
	_moab_cue("bo2_streaks_moab_pulse", -9.0)
	if moab_hud_box != null:
		moab_hud_box.visible = true
	if score_popup_label != null:
		score_popup_label.text = "FRIENDLY M.O.A.B. INCOMING!"
		score_popup_timer = 3.0
	streaks.moab_started()


# What everybody in the match sees and hears of it.
func _moab_flash() -> void:
	hands.note("moab",[])
	if moab_hud_box != null:
		moab_hud_box.visible = false
	_moab_cue("bo2_streaks_moab_detonation", -4.0)
	flash_blind_timer = maxf(flash_blind_timer, 2.4)
	viewkick_vel.x += deg_to_rad(11.0)
	viewkick_vel.y += deg_to_rad(randf_range(-6.0, 6.0))
	# Apocalyptic MW3 MOAB orange-amber dust lighting shift across Nuketown
	if has_node("Sun"):
		var sun_l := $Sun as DirectionalLight3D
		if sun_l != null:
			sun_l.light_color = Color(1.0, 0.52, 0.24)
			sun_l.light_energy = 1.65
	if score_popup_label != null:
		score_popup_label.text = "M.O.A.B. DETONATED"
		score_popup_timer = 3.5


func _detonate_moab() -> void:
	moab_active = true
	streaks.moab_blast()
	_moab_flash()
	# Wipe every enemy bot on the map + credit kills to player
	for bot in bots:
		if bot.alive and _are_enemies(1, bot.team):
			_damage_bot(bot, 999, false, null, Vector3(randf_range(-1, 1), 0.7, randf_range(-1, 1)).normalized(), 14.0, actor.position, false, "moab")
	for ci in cars_list.size():
		if not cars_list[ci]["exploded"]:
			_damage_car(ci, 500.0, "moab")
	for wi in windows_list.size():
		if not windows_list[wi]["broken"]:
			_shatter_window(wi)
	if score_popup_label != null:
		score_popup_label.text = "M.O.A.B. DETONATED"
		score_popup_timer = 3.5


func _launch_uav() -> void:
	uav_active_timer = 30.0
	perks.uav_hp = PerkPlay.UAV_HEALTH
	sweep_phase = 0.0
	_play_sound("bo2_streaks_uav_start", -3.0, 1.0)
	if score_popup_label != null:
		score_popup_label.text = "FRIENDLY UAV ONLINE"
		score_popup_timer = 2.2
	if uav_node == null or not is_instance_valid(uav_node):
		if streak_uav_scene == null and ResourceLoader.exists("res://sunset/cast/streaks/bo2_uav.glb"):
			streak_uav_scene = load("res://sunset/cast/streaks/bo2_uav.glb") as PackedScene
		uav_node = Node3D.new()
		if streak_uav_scene != null:
			var inst := streak_uav_scene.instantiate() as Node3D
			if inst != null:
				inst.scale = Vector3.ONE * 0.025
				inst.rotation.y = PI * 0.5
				uav_node.add_child(inst)
		var nav_light := OmniLight3D.new()
		nav_light.light_color = Color(0.35, 0.85, 1.0)
		nav_light.light_energy = 3.2
		nav_light.omni_range = 12.0
		uav_node.add_child(nav_light)
		add_child(uav_node)
		if sounds.has("bo2_streaks_uav_engine"):
			uav_audio = AudioStreamPlayer3D.new()
			uav_audio.stream = sounds["bo2_streaks_uav_engine"]
			uav_audio.unit_size = 36.0
			uav_audio.max_distance = 190.0
			uav_audio.volume_db = -14.0
			uav_node.add_child(uav_audio)
			uav_audio.play()
	uav_node.visible = true
	if uav_audio and not uav_audio.playing: uav_audio.play()


func _end_uav() -> void:
	uav_active_timer = 0.0
	if uav_node != null and is_instance_valid(uav_node):
		uav_node.visible = false
		if uav_audio != null and is_instance_valid(uav_audio):
			uav_audio.stop()


func _open_lightning_tablet() -> void:
	ls_tablet_open = true
	ls_targets.clear()
	for m in ls_target_markers:
		if is_instance_valid(m):
			m.queue_free()
	ls_target_markers.clear()
	if ls_tablet_hint != null:
		ls_tablet_hint.text = "CLICK 3 TARGET LOCATIONS ON NUKETOWN  (0 / 3)   •   [ESC] CANCEL"
	if ls_tablet_panel != null:
		ls_tablet_panel.visible = true
	_play_sound("bo2_streaks_tablet_beep", -5.0, 1.0)
	ads_toggled = false
	ads_held = false
	sprinting = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_lightning_tablet(confirmed: bool) -> void:
	ls_tablet_open = false
	if ls_tablet_panel != null:
		ls_tablet_panel.visible = false
	if not DisplayServer.get_name().to_lower().contains("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if confirmed and ls_targets.size() >= 3:
		streak_ready["lightning"] = false
		_update_killstreak_hud()
		_launch_lightning_strike(ls_targets.duplicate())
	if streak_anim_key == "lightning":
		_finish_streak_drop("lightning")


func _tablet_marker(number: int, at: Vector2) -> Label:
	var marker := Label.new()
	marker.text = "◎ %d" % number
	marker.add_theme_font_size_override("font_size", 22)
	marker.add_theme_color_override("font_color", Color(1.0, 0.26, 0.18))
	marker.add_theme_constant_override("outline_size", 4)
	marker.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	marker.position = at - Vector2(18, 14)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ls_tablet_map.add_child(marker)
	return marker


func _on_ls_map_input(event: InputEvent) -> void:
	if not ls_tablet_open:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var msz := ls_tablet_map.size
		if msz.x <= 1.0 or msz.y <= 1.0:
			return
		var u := clampf(event.position.x / msz.x, 0.0, 1.0)
		var v := clampf(event.position.y / msz.y, 0.0, 1.0)
		var wz := MINIMAP_MIN_Z + u * MINIMAP_WORLD_SIZE
		var wx := MINIMAP_MAX_X - v * MINIMAP_WORLD_SIZE
		var wy := 0.2
		var q := PhysicsRayQueryParameters3D.create(Vector3(wx, 32.0, wz), Vector3(wx, -10.0, wz), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			wy = hit.position.y
		ls_targets.append(Vector3(wx, wy, wz))
		_play_sound("bo2_streaks_tablet_beep", -4.0, 1.0 + float(ls_targets.size()) * 0.12)
		hands.target(ls_targets.back())
		var marker := _tablet_marker(ls_targets.size(), event.position)
		ls_target_markers.append(marker)
		if ls_tablet_hint != null:
			ls_tablet_hint.text = "CLICK 3 TARGET LOCATIONS ON NUKETOWN  (%d / 3)   •   [ESC] CANCEL" % ls_targets.size()
		if ls_targets.size() >= 3:
			_close_lightning_tablet(true)


func _launch_lightning_strike(targets: Array[Vector3]) -> void:
	if score_popup_label != null:
		score_popup_label.text = "LIGHTNING STRIKE INBOUND"
		score_popup_timer = 2.4
	streaks.lightning(targets, randi() % 90000)


func _launch_swarm() -> void:
	if score_popup_label != null:
		score_popup_label.text = "FRIENDLY SWARM INBOUND"
		score_popup_timer = 2.8
	streaks.swarm(randi() % 90000)


func _streak_blast(blast_pos: Vector3, is_swarm: bool) -> void:
	if hands.note("streak",[blast_pos,is_swarm]): return
	hands.quiet += 1
	_draw_streak_blast(blast_pos,is_swarm)
	hands.quiet -= 1

func _draw_streak_blast(blast_pos: Vector3, is_swarm: bool) -> void:
	_play_sound("bo2_streaks_jet_boom", -6.5 if is_swarm else -0.5, randf_range(0.92, 1.08))
	_play_sound("mw3_equip_explode_lfe", -5.0 if is_swarm else 1.5, 0.88)
	for _k in 10:
		var v := Vector3(randf_range(-4.2, 4.2), randf_range(1.8, 6.2), randf_range(-4.2, 4.2))
		_spawn_fx_sprite("exp_fireball.png", blast_pos + Vector3.UP * 0.3, v, 1.1, 3.2, 0.58, true, -1.2, 1, Color(1.0, 0.62, 0.20, 0.96))
	for _k in 8:
		var v2 := Vector3(randf_range(-3.6, 3.6), randf_range(1.6, 4.8), randf_range(-3.6, 3.6))
		_spawn_fx_sprite("__soft_smoke__", blast_pos + Vector3.UP * 0.4, v2, 1.6, 4.2, 1.65, false, -0.2, 1, Color(0.28, 0.26, 0.24, 0.62), true)
	var fl := OmniLight3D.new()
	fl.light_color = Color(1.0, 0.58, 0.16)
	fl.light_energy = 18.0
	fl.omni_range = 18.0
	add_child(fl)
	fl.global_position = blast_pos + Vector3.UP * 0.5
	tracers.append({"node": fl, "ttl": 0.22})
	var pd := blast_pos.distance_to(actor.position)
	if pd < 22.0 and not hands.watching():
		var sh := clampf(1.0 - pd / 22.0, 0.1, 1.0)
		viewkick_vel.x += deg_to_rad(5.5 * sh)
		viewkick_vel.y += deg_to_rad(randf_range(-3.5, 3.5) * sh)


func _detonate_streak_explosion(blast_pos: Vector3, max_dmg: float, min_dmg: float, radius: float, kill_tag: String) -> void:
	var is_swarm := (kill_tag == "SWARM")
	var cause := "swarm" if is_swarm else "lightning"
	_streak_blast(blast_pos, is_swarm)
	for bot in bots:
		if not bot.alive or not _are_enemies(1, bot.team):
			continue
		var d := blast_pos.distance_to(bot.body.position + Vector3.UP * 0.9)
		if d <= radius:
			var dmg := int(round(lerpf(max_dmg, min_dmg, clampf(d / radius, 0.0, 1.0))))
			var push := (bot.body.position - blast_pos).normalized()
			_damage_bot(bot, perks.blast_on(bot, dmg), false, null, push, 11.0, blast_pos, false, cause)
	for ci in cars_list.size():
		if not cars_list[ci]["exploded"] and blast_pos.distance_to(cars_list[ci]["center"]) < radius + 1.5:
			_damage_car(ci, 200.0, cause)
	for wi in windows_list.size():
		if not windows_list[wi]["broken"] and blast_pos.distance_to(windows_list[wi]["center"]) < radius + 1.5:
			_shatter_window(wi)


# Preserve the settled pose with the pickup when its owner gets a new life.
# Only render geometry is retained, never a second AI or hitbox.
func _finish_bot_life(bot: BotActor) -> void:
	_detach_bolts(bot)
	var pack := bot.scav_pack
	bot.scav_pack = null
	if is_instance_valid(pack) and not pack.is_queued_for_deletion() and bot.skel:
		var remains := (load(BOT_SCENE_PATH) as PackedScene).instantiate() as Node3D
		remains.name = "FallenOperator"
		remains.process_mode = Node.PROCESS_MODE_DISABLED
		pack.add_child(remains)
		remains.global_transform = bot.visual.global_transform
		for mesh in Online.baked_gun(remains): mesh.hide() # it lies on the ground by itself
		var skeleton := remains.find_child("Skeleton3D",true,false) as Skeleton3D
		for i in skeleton.get_bone_count():
			skeleton.set_bone_pose(i,bot.skel.get_bone_pose(i))
		if bot.fall_pose and bot.fall_pose.active:
			var fall := preload("res://sunset/fall_pose.gd").new()
			skeleton.add_child(fall)
			fall.elapsed = bot.fall_pose.elapsed
			fall.seed_value = bot.fall_pose.seed_value
			fall.headshot = bot.fall_pose.headshot
			fall._process_modification()
			fall.queue_free()
	bot.ragdoll_active = false
	if bot.fall_pose: bot.fall_pose.active = false
	if bot.skel: bot.skel.reset_bone_poses()
	bot.prone_blend_left = 0.0
	bot.current_anim = ""
	bot.melee_timer = 0.0
	bot.melee_hit = 0.0
	bot.melee_wait = 0.0
	bot.torso_clip = ""
	bot.torso_time = 0.0
	bot.body.velocity = Vector3.ZERO
	if bot.anim and bot.anim.has_animation("stand_alert"):
		bot.anim.play("stand_alert",0.0)
		bot.anim.advance(0)

func _spawn_scavenger_pack(pos: Vector3, victim: BotActor = null) -> void:
	if not LoadoutConfig.has_perk("scavenger"):
		return
	if scav_pack_scene == null and ResourceLoader.exists("res://sunset/cast/equip/bo2_scavenger_pack.glb"):
		scav_pack_scene = load("res://sunset/cast/equip/bo2_scavenger_pack.glb") as PackedScene
	while scav_packs.size() >= 16:
		var old: Dictionary = scav_packs.pop_front()
		if is_instance_valid(old["node"]):
			(old["node"] as Node).queue_free()
	var pack := Node3D.new()
	if scav_pack_scene != null:
		var inst := scav_pack_scene.instantiate() as Node3D
		if inst != null:
			inst.scale = Vector3.ONE * 1.15
			inst.rotation.x = PI * 0.5
			pack.add_child(inst)
			# The model pivot is off-center. Place the rotated base on the floor.
			var bounds := AABB()
			for part: MeshInstance3D in inst.find_children("*","MeshInstance3D",true,false):
				var box: AABB = inst.transform * part.transform * part.get_aabb()
				bounds = bounds.merge(box) if bounds.has_volume() else box
			inst.position = Vector3(-bounds.get_center().x,-bounds.position.y,-bounds.get_center().z)
	add_child(pack)
	var rq := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.9, pos + Vector3.DOWN * 12.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(rq)
	pack.global_position = hit.get("position",pos)
	if not hit.is_empty() and hit.normal.y > 0.6:
		pack.quaternion = Quaternion(Vector3.UP,hit.normal)
	scav_packs.append({"node":pack,"ttl":25.0})
	if victim: victim.scav_pack = pack


func _update_scavenger_packs(delta: float) -> void:
	drops.update(delta)
	if scav_icon_timer > 0.0:
		scav_icon_timer = maxf(0.0, scav_icon_timer - delta)
		if scav_icon_rect != null:
			scav_icon_rect.visible = scav_icon_timer > 0.0
			scav_icon_rect.modulate.a = clampf(scav_icon_timer / 0.35, 0.0, 1.0)
	if scav_packs.is_empty():
		return
	var can_pick := (not player_dead) and (not killcam_active) and (not prematch_active) and LoadoutConfig.has_perk("scavenger")
	for i in range(scav_packs.size() - 1, -1, -1):
		var pk: Dictionary = scav_packs[i]
		var n: Node3D = pk["node"]
		if not is_instance_valid(n):
			scav_packs.remove_at(i)
			continue
		pk["ttl"] = float(pk["ttl"]) - delta
		if float(pk["ttl"]) <= 0.0:
			n.queue_free()
			scav_packs.remove_at(i)
			continue
		if can_pick:
			var diff := n.global_position - actor.position
			if Vector2(diff.x, diff.z).length() <= 1.45 and absf(diff.y) <= 1.5:
				# Authentic BO2 Scavenger resupply: +1 mag reserve for both weapons + 1 lethal + 1 tactical
				weapon_reserve[active_weapon] = reserve
				for s in (0 if infection and infection.has_knife(null) else 2):
					if attach.resupply(s): continue
					var mag_sz := _slot_clip_size(s)
					var max_res := int(slot_stats[s].get("max_ammo", mag_sz * 4)) if s < slot_stats.size() else (mag_sz * 4)
					max_res = maxi(max_res, _slot_start_ammo(s))
					weapon_reserve[s] = mini(max_res, int(weapon_reserve[s]) + mag_sz)
				reserve = int(weapon_reserve[active_weapon])
				var l_max := int(LoadoutConfig.get_lethal_def().get("count", 1))
				var t_max := int(LoadoutConfig.get_tactical_def().get("count", 2))
				if not (infection and infection.has_knife(null)): # the infected only carry a knife
					lethal_ammo = mini(l_max, lethal_ammo + 1)
					tactical_ammo = mini(t_max, tactical_ammo + 1)
				_play_sound("bo2_streaks_bo2_scavenger_pickup", -3.5, 1.0)
				tally.perk("scavenger")
				scav_icon_timer = 1.15
				if scav_icon_rect != null:
					scav_icon_rect.visible = true
					scav_icon_rect.modulate.a = 1.0
				n.queue_free()
				scav_packs.remove_at(i)


func _update_killstreaks(delta: float) -> void:
	_update_streak_anim(delta)
	# 0. Multi-kill window, BO2 Medal Popup queue, and MW3 M.O.A.B. countdown
	if multikill_timer > 0.0:
		multikill_timer = maxf(0.0, multikill_timer - delta)
		if multikill_timer <= 0.0:
			multikill_count = 0
	if medal_timer > 0.0:
		medal_timer = maxf(0.0, medal_timer - delta)
		if medal_box != null:
			medal_box.modulate.a = clampf(medal_timer / 0.35, 0.0, 1.0)
			if medal_timer <= 0.0:
				medal_box.visible = false
	elif not medal_queue.is_empty() and medal_box != null:
		var m: Dictionary = medal_queue.pop_front()
		var mp: String = str(m["icon"])
		medal_icon_rect.texture = _effect_texture(mp)
		medal_title_lbl.text = str(m["title"])
		medal_sub_lbl.text = str(m["sub"])
		medal_box.modulate.a = 1.0
		medal_box.visible = true
		medal_timer = 1.85 if medal_queue.size() < 2 else 1.0
	_update_streak_world(delta)


# Goes on while the player is dead.
func _update_streak_world(delta: float) -> void:
	if moab_countdown > 0.0:
		moab_countdown = maxf(0.0, moab_countdown - delta)
		var msec := ceili(moab_countdown)
		if moab_hud_num != null:
			moab_hud_num.text = "%.1f" % moab_countdown
		if msec != moab_last_sec and msec >= 1:
			moab_last_sec = msec
			_moab_cue("bo2_streaks_moab_pulse", -9.0, 1.15 if msec <= 3 else 1.0)
		if moab_countdown <= 0.0:
			_detonate_moab()

	# 1. BO2 UAV orbiting far & high in Nuketown's sky
	if uav_active_timer > 0.0:
		uav_active_timer = maxf(0.0, uav_active_timer - delta)
		if uav_node != null and is_instance_valid(uav_node):
			perks.steer(uav_node, online.me if online else -1, uav_active_timer)
		if uav_active_timer <= 0.0:
			_end_uav()

	# 2. Jets, bombs and drones, also those of other players
	streaks.update(delta)
