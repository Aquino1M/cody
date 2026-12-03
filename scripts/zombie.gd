extends CharacterBody3D

# Single Standard Realistic Humanoid Zombie — Call of Duty: Black Ops II Zombies Architecture
# Explicit Collision Layers:
#   Layer 1 (1):  World
#   Layer 2 (2):  Player
#   Layer 3 (4):  ZombieBody (solid CharacterBody3D capsule r=0.42, h=1.80)
#   Layer 4 (8):  Hitboxes (HeadHitArea + BodyHitArea — raycasts ONLY)
#   Layer 5 (16): Barricade

signal zombie_died(zombie_node: Node, pos: Vector3, is_boss: bool)

enum State {
	POOLED,
	SPAWNING,
	APPROACH_WINDOW,
	TEAR_BOARDS,
	VAULT_WINDOW,
	CHASE,
	ATTACK,
	DEAD,
}

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_ZOMBIE_BODY := 4
const LAYER_HITBOXES := 8
const LAYER_BARRICADE := 16
const CHASE_MASK := LAYER_WORLD | LAYER_PLAYER | LAYER_ZOMBIE_BODY # 7

const ZOMBIE_REALISTIC_SCENE := preload("res://assets/models/zombies/zombie_realistic.glb")
const PALETTE_TINTS: Array[Color] = [
	Color("#d6ded0"),
	Color("#c9d1c7"),
	Color("#d4cfc2"),
	Color("#c2cbd1"),
]

static var _type_mats: Dictionary = {}
static var _eye_mesh: SphereMesh = null
static var _eye_mat_bo2: StandardMaterial3D = null
static var _eye_mat_red: StandardMaterial3D = null

static func clear_static_caches() -> void:
	_type_mats.clear()
	_eye_mesh = null
	_eye_mat_bo2 = null
	_eye_mat_red = null
	_eye_mat_bo2 = null

@onready var body_col: CollisionShape3D = $CollisionShape3D
@onready var model_holder: Node3D = $ModelHolder
@onready var body_area: Area3D = $BodyHitArea
@onready var head_area: Area3D = $HeadHitArea

var state: State = State.POOLED
var zombie_type: String = "normal"
var max_hp: float = 150.0
var hp: float = 150.0
var speed: float = 1.9
var damage: float = 25.0
var is_boss: bool = false
var target_player: Node3D = null
var last_attacker: Node = null
var last_weapon_id: String = ""
var _dead: bool = true
var _pooled: bool = false
var _palette_idx: int = 0
var _type_tint: Color = Color("#d6ded0")
var _anim_style: String = "walk" # "walk" | "jog" | "run" | "sprint"

# Combat & Hit Flinch
var attack_cooldown: float = 0.0
var _attack_phase: String = "" # "windup" | "recovery"
var _attack_timer: float = 0.0
var _death_timer: float = 0.0
var _spawn_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _flinch_vel: Vector3 = Vector3.ZERO
var _flinch_cd: float = 0.0

# Elemental Status DoTs (preserved for skin powers)
var burn_timer: float = 0.0
var burn_tick: float = 0.0
var freeze_timer: float = 0.0
var poison_timer: float = 0.0
var poison_tick: float = 0.0
var _active_status_tint: String = ""

# Navigation, Separation & Anti-Stuck
var _nav_agent: NavigationAgent3D = null
var _nav_update_timer: float = 0.0
var _sep_timer: float = 0.0
var _cached_sep: Vector3 = Vector3.ZERO
var _stuck_timer: float = 0.0
var _stuck_ref_pos: Vector3 = Vector3.ZERO
var _hard_stuck_timer: float = 0.0
var _hard_stuck_pos: Vector3 = Vector3.ZERO
var _sidestep_dir: Vector3 = Vector3.ZERO
var _sidestep_timer: float = 0.0
var _groan_timer: float = 2.0
var _retarget_timer: float = 0.0
var is_last_enraged: bool = false
var _scream_timer: float = 0.0

# Window Entry FSM
var _win_ref: Dictionary = {}
var _win_world: Node = null
var _win_state: String = "" # mirrored for compatibility with zombie_map_base.gd powerup check
var _win_timer: float = 0.0
var _win_total_elapsed: float = 0.0
var _vault_start: Vector3 = Vector3.ZERO
var _vault_end: Vector3 = Vector3.ZERO

# Model & Animations (cached once per pooled instance!)
var _model_loaded: bool = false
var _model_meshes: Array[MeshInstance3D] = []
var _eye_meshes: Array[MeshInstance3D] = []
var anim_player: AnimationPlayer = null
var _walk_anim: String = ""
var _run_anim: String = ""
var _active_move_anim: String = ""
var _offscreen_throttled: bool = false
var _anim_throttle_tick: int = 0

func set_offscreen_throttled(throttled: bool) -> void:
	if _offscreen_throttled == throttled:
		return
	_offscreen_throttled = throttled
	for em in _eye_meshes:
		if is_instance_valid(em):
			em.visible = not throttled
	if anim_player:
		anim_player.active = not throttled
		if not throttled and _active_move_anim != "" and not anim_player.is_playing() and anim_player.has_animation(_active_move_anim):
			anim_player.play(_active_move_anim, 0.1)
var _attack_anim: String = ""
var _death_anim: String = ""

func _ready() -> void:
	body_area.set_meta("zombie", self)
	body_area.set_meta("is_head", false)
	head_area.set_meta("zombie", self)
	head_area.set_meta("is_head", true)
	if _nav_agent == null:
		_nav_agent = NavigationAgent3D.new()
		_nav_agent.path_desired_distance = 0.70
		_nav_agent.target_desired_distance = 1.25
		_nav_agent.path_max_distance = 2.5
		add_child(_nav_agent)
	_ensure_model_loaded()

func is_dead() -> bool:
	return _dead or state == State.DEAD or state == State.POOLED or hp <= 0.0

func is_pooled() -> bool:
	return _pooled or state == State.POOLED

func deactivate_to_pool() -> void:
	_pooled = true
	_dead = true
	state = State.POOLED
	_win_state = ""
	_win_ref = {}
	visible = false
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(body_col):
		body_col.disabled = true
	if is_instance_valid(body_area):
		body_area.collision_layer = 0
	if is_instance_valid(head_area):
		head_area.collision_layer = 0
	velocity = Vector3.ZERO
	burn_timer = 0.0
	freeze_timer = 0.0
	poison_timer = 0.0
	if anim_player:
		anim_player.active = false
	rotation.x = 0.0
	rotation.z = 0.0
	global_position = Vector3(0.0, -40.0, 0.0)
	reset_physics_interpolation()

func setup(_type_id: String, round_num: int, player_ref: Node3D) -> void:
	# Always enforce 1 single realistic humanoid standard zombie (scale Vector3.ONE, ~1.80m)
	zombie_type = "normal"
	is_boss = false
	scale = Vector3.ONE
	rotation.x = 0.0
	rotation.z = 0.0
	target_player = player_ref
	last_attacker = player_ref
	last_weapon_id = ""
	_pooled = false
	_dead = false
	_death_timer = 0.0
	_spawn_timer = 0.25
	attack_cooldown = 0.0
	_attack_phase = ""
	_attack_timer = 0.0
	_hit_flash_timer = 0.0
	_flinch_vel = Vector3.ZERO
	_flinch_cd = 0.0
	burn_timer = 0.0
	freeze_timer = 0.0
	poison_timer = 0.0
	_win_ref = {}
	_win_state = ""
	_stuck_timer = 0.0
	_stuck_ref_pos = global_position
	_hard_stuck_timer = 0.0
	_hard_stuck_pos = global_position
	_win_total_elapsed = 0.0
	_sidestep_timer = 0.0
	_groan_timer = randf_range(1.5, 5.0)

	# Authentic BO2 HP scaling (R1=150, R2=250 ... R9=950, R10+ = 950 * 1.1^(r-9))
	var sdk_mut := ZombieSDK.get_active_mutator()
	max_hp = GameData.get_bo2_zombie_hp(round_num) * float(sdk_mut.get("zombie_hp_mult", 1.0))
	hp = max_hp
	damage = 25.0

	# Authentic BO2 Speed & Animation Progression
	var r := maxi(1, round_num)
	if r <= 2:
		speed = randf_range(1.7, 2.2)
		_anim_style = "walk"
	elif r <= 5:
		if randf() < 0.45:
			speed = randf_range(2.8, 3.5)
			_anim_style = "jog"
		else:
			speed = randf_range(2.4, 2.9)
			_anim_style = "walk"
	elif r <= 9:
		speed = randf_range(3.5, 4.6)
		_anim_style = "run"
	else:
		speed = randf_range(4.6, 5.6)
		_anim_style = "sprint"
	speed *= float(sdk_mut.get("zombie_speed_mult", 1.0))

	# Subtle visual micro-variation (4 palettes, same model & hitbox)
	_palette_idx = randi() % PALETTE_TINTS.size()
	_type_tint = PALETTE_TINTS[_palette_idx]
	_active_status_tint = ""

	_ensure_model_loaded()
	is_last_enraged = false
	_scream_timer = 0.0
	_apply_zombie_tint(_type_tint, Color(0, 0, 0, 0), "base")
	for em in _eye_meshes:
		if is_instance_valid(em):
			em.material_override = _eye_mat_bo2
			em.visible = true

	# Activate solid physical collision (Layer 3) + raycast-only hitboxes (Layer 4)
	visible = true
	set_physics_process(true)
	if is_instance_valid(body_col):
		body_col.disabled = false
	collision_layer = LAYER_ZOMBIE_BODY
	collision_mask = CHASE_MASK
	body_area.collision_layer = LAYER_HITBOXES
	head_area.collision_layer = LAYER_HITBOXES

	_active_move_anim = _run_anim if ((_anim_style == "run" or _anim_style == "sprint") and _run_anim != "") else _walk_anim
	if anim_player and _active_move_anim != "":
		anim_player.active = true
		anim_player.play(_active_move_anim, 0.08)
		var an := anim_player.get_animation(_active_move_anim)
		if an and an.length > 0.1:
			anim_player.seek(randf_range(0.0, an.length * 0.7), true)

	state = State.SPAWNING
	reset_physics_interpolation()

func set_window_entry(win: Dictionary, world_ref: Node) -> void:
	_win_ref = win
	_win_world = world_ref
	_vault_start = win.get("out_pos", global_position)
	_vault_end = win.get("in_pos", global_position)
	state = State.SPAWNING
	reset_physics_interpolation()
	_spawn_timer = 0.20
	_win_state = "approaching"
	_win_timer = 0.45
	_win_total_elapsed = 0.0
	_hard_stuck_timer = 0.0
	_hard_stuck_pos = global_position
	# Temporarily disable window/world conflict while outside alcove; restored immediately on vault completion
	collision_mask = 0

func _ensure_model_loaded() -> void:
	if _model_loaded:
		return
	_model_loaded = true
	for c in model_holder.get_children():
		model_holder.remove_child(c)
		c.queue_free()
	_model_meshes.clear()
	_eye_meshes.clear()
	if ZOMBIE_REALISTIC_SCENE == null:
		return
	var inst: Node3D = ZOMBIE_REALISTIC_SCENE.instantiate() as Node3D
	inst.scale = Vector3.ONE * 0.903 # Normalize 1.993m raw model height to ~1.80m human height
	_collect_meshes(inst, _model_meshes)
	model_holder.add_child(inst)
	model_holder.rotation.y = PI
	model_holder.position.y = 0.0
	_attach_glowing_eyes(inst)
	anim_player = _find_animation_player(inst)
	if anim_player:
		var walk_choices: Array[String] = []
		var walk_fb := ""
		var run_choice := ""
		var death_choices: Array[String] = []
		for anim_name in anim_player.get_animation_list():
			var low := anim_name.to_lower()
			if "walk" in low and "inplace" in low and not ("walk1" in low):
				walk_choices.append(anim_name)
			elif "walk" in low and not ("walk1" in low) and walk_fb == "":
				walk_fb = anim_name
			elif "run" in low and "inplace" in low:
				run_choice = anim_name
			elif "run" in low and run_choice == "":
				run_choice = anim_name
			elif "attack" in low:
				_attack_anim = anim_name
				var atk := anim_player.get_animation(anim_name)
				if atk:
					atk.loop_mode = Animation.LOOP_NONE
			elif "falling" in low or "die" in low or "death" in low:
				death_choices.append(anim_name)
				var dan := anim_player.get_animation(anim_name)
				if dan:
					dan.loop_mode = Animation.LOOP_NONE
		if not walk_choices.is_empty():
			_walk_anim = walk_choices[randi() % walk_choices.size()]
		elif walk_fb != "":
			_walk_anim = walk_fb
		else:
			_walk_anim = run_choice
		_run_anim = run_choice if run_choice != "" else _walk_anim
		if not death_choices.is_empty():
			_death_anim = death_choices[randi() % death_choices.size()]
		for loop_a in [_walk_anim, _run_anim]:
			if loop_a != "":
				var la := anim_player.get_animation(loop_a)
				if la:
					la.loop_mode = Animation.LOOP_LINEAR

func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var m := node as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(m)
	for c in node.get_children():
		_collect_meshes(c, out)

func _find_skeleton_recursive(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var r := _find_skeleton_recursive(c)
		if r != null:
			return r
	return null

func _attach_glowing_eyes(inst: Node3D) -> void:
	if _eye_mesh == null:
		_eye_mesh = SphereMesh.new()
		_eye_mesh.radius = 0.022
		_eye_mesh.height = 0.044
		_eye_mesh.radial_segments = 8
		_eye_mesh.rings = 4
	if _eye_mat_bo2 == null:
		_eye_mat_bo2 = StandardMaterial3D.new()
		_eye_mat_bo2.albedo_color = Color("#ffb300")
		_eye_mat_bo2.emission_enabled = true
		_eye_mat_bo2.emission = Color("#ff8c00")
		_eye_mat_bo2.emission_energy_multiplier = 2.5
		_eye_mat_bo2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var skel := _find_skeleton_recursive(inst)
	var attached := false
	if skel != null:
		var anc_s := 1.0
		var cur_p: Node = skel
		while cur_p != null and cur_p != inst:
			if cur_p is Node3D:
				anc_s *= maxf(0.001, absf((cur_p as Node3D).scale.x))
			cur_p = cur_p.get_parent()
		var inv_s := 1.0 / maxf(0.001, anc_s)
		var eye_bones: Array[String] = []
		for bi in skel.get_bone_count():
			var bname := skel.get_bone_name(bi)
			var low := bname.to_lower()
			if "eye" in low and not ("lid" in low):
				eye_bones.append(bname)
		if eye_bones.size() >= 2:
			for eb_name in eye_bones.slice(0, 2):
				var ba := BoneAttachment3D.new()
				ba.bone_name = eb_name
				skel.add_child(ba)
				var em_mount := Node3D.new()
				em_mount.scale = Vector3.ONE * inv_s
				em_mount.position = Vector3(0.0, 5.1, 0.0)
				ba.add_child(em_mount)
				var em := MeshInstance3D.new()
				em.mesh = _eye_mesh
				em.material_override = _eye_mat_bo2
				em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				em_mount.add_child(em)
				_eye_meshes.append(em)
			attached = true
	if not attached:
		var mount := Node3D.new()
		inst.add_child(mount)
		mount.position = Vector3(0.0, 1.54, 0.13)
		for ex: float in [-0.038, 0.038]:
			var em := MeshInstance3D.new()
			em.mesh = _eye_mesh
			em.material_override = _eye_mat_bo2
			em.position = Vector3(ex, 0.0, 0.0)
			em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mount.add_child(em)
			_eye_meshes.append(em)

func _apply_zombie_tint(tint: Color, emis: Color = Color(0, 0, 0, 0), status_key: String = "") -> void:
	if status_key == _active_status_tint and not _active_status_tint.is_empty():
		return
	_active_status_tint = status_key
	var blended := tint.lerp(Color("#d8e0e6"), 0.52)
	var base_key := "%d|%s|%s" % [_palette_idx, blended.to_html(false), emis.to_html(false) if emis.a > 0.01 else "none"]
	for m in _model_meshes:
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var skey := "%s|%d|%d" % [base_key, m.mesh.get_rid().get_id() if m.mesh.get_rid().is_valid() else 0, s]
			if not _type_mats.has(skey):
				var orig := m.mesh.surface_get_material(s)
				var mat: StandardMaterial3D = orig.duplicate() as StandardMaterial3D if orig is StandardMaterial3D else StandardMaterial3D.new()
				if orig is StandardMaterial3D:
					mat.albedo_color = (orig as StandardMaterial3D).albedo_color.lerp(Color("#d4dce2"), 0.25) * blended
					mat.roughness = clampf(maxf((orig as StandardMaterial3D).roughness, 0.62), 0.58, 0.88)
					mat.metallic = 0.04
				else:
					mat.albedo_color = blended
					mat.roughness = 0.72
					mat.metallic = 0.04
				if emis.a > 0.01:
					mat.emission_enabled = true
					mat.emission = emis
					mat.emission_energy_multiplier = 0.75
				_type_mats[skey] = mat
			m.set_surface_override_material(s, _type_mats[skey])

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var found := _find_animation_player(c)
		if found:
			return found
	return null

func _face_direction(dir: Vector3, dt: float, turn_rate: float = 10.0) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0004:
		return
	var target_yaw := atan2(-flat.x, -flat.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(dt * turn_rate, 0.0, 1.0))

func _physics_process(delta: float) -> void:
	if get_tree().paused or state == State.POOLED:
		return
	var dt := minf(delta, 0.05)

	if state == State.DEAD:
		_death_timer -= dt
		# Lie on the floor during death animation, then smoothly sink underground during final 0.9s before pooling
		if _death_timer < 0.90:
			global_position.y -= dt * 1.25
		if _death_timer <= 0.0:
			if has_meta("is_remote_zombie"):
				queue_free()
			else:
				deactivate_to_pool()
		return

	attack_cooldown = maxf(0.0, attack_cooldown - dt)
	_flinch_cd = maxf(0.0, _flinch_cd - dt)
	_flinch_vel = _flinch_vel.lerp(Vector3.ZERO, clampf(dt * 14.0, 0.0, 1.0))

	# Hit flash & elemental visual feedback
	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= dt
	if _hit_flash_timer > 0.0:
		_apply_zombie_tint(Color.WHITE, Color(1.0, 0.35, 0.2, 1.0), "flash")
	elif burn_timer > 0.0:
		_apply_zombie_tint(Color("#fb923c"), Color(1.0, 0.35, 0.05, 1.0), "burn")
	elif freeze_timer > 0.0:
		_apply_zombie_tint(Color("#7dd3fc"), Color(0.25, 0.65, 1.0, 1.0), "freeze")
	elif poison_timer > 0.0:
		_apply_zombie_tint(Color("#86efac"), Color(0.2, 0.9, 0.2, 1.0), "poison")
	elif _active_status_tint != "base":
		_apply_zombie_tint(_type_tint, Color(0, 0, 0, 0), "base")

	# Elemental DoTs
	if burn_timer > 0.0:
		burn_timer -= dt
		burn_tick -= dt
		if burn_tick <= 0.0:
			burn_tick = 0.5
			var bdmg := maxf(4.0, max_hp * 0.06)
			var killed := apply_damage(bdmg, false, "normal", last_attacker, last_weapon_id)
			if last_attacker and last_attacker.has_method("award_combat_event"):
				last_attacker.award_combat_event(int(round(bdmg)), killed, false, last_weapon_id, global_position + Vector3.UP, true)
			if _dead:
				return
	if poison_timer > 0.0:
		poison_timer -= dt
		poison_tick -= dt
		if poison_tick <= 0.0:
			poison_tick = 0.5
			var pdmg := maxf(3.0, max_hp * 0.05)
			var killed := apply_damage(pdmg, false, "normal", last_attacker, last_weapon_id)
			if last_attacker and last_attacker.has_method("award_combat_event"):
				last_attacker.award_combat_event(int(round(pdmg)), killed, false, last_weapon_id, global_position + Vector3.UP, true)
			if _dead:
				return
	freeze_timer = maxf(0.0, freeze_timer - dt)

	match state:
		State.SPAWNING:
			_spawn_timer -= dt
			if _spawn_timer <= 0.0:
				if not _win_ref.is_empty():
					var app_d := Vector2(global_position.x - _vault_start.x, global_position.z - _vault_start.z).length()
					state = State.APPROACH_WINDOW if app_d > 0.55 else State.TEAR_BOARDS
					_win_state = "approaching" if state == State.APPROACH_WINDOW else "breaking"
					_win_timer = 0.40
				else:
					collision_layer = LAYER_ZOMBIE_BODY
					collision_mask = CHASE_MASK
					state = State.CHASE
		State.APPROACH_WINDOW:
			_win_total_elapsed += dt
			var to_out := Vector3(_vault_start.x - global_position.x, 0.0, _vault_start.z - global_position.z)
			var d_out := to_out.length()
			if d_out <= 0.35 or _win_total_elapsed > 3.5:
				global_position = Vector3(_vault_start.x, global_position.y, _vault_start.z)
				state = State.TEAR_BOARDS
				_win_state = "breaking"
				_win_timer = 0.35
				_win_total_elapsed = 0.0
			else:
				var wdir := to_out / d_out
				_face_direction(wdir, dt, 12.0)
				var app_spd := maxf(speed, 1.85) * (0.45 if freeze_timer > 0.0 else 1.0)
				global_position += wdir * app_spd * dt
				_sync_move_anim(app_spd)
		State.TEAR_BOARDS:
			_win_total_elapsed += dt
			var wpos: Vector3 = _win_ref.get("pos", _vault_end)
			_face_direction(wpos - global_position, dt, 12.0)
			if int(_win_ref.get("boards", 0)) > 0 and _win_total_elapsed < 12.0:
				_win_timer -= dt
				if _win_timer <= 0.0:
					_win_timer = 1.20
					if is_instance_valid(_win_world) and _win_world.has_method("damage_window_board"):
						_win_world.damage_window_board(_win_ref)
					if anim_player and _attack_anim != "":
						anim_player.active = true
						anim_player.speed_scale = 1.05
						anim_player.play(_attack_anim, 0.08)
			else:
				state = State.VAULT_WINDOW
				_win_state = "vaulting"
				_win_timer = 0.0
				_win_total_elapsed = 0.0
				_vault_start = global_position
		State.VAULT_WINDOW:
			_win_timer += dt / 1.05
			var vt := clampf(_win_timer, 0.0, 1.0)
			# Smooth 2-phase climb onto the 0.90m window sill and vault down into the room
			var horiz_t := smoothstep(0.0, 1.0, vt)
			var inward_dir := Vector3(_vault_end.x - _vault_start.x, 0.0, _vault_end.z - _vault_start.z)
			if inward_dir.length_squared() > 0.001:
				inward_dir = inward_dir.normalized()
			var safe_land := _vault_end + inward_dir * 0.45
			var p_lerp := _vault_start.lerp(safe_land, horiz_t)
			var sill_h := 0.96
			var lift := sin(vt * PI) * sill_h
			p_lerp.y = lerpf(_vault_start.y, _vault_end.y, horiz_t) + lift
			global_position = p_lerp
			rotation.x = -sin(vt * PI) * 0.34
			_face_direction(_vault_end - _vault_start, dt, 14.0)
			if anim_player:
				var vault_a := _run_anim if _run_anim != "" else _walk_anim
				if vault_a != "" and (anim_player.current_animation != vault_a or not anim_player.is_playing()):
					anim_player.active = true
					anim_player.speed_scale = 1.35
					anim_player.play(vault_a, 0.08)
			if vt >= 1.0:
				global_position = safe_land
				rotation.x = 0.0
				_win_ref = {}
				_win_state = ""
				# Immediately restore full solid collision with World + Player + ZombieBody
				collision_layer = LAYER_ZOMBIE_BODY
				collision_mask = CHASE_MASK
				if test_move(global_transform, Vector3.ZERO):
					_teleport_unstuck()
				_stuck_ref_pos = global_position
				_stuck_timer = 0.0
				_hard_stuck_pos = global_position
				_hard_stuck_timer = 0.0
				state = State.CHASE
		State.CHASE:
			_process_chase(dt)
		State.ATTACK:
			_process_attack(dt)

func _sync_move_anim(actual_speed: float) -> void:
	if not anim_player:
		return
	var desired := _run_anim if (actual_speed >= 2.45 and _run_anim != "") else (_walk_anim if _walk_anim != "" else _run_anim)
	if desired == "":
		return
	_active_move_anim = desired
	if _offscreen_throttled:
		_anim_throttle_tick += 1
		if (_anim_throttle_tick % 5) != 0:
			anim_player.active = false
			return
		anim_player.active = true
		anim_player.advance(0.08)
		anim_player.active = false
		return
	anim_player.active = true
	# Match animation stride rate directly to ground speed to prevent foot-sliding/dragging
	var ref_spd := 3.15 if _active_move_anim == _run_anim else 1.15
	anim_player.speed_scale = clampf(actual_speed / ref_spd, 0.75, 2.35)
	if anim_player.current_animation != _active_move_anim or not anim_player.is_playing():
		anim_player.play(_active_move_anim, 0.18)

func trigger_last_zombie_enrage() -> void:
	if is_last_enraged or is_dead():
		return
	is_last_enraged = true
	speed = maxf(speed * 1.48, 5.6)
	_anim_style = "sprint"
	if _eye_mat_red == null:
		_eye_mat_red = StandardMaterial3D.new()
		_eye_mat_red.albedo_color = Color("#FF1A1A")
		_eye_mat_red.emission_enabled = true
		_eye_mat_red.emission = Color("#FF0000")
		_eye_mat_red.emission_energy_multiplier = 7.5
		_eye_mat_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for em in _eye_meshes:
		if is_instance_valid(em):
			em.material_override = _eye_mat_red
			em.visible = true
	if _run_anim != "":
		_active_move_anim = _run_anim
		if anim_player:
			anim_player.play(_run_anim, 0.10)
	_scream_timer = randf_range(2.4, 3.6)
	AudioSynth.play_zombie_scream()

func _process_chase(dt: float) -> void:
	if is_last_enraged:
		_scream_timer -= dt
		if _scream_timer <= 0.0:
			_scream_timer = randf_range(2.6, 3.8)
			AudioSynth.play_zombie_scream()
	if not is_on_floor():
		velocity.y -= 20.0 * dt
	# In Co-op on Host, dynamically target the nearest alive player (Host or any Guest)
	if NetService.is_multiplayer_match() and NetService.is_host():
		_retarget_timer -= dt
		if _retarget_timer <= 0.0 or not is_instance_valid(target_player):
			_retarget_timer = 0.45
			var world_n := get_parent().get_parent() if get_parent() != null else null
			if world_n != null and world_n.has_method("get_nearest_alive_player_node"):
				var best_p: Node3D = world_n.get_nearest_alive_player_node(global_position)
				if is_instance_valid(best_p):
					target_player = best_p
	if not is_instance_valid(target_player):
		move_and_slide()
		return

	var to_3d := target_player.global_position - global_position
	var dy := absf(to_3d.y)
	var to_player := Vector3(to_3d.x, 0.0, to_3d.z)
	var dist := to_player.length()
	var base_dir := to_player / maxf(0.001, dist)

	# Enter ATTACK state when within 1.65m
	if dist <= 1.65 and dy < 2.1 and attack_cooldown <= 0.0:
		state = State.ATTACK
		_attack_phase = "windup"
		_attack_timer = 0.25
		AudioSynth.play_3d("zombie_groan", global_position + Vector3.UP, 20.0, 0.18, 250)
		if anim_player and _attack_anim != "":
			anim_player.active = true
			anim_player.speed_scale = 1.15
			anim_player.play(_attack_anim, 0.08)
		return

	# NavigationAgent3D path update staggered across frames on Web for 60 FPS
	if _nav_agent != null and dist > 2.4:
		_nav_update_timer -= dt
		if _nav_update_timer <= 0.0:
			_nav_update_timer = (0.34 + float(abs(get_instance_id()) % 6) * 0.06) if OS.has_feature("web") else 0.20
			_nav_agent.target_position = target_player.global_position
		if _nav_agent.is_target_reachable() and not _nav_agent.is_navigation_finished():
			var npos := _nav_agent.get_next_path_position()
			var to_nav := Vector3(npos.x - global_position.x, 0.0, npos.z - global_position.z)
			if to_nav.length_squared() > 0.04:
				base_dir = to_nav.normalized()

	# Anti-stuck detector (if stuck > 1.5s, re-query nav + lateral sidestep; if stuck > 4.2s, teleport to clear spot)
	_stuck_timer += dt
	if _stuck_timer >= 1.5:
		if global_position.distance_squared_to(_stuck_ref_pos) < 0.09:
			if _nav_agent != null:
				_nav_agent.target_position = target_player.global_position
			_sidestep_dir = base_dir.rotated(Vector3.UP, PI * 0.5 * (1.0 if randf() > 0.5 else -1.0))
			_sidestep_timer = 0.55
		_stuck_ref_pos = global_position
		_stuck_timer = 0.0

	if global_position.distance_squared_to(_hard_stuck_pos) >= 0.20:
		_hard_stuck_pos = global_position
		_hard_stuck_timer = 0.0
	else:
		_hard_stuck_timer += dt
		if _hard_stuck_timer >= 4.2:
			_teleport_unstuck()
			return

	# Crowd separation force (radius < 0.85m -> prevents stacking into a single point)
	_sep_timer -= dt
	if _sep_timer <= 0.0:
		_sep_timer = 0.14
		_cached_sep = Vector3.ZERO
		if get_parent() != null:
			var sep := Vector3.ZERO
			for sib in get_parent().get_children():
				if sib != self and sib is CharacterBody3D and not sib.is_dead():
					var dvec := global_position - (sib as Node3D).global_position
					dvec.y = 0.0
					var d2 := dvec.length_squared()
					if d2 > 0.0001 and d2 < 0.7225: # 0.85^2
						var d_len := sqrt(d2)
						sep += (dvec / d_len) * ((0.85 - d_len) / 0.85)
			_cached_sep = sep.limit_length(1.4) * 1.15

	var steer := base_dir
	if _sidestep_timer > 0.0:
		_sidestep_timer -= dt
		steer = (steer + _sidestep_dir * 0.90).normalized()
	if _cached_sep != Vector3.ZERO:
		steer = (steer + _cached_sep).normalized()

	_groan_timer -= dt
	if _groan_timer <= 0.0 and dist < 24.0:
		_groan_timer = randf_range(3.5, 7.5)
		AudioSynth.play_3d("zombie_groan", global_position + Vector3.UP, 24.0, 0.14, 480)

	var cur_speed := speed * (0.45 if freeze_timer > 0.0 else 1.0)
	velocity.x = steer.x * cur_speed + _flinch_vel.x
	velocity.z = steer.z * cur_speed + _flinch_vel.z
	_face_direction(steer, dt, 9.5)
	move_and_slide()

	var horiz_spd := Vector2(velocity.x, velocity.z).length()
	_sync_move_anim(maxf(horiz_spd, 0.8))

func _process_attack(dt: float) -> void:
	if not is_on_floor():
		velocity.y -= 20.0 * dt
	velocity.x = lerpf(velocity.x, _flinch_vel.x, clampf(dt * 10.0, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, _flinch_vel.z, clampf(dt * 10.0, 0.0, 1.0))
	if is_instance_valid(target_player):
		_face_direction(target_player.global_position - global_position, dt, 12.0)
	move_and_slide()

	_attack_timer -= dt
	if _attack_phase == "windup" and _attack_timer <= 0.0:
		# Hit frame: re-check distance so skilled players can backstep/dodge like BO2!
		if is_instance_valid(target_player):
			var d := Vector2(target_player.global_position.x - global_position.x, target_player.global_position.z - global_position.z).length()
			var dy := absf(target_player.global_position.y - global_position.y)
			if d <= 1.95 and dy < 2.2:
				if target_player.has_method("take_player_damage"):
					target_player.take_player_damage(damage, global_position)
				elif target_player.has_meta("remote_username") and NetService.is_multiplayer_match() and NetService.is_host():
					NetService.send_ws({
						"op": "player_dmg",
						"user": MarketService.get_username(),
						"target": str(target_player.get_meta("remote_username")),
						"dmg": damage,
						"from": [snappedf(global_position.x, 0.02), snappedf(global_position.y, 0.02), snappedf(global_position.z, 0.02)],
					})
		_attack_phase = "recovery"
		_attack_timer = 0.45
	elif _attack_phase == "recovery" and _attack_timer <= 0.0:
		attack_cooldown = 0.45
		_attack_phase = ""
		state = State.CHASE

func _teleport_unstuck() -> void:
	var candidates: Array[Vector3] = []
	var world_node: Node = _win_world if is_instance_valid(_win_world) else (get_parent().get_parent() if get_parent() != null else null)
	var ppos: Vector3 = target_player.global_position if is_instance_valid(target_player) else global_position
	if world_node != null and "windows" in world_node:
		for w_raw in world_node.get("windows"):
			if typeof(w_raw) == TYPE_DICTIONARY:
				var w: Dictionary = w_raw
				var ip: Vector3 = w.get("in_pos", Vector3.ZERO)
				var op: Vector3 = w.get("out_pos", ip)
				var idir := Vector3(ip.x - op.x, 0.0, ip.z - op.z)
				if idir.length_squared() > 0.001:
					ip += idir.normalized() * 0.65
				var d := ip.distance_to(ppos)
				if d >= 5.0 and d <= 26.0:
					candidates.append(ip)
	var nav_map := get_world_3d().navigation_map if get_world_3d() != null else RID()
	for ai in 8:
		var ang := (float(ai) / 8.0) * TAU + randf_range(-0.2, 0.2)
		var dist := randf_range(8.5, 13.5)
		var raw_pt := ppos + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		if nav_map.is_valid():
			raw_pt = NavigationServer3D.map_get_closest_point(nav_map, raw_pt)
		candidates.append(raw_pt)
	candidates.shuffle()
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	var chosen := global_position
	var found := false
	for cand in candidates:
		if cand.distance_squared_to(global_position) < 2.25:
			continue
		var check_pos := cand
		if space != null:
			var ray_q := PhysicsRayQueryParameters3D.create(cand + Vector3(0.0, 2.5, 0.0), cand + Vector3(0.0, -3.5, 0.0), LAYER_WORLD)
			var hit := space.intersect_ray(ray_q)
			if hit.is_empty():
				continue
			check_pos = hit["position"] + Vector3(0.0, 0.05, 0.0)
		var xf := Transform3D(Basis.IDENTITY, check_pos)
		if not test_move(xf, Vector3.ZERO):
			chosen = check_pos
			found = true
			break
	if found:
		global_position = chosen
		velocity = Vector3.ZERO
		rotation.x = 0.0
		_win_ref = {}
		_win_state = ""
		collision_layer = LAYER_ZOMBIE_BODY
		collision_mask = CHASE_MASK
		state = State.CHASE
		reset_physics_interpolation()
		if _nav_agent != null and is_instance_valid(target_player):
			_nav_agent.target_position = target_player.global_position
	_hard_stuck_pos = global_position
	_hard_stuck_timer = 0.0
	_stuck_ref_pos = global_position
	_stuck_timer = 0.0

func apply_damage(amount: float, is_headshot: bool, effect: String = "normal", attacker: Node = null, weapon_id: String = "") -> bool:
	if is_dead():
		return false
	if attacker != null:
		last_attacker = attacker
	if weapon_id != "":
		last_weapon_id = weapon_id
	hp -= amount
	_hit_flash_timer = 0.075

	# Controlled Hit Flinch with 0.40s cooldown (never perma-freezes under SMG/LMG fire)
	if _flinch_cd <= 0.0 and is_instance_valid(target_player) and state in [State.CHASE, State.ATTACK]:
		_flinch_cd = 0.40
		var kb := global_position - target_player.global_position
		kb.y = 0.0
		if kb.length_squared() > 0.001:
			var heavy := weapon_id in ["shotgun", "spas12", "autoShotgun", "tacticalShotgun", "awp", "barrett50", "dragunov", "deagle", "revolver"]
			_flinch_vel = kb.normalized() * (2.8 if (heavy or is_headshot) else 1.8)
	if is_headshot:
		attack_cooldown = maxf(attack_cooldown, 0.25)

	if effect == "fire" or effect == "burn_boom":
		burn_timer = 3.5
	elif effect == "freeze":
		freeze_timer = 3.0
	elif effect == "poison":
		poison_timer = 4.5
	elif effect == "electric" or effect == "black_hole":
		_chain_lightning(amount * (0.50 if effect == "black_hole" else 0.40))

	if hp <= 0.0:
		_dead = true
		state = State.DEAD
		# Immediately disable physical capsule & hitboxes so corpses NEVER block corridors!
		if is_instance_valid(body_col):
			body_col.disabled = true
		collision_layer = 0
		collision_mask = 0
		body_area.collision_layer = 0
		head_area.collision_layer = 0
		velocity = Vector3.ZERO
		for em in _eye_meshes:
			if is_instance_valid(em):
				em.visible = false
		if effect == "burn_boom" and get_parent() != null:
			for sibling in get_parent().get_children():
				if sibling != self and is_instance_valid(sibling) and not sibling.is_dead() and sibling.has_method("apply_damage"):
					if sibling.global_position.distance_to(global_position) < 4.2:
						var sub_killed: bool = sibling.apply_damage(55.0, false, "fire", last_attacker, last_weapon_id)
						if last_attacker and last_attacker.has_method("award_combat_event"):
							last_attacker.award_combat_event(55, sub_killed, false, last_weapon_id, sibling.global_position + Vector3.UP, true)
		AudioSynth.play_zombie_hurt()
		AudioSynth.play_body_fall(global_position)
		emit_signal("zombie_died", self, global_position, false)
		_apply_zombie_tint(_type_tint, Color(0, 0, 0, 0), "base")
		if anim_player and _death_anim != "":
			anim_player.active = true
			anim_player.speed_scale = 1.15
			anim_player.play(_death_anim, 0.08)
		_death_timer = 3.2
		if has_meta("is_remote_zombie"):
			set_physics_process(true)
		return true
	return false

func tick_remote_visuals(dt: float, tpos: Vector3, tyaw: float, net_st: int) -> void:
	if _dead or state == State.DEAD:
		return
	var prev_pos := global_position
	global_position = global_position.lerp(tpos, clampf(dt * 16.0, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, tyaw, clampf(dt * 16.0, 0.0, 1.0))
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - dt)
		if _hit_flash_timer > 0.0:
			_apply_zombie_tint(Color.WHITE, Color(1.0, 0.35, 0.2, 1.0), "flash")
		elif _active_status_tint != "base":
			_apply_zombie_tint(_type_tint, Color(0, 0, 0, 0), "base")
	if net_st == 1:
		if anim_player and _attack_anim != "" and (anim_player.current_animation != _attack_anim or not anim_player.is_playing()):
			anim_player.active = true
			anim_player.speed_scale = 1.15
			anim_player.play(_attack_anim, 0.08)
	else:
		var moved_spd := Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z).length() / maxf(0.001, dt)
		_sync_move_anim(maxf(moved_spd, 1.0))

func trigger_remote_death() -> void:
	if _dead or state == State.DEAD:
		return
	_dead = true
	hp = 0.0
	state = State.DEAD
	if is_instance_valid(body_col):
		body_col.disabled = true
	collision_layer = 0
	collision_mask = 0
	body_area.collision_layer = 0
	head_area.collision_layer = 0
	velocity = Vector3.ZERO
	for em in _eye_meshes:
		if is_instance_valid(em):
			em.visible = false
	_apply_zombie_tint(_type_tint, Color(0, 0, 0, 0), "base")
	AudioSynth.play_zombie_hurt()
	AudioSynth.play_body_fall(global_position)
	if anim_player and _death_anim != "":
		anim_player.active = true
		anim_player.speed_scale = 1.15
		anim_player.play(_death_anim, 0.08)
	_death_timer = 3.2
	set_physics_process(true)

func _chain_lightning(chain_dmg: float) -> void:
	if get_parent() == null:
		return
	var hits := 0
	for sibling in get_parent().get_children():
		if sibling != self and is_instance_valid(sibling) and not sibling.is_dead() and sibling.has_method("apply_damage"):
			if sibling.global_position.distance_to(global_position) < 5.5:
				var c_killed: bool = sibling.apply_damage(chain_dmg, false, "normal", last_attacker, last_weapon_id)
				if last_attacker and last_attacker.has_method("award_combat_event"):
					last_attacker.award_combat_event(int(round(chain_dmg)), c_killed, false, last_weapon_id, sibling.global_position + Vector3.UP, true)
				hits += 1
				if hits >= 2:
					break
