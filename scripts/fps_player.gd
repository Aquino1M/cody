extends CharacterBody3D

signal stats_changed
signal interaction_prompt_changed(prompt_text: String)
signal hit_feedback(is_headshot: bool, is_kill: bool, damage: int, world_pos: Vector3, pts: int)
signal game_message(text: String, color: Color)
signal open_armory_requested
signal player_died
signal directional_damage(angle_rad: float)

const GRAVITY := 21.0
const JUMP_SPEED := 7.6
const WALK_SPEED := 5.2
const SPRINT_SPEED := 8.2

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var weapon_pivot: Node3D = $Head/Camera3D/WeaponPivot
@onready var muzzle_flash: MeshInstance3D = $Head/Camera3D/WeaponPivot/MuzzleFlash
@onready var weapon_holder: Node3D = $Head/Camera3D/WeaponPivot/WeaponModelHolder
@onready var hands_root: Node3D = $Head/Camera3D/WeaponPivot/Hands

var world_ref: Node = null
var inspector_mode: bool = false

var max_hp: float = 100.0
var hp: float = 100.0
var consumables := {"medkit": 1, "grenades": 2}
var active_perks: Dictionary = {}
var pack_a_punched: Dictionary = {}
var loadout: Array[String] = ["pistol"]
var current_weapon: String = "pistol"
var ammo: Dictionary = {}
var upgrades: Dictionary = {}

# Movement & Sprint & Jump
var yaw: float = 0.0
var pitch: float = 0.0
var sprint_blend: float = 0.0
var landing_spring: float = 0.0
var was_on_floor: bool = true
var footstep_timer: float = 0.0
var bob_phase: float = 0.0

# Weapon Spring-Damper Recoil & Mouse Sway (COD AAA separated from mouse input)
var recoil_pos: Vector3 = Vector3.ZERO
var recoil_pos_vel: Vector3 = Vector3.ZERO
var recoil_rot: Vector3 = Vector3.ZERO
var recoil_rot_vel: Vector3 = Vector3.ZERO
var recoil_target: Vector2 = Vector2.ZERO
var recoil_current: Vector2 = Vector2.ZERO
var cam_kick: Vector2 = Vector2.ZERO
var cam_kick_vel: Vector2 = Vector2.ZERO
var sway_offset: Vector2 = Vector2.ZERO
var strafe_tilt: float = 0.0

# Firing & Reload 4-stage Animation
var fire_cooldown: float = 0.0
var reloading: bool = false
var reload_elapsed: float = 0.0
var reload_duration: float = 0.85
var reload_stage: int = 0
var muzzle_flash_timer: float = 0.0
var hands_anim: AnimationPlayer = null
var hands_model_node: Node3D = null
var grip_mount_node: Node3D = null
var trigger_pull: float = 0.0
var _skel_ref: Skeleton3D = null
var _idx_bone_r: Array[int] = []
var _left_bones: Dictionary = {}
var _left_fingers: Array[int] = []
var _left_thumb_bones: Array[int] = []
var _melee_anim_t: float = 0.0
var _was_aiming: bool = false
var _was_low_hp: bool = false
var _sight_mode: int = 0 # 0=DUSKLINE RED DOT, 1=DUSKLINE HOLO EOTECH, 2=TACTICAL GREEN HOLO
var _optic_lens_mi: MeshInstance3D = null
var _optic_shader_mat: ShaderMaterial = null
var _dusk_sight_red_nodes: Array[Node3D] = []
var _dusk_sight_holo_nodes: Array[Node3D] = []
var _dusk_magnifier_nodes: Array[Node3D] = []
var _dusk_red_glass_mi: MeshInstance3D = null
var _dusk_holo_glass_mi: MeshInstance3D = null
var _dusk_mag_lens_mi: MeshInstance3D = null
var _dusk_root: Node3D = null
var _has_cur_optic_local: bool = false
var _cur_optic_local: Vector3 = Vector3(0.0, 0.12, -0.11)
var _cur_optic_eye_dist: float = 0.115
var _cur_magnified: bool = false
# Duskline camera springs (recoilPitch, recoilYaw, landDip, roll) & progressive burst/ADS state
var _cam_rec_p: float = 0.0
var _cam_rec_pv: float = 0.0
var _cam_rec_y: float = 0.0
var _cam_rec_yv: float = 0.0
var _cam_land_x: float = 0.0
var _cam_land_v: float = 0.0
var _cam_roll_x: float = 0.0
var _cam_roll_v: float = 0.0
var _ads_t: float = 0.0
var _air_t: float = 0.0
var _step_accum: int = 0
var _shots_in_burst: int = 0
var _burst_reset_t: float = 0.0
# Duskline real animated GLB weapon parts (bolt, charging_handle, mag, pump, trigger)
var _part_bolt: Node3D = null
var _part_charge: Node3D = null
var _part_mag: Node3D = null
var _part_pump: Node3D = null
var _part_trigger: Node3D = null
var _part_rest: Dictionary = {}
var _bolt_anim: float = 0.0
var _pump_anim: float = 0.0
# Duskline 6-DOF damped harmonic springs (x, vel)
var _lean_target: float = 0.0
var _lean_x: float = 0.0
var _lean_vel: float = 0.0
var _lean_lag_x: float = 0.0
var _lean_lag_vel: float = 0.0
var _seat_x: float = 0.0
var _seat_vel: float = 0.0
var _land_x: float = 0.0
var _land_vel: float = 0.0
var _sway_sx: float = 0.0
var _sway_svx: float = 0.0
var _sway_sy: float = 0.0
var _sway_svy: float = 0.0
var _sway_sz: float = 0.0
var _sway_svz: float = 0.0
var _kick_z: float = 0.0
var _kick_zv: float = 0.0
var _kick_y: float = 0.0
var _kick_yv: float = 0.0
var _kick_p: float = 0.0
var _kick_pv: float = 0.0
var _kick_yaw: float = 0.0
var _kick_yawv: float = 0.0
var _kick_r: float = 0.0
var _kick_rv: float = 0.0
var _prev_ads_blend: float = 0.0
var _reload_bump_stage: int = 0
var _arms_scale: float = 0.96
var _cur_grip_local: Vector3 = Vector3(0.0, -0.025, 0.11)
var _cur_sight_above_grip: float = 0.095
var _cur_forend_local: Vector3 = Vector3(0.0, 0.0, 0.0)
var _cur_mag_local: Vector3 = Vector3(0.0, -0.095, -0.10)
var _cur_is_pistol: bool = true
var _cur_left_mode: String = "handguard" # "cup" | "foregrip" | "handguard"
var _ik_blend: float = 1.0
var _wall_pullback: float = 0.0
var _right_hand_anchor: Marker3D = null
var _left_hand_anchor: Marker3D = null

# Exact right palm pocket in fps_arms local coordinates (before rot.y=PI):
# Calibrated so palm wraps the pistol grip cleanly below the receiver/slide with index finger on trigger guard
const ARM_RIGHT_POCKET_BASE := Vector3(-0.172, 0.088, 0.576)
const L1_LEN := 0.2828
const L2_LEN := 0.2538

# AAA Per-Weapon Grip Anchor & Viewmodel Framing Database (all 29 weapons):
# grip_pct (0=rear .. 1=muzzle), forend_pct (-1=two-hand pistol cup, >0=handguard/foregrip),
# grip_rise (m UP from bottom of pistol grip to palm web), hip (camera offset), rot (deg), ads_z, left_mode
const WEAPON_SPECS := {
	"pistol":          {"grip_pct": 0.22, "forend_pct": -1.0, "grip_rise": 0.114, "hip": Vector3(0.155, -0.164, -0.225), "rot": Vector3(2.0, 4.0, -2.8), "ads_z": -0.27, "ads_drop": 0.002, "left_mode": "cup"},
	"glock19":         {"grip_pct": 0.22, "forend_pct": -1.0, "grip_rise": 0.112, "hip": Vector3(0.155, -0.164, -0.225), "rot": Vector3(2.0, 4.0, -2.8), "ads_z": -0.27, "ads_drop": 0.002, "left_mode": "cup"},
	"deagle":          {"grip_pct": 0.22, "forend_pct": -1.0, "grip_rise": 0.110, "hip": Vector3(0.158, -0.166, -0.232), "rot": Vector3(2.2, 4.0, -3.0), "ads_z": -0.28, "ads_drop": 0.002, "left_mode": "cup"},
	"revolver":        {"grip_pct": 0.20, "forend_pct": -1.0, "grip_rise": 0.106, "hip": Vector3(0.156, -0.164, -0.228), "rot": Vector3(2.0, 3.6, -2.6), "ads_z": -0.27, "ads_drop": 0.002, "left_mode": "cup"},
	"mp5":             {"grip_pct": 0.32, "forend_pct": 0.68, "grip_rise": 0.070, "hip": Vector3(0.168, -0.174, -0.215), "rot": Vector3(1.5, 4.2, -2.6), "ads_z": -0.28, "ads_drop": 0.002, "left_mode": "handguard"},
	"ump":             {"grip_pct": 0.32, "forend_pct": 0.68, "grip_rise": 0.104, "hip": Vector3(0.168, -0.174, -0.220), "rot": Vector3(1.5, 4.2, -2.6), "ads_z": -0.28, "ads_drop": 0.003, "left_mode": "handguard"},
	"aks74u":          {"grip_pct": 0.30, "forend_pct": 0.66, "grip_rise": 0.070, "hip": Vector3(0.170, -0.176, -0.222), "rot": Vector3(1.4, 4.0, -2.5), "ads_z": -0.29, "ads_drop": 0.002, "left_mode": "handguard"},
	"vector":          {"grip_pct": 0.33, "forend_pct": 0.66, "grip_rise": 0.068, "hip": Vector3(0.168, -0.174, -0.218), "rot": Vector3(1.5, 4.2, -2.6), "ads_z": -0.28, "ads_drop": 0.003, "left_mode": "foregrip"},
	"p90":             {"grip_pct": 0.64, "forend_pct": 0.82, "grip_rise": 0.078, "hip": Vector3(0.170, -0.174, -0.232), "rot": Vector3(1.5, 4.0, -2.6), "ads_z": -0.30, "ads_drop": 0.003, "left_mode": "foregrip"},
	"rifle":           {"grip_pct": 0.28, "forend_pct": 0.66, "grip_rise": 0.068, "hip": Vector3(0.172, -0.176, -0.224), "rot": Vector3(1.2, 3.6, -2.3), "ads_z": -0.30, "ads_drop": 0.003, "left_mode": "handguard"},
	"m16a4":           {"grip_pct": 0.28, "forend_pct": 0.66, "grip_rise": 0.070, "hip": Vector3(0.172, -0.176, -0.225), "rot": Vector3(1.2, 3.6, -2.3), "ads_z": -0.30, "ads_drop": 0.002, "left_mode": "handguard"},
	"scar_h":          {"grip_pct": 0.30, "forend_pct": 0.66, "grip_rise": 0.072, "hip": Vector3(0.174, -0.176, -0.226), "rot": Vector3(1.3, 3.6, -2.3), "ads_z": -0.30, "ads_drop": 0.002, "left_mode": "handguard"},
	"ak47":            {"grip_pct": 0.27, "forend_pct": 0.67, "grip_rise": 0.066, "hip": Vector3(0.174, -0.178, -0.222), "rot": Vector3(1.3, 3.6, -2.4), "ads_z": -0.30, "ads_drop": 0.002, "left_mode": "handguard"},
	"famas":           {"grip_pct": 0.26, "forend_pct": 0.62, "grip_rise": 0.098, "hip": Vector3(0.170, -0.174, -0.220), "rot": Vector3(1.4, 3.8, -2.5), "ads_z": -0.29, "ads_drop": 0.003, "left_mode": "foregrip"},
	"scar":            {"grip_pct": 0.34, "forend_pct": 0.68, "grip_rise": 0.080, "hip": Vector3(0.174, -0.176, -0.226), "rot": Vector3(1.3, 3.6, -2.4), "ads_z": -0.30, "ads_drop": 0.003, "left_mode": "handguard"},
	"aug":             {"grip_pct": 0.42, "forend_pct": 0.62, "grip_rise": 0.076, "hip": Vector3(0.172, -0.176, -0.224), "rot": Vector3(1.3, 3.8, -2.5), "ads_z": -0.29, "ads_drop": 0.003, "left_mode": "foregrip"},
	"burstRifle":      {"grip_pct": 0.25, "forend_pct": 0.60, "grip_rise": 0.064, "hip": Vector3(0.174, -0.178, -0.224), "rot": Vector3(1.2, 3.6, -2.3), "ads_z": -0.30, "ads_drop": 0.003, "left_mode": "handguard"},
	"shotgun":         {"grip_pct": 0.26, "forend_pct": 0.72, "grip_rise": 0.032, "hip": Vector3(0.174, -0.178, -0.224), "rot": Vector3(1.5, 3.6, -2.3), "ads_z": -0.30, "ads_drop": 0.002, "left_mode": "handguard"},
	"spas12":          {"grip_pct": 0.28, "forend_pct": 0.68, "grip_rise": 0.064, "hip": Vector3(0.174, -0.178, -0.225), "rot": Vector3(1.5, 3.6, -2.3), "ads_z": -0.30, "ads_drop": 0.002, "left_mode": "handguard"},
	"autoShotgun":     {"grip_pct": 0.34, "forend_pct": 0.68, "grip_rise": 0.078, "hip": Vector3(0.174, -0.176, -0.226), "rot": Vector3(1.4, 3.6, -2.4), "ads_z": -0.30, "ads_drop": 0.003, "left_mode": "handguard"},
	"tacticalShotgun": {"grip_pct": 0.34, "forend_pct": 0.68, "grip_rise": 0.078, "hip": Vector3(0.174, -0.176, -0.226), "rot": Vector3(1.4, 3.6, -2.4), "ads_z": -0.30, "ads_drop": 0.003, "left_mode": "handguard"},
	"lmg":             {"grip_pct": 0.26, "forend_pct": 0.58, "grip_rise": 0.062, "hip": Vector3(0.176, -0.178, -0.232), "rot": Vector3(1.0, 3.4, -2.1), "ads_z": -0.31, "ads_drop": 0.003, "left_mode": "handguard"},
	"rpd":             {"grip_pct": 0.26, "forend_pct": 0.62, "grip_rise": 0.068, "hip": Vector3(0.176, -0.178, -0.232), "rot": Vector3(1.0, 3.4, -2.1), "ads_z": -0.31, "ads_drop": 0.002, "left_mode": "handguard"},
	"awp":             {"grip_pct": 0.24, "forend_pct": 0.56, "grip_rise": 0.064, "hip": Vector3(0.176, -0.178, -0.232), "rot": Vector3(1.0, 3.6, -2.2), "ads_z": -0.31, "ads_drop": 0.003, "left_mode": "handguard"},
	"barrett50":       {"grip_pct": 0.26, "forend_pct": 0.58, "grip_rise": 0.068, "hip": Vector3(0.178, -0.178, -0.236), "rot": Vector3(1.0, 3.6, -2.2), "ads_z": -0.31, "ads_drop": 0.002, "left_mode": "handguard"},
	"dragunov":        {"grip_pct": 0.26, "forend_pct": 0.58, "grip_rise": 0.066, "hip": Vector3(0.176, -0.178, -0.234), "rot": Vector3(1.0, 3.6, -2.2), "ads_z": -0.31, "ads_drop": 0.002, "left_mode": "handguard"},
	"energy":          {"grip_pct": 0.25, "forend_pct": 0.58, "grip_rise": 0.064, "hip": Vector3(0.174, -0.176, -0.230), "rot": Vector3(1.2, 3.6, -2.3), "ads_z": -0.30, "ads_drop": 0.003, "left_mode": "handguard"},
	"ray_blaster":     {"grip_pct": 0.24, "forend_pct": -1.0, "grip_rise": 0.110, "hip": Vector3(0.158, -0.164, -0.230), "rot": Vector3(1.8, 4.0, -2.8), "ads_z": -0.28, "ads_drop": 0.002, "left_mode": "cup"},
	"plasma_repeater": {"grip_pct": 0.32, "forend_pct": 0.66, "grip_rise": 0.074, "hip": Vector3(0.170, -0.174, -0.224), "rot": Vector3(1.4, 3.8, -2.5), "ads_z": -0.29, "ads_drop": 0.002, "left_mode": "handguard"},
}

# Bullet Hole Decal & Procedural PBR Weapon Detail Textures + Zero-Alloc VFX Pools
const DECAL_POOL_SIZE := 24
const DEBRIS_POOL_SIZE := 24
const CASING_POOL_SIZE := 12
const DMG_NUM_POOL_SIZE := 10

var _bullet_hole_tex: ImageTexture = null
static var _s_gun_normal_tex: ImageTexture = null
static var _s_gun_rough_tex: ImageTexture = null
static var _s_glove_arm_mat: ShaderMaterial = null
static var _s_sight_frame_mat: StandardMaterial3D = null
static var _s_sight_glass_mat: StandardMaterial3D = null
static var _s_sight_red_mat: StandardMaterial3D = null
static var _s_sight_cyan_mat: StandardMaterial3D = null
static var _s_sight_pap_mat: StandardMaterial3D = null
static var _s_sight_tritium_g_mat: StandardMaterial3D = null
static var _s_sight_tritium_o_mat: StandardMaterial3D = null
static var _s_grenade_mat: StandardMaterial3D = null
static var _s_pap_mat: StandardMaterial3D = null
static var _s_weapon_mat_cache: Dictionary = {}
static var _s_weapon_geom_cache: Dictionary = {}

var _sh_rest_pos: Vector3 = Vector3.ZERO
var _sh_rest_valid: bool = false
var _bob_weight: float = 0.0
var _damage_grace: float = 0.0
var _hp_regen_delay: float = 0.0
var _hp_regen_tick: float = 0.0
var _use_cooldown: float = 0.0
var _swap_cooldown: float = 0.0
var _is_dead: bool = false
var downed: bool = false
var bleedout_timer: float = 0.0
enum MoveState { IDLE, WALK, SPRINT, CROUCH, SLIDE, AIR, DOWNED }
var move_state: int = MoveState.IDLE
var _crouch_blend: float = 0.0
var _slide_timer: float = 0.0
var _slide_cooldown: float = 0.0
var _slide_blend: float = 0.0
var _slide_dir: Vector3 = Vector3.ZERO
var _melee_cooldown: float = 0.0
var _heartbeat_timer: float = 0.0
var _kill_streak: int = 0
var _kill_streak_timer: float = 0.0
var _headshot_streak: int = 0
var match_headshots: int = 0
var match_revives: int = 0
var match_downs: int = 0
var stamina: float = 100.0
var max_stamina: float = 100.0
var _sprint_exhausted: bool = false
var _spray_heat: float = 0.0
var _trauma: float = 0.0
var _noise_t: float = 0.0
var _shake_noise: FastNoiseLite = null
var _breath_phase: float = 0.0
var _fall_vy: float = 0.0
var inspecting: bool = false
var _inspect_timer: float = 0.0
var _muzzle_light: OmniLight3D = null
var _muzzle_light_timer: float = 0.0
var _ads_blend: float = 0.0
var spectating_name: String = ""
var aiming_at_enemy: bool = false
var _head_y_cur: float = 1.66
var _warmup_nodes: Array[MeshInstance3D] = []

var _vfx_pool_root: Node3D = null
var _decal_pool: Array[MeshInstance3D] = []
var _pap_aura_node: Node3D = null
var _decal_idx: int = 0
var _decals: Array[Node3D] = []

var _debris_pool: Array[MeshInstance3D] = []
var _debris_idx: int = 0
var _casing_pool: Array[MeshInstance3D] = []
var _casing_idx: int = 0
var _dmg_num_pool: Array[Label3D] = []
var _dmg_num_idx: int = 0
var _dmg_num_list: Array[Dictionary] = []

var _shared_decal_mesh: QuadMesh = null
var _shared_debris_mesh: BoxMesh = null
var _shared_casing_mesh: CylinderMesh = null

var _mat_decal_stone: StandardMaterial3D = null
var _mat_decal_metal: StandardMaterial3D = null
var _mat_debris_stone: StandardMaterial3D = null
var _mat_debris_spark: StandardMaterial3D = null
var _mat_blood: StandardMaterial3D = null
var _mat_casing_brass: StandardMaterial3D = null

var _debris_list: Array[Dictionary] = []
var _grenades: Array[Dictionary] = []
var _ray_query: PhysicsRayQueryParameters3D = null
var _grenade_ray: PhysicsRayQueryParameters3D = null
var _prompt_timer: float = 0.0
var _last_prompt: String = ""
var _warmup_frames: int = 2
var third_person: bool = false
var _tp_body: Node3D = null
var _tp_name_lbl: Label3D = null
var _tp_anim: AnimationPlayer = null
var _tp_dusk_skel: Skeleton3D = null
var _tp_anim_time: float = 0.0
var _tp_weapon_mount: Node3D = null
var _tp_shoot_timer: float = 0.0
var _tp_hit_timer: float = 0.0

func _ready() -> void:
	_shake_noise = FastNoiseLite.new()
	_shake_noise.seed = 9351
	_shake_noise.frequency = 3.2
	_build_bullet_hole_texture()
	_build_weapon_detail_textures()
	_build_fps_hands()
	if not inspector_mode:
		_build_third_person_body()
		_setup_star_muzzle_flash()
	if inspector_mode:
		set_physics_process(false)
		set_process_unhandled_input(false)
		reset_player()
		return
	reset_player()
	_init_vfx_pools()
	call_deferred("_warmup_vfx_shaders")

static func clear_static_caches() -> void:
	_s_gun_normal_tex = null
	_s_gun_rough_tex = null
	_s_glove_arm_mat = null
	_s_grenade_mat = null
	_s_sight_frame_mat = null
	_s_sight_glass_mat = null
	_s_sight_red_mat = null
	_s_sight_cyan_mat = null
	_s_sight_pap_mat = null
	_s_dusk_optic_shader = null
	_s_sight_tritium_g_mat = null
	_s_sight_tritium_o_mat = null
	_s_pap_mat = null
	_s_weapon_mat_cache.clear()
	_s_weapon_geom_cache.clear()

func _exit_tree() -> void:
	_decal_pool.clear()
	_debris_pool.clear()
	_casing_pool.clear()
	_dmg_num_pool.clear()
	_dmg_num_list.clear()
	_debris_list.clear()
	_grenades.clear()
	_decals.clear()
	_warmup_nodes.clear()
	_ray_query = null
	_grenade_ray = null

func apply_inspector_preview(wep_id: String, sk_id: String) -> void:
	current_weapon = wep_id if GameData.WEAPONS.has(wep_id) else "ak47"
	var prev_had: bool = GameData.save_data["skin_by_weapon"].has(current_weapon)
	var prev_val := str(GameData.save_data["skin_by_weapon"].get(current_weapon, ""))
	var prev_owned: bool = bool(GameData.save_data["owned_skins"].get(sk_id, false))
	GameData.save_data["owned_skins"][sk_id] = true
	GameData.save_data["skin_by_weapon"][current_weapon] = sk_id
	_rebuild_weapon_model()
	if prev_had:
		GameData.save_data["skin_by_weapon"][current_weapon] = prev_val
	else:
		GameData.save_data["skin_by_weapon"].erase(current_weapon)
	if not prev_owned and sk_id != "standard":
		GameData.save_data["owned_skins"].erase(sk_id)
	if hands_anim and hands_anim.has_animation("Idle"):
		hands_anim.play("Idle")
		hands_anim.seek(0.05, true)
	_apply_weapon_arm_pose()

func reset_player() -> void:
	max_hp = 100.0
	hp = 100.0
	_is_dead = false
	downed = false
	bleedout_timer = 0.0
	move_state = MoveState.IDLE
	_crouch_blend = 0.0
	_slide_timer = 0.0
	_melee_cooldown = 0.0
	_kill_streak = 0
	_headshot_streak = 0
	match_headshots = 0
	match_revives = 0
	match_downs = 0
	stamina = 100.0
	max_stamina = 100.0
	_sprint_exhausted = false
	_spray_heat = 0.0
	_trauma = 0.0
	_breath_phase = 0.0
	_fall_vy = 0.0
	inspecting = false
	_inspect_timer = 0.0
	_muzzle_light_timer = 0.0
	if is_instance_valid(_muzzle_light):
		_muzzle_light.visible = false
	spectating_name = ""
	_head_y_cur = 1.66
	_damage_grace = 0.0
	_use_cooldown = 0.0
	_swap_cooldown = 0.0
	consumables = {"medkit": 1, "grenades": 2}
	active_perks.clear()
	pack_a_punched.clear()
	# Always start every Zombies match with the starter 1911 Pistol (COD BO2 Zombies rule)
	var start_wid: String = GameData.get_equipped_weapon() if (inspector_mode and GameData) else "pistol"
	loadout = [start_wid]
	current_weapon = start_wid
	upgrades.clear()
	ammo.clear()
	for k in GameData.WEAPONS.keys():
		var w: Dictionary = GameData.WEAPONS[k]
		upgrades[k] = {"damage": 0, "rate": 0, "mag": 0}
		var st_init := get_weapon_stats(k)
		ammo[k] = {"mag": int(st_init["mag"]), "reserve": int(w["reserve"])}
	reloading = false
	fire_cooldown = 0.0
	trigger_pull = 0.0
	_bob_weight = 0.0
	velocity = Vector3.ZERO
	recoil_pos = Vector3.ZERO
	recoil_pos_vel = Vector3.ZERO
	recoil_rot = Vector3.ZERO
	recoil_rot_vel = Vector3.ZERO
	recoil_target = Vector2.ZERO
	recoil_current = Vector2.ZERO
	cam_kick = Vector2.ZERO
	cam_kick_vel = Vector2.ZERO
	sway_offset = Vector2.ZERO
	if is_instance_valid(muzzle_flash):
		muzzle_flash.visible = false
	third_person = false
	_tp_shoot_timer = 0.0
	_tp_hit_timer = 0.0
	if is_instance_valid(camera):
		camera.position = Vector3.ZERO
	if is_instance_valid(weapon_pivot):
		weapon_pivot.visible = true
	if is_instance_valid(_tp_body):
		_tp_body.visible = false
	for g in _grenades:
		if is_instance_valid(g.get("node")):
			(g["node"] as Node).queue_free()
	_grenades.clear()
	for d in _debris_list:
		if is_instance_valid(d.get("node")):
			(d["node"] as MeshInstance3D).visible = false
	_debris_list.clear()
	for dn in _dmg_num_list:
		if is_instance_valid(dn.get("node")):
			(dn["node"] as Label3D).visible = false
	_dmg_num_list.clear()
	apply_graphics_settings()

func apply_graphics_settings() -> void:
	if not is_instance_valid(camera):
		return
	var gq := int(GameData.save_data.get("graphics_quality", 1))
	camera.far = 96.0 if gq == 0 else (130.0 if gq == 1 else 180.0)
	if hands_anim:
		hands_anim.speed_scale = 1.0
	_rebuild_weapon_model()
	emit_signal("stats_changed")

func get_pap_level(wep_id: String) -> int:
	var v = pack_a_punched.get(wep_id, 0)
	if typeof(v) == TYPE_BOOL:
		return 1 if v else 0
	return maxi(0, int(v))

func get_weapon_stats(wep_id: String) -> Dictionary:
	var w: Dictionary = GameData.WEAPONS[wep_id]
	var u: Dictionary = upgrades.get(wep_id, {"damage": 0, "rate": 0, "mag": 0})
	var sk: Dictionary = GameData.get_weapon_skin(wep_id)
	var pap_lvl := get_pap_level(wep_id)
	var is_pap := pap_lvl > 0
	var pap_dmg := (float(w.get("pap_damage_mult", 2.2)) + float(pap_lvl - 1) * 0.85) if is_pap else 1.0
	var pap_mag := (float(w.get("pap_mag_mult", 1.75)) + float(pap_lvl - 1) * 0.30) if is_pap else 1.0
	var pap_rate := (1.18 + float(pap_lvl - 1) * 0.06) if is_pap else 1.0
	var pap_rel := maxf(0.55, 0.80 - float(pap_lvl - 1) * 0.05) if is_pap else 1.0
	var round_falloff := 1.0 if is_pap else maxf(0.40, 1.0 - float(maxi(0, GameData.match_round - 1)) * 0.075)
	var dtap := 1.35 if bool(active_perks.get("doubleTap", false)) else 1.0
	var sdk_dmg_m := float(ZombieSDK.get_active_mutator().get("player_dmg_mult", 1.0))
	return {
		"damage": float(w["damage"]) * (1.0 + float(u["damage"]) * 0.22) * pap_dmg * round_falloff * dtap * float(sk.get("dmg_mult", 1.0)) * sdk_dmg_m,
		"head_mult": float(w.get("head_mult", 2.0)),
		"rate": float(w["rate"]) * (1.0 + float(u["rate"]) * 0.14) * pap_rate * dtap * float(sk.get("rate_mult", 1.0)),
		"mag": int(round((int(w["mag"]) + int(u["mag"]) * int(w["mag_step"]) + int(sk.get("mag_bonus", 0))) * pap_mag)),
		"pellets": int(w["pellets"]),
		"spread": float(w["spread"]),
		"range": float(w["range"]),
		"falloff": float(w.get("falloff", float(w["range"]) * 0.45)),
		"recoil": float(w["recoil"]),
		"reload": float(w["reload"]) * pap_rel * (0.5 if bool(active_perks.get("speedCola", false)) else 1.0) * float(sk.get("reload_mult", 1.0)),
	}

func _is_input_blocked() -> bool:
	return Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless"

func _unhandled_input(event: InputEvent) -> void:
	if _is_dead or get_tree().paused or _is_input_blocked():
		return
	if event is InputEventMouseMotion:
		var sens: float = float(GameData.save_data["sensitivity"])
		var aiming := Input.is_action_pressed("ads") and not reloading
		var sens_mult := 0.65 if aiming else 1.0
		var y_sign := -1.0 if bool(GameData.save_data.get("invert_y", false)) else 1.0
		yaw -= event.relative.x * sens * sens_mult
		pitch = clampf(pitch - event.relative.y * sens * sens_mult * y_sign, -1.35, 1.35)
		sway_offset.x = clampf(sway_offset.x - event.relative.x * 0.00055, -0.045, 0.045)
		sway_offset.y = clampf(sway_offset.y + event.relative.y * 0.00055 * y_sign, -0.04, 0.04)
		# Duskline spring mouse-sway targets
		_sway_svx += clampf(event.relative.y * y_sign * 0.0045, -0.35, 0.35)
		_sway_svy += clampf(-event.relative.x * 0.0052, -0.40, 0.40)
		_sway_svz += clampf(-event.relative.x * 0.0036, -0.32, 0.32)
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if world_ref != null and world_ref.has_method("is_placing_defense") and world_ref.is_placing_defense():
			if mb.button_index == MOUSE_BUTTON_LEFT:
				world_ref.confirm_defense_placement(self)
				get_viewport().set_input_as_handled()
				return
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				world_ref.cancel_defense_placement()
				get_viewport().set_input_as_handled()
				return
		if (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN) and _swap_cooldown <= 0.0:
			_swap_cooldown = 0.14
			swap_weapon(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var ek := event as InputEventKey
		if world_ref != null and world_ref.has_method("is_placing_defense") and world_ref.is_placing_defense():
			if ek.keycode == KEY_R:
				world_ref.rotate_defense_placement()
				return
			elif ek.keycode == KEY_ESCAPE:
				world_ref.cancel_defense_placement()
				return
		if ek.keycode == KEY_4:
			if world_ref != null and world_ref.has_signal("defense_wheel_requested"):
				world_ref.emit_signal("defense_wheel_requested")
			return
		if ek.keycode == KEY_1:
			equip_slot(0)
			return
		elif ek.keycode == KEY_2:
			equip_slot(1)
			return
		elif ek.keycode == KEY_X:
			swap_weapon()
			return
		elif ek.keycode == KEY_V:
			toggle_third_person()
			return
		elif ek.keycode == KEY_F:
			try_melee()
			return
		elif ek.keycode == KEY_I:
			start_inspect()
			return
		elif ek.keycode == KEY_T:
			_cycle_sight_mode()
			return
	if event.is_action_pressed("inspect"):
		start_inspect()
	elif event.is_action_pressed("melee"):
		try_melee()
	elif event.is_action_pressed("swap_weapon"):
		swap_weapon()
	elif event.is_action_pressed("reload"):
		start_reload()
	elif event.is_action_pressed("medkit"):
		use_medkit()
	elif event.is_action_pressed("grenade"):
		throw_grenade()
	elif event.is_action_pressed("interact"):
		if world_ref and world_ref.has_method("try_interact"):
			world_ref.try_interact(self)

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	var dt := minf(delta, 0.05)
	_tp_shoot_timer = maxf(0.0, _tp_shoot_timer - dt)
	_tp_hit_timer = maxf(0.0, _tp_hit_timer - dt)
	_melee_cooldown = maxf(0.0, _melee_cooldown - dt)
	if _kill_streak_timer > 0.0:
		_kill_streak_timer -= dt
		if _kill_streak_timer <= 0.0:
			_kill_streak = 0
	if _is_dead:
		if is_instance_valid(_tp_body) and _tp_anim:
			if _tp_anim.current_animation != "Death01" and _tp_anim.has_animation("Death01"):
				_tp_anim.play("Death01", 0.1)
			_tp_anim.advance(dt)
		if world_ref != null and world_ref.has_method("get_alive_teammate_node"):
			var ally: Node3D = world_ref.get_alive_teammate_node()
			if is_instance_valid(ally) and is_instance_valid(camera):
				spectating_name = str(ally.name).trim_prefix("Remote_")
				var target_cam := ally.global_position + Vector3(0.0, 2.1, 2.8)
				camera.global_position = camera.global_position.lerp(target_cam, clampf(dt * 8.0, 0.0, 1.0))
				camera.look_at(ally.global_position + Vector3(0.0, 1.35, 0.0), Vector3.UP)
			else:
				spectating_name = ""
		return
	_damage_grace = maxf(0.0, _damage_grace - dt)
	_use_cooldown = maxf(0.0, _use_cooldown - dt)
	_swap_cooldown = maxf(0.0, _swap_cooldown - dt)
	_spray_heat = maxf(0.0, _spray_heat - dt * 2.8)
	_trauma = maxf(0.0, _trauma - dt * 1.65)
	_noise_t += dt
	_breath_phase = fmod(_breath_phase + dt * 2.1, TAU * 2.0)
	if _muzzle_light_timer > 0.0:
		_muzzle_light_timer -= dt
		if is_instance_valid(_muzzle_light):
			_muzzle_light.light_energy = clampf(_muzzle_light_timer / 0.04, 0.0, 1.0) * 0.72
			if _muzzle_light_timer <= 0.0:
				_muzzle_light.visible = false

	if downed:
		move_state = MoveState.DOWNED
		bleedout_timer -= dt
		if bleedout_timer <= 0.0:
			_finish_downed_death()
			return
		if not is_on_floor():
			velocity.y -= GRAVITY * dt
		var d_in := Vector2.ZERO if _is_input_blocked() else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var d_wish := (Basis(Vector3.UP, yaw) * Vector3(d_in.x, 0.0, d_in.y)).normalized()
		velocity.x = lerpf(velocity.x, d_wish.x * 1.15, clampf(8.0 * dt, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, d_wish.z * 1.15, clampf(8.0 * dt, 0.0, 1.0))
		move_and_slide()
		_head_y_cur = lerpf(_head_y_cur, 0.56, clampf(dt * 10.0, 0.0, 1.0))
		head.position.y = _head_y_cur
		head.rotation = Vector3(clampf(pitch + cam_kick.x, -1.3, 1.3), yaw + cam_kick.y, 0.06)
		if is_instance_valid(weapon_pivot):
			weapon_pivot.visible = false
		return

	# Gravity & Jump (Space) + SDK Mutator multipliers
	var sdk_mut := ZombieSDK.get_active_mutator()
	var g_mult := float(sdk_mut.get("gravity_mult", 1.0))
	var j_mult := float(sdk_mut.get("jump_mult", 1.0))
	if not is_on_floor():
		velocity.y -= GRAVITY * g_mult * dt
		_fall_vy = minf(_fall_vy, velocity.y)
	else:
		if not was_on_floor:
			var imp := absf(_fall_vy)
			landing_spring = -clampf(imp * 0.014, 0.04, 0.14)
			_cam_land_v += -clampf(imp * 0.16, 0.25, 1.35)
			_land_vel += -clampf(imp * 0.18, 0.35, 1.85)
			_kick_pv += -clampf(imp * 0.08, 0.0, 0.70)
			if _fall_vy < -8.5:
				AudioSynth.play_land_heavy()
				_trauma = minf(1.0, _trauma + 0.14)
			else:
				AudioSynth.play_tone(78.0, 0.055, "sine", 0.22, 42.0)
			if hands_anim and not reloading and hands_anim.has_animation("GroundImpact"):
				hands_anim.play("GroundImpact")
		_fall_vy = 0.0
		if not _is_input_blocked() and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_SPEED * j_mult
			_slide_timer = 0.0
			landing_spring = 0.04
			AudioSynth.play_tone(145.0, 0.06, "sine", 0.18, 220.0)
	was_on_floor = is_on_floor()

	# Horizontal Movement, Tactical Sprint, Stamina, Crouch & Slide State Machine
	var ui_blocked := _is_input_blocked()
	var input_dir := Vector2.ZERO if ui_blocked else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis := Basis(Vector3.UP, yaw)
	var wish_dir := (basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var aiming := (not ui_blocked) and Input.is_action_pressed("ads") and not reloading
	if aiming != _was_aiming:
		_was_aiming = aiming
		AudioSynth.play_ads(aiming)
	if aiming or ((not ui_blocked) and Input.is_action_pressed("shoot")) or reloading:
		inspecting = false
	var crouch_held := (not ui_blocked) and (Input.is_action_pressed("crouch") or Input.is_key_pressed(KEY_CTRL))
	var shift_held := (not ui_blocked) and Input.is_action_pressed("sprint") and not crouch_held and not _sprint_exhausted
	var shoot_held := (not ui_blocked) and Input.is_action_pressed("shoot")
	if (not ui_blocked) and Input.is_action_pressed("interact") and world_ref and world_ref.has_method("tick_hold_interact"):
		world_ref.tick_hold_interact(self, dt)
	elif Input.is_action_just_released("interact") and world_ref and "_win_repair_timer" in world_ref:
		world_ref._win_repair_timer = 0.0
	var has_stamin := bool(active_perks.get("staminUp", false))
	var sprinting := shift_held and wish_dir.length() > 0.1 and not aiming and not reloading and not shoot_held and fire_cooldown <= 0.0 and _slide_timer <= 0.0 and stamina > 0.5
	if sprinting:
		stamina = maxf(0.0, stamina - (8.5 if has_stamin else 17.5) * dt)
		if stamina <= 0.0:
			_sprint_exhausted = true
	else:
		stamina = minf(max_stamina, stamina + (36.0 if has_stamin else 22.0) * dt)
		if _sprint_exhausted and stamina >= 18.0:
			_sprint_exhausted = false

	# AAA COD Black Ops Tactical Slide: Sprint + Crouch (C or Ctrl) launches low high-momentum slide
	_slide_cooldown = maxf(0.0, _slide_cooldown - dt)
	var crouch_just := (not ui_blocked) and (Input.is_action_just_pressed("crouch") or (Input.is_key_pressed(KEY_CTRL) and not crouch_held))
	var cur_hspd := Vector2(velocity.x, velocity.z).length()
	if crouch_just and is_on_floor() and _slide_timer <= 0.0 and _slide_cooldown <= 0.0 and (shift_held or cur_hspd > 5.0) and cur_hspd > 4.0:
		_slide_timer = 0.78
		_slide_dir = wish_dir.normalized() if wish_dir.length() > 0.1 else Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()
		var sl_init := maxf(SPRINT_SPEED * 1.28, cur_hspd * 1.24)
		velocity.x = _slide_dir.x * sl_init
		velocity.z = _slide_dir.z * sl_init
		_cam_roll_v -= 0.90 # Duskline slide camera roll kick
		AudioSynth.play_slide()

	var sliding := _slide_timer > 0.0
	if sliding:
		_slide_timer = maxf(0.0, _slide_timer - dt)
		if _slide_timer <= 0.0:
			_slide_cooldown = 0.35
		# COD Slide-Cancel Jump
		if (not ui_blocked) and Input.is_action_just_pressed("jump") and is_on_floor():
			_slide_timer = 0.0
			_slide_cooldown = 0.30
			sliding = false
			velocity.y = JUMP_SPEED * 1.05
			AudioSynth.play_tone(145.0, 0.06, "sine", 0.18, 220.0)
	if sliding:
		move_state = MoveState.SLIDE
	elif not is_on_floor():
		move_state = MoveState.AIR
	elif crouch_held:
		move_state = MoveState.CROUCH
	elif sprinting:
		move_state = MoveState.SPRINT
	elif wish_dir.length() > 0.1:
		move_state = MoveState.WALK
	else:
		move_state = MoveState.IDLE

	_slide_blend = lerpf(_slide_blend, 1.0 if sliding else 0.0, clampf(dt * 14.0, 0.0, 1.0))
	_crouch_blend = lerpf(_crouch_blend, 1.0 if (crouch_held or sliding) else 0.0, clampf(dt * 13.0, 0.0, 1.0))
	var stamin_mult := 1.25 if bool(active_perks.get("staminUp", false)) else 1.0
	var skin_spd := 1.0 + float(GameData.get_weapon_skin(current_weapon).get("speed_bonus", 0.0))
	var move_speed := (SPRINT_SPEED if sprinting else (WALK_SPEED * 0.58 if crouch_held else (WALK_SPEED * 0.72 if aiming else WALK_SPEED))) * stamin_mult * skin_spd

	if sliding:
		var decay := exp(-dt * 1.9) # Duskline exact exponential slide friction decay
		velocity.x *= decay
		velocity.z *= decay
		if Vector2(velocity.x, velocity.z).length() < WALK_SPEED * 0.56:
			_slide_timer = 0.0
			_slide_cooldown = 0.30
	else:
		# Duskline exact exponential ground/air inertia (k=11 accel, k=13 stop, k=1.8 air, 0.82x backpedal)
		var back_m := 0.82 if input_dir.y > 0.1 else 1.0
		var k_damp := (11.0 if wish_dir.length_squared() > 0.01 else 13.0) if is_on_floor() else 1.8
		var f_damp := 1.0 - exp(-k_damp * dt)
		velocity.x = lerpf(velocity.x, wish_dir.x * move_speed * back_m, f_damp)
		velocity.z = lerpf(velocity.z, wish_dir.z * move_speed * back_m, f_damp)
	move_and_slide()

	# Low HP Heartbeat Audio + Duskline Breath Recovery
	if hp > 0.0 and hp <= max_hp * 0.30:
		_was_low_hp = true
		_heartbeat_timer -= dt
		if _heartbeat_timer <= 0.0:
			_heartbeat_timer = 0.72
			AudioSynth.play_heartbeat()
	elif _was_low_hp and hp >= max_hp * 0.55:
		_was_low_hp = false
		AudioSynth.play_breath_recover()

	# COD-style gradual HP regeneration after avoiding damage for 4.0s
	if hp > 0.0 and hp < max_hp:
		if _hp_regen_delay > 0.0:
			_hp_regen_delay -= dt
		else:
			hp = minf(max_hp, hp + 18.0 * dt)
			_hp_regen_tick -= dt
			if _hp_regen_tick <= 0.0 or hp >= max_hp:
				_hp_regen_tick = 0.15
				emit_signal("stats_changed")

	# Duskline Stride-Synced Footsteps & Headbob (step SFX lands at exact bottom of every stride)
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.40 and not sliding:
		var stride_len := 1.68 if sprinting else (0.98 if crouch_held else 1.32)
		bob_phase += (horiz_speed / stride_len) * PI * dt
		_bob_weight = lerpf(_bob_weight, clampf(horiz_speed / WALK_SPEED, 0.0, 1.0), 1.0 - exp(-9.0 * dt))
		var step_idx := int(floor((bob_phase + PI * 0.5) / PI))
		if step_idx != _step_accum:
			_step_accum = step_idx
			var floor_surf := _detect_floor_surface()
			AudioSynth.play_surface_step(floor_surf, sprinting, crouch_held)
	else:
		_bob_weight = lerpf(_bob_weight, 0.0, 1.0 - exp(-9.0 * dt))
	_air_t = lerpf(_air_t, clampf(-velocity.y * 0.14, -1.0, 1.0) if not is_on_floor() else 0.0, 1.0 - exp(-8.0 * dt))
	if _burst_reset_t > 0.0:
		_burst_reset_t -= dt
		if _burst_reset_t <= 0.0:
			_shots_in_burst = 0

	# AAA Critically-Damped Recoil (zero rubbery rebound on sustained full-auto bursts)
	var steps := 2 if dt > 0.025 else 1
	var sub_dt := dt / float(steps)
	var stiffness := 220.0
	var damping := 30.0
	var cur_w_type := str(GameData.WEAPONS.get(current_weapon, {}).get("type", "rifle"))
	var rec_return := 16.0 if cur_w_type == "pistol" else (14.5 if cur_w_type == "smg" else (12.5 if cur_w_type == "lmg" else (11.0 if cur_w_type == "shotgun" else (9.5 if cur_w_type == "sniper" else 13.5))))
	for _s in steps:
		recoil_pos_vel += (-stiffness * recoil_pos - damping * recoil_pos_vel) * sub_dt
		recoil_pos += recoil_pos_vel * sub_dt
		recoil_rot_vel += (-stiffness * recoil_rot - damping * recoil_rot_vel) * sub_dt
		recoil_rot += recoil_rot_vel * sub_dt
	recoil_pos.z = clampf(recoil_pos.z, -0.008, 0.048)
	recoil_rot.x = clampf(recoil_rot.x, -0.02, 0.11)
	recoil_target = recoil_target.lerp(Vector2.ZERO, clampf(dt * rec_return, 0.0, 1.0))
	recoil_current = recoil_current.lerp(recoil_target, clampf(dt * 26.0, 0.0, 1.0))

	# Update FOV & Head Transform BEFORE raycasting so shots have zero frame lag (Duskline S-curve ADS)
	_prev_ads_blend = _ads_t
	var ads_dur := 0.18 if aiming else 0.21
	_ads_t = clampf(_ads_t + (dt / ads_dur if aiming else -dt / ads_dur), 0.0, 1.0)
	_ads_blend = _ads_t * _ads_t * (3.0 - 2.0 * _ads_t)
	if aiming and _prev_ads_blend < 0.86 and _ads_t >= 0.86:
		_seat_vel += 1.05 # Duskline tactile shoulder-seat impulse when optic locks on eye

	# Duskline Tactical Lean (Q = Left, E = Right) with wall-clip guard + harmonic spring
	var want_lean := 0.0
	if not ui_blocked and not sprinting and not sliding:
		if Input.is_key_pressed(KEY_Q):
			want_lean -= 1.0
		var reviving_now := world_ref != null and "_revive_progress" in world_ref and float(world_ref.get("_revive_progress")) > 0.0
		if Input.is_key_pressed(KEY_E) and not reviving_now and _last_prompt == "" and _use_cooldown <= 0.0:
			want_lean += 1.0
	if absf(want_lean - _lean_target) > 0.5:
		_lean_target = want_lean
		if absf(want_lean) > 0.1:
			AudioSynth.play_surface_step("cloth", false, true)
	var lr := _step_dusk_spring(_lean_x, _lean_vel, _lean_target, 12.0, 0.68, dt)
	_lean_x = lr.x
	_lean_vel = lr.y
	var llr := _step_dusk_spring(_lean_lag_x, _lean_lag_vel, _lean_x, 10.0, 0.62, dt)
	_lean_lag_x = llr.x
	_lean_lag_vel = llr.y

	var base_fov: float = float(GameData.save_data["fov"])
	var w_data: Dictionary = GameData.WEAPONS[current_weapon]
	var ads_fov := 26.0 if _cur_magnified else minf(float(w_data["ads_fov"]), base_fov * 0.80)
	var target_fov := lerpf(base_fov * (1.13 if sliding else (1.09 if sprinting else 1.0)), ads_fov, _ads_blend)
	var fov_spd := 14.0 if (str(w_data.get("type", "")) == "sniper" and aiming) else 11.0
	camera.fov = lerpf(camera.fov, target_fov, clampf(dt * fov_spd, 0.0, 1.0))

	# Duskline Camera Harmonic Springs (recoilPitch, recoilYaw, landDip, roll)
	var crp := _step_dusk_spring(_cam_rec_p, _cam_rec_pv, 0.0, 17.0, 0.90, dt); _cam_rec_p = crp.x; _cam_rec_pv = crp.y
	var cry := _step_dusk_spring(_cam_rec_y, _cam_rec_yv, 0.0, 17.0, 0.90, dt); _cam_rec_y = cry.x; _cam_rec_yv = cry.y
	var cld := _step_dusk_spring(_cam_land_x, _cam_land_v, 0.0, 14.0, 0.55, dt); _cam_land_x = cld.x; _cam_land_v = cld.y
	var crl := _step_dusk_spring(_cam_roll_x, _cam_roll_v, 0.0, 14.0, 0.50, dt); _cam_roll_x = crl.x; _cam_roll_v = crl.y

	var shake_on := bool(GameData.save_data.get("fx_shake", true))
	var tr_sq := (_trauma * _trauma) if shake_on else 0.0
	var n_x := _shake_noise.get_noise_2d(_noise_t * 28.0, 0.0) if (shake_on and _shake_noise) else 0.0
	var n_y := _shake_noise.get_noise_2d(0.0, _noise_t * 28.0) if (shake_on and _shake_noise) else 0.0
	var n_z := _shake_noise.get_noise_2d(_noise_t * 22.0, _noise_t * 22.0) if (shake_on and _shake_noise) else 0.0
	var shake_p := n_x * tr_sq * 0.036
	var shake_y := n_y * tr_sq * 0.036
	var cam_roll := (lerpf(strafe_tilt * 0.35, -0.135, _slide_blend) - _lean_x * 0.155 + _cam_roll_x * 0.12 + n_z * tr_sq * 0.030) if shake_on else (-_lean_x * 0.155)
	head.rotation = Vector3(clampf(pitch + recoil_current.x + _cam_rec_p + shake_p, -1.45, 1.45), yaw + recoil_current.y + _cam_rec_y + shake_y, cam_roll)
	landing_spring = lerpf(landing_spring, 0.0, clampf(dt * 10.0, 0.0, 1.0))
	var head_bob_y := (sin(bob_phase) * (0.045 if sprinting else 0.025) * _bob_weight) if shake_on else 0.0
	var target_head_y := lerpf(1.66, 0.82 if sliding else 1.08, _crouch_blend) - absf(_lean_x) * 0.06
	_head_y_cur = lerpf(_head_y_cur, target_head_y, 1.0 - exp(-11.0 * dt))
	# Wall-safe lateral lean offset for head camera
	var lean_off_x := _lean_x * 0.30
	if absf(lean_off_x) > 0.02:
		var sp_l := get_world_3d().direct_space_state
		if sp_l != null:
			var r_vec := Basis(Vector3.UP, yaw).x * signf(lean_off_x)
			var lq := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, _head_y_cur, 0.0), global_position + Vector3(0.0, _head_y_cur, 0.0) + r_vec * (absf(lean_off_x) + 0.28), 1, [get_rid()])
			var lh := sp_l.intersect_ray(lq)
			if not lh.is_empty():
				var max_l := maxf(0.0, (lh["position"] as Vector3).distance_to(global_position + Vector3(0.0, _head_y_cur, 0.0)) - 0.28)
				lean_off_x = signf(lean_off_x) * minf(absf(lean_off_x), max_l)
	var lean_local := Basis(Vector3.UP, yaw) * Vector3(lean_off_x, 0.0, 0.0)
	head.position = Vector3(lean_local.x, _head_y_cur + head_bob_y + landing_spring + _cam_land_x * 0.14, lean_local.z)

	# 4-Stage Procedural Reload & Realistic Trigger Firing (Semi-Auto vs Full-Auto)
	_update_reload(dt)
	fire_cooldown = maxf(0.0, fire_cooldown - dt)
	var is_placing_def: bool = bool(world_ref != null and world_ref.has_method("is_placing_defense") and world_ref.is_placing_defense())
	var is_semi_auto := (cur_w_type == "pistol" or cur_w_type == "sniper" or current_weapon == "shotgun" or current_weapon == "tacticalShotgun" or current_weapon == "spas12" or current_weapon == "ray_blaster")
	var want_shoot: bool = (not is_placing_def) and (Input.is_action_just_pressed("shoot") if is_semi_auto else shoot_held)
	if want_shoot and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		try_shoot()

	# Duskline 6-DOF Harmonic Springs (kick, sway, land, shoulder seat)
	var kz := _step_dusk_spring(_kick_z, _kick_zv, 0.0, 30.0, 0.55, dt); _kick_z = kz.x; _kick_zv = kz.y
	var ky := _step_dusk_spring(_kick_y, _kick_yv, 0.0, 34.0, 0.60, dt); _kick_y = ky.x; _kick_yv = ky.y
	var kp := _step_dusk_spring(_kick_p, _kick_pv, 0.0, 26.0, 0.52, dt); _kick_p = kp.x; _kick_pv = kp.y
	var kyw := _step_dusk_spring(_kick_yaw, _kick_yawv, 0.0, 24.0, 0.50, dt); _kick_yaw = kyw.x; _kick_yawv = kyw.y
	var kr := _step_dusk_spring(_kick_r, _kick_rv, 0.0, 20.0, 0.42, dt); _kick_r = kr.x; _kick_rv = kr.y
	var st_r := _step_dusk_spring(_seat_x, _seat_vel, 0.0, 23.0, 0.42, dt); _seat_x = st_r.x; _seat_vel = st_r.y
	var lnd_r := _step_dusk_spring(_land_x, _land_vel, 0.0, 17.0, 0.55, dt); _land_x = lnd_r.x; _land_vel = lnd_r.y
	var swx := _step_dusk_spring(_sway_sx, _sway_svx, 0.0, 13.0, 0.72, dt); _sway_sx = swx.x; _sway_svx = swx.y
	var swy := _step_dusk_spring(_sway_sy, _sway_svy, 0.0, 13.0, 0.72, dt); _sway_sy = swy.x; _sway_svy = swy.y
	var swz := _step_dusk_spring(_sway_sz, _sway_svz, 0.0, 13.0, 0.72, dt); _sway_sz = swz.x; _sway_svz = swz.y

	# First-Person Weapon Viewmodel Transform (Duskline Figure-8 Bob, Tactical Sprint, ADS Arc, Lean Lag, Wall Tuck, 6-DOF Recoil)
	sprint_blend = lerpf(sprint_blend, 1.0 if sprinting else 0.0, clampf(dt * 11.0, 0.0, 1.0))
	sway_offset = sway_offset.lerp(Vector2.ZERO, clampf(dt * 12.0, 0.0, 1.0))
	strafe_tilt = lerpf(strafe_tilt, -input_dir.x * 0.045, clampf(dt * 10.0, 0.0, 1.0))

	var rel_pos := Vector3.ZERO
	var rel_rot := Vector3.ZERO
	if reloading:
		var p := clampf(reload_elapsed / maxf(0.18, reload_duration), 0.0, 1.0)
		if p >= 0.58 and _reload_bump_stage < 1:
			_reload_bump_stage = 1
			_kick_yv += 0.35
			_kick_rv -= 0.60
		elif p >= 0.84 and _reload_bump_stage < 2:
			_reload_bump_stage = 2
			_kick_yv += 0.45
			_kick_rv += 0.45
		if p < 0.25:
			var t := sin((p / 0.25) * PI * 0.5)
			rel_pos = Vector3(-0.042 * t, -0.020 * t, 0.012 * t)
			rel_rot = Vector3(0.22 * t, -0.18 * t, 0.52 * t)
		elif p < 0.60:
			var t := (p - 0.25) / 0.35
			var slap := sin(((t - 0.62) / 0.38) * PI) * 0.055 if t > 0.62 else 0.0
			rel_pos = Vector3(-0.042, -0.020 - sin(t * PI) * 0.085 + slap, 0.012)
			rel_rot = Vector3(0.22 + sin(t * PI) * 0.14 - slap * 1.4, -0.18, 0.52)
		elif p < 0.86:
			var t := (p - 0.60) / 0.26
			var rack := sin(t * PI)
			rel_pos = Vector3(lerpf(-0.042, 0.018, t), 0.015 * rack, 0.065 * rack)
			rel_rot = Vector3(0.14 + 0.12 * rack, lerpf(-0.18, 0.08, t), lerpf(0.52, -0.22, t))
		else:
			var t := 1.0 - (p - 0.86) / 0.14
			rel_pos = Vector3(0.018 * t, 0.0, 0.0)
			rel_rot = Vector3(0.14 * t, 0.08 * t, -0.22 * t)

	# Duskline exact figure-8 walk & tactical sprint bob
	var y_ads := 1.0 - _ads_blend * 0.86
	var x_spr := sprint_blend * (1.0 - _ads_blend)
	var s_mov := _bob_weight * (1.0 - x_spr)
	var bob_x := sin(bob_phase) * (0.0075 * s_mov + 0.028 * x_spr) * y_ads
	var bob_y := (-absf(cos(bob_phase)) * (0.0085 * s_mov + 0.030 * x_spr) + 0.004 * s_mov + 0.012 * x_spr) * y_ads
	var bob_rz := sin(bob_phase) * (0.014 * s_mov + 0.050 * x_spr) * y_ads
	var bob_ry := cos(bob_phase) * (0.006 * s_mov + 0.045 * x_spr) * y_ads
	var bob_rx := sin(bob_phase * 2.0) * (0.007 * s_mov + 0.028 * x_spr) * y_ads
	var breath_c := (1.0 - _bob_weight * 0.7) * (1.0 - _ads_blend * 0.65)
	var breath_v := Vector3(sin(_breath_phase * 0.45) * 0.0018, sin(_breath_phase * 1.65) * 0.0022, 0.0) * breath_c
	var breath_rot := Vector3(sin(_breath_phase * 1.65 + 0.9) * 0.0045, cos(_breath_phase * 0.37) * 0.006, 0.0) * breath_c
	if _melee_anim_t > 0.0:
		_melee_anim_t = maxf(0.0, _melee_anim_t - dt)
		var mt := clampf(1.0 - _melee_anim_t / 0.42, 0.0, 1.0)
		if mt < 0.20:
			var w_t := sin((mt / 0.20) * PI * 0.5)
			rel_pos += Vector3(0.11 * w_t, 0.04 * w_t, 0.09 * w_t)
			rel_rot += Vector3(0.22 * w_t, -0.58 * w_t, -0.45 * w_t)
		elif mt < 0.62:
			var s_t := (mt - 0.20) / 0.42
			var punch := sin(s_t * PI)
			rel_pos += Vector3(lerpf(0.11, -0.34, s_t), 0.065 * punch, lerpf(0.09, -0.22, s_t))
			rel_rot += Vector3(lerpf(0.22, -0.26, s_t), lerpf(-0.58, 1.42, s_t), lerpf(-0.45, 0.88, s_t))
		else:
			var r_t := 1.0 - (mt - 0.62) / 0.38
			rel_pos += Vector3(-0.34 * r_t, 0.0, -0.22 * r_t) * r_t
			rel_rot += Vector3(-0.26 * r_t, 1.42 * r_t, 0.88 * r_t) * r_t
	elif inspecting:
		_inspect_timer += dt
		if _inspect_timer >= 2.2:
			inspecting = false
		else:
			var it := clampf(_inspect_timer / 2.2, 0.0, 1.0)
			var swing := sin(it * PI)
			var roll_sw := sin(it * TAU)
			rel_pos += Vector3(-0.075 * swing, 0.025 * swing, 0.04 * swing)
			rel_rot += Vector3(0.24 * swing, -0.78 * swing + 0.32 * roll_sw, 0.42 * swing)
	var spec: Dictionary = WEAPON_SPECS.get(current_weapon, WEAPON_SPECS["rifle"])
	var hip_v: Vector3 = spec["hip"]
	var hip_rot_rad: Vector3 = spec["rot"] * (PI / 180.0)
	var ads_v := Vector3(-_cur_optic_local.x, -_cur_optic_local.y, -_cur_optic_local.z - _cur_optic_eye_dist) if _has_cur_optic_local else Vector3(0.0, -(_cur_sight_above_grip + 0.008), float(spec["ads_z"]))
	var lean_d := _lean_lag_x - _lean_x
	var sway_damp := 1.0 - _ads_blend * 0.78
	var wall_o := _wall_pullback * (1.0 - _ads_blend)
	var hip_pose := Vector3(
		hip_v.x - 0.095 * x_spr - 0.045 * _slide_blend - 0.014 * _crouch_blend - strafe_tilt * 0.14 * y_ads + bob_x + _lean_lag_x * 0.012 - lean_d * 0.03,
		hip_v.y - 0.014 * x_spr - 0.038 * _slide_blend + _air_t * 0.022 * y_ads + bob_y + _land_x * 0.09 * (1.0 - _ads_blend * 0.6) - absf(_lean_lag_x) * 0.006 - 0.02 * wall_o,
		hip_v.z + 0.035 * x_spr + 0.030 * _slide_blend + 0.11 * wall_o
	)
	var ads_arc := sin(_ads_blend * PI)
	var target_gun_pos := hip_pose.lerp(ads_v + Vector3(0.0, _land_x * 0.012, _wall_pullback * 0.05), _ads_blend)
	target_gun_pos += Vector3(ads_arc * 0.007, -ads_arc * 0.019 - _seat_x * 0.018 * _ads_blend, _seat_x * 0.035 * _ads_blend)
	var kick_m := lerpf(1.0, 0.46, _ads_blend)
	var dusk_kick_pos := Vector3(0.0, _kick_y * kick_m, lerpf(_kick_z, clampf(_kick_z * 0.86, -0.012, 0.027), _ads_blend))
	target_gun_pos += Vector3((sway_offset.x + _sway_sy * 0.05) * sway_damp, (sway_offset.y - _sway_sx * 0.05) * sway_damp, 0.0) + recoil_pos + dusk_kick_pos + rel_pos + breath_v
	var base_rot := hip_rot_rad.lerp(Vector3.ZERO, _ads_blend)
	var target_gun_rot := Vector3(
		base_rot.x + recoil_rot.x + _kick_p * lerpf(1.0, 0.29, _ads_blend) - 0.16 * x_spr - 0.06 * _slide_blend - ads_arc * 0.016 + bob_rx + breath_rot.x + _sway_sx * 0.65 * sway_damp + rel_rot.x + 0.45 * wall_o,
		base_rot.y + 0.74 * x_spr + 0.18 * _slide_blend * (1.0 - _ads_blend) + recoil_rot.y + _kick_yaw * lerpf(1.0, 0.32, _ads_blend) + bob_ry + breath_rot.y + _sway_sy * 0.65 * sway_damp + rel_rot.y + 0.35 * wall_o,
		base_rot.z + strafe_tilt * (1.0 - _ads_blend * 0.75) + recoil_rot.z + _kick_r * lerpf(1.0, 0.72, _ads_blend) + 0.34 * x_spr - 0.07 * _crouch_blend * (1.0 - _ads_blend) - 0.42 * _slide_blend * (1.0 - _ads_blend) - ads_arc * 0.085 - _lean_lag_x * 0.07 - lean_d * 0.12 + bob_rz + _sway_sz * 0.55 * sway_damp + rel_rot.z
	)

	var piv_spd := 34.0 if _melee_anim_t > 0.0 else 26.0
	weapon_pivot.position = weapon_pivot.position.lerp(target_gun_pos, clampf(dt * piv_spd, 0.0, 1.0))
	weapon_pivot.rotation = weapon_pivot.rotation.lerp(target_gun_rot, clampf(dt * piv_spd, 0.0, 1.0))
	# Feed real-time collimated optical parallax vectors to Duskline Red Dot / Holo lens shader
	if is_instance_valid(_optic_lens_mi) and _optic_shader_mat != null and is_instance_valid(camera):
		var ob := _optic_lens_mi.global_transform.basis
		_optic_shader_mat.set_shader_parameter("u_axis_f", (-ob.z).normalized())
		_optic_shader_mat.set_shader_parameter("u_axis_r", ob.x.normalized())
		_optic_shader_mat.set_shader_parameter("u_axis_u", ob.y.normalized())
		_optic_shader_mat.set_shader_parameter("u_eye", camera.global_position)
		_optic_shader_mat.set_shader_parameter("u_aimed", _ads_blend)
	var hide_for_scope := (cur_w_type == "sniper" and _ads_blend > 0.72 and not reloading)
	if is_instance_valid(weapon_pivot):
		weapon_pivot.visible = (not third_person) and (not downed) and (not hide_for_scope)

	if trigger_pull > 0.0:
		trigger_pull = maxf(0.0, trigger_pull - dt * 8.0)
	_update_duskline_weapon_parts(dt)

	if hands_anim:
		if not reloading:
			hands_anim.speed_scale = 1.0
		var target_h_anim := "Walk" if (is_on_floor() and horiz_speed > 0.45) else "Idle"
		if not reloading and (not hands_anim.is_playing() or (fire_cooldown <= 0.0 and hands_anim.current_animation != target_h_anim)):
			if hands_anim.has_animation(target_h_anim):
				hands_anim.play(target_h_anim)
		elif reloading and not hands_anim.is_playing() and hands_anim.has_animation("Idle"):
			hands_anim.play("Idle")
		hands_anim.advance(dt)

	# Keep 2-Bone IK active even during reload so left hand cleanly detaches to magazine well and returns
	_ik_blend = lerpf(_ik_blend, 1.0, clampf(dt * 14.0, 0.0, 1.0))
	_apply_weapon_arm_pose()
	_update_third_person_camera_and_anim(dt, horiz_speed, sprinting)

	if muzzle_flash_timer > 0.0:
		muzzle_flash_timer -= dt
		if muzzle_flash_timer <= 0.0:
			muzzle_flash.visible = false

	_update_fx(dt)
	_prompt_timer -= dt
	if _prompt_timer <= 0.0:
		_prompt_timer = 0.06
		_check_interactables()
		var sp := get_world_3d().direct_space_state
		if sp and _ray_query and is_instance_valid(camera):
			# Wall-clipping guard: short 0.62m check pulls viewmodel back smoothly near walls
			_ray_query.from = camera.global_position
			_ray_query.to = _ray_query.from - camera.global_transform.basis.z * 0.62
			_ray_query.exclude = [get_rid()]
			_ray_query.collision_mask = 1
			var wh := sp.intersect_ray(_ray_query)
			var wall_t := 0.0
			if not wh.is_empty():
				var wdist := camera.global_position.distance_to(wh["position"])
				wall_t = clampf((0.62 - wdist) / 0.34, 0.0, 1.0)
			_wall_pullback = lerpf(_wall_pullback, wall_t, 0.45)
			_ray_query.to = _ray_query.from - camera.global_transform.basis.z * 48.0
			_ray_query.collision_mask = 1 | 8
			var ah := sp.intersect_ray(_ray_query)
			if not ah.is_empty() and ah["collider"] is Area3D and ah["collider"].has_meta("zombie"):
				var az = ah["collider"].get_meta("zombie")
				aiming_at_enemy = is_instance_valid(az) and ("hp" in az and az.hp > 0.0)
			else:
				aiming_at_enemy = false

func try_shoot() -> void:
	if _is_dead or downed or reloading or fire_cooldown > 0.0:
		return
	var st := get_weapon_stats(current_weapon)
	var a: Dictionary = ammo[current_weapon]
	if int(a["mag"]) <= 0:
		if int(a["reserve"]) > 0:
			start_reload()
		else:
			fire_cooldown = 0.25
			AudioSynth.play_tone(120.0, 0.06, "square", 0.20, 80.0)
			emit_signal("game_message", "SEM MUNIÇÃO!", Color("#f87171"))
		return

	a["mag"] = int(a["mag"]) - 1
	inspecting = false
	fire_cooldown = 1.0 / maxf(0.1, float(st["rate"]))
	var w: Dictionary = GameData.WEAPONS[current_weapon]
	var wtype := str(w["type"])
	var is_pap := bool(pack_a_punched.get(current_weapon, false))
	var aiming := Input.is_action_pressed("ads")
	var is_auto := (wtype == "rifle" or wtype == "smg" or wtype == "lmg" or wtype == "energy")
	var is_pistol := (wtype == "pistol")
	var ads_rec_mult := (0.58 if aiming else 0.92) if is_auto else ((0.68 if aiming else 1.15) if is_pistol else (0.52 if aiming else 0.88))
	var rec_base := float(st["recoil"])
	var h_scale := 0.24 if (wtype == "smg" or wtype == "lmg") else (0.20 if wtype == "rifle" else 0.17)
	var v_kick := rec_base * ads_rec_mult
	var h_kick := rec_base * h_scale * ads_rec_mult
	var z_kick := (0.044 if wtype == "sniper" else (0.036 if wtype == "shotgun" else (0.026 if is_auto else 0.025))) * (0.62 if aiming else 1.0)
	_spray_heat = minf(1.0, _spray_heat + (0.032 if aiming else 0.072))
	var shot_trauma := 0.08 if (wtype == "shotgun" or wtype == "sniper") else (0.024 if is_pistol else 0.020)
	_trauma = minf(1.0, _trauma + shot_trauma * (0.34 if aiming else 0.78))

	# Duskline progressive burst recoil curve + camera spring split (34% permanent climb + 11x spring kick)
	_shots_in_burst = mini(30, _shots_in_burst + 1)
	_burst_reset_t = 0.28
	var burst_ramp := 1.0 + clampf(float(_shots_in_burst - 1) * 0.075, 0.0, 0.72)
	var cam_v := v_kick * burst_ramp * (0.62 if aiming else 1.0)
	var cam_h := (sin(float(_shots_in_burst) * 1.15) * 0.55 + randf_range(-0.65, 0.65)) * h_kick * burst_ramp
	pitch = clampf(pitch + cam_v * 0.34, -1.45, 1.45)
	yaw += cam_h * 0.40
	_cam_rec_pv += cam_v * 11.0
	_cam_rec_yv += cam_h * 9.0
	_bolt_anim = 1.0
	if current_weapon == "shotgun":
		_pump_anim = 1.0
	var max_cam_pitch := 0.105 if is_auto else (0.145 if is_pistol else 0.120)
	recoil_target.x = clampf(recoil_target.x + cam_v * (0.42 if is_auto else (0.58 if is_pistol else 0.48)), 0.0, max_cam_pitch)
	recoil_target.y = clampf(recoil_target.y + cam_h * 0.45, -0.030, 0.030)
	var max_z := 0.036 if aiming else (0.058 if is_auto else 0.068)
	var max_rx := 0.062 if aiming else (0.110 if is_auto else 0.145)
	recoil_pos.z = minf(recoil_pos.z + z_kick, max_z)
	recoil_pos.y = minf(recoil_pos.y + v_kick * 0.085, 0.011 if aiming else 0.018)
	recoil_rot.x = minf(recoil_rot.x + v_kick * (0.72 if aiming else 1.05), max_rx)
	var vel_m := (0.68 if aiming else 0.98) if is_auto else (0.76 if aiming else 1.15)
	recoil_pos_vel += Vector3(0.0, 0.028 + v_kick * 1.15, 0.30 + z_kick * 8.2) * vel_m
	recoil_rot_vel += Vector3(0.30 + v_kick * 6.0, randf_range(-0.08, 0.08) * (0.16 + v_kick * 3.0), randf_range(-0.11, 0.11) * (0.18 + v_kick * 3.0)) * vel_m
	# Duskline 6-DOF spring recoil impulses (snappy kickback + pitch/yaw/roll jitter)
	var d_k := 1.45 if (wtype == "shotgun" or wtype == "sniper") else (0.95 if is_auto else 1.15)
	_kick_zv += (0.58 + z_kick * 10.0) * d_k
	_kick_yv += (0.14 + v_kick * 3.5) * d_k
	_kick_pv += (1.15 + v_kick * 22.0) * d_k
	_kick_yawv += randf_range(-0.45, 0.45) * d_k
	_kick_rv += randf_range(-0.85, 0.85) * d_k

	var skin := GameData.get_weapon_skin(current_weapon)
	var effect := str(skin["effect"])
	if is_instance_valid(muzzle_flash):
		var mf_mat := muzzle_flash.material_override as StandardMaterial3D
		if mf_mat != null:
			mf_mat.albedo_color = Color(0.95, 0.25, 1.0, 0.90) if is_pap else Color(1.0, 0.72, 0.18, 0.72)
		muzzle_flash.visible = true
		muzzle_flash.scale = Vector3.ONE * randf_range(0.95, 1.45) if is_pap else Vector3.ONE * randf_range(0.85, 1.32)
		muzzle_flash.rotation.z = randf_range(0.0, TAU)
		muzzle_flash_timer = 0.042 if is_pap else 0.035
	if is_instance_valid(_muzzle_light) and int(GameData.save_data.get("graphics_quality", 1)) >= 1:
		_muzzle_light.light_color = Color("#e879f9") if is_pap else Color("#fbbf24")
		_muzzle_light.light_energy = 0.95
		_muzzle_light.visible = true
		_muzzle_light_timer = 0.035
	trigger_pull = 1.0
	_tp_shoot_timer = 0.24
	# Do NOT play fps_arms "Fire" animation: it violently snaps DEF-hand.R up/down on every full-auto bullet;
	# smooth recoil is driven cleanly by the critically-damped recoil_pos/recoil_rot spring on weapon_pivot.
	AudioSynth.play_gunshot(wtype, is_pap, current_weapon)
	var max_mag_cur := maxi(1, int(st["mag"]))
	if int(a["mag"]) > 0 and int(a["mag"]) <= maxi(1, int(ceil(float(max_mag_cur) * 0.25))):
		AudioSynth.play_low_ammo()
	if wtype != "energy" and current_weapon != "revolver" and not OS.has_feature("web"):
		_spawn_shell_casing(wtype)

	var pellets: int = int(st["pellets"])
	var heat_mult := 1.0 + _spray_heat * (0.24 if aiming else 0.65)
	var spread: float = float(st["spread"]) * (0.35 if aiming else 1.0) * (0.65 if _crouch_blend > 0.5 else 1.0) * heat_mult
	var range_m: float = float(st["range"])
	var falloff_m: float = float(st["falloff"])
	var max_pierce := 3 if (wtype == "sniper" and is_pap) else (2 if (wtype == "sniper" or effect == "piercing" or is_pap) else 1)

	var space := get_world_3d().direct_space_state
	var origin := camera.global_position
	var cam_basis := camera.global_transform.basis
	var muzzle_world := muzzle_flash.global_position if is_instance_valid(muzzle_flash) else (origin - cam_basis.z * 0.45)

	var wall_debris_budget := 2 if pellets > 1 else 3
	var wall_fx_used := 0
	var ricochet_played := false
	var insta_on := _has_active_powerup("insta_kill")

	for i in pellets:
		var ang := randf() * TAU
		var rad := sqrt(randf()) * spread
		var dir := (-cam_basis.z + cam_basis.x * (cos(ang) * rad) + cam_basis.y * (sin(ang) * rad)).normalized()
		var seg_start := origin
		var ray_end := origin + dir * range_m
		var excl: Array[RID] = [get_rid()]
		var hit_zombies: Array[Node] = []
		var pierce_left := max_pierce
		var final_end := ray_end

		while pierce_left > 0:
			_ray_query.from = seg_start
			_ray_query.to = ray_end
			_ray_query.exclude = excl
			var hit := space.intersect_ray(_ray_query)
			if hit.is_empty():
				break
			var hit_pos: Vector3 = hit["position"]
			final_end = hit_pos
			var collider = hit["collider"]
			var hit_normal: Vector3 = hit["normal"]
			if collider is Area3D and collider.has_meta("explosive_barrel"):
				var b_entry: Dictionary = collider.get_meta("explosive_barrel")
				if world_ref != null and world_ref.has_method("hit_explosive_barrel"):
					world_ref.hit_explosive_barrel(b_entry, self)
				AudioSynth.play_surface_impact("metal", hit_pos)
				_spawn_wall_debris(hit_pos, hit_normal, dir, true, 3)
				break
			elif collider is Area3D and collider.has_meta("zombie"):
				var z = collider.get_meta("zombie")
				if collider is CollisionObject3D:
					excl.append((collider as CollisionObject3D).get_rid())
				if is_instance_valid(z) and ("hp" in z and z.hp > 0.0) and not hit_zombies.has(z) and z.has_method("apply_damage"):
					hit_zombies.append(z)
					var is_head := bool(collider.get_meta("is_head", false))
					var ztype := str(z.zombie_type) if "zombie_type" in z else "normal"
					var armor_m := float(skin.get("armor_mult", 1.0)) if (ztype == "armored" or ztype == "tank" or ztype == "bossTank") else 1.0
					var head_m := float(st["head_mult"]) * float(skin.get("head_mult", 1.0)) if is_head else 1.0
					var mut_z := ZombieSDK.get_active_mutator()
					var mut_zone_m := float(mut_z.get("head_mult", 1.0)) if is_head else float(mut_z.get("body_mult", 1.0))
					var dist_from_cam := origin.distance_to(hit_pos)
					var dist_m := 1.0 if dist_from_cam <= falloff_m else lerpf(1.0, 0.48, clampf((dist_from_cam - falloff_m) / maxf(1.0, range_m - falloff_m), 0.0, 1.0))
					var pierce_m := pow(0.85, float(hit_zombies.size() - 1))
					var dmg := float(st["damage"]) * head_m * mut_zone_m * armor_m * dist_m * pierce_m
					if insta_on:
						dmg = maxf(dmg, float(z.hp) + 9999.0)
					var killed: bool = z.apply_damage(dmg, is_head, effect, self, current_weapon)
					if NetService.is_multiplayer_match() and not NetService.is_host():
						NetService.send_ws({
							"op": "hit_zombie",
							"user": MarketService.get_username(),
							"z_idx": int(z.get_meta("net_id", -1)),
							"dmg": dmg,
							"is_head": is_head,
							"effect": effect,
							"wep_id": current_weapon,
						})
					award_combat_event(int(round(dmg)), killed, is_head, current_weapon, hit_pos, false, skin)
					_spawn_blood_fx(hit_pos, dir, 3 if is_head else 2)
					pierce_left -= 1
					seg_start = hit_pos + dir * 0.08
				else:
					if collider is CollisionObject3D and not excl.has((collider as CollisionObject3D).get_rid()):
						excl.append((collider as CollisionObject3D).get_rid())
					seg_start = hit_pos + dir * 0.06
			else:
				var cname := str(collider.name) if collider != null else ""
				var surf := str(collider.get_meta("surface", "")) if (collider != null and collider.has_meta("surface")) else ""
				if world_ref != null and world_ref.has_method("is_in_water_puddle") and world_ref.is_in_water_puddle(hit_pos):
					surf = "water"
				var is_metal: bool = (surf == "metal") or ("Door" in cname) or ("Perk" in cname) or ("Box" in cname) or ("Metal" in cname) or ("PackAPunch" in cname) or ("Armory" in cname)
				if surf == "":
					surf = "metal" if is_metal else "concrete"
				_spawn_bullet_decal(hit_pos, hit_normal, is_metal)
				if wall_fx_used < 2:
					_spawn_wall_debris(hit_pos, hit_normal, dir, is_metal, wall_debris_budget)
					AudioSynth.play_surface_impact(surf, hit_pos)
					wall_fx_used += 1
				if (is_metal or absf(dir.dot(hit_normal)) < 0.78) and not ricochet_played:
					ricochet_played = true
					AudioSynth.play_ricochet(is_metal)
				break
		var splash_r := float(w.get("splash_radius", 0.0))
		if splash_r > 0.1 and world_ref != null and world_ref.has_method("trigger_explosion") and final_end != ray_end:
			world_ref.trigger_explosion(final_end, splash_r * (1.25 if is_pap else 1.0), float(st["damage"]) * 0.65, self)
		if NetService.is_multiplayer_match() and i == 0:
			var shot_col_hex := "#e879f9" if is_pap else str(skin.get("color", "#fb923c"))
			NetService.send_ws({
				"op": "shoot",
				"user": MarketService.get_username(),
				"from": [snappedf(muzzle_world.x, 0.02), snappedf(muzzle_world.y, 0.02), snappedf(muzzle_world.z, 0.02)],
				"to": [snappedf(final_end.x, 0.02), snappedf(final_end.y, 0.02), snappedf(final_end.z, 0.02)],
				"wep": current_weapon,
				"col": shot_col_hex,
			})
	_ray_query.exclude = [get_rid()]
	emit_signal("stats_changed")

func try_melee() -> void:
	if _is_dead or downed or _melee_cooldown > 0.0 or reloading:
		return
	_melee_cooldown = 0.65
	_melee_anim_t = 0.42
	inspecting = false
	var lunge_fwd := Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()
	velocity.x += lunge_fwd.x * 5.2
	velocity.z += lunge_fwd.z * 5.2
	recoil_pos += Vector3(-0.08, -0.01, -0.14)
	recoil_rot += Vector3(-0.18, 0.34, 0.26)
	recoil_rot_vel += Vector3(-2.5, 4.5, 3.2)
	_trauma = minf(1.0, _trauma + 0.14)
	AudioSynth.play_melee()
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var origin := camera.global_position
	var fwd := -camera.global_transform.basis.z
	_ray_query.from = origin
	_ray_query.to = origin + fwd * 2.35
	_ray_query.exclude = [get_rid()]
	var hit := space.intersect_ray(_ray_query)
	if not hit.is_empty():
		var col = hit["collider"]
		if col is Area3D and col.has_meta("zombie"):
			var z = col.get_meta("zombie")
			if is_instance_valid(z) and ("hp" in z and z.hp > 0.0) and z.has_method("apply_damage"):
				var dmg := 145.0
				var killed: bool = z.apply_damage(dmg, false, "normal", self, current_weapon)
				if NetService.is_multiplayer_match() and not NetService.is_host():
					NetService.send_ws({
						"op": "hit_zombie",
						"user": MarketService.get_username(),
						"z_idx": int(z.get_meta("net_id", -1)),
						"dmg": dmg,
						"is_head": false,
						"effect": "normal",
						"wep_id": current_weapon,
					})
				AudioSynth.play_melee_hit()
				_trauma = minf(1.0, _trauma + 0.18)
				_spawn_blood_fx(hit["position"], fwd, 3)
				if killed:
					GameData.match_points += 70 # +70 bonus on top of normal kill points = +130 COD knife kill
				award_combat_event(int(round(dmg)), killed, false, current_weapon, hit["position"], false)

func _has_active_powerup(key: String) -> bool:
	return world_ref != null and ("active_powerups" in world_ref) and float(world_ref.active_powerups.get(key, 0.0)) > 0.0

func award_combat_event(dmg: int, killed: bool, is_head: bool, wep_id: String, world_pos: Vector3, is_utility: bool = false, skin_override: Dictionary = {}) -> void:
	var wid := wep_id if GameData.WEAPONS.has(wep_id) else current_weapon
	var sk := skin_override if not skin_override.is_empty() else GameData.get_weapon_skin(wid)
	var wtype := str(GameData.WEAPONS[wid]["type"])
	ProgressionService.record_combat_hit(maxi(0, dmg), killed, is_head, wtype, is_utility)
	var pts := GameData.HIT_POINTS if not is_utility else 0
	if killed:
		AudioSynth.play_kill_confirm(is_head)
		pts += (GameData.HEADSHOT_POINTS if is_head else GameData.KILL_POINTS) + int(sk.get("points_bonus", 0))
		var heal := int(sk.get("lifesteal", 0))
		if heal > 0:
			hp = minf(max_hp, hp + float(heal))
		var extra_coins := 2 if GameData.get_weapon_skin_id(wid) == "gold" else 0
		GameData.match_kills += 1
		GameData.save_data["total_kills"] = int(GameData.save_data["total_kills"]) + 1
		if is_head:
			match_headshots += 1
			GameData.match_headshots += 1
			GameData.save_data["total_headshots"] = int(GameData.save_data["total_headshots"]) + 1
			_headshot_streak += 1
			if _headshot_streak % 3 == 0:
				pts += 50
				GameData.add_xp_and_coins(15, 3)
				emit_signal("game_message", "SEQUÊNCIA DE %d HEADSHOTS! (+50$ / +3 MOEDAS)" % _headshot_streak, Color("#facc15"))
		else:
			_headshot_streak = 0
		_kill_streak += 1
		_kill_streak_timer = 3.8
		if _kill_streak >= 3 and _kill_streak % 3 == 0:
			pts += 40
			emit_signal("game_message", "COMBO x%d ELIMINAÇÕES!" % _kill_streak, Color("#fb923c"))
		var r_mult := float(ZombieSDK.get_active_mutator().get("reward_mult", 1.0))
		GameData.add_xp_and_coins(int(round(float(12 if is_head else 8) * r_mult)), int(round(float((5 if is_head else 3) + extra_coins) * r_mult)))
		ZombieSDK.record_kill(wtype, wid, is_head, dmg)
	if _has_active_powerup("double_points"):
		pts *= 2
	GameData.match_points += pts
	AudioSynth.play_hitmarker(is_head)
	if dmg > 0:
		_spawn_damage_number(world_pos + Vector3(0.0, 0.25, 0.0), dmg, is_head, killed, bool(pack_a_punched.get(wid, false)))
	emit_signal("hit_feedback", is_head, killed, dmg, world_pos, pts)
	if killed:
		emit_signal("stats_changed")

func start_reload() -> void:
	if reloading:
		return
	var st := get_weapon_stats(current_weapon)
	var a: Dictionary = ammo[current_weapon]
	if int(a["mag"]) >= int(st["mag"]) or int(a["reserve"]) <= 0:
		return
	reloading = true
	reload_elapsed = 0.0
	var tact := 0.85 if int(a["mag"]) > 0 else 1.0
	reload_duration = float(st["reload"]) * tact
	reload_stage = 0
	_reload_bump_stage = 0
	if hands_anim and hands_anim.has_animation("ReloadMag"):
		hands_anim.stop()
		hands_anim.speed_scale = clampf(0.85 / maxf(0.25, reload_duration), 0.35, 2.2)
		hands_anim.play("ReloadMag")
	var wtype := str(GameData.WEAPONS.get(current_weapon, {}).get("type", "rifle"))
	AudioSynth.play_reload_for_duration(wtype, reload_duration)
	emit_signal("game_message", "RECARREGANDO...", Color("#38bdf8"))

func _update_reload(dt: float) -> void:
	if not reloading:
		return
	reload_elapsed += dt
	var p := reload_elapsed / maxf(0.18, reload_duration)
	if p >= 0.45 and reload_stage < 1:
		reload_stage = 1
	elif p >= 0.72 and reload_stage < 2:
		reload_stage = 2
	if reload_elapsed >= reload_duration:
		var st := get_weapon_stats(current_weapon)
		var a: Dictionary = ammo[current_weapon]
		var need := int(st["mag"]) - int(a["mag"])
		var take := mini(need, int(a["reserve"]))
		a["mag"] = int(a["mag"]) + take
		a["reserve"] = int(a["reserve"]) - take
		reloading = false
		if hands_anim:
			hands_anim.speed_scale = 1.0
		AudioSynth.stop_reload()
		emit_signal("stats_changed")

func _switch_to_weapon(target_wid: String) -> void:
	current_weapon = target_wid
	if reloading:
		AudioSynth.stop_reload()
	reloading = false
	inspecting = false
	fire_cooldown = 0.0
	if is_instance_valid(muzzle_flash):
		muzzle_flash.visible = false
	if is_instance_valid(weapon_pivot):
		weapon_pivot.position += Vector3(0.055, -0.18, 0.08)
		weapon_pivot.rotation += Vector3(-0.34, -0.22, 0.24)
	if hands_anim:
		hands_anim.speed_scale = 1.0
		if hands_anim.has_animation("Idle"):
			hands_anim.play("Idle")
	_rebuild_weapon_model()
	AudioSynth.play_weapon_equip()
	emit_signal("stats_changed")

func give_or_equip_weapon(wep_id: String) -> void:
	if not GameData.WEAPONS.has(wep_id):
		return
	if not loadout.has(wep_id):
		if loadout.size() < 2:
			loadout.append(wep_id)
		else:
			var idx := maxi(0, loadout.find(current_weapon))
			var replaced := loadout[idx]
			pack_a_punched.erase(replaced)
			loadout[idx] = wep_id
		var w: Dictionary = GameData.WEAPONS[wep_id]
		var st_new := get_weapon_stats(wep_id)
		ammo[wep_id] = {"mag": int(st_new["mag"]), "reserve": int(w["reserve"])}
	_switch_to_weapon(wep_id)

func swap_weapon(dir: int = 1) -> void:
	if loadout.size() <= 1:
		return
	var cur := maxi(0, loadout.find(current_weapon))
	var idx := posmod(cur + dir, loadout.size())
	_switch_to_weapon(loadout[idx])

func equip_slot(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= loadout.size():
		return
	if loadout[slot_idx] == current_weapon:
		return
	_switch_to_weapon(loadout[slot_idx])

func refill_ammo(wep_id: String) -> void:
	if not GameData.WEAPONS.has(wep_id):
		return
	var st := get_weapon_stats(wep_id)
	var pap := 2.0 if bool(pack_a_punched.get(wep_id, false)) else 1.0
	ammo[wep_id] = {"mag": int(st["mag"]), "reserve": int(round(float(GameData.WEAPONS[wep_id]["reserve"]) * pap))}
	if wep_id == current_weapon and reloading:
		reloading = false
		AudioSynth.stop_reload()
		if hands_anim:
			hands_anim.speed_scale = 1.0
			if hands_anim.has_animation("Idle"):
				hands_anim.play("Idle")
	emit_signal("stats_changed")

func max_ammo_all() -> void:
	for wep_id in loadout:
		refill_ammo(wep_id)

func use_medkit() -> void:
	if _use_cooldown > 0.0:
		return
	if int(consumables["medkit"]) <= 0:
		emit_signal("game_message", "SEM MEDI-SHOT!", Color("#f87171"))
		return
	if hp >= max_hp:
		emit_signal("game_message", "VIDA JÁ ESTÁ CHEIA!", Color("#22c55e"))
		return
	_use_cooldown = 0.35
	consumables["medkit"] = int(consumables["medkit"]) - 1
	hp = minf(max_hp, hp + 50.0)
	AudioSynth.play_medkit()
	emit_signal("game_message", "+50 VIDA", Color("#22c55e"))
	emit_signal("stats_changed")

func throw_grenade() -> void:
	if _use_cooldown > 0.0:
		return
	if int(consumables["grenades"]) <= 0:
		emit_signal("game_message", "SEM GRANADAS!", Color("#f87171"))
		return
	_use_cooldown = 0.35
	consumables["grenades"] = int(consumables["grenades"]) - 1
	if _s_grenade_mat == null:
		_s_grenade_mat = StandardMaterial3D.new()
		_s_grenade_mat.albedo_color = Color("#3f6212")
		_s_grenade_mat.metallic = 0.45
		_s_grenade_mat.roughness = 0.42
	var g_node := Node3D.new()
	var loaded = ResourceLoader.load("res://assets/models/utilities/frag-grenade/frag-grenade.obj")
	var mi := MeshInstance3D.new()
	if loaded is Mesh:
		mi.mesh = loaded
		mi.scale = Vector3.ONE * 0.25
	else:
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		mi.mesh = sm
	mi.material_override = _s_grenade_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g_node.add_child(mi)
	get_parent().add_child(g_node)
	g_node.global_position = camera.global_position - camera.global_transform.basis.z * 0.6
	var vel := (-camera.global_transform.basis.z * 14.5) + Vector3.UP * 4.2
	_grenades.append({"node": g_node, "vel": vel, "fuse": 1.35})
	AudioSynth.play_grenade_action("grenade_throw")
	emit_signal("stats_changed")

func start_inspect() -> void:
	if _is_dead or downed or reloading or third_person or Input.is_action_pressed("ads") or Input.is_action_pressed("shoot"):
		return
	inspecting = true
	_inspect_timer = 0.0
	AudioSynth.play_inspect()

func take_player_damage(amount: float, source_pos: Vector3 = Vector3.INF) -> void:
	if _is_dead or downed or hp <= 0.0 or _damage_grace > 0.0:
		return
	_damage_grace = 0.22
	_hp_regen_delay = 4.0
	_tp_hit_timer = 0.28
	hp = maxf(0.0, hp - amount)
	_trauma = minf(1.0, _trauma + clampf(amount / 45.0, 0.22, 0.55))
	cam_kick_vel += Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))
	if source_pos != Vector3.INF and is_instance_valid(camera):
		var to_src := Vector3(source_pos.x - global_position.x, 0.0, source_pos.z - global_position.z)
		if to_src.length_squared() > 0.001:
			to_src = to_src.normalized()
			var fwd := Vector3(-camera.global_transform.basis.z.x, 0.0, -camera.global_transform.basis.z.z).normalized()
			var rgt := Vector3(camera.global_transform.basis.x.x, 0.0, camera.global_transform.basis.x.z).normalized()
			emit_signal("directional_damage", atan2(to_src.dot(rgt), to_src.dot(fwd)))
	AudioSynth.play_player_hurt()
	emit_signal("stats_changed")
	if hp <= 0.0:
		var has_alive_ally := false
		if NetService.is_multiplayer_match() and world_ref != null and world_ref.has_method("has_alive_teammate"):
			has_alive_ally = world_ref.has_alive_teammate()
		if has_alive_ally:
			downed = true
			match_downs += 1
			bleedout_timer = 30.0
			if reloading:
				AudioSynth.stop_reload()
			reloading = false
			if is_instance_valid(muzzle_flash):
				muzzle_flash.visible = false
			emit_signal("game_message", "VOCÊ FOI DERRUBADO! AGUARDANDO AMIGO REVIVER (5s)!", Color("#ef4444"))
			emit_signal("stats_changed")
			return
		match_downs += 1
		_finish_downed_death()

func _finish_downed_death() -> void:
	downed = false
	_is_dead = true
	if reloading:
		AudioSynth.stop_reload()
	reloading = false
	if is_instance_valid(muzzle_flash):
		muzzle_flash.visible = false
	if is_instance_valid(weapon_pivot):
		weapon_pivot.visible = false
	if is_instance_valid(camera):
		camera.fov = float(GameData.save_data.get("fov", 78.0))
		camera.position = Vector3(0.0, 0.35, 2.6)
	if is_instance_valid(_tp_body):
		_tp_body.visible = true
		if _tp_anim and _tp_anim.has_animation("Death01"):
			_tp_anim.play("Death01", 0.08)
	emit_signal("player_died")

func revive_from_downed() -> void:
	if not downed or _is_dead:
		return
	downed = false
	bleedout_timer = 0.0
	hp = max_hp * 0.50
	_damage_grace = 2.5
	_hp_regen_delay = 3.0
	_head_y_cur = 1.66
	head.position.y = 1.66
	if is_instance_valid(weapon_pivot):
		weapon_pivot.visible = not third_person
	AudioSynth.play_revive()
	emit_signal("game_message", "VOCÊ FOI REVIVIDO COM METADE DA VIDA (%d HP)!" % int(round(hp)), Color("#4ade80"))
	emit_signal("stats_changed")

func add_screen_shake(strength: float) -> void:
	_trauma = minf(1.0, _trauma + clampf(strength * 0.45, 0.05, 0.85))
	cam_kick_vel += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * strength * 0.55

func _build_fps_hands() -> void:
	if grip_mount_node != null and is_instance_valid(grip_mount_node):
		weapon_holder.reparent(hands_root.get_parent(), false)
		muzzle_flash.reparent(hands_root.get_parent(), false)
		grip_mount_node = null
	for c in hands_root.get_children():
		hands_root.remove_child(c)
		c.queue_free()
	var path := "res://assets/models/hands/fps_arms.glb"
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path) as PackedScene
		if res:
			var inst := res.instantiate()
			hands_model_node = inst
			# Place arms so ARM_RIGHT_POCKET_BASE aligns exactly with WeaponPivot origin (0,0,0)
			var pocket_piv := Basis(Vector3.UP, PI) * (ARM_RIGHT_POCKET_BASE * _arms_scale)
			inst.position = -pocket_piv
			inst.rotation.y = PI
			inst.scale = Vector3.ONE * _arms_scale

			if _s_glove_arm_mat == null:
				var glove_shader := Shader.new()
				glove_shader.code = """
shader_type spatial;
render_mode cull_back;
void fragment() {
	float glove = COLOR.r;
	float cuff = COLOR.g;
	float knuck = COLOR.b;
	float sleeve = COLOR.a;
	// Full tactical military combat sleeve (zero bare skin) + matte dark graphite gloves + carbon knuckle guards
	vec3 sleeve_base = vec3(0.115, 0.138, 0.132);
	vec3 sleeve_seam = vec3(0.085, 0.102, 0.098);
	vec3 glove_col = vec3(0.110, 0.122, 0.142);
	vec3 cuff_col = vec3(0.075, 0.084, 0.098);
	vec3 knuck_col = vec3(0.195, 0.212, 0.238);
	// Subtle procedural military ripstop/twill weave + micro grain
	float weave_x = sin(UV.x * 340.0) * 0.5 + 0.5;
	float weave_y = sin(UV.y * 340.0) * 0.5 + 0.5;
	float ripstop = (weave_x * weave_y - 0.25) * 0.022;
	float grain = (fract(sin(dot(UV * 160.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.016;
	vec3 sleeve_col = mix(sleeve_seam, sleeve_base, 0.65 + 0.35 * sleeve) + vec3(ripstop + grain);
	vec3 col = mix(sleeve_col, glove_col + vec3(grain * 0.7), glove);
	col = mix(col, cuff_col, cuff * 0.88);
	col = mix(col, knuck_col, knuck * 0.72);
	ALBEDO = col;
	EMISSION = col * 0.08;
	ROUGHNESS = mix(mix(0.86, 0.85, sleeve), mix(0.78, 0.56, knuck), glove);
	METALLIC = mix(0.0, 0.12, knuck * glove);
	SPECULAR = mix(0.24, 0.38, max(glove, knuck));
}
"""
				_s_glove_arm_mat = ShaderMaterial.new()
				_s_glove_arm_mat.shader = glove_shader

			# Apply materials & vertex colors BEFORE adding to SceneTree to avoid null surface material errors
			var meshes: Array[MeshInstance3D] = []
			_collect_meshes(inst, meshes)
			for m in meshes:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_bake_glove_vertex_colors(m, _s_glove_arm_mat)
				m.material_override = _s_glove_arm_mat

			hands_root.add_child(inst)

			hands_anim = _find_anim_player(inst)
			if hands_anim:
				hands_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				for aname in ["Idle", "Walk"]:
					if hands_anim.has_animation(aname):
						hands_anim.get_animation(aname).loop_mode = Animation.LOOP_LINEAR
				if hands_anim.has_animation("Idle"):
					hands_anim.play("Idle")
					hands_anim.advance(0.05)

			var sk := _find_skeleton(inst)
			if sk and sk.find_bone("DEF-hand.R") >= 0:
				_skel_ref = sk
				_idx_bone_r = [
					sk.find_bone("DEF-f_index.01.R"),
					sk.find_bone("DEF-f_index.02.R"),
					sk.find_bone("DEF-f_index.03.R"),
					sk.find_bone("DEF-thumb.02.R"),
					sk.find_bone("DEF-f_middle.02.R"),
					sk.find_bone("DEF-f_ring.02.R"),
					sk.find_bone("DEF-f_pinky.02.R"),
				]
				_left_bones = {
					"sh": sk.find_bone("DEF-shoulder.L"),
					"ua": sk.find_bone("DEF-upper_arm.L"),
					"uat": sk.find_bone("DEF-upper_arm.L.001"),
					"fa": sk.find_bone("DEF-forearm.L"),
					"fat": sk.find_bone("DEF-forearm.L.001"),
					"hand": sk.find_bone("DEF-hand.L"),
				}
				if int(_left_bones["sh"]) >= 0:
					_sh_rest_pos = sk.get_bone_pose_position(int(_left_bones["sh"]))
					_sh_rest_valid = true
				_left_fingers.clear()
				_left_thumb_bones.clear()
				for tfn in ["DEF-thumb.01.L", "DEF-thumb.02.L", "DEF-thumb.03.L"]:
					var tfi := sk.find_bone(tfn)
					if tfi >= 0:
						_left_thumb_bones.append(tfi)
				for fn in [
					"DEF-f_index.01.L", "DEF-f_index.02.L", "DEF-f_index.03.L",
					"DEF-f_middle.01.L", "DEF-f_middle.02.L", "DEF-f_middle.03.L",
					"DEF-f_ring.01.L", "DEF-f_ring.02.L", "DEF-f_ring.03.L",
					"DEF-f_pinky.01.L", "DEF-f_pinky.02.L", "DEF-f_pinky.03.L",
				]:
					var fi := sk.find_bone(fn)
					if fi >= 0:
						_left_fingers.append(fi)

				# Attach discreet 3D Tactical Watch to Left Wrist (never painted by weapon skins)
				_attach_tactical_wrist_watch(sk)

				var hand_attach := BoneAttachment3D.new()
				hand_attach.name = "RightHandWeaponAttach"
				hand_attach.bone_name = "DEF-hand.R"
				sk.add_child(hand_attach)
				var grip_mount := Node3D.new()
				grip_mount.name = "GripMount"
				hand_attach.add_child(grip_mount)
				grip_mount_node = grip_mount

				var r_idx := sk.find_bone("DEF-hand.R")
				var hand_gp := sk.get_bone_global_pose(r_idx)
				# Align grip_mount so local -Z points forward in WeaponPivot (camera -Z), and sits at ARM_RIGHT_POCKET_BASE
				grip_mount.basis = (Basis(Vector3.UP, PI) * hand_gp.basis).inverse()
				grip_mount.scale = Vector3.ONE / _arms_scale
				grip_mount.position = hand_gp.basis.inverse() * (ARM_RIGHT_POCKET_BASE - hand_gp.origin)

				weapon_holder.reparent(grip_mount, false)
				weapon_holder.position = Vector3.ZERO
				weapon_holder.rotation = Vector3.ZERO
				muzzle_flash.reparent(grip_mount, false)
				muzzle_flash.position = Vector3(0.0, 0.04, -0.45)
			return

func _attach_tactical_wrist_watch(sk: Skeleton3D) -> void:
	var watch_bone := "DEF-forearm.L.001" if sk.find_bone("DEF-forearm.L.001") >= 0 else "DEF-hand.L"
	if sk.find_bone(watch_bone) < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.name = "LeftWristWatchAttach"
	attach.bone_name = watch_bone
	sk.add_child(attach)

	var watch_root := Node3D.new()
	watch_root.name = "TacticalWatch"
	# Positioned cleanly on the upper wrist cuff right behind the left glove
	watch_root.position = Vector3(0.0, 0.095, 0.0)
	attach.add_child(watch_root)

	var strap_mat := StandardMaterial3D.new()
	strap_mat.albedo_color = Color("#14181f")
	strap_mat.roughness = 0.78
	strap_mat.metallic = 0.08

	var bezel_mat := StandardMaterial3D.new()
	bezel_mat.albedo_color = Color("#1e2530")
	bezel_mat.roughness = 0.36
	bezel_mat.metallic = 0.72

	var dial_mat := StandardMaterial3D.new()
	dial_mat.albedo_color = Color("#080d12")
	dial_mat.roughness = 0.22
	dial_mat.metallic = 0.25

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color("#34d399")
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("#10b981")
	glow_mat.emission_energy_multiplier = 1.65
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var strap := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.037
	sm.bottom_radius = 0.037
	sm.height = 0.024
	sm.radial_segments = 14
	strap.mesh = sm
	strap.material_override = strap_mat
	strap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	watch_root.add_child(strap)

	var bezel := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.019
	bm.bottom_radius = 0.021
	bm.height = 0.011
	bm.radial_segments = 8
	bezel.mesh = bm
	bezel.position = Vector3(0.0, 0.0, 0.036)
	bezel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	bezel.material_override = bezel_mat
	bezel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	watch_root.add_child(bezel)

	var dial := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.0145
	dm.bottom_radius = 0.0145
	dm.height = 0.004
	dm.radial_segments = 12
	dial.mesh = dm
	dial.position = Vector3(0.0, 0.0, 0.041)
	dial.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	dial.material_override = dial_mat
	dial.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	watch_root.add_child(dial)

	var marker := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.012, 0.0028, 0.002)
	marker.mesh = mm
	marker.position = Vector3(0.0, 0.002, 0.0435)
	marker.material_override = glow_mat
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	watch_root.add_child(marker)

func _bake_glove_vertex_colors(mi: MeshInstance3D, fallback_mat: Material = null) -> void:
	if mi.mesh == null:
		return
	var new_mesh := ArrayMesh.new()
	var surf_idx := 0
	for s in mi.mesh.get_surface_count():
		var arrs: Array = mi.mesh.surface_get_arrays(s)
		if arrs.size() <= Mesh.ARRAY_VERTEX or not (arrs[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var cols := PackedColorArray()
		cols.resize(verts.size())
		for i in verts.size():
			var v := verts[i]
			var ax := absf(v.x)
			# Full-length tactical sleeve all the way up to wrist cuff (zero bare skin!)
			var glove := clampf((ax - 0.705) / 0.018, 0.0, 1.0)
			var sleeve := clampf((0.712 - ax) / 0.016, 0.0, 1.0)
			var cuff := clampf(1.0 - absf(ax - 0.706) / 0.024, 0.0, 1.0)
			var elbow_seam := clampf(1.0 - absf(ax - 0.485) / 0.020, 0.0, 1.0) * 0.45
			var knuck := clampf(1.0 - absf(ax - 0.855) / 0.024, 0.0, 1.0) if v.y > -0.008 else 0.0
			cols[i] = Color(glove, maxf(cuff, elbow_seam), knuck, sleeve)
		arrs[Mesh.ARRAY_COLOR] = cols
		new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
		var orig_m := mi.mesh.surface_get_material(s)
		if orig_m != null:
			new_mesh.surface_set_material(surf_idx, orig_m)
		elif fallback_mat != null:
			new_mesh.surface_set_material(surf_idx, fallback_mat)
		surf_idx += 1
	mi.mesh = new_mesh

func _apply_weapon_arm_pose() -> void:
	if _skel_ref == null or _idx_bone_r.size() < 7:
		return
	# 1. Right Hand Trigger Finger curved smoothly onto trigger guard, remaining fingers locked on pistol grip
	var bi1: int = _idx_bone_r[0]
	var bi2: int = _idx_bone_r[1]
	var bi3: int = _idx_bone_r[2]
	if bi1 >= 0:
		var r1 := _skel_ref.get_bone_pose_rotation(bi1)
		_skel_ref.set_bone_pose_rotation(bi1, r1 * Quaternion(Vector3.BACK, 0.08 + trigger_pull * 0.05) * Quaternion(Vector3.RIGHT, 0.24 + trigger_pull * 0.14))
	if bi2 >= 0:
		var r2 := _skel_ref.get_bone_pose_rotation(bi2)
		_skel_ref.set_bone_pose_rotation(bi2, r2 * Quaternion(Vector3.RIGHT, 0.40 + trigger_pull * 0.34))
	if bi3 >= 0:
		var r3 := _skel_ref.get_bone_pose_rotation(bi3)
		_skel_ref.set_bone_pose_rotation(bi3, r3 * Quaternion(Vector3.RIGHT, 0.28 + trigger_pull * 0.20))
	if _idx_bone_r[3] >= 0:
		_skel_ref.set_bone_pose_rotation(_idx_bone_r[3], _skel_ref.get_bone_pose_rotation(_idx_bone_r[3]) * Quaternion(Vector3(0.4, 0.2, 1.0).normalized(), -0.24))
	for k in [4, 5, 6]:
		var fb: int = _idx_bone_r[k]
		if fb >= 0:
			_skel_ref.set_bone_pose_rotation(fb, _skel_ref.get_bone_pose_rotation(fb) * Quaternion(Vector3.RIGHT, 0.18))

	# 2. Twist-safe 2-Bone Analytical Left Arm IK (Shoulder -> Elbow -> Wrist) locked to LeftHandAnchor / Reload MagPoint
	if _ik_blend <= 0.02 or _left_bones.is_empty() or grip_mount_node == null:
		return
	var ua: int = _left_bones["ua"]
	var uat: int = _left_bones["uat"]
	var fa: int = _left_bones["fa"]
	var fat: int = _left_bones["fat"]
	var lh: int = _left_bones["hand"]
	var sh: int = _left_bones["sh"]
	if ua < 0 or fa < 0 or lh < 0:
		return

	# Keep shoulder anchored cleanly below/behind camera so cut-off arm ends NEVER enter camera view
	if sh >= 0:
		var base_sh := _sh_rest_pos if _sh_rest_valid else _skel_ref.get_bone_pose_position(sh)
		var sh_shift := Vector3(-0.012, -0.022, 0.020) * _ik_blend if not _cur_is_pistol else Vector3(0.0, -0.018, 0.010) * _ik_blend
		_skel_ref.set_bone_pose_position(sh, base_sh + sh_shift)

	# Compute live left-hand target in GripMount local space (follows pump-action & detaches to mag on reload)
	var live_left_local := _left_hand_anchor.position if is_instance_valid(_left_hand_anchor) else _cur_forend_local
	if reloading:
		var rp := clampf(reload_elapsed / maxf(0.18, reload_duration), 0.0, 1.0)
		var mag_w := 0.0
		var mag_drop := Vector3.ZERO
		if rp < 0.22:
			mag_w = smoothstep(0.0, 0.22, rp)
		elif rp < 0.62:
			mag_w = 1.0
			var dt_m := sin(((rp - 0.22) / 0.40) * PI)
			mag_drop = Vector3(-0.02, -0.14 * dt_m, 0.04 * dt_m)
		elif rp < 0.86:
			mag_w = 1.0 - smoothstep(0.62, 0.86, rp)
		live_left_local = live_left_local.lerp(_cur_mag_local + mag_drop, mag_w)

	var skel_to_grip: Transform3D = _skel_ref.global_transform.affine_inverse() * grip_mount_node.global_transform
	var target_skel: Vector3 = skel_to_grip * live_left_local

	var S: Vector3 = _skel_ref.get_bone_global_pose(ua).origin
	var raw_wrist: Vector3 = _skel_ref.get_bone_global_pose(lh).origin
	var T := raw_wrist.lerp(target_skel, _ik_blend)
	var ST := T - S
	var d := clampf(ST.length(), 0.06, L1_LEN + L2_LEN - 0.008)
	var dir := ST.normalized()

	# Outward & downward elbow pole vector (skeleton pre-PI-rotated space: +X = player left, -Y = down, -Z = back)
	var pole := Vector3(0.58, -1.0, -0.24).normalized()
	var bend := (pole - dir * pole.dot(dir))
	if bend.length_squared() < 0.0001:
		bend = Vector3.DOWN
	else:
		bend = bend.normalized()

	var cos_a := clampf((L1_LEN * L1_LEN + d * d - L2_LEN * L2_LEN) / (2.0 * L1_LEN * d), -1.0, 1.0)
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	var u1 := (dir * cos_a + bend * sin_a).normalized()
	var E := S + u1 * L1_LEN
	var u2 := (T - E).normalized()

	# Align +Z UP with natural forearm/upper-arm roll so wrist NEVER candy-wrappers
	var b1 := _basis_from_y(u1, Vector3(-0.12, 0.90, 0.42).normalized())
	var p_ua := _skel_ref.get_bone_parent(ua)
	var p_ua_b := _skel_ref.get_bone_global_pose(p_ua).basis if p_ua >= 0 else Basis.IDENTITY
	_skel_ref.set_bone_pose_rotation(ua, Quaternion(p_ua_b.inverse() * b1))
	if uat >= 0:
		_skel_ref.set_bone_pose_rotation(uat, Quaternion.IDENTITY)

	var fore_up_hint := Vector3(0.32, 0.78, -0.54).normalized()
	var b2 := _basis_from_y(u2, fore_up_hint)
	_skel_ref.set_bone_pose_rotation(fa, Quaternion(b1.inverse() * b2))

	# Orient Left Hand cleanly by weapon category (cup for pistols, upright wrap for foregrips, tactical C-clamp for handguards)
	var hand_des: Basis
	if _cur_left_mode == "cup":
		hand_des = _basis_from_y(Vector3(-0.56, 0.14, 0.81).normalized(), Vector3(-0.04, 0.96, -0.26).normalized())
	elif _cur_left_mode == "foregrip":
		hand_des = _basis_from_y(Vector3(-0.34, 0.24, 0.91).normalized(), Vector3(0.24, 0.94, -0.22).normalized())
	else:
		hand_des = _basis_from_y(Vector3(-0.28, 0.28, 0.92).normalized(), Vector3(0.44, 0.87, -0.22).normalized())
	var q_wrist := Quaternion(b2.inverse() * hand_des)
	if fat >= 0:
		# Share 48% of wrist rotation cleanly onto twist bone DEF-forearm.L.001 to eliminate wrist pinch/twist
		var q_fat := Quaternion.IDENTITY.slerp(q_wrist, 0.48)
		_skel_ref.set_bone_pose_rotation(fat, q_fat)
		_skel_ref.set_bone_pose_rotation(lh, q_fat.inverse() * q_wrist)
	else:
		_skel_ref.set_bone_pose_rotation(lh, q_wrist)

	var base_curl := 0.16 if _cur_left_mode == "cup" else (0.30 if _cur_left_mode == "foregrip" else 0.24)
	for f_idx in _left_fingers.size():
		var fi: int = _left_fingers[f_idx]
		var finger_grp := float(f_idx / 3) # 0=index, 1=middle, 2=ring, 3=pinky
		var joint_lvl := f_idx % 3 # 0=.01, 1=.02, 2=.03
		var curl_a := (base_curl + finger_grp * 0.042) * (0.85 if joint_lvl == 2 else 1.0)
		var rf := _skel_ref.get_bone_pose_rotation(fi)
		_skel_ref.set_bone_pose_rotation(fi, rf * Quaternion(Vector3.RIGHT, curl_a))
	for t_idx in _left_thumb_bones.size():
		var ti: int = _left_thumb_bones[t_idx]
		var rt := _skel_ref.get_bone_pose_rotation(ti)
		var q_t: Quaternion
		if _cur_is_pistol:
			q_t = Quaternion(Vector3.FORWARD, -0.14) * Quaternion(Vector3.RIGHT, 0.08)
		elif _cur_left_mode == "foregrip":
			q_t = Quaternion(Vector3.FORWARD, -0.22) * Quaternion(Vector3.RIGHT, 0.10)
		else:
			# C-clamp thumb resting high & forward along top-left handguard rail
			q_t = (Quaternion(Vector3.FORWARD, 0.14) * Quaternion(Vector3.RIGHT, -0.12)) if t_idx == 0 else Quaternion(Vector3.RIGHT, 0.06)
		_skel_ref.set_bone_pose_rotation(ti, rt * q_t)

func _basis_from_y(y_axis: Vector3, hint_z: Vector3) -> Basis:
	var y := y_axis.normalized()
	var x := y.cross(hint_z)
	if x.length_squared() < 0.0001:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var f := _find_skeleton(c)
		if f:
			return f
	return null

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var f := _find_anim_player(c)
		if f:
			return f
	return null

func _rebuild_weapon_model() -> void:
	weapon_holder.visible = false
	for c in weapon_holder.get_children():
		if c is Node3D:
			(c as Node3D).visible = false
		c.name = "_old_wep_" + str(c.get_instance_id())
		c.queue_free()
	var w: Dictionary = GameData.WEAPONS[current_weapon]
	var skin := GameData.get_weapon_skin(current_weapon)
	var use_skin_glb := str(skin["glb"]) != "" and str(skin["family"]) == str(w["skin_family"])
	var model_path := str(skin["glb"]) if use_skin_glb else str(w["model"])
	var res = ResourceLoader.load(model_path) if ResourceLoader.exists(model_path) else null

	var visual_root := Node3D.new()
	if res is PackedScene:
		visual_root.add_child(res.instantiate())
	elif res is Mesh:
		var mi := MeshInstance3D.new()
		mi.mesh = res
		visual_root.add_child(mi)
	else:
		var fallback := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.12, float(w["length"]))
		fallback.mesh = bm
		visual_root.add_child(fallback)

	_normalize_and_skin_weapon(visual_root, float(w["length"]), skin, use_skin_glb, model_path)
	weapon_holder.add_child(visual_root)
	weapon_holder.visible = true
	_rebuild_tp_weapon()
	var g_pct := float(WEAPON_SPECS.get(current_weapon, WEAPON_SPECS["rifle"])["grip_pct"])
	muzzle_flash.position = Vector3(0.0, _cur_sight_above_grip * 0.72, -float(w["length"]) * (1.0 - g_pct) - 0.03)

static func is_decor_mesh_name(mname: String) -> bool:
	var low := mname.to_lower()
	return ("display_" in low) or ("muzzle_flash" in low) or ("decor_shell" in low) or ("spent_shell" in low) or ("burst_case" in low)

static func _rel_transform_to(node: Node3D, root: Node3D) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			xform = (cur as Node3D).transform * xform
		cur = cur.get_parent()
	return xform

func _normalize_and_skin_weapon(root: Node3D, target_len: float, skin: Dictionary, is_skin_glb: bool, model_path: String = "") -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	if meshes.is_empty():
		return

	var skin_id := GameData.get_weapon_skin_id(current_weapon)
	var rot_y := GameData.skin_rot_y(current_weapon, skin_id if is_skin_glb else "standard")
	var geom_key := "%s|%s|%.3f|%.3f" % [current_weapon, model_path, target_len, rot_y]
	var scale_f := 1.0
	var center := Vector3.ZERO
	var nmin := Vector3(-0.04, -0.08, -target_len * 0.5)
	var nmax := Vector3(0.04, 0.08, target_len * 0.5)
	var sight_y := 0.08
	var grip_y := 0.0
	var grip_z := 0.0

	if _s_weapon_geom_cache.has(geom_key):
		for m in meshes:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if is_decor_mesh_name(m.name):
				m.visible = false
		var gc: Dictionary = _s_weapon_geom_cache[geom_key]
		scale_f = float(gc["scale_f"])
		center = gc["center"]
		nmin = gc["nmin"]
		nmax = gc["nmax"]
		sight_y = float(gc["sight_y"])
		grip_y = float(gc["grip_y"])
		grip_z = float(gc["grip_z"])
		_cur_grip_local = gc["grip_local"]
		_cur_sight_above_grip = float(gc["sight_above"])
		_cur_is_pistol = bool(gc["is_pistol"])
		_cur_left_mode = str(gc["left_mode"])
		_cur_forend_local = gc["forend_local"]
		_cur_mag_local = gc["mag_local"]
	else:
		var min_v := Vector3(INF, INF, INF)
		var max_v := Vector3(-INF, -INF, -INF)
		var all_verts: Array[Vector3] = []
		for m in meshes:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if is_decor_mesh_name(m.name):
				m.visible = false
				continue
			if m.mesh == null:
				continue
			var rel_xform: Transform3D = _rel_transform_to(m, root)
			var bb: AABB = m.mesh.get_aabb()
			for corner_i in 8:
				var pt: Vector3 = rel_xform * bb.get_endpoint(corner_i)
				min_v = min_v.min(pt)
				max_v = max_v.max(pt)
			for s in m.mesh.get_surface_count():
				var arrs: Array = m.mesh.surface_get_arrays(s)
				if arrs.size() > Mesh.ARRAY_VERTEX and arrs[Mesh.ARRAY_VERTEX] is PackedVector3Array:
					var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
					var step := maxi(1, verts.size() / 450)
					var vi := 0
					while vi < verts.size():
						all_verts.append(rel_xform * verts[vi])
						vi += step

		var sz := max_v - min_v
		if not is_finite(sz.x) or sz.length() < 0.001:
			return
		var major := maxf(sz.x, maxf(sz.z, 0.05))
		scale_f = target_len / major
		center = (min_v + max_v) * 0.5

		# Transform sampled vertices into normalized (-Z = muzzle, +Z = rear) centered coords
		var xf_norm := Transform3D(Basis(Vector3.UP, rot_y).scaled(Vector3.ONE * scale_f), Vector3.ZERO)
		nmin = Vector3(INF, INF, INF)
		nmax = Vector3(-INF, -INF, -INF)
		var nverts: Array[Vector3] = []
		for v in all_verts:
			var nv := xf_norm * (v - center)
			nverts.append(nv)
			nmin = nmin.min(nv)
			nmax = nmax.max(nv)

		var spec: Dictionary = WEAPON_SPECS.get(current_weapon, WEAPON_SPECS["rifle"])
		var grip_pct := float(spec["grip_pct"])
		var forend_pct := float(spec["forend_pct"])
		var grip_rise := float(spec["grip_rise"])
		var z_len := maxf(0.05, nmax.z - nmin.z)

		# Grip Z along normalized model (+Z rear -> -Z muzzle): 0% is nmax.z, 100% is nmin.z
		grip_z = nmax.z - grip_pct * z_len
		var grip_top_y := -INF
		var grip_bot_y := INF
		for nv in nverts:
			if absf(nv.z - grip_z) <= 0.045 and absf(nv.x) <= 0.04:
				grip_top_y = maxf(grip_top_y, nv.y)
				grip_bot_y = minf(grip_bot_y, nv.y)
		if not is_finite(grip_top_y):
			grip_top_y = nmax.y * 0.7
			grip_bot_y = nmin.y
		# Place palm pocket high on pistol grip tang so index finger sits cleanly on trigger guard
		grip_y = clampf(grip_bot_y + grip_rise, grip_bot_y - 0.020, grip_top_y - 0.024)
		_cur_grip_local = Vector3(0.0, grip_y, grip_z)

		# Sight line height relative to grip pocket (top of iron sights / scope at receiver)
		sight_y = -INF
		for nv in nverts:
			if absf(nv.z - (grip_z - 0.03)) <= 0.10 and absf(nv.x) <= 0.028:
				sight_y = maxf(sight_y, nv.y)
		if not is_finite(sight_y):
			sight_y = nmax.y
		_cur_sight_above_grip = clampf(sight_y - grip_y, 0.065, 0.22)

		# Left hand target in GripMount local space (-Z forward, +Y up, -X left)
		_cur_is_pistol = forend_pct < 0.0
		_cur_left_mode = str(spec.get("left_mode", "cup" if _cur_is_pistol else "handguard"))
		if _cur_is_pistol:
			_cur_forend_local = Vector3(0.004, -0.022, 0.016)
			_cur_mag_local = Vector3(0.0, -0.072, 0.012)
		else:
			var fore_z := nmax.z - forend_pct * z_len
			var fore_bot_y := INF
			for nv in nverts:
				if absf(nv.z - fore_z) <= 0.038 and absf(nv.x) <= 0.045:
					fore_bot_y = minf(fore_bot_y, nv.y)
			if not is_finite(fore_bot_y):
				fore_bot_y = grip_y + 0.015
			# Place wrist directly UNDER centerline of handguard/foregrip (+X compensates wrist-to-palm offset so fingers wrap underside cleanly)
			var handguard_y := clampf(fore_bot_y, grip_y - 0.022, grip_top_y - 0.022)
			var x_lat := 0.024 if _cur_left_mode == "foregrip" else 0.026
			var z_rel := clampf(fore_z - grip_z, -0.32, -0.10)
			_cur_forend_local = Vector3(x_lat, (handguard_y - grip_y) - 0.008, z_rel)
			_cur_mag_local = Vector3(0.018, -0.088, clampf(z_rel * 0.45, -0.16, -0.05))

		# Automatic AABB validation: guarantee LeftHandAnchor stays cleanly inside weapon's physical bounds
		var aabb_min := nmin - _cur_grip_local
		var aabb_max := nmax - _cur_grip_local
		if not _cur_is_pistol:
			_cur_forend_local.x = clampf(_cur_forend_local.x, aabb_min.x - 0.020, aabb_max.x + 0.055)
			_cur_forend_local.y = clampf(_cur_forend_local.y, aabb_min.y - 0.035, aabb_max.y - 0.012)
			_cur_forend_local.z = clampf(_cur_forend_local.z, maxf(aabb_min.z + 0.04, -0.32), aabb_max.z - 0.02)

		_s_weapon_geom_cache[geom_key] = {
			"scale_f": scale_f,
			"center": center,
			"nmin": nmin,
			"nmax": nmax,
			"sight_y": sight_y,
			"grip_y": grip_y,
			"grip_z": grip_z,
			"grip_local": _cur_grip_local,
			"sight_above": _cur_sight_above_grip,
			"is_pistol": _cur_is_pistol,
			"left_mode": _cur_left_mode,
			"forend_local": _cur_forend_local,
			"mag_local": _cur_mag_local,
		}

	var offset_node := Node3D.new()
	root.add_child(offset_node)
	for child in root.get_children():
		if child != offset_node:
			child.reparent(offset_node, false)
	offset_node.position = -center

	# Align normalized model so its exact grip pocket sits at (0, 0, 0) inside GripMount (= right palm pocket!)
	root.rotation.y = rot_y
	root.scale = Vector3.ONE * scale_f
	root.position = -_cur_grip_local

	var is_pap := bool(pack_a_punched.get(current_weapon, false))
	_dusk_sight_red_nodes.clear()
	_dusk_sight_holo_nodes.clear()
	_dusk_magnifier_nodes.clear()
	_dusk_red_glass_mi = null
	_dusk_holo_glass_mi = null
	_dusk_mag_lens_mi = null
	_dusk_root = null
	_has_cur_optic_local = false
	_cur_magnified = false
	_part_bolt = null
	_part_charge = null
	_part_mag = null
	_part_pump = null
	_part_trigger = null
	_part_rest.clear()
	var w_cfg: Dictionary = GameData.WEAPONS.get(current_weapon, GameData.WEAPONS["rifle"])
	var has_dusk_pbr := str(w_cfg.get("pbr_tex", "")) != ""
	if has_dusk_pbr:
		_dusk_root = root
		for dm in meshes:
			var dmn := dm.name.to_lower()
			if dmn == "magnifier":
				_dusk_magnifier_nodes.append(dm)
			elif dmn == "mag_lens":
				_dusk_magnifier_nodes.append(dm)
				_dusk_mag_lens_mi = dm
			elif dmn == "sight_red":
				_dusk_sight_red_nodes.append(dm)
			elif dmn == "red_glass":
				_dusk_sight_red_nodes.append(dm)
				_dusk_red_glass_mi = dm
			elif dmn == "sight_holo":
				_dusk_sight_holo_nodes.append(dm)
			elif dmn == "holo_glass":
				_dusk_sight_holo_nodes.append(dm)
				_dusk_holo_glass_mi = dm
			elif dmn == "bolt":
				_part_bolt = dm
				_part_rest["bolt"] = dm.position
			elif dmn == "charging_handle":
				_part_charge = dm
				_part_rest["charge"] = dm.position
			elif dmn == "mag":
				_part_mag = dm
				_part_rest["mag"] = dm.position
				_part_rest["mag_rot"] = dm.rotation
			elif dmn == "pump":
				_part_pump = dm
				_part_rest["pump"] = dm.position
			elif dmn == "trigger":
				_part_trigger = dm
				_part_rest["trigger"] = dm.position
		# Align Duskline weapon precisely by its real 3D trigger (right hand) and pump/handguard (left hand)
		if is_instance_valid(_part_trigger) and _part_trigger is MeshInstance3D and (_part_trigger as MeshInstance3D).mesh != null:
			var trig_xf := root.transform * _rel_transform_to(_part_trigger, root)
			var trig_c := trig_xf * (_part_trigger as MeshInstance3D).mesh.get_aabb().get_center()
			root.position += Vector3(0.0, 0.018, -0.038) - trig_c
		if is_instance_valid(_part_pump) and _part_pump is MeshInstance3D and (_part_pump as MeshInstance3D).mesh != null:
			var pump_xf := root.transform * _rel_transform_to(_part_pump, root)
			var pump_c := pump_xf * (_part_pump as MeshInstance3D).mesh.get_aabb().get_center()
			_cur_forend_local = Vector3(pump_c.x + 0.024, pump_c.y - 0.018, pump_c.z)
		elif is_instance_valid(_part_mag) and _part_mag is MeshInstance3D and (_part_mag as MeshInstance3D).mesh != null:
			var mag_xf := root.transform * _rel_transform_to(_part_mag, root)
			var mag_c := mag_xf * (_part_mag as MeshInstance3D).mesh.get_aabb().get_center()
			var fore_fwd := -0.15 if str(w_cfg.get("type", "")) == "rifle" else -0.11
			_cur_forend_local = Vector3(mag_c.x + 0.026, clampf(mag_c.y + 0.044, -0.022, 0.028), mag_c.z + fore_fwd)
	_apply_weapon_realism_materials(meshes, skin, skin_id, is_skin_glb or (skin_id == "standard" and model_path.ends_with(".glb")), is_pap)

	# Attach calibrated 3D physical sight + Marker3D anchors (MuzzlePoint, SightPoint, RightHandAnchor, LeftHandAnchor)
	var wtype := str(w_cfg.get("type", "rifle"))
	var rail_y_rel := clampf(sight_y - grip_y, 0.055, 0.21)
	var sight_z_rel := -0.05 if (wtype == "pistol" or current_weapon == "ray_blaster") else -0.08
	var muzzle_z_rel := clampf(nmin.z - grip_z, -0.82, -0.14)
	var reticle_y_rel := _attach_tactical_3d_sight(wtype, is_pap, current_weapon, rail_y_rel, sight_z_rel, muzzle_z_rel, has_dusk_pbr, model_path.ends_with(".glb"))
	_cur_sight_above_grip = reticle_y_rel
	var muzzle_local := Vector3(0.0, maxf(0.02, rail_y_rel - 0.018), muzzle_z_rel - 0.03)
	if is_instance_valid(weapon_holder):
		for mname in ["MuzzlePoint", "SightPoint", "RightHandAnchor", "LeftHandAnchor", "PaPAura"]:
			var old_m := weapon_holder.get_node_or_null(mname)
			if old_m != null:
				weapon_holder.remove_child(old_m)
				old_m.queue_free()
		_pap_aura_node = null
		var mp := Marker3D.new()
		mp.name = "MuzzlePoint"
		mp.position = muzzle_local
		weapon_holder.add_child(mp)
		var sp := Marker3D.new()
		sp.name = "SightPoint"
		sp.position = Vector3(0.0, reticle_y_rel, sight_z_rel)
		weapon_holder.add_child(sp)
		var rha := Marker3D.new()
		rha.name = "RightHandAnchor"
		rha.position = Vector3.ZERO
		weapon_holder.add_child(rha)
		_right_hand_anchor = rha
		var lha := Marker3D.new()
		lha.name = "LeftHandAnchor"
		lha.position = _cur_forend_local
		weapon_holder.add_child(lha)
		_left_hand_anchor = lha
	if is_instance_valid(muzzle_flash):
		muzzle_flash.position = muzzle_local

func _ensure_sight_materials() -> void:
	if _s_sight_frame_mat != null:
		return
	_s_sight_frame_mat = StandardMaterial3D.new()
	_s_sight_frame_mat.albedo_color = Color("#181d26")
	_s_sight_frame_mat.metallic = 0.72
	_s_sight_frame_mat.roughness = 0.34
	_s_sight_glass_mat = StandardMaterial3D.new()
	_s_sight_glass_mat.albedo_color = Color(0.55, 0.85, 1.0, 0.08)
	_s_sight_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_s_sight_glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_s_sight_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_s_sight_red_mat = StandardMaterial3D.new()
	_s_sight_red_mat.albedo_color = Color("#ff2238")
	_s_sight_red_mat.emission_enabled = true
	_s_sight_red_mat.emission = Color("#ff1128")
	_s_sight_red_mat.emission_energy_multiplier = 3.6
	_s_sight_red_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_s_sight_cyan_mat = StandardMaterial3D.new()
	_s_sight_cyan_mat.albedo_color = Color("#38bdf8")
	_s_sight_cyan_mat.emission_enabled = true
	_s_sight_cyan_mat.emission = Color("#0ea5e9")
	_s_sight_cyan_mat.emission_energy_multiplier = 3.6
	_s_sight_cyan_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_s_sight_pap_mat = StandardMaterial3D.new()
	_s_sight_pap_mat.albedo_color = Color("#e879f9")
	_s_sight_pap_mat.emission_enabled = true
	_s_sight_pap_mat.emission = Color("#c026d3")
	_s_sight_pap_mat.emission_energy_multiplier = 3.8
	_s_sight_pap_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_s_sight_tritium_g_mat = StandardMaterial3D.new()
	_s_sight_tritium_g_mat.albedo_color = Color("#4ade80")
	_s_sight_tritium_g_mat.emission_enabled = true
	_s_sight_tritium_g_mat.emission = Color("#22c55e")
	_s_sight_tritium_g_mat.emission_energy_multiplier = 3.2
	_s_sight_tritium_g_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_s_sight_tritium_o_mat = StandardMaterial3D.new()
	_s_sight_tritium_o_mat.albedo_color = Color("#fb923c")
	_s_sight_tritium_o_mat.emission_enabled = true
	_s_sight_tritium_o_mat.emission = Color("#f97316")
	_s_sight_tritium_o_mat.emission_energy_multiplier = 3.6
	_s_sight_tritium_o_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func _add_sight_part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _sync_duskline_built_in_optics(is_pap: bool) -> float:
	var use_mag := (_sight_mode == 2) and is_instance_valid(_dusk_mag_lens_mi)
	var use_holo := (_sight_mode >= 1) and (not use_mag) and is_instance_valid(_dusk_holo_glass_mi)
	_cur_magnified = use_mag
	for rn in _dusk_sight_red_nodes:
		if is_instance_valid(rn):
			rn.visible = (not use_holo) or use_mag
	for hn in _dusk_sight_holo_nodes:
		if is_instance_valid(hn):
			hn.visible = use_holo
	for mn in _dusk_magnifier_nodes:
		if is_instance_valid(mn):
			mn.visible = use_mag
	var active_glass: MeshInstance3D = _dusk_mag_lens_mi if use_mag else (_dusk_holo_glass_mi if use_holo else _dusk_red_glass_mi)
	if is_instance_valid(active_glass):
		var optic_col := Color("#e879f9") if is_pap else (Color("#ff1828") if use_mag else _get_sight_mode_color())
		_optic_shader_mat = _build_duskline_optic_material(optic_col, 1.0 if use_holo else 0.0)
		active_glass.material_override = _optic_shader_mat
		_optic_lens_mi = active_glass
		if active_glass.mesh != null and is_instance_valid(_dusk_root):
			var rel := _dusk_root.transform * _rel_transform_to(active_glass, _dusk_root)
			var c_local := rel * active_glass.mesh.get_aabb().get_center()
			_cur_optic_local = c_local
			_cur_optic_eye_dist = 0.085 if use_mag else 0.115
			_has_cur_optic_local = true
			return clampf(c_local.y, 0.06, 0.24)
	_has_cur_optic_local = false
	return 0.12

func _attach_tactical_3d_sight(wtype: String, is_pap: bool, wep_id: String, rail_y: float, sight_z: float, muzzle_z: float, has_dusk_pbr: bool = false, is_glb_model: bool = false) -> float:
	if not is_instance_valid(weapon_holder):
		return rail_y
	_ensure_sight_materials()
	var old_s := weapon_holder.get_node_or_null("TacticalSight3D")
	if old_s != null:
		weapon_holder.remove_child(old_s)
		old_s.queue_free()
	if has_dusk_pbr and (is_instance_valid(_dusk_red_glass_mi) or is_instance_valid(_dusk_holo_glass_mi)):
		# Duskline AAA GLBs already include real 3D rails, barrel, Aimpoint Red Dot & EOTech Holo meshes
		return _sync_duskline_built_in_optics(is_pap)
	var sroot := Node3D.new()
	sroot.name = "TacticalSight3D"
	weapon_holder.add_child(sroot)

	# Realistic 3D Tactical Hardware Details (Picatinny Top Rail + Muzzle Brake + Side PEQ/Light for legacy OBJs)
	if not is_glb_model:
		var rail_len := clampf(absf(muzzle_z - sight_z) * 0.78, 0.08, 0.28)
		var rail_bm := BoxMesh.new()
		rail_bm.size = Vector3(0.015, 0.0055, rail_len)
		_add_sight_part(sroot, rail_bm, _s_sight_frame_mat, Vector3(0.0, rail_y - 0.001, sight_z - rail_len * 0.35))
		var muzzle_cm := CylinderMesh.new()
		muzzle_cm.top_radius = 0.010 if wtype == "pistol" else 0.013
		muzzle_cm.bottom_radius = 0.009 if wtype == "pistol" else 0.012
		muzzle_cm.height = 0.032 if wtype == "pistol" else 0.048
		muzzle_cm.radial_segments = 10
		_add_sight_part(sroot, muzzle_cm, _s_sight_frame_mat, Vector3(0.0, maxf(0.02, rail_y - 0.017), muzzle_z - 0.012), Vector3(90.0, 0.0, 0.0))
		if wtype != "pistol":
			var peq_bm := BoxMesh.new()
			peq_bm.size = Vector3(0.016, 0.014, 0.056)
			var peq_z := clampf(muzzle_z + 0.11, -0.46, -0.14)
			_add_sight_part(sroot, peq_bm, _s_sight_frame_mat, Vector3(0.019, maxf(0.02, rail_y - 0.014), peq_z))
			var diode_sm := SphereMesh.new()
			diode_sm.radius = 0.0024
			diode_sm.height = 0.0048
			diode_sm.radial_segments = 6
			diode_sm.rings = 3
			_add_sight_part(sroot, diode_sm, _s_sight_tritium_g_mat if not is_pap else _s_sight_pap_mat, Vector3(0.019, maxf(0.02, rail_y - 0.014), peq_z - 0.029))
		else:
			var tac_l := BoxMesh.new()
			tac_l.size = Vector3(0.014, 0.012, 0.042)
			_add_sight_part(sroot, tac_l, _s_sight_frame_mat, Vector3(0.0, maxf(0.004, rail_y - 0.036), muzzle_z + 0.038))

	if wtype == "pistol" or wtype == "shotgun":
		# 3D Tritium Iron Sights (2 glowing green rear notch dots + 1 glowing orange front post dot)
		var rear_z := 0.01 if wtype == "pistol" else -0.02
		var front_z := clampf(muzzle_z + 0.025, -0.62, -0.10)
		var post_bm := BoxMesh.new()
		post_bm.size = Vector3(0.005, 0.011, 0.009)
		var dot_sm := SphereMesh.new()
		dot_sm.radius = 0.0017
		dot_sm.height = 0.0034
		dot_sm.radial_segments = 8
		dot_sm.rings = 4
		for sx: float in [-0.0085, 0.0085]:
			_add_sight_part(sroot, post_bm, _s_sight_frame_mat, Vector3(sx, rail_y + 0.0055, rear_z))
			_add_sight_part(sroot, dot_sm, _s_sight_tritium_g_mat, Vector3(sx, rail_y + 0.0088, rear_z + 0.0046))
		var fpost_bm := BoxMesh.new()
		fpost_bm.size = Vector3(0.004, 0.012, 0.010)
		_add_sight_part(sroot, fpost_bm, _s_sight_frame_mat, Vector3(0.0, rail_y + 0.006, front_z))
		var fdot_mat := _s_sight_pap_mat if is_pap else _s_sight_tritium_o_mat
		_add_sight_part(sroot, dot_sm, fdot_mat, Vector3(0.0, rail_y + 0.0088, front_z + 0.005))
		return rail_y + 0.0088

	if wtype == "sniper":
		# 3D Tactical Sniper Scope Tube (paired with fullscreen HUD SniperScopeOverlayControl on ADS)
		var sc_y := rail_y + 0.028
		var sc_z := sight_z - 0.04
		var ring_bm := BoxMesh.new()
		ring_bm.size = Vector3(0.018, 0.022, 0.016)
		_add_sight_part(sroot, ring_bm, _s_sight_frame_mat, Vector3(0.0, rail_y + 0.011, sc_z + 0.055))
		_add_sight_part(sroot, ring_bm, _s_sight_frame_mat, Vector3(0.0, rail_y + 0.011, sc_z - 0.055))
		var tube_cm := CylinderMesh.new()
		tube_cm.top_radius = 0.016
		tube_cm.bottom_radius = 0.016
		tube_cm.height = 0.22
		tube_cm.radial_segments = 14
		_add_sight_part(sroot, tube_cm, _s_sight_frame_mat, Vector3(0.0, sc_y, sc_z), Vector3(90.0, 0.0, 0.0))
		var bell_cm := CylinderMesh.new()
		bell_cm.top_radius = 0.023
		bell_cm.bottom_radius = 0.016
		bell_cm.height = 0.065
		bell_cm.radial_segments = 14
		_add_sight_part(sroot, bell_cm, _s_sight_frame_mat, Vector3(0.0, sc_y, sc_z - 0.135), Vector3(90.0, 0.0, 0.0))
		return sc_y

	# SMGs, LMGs & Assault Rifles: Sleek 3D Red Dot / Reflex Holographic Optic
	var base_bm := BoxMesh.new()
	base_bm.size = Vector3(0.026, 0.007, 0.052)
	_add_sight_part(sroot, base_bm, _s_sight_frame_mat, Vector3(0.0, rail_y + 0.0035, sight_z))
	var win_cy := rail_y + 0.020
	var side_bm := BoxMesh.new()
	side_bm.size = Vector3(0.0032, 0.026, 0.036)
	_add_sight_part(sroot, side_bm, _s_sight_frame_mat, Vector3(-0.0145, win_cy, sight_z))
	_add_sight_part(sroot, side_bm, _s_sight_frame_mat, Vector3(0.0145, win_cy, sight_z))
	var top_bm := BoxMesh.new()
	top_bm.size = Vector3(0.032, 0.0032, 0.036)
	_add_sight_part(sroot, top_bm, _s_sight_frame_mat, Vector3(0.0, win_cy + 0.013, sight_z))
	var glass_qm := QuadMesh.new()
	glass_qm.size = Vector2(0.026, 0.023)
	var optic_col := Color("#e879f9") if is_pap else (Color("#38bdf8") if wep_id == "energy" else _get_sight_mode_color())
	_optic_shader_mat = _build_duskline_optic_material(optic_col, 1.0 if _sight_mode >= 1 else 0.0)
	_optic_lens_mi = _add_sight_part(sroot, glass_qm, _optic_shader_mat, Vector3(0.0, win_cy, sight_z))
	return win_cy

func _build_weapon_detail_textures() -> void:
	if _s_gun_normal_tex != null:
		return
	var n_fine := FastNoiseLite.new()
	n_fine.seed = 9351
	n_fine.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n_fine.frequency = 0.18
	n_fine.fractal_octaves = 3
	var base_img := n_fine.get_seamless_image(128, 128)
	var bump_img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var rough_img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		var streak := 0.5 + 0.35 * sin(float(y) * 0.45 + n_fine.get_noise_2d(0.0, float(y) * 1.5) * 1.5)
		for x in 128:
			var g := base_img.get_pixel(x, y).r
			var brush := clampf(g * 0.35 + streak * 0.65, 0.0, 1.0)
			bump_img.set_pixel(x, y, Color(brush, brush, brush, 1.0))
			var rv := clampf(0.36 + (1.0 - brush) * 0.22, 0.32, 0.62)
			rough_img.set_pixel(x, y, Color(rv, rv, rv, 1.0))
	bump_img.bump_map_to_normal_map(1.6)
	_s_gun_normal_tex = ImageTexture.create_from_image(bump_img)
	_s_gun_rough_tex = ImageTexture.create_from_image(rough_img)

func _detect_floor_surface() -> String:
	if world_ref != null and world_ref.has_method("is_in_water_puddle") and world_ref.is_in_water_puddle(global_position):
		return "water"
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.25, 0.0), global_position + Vector3(0.0, -0.45, 0.0), 1, [get_rid()])
		var h := space.intersect_ray(q)
		if not h.is_empty():
			var c = h.get("collider", null)
			if c != null and c.has_meta("surface"):
				return str(c.get_meta("surface"))
	return "concrete"

func _step_dusk_spring(x: float, v: float, target: float, omega: float, zeta: float, dt: float) -> Vector2:
	var f := 1.0 + 2.0 * dt * zeta * omega
	var oo := omega * omega
	var hoo := dt * oo
	var hhoo := dt * hoo
	var det_inv := 1.0 / (f + hhoo)
	var nx := (f * x + dt * v + hhoo * target) * det_inv
	var nv := (v + hoo * (target - x)) * det_inv
	return Vector2(nx, nv)

func _update_duskline_weapon_parts(dt: float) -> void:
	_bolt_anim = maxf(0.0, _bolt_anim - dt * 16.0)
	_pump_anim = maxf(0.0, _pump_anim - dt * 2.6)
	var rel_p := clampf(reload_elapsed / maxf(0.18, reload_duration), 0.0, 1.0) if reloading else 0.0
	var charge_pull := 0.0
	if reloading and rel_p >= 0.72 and rel_p <= 0.94:
		charge_pull = sin(((rel_p - 0.72) / 0.22) * PI)
	if is_instance_valid(_part_bolt) and _part_rest.has("bolt"):
		var br: Vector3 = _part_rest["bolt"]
		var b_travel := maxf(_bolt_anim, charge_pull) * 0.055
		_part_bolt.position = br + Vector3(0.0, 0.0, b_travel)
	if is_instance_valid(_part_charge) and _part_rest.has("charge"):
		var cr: Vector3 = _part_rest["charge"]
		_part_charge.position = cr + Vector3(0.0, 0.0, charge_pull * 0.068)
	if is_instance_valid(_part_pump) and _part_rest.has("pump"):
		var pr: Vector3 = _part_rest["pump"]
		var p_slide := sin(_pump_anim * PI) * 0.085
		_part_pump.position = pr + Vector3(0.0, 0.0, p_slide)
		if is_instance_valid(_left_hand_anchor) and not reloading:
			_left_hand_anchor.position = _cur_forend_local + Vector3(0.0, 0.0, p_slide * (weapon_holder.scale.z if is_instance_valid(weapon_holder) else 1.0))
	if is_instance_valid(_part_trigger) and _part_rest.has("trigger"):
		var tr: Vector3 = _part_rest["trigger"]
		_part_trigger.position = tr + Vector3(0.0, 0.0, trigger_pull * 0.010)
	if is_instance_valid(_part_mag) and _part_rest.has("mag"):
		var mr: Vector3 = _part_rest["mag"]
		var mrot: Vector3 = _part_rest.get("mag_rot", Vector3.ZERO)
		if reloading and rel_p >= 0.16 and rel_p <= 0.66:
			var mp := (rel_p - 0.16) / 0.50
			var drop := sin(mp * PI)
			_part_mag.position = mr + Vector3(-0.08 * drop, -0.30 * drop, 0.02 * drop)
			_part_mag.rotation = mrot + Vector3(0.32 * drop, 0.0, -0.36 * drop)
		else:
			_part_mag.position = mr
			_part_mag.rotation = mrot

func _get_sight_mode_color() -> Color:
	var cols := [Color("#ff1828"), Color("#ff5218"), Color("#22ff66")]
	return cols[_sight_mode % cols.size()]

static var _s_dusk_optic_shader: Shader = null

func _build_duskline_optic_material(mark_col: Color, kind_f: float) -> ShaderMaterial:
	if _s_dusk_optic_shader == null:
		_s_dusk_optic_shader = Shader.new()
		_s_dusk_optic_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec3 u_axis_f = vec3(0.0, 0.0, -1.0);
uniform vec3 u_axis_r = vec3(1.0, 0.0, 0.0);
uniform vec3 u_axis_u = vec3(0.0, 1.0, 0.0);
uniform vec3 u_eye = vec3(0.0);
uniform vec3 u_mark_color = vec3(1.0, 0.08, 0.06);
uniform float u_kind = 0.0;
uniform float u_aimed = 0.0;

varying vec3 v_world;

float mkBand(float d, float hw, float px) {
	return clamp((hw - d) / px + 0.5, 0.0, 1.0) - clamp((-hw - d) / px + 0.5, 0.0, 1.0);
}
float mkDisc(float r, float R, float px) {
	return clamp((R - r) / px + 0.5, 0.0, 1.0);
}
float mkBar(vec2 p, float lo, float hi, float hw, float px) {
	return mkBand(p.y, hw, px) * clamp(min(p.x - lo, hi - p.x) / px + 0.5, 0.0, 1.0);
}

vec2 mkRed(vec2 a, float px) {
	float R = 0.0026;
	float r = length(a);
	float core = mkDisc(r, R, px);
	float d = max(r - R, 0.0);
	float ang = atan(a.y, a.x);
	float spikes = pow(abs(cos(ang * 3.0 + 0.45)), 72.0) * exp(-d / 0.0032) * 0.18;
	float halo = exp(-d / 0.0010) * 0.90 + exp(-d / 0.0036) * 0.28 + spikes;
	return vec2(core, halo);
}

vec2 mkHolo(vec2 a, float px) {
	float R = 0.0148;
	float LW = 0.00056;
	float TW = 0.00062;
	float DOT = 0.00120;
	float r = length(a);
	float ring = mkBand(r - R, LW, px);
	vec2 up = vec2(a.y, a.x);
	vec2 down = vec2(-a.y, a.x);
	vec2 right = vec2(a.x, a.y);
	vec2 left = vec2(-a.x, a.y);
	float ticks = max(max(mkBar(up, R - 0.0029, R + 0.0029, TW, px), mkBar(down, R - 0.0029, R + 0.0050, TW, px)),
		max(mkBar(right, R - 0.0029, R + 0.0029, TW, px), mkBar(left, R - 0.0029, R + 0.0029, TW, px)));
	float dot_c = mkDisc(r, DOT, px);
	float h1 = length(a - vec2(0.0, -0.0056));
	float h2 = length(a - vec2(0.0, -0.0090));
	float pips = max(mkDisc(h1, 0.00056, px), mkDisc(h2, 0.00044, px) * 0.85);
	float core = clamp(max(max(ring, ticks), max(dot_c, pips)), 0.0, 1.0);
	float dr = max(abs(r - R) - LW, 0.0);
	float dd = max(r - DOT, 0.0);
	float halo = exp(-dr / 0.00085) * 0.55 + exp(-dd / 0.00095) * 0.65;
	return vec2(core, halo);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(v_world - u_eye);
	float f = dot(d, u_axis_f);
	vec3 glass_tint = vec3(0.42, 0.72, 0.92);
	float base_a = mix(0.11, 0.06, u_aimed);
	if (f < 0.35) {
		ALBEDO = glass_tint;
		ALPHA = base_a;
	} else {
		vec2 a = vec2(dot(d, u_axis_r), dot(d, u_axis_u)) / f;
		float px = max(length(fwidth(a)) * 0.85, 0.00035);
		vec2 mk = u_kind < 0.5 ? mkRed(a, px) : mkHolo(a, px);
		float glow = mk.x * 2.2 + mk.y * 0.85;
		vec3 ret_col = mix(u_mark_color, vec3(1.0), mk.x * 0.55);
		ALBEDO = mix(glass_tint, ret_col * 1.65, clamp(glow, 0.0, 1.0));
		ALPHA = clamp(base_a + mk.x * 0.95 + mk.y * 0.45, 0.0, 1.0);
	}
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _s_dusk_optic_shader
	sm.set_shader_parameter("u_mark_color", Vector3(mark_col.r, mark_col.g, mark_col.b))
	sm.set_shader_parameter("u_kind", kind_f)
	return sm

func _cycle_sight_mode() -> void:
	_sight_mode = (_sight_mode + 1) % 3
	_ensure_sight_materials()
	var mode_names := ["1X RED DOT ÓPTICO", "1X HOLO EOTECH", "3X MAGNIFIER ÓPTICO" if is_instance_valid(_dusk_mag_lens_mi) else "1X HOLO TÁTICO VERDE"]
	var col := _get_sight_mode_color()
	if _s_sight_red_mat != null:
		_s_sight_red_mat.albedo_color = col
		_s_sight_red_mat.emission = col
	if is_instance_valid(_dusk_red_glass_mi) or is_instance_valid(_dusk_holo_glass_mi):
		_cur_sight_above_grip = _sync_duskline_built_in_optics(bool(pack_a_punched.get(current_weapon, false)))
	elif _optic_shader_mat != null:
		_optic_shader_mat.set_shader_parameter("u_mark_color", Vector3(col.r, col.g, col.b))
		_optic_shader_mat.set_shader_parameter("u_kind", 1.0 if _sight_mode >= 1 else 0.0)
	_seat_vel += 0.55
	AudioSynth.play_sight_swap()
	emit_signal("game_message", "MIRA ÓPTICA: %s [T]" % mode_names[_sight_mode], col)

func _apply_weapon_realism_materials(meshes: Array[MeshInstance3D], skin: Dictionary, skin_id: String, is_skin_glb: bool, _is_pap: bool) -> void:
	var w_entry: Dictionary = GameData.WEAPONS.get(current_weapon, {})
	var ext_pbr_tex := str(w_entry.get("pbr_tex", ""))
	if ext_pbr_tex != "" and ResourceLoader.exists(ext_pbr_tex):
		var ext_arm := str(w_entry.get("pbr_arm", ""))
		var ext_nrm := str(w_entry.get("pbr_norm", ""))
		var pkey := "dusk_pbr_" + current_weapon
		var pmat: StandardMaterial3D = _s_weapon_mat_cache.get(pkey, null)
		if pmat == null:
			pmat = StandardMaterial3D.new()
			pmat.albedo_texture = ResourceLoader.load(ext_pbr_tex) as Texture2D
			pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			pmat.roughness = 0.85
			pmat.metallic = 0.88
			if ext_arm != "" and ResourceLoader.exists(ext_arm):
				var arm_t := ResourceLoader.load(ext_arm) as Texture2D
				if arm_t:
					pmat.ao_enabled = true
					pmat.ao_texture = arm_t
					pmat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
					pmat.ao_light_affect = 0.65
					pmat.roughness_texture = arm_t
					pmat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
					pmat.metallic_texture = arm_t
					pmat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			if ext_nrm != "" and ResourceLoader.exists(ext_nrm):
				var nrm_t := ResourceLoader.load(ext_nrm) as Texture2D
				if nrm_t:
					pmat.normal_enabled = true
					pmat.normal_texture = nrm_t
					pmat.normal_scale = 0.95
			_s_weapon_mat_cache[pkey] = pmat
		var smat: StandardMaterial3D = null
		if skin_id != "standard":
			var skey := "dusk_skin_%s_%s" % [current_weapon, skin_id]
			smat = _s_weapon_mat_cache.get(skey, null)
			if smat == null:
				smat = pmat.duplicate() as StandardMaterial3D
				var st_path := str(skin.get("tex", ""))
				var st_tex: Texture2D = ResourceLoader.load(st_path) as Texture2D if (st_path != "" and ResourceLoader.exists(st_path)) else null
				var rar := str(skin.get("rarity", "COMUM"))
				var is_mythic := (rar == "MÍTICA")
				var is_legendary := (rar == "LENDÁRIA")
				var is_epic := (rar == "ÉPICA")
				var is_gold := (skin_id == "gold")
				if st_tex != null:
					smat.albedo_texture = st_tex
					smat.albedo_color = Color.WHITE
					smat.uv1_triplanar = true
					smat.uv1_scale = Vector3(1.65, 1.65, 1.65)
				else:
					smat.albedo_color = Color(str(skin.get("color", "#778995")))
				if is_gold:
					smat.metallic = 0.96
					smat.roughness = 0.24
				elif is_mythic or is_legendary:
					smat.metallic = 0.78
					smat.roughness = 0.30
				elif is_epic:
					smat.metallic = 0.62
					smat.roughness = 0.42
				else:
					smat.metallic = 0.38
					smat.roughness = 0.58
				if str(skin.get("emissive", "")) != "":
					smat.emission_enabled = true
					if st_tex != null and (is_legendary or is_mythic or is_epic):
						smat.emission_texture = st_tex
						smat.emission = Color.WHITE.lerp(Color(str(skin["emissive"])), 0.35)
					else:
						smat.emission = Color(str(skin["emissive"]))
					smat.emission_energy_multiplier = 0.42 if is_mythic else (0.24 if is_legendary else (0.12 if is_epic else 0.06))
				_s_weapon_mat_cache[skey] = smat
		for m in meshes:
			if m.mesh == null:
				continue
			var mname := m.name.to_lower()
			var is_hw_mesh := ("sight_" in mname) or ("bolt" in mname) or ("charging" in mname) or ("trigger" in mname) or ("selector" in mname) or ("mag" in mname) or ("shell" in mname)
			for s in m.mesh.get_surface_count():
				var orig := m.mesh.surface_get_material(s)
				var oname := str(orig.resource_name).to_lower() if orig else ""
				if ("glass" in oname) or ("lens" in oname):
					continue
				var is_accent := is_hw_mesh or ("black" in oname) or ("rubber" in oname) or ("grip" in oname) or ("optic" in oname) or ("steel" in oname) or ("brass" in oname) or ("red" in oname)
				m.set_surface_override_material(s, pmat if (smat == null or is_accent) else smat)
		return
	if is_skin_glb:
		return

	var skin_tex: Texture2D = null
	var tex_path := str(skin["tex"])
	if tex_path != "" and ResourceLoader.exists(tex_path):
		skin_tex = ResourceLoader.load(tex_path) as Texture2D

	for mi_idx in meshes.size():
		var m := meshes[mi_idx]
		if m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			var orig := m.mesh.surface_get_material(s)
			var orig_name := str(orig.resource_name).to_lower() if orig else ""
			var orig_col := Color("#36404d")
			var orig_tex: Texture2D = null
			if orig is StandardMaterial3D:
				orig_col = (orig as StandardMaterial3D).albedo_color
				orig_tex = (orig as StandardMaterial3D).albedo_texture

			var cache_key := "%s|%s|std|%d|%d" % [current_weapon, skin_id, mi_idx, s]
			if _s_weapon_mat_cache.has(cache_key):
				m.set_surface_override_material(s, _s_weapon_mat_cache[cache_key])
				continue

			var mat := StandardMaterial3D.new()
			if _s_gun_normal_tex:
				mat.normal_enabled = true
				mat.normal_texture = _s_gun_normal_tex
				mat.uv1_triplanar = true
				mat.uv1_scale = Vector3(1.5, 1.5, 1.5)
			if _s_gun_rough_tex:
				mat.roughness_texture = _s_gun_rough_tex

			if skin_id != "standard" and (s == 0 or (not ("wood" in orig_name) and not ("brown" in orig_name) and not ("grip" in orig_name) and not ("rubber" in orig_name) and not ("optic" in orig_name) and not ("scope" in orig_name) and not ("rail" in orig_name))):
				var rar := str(skin.get("rarity", "COMUM"))
				var is_mythic := (rar == "MÍTICA")
				var is_legendary := (rar == "LENDÁRIA")
				var is_epic := (rar == "ÉPICA")
				var is_gold := (skin_id == "gold")
				var raw_col := Color(str(skin["color"]))
				var skin_col := raw_col if (is_legendary or is_mythic or skin_tex != null) else raw_col.lerp(Color("#1f242c"), 0.16)
				var primary := (s == 0)
				if skin_tex != null:
					mat.albedo_texture = skin_tex
					mat.albedo_color = Color.WHITE if primary else Color.WHITE.lerp(skin_col, 0.25)
					mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					mat.uv1_triplanar = true
					mat.uv1_scale = Vector3(1.85, 1.85, 1.85) if primary else Vector3(2.2, 2.2, 2.2)
				elif not primary:
					mat.albedo_color = orig_col.lerp(skin_col, 0.55)
				else:
					mat.albedo_color = skin_col
				if is_gold:
					mat.metallic = 0.94 if primary else 0.78
					mat.roughness = 0.14 if primary else 0.22
				elif is_mythic:
					mat.metallic = 0.84 if primary else 0.65
					mat.roughness = 0.16 if primary else 0.24
				elif is_legendary:
					mat.metallic = 0.72 if primary else 0.56
					mat.roughness = 0.18 if primary else 0.28
				elif is_epic:
					mat.metallic = 0.56 if primary else 0.42
					mat.roughness = 0.26 if primary else 0.36
				else:
					mat.metallic = 0.36 if primary else 0.26
					mat.roughness = 0.42 if primary else 0.52
				if (is_legendary or is_mythic) and not OS.has_feature("web"):
					mat.clearcoat_enabled = true
					mat.clearcoat = 0.85
					mat.clearcoat_roughness = 0.14
				mat.normal_scale = 0.22
				if str(skin["emissive"]) != "":
					mat.emission_enabled = true
					if skin_tex != null and (is_legendary or is_mythic or is_epic):
						mat.emission_texture = skin_tex
						mat.emission = Color.WHITE.lerp(Color(str(skin["emissive"])), 0.35)
					else:
						mat.emission = Color(str(skin["emissive"]))
					var em_str := 0.52 if is_mythic else (0.28 if is_legendary else (0.14 if is_epic else 0.08))
					mat.emission_energy_multiplier = em_str if primary else (em_str * 0.45)
			else:
				if "pink" in orig_name:
					orig_col = Color("#242a33")
				var is_wood := ("wood" in orig_name) or ("brown" in orig_name) or (orig_col.r > orig_col.b * 1.45 and orig_col.g < orig_col.r * 0.82)
				var is_polymer := ("black" in orig_name and s > 0) or ("grip" in orig_name) or ("olive" in orig_name) or ("green" in orig_name) or (orig_col.g > orig_col.b * 1.25 and orig_col.r < orig_col.g * 1.05)
				if orig_tex != null:
					mat.albedo_texture = orig_tex
					mat.albedo_color = Color("#e2e8f0")
					mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					mat.uv1_triplanar = false
					mat.metallic = 0.08 if is_wood else 0.52
					mat.roughness = 0.66 if is_wood else 0.36
					mat.normal_scale = 0.65
				elif is_wood:
					mat.albedo_color = orig_col.lerp(Color("#6b3f24"), 0.30)
					mat.metallic = 0.04
					mat.roughness = 0.70
					mat.normal_scale = 0.16
					mat.uv1_scale = Vector3(1.4, 2.2, 1.4)
				elif is_polymer:
					mat.albedo_color = orig_col.lerp(Color("#2a3038"), 0.38)
					mat.metallic = 0.06
					mat.roughness = 0.65
					mat.normal_scale = 0.18
					mat.uv1_scale = Vector3(1.6, 1.6, 1.6)
				else:
					var lum := orig_col.get_luminance()
					mat.albedo_color = orig_col.lerp(Color("#7a8696"), 0.25) if lum > 0.35 else orig_col.lerp(Color("#3a4452"), 0.48)
					mat.metallic = 0.54
					mat.roughness = 0.32
					mat.normal_scale = 0.75
			_s_weapon_mat_cache[cache_key] = mat
			m.set_surface_override_material(s, mat)

func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)

func _init_vfx_pools() -> void:
	_ray_query = PhysicsRayQueryParameters3D.new()
	_ray_query.exclude = [get_rid()]
	_ray_query.collide_with_areas = true
	_ray_query.collide_with_bodies = true
	_ray_query.collision_mask = 1 | 8

	_grenade_ray = PhysicsRayQueryParameters3D.new()
	_grenade_ray.exclude = [get_rid()]
	_grenade_ray.collide_with_areas = false
	_grenade_ray.collide_with_bodies = true
	_grenade_ray.collision_mask = 1 | 4

	_vfx_pool_root = Node3D.new()
	_vfx_pool_root.name = "VFXPool"
	_vfx_pool_root.top_level = true
	add_child(_vfx_pool_root)

	_shared_decal_mesh = QuadMesh.new()
	_shared_decal_mesh.size = Vector2(0.22, 0.22)
	_mat_decal_stone = StandardMaterial3D.new()
	_mat_decal_stone.albedo_texture = _bullet_hole_tex
	_mat_decal_stone.albedo_color = Color("#e2e8f0")
	_mat_decal_stone.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_decal_stone.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_decal_stone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_decal_stone.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_mat_decal_metal = StandardMaterial3D.new()
	_mat_decal_metal.albedo_texture = _bullet_hole_tex
	_mat_decal_metal.albedo_color = Color("#94a3b8")
	_mat_decal_metal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_decal_metal.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_decal_metal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_decal_metal.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR

	_shared_debris_mesh = BoxMesh.new()
	_shared_debris_mesh.size = Vector3.ONE * 0.048
	_mat_debris_stone = StandardMaterial3D.new()
	_mat_debris_stone.albedo_color = Color("#78716c")
	_mat_debris_stone.roughness = 0.85
	_mat_debris_spark = StandardMaterial3D.new()
	_mat_debris_spark.albedo_color = Color("#facc15")
	_mat_debris_spark.emission_enabled = true
	_mat_debris_spark.emission = Color("#f59e0b")
	_mat_debris_spark.emission_energy_multiplier = 2.0
	_mat_debris_spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_blood = StandardMaterial3D.new()
	_mat_blood.albedo_color = Color("#991b1b")
	_mat_blood.roughness = 0.65

	_shared_casing_mesh = CylinderMesh.new()
	_shared_casing_mesh.top_radius = 0.011
	_shared_casing_mesh.bottom_radius = 0.011
	_shared_casing_mesh.height = 0.042
	_shared_casing_mesh.radial_segments = 6
	_shared_casing_mesh.rings = 1
	_mat_casing_brass = StandardMaterial3D.new()
	_mat_casing_brass.albedo_color = Color("#eab308")
	_mat_casing_brass.metallic = 0.85
	_mat_casing_brass.roughness = 0.28

	var is_web_pool := OS.has_feature("web")
	var decal_cnt := 10 if is_web_pool else DECAL_POOL_SIZE
	var debris_cnt := 10 if is_web_pool else DEBRIS_POOL_SIZE
	var casing_cnt := 4 if is_web_pool else CASING_POOL_SIZE
	var dmg_cnt := 6 if is_web_pool else DMG_NUM_POOL_SIZE
	if is_web_pool and is_instance_valid(camera):
		camera.far = 78.0

	for i in decal_cnt:
		var mi := MeshInstance3D.new()
		mi.mesh = _shared_decal_mesh
		mi.material_override = _mat_decal_stone
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		_vfx_pool_root.add_child(mi)
		_decal_pool.append(mi)

	for i in debris_cnt:
		var mi := MeshInstance3D.new()
		mi.mesh = _shared_debris_mesh
		mi.material_override = _mat_debris_stone
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		_vfx_pool_root.add_child(mi)
		_debris_pool.append(mi)

	for i in casing_cnt:
		var mi := MeshInstance3D.new()
		mi.mesh = _shared_casing_mesh
		mi.material_override = _mat_casing_brass
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		_vfx_pool_root.add_child(mi)
		_casing_pool.append(mi)

	for i in dmg_cnt:
		var dl := Label3D.new()
		dl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		dl.no_depth_test = true
		dl.fixed_size = false
		dl.font_size = 46
		dl.outline_size = 10
		dl.pixel_size = 0.008
		dl.visible = false
		_vfx_pool_root.add_child(dl)
		_dmg_num_pool.append(dl)

	if is_instance_valid(camera) and _muzzle_light == null:
		_muzzle_light = OmniLight3D.new()
		_muzzle_light.position = Vector3(0.22, -0.10, -0.58)
		_muzzle_light.omni_range = 4.6
		_muzzle_light.omni_attenuation = 1.6
		_muzzle_light.shadow_enabled = false
		_muzzle_light.visible = false
		camera.add_child(_muzzle_light)

func _warmup_vfx_shaders() -> void:
	if not is_inside_tree() or not is_instance_valid(camera) or not is_instance_valid(_vfx_pool_root):
		return
	# Render tiny warmup quads offscreen/in front on dedicated temporary nodes so WebGL compiles all VFX shaders without hijacking pooled arrays
	_warmup_frames = 2
	var cam_fwd := camera.global_position - camera.global_transform.basis.z * 0.65
	var mats: Array[Material] = [_mat_decal_stone, _mat_decal_metal, _mat_debris_stone, _mat_debris_spark, _mat_blood, _mat_casing_brass]
	for mat in mats:
		var wmi := MeshInstance3D.new()
		wmi.mesh = _shared_debris_mesh
		wmi.material_override = mat
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wmi.scale = Vector3.ONE * 0.0005
		_vfx_pool_root.add_child(wmi)
		wmi.global_position = cam_fwd
		_warmup_nodes.append(wmi)
	muzzle_flash.visible = true
	muzzle_flash_timer = 0.035

func _build_bullet_hole_texture() -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var dx := (float(x) - 31.5) / 31.5
			var dy := (float(y) - 31.5) / 31.5
			var r := sqrt(dx * dx + dy * dy)
			if r > 0.92:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif r < 0.34:
				img.set_pixel(x, y, Color(0.03, 0.03, 0.04, 0.96))
			elif r < 0.62:
				img.set_pixel(x, y, Color(0.22, 0.20, 0.18, 0.75 * (1.0 - (r - 0.34) / 0.28)))
			else:
				var angle := atan2(dy, dx)
				var crack := 1.0 if absf(sin(angle * 7.0)) > 0.88 else 0.0
				img.set_pixel(x, y, Color(0.08, 0.08, 0.08, crack * 0.55 * (1.0 - r)))
	_bullet_hole_tex = ImageTexture.create_from_image(img)

func _spawn_bullet_decal(pos: Vector3, normal: Vector3, is_metal: bool) -> void:
	if _decal_pool.is_empty():
		return
	var d: MeshInstance3D = _decal_pool[_decal_idx % _decal_pool.size()]
	_decal_idx = (_decal_idx + 1) % _decal_pool.size()
	d.material_override = _mat_decal_metal if is_metal else _mat_decal_stone
	d.global_position = pos + normal * 0.018
	var n_norm := normal.normalized()
	var up_ref := Vector3.FORWARD if absf(n_norm.y) > 0.9 else Vector3.UP
	var x_axis := up_ref.cross(n_norm).normalized()
	var y_axis := n_norm.cross(x_axis).normalized()
	d.global_basis = Basis(x_axis, y_axis, n_norm).rotated(n_norm, randf_range(0.0, TAU))
	d.scale = Vector3.ONE * randf_range(0.85, 1.15)
	d.visible = true
	if not _decals.has(d):
		_decals.append(d)

func _spawn_wall_debris(pos: Vector3, normal: Vector3, in_dir: Vector3, is_metal: bool, count: int = 4) -> void:
	if _debris_pool.is_empty() or not bool(GameData.save_data.get("fx_particles", true)):
		return
	var refl := in_dir.bounce(normal).normalized()
	var spawn_n := mini(count, 4)
	for i in spawn_n:
		var mi: MeshInstance3D = _debris_pool[_debris_idx % _debris_pool.size()]
		_debris_idx = (_debris_idx + 1) % _debris_pool.size()
		mi.material_override = _mat_debris_spark if is_metal else _mat_debris_stone
		mi.global_position = pos + normal * 0.04
		mi.scale = Vector3.ONE * randf_range(0.75, 1.35)
		mi.visible = true
		var vel := refl * randf_range(2.2, 4.8) + normal * randf_range(1.2, 2.8) + Vector3(randf_range(-1.4, 1.4), randf_range(0.4, 1.6), randf_range(-1.4, 1.4))
		_debris_list.append({"node": mi, "vel": vel, "life": 0.45})

func _spawn_blood_fx(pos: Vector3, in_dir: Vector3, count: int = 2) -> void:
	if _debris_pool.is_empty() or not bool(GameData.save_data.get("fx_particles", true)):
		return
	for i in mini(count, 3):
		var mi: MeshInstance3D = _debris_pool[_debris_idx % _debris_pool.size()]
		_debris_idx = (_debris_idx + 1) % _debris_pool.size()
		mi.material_override = _mat_blood
		mi.global_position = pos
		mi.scale = Vector3.ONE * randf_range(0.9, 1.5)
		mi.visible = true
		var vel := in_dir * randf_range(1.6, 3.2) + Vector3(randf_range(-1.5, 1.5), randf_range(0.6, 2.2), randf_range(-1.5, 1.5))
		_debris_list.append({"node": mi, "vel": vel, "life": 0.36})

func _spawn_shell_casing(wtype: String = "rifle") -> void:
	if _casing_pool.is_empty() or not bool(GameData.save_data.get("fx_particles", true)):
		return
	var mi: MeshInstance3D = _casing_pool[_casing_idx % _casing_pool.size()]
	_casing_idx = (_casing_idx + 1) % _casing_pool.size()
	mi.scale = Vector3(1.35, 1.35, 1.35) if (wtype == "shotgun" or wtype == "sniper") else Vector3.ONE
	var cam_b := camera.global_transform.basis
	mi.global_position = camera.global_position - cam_b.z * 0.42 + cam_b.x * 0.14 - cam_b.y * 0.08
	mi.visible = true
	var eject_vel := cam_b.x * randf_range(2.2, 3.4) + Vector3.UP * randf_range(1.6, 2.5) + cam_b.z * randf_range(0.4, 1.0)
	_debris_list.append({"node": mi, "vel": eject_vel, "life": 0.65})

func _spawn_damage_number(world_pos: Vector3, dmg: int, is_head: bool, killed: bool, is_pap: bool) -> void:
	if _dmg_num_pool.is_empty():
		return
	var dl: Label3D = _dmg_num_pool[_dmg_num_idx % _dmg_num_pool.size()]
	_dmg_num_idx = (_dmg_num_idx + 1) % _dmg_num_pool.size()
	dl.text = "%d%s" % [dmg, "!" if is_head else ""]
	var col := Color("#ef4444") if killed else (Color("#facc15") if is_head else (Color("#e879f9") if is_pap else Color("#f8fafc")))
	dl.modulate = col
	dl.outline_modulate = Color(0, 0, 0, 0.95)
	dl.global_position = world_pos + Vector3(randf_range(0.26, 0.40), 0.36, randf_range(-0.12, 0.12))
	dl.scale = Vector3.ONE * (1.28 if is_head or killed else 0.95)
	dl.visible = true
	_dmg_num_list.append({"node": dl, "life": 0.55})

func _attach_pap_aura(holder: Node3D, muzzle_z: float, rail_y: float) -> void:
	if _s_pap_mat == null:
		_s_pap_mat = StandardMaterial3D.new()
		_s_pap_mat.albedo_color = Color(0.84, 0.28, 1.0, 0.24)
		_s_pap_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_s_pap_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_s_pap_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_s_pap_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_s_pap_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var aura := Node3D.new()
	aura.name = "PaPAura"
	var cy_y := maxf(0.025, rail_y - 0.024)
	var b_len := clampf(absf(muzzle_z) * 0.72, 0.14, 0.46)
	# Subtle translucent purple-magenta energy sheath + 2 barrel halo rings (skin remains 100% visible)
	var sheath := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.028
	sm.bottom_radius = 0.032
	sm.height = b_len
	sm.radial_segments = 10
	sheath.mesh = sm
	sheath.material_override = _s_pap_mat
	sheath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheath.rotation_degrees.x = 90.0
	sheath.position = Vector3(0.0, cy_y, muzzle_z * 0.56)
	aura.add_child(sheath)
	for rz in [muzzle_z * 0.34, muzzle_z * 0.86]:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.024
		tm.outer_radius = 0.033
		tm.rings = 14
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = _s_pap_mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.rotation_degrees.x = 90.0
		ring.position = Vector3(0.0, cy_y, rz)
		aura.add_child(ring)
	holder.add_child(aura)
	_pap_aura_node = aura

func _update_fx(dt: float) -> void:
	if is_instance_valid(_pap_aura_node) and _s_pap_mat != null:
		var pulse := 0.18 + 0.09 * sin(Time.get_ticks_msec() * 0.0055)
		_s_pap_mat.albedo_color.a = pulse
	if _warmup_frames > 0:
		_warmup_frames -= 1
		if _warmup_frames == 0:
			for wmi in _warmup_nodes:
				if is_instance_valid(wmi):
					wmi.queue_free()
			_warmup_nodes.clear()

	for i in range(_debris_list.size() - 1, -1, -1):
		var d: Dictionary = _debris_list[i]
		d["life"] -= dt
		var n: Node3D = d["node"]
		var v: Vector3 = d["vel"]
		v.y -= 16.0 * dt
		if is_instance_valid(n):
			n.global_position += v * dt
			n.rotate_x(dt * 14.0)
			n.rotate_z(dt * 9.0)
			if n.global_position.y <= 0.04 and v.y < 0.0:
				n.global_position.y = 0.04
				v.y = absf(v.y) * 0.44
				v.x *= 0.72
				v.z *= 0.72
		d["vel"] = v
		if d["life"] <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.visible = false
			_debris_list.remove_at(i)

	for i in range(_dmg_num_list.size() - 1, -1, -1):
		var dn: Dictionary = _dmg_num_list[i]
		dn["life"] -= dt
		var lnode: Label3D = dn["node"]
		if is_instance_valid(lnode):
			lnode.global_position.y += dt * 1.15
			var a := clampf(float(dn["life"]) / 0.55, 0.0, 1.0)
			lnode.modulate.a = a
			lnode.outline_modulate.a = a
		if dn["life"] <= 0.0 or not is_instance_valid(lnode):
			if is_instance_valid(lnode):
				lnode.visible = false
			_dmg_num_list.remove_at(i)

	var space := get_world_3d().direct_space_state
	for i in range(_grenades.size() - 1, -1, -1):
		var g: Dictionary = _grenades[i]
		g["fuse"] -= dt
		var n: Node3D = g["node"]
		var v: Vector3 = g["vel"]
		v.y -= 18.0 * dt
		if is_instance_valid(n):
			var cur_pos := n.global_position
			var next_pos := cur_pos + v * dt
			var hit := {}
			if _grenade_ray != null and space != null and next_pos.distance_squared_to(cur_pos) > 0.00001:
				var move_dir := (next_pos - cur_pos).normalized()
				_grenade_ray.from = cur_pos
				_grenade_ray.to = next_pos + move_dir * 0.12
				hit = space.intersect_ray(_grenade_ray)
			if not hit.is_empty():
				var nrm: Vector3 = hit["normal"]
				n.global_position = (hit["position"] as Vector3) + nrm * 0.12
				v = v.bounce(nrm) * (0.45 if absf(nrm.y) > 0.6 else 0.58)
				if absf(nrm.y) > 0.6 and absf(v.y) < 0.8:
					v.y = 0.0
			else:
				n.global_position = next_pos
			n.rotate_x(dt * 8.0)
			if n.global_position.y <= 0.12 and v.y < 0.0:
				n.global_position.y = 0.12
				v.y = absf(v.y) * 0.45
				v.x *= 0.65
				v.z *= 0.65
		g["vel"] = v
		if g["fuse"] <= 0.0:
			if is_instance_valid(n):
				var exp_pos := n.global_position
				n.queue_free()
				var dist_p := exp_pos.distance_to(global_position)
				if dist_p < 14.0:
					add_screen_shake(lerpf(1.4, 0.25, dist_p / 14.0))
				if world_ref and world_ref.has_method("trigger_explosion"):
					world_ref.trigger_explosion(exp_pos, 6.2, 220.0, self)
			_grenades.remove_at(i)

func _check_interactables() -> void:
	if world_ref and world_ref.has_method("get_nearest_interactable_prompt"):
		var text: String = world_ref.get_nearest_interactable_prompt(global_position)
		if text != _last_prompt:
			_last_prompt = text
			emit_signal("interaction_prompt_changed", text)

func _setup_star_muzzle_flash() -> void:
	if not is_instance_valid(muzzle_flash):
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var ang := float(k) * (PI / 3.0)
		var dir := Vector3(cos(ang), sin(ang), 0.0)
		var base := Vector3(0.0, 0.0, 0.03)
		var tip := Vector3(0.0, 0.0, -0.22)
		var side_a := dir * 0.11 + Vector3(0.0, 0.0, -0.05)
		var side_b := -dir * 0.11 + Vector3(0.0, 0.0, -0.05)
		st.add_vertex(base); st.add_vertex(side_a); st.add_vertex(tip)
		st.add_vertex(base); st.add_vertex(tip); st.add_vertex(side_b)
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.0, 0.72, 0.18, 0.72)
	muzzle_flash.mesh = mesh
	muzzle_flash.material_override = mat
	muzzle_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_third_person_body() -> void:
	var path := "res://assets/models/characters/UAL1_Standard.glb"
	if not ResourceLoader.exists(path):
		return
	var res := ResourceLoader.load(path) as PackedScene
	if res == null:
		return
	var body := res.instantiate() as Node3D
	if body == null:
		return
	_tp_body = body
	_tp_body.visible = false
	_tp_body.rotation.y = PI

	var suit_mat := StandardMaterial3D.new()
	suit_mat.albedo_color = Color("#344038")
	suit_mat.roughness = 0.72
	suit_mat.metallic = 0.12
	var gear_mat := StandardMaterial3D.new()
	gear_mat.albedo_color = Color("#1b222c")
	gear_mat.roughness = 0.45
	gear_mat.metallic = 0.35

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(_tp_body, meshes)
	var dusk_op_path := "res://assets/models/characters/duskline_operator.glb"
	var has_dusk_op := ResourceLoader.exists(dusk_op_path)
	for m in meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if has_dusk_op:
			m.visible = false
			continue
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			m.set_surface_override_material(s, gear_mat if s > 0 else suit_mat)
	if has_dusk_op:
		var dop_sc := ResourceLoader.load(dusk_op_path) as PackedScene
		if dop_sc != null:
			var dop := dop_sc.instantiate() as Node3D
			dop.name = "DusklineOperatorVisual"
			dop.rotation.y = PI
			var dmat := StandardMaterial3D.new()
			var da := ResourceLoader.load("res://assets/models/characters/duskline_soldier_albedo.webp")
			if da is Texture2D:
				dmat.albedo_texture = da
			var dn := ResourceLoader.load("res://assets/models/characters/duskline_soldier_normal.webp")
			if dn is Texture2D:
				dmat.normal_enabled = true
				dmat.normal_texture = dn
			var do_t := ResourceLoader.load("res://assets/models/characters/duskline_soldier_orm.webp")
			if do_t is Texture2D:
				dmat.ao_enabled = true
				dmat.ao_texture = do_t
				dmat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
				dmat.roughness_texture = do_t
				dmat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				dmat.metallic_texture = do_t
				dmat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			dmat.albedo_color = Color("#9aa694")
			dmat.roughness = 0.86
			dmat.metallic = 0.22
			var dms: Array[MeshInstance3D] = []
			_collect_meshes(dop, dms)
			for dm in dms:
				dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				dm.material_override = dmat
			_tp_body.add_child(dop)
			_tp_dusk_skel = _find_skeleton(dop)

	_tp_anim = _find_anim_player(_tp_body)
	if _tp_anim:
		_tp_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for aname in ["Idle", "Pistol_Idle", "Walk", "Jog_Fwd", "Sprint", "Jump", "Crouch_Idle"]:
			if _tp_anim.has_animation(aname):
				_tp_anim.get_animation(aname).loop_mode = Animation.LOOP_LINEAR
		for aname in ["Death01", "Pistol_Shoot", "Pistol_Reload", "Hit_Chest", "Jump_Start", "Jump_Land"]:
			if _tp_anim.has_animation(aname):
				_tp_anim.get_animation(aname).loop_mode = Animation.LOOP_NONE
		if _tp_anim.has_animation("Pistol_Idle"):
			_tp_anim.play("Pistol_Idle")
			_tp_anim.advance(0.05)

	var sk := _find_skeleton(_tp_body)
	if sk and sk.find_bone("hand_r") >= 0:
		var att := BoneAttachment3D.new()
		att.name = "TpRightHand"
		att.bone_name = "hand_r"
		sk.add_child(att)
		_tp_weapon_mount = Node3D.new()
		_tp_weapon_mount.position = Vector3(0.0, 0.06, 0.02)
		_tp_weapon_mount.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		att.add_child(_tp_weapon_mount)
	if is_instance_valid(sk) and is_instance_valid(_tp_dusk_skel):
		sync_duskline_from_ual(sk, _tp_dusk_skel)
	_tp_name_lbl = Label3D.new()
	_tp_name_lbl.position = Vector3(0.0, 2.08, 0.0)
	_tp_name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tp_name_lbl.font_size = 30
	_tp_name_lbl.outline_size = 8
	_tp_name_lbl.modulate = Color("#38bdf8")
	var my_nick := MarketService.get_display_name() if MarketService.is_logged_in() else "OPERADOR"
	_tp_name_lbl.text = "[NV %d] %s" % [int(GameData.save_data.get("level", 1)), my_nick]
	_tp_body.add_child(_tp_name_lbl)
	add_child(_tp_body)

func _rebuild_tp_weapon() -> void:
	if not is_instance_valid(_tp_weapon_mount):
		return
	for c in _tp_weapon_mount.get_children():
		if c is Node3D:
			(c as Node3D).visible = false
		c.queue_free()
	var len_m := float(GameData.WEAPONS.get(current_weapon, {}).get("length", 0.72))
	var holder := Node3D.new()
	Preview3DService.populate_weapon_node(holder, current_weapon, GameData.get_weapon_skin_id(current_weapon), len_m)
	holder.position = Vector3(0.0, -0.02, -len_m * 0.24)
	_tp_weapon_mount.add_child(holder)

func toggle_third_person() -> void:
	if _is_dead or _tp_body == null:
		return
	third_person = not third_person
	if is_instance_valid(weapon_pivot):
		weapon_pivot.visible = not third_person
	if is_instance_valid(_tp_body):
		_tp_body.visible = third_person
	if not third_person and is_instance_valid(camera):
		camera.position = Vector3.ZERO
	emit_signal("game_message", "CÂMERA: 3ª PESSOA (PERSONAGEM 3D)" if third_person else "CÂMERA: 1ª PESSOA", Color("#38bdf8"))

func _update_third_person_camera_and_anim(dt: float, horiz_speed: float, sprinting: bool) -> void:
	if not third_person or _tp_body == null:
		return
	_tp_body.rotation.y = yaw + PI
	if is_instance_valid(camera):
		var desired := Vector3(0.48, 0.14, 2.35)
		var space := get_world_3d().direct_space_state if get_world_3d() else null
		if space and _ray_query:
			var from_p := head.global_position
			var to_p := head.global_transform * desired
			_ray_query.from = from_p
			_ray_query.to = to_p
			_ray_query.collision_mask = 1
			var hit := space.intersect_ray(_ray_query)
			_ray_query.collision_mask = 1 | 8
			if not hit.is_empty():
				var d := from_p.distance_to(hit["position"] as Vector3)
				desired = desired.normalized() * maxf(0.45, d - 0.18)
		camera.position = camera.position.lerp(desired, clampf(dt * 16.0, 0.0, 1.0))

	if _tp_anim != null:
		var target := "Pistol_Idle_Loop" if _tp_anim.has_animation("Pistol_Idle_Loop") else "Pistol_Idle"
		if _tp_hit_timer > 0.0 and _tp_anim.has_animation("Hit_Chest"):
			target = "Hit_Chest"
		elif not is_on_floor():
			target = "Jump_Loop" if _tp_anim.has_animation("Jump_Loop") else ("Jump" if _tp_anim.has_animation("Jump") else target)
		elif reloading and _tp_anim.has_animation("Pistol_Reload"):
			target = "Pistol_Reload"
		elif _tp_shoot_timer > 0.0 and _tp_anim.has_animation("Pistol_Shoot"):
			target = "Pistol_Shoot"
		elif _crouch_blend > 0.35 or _slide_timer > 0.0:
			if horiz_speed > 0.45 and _tp_anim.has_animation("Crouch_Fwd_Loop"):
				target = "Crouch_Fwd_Loop"
			elif _tp_anim.has_animation("Crouch_Idle_Loop"):
				target = "Crouch_Idle_Loop"
		elif sprinting and horiz_speed > 5.2:
			target = "Sprint_Loop" if _tp_anim.has_animation("Sprint_Loop") else ("Sprint" if _tp_anim.has_animation("Sprint") else target)
		elif horiz_speed > 0.45:
			target = "Jog_Fwd_Loop" if _tp_anim.has_animation("Jog_Fwd_Loop") else ("Jog_Fwd" if _tp_anim.has_animation("Jog_Fwd") else target)
		if _tp_anim.current_animation != target and _tp_anim.has_animation(target):
			_tp_anim.play(target, 0.12)
		_tp_anim.advance(dt)

	if is_instance_valid(_tp_dusk_skel):
		var ual_sk := _find_skeleton(_tp_body)
		if is_instance_valid(ual_sk):
			sync_duskline_from_ual(ual_sk, _tp_dusk_skel)

static func sync_duskline_from_ual(ual_skel: Skeleton3D, dusk_skel: Skeleton3D, tactical_arms: bool = true, move_spd: float = 0.0, anim_t: float = 0.0) -> void:
	if not is_instance_valid(ual_skel) or not is_instance_valid(dusk_skel):
		return
	var rot_pi := Basis(Vector3.UP, PI)
	var bone_map := [
		["pelvis", "pelvis"],
		["spine_01", "spine_01"],
		["spine_02", "spine_02"],
		["spine_03", "spine_03"],
		["neck_01", "neck_01"],
		["Head", "head"],
		["clavicle_l", "clavicle_l"],
		["upperarm_l", "upperarm_l"],
		["lowerarm_l", "lowerarm_l"],
		["hand_l", "hand_l"],
		["clavicle_r", "clavicle_r"],
		["upperarm_r", "upperarm_r"],
		["lowerarm_r", "lowerarm_r"],
		["hand_r", "hand_r"],
		["thigh_l", "thigh_l"],
		["calf_l", "calf_l"],
		["foot_l", "foot_l"],
		["ball_l", "ball_l"],
		["thigh_r", "thigh_r"],
		["calf_r", "calf_r"],
		["foot_r", "foot_r"],
		["ball_r", "ball_r"],
	]
	for pair in bone_map:
		var ui := ual_skel.find_bone(pair[0])
		var di := dusk_skel.find_bone(pair[1])
		if ui < 0 or di < 0:
			continue
		var u_pose_g: Transform3D = ual_skel.get_bone_global_pose(ui)
		var u_rest_g: Transform3D = ual_skel.get_bone_global_rest(ui)
		var d_rest_g: Transform3D = dusk_skel.get_bone_global_rest(di)
		var u_delta_g: Basis = u_pose_g.basis * u_rest_g.basis.inverse()
		var d_delta_g: Basis = rot_pi * u_delta_g * rot_pi
		var d_target_g: Basis = d_delta_g * d_rest_g.basis
		var dp := dusk_skel.get_bone_parent(di)
		var dp_g: Basis = dusk_skel.get_bone_global_pose(dp).basis if dp >= 0 else Basis.IDENTITY
		dusk_skel.set_bone_pose_rotation(di, Quaternion(dp_g.inverse() * d_target_g).normalized())
		if pair[1] == "pelvis":
			var pel_off: Vector3 = rot_pi * (u_pose_g.origin - u_rest_g.origin)
			var dp_rest_g: Basis = dusk_skel.get_bone_global_rest(dp).basis if dp >= 0 else Basis.IDENTITY
			dusk_skel.set_bone_pose_position(di, dusk_skel.get_bone_rest(di).origin + dp_rest_g.inverse() * pel_off)
	if tactical_arms:
		var moving := move_spd > 0.35
		var run_b := clampf((move_spd - 0.35) / 5.2, 0.0, 1.0) if moving else 0.0
		var spr_m := 1.0 if move_spd > 5.0 else 0.0
		var s := sin(anim_t * lerpf(7.8, 11.2, spr_m))
		var arm_sw := s * lerpf(0.08, 0.22, spr_m) * run_b
		var spr_carry := spr_m * 0.24
		_pose_dusk_bone(dusk_skel, "clavicle_r", _q_xyz(0.05, 0.0, -0.06))
		_pose_dusk_bone(dusk_skel, "upperarm_r", _q_xyz(0.56 - arm_sw - spr_carry * 0.35, -0.14 - spr_carry * 0.5, -0.58))
		_pose_dusk_bone(dusk_skel, "lowerarm_r", _q_xyz(0.62, 0.42 + spr_carry * 0.4, 0.0))
		_pose_dusk_bone(dusk_skel, "hand_r", _q_xyz(-0.08, 0.0, 0.0))
		_pose_dusk_bone(dusk_skel, "clavicle_l", _q_xyz(0.05, 0.0, 0.06))
		_pose_dusk_bone(dusk_skel, "upperarm_l", _q_xyz(0.72 + arm_sw - spr_carry * 0.25, 0.28 + spr_carry * 0.4, 0.56))
		_pose_dusk_bone(dusk_skel, "lowerarm_l", _q_xyz(0.58, -0.58 - spr_carry * 0.35, 0.0))
		_pose_dusk_bone(dusk_skel, "hand_l", _q_xyz(-0.06, 0.0, 0.0))
		var sway := sin(anim_t * 3.2) * (0.04 + 0.09 * run_b)
		_pose_dusk_bone(dusk_skel, "antenna_1", _q_xyz(-0.08 * run_b + sway * 0.5, 0.0, sway))
		_pose_dusk_bone(dusk_skel, "cape_1", _q_xyz(0.14 * run_b + absf(sway) * 0.4, 0.0, sway * 0.6))
		_pose_dusk_bone(dusk_skel, "cape_2", _q_xyz(0.18 * run_b + sway * 0.5, 0.0, sway * 0.8))

static func _pose_dusk_bone(sk: Skeleton3D, bname: String, q_char: Quaternion) -> void:
	var idx := sk.find_bone(bname)
	if idx < 0:
		return
	var p_idx := sk.get_bone_parent(idx)
	var p_rest := sk.get_bone_global_rest(p_idx).basis.get_rotation_quaternion() if p_idx >= 0 else Quaternion.IDENTITY
	var b_rest := sk.get_bone_rest(idx).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(idx, (p_rest.inverse() * q_char * p_rest * b_rest).normalized())

static func _q_xyz(rx: float, ry: float, rz: float) -> Quaternion:
	return Quaternion(Vector3.UP, ry) * Quaternion(Vector3.RIGHT, rx) * Quaternion(Vector3.BACK, rz)

static func animate_duskline_skeleton(sk: Skeleton3D, horiz_speed: float, sprinting: bool, on_floor: bool, crouched: bool, downed_st: bool, anim_t: float, shoot_t: float = 0.0) -> void:
	if not is_instance_valid(sk):
		return
	var moving := on_floor and horiz_speed > 0.35 and not downed_st
	var run_blend := clampf((horiz_speed - 0.35) / 5.2, 0.0, 1.0) if moving else 0.0
	var spr_m := 1.0 if (moving and sprinting and horiz_speed > 5.0) else 0.0
	var freq := lerpf(7.8, 11.4, spr_m)
	var phase := anim_t * freq
	var s := sin(phase)
	var c := cos(phase)
	var breath := sin(anim_t * 2.1)
	var kick := clampf(shoot_t * 6.5, 0.0, 1.0)

	# Pelvis root height + hip bob/twist
	var pel_idx := sk.find_bone("pelvis")
	if pel_idx >= 0:
		var pel_rest_p := sk.get_bone_rest(pel_idx).origin
		var p_idx := sk.get_bone_parent(pel_idx)
		var p_rest_b := sk.get_bone_global_rest(p_idx).basis if p_idx >= 0 else Basis.IDENTITY
		var y_off := 0.0
		if downed_st:
			y_off = -0.68
		elif not on_floor:
			y_off = 0.06
		elif crouched:
			y_off = -0.34 + absf(s) * 0.025 * run_blend
		elif moving:
			y_off = (absf(s) * 0.055 - 0.022) * lerpf(0.75, 1.25, spr_m) * run_blend
		else:
			y_off = breath * 0.008
		sk.set_bone_pose_position(pel_idx, pel_rest_p + p_rest_b.inverse() * Vector3(0.0, y_off, 0.0))

	if downed_st:
		_pose_dusk_bone(sk, "pelvis", _q_xyz(1.18, 0.0, 0.0))
		_pose_dusk_bone(sk, "spine_01", _q_xyz(-0.22, 0.0, 0.0))
		_pose_dusk_bone(sk, "spine_02", _q_xyz(-0.18, 0.0, 0.0))
		_pose_dusk_bone(sk, "spine_03", _q_xyz(-0.15, 0.0, 0.0))
		_pose_dusk_bone(sk, "head", _q_xyz(-0.35, sin(anim_t * 1.4) * 0.14, 0.0))
		_pose_dusk_bone(sk, "thigh_l", _q_xyz(0.35, 0.0, 0.12))
		_pose_dusk_bone(sk, "calf_l", _q_xyz(-0.55, 0.0, 0.0))
		_pose_dusk_bone(sk, "thigh_r", _q_xyz(0.22, 0.0, -0.14))
		_pose_dusk_bone(sk, "calf_r", _q_xyz(-0.35, 0.0, 0.0))
		_pose_dusk_bone(sk, "upperarm_l", _q_xyz(0.55, 0.0, 0.55))
		_pose_dusk_bone(sk, "lowerarm_l", _q_xyz(0.45, -0.35, 0.0))
		_pose_dusk_bone(sk, "upperarm_r", _q_xyz(0.55, 0.0, -0.55))
		_pose_dusk_bone(sk, "lowerarm_r", _q_xyz(0.45, 0.35, 0.0))
		return

	# Pelvis & Spine lean + counter-twist
	var pel_yaw := s * (0.09 if spr_m > 0.5 else 0.06) * run_blend
	var torso_lean := -0.26 if crouched else (-lerpf(0.08, 0.24, spr_m) * run_blend - (0.14 if not on_floor else 0.02))
	_pose_dusk_bone(sk, "pelvis", _q_xyz(torso_lean * 0.22, pel_yaw, -s * 0.03 * run_blend))
	_pose_dusk_bone(sk, "spine_01", _q_xyz(torso_lean * 0.36 + breath * 0.014, -pel_yaw * 0.55, 0.0))
	_pose_dusk_bone(sk, "spine_02", _q_xyz(torso_lean * 0.30 + breath * 0.016, -pel_yaw * 0.45, 0.0))
	_pose_dusk_bone(sk, "spine_03", _q_xyz(torso_lean * 0.24 + kick * 0.10, -pel_yaw * 0.35, 0.0))
	_pose_dusk_bone(sk, "neck_01", _q_xyz(-torso_lean * 0.45, 0.0, 0.0))
	_pose_dusk_bone(sk, "head", _q_xyz(-torso_lean * 0.40 - kick * 0.05, sin(anim_t * 0.72) * (0.07 if not moving else 0.02), 0.0))

	# Legs: Jump / Crouch / Walk / Sprint / Idle
	var tl_x := 0.08
	var tr_x := -0.06
	var cl_x := -0.14
	var cr_x := -0.10
	var fl_x := 0.05
	var fr_x := 0.04
	if not on_floor:
		tl_x = 0.58; cl_x = -0.92; fl_x = -0.22
		tr_x = 0.24; cr_x = -0.56; fr_x = -0.14
	elif crouched:
		var c_amp := 0.42 * run_blend
		tl_x = 0.86 + s * c_amp
		tr_x = 0.86 - s * c_amp
		cl_x = -1.26 - maxf(0.0, -c) * 0.28 * run_blend
		cr_x = -1.26 - maxf(0.0, c) * 0.28 * run_blend
		fl_x = 0.32
		fr_x = 0.32
	elif moving:
		var amp := lerpf(0.52, 0.88, spr_m) * run_blend
		tl_x = s * amp + 0.10
		tr_x = -s * amp + 0.10
		cl_x = -(0.16 + maxf(0.0, -c) * lerpf(0.68, 1.08, spr_m) * run_blend + maxf(0.0, -s) * 0.22 * run_blend)
		cr_x = -(0.16 + maxf(0.0, c) * lerpf(0.68, 1.08, spr_m) * run_blend + maxf(0.0, s) * 0.22 * run_blend)
		fl_x = -tl_x * 0.32 + 0.08
		fr_x = -tr_x * 0.32 + 0.08
	_pose_dusk_bone(sk, "thigh_l", _q_xyz(tl_x, 0.0, 0.04))
	_pose_dusk_bone(sk, "calf_l", _q_xyz(cl_x, 0.0, 0.0))
	_pose_dusk_bone(sk, "foot_l", _q_xyz(fl_x, 0.0, 0.0))
	_pose_dusk_bone(sk, "thigh_r", _q_xyz(tr_x, 0.0, -0.04))
	_pose_dusk_bone(sk, "calf_r", _q_xyz(cr_x, 0.0, 0.0))
	_pose_dusk_bone(sk, "foot_r", _q_xyz(fr_x, 0.0, 0.0))

	# Arms: Tactical Rifle-Ready stance (drops A-pose cleanly!) + Sprint arm carry/pump + Recoil
	var arm_sw := s * lerpf(0.10, 0.26, spr_m) * run_blend
	var spr_carry := spr_m * 0.28
	_pose_dusk_bone(sk, "clavicle_r", _q_xyz(0.05, 0.0, -0.06))
	_pose_dusk_bone(sk, "upperarm_r", _q_xyz(0.56 - arm_sw + kick * 0.16 - spr_carry * 0.4, -0.14 - spr_carry * 0.6, -0.58))
	_pose_dusk_bone(sk, "lowerarm_r", _q_xyz(0.62 + kick * 0.14, 0.42 + spr_carry * 0.5, 0.0))
	_pose_dusk_bone(sk, "hand_r", _q_xyz(-0.08, 0.0, 0.0))

	_pose_dusk_bone(sk, "clavicle_l", _q_xyz(0.05, 0.0, 0.06))
	_pose_dusk_bone(sk, "upperarm_l", _q_xyz(0.72 + arm_sw + kick * 0.12 - spr_carry * 0.3, 0.28 + spr_carry * 0.5, 0.56))
	_pose_dusk_bone(sk, "lowerarm_l", _q_xyz(0.58 + kick * 0.10, -0.58 - spr_carry * 0.4, 0.0))
	_pose_dusk_bone(sk, "hand_l", _q_xyz(-0.06, 0.0, 0.0))

	# Secondary spring gear (antenna + cape sway)
	var sway := sin(anim_t * 3.2) * (0.04 + 0.10 * run_blend)
	_pose_dusk_bone(sk, "antenna_1", _q_xyz(-0.08 * run_blend + sway * 0.5, 0.0, sway))
	_pose_dusk_bone(sk, "cape_1", _q_xyz(0.14 * run_blend + absf(sway) * 0.4, 0.0, sway * 0.6))
	_pose_dusk_bone(sk, "cape_2", _q_xyz(0.18 * run_blend + sway * 0.5, 0.0, sway * 0.8))
