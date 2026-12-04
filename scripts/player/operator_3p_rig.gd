class_name Operator3PRig
extends Node3D

## AAA 3rd-Person Tactical Operator Rig:
## - Shared PBR tactical materials + squad color patch + dark reflective visor
## - Dual-layer AnimationTree (8-way BlendSpace2D locomotion + UpperBody BoneMask OneShots)
## - Calibrated BoneAttachment3D on dusk_skel hand_r + 2-Bone IK / tactical two-hand grip
## - Muzzle flash 3D & CoD-style compact distance-fading Nametag

const UAL1_PATH := "res://assets/models/characters/UAL1_Standard.glb"
const DUSK_OP_PATH := "res://assets/models/characters/duskline_operator.glb"
const TEX_ALBEDO := "res://assets/models/characters/duskline_soldier_albedo.webp"
const TEX_NORMAL := "res://assets/models/characters/duskline_soldier_normal.webp"
const TEX_ORM := "res://assets/models/characters/duskline_soldier_orm.webp"

const SQUAD_COLORS := [
	Color("#38BDF8"), # P1 Blue
	Color("#FB923C"), # P2 Orange
	Color("#4ADE80"), # P3 Green
	Color("#C084FC"), # P4 Purple
]

static var _cached_ual_scene: PackedScene = null
static var _cached_dusk_scene: PackedScene = null
static var _cached_op_mat: StandardMaterial3D = null
static var _cached_visor_mat: StandardMaterial3D = null

var ual_root: Node3D = null
var dusk_root: Node3D = null
var ual_skel: Skeleton3D = null
var dusk_skel: Skeleton3D = null
var anim_player: AnimationPlayer = null
var anim_tree: AnimationTree = null
var weapon_socket: Node3D = null
var muzzle_node: Node3D = null
var _muzzle_mesh: MeshInstance3D = null
var _muzzle_timer: float = 0.0

var _wep_sig: String = ""
var _wep_type: String = "rifle"
var _wep_len: float = 0.72
var _reload_blend: float = 0.0
var _fire_kick: float = 0.0
var _smoothed_vel: Vector3 = Vector3.ZERO
var _smoothed_pitch: float = 0.0
var _anim_time: float = 0.0
var _squad_idx: int = 0

var nametag_lbl: Label3D = null
var hp_bar_lbl: Label3D = null
var revive_lbl: Label3D = null

func setup(squad_index: int = 0, visual_layer: int = 1, show_nametag: bool = true) -> void:
	_squad_idx = clampi(squad_index, 0, SQUAD_COLORS.size() - 1)
	_ensure_shared_assets()

	if _cached_ual_scene != null:
		ual_root = _cached_ual_scene.instantiate() as Node3D
		ual_root.name = "UAL1Driver"
		ual_root.rotation.y = PI
		add_child(ual_root)
		ual_skel = _find_skeleton(ual_root)
		_hide_meshes_recursive(ual_root)
		anim_player = ual_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim_player != null:
			_configure_animations(anim_player)
			_build_animation_tree()

	if _cached_dusk_scene != null:
		dusk_root = _cached_dusk_scene.instantiate() as Node3D
		dusk_root.name = "PlayerModel3P"
		dusk_root.rotation.y = PI
		add_child(dusk_root)
		dusk_skel = _find_skeleton(dusk_root)
		_apply_tactical_materials(dusk_root, visual_layer)
		_attach_tactical_gear(visual_layer)

	var attach_skel := dusk_skel if is_instance_valid(dusk_skel) else ual_skel
	if is_instance_valid(attach_skel) and attach_skel.find_bone("hand_r") >= 0:
		var att := BoneAttachment3D.new()
		att.name = "RightHandAttachment3P"
		att.bone_name = "hand_r"
		attach_skel.add_child(att)
		weapon_socket = Node3D.new()
		weapon_socket.name = "WeaponSocket3P"
		att.add_child(weapon_socket)

	if show_nametag:
		_build_nametag(visual_layer)

	set_weapon("pistol", "standard", visual_layer)
	update_pose(0.016, Vector3.ZERO, 0.0, 0)

static func _ensure_shared_assets() -> void:
	if _cached_ual_scene == null and ResourceLoader.exists(UAL1_PATH):
		_cached_ual_scene = ResourceLoader.load(UAL1_PATH) as PackedScene
	if _cached_dusk_scene == null and ResourceLoader.exists(DUSK_OP_PATH):
		_cached_dusk_scene = ResourceLoader.load(DUSK_OP_PATH) as PackedScene
	if _cached_op_mat == null:
		var m := StandardMaterial3D.new()
		var da := ResourceLoader.load(TEX_ALBEDO)
		if da is Texture2D:
			m.albedo_texture = da
		var dn := ResourceLoader.load(TEX_NORMAL)
		if dn is Texture2D:
			m.normal_enabled = true
			m.normal_texture = dn
			m.normal_scale = 1.15
		var do_t := ResourceLoader.load(TEX_ORM)
		if do_t is Texture2D:
			m.ao_enabled = true
			m.ao_texture = do_t
			m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.ao_light_affect = 0.85
			m.roughness_texture = do_t
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		# Deep olive-charcoal tint prevents washed-out clay look under bright lights
		m.albedo_color = Color("#4B5546")
		m.roughness = 0.88
		m.metallic = 0.0
		_cached_op_mat = m
	if _cached_visor_mat == null:
		var vm := StandardMaterial3D.new()
		vm.albedo_color = Color("#0C1622")
		vm.roughness = 0.22
		vm.metallic = 0.48
		_cached_visor_mat = vm

func _configure_animations(ap: AnimationPlayer) -> void:
	for aname in ["Idle", "Walk", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd", "Jump", "Pistol_Idle"]:
		if ap.has_animation(aname):
			ap.get_animation(aname).loop_mode = Animation.LOOP_LINEAR
	for once_name in ["Pistol_Shoot", "Pistol_Reload", "Punch_Jab", "Hit_Chest", "Death01"]:
		if ap.has_animation(once_name):
			ap.get_animation(once_name).loop_mode = Animation.LOOP_NONE

func _build_animation_tree() -> void:
	if not is_instance_valid(anim_player):
		return
	anim_tree = AnimationTree.new()
	anim_tree.name = "OperatorAnimTree"
	ual_root.add_child(anim_tree)
	anim_tree.root_node = NodePath("..")
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)
	anim_tree.callback_mode_process = AnimationTree.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

	var root_bt := AnimationNodeBlendTree.new()

	# 8-way Locomotion BlendSpace2D (X = strafe, Y = forward/back)
	var bs := AnimationNodeBlendSpace2D.new()
	bs.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED
	var idle_n := AnimationNodeAnimation.new()
	idle_n.animation = &"Idle"
	bs.add_blend_point(idle_n, Vector2(0.0, 0.0), -1, &"idle")
	if anim_player.has_animation("Jog_Fwd"):
		var jog_n := AnimationNodeAnimation.new()
		jog_n.animation = &"Jog_Fwd"
		bs.add_blend_point(jog_n, Vector2(0.0, 1.0), -1, &"jog_fwd")
	if anim_player.has_animation("Walk"):
		var walk_pts := [Vector2(0.0, -1.0), Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(-0.7, 0.7), Vector2(0.7, 0.7)]
		for wi in walk_pts.size():
			var wn := AnimationNodeAnimation.new()
			wn.animation = &"Walk"
			bs.add_blend_point(wn, walk_pts[wi], -1, StringName("walk_%d" % wi))
	root_bt.add_node(&"Locomotion", bs, Vector2(-420, 0))

	var ts := AnimationNodeTimeScale.new()
	root_bt.add_node(&"LocoSpeed", ts, Vector2(-220, 0))
	root_bt.connect_node(&"LocoSpeed", 0, &"Locomotion")

	# Sprint / Crouch / Air / Death blend selector via Transition node
	var trans := AnimationNodeTransition.new()
	trans.xfade_time = 0.14
	trans.input_count = 5
	trans.set_input_name(0, "loco")
	trans.set_input_name(1, "sprint")
	trans.set_input_name(2, "crouch")
	trans.set_input_name(3, "air")
	trans.set_input_name(4, "dead")
	root_bt.add_node(&"BaseState", trans, Vector2(-20, 0))
	root_bt.connect_node(&"BaseState", 0, &"LocoSpeed")

	var sp_n := AnimationNodeAnimation.new()
	sp_n.animation = &"Sprint" if anim_player.has_animation("Sprint") else &"Jog_Fwd"
	root_bt.add_node(&"SprintAnim", sp_n, Vector2(-220, 140))
	root_bt.connect_node(&"BaseState", 1, &"SprintAnim")

	var cr_n := AnimationNodeAnimation.new()
	cr_n.animation = &"Crouch_Fwd" if anim_player.has_animation("Crouch_Fwd") else &"Crouch_Idle"
	root_bt.add_node(&"CrouchAnim", cr_n, Vector2(-220, 260))
	root_bt.connect_node(&"BaseState", 2, &"CrouchAnim")

	var air_n := AnimationNodeAnimation.new()
	air_n.animation = &"Jump" if anim_player.has_animation("Jump") else &"Idle"
	root_bt.add_node(&"AirAnim", air_n, Vector2(-220, 380))
	root_bt.connect_node(&"BaseState", 3, &"AirAnim")

	var dead_n := AnimationNodeAnimation.new()
	dead_n.animation = &"Death01" if anim_player.has_animation("Death01") else &"Idle"
	root_bt.add_node(&"DeadAnim", dead_n, Vector2(-220, 500))
	root_bt.connect_node(&"BaseState", 4, &"DeadAnim")

	# Upper Body OneShot for Reload / HitReact / Melee with Bone Mask from spine_01 up
	var oneshot := AnimationNodeOneShot.new()
	oneshot.fadein_time = 0.08
	oneshot.fadeout_time = 0.16
	oneshot.filter_enabled = true
	if is_instance_valid(ual_skel):
		var mask_bones := ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]
		for bname in mask_bones:
			if ual_skel.find_bone(bname) >= 0:
				oneshot.set_filter_path(NodePath("Armature/Skeleton3D:" + bname), true)
	root_bt.add_node(&"UpperOneShot", oneshot, Vector2(220, 0))
	root_bt.connect_node(&"UpperOneShot", 0, &"BaseState")

	var act_trans := AnimationNodeTransition.new()
	act_trans.input_count = 3
	act_trans.set_input_name(0, "reload")
	act_trans.set_input_name(1, "melee")
	act_trans.set_input_name(2, "hit")
	root_bt.add_node(&"ActionSel", act_trans, Vector2(20, 240))
	var rel_n := AnimationNodeAnimation.new()
	rel_n.animation = &"Pistol_Reload" if anim_player.has_animation("Pistol_Reload") else &"Idle"
	var mel_n := AnimationNodeAnimation.new()
	mel_n.animation = &"Punch_Jab" if anim_player.has_animation("Punch_Jab") else &"Idle"
	var hit_n := AnimationNodeAnimation.new()
	hit_n.animation = &"Hit_Chest" if anim_player.has_animation("Hit_Chest") else &"Idle"
	root_bt.add_node(&"RelAnim", rel_n, Vector2(-180, 580))
	root_bt.add_node(&"MelAnim", mel_n, Vector2(-180, 680))
	root_bt.add_node(&"HitAnim", hit_n, Vector2(-180, 780))
	root_bt.connect_node(&"ActionSel", 0, &"RelAnim")
	root_bt.connect_node(&"ActionSel", 1, &"MelAnim")
	root_bt.connect_node(&"ActionSel", 2, &"HitAnim")
	root_bt.connect_node(&"UpperOneShot", 1, &"ActionSel")

	root_bt.connect_node(&"output", 0, &"UpperOneShot")
	anim_tree.tree_root = root_bt
	anim_tree.active = DisplayServer.get_name() != "headless"

func _apply_tactical_materials(root: Node, visual_layer: int) -> void:
	for ch in root.find_children("*", "MeshInstance3D", true, false):
		var mi := ch as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = visual_layer
		mi.material_override = _cached_op_mat

func _attach_tactical_gear(visual_layer: int) -> void:
	if not is_instance_valid(dusk_skel):
		return
	var sq_col: Color = SQUAD_COLORS[_squad_idx]
	var sq_mat := StandardMaterial3D.new()
	sq_mat.albedo_color = sq_col
	sq_mat.emission_enabled = true
	sq_mat.emission = sq_col
	sq_mat.emission_energy_multiplier = 1.65
	sq_mat.roughness = 0.35

	# Dark reflective tactical goggles/visor on head
	if dusk_skel.find_bone("head") >= 0:
		var hat := BoneAttachment3D.new()
		hat.bone_name = "head"
		dusk_skel.add_child(hat)
		var vm := MeshInstance3D.new()
		var vb := BoxMesh.new()
		vb.size = Vector3(0.14, 0.042, 0.055)
		vm.mesh = vb
		vm.position = Vector3(0.0, 0.06, -0.095)
		vm.material_override = _cached_visor_mat
		vm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vm.layers = visual_layer
		hat.add_child(vm)

	# Squad color shoulder patch + back chem-strip on spine_03
	if dusk_skel.find_bone("spine_03") >= 0:
		var sat := BoneAttachment3D.new()
		sat.bone_name = "spine_03"
		dusk_skel.add_child(sat)
		var strip := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.11, 0.022, 0.024)
		strip.mesh = sb
		strip.position = Vector3(0.0, 0.09, 0.145)
		strip.material_override = sq_mat
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.layers = visual_layer
		sat.add_child(strip)

func _build_nametag(visual_layer: int) -> void:
	var sq_col: Color = SQUAD_COLORS[_squad_idx]
	nametag_lbl = Label3D.new()
	nametag_lbl.position = Vector3(0.0, 2.02, 0.0)
	nametag_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nametag_lbl.no_depth_test = false
	nametag_lbl.font_size = 24
	nametag_lbl.outline_size = 6
	nametag_lbl.pixel_size = 0.0042
	nametag_lbl.modulate = sq_col.lightened(0.25)
	nametag_lbl.layers = visual_layer
	add_child(nametag_lbl)

	hp_bar_lbl = Label3D.new()
	hp_bar_lbl.position = Vector3(0.0, 1.88, 0.0)
	hp_bar_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp_bar_lbl.font_size = 16
	hp_bar_lbl.outline_size = 4
	hp_bar_lbl.pixel_size = 0.0038
	hp_bar_lbl.modulate = Color("#4ADE80")
	hp_bar_lbl.layers = visual_layer
	hp_bar_lbl.visible = false
	add_child(hp_bar_lbl)

	revive_lbl = Label3D.new()
	revive_lbl.position = Vector3(0.0, 2.38, 0.0)
	revive_lbl.text = "+"
	revive_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	revive_lbl.no_depth_test = true
	revive_lbl.font_size = 76
	revive_lbl.outline_size = 12
	revive_lbl.modulate = Color("#EF4444")
	revive_lbl.layers = visual_layer
	revive_lbl.visible = false
	add_child(revive_lbl)

func set_weapon(wep_id: String, skin_id: String, visual_layer: int = 1) -> void:
	var sig := "%s|%s|%d" % [wep_id, skin_id, visual_layer]
	if sig == _wep_sig or not is_instance_valid(weapon_socket):
		return
	_wep_sig = sig
	var cfg: Dictionary = GameData.WEAPONS.get(wep_id, GameData.WEAPONS.get("rifle", {}))
	_wep_type = str(cfg.get("type", "rifle"))
	_wep_len = float(cfg.get("length", 0.72))

	for c in weapon_socket.get_children():
		c.queue_free()

	# Calibrated right-hand grip transform so pistol grip sits inside closed palm and barrel aims forward (-Z)
	if _wep_type == "pistol":
		weapon_socket.position = Vector3(-0.015, 0.048, 0.018)
		weapon_socket.rotation_degrees = Vector3(88.0, 4.0, -4.0)
	else:
		weapon_socket.position = Vector3(-0.018, 0.052, 0.022)
		weapon_socket.rotation_degrees = Vector3(88.0, 12.0, -6.0)

	var holder := Node3D.new()
	Preview3DService.populate_weapon_node(holder, wep_id, skin_id, _wep_len)
	holder.position = Vector3(0.0, -0.015, -_wep_len * 0.16 if _wep_type == "pistol" else -_wep_len * 0.24)
	for m in holder.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).layers = visual_layer
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	weapon_socket.add_child(holder)

	muzzle_node = Node3D.new()
	muzzle_node.position = Vector3(0.0, 0.04, -_wep_len * 0.56)
	holder.add_child(muzzle_node)

	_muzzle_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.075
	sm.height = 0.15
	_muzzle_mesh.mesh = sm
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.albedo_color = Color("#FDBA74")
	mmat.emission_enabled = true
	mmat.emission = Color("#FB923C")
	mmat.emission_energy_multiplier = 3.5
	_muzzle_mesh.material_override = mmat
	_muzzle_mesh.layers = visual_layer
	_muzzle_mesh.visible = false
	muzzle_node.add_child(_muzzle_mesh)

func trigger_fire() -> void:
	_fire_kick = 1.0
	if is_instance_valid(_muzzle_mesh):
		_muzzle_mesh.visible = true
		_muzzle_mesh.scale = Vector3.ONE * randf_range(0.85, 1.35)
		_muzzle_timer = 0.055

func trigger_action(kind: String) -> void:
	if not is_instance_valid(anim_tree):
		return
	var idx := 0 if kind == "reload" else (1 if kind == "melee" else 2)
	anim_tree.set(&"parameters/ActionSel/transition_request", "reload" if idx == 0 else ("melee" if idx == 1 else "hit"))
	anim_tree.set(&"parameters/UpperOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if kind == "reload":
		_reload_blend = 0.95

func update_pose(dt: float, world_vel: Vector3, aim_pitch: float, state_flags: int) -> void:
	_anim_time += dt
	if _muzzle_timer > 0.0:
		_muzzle_timer -= dt
		if _muzzle_timer <= 0.0 and is_instance_valid(_muzzle_mesh):
			_muzzle_mesh.visible = false
	_fire_kick = maxf(0.0, _fire_kick - dt * 7.5)
	_reload_blend = maxf(0.0, _reload_blend - dt)

	_smoothed_vel = _smoothed_vel.lerp(world_vel, clampf(dt * 12.0, 0.0, 1.0))
	_smoothed_pitch = lerpf(_smoothed_pitch, clampf(aim_pitch, -1.25, 1.25), clampf(dt * 14.0, 0.0, 1.0))

	var sprinting := (state_flags & 1) != 0
	var crouched := (state_flags & 2) != 0
	var aiming := (state_flags & 4) != 0
	var on_floor := (state_flags & 8) != 0
	var downed := (state_flags & 16) != 0
	var dead := (state_flags & 32) != 0

	var horiz_vel := Vector3(_smoothed_vel.x, 0.0, _smoothed_vel.z)
	var spd := maxf(horiz_vel.length(), Vector2(world_vel.x, world_vel.z).length() * 0.5)
	var basis_ref := global_transform.basis if is_inside_tree() else transform.basis
	var local_v := basis_ref.inverse() * horiz_vel
	var norm_xy := Vector2(clampf(local_v.x / 4.5, -1.0, 1.0), clampf(-local_v.z / 4.5, -1.0, 1.0))

	if is_instance_valid(anim_tree) and anim_tree.active:
		anim_tree.set(&"parameters/Locomotion/blend_position", norm_xy)
		anim_tree.set(&"parameters/LocoSpeed/scale", clampf(spd / 4.4, 0.78, 1.42) if spd > 0.35 else 1.0)
		var st_name := "loco"
		if dead or downed:
			st_name = "dead"
		elif not on_floor:
			st_name = "air"
		elif crouched:
			st_name = "crouch"
		elif sprinting and spd > 5.0:
			st_name = "sprint"
		anim_tree.set(&"parameters/BaseState/transition_request", st_name)
		anim_tree.advance(dt)
	elif is_instance_valid(anim_player):
		var fb := "Idle"
		if (dead or downed) and anim_player.has_animation("Death01"):
			fb = "Death01"
		elif not on_floor and anim_player.has_animation("Jump"):
			fb = "Jump"
		elif crouched and anim_player.has_animation("Crouch_Fwd" if spd > 0.4 else "Crouch_Idle"):
			fb = "Crouch_Fwd" if spd > 0.4 else "Crouch_Idle"
		elif sprinting and (spd > 5.0 or Vector2(world_vel.x, world_vel.z).length() > 5.0) and anim_player.has_animation("Sprint"):
			fb = "Sprint"
		elif spd > 0.4 and anim_player.has_animation("Jog_Fwd"):
			fb = "Jog_Fwd"
		if anim_player.current_animation != fb and anim_player.has_animation(fb):
			anim_player.play(fb, 0.12)
		anim_player.advance(dt)

	if is_instance_valid(ual_skel) and is_instance_valid(dusk_skel):
		var use_tac_arms := not dead and not downed and _reload_blend <= 0.05
		Preview3DService.FPS_SCRIPT.sync_duskline_from_ual(ual_skel, dusk_skel, use_tac_arms, spd, _anim_time, _smoothed_pitch, _wep_type, aiming, _fire_kick)

func update_nametag(display_name: String, lvl: int, hp: int, max_hp: int, downed: bool, cam_dist: float) -> void:
	if not is_instance_valid(nametag_lbl):
		return
	var fade := clampf(1.0 - maxf(0.0, cam_dist - 16.0) / 18.0, 0.25, 1.0)
	nametag_lbl.modulate.a = fade
	var sq_col: Color = SQUAD_COLORS[_squad_idx]
	if downed:
		var pulse := int(Time.get_ticks_msec() / 250) % 2 == 0
		nametag_lbl.text = "REVIVER %s [E]" % display_name
		nametag_lbl.modulate = Color("#EF4444") if pulse else Color("#FACC15")
		if is_instance_valid(hp_bar_lbl):
			hp_bar_lbl.visible = false
		if is_instance_valid(revive_lbl):
			revive_lbl.visible = true
			revive_lbl.modulate = Color("#EF4444") if pulse else Color("#FFFFFF")
	else:
		nametag_lbl.text = "▪ NV %d  %s" % [lvl, display_name]
		nametag_lbl.modulate = Color(sq_col.r, sq_col.g, sq_col.b, fade)
		if is_instance_valid(revive_lbl):
			revive_lbl.visible = false
		if is_instance_valid(hp_bar_lbl):
			var frac := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
			hp_bar_lbl.visible = frac < 0.99 or cam_dist < 10.0
			if hp_bar_lbl.visible:
				var filled := clampi(int(round(frac * 8.0)), 0, 8)
				hp_bar_lbl.text = "█".repeat(filled) + "░".repeat(8 - filled)
				var hcol := Color("#4ADE80") if frac > 0.6 else (Color("#FACC15") if frac > 0.3 else Color("#EF4444"))
				hp_bar_lbl.modulate = Color(hcol.r, hcol.g, hcol.b, fade)

static func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var sk := _find_skeleton(c)
		if sk != null:
			return sk
	return null

static func _hide_meshes_recursive(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).visible = false
	for c in n.get_children():
		_hide_meshes_recursive(c)
