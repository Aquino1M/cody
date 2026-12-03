extends SceneTree

var _main_ref: Node = null
var _save_existed: bool = false
var _save_backup: PackedByteArray = PackedByteArray()
var _mkt_existed: bool = false
var _mkt_backup: PackedByteArray = PackedByteArray()
var _orig_token: String = ""
var _orig_user: Dictionary = {}

func _initialize() -> void:
	print("=== GODOT 4 VERIFICATION START ===")
	create_timer(30.0).timeout.connect(func():
		push_error("Verification timed out after 30s")
		_restore_user_files()
		quit(1)
	)
	call_deferred("_run_checks")

func _backup_user_files() -> void:
	var save_abs := ProjectSettings.globalize_path("user://voxel_zombie_bo2_save.json")
	if FileAccess.file_exists(save_abs):
		_save_existed = true
		_save_backup = FileAccess.get_file_as_bytes(save_abs)
	var mkt_abs := ProjectSettings.globalize_path("user://market_shared_db.json")
	if FileAccess.file_exists(mkt_abs):
		_mkt_existed = true
		_mkt_backup = FileAccess.get_file_as_bytes(mkt_abs)
	var mkt = root.get_node_or_null("MarketService")
	if mkt != null:
		_orig_token = str(mkt.auth_token)
		_orig_user = mkt.current_user.duplicate(true)

func _restore_user_files() -> void:
	var save_abs := ProjectSettings.globalize_path("user://voxel_zombie_bo2_save.json")
	if _save_existed:
		var fw := FileAccess.open(save_abs, FileAccess.WRITE)
		if fw != null:
			fw.store_buffer(_save_backup)
			fw.close()
	elif FileAccess.file_exists(save_abs):
		DirAccess.remove_absolute(save_abs)
	var mkt_abs := ProjectSettings.globalize_path("user://market_shared_db.json")
	if _mkt_existed:
		var mw := FileAccess.open(mkt_abs, FileAccess.WRITE)
		if mw != null:
			mw.store_buffer(_mkt_backup)
			mw.close()
	elif FileAccess.file_exists(mkt_abs):
		DirAccess.remove_absolute(mkt_abs)
	var gd = root.get_node_or_null("GameData")
	if gd != null:
		gd.load_save()
	var mkt = root.get_node_or_null("MarketService")
	if mkt != null:
		mkt.auth_token = _orig_token
		mkt.current_user = _orig_user.duplicate(true)

func _finish(code: int) -> void:
	if is_instance_valid(_main_ref):
		if _main_ref.get_parent() != null:
			_main_ref.get_parent().remove_child(_main_ref)
		_main_ref.queue_free()
		_main_ref = null
	_restore_user_files()
	await process_frame
	quit(code)

func _spawn_test_zombie(w: Node, z_type: String) -> CharacterBody3D:
	w._spawn_zombie(z_type)
	var cnt: int = w.zombies_root.get_child_count()
	return w.zombies_root.get_child(cnt - 1) as CharacterBody3D

func _fail(msg: String) -> void:
	push_error(msg)
	await _finish(1)

func _run_checks() -> void:
	_backup_user_files()

	var main_scene := load("res://scenes/main.tscn") as PackedScene
	if main_scene == null:
		await _fail("main.tscn failed to load")
		return
	var main := main_scene.instantiate()
	_main_ref = main
	root.add_child(main)

	await process_frame
	if not main.get_node("%MenuRoot").visible:
		await _fail("MenuRoot should be visible at boot")
		return

	var gd = root.get_node("GameData")
	var mkt = root.get_node("MarketService")
	var prog = root.get_node("ProgressionService")

	# Validate all registered maps in GameData.MAPS adhere to map_system rules
	if gd.MAPS.size() < 2:
		await _fail("Expected at least 2 maps in GameData.MAPS")
		return
	for map_id in gd.MAPS.keys():
		var md: Dictionary = gd.MAPS[map_id]
		var req_keys := ["id", "name", "subtitle", "scene", "spawn_pos", "spawn_yaw", "wall_buys", "doors", "perks", "mystery_box_pos", "pap_pos", "armory_pos", "zombie_spawns"]
		for rk in req_keys:
			if not md.has(rk):
				await _fail("Map '%s' missing required key '%s'" % [map_id, rk])
				return
		var is_open_cfg: bool = bool(md.get("open_map", false)) or map_id == "metro"
		if is_open_cfg:
			if not (md["doors"] as Array).is_empty() or (md["wall_buys"] as Array).size() < 3:
				await _fail("Open map '%s' failed doors=[] or wall_buys>=3 rule" % map_id)
		elif (md["wall_buys"] as Array).size() < 3 or (md["doors"] as Array).size() < 2:
			await _fail("Map '%s' failed wall_buys>=3 or doors>=2 rule" % map_id)
			return
		var zsp: Dictionary = md["zombie_spawns"]
		if not zsp.has("start") or (zsp["start"] as Array).is_empty():
			await _fail("Map '%s' missing 'start' zombie spawns" % map_id)
			return
		for door_cfg in md["doors"]:
			var dzone := str(door_cfg.get("zone", ""))
			if dzone.is_empty() or not zsp.has(dzone) or (zsp[dzone] as Array).is_empty():
				await _fail("Map '%s' missing zombie spawns for zone '%s'" % [map_id, dzone])
				return
		var perks_dict: Dictionary = md["perks"]
		for req_perk in ["juggernog", "speedCola", "doubleTap", "staminUp"]:
			if not perks_dict.has(req_perk):
				await _fail("Map '%s' missing perk '%s'" % [map_id, req_perk])
				return

	# Verify Settings Modal (Cancel, Apply, Reset, Volume/InvertY)
	main._on_settings_pressed()
	await process_frame
	if not main.settings_overlay.visible:
		await _fail("SettingsOverlay failed to open")
		return
	var orig_vol := float(gd.save_data.get("master_volume", 0.85))
	main.volume_slider.value = 35.0
	main.invert_y_check.button_pressed = true
	main._on_cancel_settings_pressed()
	await process_frame
	if main.settings_overlay.visible or bool(gd.save_data.get("invert_y", false)) != false:
		await _fail("Cancel settings must discard unsaved Invert Y changes")
		return
	main._on_settings_pressed()
	main.volume_slider.value = 50.0
	main.invert_y_check.button_pressed = true
	main._on_close_settings_pressed()
	if absf(float(gd.save_data.get("master_volume", 0.0)) - 0.5) > 0.02 or not bool(gd.save_data.get("invert_y", false)):
		await _fail("Apply settings failed to persist master_volume/invert_y")
		return
	main._on_settings_pressed()
	main._on_reset_settings_pressed()
	main._on_close_settings_pressed()
	if absf(float(gd.save_data.get("master_volume", 0.0)) - 0.85) > 0.02 or bool(gd.save_data.get("invert_y", true)):
		await _fail("Reset settings failed to restore defaults")
		return
	gd.save_data["master_volume"] = orig_vol
	gd.set_equipped_loadout("pistol", "standard", false)

	# Start match on Der Riese
	main._on_play_pressed()
	for i in 6:
		await process_frame

	var world = main.active_world
	var player = world.get_node("FPSPlayer")
	var hud = main.active_hud
	if world == null or player == null or hud == null:
		await _fail("World, Player, and HUD must instantiate")
		return
	if gd.match_points != 500 or player.current_weapon != "pistol":
		await _fail("Must start with $500 and 1911 Pistol")
		return
	if gd.WEAPONS.size() < 29 or gd.WEAPON_SKINS.size() < 20:
		await _fail("Expected >= 29 weapons and >= 20 skins")
		return

	# Verify all 4 required maps are registered in GameData.MAPS
	for req_map in ["hospital", "escola", "tacos", "metro"]:
		if not gd.MAPS.has(req_map):
			await _fail("Missing required map in GameData.MAPS: " + req_map)
			return
	if gd.MAPS.size() != 4:
		await _fail("Expected exactly 4 maps in GameData.MAPS, got %d" % gd.MAPS.size())
		return

	# Pause -> Controls/Settings modal transitions + ESC close handling
	main._open_pause()
	await process_frame
	if not main.pause_overlay.visible:
		await _fail("Pause overlay failed to open")
		return
	main._on_controls_pressed()
	await process_frame
	if main.pause_overlay.visible or not main.controls_overlay.visible:
		await _fail("Opening Controls from Pause must hide PauseOverlay")
		return
	main._on_close_controls_pressed()
	await process_frame
	if main.controls_overlay.visible or not main.pause_overlay.visible:
		await _fail("Closing Controls must restore PauseOverlay in match")
		return
	main._on_resume_pressed()
	await process_frame
	if main.pause_overlay.visible:
		await _fail("Resume failed to hide PauseOverlay")
		return

	# Shoot Hospital West Lobby Wall -> verify 3D Bullet Hole Decal + Bouncing Debris + Shell Casing
	player.global_position = Vector3(-12.5, 0.2, 17.5)
	player.yaw = PI * 0.5
	player.pitch = 0.0
	player._physics_process(0.016)
	player.try_shoot()
	await process_frame
	if player._decals.is_empty() or player._debris_list.size() < 2:
		await _fail("Wall impact decal or bouncing debris missing")
		return

	# Verify 4-stage Reload starts
	player.start_reload()
	if not player.reloading:
		await _fail("Reload did not start")
		return

	# Verify no skeletons remain & realistic COD-style zombie animations work across all classes
	if ResourceLoader.exists("res://assets/models/zombies/skeleton-mobile.glb") or ResourceLoader.exists("res://assets/models/zombies/skeleton-zombie-mobile.glb"):
		await _fail("Old skeleton GLBs must be removed")
		return
	for ztid in gd.ZOMBIES.keys():
		if gd.ZOMBIES[ztid].has("skeleton"):
			await _fail("GameData.ZOMBIES still has skeleton flag on: " + str(ztid))
			return
	var std_z: CharacterBody3D = _spawn_test_zombie(world, "normal")
	if std_z.anim_player == null or std_z._walk_anim == "" or not ("run" in std_z._run_anim.to_lower()) or std_z._attack_anim == "" or std_z._death_anim == "":
		await _fail("Realistic zombie missing expected Walk/Run/Attack/Death animations: walk=%s run=%s atk=%s death=%s" % [std_z._walk_anim, std_z._run_anim, std_z._attack_anim, std_z._death_anim])
		return
	std_z.apply_damage(99999.0, true, "normal", player, "pistol")
	if not std_z.is_dead() or std_z.collision_layer != 0 or std_z.body_area.collision_layer != 0 or std_z.anim_player.current_animation != std_z._death_anim:
		await _fail("Realistic zombie death animation / immediate death state failed")
		return
	for _df in 90:
		if std_z.is_pooled():
			break
		std_z._physics_process(0.05)
	if not std_z.is_pooled():
		await _fail("Dead zombie corpse failed to recycle to 24-zombie Object Pool after death animation")
		return
	await process_frame

	# Verify shooting zombie awards +10 hit points
	var pts_before: int = gd.match_points
	var spawned_z = _spawn_test_zombie(world, "normal")
	spawned_z.global_position = Vector3(0.0, 0.0, 6.0)
	player.global_position = Vector3(0.0, 0.0, 12.0)
	player.reloading = false
	player.yaw = 0.0
	player.pitch = -0.04
	player.fire_cooldown = 0.0
	await physics_frame
	await physics_frame
	player._physics_process(0.016)
	player.try_shoot()
	await process_frame
	if gd.match_points < pts_before + 10:
		await _fail("Shot on zombie did not award +10 points! before=%d after=%d" % [pts_before, gd.match_points])
		return

	# Verify Insta-Kill + Double Points combat multipliers
	world.active_powerups["insta_kill"] = 10.0
	world.active_powerups["double_points"] = 10.0
	var boss_z: CharacterBody3D = _spawn_test_zombie(world, "bossTank")
	boss_z.global_position = Vector3(0.0, 0.0, 6.5)
	spawned_z.global_position = Vector3(25.0, 0.0, 25.0)
	var dp_pts_before: int = gd.match_points
	player.global_position = Vector3(0.0, 0.0, 12.0)
	player.yaw = 0.0
	player.pitch = -0.04
	player.fire_cooldown = 0.0
	await physics_frame
	await physics_frame
	player._physics_process(0.016)
	player.try_shoot()
	await process_frame
	if is_instance_valid(boss_z) and not boss_z._dead:
		await _fail("Insta-Kill failed to 1-shot bossTank zombie")
		return
	if gd.match_points - dp_pts_before < 120:
		await _fail("Double Points failed on Insta-Kill: delta=%d" % (gd.match_points - dp_pts_before))
		return
	world.active_powerups["insta_kill"] = 0.0

	# Verify Double Points on Nuke powerup (+800 base instead of +400)
	var nuke_pts_before: int = gd.match_points
	world._activate_powerup("nuke")
	if gd.match_points - nuke_pts_before < 800:
		await _fail("Double Points did not double Nuke reward: delta=%d" % (gd.match_points - nuke_pts_before))
		return

	# Verify 3D Power-Up Drop Pack (max_ammo, insta_kill, double_points, nuke)
	for pw in world.world_powerups:
		if is_instance_valid(pw.get("node")):
			(pw["node"] as Node).queue_free()
	world.world_powerups.clear()
	for pid in ["max_ammo", "insta_kill", "double_points", "nuke"]:
		world._spawn_powerup(Vector3(0.0, 0.9, 6.0), pid)
	if world.world_powerups.size() != 4:
		await _fail("Expected 4 spawned 3D powerup drops, got: " + str(world.world_powerups.size()))
		return
	for pw in world.world_powerups:
		var pn: Node3D = pw["node"]
		if pn.get_child_count() < 2:
			await _fail("Powerup drop missing 3D visual or Label3D: " + str(pw["id"]))
			return

	# Verify BO2 Single-Standard-Zombie (scale=1.0, solid Layer 3 collision, BO2 Round Formula & 24-Pool)
	if gd.get_zombies_for_round(1, 1) != 6 or gd.get_zombies_for_round(20, 1) != 60 or gd.get_zombies_for_round(30, 1) != 105:
		await _fail("BO2 Solo round formula mismatch")
		return
	if int(gd.get_bo2_zombie_hp(1)) != 150 or int(gd.get_bo2_zombie_hp(9)) != 950:
		await _fail("BO2 zombie HP formula mismatch")
		return
	var bo2_z: CharacterBody3D = _spawn_test_zombie(world, "normal")
	if bo2_z == null or bo2_z.scale != Vector3.ONE or bo2_z.collision_layer != 4 or player.collision_mask != 21:
		await _fail("BO2 standard zombie scale or solid collision layers invalid")
		return
	bo2_z.deactivate_to_pool()
	world.active_powerups["double_points"] = 0.0
	await process_frame

	# Verify AWP Bullet Penetration hits 2 lined-up zombies in 1 shot
	player.give_or_equip_weapon("awp")
	var pz1: CharacterBody3D = _spawn_test_zombie(world, "normal")
	var pz2: CharacterBody3D = _spawn_test_zombie(world, "normal")
	pz1.global_position = Vector3(0.0, 0.0, 7.0)
	pz2.global_position = Vector3(0.0, 0.0, 4.5)
	player.global_position = Vector3(0.0, 0.0, 12.0)
	player.yaw = 0.0
	player.pitch = -0.015
	player.fire_cooldown = 0.0
	await physics_frame
	await physics_frame
	player._physics_process(0.016)
	player.try_shoot()
	await process_frame
	if (is_instance_valid(pz1) and not pz1._dead) or (is_instance_valid(pz2) and not pz2._dead):
		await _fail("AWP bullet penetration failed to hit both lined-up zombies")
		return

	# Verify Jump
	player.global_position = Vector3(0.0, 0.02, 12.0)
	player.velocity = Vector3(0.0, player.JUMP_SPEED, 0.0)
	for i in 10:
		await physics_frame
	if player.global_position.y <= 0.4:
		await _fail("Jump did not lift player: Y=" + str(player.global_position.y))
		return

	# Verify Grenade throw + Explosion utility points
	var g_before: int = int(player.consumables["grenades"])
	player._use_cooldown = 0.0
	player.throw_grenade()
	await process_frame
	if int(player.consumables["grenades"]) != g_before - 1 or world.pickups_root.get_child_count() == 0:
		await _fail("Grenade throw failed to consume grenade or spawn projectile")
		return
	var gz: CharacterBody3D = _spawn_test_zombie(world, "normal")
	gz.global_position = Vector3(4.0, 0.0, 12.0)
	var exp_before: int = gd.match_points
	world.trigger_explosion(Vector3(4.0, 0.2, 12.0), 4.0, 1500.0, player)
	await process_frame
	if (is_instance_valid(gz) and not gz._dead) or gd.match_points <= exp_before:
		await _fail("Explosion failed to kill zombie or award points")
		return

	# Stress test rapid fire & shotgun burst + verify corpse cannot double-count pellets
	player.give_or_equip_weapon("ak47")
	player.yaw = PI * 0.5
	player.pitch = 0.0
	for burst_i in 10:
		player.fire_cooldown = 0.0
		player.try_shoot()
	player.give_or_equip_weapon("shotgun")
	var sg_z: CharacterBody3D = _spawn_test_zombie(world, "normal")
	sg_z.global_position = Vector3(0.0, 0.0, 9.0)
	sg_z.hp = 5.0
	player.global_position = Vector3(0.0, 0.0, 12.0)
	player.yaw = 0.0
	player.pitch = -0.04
	player.fire_cooldown = 0.0
	await physics_frame
	await physics_frame
	player._kill_streak = 0
	player._headshot_streak = 0
	var sg_pts_before: int = gd.match_points
	player.try_shoot()
	await process_frame
	# Single lethal hit + kill reward (10+100=110), never 8x ghost hits on same corpse
	if gd.match_points - sg_pts_before > 130:
		await _fail("Shotgun awarded duplicate ghost hits on dead zombie: delta=%d" % (gd.match_points - sg_pts_before))
		return
	if player._decals.is_empty() or player._decals.size() > player.DECAL_POOL_SIZE:
		await _fail("Decal pool bounds invalid after burst: " + str(player._decals.size()))
		return

	# Verify Door, Perk, WallBuy + Full-Ammo Refusal (Hospital) + Mathematical Geometry Sanity
	if not world._geometry_validation_errors.is_empty():
		await _fail("Hospital geometry sanity errors: " + str(world._geometry_validation_errors))
		return
	gd.match_points = 10000
	var h_west_door: Vector3 = gd.MAPS["hospital"]["doors"][0]["pos"]
	player.global_position = Vector3(h_west_door.x + 1.5, 0.2, h_west_door.z)
	world.try_interact(player)
	if not bool(world.unlocked_zones.get("west", false)):
		await _fail("West door did not unlock")
		return

	var h_jug: Vector3 = gd.MAPS["hospital"]["perks"]["juggernog"]["pos"]
	player.global_position = Vector3(h_jug.x, 0.2, h_jug.z)
	world.try_interact(player)
	if not bool(player.active_perks.get("juggernog", false)) or player.max_hp != 250.0:
		await _fail("Juggernog perk failed")
		return

	var h_rifle: Vector3 = gd.MAPS["hospital"]["wall_buys"][2]["pos"]
	player.global_position = Vector3(h_rifle.x, 0.2, h_rifle.z)
	world.try_interact(player)
	if not player.loadout.has("rifle"):
		await _fail("Wall-buy M4A1 failed")
		return
	var pts_full_ammo: int = gd.match_points
	world.try_interact(player)
	if gd.match_points != pts_full_ammo:
		await _fail("Wall-buy charged player even with full ammo")
		return

	# Verify strict 2-weapon COD Zombies loadout, Mouse Wheel swap & active-slot replacement
	if absf(gd.WEAPON_ROT_Y["deagle"] - PI) > 0.01 or absf(gd.WEAPON_ROT_Y["ump"] - PI) > 0.01 or absf(gd.WEAPON_ROT_Y["pistol"] - PI) > 0.01:
		await _fail("Expected WEAPON_ROT_Y = PI for pistol, ump and deagle")
		return
	if player.loadout.size() != 2 or player.current_weapon != "rifle":
		await _fail("Expected 2-weapon loadout ['pistol','rifle'] with rifle equipped, got: " + str(player.loadout))
		return
	player._swap_cooldown = 0.0
	var prev_mm := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var ev_wheel := InputEventMouseButton.new()
	ev_wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	ev_wheel.pressed = true
	player._unhandled_input(ev_wheel)
	if player.current_weapon != "pistol":
		Input.mouse_mode = prev_mm
		await _fail("Mouse wheel up did not swap back to pistol, current=" + player.current_weapon)
		return
	var ev_q := InputEventKey.new()
	ev_q.keycode = KEY_X
	ev_q.pressed = true
	player._unhandled_input(ev_q)
	if player.current_weapon != "rifle":
		Input.mouse_mode = prev_mm
		await _fail("X swap key failed to return to rifle, current=" + player.current_weapon)
		return
	var ev_1 := InputEventKey.new()
	ev_1.keycode = KEY_1
	ev_1.pressed = true
	player._unhandled_input(ev_1)
	if player.current_weapon != "pistol":
		Input.mouse_mode = prev_mm
		await _fail("KEY_1 failed to select slot 0 without double-swapping, current=" + player.current_weapon)
		return
	Input.mouse_mode = prev_mm
	player.give_or_equip_weapon("ak47")
	if player.loadout.size() != 2 or player.current_weapon != "ak47" or player.loadout.has("pistol") or not player.loadout.has("rifle"):
		await _fail("Active-slot replacement failed (expected ak47 replacing held pistol): " + str(player.loadout))
		return

	# Verify Mystery Box wall-buy exclusion, animated roulette & [E] claim
	var box_pool: Array[String] = world._get_mystery_box_pool(player)
	if box_pool.has("pistol"):
		await _fail("Mystery Box pool must exclude starter pistol")
		return
	for wb_cfg in gd.MAPS["hospital"]["wall_buys"]:
		if box_pool.has(str(wb_cfg["weapon"])):
			await _fail("Mystery Box pool must exclude wall-buy weapon: " + str(wb_cfg["weapon"]))
			return
	if box_pool.size() < 12:
		await _fail("Unexpectedly small Hospital Mystery Box exclusive pool: " + str(box_pool.size()))
		return
	gd.match_points = 10000
	player.global_position = world.mystery_box_node.global_position + Vector3(0.0, 0.2, 2.0)
	world.try_interact(player)
	if gd.match_points != 10000 - gd.BOX_COST or world._box_state != "spinning" or world._box_won_wid != "" or player.current_weapon != "ak47":
		await _fail("Mystery Box spin start failed: state=%s pts=%d" % [world._box_state, gd.match_points])
		return
	for _s in 30:
		world._update_mystery_box(0.1)
	if world._box_state != "ready" or world._box_won_wid == "" or not world._box_weapon_pivot.visible:
		await _fail("Mystery Box roulette failed to stop in ready state")
		return
	var box_won: String = world._box_won_wid
	if box_won == "pistol" or not box_pool.has(box_won):
		await _fail("Mystery Box rolled invalid or non-exclusive weapon: " + box_won)
		return
	world.try_interact(player) # Player presses [E] to claim and replace held ak47
	if player.current_weapon != box_won or player.loadout.size() != 2 or player.loadout.has("ak47") or world._box_state != "idle" or world._box_weapon_pivot.visible:
		await _fail("Mystery Box [E] claim / active-slot replace failed: loadout=%s cur=%s state=%s" % [str(player.loadout), player.current_weapon, world._box_state])
		return

	main._on_open_armory_requested() if main.has_method("_on_open_armory_requested") else main._open_match_armory()
	await process_frame
	if not main.shop_overlay.visible:
		await _fail("Match Armory overlay did not open")
		return
	main._on_close_shop_pressed()

	# Verify COD Black Ops 2 Barricade Windows: 4 boards, zombie breaks board, player repairs plank-by-plank for +10 pts
	if world.windows.is_empty():
		await _fail("Expected barricade windows at zombie spawns")
		return
	var test_win: Dictionary = world.windows[0]
	if int(test_win.get("boards", 0)) != 4:
		await _fail("Window must start with 4 wooden boards")
		return
	world.damage_window_board(test_win)
	if int(test_win.get("boards", 0)) != 3:
		await _fail("damage_window_board failed to break 1 board")
		return
	gd.match_points = 500
	player.global_position = (test_win["pos"] as Vector3) + Vector3(0.0, 0.2, 0.0)
	world.try_interact(player)
	if int(test_win.get("boards", 0)) != 4 or gd.match_points != 510:
		await _fail("Window repair failed (expected 4/4 boards and +10 pts), boards=%d pts=%d" % [int(test_win.get("boards", 0)), gd.match_points])
		return

	# Verify Round Damage Falloff without Pack-a-Punch & Gradual HP Regeneration
	var prev_round: int = int(gd.match_round)
	gd.match_round = 1
	var dmg_r1: float = float(player.get_weapon_stats("rifle")["damage"])
	gd.match_round = 6
	var dmg_r6: float = float(player.get_weapon_stats("rifle")["damage"])
	if dmg_r6 >= dmg_r1 * 0.7:
		await _fail("Non-PaP weapon damage did not drop on higher round: r1=%.1f r6=%.1f" % [dmg_r1, dmg_r6])
		return
	player.pack_a_punched["rifle"] = true
	var dmg_pap_r6: float = float(player.get_weapon_stats("rifle")["damage"])
	if dmg_pap_r6 <= dmg_r1 * 2.0:
		await _fail("Pack-a-Punch weapon must bypass round falloff and deal >= 2x damage: %.1f" % dmg_pap_r6)
		return
	player.pack_a_punched.erase("rifle")
	gd.match_round = prev_round
	player._damage_grace = 0.0
	player.take_player_damage(40.0)
	var hp_after_hit: float = player.hp
	player._hp_regen_delay = 0.0
	for _hr in 10:
		player._physics_process(0.1)
	if player.hp <= hp_after_hit + 5.0:
		await _fail("Player HP did not gradually regenerate after regen delay: before=%.1f after=%.1f" % [hp_after_hit, player.hp])
		return

	# Verify UAL1 Humanoid Character, [V] 3rd-person toggle & clean Death state reset
	if player._tp_body == null or player._tp_anim == null or not player._tp_anim.has_animation("Sprint") or not player._tp_anim.has_animation("Death01"):
		await _fail("UAL1_Standard.glb human character or animations missing on player")
		return
	player.global_position.y = 0.0
	player.velocity = Vector3.ZERO
	player._tp_shoot_timer = 0.0
	for _pf in 4:
		player._physics_process(0.05)
	player.toggle_third_person()
	if not player.third_person or player.weapon_pivot.visible or not player._tp_body.visible:
		await _fail("Toggle 3rd-person [V] failed to switch visibility")
		return
	player._update_third_person_camera_and_anim(0.05, 6.2, true)
	if player._tp_anim.current_animation != "Sprint":
		await _fail("3rd-person character did not play Sprint, got: " + str(player._tp_anim.current_animation))
		return
	player.toggle_third_person()
	if player.third_person or not player.weapon_pivot.visible or player._tp_body.visible:
		await _fail("Toggle back to 1st-person failed")
		return

	# Verify AAA NavigationMesh, Spatial SFX3D bus, Melee knife, and Co-op Downed / 50% Revive
	if world._nav_region == null or world._nav_region.navigation_mesh == null:
		await _fail("NavigationRegion3D / NavigationMesh missing on world")
		return
	var audio_synth = root.get_node_or_null("AudioSynth")
	if AudioServer.get_bus_index("SFX3D") < 0 or audio_synth == null or not audio_synth.has_method("play_3d"):
		await _fail("SFX3D spatial audio bus or AudioSynth.play_3d missing")
		return
	if not player.has_method("try_melee"):
		await _fail("FPSPlayer.try_melee missing")
		return
	player.try_melee()
	var asynth = root.get_node("AudioSynth")
	if player._melee_anim_t <= 0.0 or not asynth._sfx_cache.has("melee_hit") or player._left_thumb_bones.is_empty():
		await _fail("Enhanced coronhada melee anim, melee_hit SFX, or left thumb curl rig missing")
		return
	if hud._revive_bar == null or absf(hud._revive_bar.max_value - 5.0) > 0.01:
		await _fail("HUD 5s revive progress bar missing or misconfigured")
		return
	if not world.has_method("has_alive_teammate") or not world.has_method("_on_net_revive"):
		await _fail("Co-op teammate / revive sync methods missing on ZombieMapBase")
		return
	player.downed = true
	player.hp = 0.0
	player.revive_from_downed()
	if player.downed or absf(player.hp - player.max_hp * 0.50) > 0.1:
		await _fail("revive_from_downed did not restore exact 50% HP: hp=%.2f max=%.2f downed=%s" % [player.hp, player.max_hp, str(player.downed)])
		return
	player.hp = player.max_hp

	# Verify 30 AAA Upgrades (Inspect, Trauma Shake, Muzzle Light, Pooled Damage Numbers, Directional Damage, HUD Stamina/Compass/Scoreboard/Banner/Killfeed, Box Sky Beam)
	player.start_inspect()
	if not player.inspecting:
		await _fail("Weapon inspect [I] did not activate")
		return
	player.fire_cooldown = 0.0
	player.try_shoot()
	if player.inspecting or player._spray_heat <= 0.0:
		await _fail("Firing must cancel inspect and accumulate spray heat")
		return
	if player._dmg_num_pool.size() != 10 or player._muzzle_light == null:
		await _fail("Damage number pool (10) or Muzzle OmniLight3D missing on FPSPlayer")
		return
	player._damage_grace = 0.0
	player.take_player_damage(10.0, player.global_position + Vector3(4.0, 0.0, 0.0))
	if not hud._dir_dmg_arc.visible or player._trauma <= 0.0:
		await _fail("Directional damage indicator or FastNoiseLite trauma shake failed")
		return
	if hud._hp_lag_bar == null or hud._hp_lag_bar.value <= player.hp:
		await _fail("Delayed HP damage lag bar did not hold previous HP before tweening")
		return
	player.hp = 20.0
	hud._update_player_realtime(0.05)
	if hud._blood_vignette == null or hud._blood_vignette.modulate.a <= 0.05:
		await _fail("Low-HP radial blood edge vignette did not activate below 35%% HP")
		return
	player.hp = player.max_hp
	if hud._stamina_bar == null or hud._compass_ctrl == null or hud._radar_ctrl == null or hud._downed_pill == null or hud._scoreboard_panel == null or hud._round_banner_lbl == null or hud._feed_vbox == null or hud._feed_slots.size() != 4 or hud._score_popups.size() != 6 or hud._crosshair_ctrl == null:
		await _fail("AAA HUD panels (stamina/compass_ctrl/radar_ctrl/downed_pill/scoreboard/round_banner/pooled_feed/popups/crosshair) missing")
		return
	if hud._radar_ctrl.wall_segments.size() < 4:
		await _fail("Tactical 2D Radar failed to cache real map walls")
		return
	var saved_perks: Dictionary = player.active_perks.duplicate(true)
	player.active_perks.clear()
	player.stats_changed.emit()
	await process_frame
	if hud.perks_lbl.visible or hud.perks_lbl.text != "" or hud.perk_badges_row.visible:
		await _fail("Zero perks must hide PerksLabel and PerkBadgesRow completely (never PERKS: NENHUM)")
		return
	player.active_perks["juggernog"] = true
	player.stats_changed.emit()
	await process_frame
	if not hud.perk_badges_row.visible or not hud._perk_slots["juggernog"].visible:
		await _fail("Perk badge did not appear when juggernog was activated")
		return
	player.active_perks = saved_perks
	player.stats_changed.emit()
	await process_frame

	# Verify Smart Interact Pill affordability & Hold Bar
	var prev_mp: int = gd.match_points
	gd.match_points = 430
	hud._on_prompt("[E] PACK-A-PUNCH • $ 5000")
	if not ("FUNDOS INSUFICIENTES" in hud._interact_cost_lbl.text) or hud._last_prompt_affordable:
		await _fail("Interact pill failed insufficient-funds warning for $5000 with $430")
		return
	gd.match_points = 6000
	hud._on_prompt("[E] PACK-A-PUNCH • $ 5000")
	if ("FUNDOS INSUFICIENTES" in hud._interact_cost_lbl.text) or not hud._last_prompt_affordable:
		await _fail("Interact pill failed affordable state for $5000 with $6000")
		return
	hud._on_prompt("")
	gd.match_points = prev_mp

	# Verify Round Tally (1..5) vs Numeric (6+) & Pooled Feed/Powerups & Zero Emojis
	hud._on_round_changed(2, 13, 16)
	if not hud._tally_icon.visible or hud.round_num_lbl.visible or not ("13 RESTANTES" in hud.round_sub_lbl.text):
		await _fail("Round 2 tally mark or remaining zombies label mismatch")
		return
	hud._on_round_changed(7, 24, 24)
	if hud._tally_icon.visible or not hud.round_num_lbl.visible or not ("7" in hud.round_num_lbl.text):
		await _fail("Round 7 numeric transition failed: " + hud.round_num_lbl.text)
		return
	for _fi in 6:
		hud._on_hit(true, true, 120, Vector3.ZERO, 240)
	if hud._feed_items.size() > 4:
		await _fail("Pooled killfeed exceeded max 4 active lines")
		return
	hud._on_powerups({"insta_kill": 21.0, "double_points": 0.0})
	if not hud._powerup_slots["insta_kill"]["pill"].visible or hud._powerup_slots["double_points"]["pill"].visible:
		await _fail("Powerup pooled pill visibility mismatch")
		return
	for lbl_check in [hud.round_sub_lbl.text, hud.weapon_name_lbl.text, hud.points_lbl.text, hud.supply_lbl.text, hud.interact_lbl.text, hud._interact_action_lbl.text, hud._interact_cost_lbl.text, hud._feed_slots[0]["act"].text]:
		if hud._sanitize_hud_text(lbl_check) != lbl_check.strip_edges():
			await _fail("HUD text contains prohibited emoji/symbol glyph: " + lbl_check)
			return
	hud._on_powerups({"insta_kill": 0.0, "double_points": 0.0})
	hud._on_round_changed(1, 6, 6)

	hud._refresh_scoreboard()
	if not ("PLACAR" in hud._scoreboard_lbl.text) or world.get_scoreboard_rows().is_empty():
		await _fail("Scoreboard [TAB] failed to populate rows")
		return
	if world._box_sky_beam == null:
		await _fail("Mystery Box sky beam missing")
		return

	# Verify GameOver cleans in_match and blocks PauseOverlay
	main._on_game_over(3, 18)
	await process_frame
	if main.in_match or not main.gameover_overlay.visible or not ("ROUND ALCANÇADO: 3" in main.gameover_stats_lbl.text):
		await _fail("GameOver failed to clear in_match or show stats overlay")
		return
	main._on_back_to_menu_pressed()
	await process_frame
	if not main.get_node("%MenuRoot").visible:
		await _fail("Menu did not reappear on back_to_menu")
		return

	# Switch to HOSPITAL map and verify full map rule compliance + OmniLight3D budget
	main._on_map_hospital_pressed()
	if gd.selected_map_id != "hospital":
		await _fail("Map selector failed to select hospital")
		return
	main._on_play_pressed()
	for i in 6:
		await process_frame

	var hworld = main.active_world
	var hplayer = hworld.get_node("FPSPlayer")
	if hworld == null or hplayer == null:
		await _fail("Hospital world or player failed to instantiate")
		return
	if hworld.doors.size() < 3 or hworld.perks.size() < 4 or hworld.wall_buys.size() < 5 or hworld.mystery_box_node == null or hworld.pap_node == null:
		await _fail("Hospital failed ZombieMapBase systems contract")
		return
	var hospital_lights := 0
	for n in hworld.map_geometry.get_children():
		if n is OmniLight3D:
			hospital_lights += 1
	if hospital_lights > 7:
		await _fail("Hospital exceeds WebGL2 OmniLight3D budget (<=7): " + str(hospital_lights))
		return

	# Test shooting zombie on Hospital (+10 pts)
	var hpts_before: int = gd.match_points
	var hz = _spawn_test_zombie(hworld, "normal")
	hz.global_position = Vector3(0.0, 0.0, 14.0)
	hplayer.global_position = Vector3(0.0, 0.0, 20.0)
	hplayer.yaw = 0.0
	hplayer.pitch = -0.04
	hplayer.fire_cooldown = 0.0
	await physics_frame
	await physics_frame
	hplayer._physics_process(0.016)
	hplayer.try_shoot()
	await process_frame
	if gd.match_points < hpts_before + 10:
		await _fail("Hospital shot on zombie did not award +10 points")
		return

	# Test Hospital doors, perk, and wall-buys
	if not hworld._geometry_validation_errors.is_empty():
		await _fail("Hospital geometry sanity errors (re-entered): " + str(hworld._geometry_validation_errors))
		return
	gd.match_points = 15000
	for d_cfg in gd.MAPS["hospital"]["doors"]:
		var dp: Vector3 = d_cfg["pos"]
		hplayer.global_position = Vector3(dp.x, 0.2, dp.z)
		hworld.try_interact(hplayer)
	if not bool(hworld.unlocked_zones.get("west", false)) or not bool(hworld.unlocked_zones.get("east", false)) or not bool(hworld.unlocked_zones.get("north", false)):
		await _fail("Hospital doors did not unlock all 3 zones")
		return

	var h_jug2: Vector3 = gd.MAPS["hospital"]["perks"]["juggernog"]["pos"]
	hplayer.global_position = Vector3(h_jug2.x, 0.2, h_jug2.z)
	hworld.try_interact(hplayer)
	if not bool(hplayer.active_perks.get("juggernog", false)) or hplayer.max_hp != 250.0:
		await _fail("Hospital Juggernog failed")
		return

	var h_mp5: Vector3 = gd.MAPS["hospital"]["wall_buys"][0]["pos"]
	hplayer.global_position = Vector3(h_mp5.x, 0.2, h_mp5.z)
	hworld.try_interact(hplayer)
	if not hplayer.loadout.has("mp5"):
		await _fail("Hospital wall-buy mp5 failed")
		return
	var h_ak47: Vector3 = gd.MAPS["hospital"]["wall_buys"][3]["pos"]
	hplayer.global_position = Vector3(h_ak47.x, 0.2, h_ak47.z)
	hworld.try_interact(hplayer)
	if not hplayer.loadout.has("ak47") or hplayer.loadout.size() != 2 or hplayer.loadout.has("mp5"):
		await _fail("Hospital wall-buy ak47 / active-slot replacement failed: " + str(hplayer.loadout))
		return

	# Verify Hospital Mystery Box exclusion & unclaimed timeout close
	var hpool: Array[String] = hworld._get_mystery_box_pool(hplayer)
	for wb_cfg in gd.MAPS["hospital"]["wall_buys"]:
		if hpool.has(str(wb_cfg["weapon"])):
			await _fail("Hospital Mystery Box pool must exclude wall-buy weapon: " + str(wb_cfg["weapon"]))
			return
	hplayer.global_position = hworld.mystery_box_node.global_position + Vector3(0.0, 0.2, 2.0)
	hworld.try_interact(hplayer)
	for _s in 30:
		hworld._update_mystery_box(0.1)
	if hworld._box_state != "ready":
		await _fail("Hospital Mystery Box failed to enter ready state")
		return
	for _t in 95:
		hworld._update_mystery_box(0.1)
	if hworld._box_state != "idle" or hworld._box_weapon_pivot.visible:
		await _fail("Hospital Mystery Box failed to auto-close after claim timeout")
		return

	# Verify Escola, Tacos, and Metro maps (menu selection, <=7 OmniLights, COD systems, doors, perks, wall-buys)
	for new_mid in ["escola", "tacos", "metro"]:
		main._on_back_to_menu_pressed()
		await process_frame
		main.call("_on_map_%s_pressed" % new_mid)
		if gd.selected_map_id != new_mid:
			await _fail("Map selector failed to select " + new_mid)
			return
		main._on_play_pressed()
		for _f2 in 6:
			await process_frame
		var nw = main.active_world
		var np = nw.get_node_or_null("FPSPlayer") if nw else null
		if nw == null or np == null:
			await _fail("World or player failed to instantiate for " + new_mid)
			return
		if not nw._geometry_validation_errors.is_empty():
			await _fail("%s geometry sanity errors: %s" % [new_mid, str(nw._geometry_validation_errors)])
			return
		var nw_open: bool = (new_mid == "metro") or bool((gd.MAPS[new_mid] as Dictionary).get("open_map", false))
		if nw_open:
			if not nw.doors.is_empty() or nw.perks.size() != 4 or nw.wall_buys.size() < 3 or nw.mystery_box_node == null or nw.pap_node == null:
				await _fail(new_mid + " failed open ZombieMapBase systems contract")
		elif nw.doors.size() < 2 or nw.perks.size() != 4 or nw.wall_buys.size() < 3 or nw.mystery_box_node == null or nw.pap_node == null:
			await _fail(new_mid + " failed ZombieMapBase systems contract")
			return
		var nlights := 0
		for lc in nw.map_geometry.get_children():
			if lc is OmniLight3D:
				nlights += 1
		if nlights > 7:
			await _fail("%s exceeds WebGL2 OmniLight3D budget (<=7): %d" % [new_mid, nlights])
			return
		gd.match_points = 12000
		for d_cfg in gd.MAPS[new_mid]["doors"]:
			var dp: Vector3 = d_cfg["pos"]
			np.global_position = Vector3(dp.x, 0.2, dp.z)
			nw.try_interact(np)
		for d_cfg in gd.MAPS[new_mid]["doors"]:
			if not bool(nw.unlocked_zones.get(str(d_cfg["zone"]), false)):
				await _fail("%s door failed to unlock zone %s" % [new_mid, str(d_cfg["zone"])])
				return
		var jug_pos: Vector3 = gd.MAPS[new_mid]["perks"]["juggernog"]["pos"]
		np.global_position = Vector3(jug_pos.x, 0.2, jug_pos.z)
		nw.try_interact(np)
		if not bool(np.active_perks.get("juggernog", false)) or np.max_hp != 250.0:
			await _fail(new_mid + " Juggernog failed")
			return
		var first_wb: Dictionary = gd.MAPS[new_mid]["wall_buys"][0]
		var first_wb_wid: String = str(first_wb["weapon"])
		var first_wb_pos: Vector3 = first_wb["pos"]
		np.global_position = Vector3(first_wb_pos.x, 0.2, first_wb_pos.z)
		nw.try_interact(np)
		if not np.loadout.has(first_wb_wid):
			await _fail("%s wall-buy %s failed" % [new_mid, first_wb_wid])
			return

	# Verify Skin Family Orientations + Crate Store (0-guard + x3 Roulette)
	if absf(gd.skin_rot_y("shotgun", "ocean") - (-PI * 0.5)) > 0.01 or absf(gd.skin_rot_y("energy", "black_hole") - (PI * 0.5)) > 0.01:
		await _fail("Expected GLB skin_rot_y orientation compensation for t12/x50")
		return
	gd.save_data["coins"] = 1200
	var zero_roll: Dictionary = gd.roll_crate("anime", 0)
	if bool(zero_roll.get("ok", false)) or int(gd.save_data["coins"]) != 1200:
		await _fail("roll_crate(0) must fail without spending coins")
		return
	main._on_back_to_menu_pressed()
	await process_frame
	if main.get_node_or_null("%TabSkinsBtn") != null or main.has_method("_on_tab_skins_pressed"):
		await _fail("MINHAS SKINS tab must be permanently removed from Store")
		return
	gd.save_data["coins"] = 50
	var low_roll: Dictionary = gd.roll_crate("anime", 1)
	if bool(low_roll.get("ok", false)) or int(gd.save_data["coins"]) != 50:
		await _fail("Crate purchase must block insufficient funds without negative balance")
		return
	gd.save_data["coins"] = 1200
	main._on_shop_pressed()
	await process_frame
	if not main.shop_overlay.visible or gd.SKIN_CRATES.size() < 6:
		await _fail("Crate Store failed to open or missing SKIN_CRATES")
		return
	var tabs_container: Node = main.shop_overlay.get_node_or_null("VBox/Tabs")
	if tabs_container == null or tabs_container.get_child_count() != 2:
		await _fail("Store header must have ONLY 2 tabs (CAIXAS and SKINS & RARIDADES)")
		return
	if gd.get_crate_rarity_summary("anime").is_empty():
		await _fail("Crate probability summary empty")
		return
	var p3d_svc = root.get_node("Preview3DService")
	var crate_sigs: Dictionary = {}
	for c_cfg in gd.SKIN_CRATES:
		var ch := Node3D.new()
		p3d_svc.populate_crate_node(ch, c_cfg)
		if ch.get_child_count() < 4:
			ch.free()
			await _fail("Crate %s has insufficient 3D mesh parts" % str(c_cfg["id"]))
			return
		var sig_parts: Array[String] = []
		for cm in ch.get_children():
			if cm is MeshInstance3D and cm.mesh != null:
				var sz: Vector3 = cm.mesh.get_aabb().size
				sig_parts.append("%s(%.2f,%.2f,%.2f)" % [cm.mesh.get_class(), sz.x, sz.y, sz.z])
		crate_sigs[",".join(sig_parts)] = true
		ch.free()
	if crate_sigs.size() < 6:
		await _fail("All 6 store crates must have unique 3D mesh silhouettes (got %d)" % crate_sigs.size())
		return
	main._on_view_crate("anime")
	await process_frame
	main._on_crate_preview_item("energy", "black_hole")
	await process_frame
	main._on_open_crate("anime", 3)
	await process_frame
	if int(main._crate_spin.get("pending_result", {}).get("results", []).size()) != 3 or int(main._crate_spin.get("strip_items", []).size()) < 35:
		await _fail("x3 Crate open did not generate 3 results and 35-45 roulette strip")
		return
	main._on_skip_crate_spin()
	await process_frame
	if main._crate_spin.get("active", false) or not main._crate_spin.has("last_result") or int(main._crate_spin["last_result"].get("results", []).size()) != 3:
		await _fail("Crate roll & roulette finish failed")
		return
	var win_drop: Dictionary = main._crate_spin["last_result"]["winner"]
	var won_wid := str(win_drop["weapon_id"])
	var won_sid := str(win_drop["skin_id"])
	if not bool(gd.save_data["owned_skins"].get(won_sid, false)):
		await _fail("Rolled crate skin was not unlocked in save_data: " + won_sid)
		return
	main._on_equip_won_drop(won_wid, won_sid)
	await process_frame
	if gd.get_equipped_weapon() != won_wid or gd.get_weapon_skin_id(won_wid) != won_sid:
		await _fail("[E] Equip drop from reveal failed")
		return
	main._on_tab_weapons_pressed()
	await process_frame
	if main.shop_mode != "catalog" or main.shop_grid.get_child_count() != gd.WEAPON_SKINS.size():
		await _fail("SKINS & RARIDADES catalog count mismatch: expected %d got %d" % [gd.WEAPON_SKINS.size(), main.shop_grid.get_child_count()])
		return
	main._on_shop_catalog_filter({"rarity": "MÍTICA"})
	await process_frame
	if main.shop_grid.get_child_count() != 1:
		await _fail("Catalog rarity filter MÍTICA expected 1 skin, got %d" % main.shop_grid.get_child_count())
		return
	main._on_shop_catalog_filter({"rarity": "TODAS"})
	await process_frame
	main._on_shop_catalog_inspect("energy", "black_hole", "lionheart")
	await process_frame
	if main.shop_overlay.get_node_or_null("ShopModalLayer") == null or main._shop_catalog_state.get("inspect_item", {}).is_empty():
		await _fail("Catalog Fullscreen 3D Inspect Modal did not mount")
		return
	main._on_shop_catalog_go_crate("lionheart")
	await process_frame
	if main.shop_mode != "crates" or main._selected_crate_id != "lionheart" or main.shop_overlay.get_node_or_null("ShopModalLayer") != null:
		await _fail("Catalog go-to-crate shortcut failed")
		return
	main._on_close_shop_pressed()

	# Verify Mandatory Login Gate + Server Auth + P2P Market + Wallet Merge
	mkt.logout()
	await process_frame
	main._on_market_pressed()
	await process_frame
	if main.market_overlay.visible or not main.auth_overlay.visible:
		await _fail("Security gate failed: unauthenticated player entered Market!")
		return
	main._on_progression_pressed()
	await process_frame
	if main.progression_overlay.visible or not main.auth_overlay.visible:
		await _fail("Security gate failed: unauthenticated player entered Battle Pass!")
		return
	var bad_confirm: Dictionary = await mkt.register("mismatch_u", "1234", "9999")
	if bool(bad_confirm.get("ok", false)):
		await _fail("Security gate failed: mismatched confirm_password was accepted!")
		return
	var ns := root.get_node("NetService")
	var unauth_room: Dictionary = await ns.create_room("SalaTeste", "hospital", false, 4)
	if bool(unauth_room.get("ok", false)):
		await _fail("Security gate failed: unauthenticated player created multiplayer room!")
		return

	var u_a := "vend_%d" % (randi() % 90000 + 10000)
	var reg_a: Dictionary = await mkt.register(u_a, "123456")
	if not bool(reg_a.get("ok", false)) or not mkt.is_logged_in():
		await _fail("Account A registration failed: " + str(reg_a))
		return
	var test_inv: Array = gd.save_data["inventory_items"]
	if test_inv.is_empty():
		await _fail("Expected won crate skin to be in serialized inventory_items")
		return
	var sell_uid := str(test_inv[0]["uid"])
	var sell_res: Dictionary = await mkt.sell_inventory_item(sell_uid, 250)
	if not bool(sell_res.get("ok", false)):
		await _fail("Market sell failed: " + str(sell_res))
		return
	var listing_id := str(sell_res["listing"]["id"])

	var u_b := "comp_%d" % (randi() % 90000 + 10000)
	gd.save_data["coins"] = 600
	var reg_b: Dictionary = await mkt.register(u_b, "123456")
	if not bool(reg_b.get("ok", false)):
		await _fail("Account B registration failed")
		return
	var reg_coins_b: int = int(gd.save_data["coins"])
	var buy_res: Dictionary = await mkt.buy_listing(listing_id)
	if not bool(buy_res.get("ok", false)) or int(gd.save_data["coins"]) != reg_coins_b - 250:
		await _fail("Market buy failed or balance wrong: " + str(buy_res))
		return
	# Verify offline coin preservation on server wallet delta sync
	var post_buy_coins := reg_coins_b - 250
	mkt._last_server_coins = post_buy_coins
	gd.save_data["coins"] = post_buy_coins + 100 # +100 local match earnings
	var mock_srv: Dictionary = mkt.current_user.duplicate(true)
	mock_srv["coins"] = post_buy_coins + 250 # +250 server sale while offline
	mkt._apply_server_wallet(mock_srv)
	if int(gd.save_data["coins"]) != post_buy_coins + 350:
		await _fail("Wallet delta merge broken: got %d expected %d" % [int(gd.save_data["coins"]), post_buy_coins + 350])
		return
	# Verify CS2 wear tiers (FN/MW/FT/WW/BS) & Market fee math
	var wear_checks: Array = [
		[0.02, "FN", "Nova de Fábrica"],
		[0.10, "MW", "Pouco Usada"],
		[0.25, "FT", "Testada em Campo"],
		[0.42, "WW", "Bem Desgastada"],
		[0.75, "BS", "Veterana de Guerra"],
	]
	for wc in wear_checks:
		var qr: Array = gd.quality_from_float(float(wc[0]))
		if str(qr[1]) != str(wc[1]) or str(qr[0]) != str(wc[2]):
			await _fail("CS2 wear mismatch for float %.2f: got %s" % [float(wc[0]), str(qr)])
			return
	var fee_500: Dictionary = mkt.calc_fee_breakdown(500)
	if int(fee_500.get("fee", -1)) != 25 or int(fee_500.get("net", -1)) != 475:
		await _fail("Market fee breakdown wrong for 500: " + str(fee_500))
		return
	var fee_15: Dictionary = mkt.calc_fee_breakdown(15)
	if int(fee_15.get("fee", -1)) != 0 or int(fee_15.get("net", -1)) != 15:
		await _fail("Market fee breakdown wrong for 15: " + str(fee_15))
		return

	# Verify inline listing price edit + cancel
	var bought_uid := str(gd.save_data["inventory_items"][0]["uid"])
	var edit_sell: Dictionary = await mkt.sell_inventory_item(bought_uid, 400)
	if not bool(edit_sell.get("ok", false)):
		await _fail("Market sell for price edit failed: " + str(edit_sell))
		return
	var edit_lid := str(edit_sell["listing"]["id"])
	var upd_price_res: Dictionary = await mkt.update_listing_price(edit_lid, 520)
	if not bool(upd_price_res.get("ok", false)) or int(upd_price_res["listing"].get("price", 0)) != 520:
		await _fail("Market update_listing_price failed: " + str(upd_price_res))
		return
	var cancel_edit_res: Dictionary = await mkt.cancel_listing(edit_lid)
	if not bool(cancel_edit_res.get("ok", false)):
		await _fail("Market cancel_listing after price edit failed: " + str(cancel_edit_res))
		return

	await main._open_market_view("buy")
	await process_frame
	if not main.market_overlay.visible or main._market_state.get("tab", "") != "buy":
		await _fail("MarketOverlay buy tab failed to open for authenticated player")
		return
	if not mkt.cached_listings.is_empty():
		var sample_l: Dictionary = mkt.cached_listings[0]
		main._on_market_inspect(str(sample_l.get("weapon_id", "")), str(sample_l.get("skin_id", "")), int(sample_l.get("pattern", 1)), float(sample_l.get("float", 0.1)), sample_l)
		await process_frame
		if main._market_state.get("inspect_item", {}).is_empty() or main.market_overlay.get_node_or_null("MarketModalLayer") == null:
			await _fail("Market 3D inspect modal failed to mount")
			return
		main._on_market_close_inspect()
		await process_frame
		if not main._market_state.get("inspect_item", {}).is_empty():
			await _fail("Market 3D inspect modal failed to close")
			return
		gd.save_data["coins"] = maxi(int(gd.save_data["coins"]), int(sample_l.get("price", 500)) + 200)
		var coins_before_modal := int(gd.save_data["coins"])
		main._on_market_request_buy(sample_l)
		await process_frame
		if main._market_state.get("confirm_buy_listing", {}).is_empty() or main.market_overlay.get_node_or_null("MarketModalLayer") == null:
			await _fail("Market confirm buy modal failed to open")
			return
		main._on_market_cancel_buy()
		await process_frame
		if not main._market_state.get("confirm_buy_listing", {}).is_empty():
			await _fail("Market confirm buy modal cancel failed")
			return
		main._on_market_request_buy(sample_l)
		await process_frame
		await main._on_market_buy(str(sample_l.get("id", "")))
		await process_frame
		if int(gd.save_data["coins"]) != coins_before_modal - int(sample_l.get("price", 0)):
			await _fail("Market modal confirm purchase did not deduct coins accurately")
			return
		if not str(main._market_state.get("notice", "")).contains("ADQUIRIDA"):
			await _fail("Market purchase confirmation toast missing: " + str(main._market_state.get("notice", "")))
			return
	await main._open_market_view("sell")
	await process_frame
	if not main.market_overlay.visible or main._market_state.get("tab", "") != "sell":
		await _fail("MarketOverlay sell tab failed to open")
		return

	# Verify Multiplayer Rooms Browser & Lobby (Create 6-char code, List, Host Update, Ready Toggle, Case-Insensitive Join, Reject Started, Leave)
	await main._open_rooms_view()
	await process_frame
	if not main.rooms_overlay.visible:
		await _fail("RoomsOverlay failed to open for authenticated player")
		return
	var cr_res: Dictionary = await ns.create_room("Esquadrao 935", "escola", false, 4)
	var rcode := str(ns.get_room_code())
	if not bool(cr_res.get("ok", false)) or not ns.is_in_room() or rcode.length() != 6:
		await _fail("Failed to create 6-char multiplayer room: " + str(cr_res))
		return
	var upd_res: Dictionary = await ns.update_room("metro", 0)
	if not bool(upd_res.get("ok", false)) or str(ns.current_room.get("map_id", "")) != "metro":
		await _fail("Host live map update failed in Lobby: " + str(upd_res))
		return
	var rlist: Dictionary = await ns.fetch_rooms()
	if not bool(rlist.get("ok", false)) or ns.cached_rooms.is_empty():
		await _fail("Failed to list created public room")
		return
	var j_spaced: Dictionary = await ns.join_room("", "  " + rcode.to_lower() + "  ")
	if not bool(j_spaced.get("ok", false)):
		await _fail("Normalized lowercase/spaced code join failed: " + str(j_spaced))
		return
	var rdy_res: Dictionary = await ns.set_ready(true)
	if not bool(rdy_res.get("ok", false)) or not ns.is_local_ready():
		await _fail("Lobby Ready toggle failed: " + str(rdy_res))
		return
	await ns.leave_room()
	if ns.is_in_room():
		await _fail("Failed to leave multiplayer room")
		return
	main._on_rooms_close()
	await process_frame
	await main._open_market_view("profile")
	await process_frame
	if not main.market_overlay.visible or main._market_state.get("tab", "") != "profile":
		await _fail("MarketOverlay profile tab failed to open")
		return
	main._on_market_close()

	# Verify Progression Hub (Daily Stars, 4-period Missions, Battle Pass max cap, Login, Playtime)
	var pdata: Dictionary = prog.ensure_initialized()
	pdata["daily_stars"] = 0
	pdata["star_claimed"] = []
	pdata["star_streak"] = 0
	pdata["star_streak_day_idx"] = -1
	pdata["login_last_date"] = ""
	pdata["playtime_sec"] = 135
	pdata["playtime_claimed"] = []
	pdata["bp_xp"] = 0
	pdata["bp_claimed"] = []
	pdata["periods"]["hourly"]["stats"] = {"damage": 0, "utility_damage": 0, "kills": 0, "headshots": 0, "pistol_kills": 0, "auto_kills": 0, "rounds_cleared": 0}
	pdata["periods"]["hourly"]["claimed"] = {}
	for k in 10:
		prog.record_combat_hit(120, true, k < 8, "pistol", true)
	for r in 3:
		prog.record_round_cleared()
	var coins_before := int(gd.save_data["coins"])
	var cm_res: Dictionary = prog.claim_mission("hourly", "h_dmg")
	if not bool(cm_res.get("ok", false)) or int(pdata["daily_stars"]) != 1 or int(gd.save_data["coins"]) != coins_before + 5:
		await _fail("Progression mission claim failed: " + str(cm_res))
		return
	var cs_res: Dictionary = prog.claim_star_tier(1)
	if not bool(cs_res.get("ok", false)) or int(gd.save_data["coins"]) != coins_before + 5 + int(prog.STAR_REWARDS[0]):
		await _fail("Progression Daily Star 1 claim failed: " + str(cs_res))
		return
	var match_rew: Dictionary = prog.award_match_completion(6, 30, 10)
	if int(match_rew.get("xp", 0)) <= 0 or int(match_rew.get("bp_xp", 0)) <= 0 or int(match_rew.get("coins", 0)) <= 0:
		await _fail("Match completion reward failed: " + str(match_rew))
		return
	if prog.claim_bp_tier(1).get("ok", false) != true:
		await _fail("Battle Pass tier 1 claim failed")
		return
	pdata["bp_xp"] = 999999
	var bp_lvl: int = prog.get_bp_level()
	var bp_cur_xp: int = prog.get_bp_tier_progress()
	if bp_lvl != prog.BATTLE_PASS_TIERS.size() or bp_cur_xp != prog.BP_XP_PER_TIER:
		await _fail("Battle Pass max tier cap failed: lvl=%d xp=%d" % [bp_lvl, bp_cur_xp])
		return
	if not bool(prog.claim_login_reward().get("ok", false)):
		await _fail("Daily login claim failed")
		return
	if not bool(prog.claim_playtime_milestone("pt_2m").get("ok", false)):
		await _fail("Playtime milestone claim failed")
		return
	main._on_progression_pressed()
	await process_frame
	if not main.progression_overlay.visible:
		await _fail("ProgressionOverlay failed to open")
		return
	main._on_progression_close()

	# Verify Skin Bonuses/Powers, Same-Tier Trade-Up, Inventory Tab & 3D Inspector
	var bh_bonus: Dictionary = gd.get_skin_bonuses("black_hole")
	if float(bh_bonus.get("dmg_mult", 1.0)) <= 1.2 or str(bh_bonus.get("effect", "")) != "black_hole":
		await _fail("Skin bonus metadata broken for black_hole")
		return
	gd.save_data["inventory_items"] = []
	gd.add_inventory_item("desert", "mp5", 0, 0.12, false)
	gd.add_inventory_item("urban", "rifle", 0, 0.14, false)
	gd.add_inventory_item("toxic", "shotgun", 0, 0.16, false) # higher rarity -> mixed!
	var mixed_tu: Dictionary = gd.get_trade_up_preview()
	if bool(mixed_tu.get("ok", false)):
		await _fail("Mixed-rarity Trade-Up must NOT be ok")
		return
	gd.add_inventory_item("desert", "pistol", 0, 0.18, false) # 3rd INCOMUM tier
	var before_tu := (gd.save_data["inventory_items"] as Array).size()
	var tu_res: Dictionary = gd.do_trade_up()
	if not bool(tu_res.get("ok", false)) or (gd.save_data["inventory_items"] as Array).size() != before_tu - 2:
		await _fail("Same-tier Trade-Up (3->1) failed: " + str(tu_res))
		return
	# Verify Unified Gunsmith INVENTÁRIO 3D (No redundant EquipBtn, 3D Preview Locked vs Unlocked, [E] Key Equip + Match Spawn)
	if main.get_node_or_null("%EquipBtn") != null or main.get_node_or_null("%EquipmentOverlay") != null:
		await _fail("Redundant EquipBtn or EquipmentOverlay still exists in main.tscn!")
		return
	main._on_inventory_pressed()
	await process_frame
	if not main.inventory_overlay.visible:
		await _fail("Unified InventoryOverlay did not open")
		return
	# 1) Previewing a locked skin must update preview state without equipping it or modifying loadout
	main._on_inv_select_weapon("rifle")
	gd.save_data["owned_skins"].erase("black_hole")
	main._on_inv_preview_skin("black_hole")
	await process_frame
	if str(main._inv_state.get("preview_skin_id", "")) != "black_hole":
		await _fail("Locked skin preview did not update preview_skin_id")
		return
	var ev_e_lock := InputEventKey.new()
	ev_e_lock.keycode = KEY_E
	ev_e_lock.pressed = true
	main._unhandled_input(ev_e_lock)
	await process_frame
	if not bool(main._inv_state.get("notice_err", false)) or gd.get_weapon_skin_id("rifle") == "black_hole":
		await _fail("[E] must NOT equip a locked skin")
		return
	# 2) Equipping an owned skin with [E] key must save equipped weapon + skin & spawn in match holding it
	gd.save_data["owned_skins"]["inferno"] = true
	main._on_inv_preview_skin("inferno")
	var ev_e_ok := InputEventKey.new()
	ev_e_ok.keycode = KEY_E
	ev_e_ok.pressed = true
	main._unhandled_input(ev_e_ok)
	await process_frame
	if gd.get_equipped_weapon() != "rifle" or gd.get_weapon_skin_id("rifle") != "inferno":
		await _fail("Unified [E] equip failed to persist weapon+skin loadout (got %s / %s)" % [gd.get_equipped_weapon(), gd.get_weapon_skin_id("rifle")])
		return
	main._on_inv_inspect({"weapon_id": "ak47", "skin_id": str(tu_res["item"]["skin_id"]), "serial": int(tu_res["item"]["serial"]), "float_val": float(tu_res["item"]["float_val"])})
	await process_frame
	if not main.inspector_3d.visible or main.inventory_overlay.visible:
		await _fail("WeaponInspector3D did not open cleanly")
		return
	var insp_we := main.inspector_3d._stage_root.get_child(0) as WorldEnvironment
	if insp_we == null or insp_we.environment == null or insp_we.environment.background_mode != Environment.BG_COLOR:
		await _fail("WeaponInspector3D must use enclosed dark military studio BG_COLOR (not desert sky)")
		return
	main.inspector_3d.set_view_mode("viewmodel")
	await process_frame
	main.inspector_3d._on_equip_pressed()
	if gd.get_equipped_weapon() != "ak47" or gd.get_weapon_skin_id("ak47") != str(tu_res["item"]["skin_id"]):
		await _fail("3D Inspector equip failed on ak47")
		return
	main._on_inspect_closed()
	await process_frame
	if not main.inventory_overlay.visible:
		await _fail("3D Inspector did not return cleanly to unified InventoryOverlay")
		return
	main._on_inventory_close()
	# Verify launching a match ALWAYS spawns player with starter 1911 Pistol (COD BO2 rule) while keeping ak47 skin equipped
	main._on_inv_select_weapon("ak47")
	main._on_inv_preview_skin("inferno")
	gd.save_data["owned_skins"]["inferno"] = true
	main._on_inv_equip_current()
	main._on_inventory_close()
	main._on_play_pressed()
	for _f in 8:
		await process_frame
	var spawn_player: Node = main.active_world.get_node("FPSPlayer") if is_instance_valid(main.active_world) else null
	if spawn_player == null or spawn_player.current_weapon != "pistol" or gd.get_weapon_skin_id("ak47") != "inferno":
		await _fail("Entering match must spawn player with starter pistol while keeping ak47 skin (got %s / %s)" % [str(spawn_player.current_weapon) if spawn_player else "null", gd.get_weapon_skin_id("ak47")])
		return
	main._show_main_menu()
	await process_frame
	gd.set_equipped_loadout("pistol", "standard", true)

	# Verify Complete Settings (Upscale/FSR, Graphics Quality, Mute, Numeric Labels)
	main._on_settings_pressed()
	await process_frame
	if not main.settings_overlay.visible:
		await _fail("SettingsOverlay did not open")
		return
	main.upscale_slider.value = 60.0
	main.quality_option.selected = 0
	main.mute_audio_check.button_pressed = true
	main.show_fps_check.button_pressed = false
	main._on_close_settings_pressed()
	if absf(float(gd.save_data["render_scale"]) - 0.60) > 0.01 or int(gd.save_data["graphics_quality"]) != 0 or not bool(gd.save_data["sfx_muted"]) or bool(gd.save_data["show_fps"]):
		await _fail("Settings save failed for upscale/quality/mute/show_fps")
		return
	if absf(root.get_viewport().scaling_3d_scale - 0.60) > 0.01:
		await _fail("Viewport scaling_3d_scale was not applied: " + str(root.get_viewport().scaling_3d_scale))
		return
	main._on_settings_pressed()
	main._on_reset_settings_pressed()
	main._on_close_settings_pressed()
	if absf(root.get_viewport().scaling_3d_scale - 0.75) > 0.01 or int(gd.save_data["graphics_quality"]) != 1:
		await _fail("Settings reset did not restore default 75% upscale & medium quality")
		return

	# Check Preview3DService LRU bound
	var p3d = root.get_node("Preview3DService")
	if p3d._cache.size() > p3d.MAX_CACHE_ENTRIES:
		await _fail("Preview3DService exceeded MAX_CACHE_ENTRIES")
		return

	# Verify Championship Developer SDK (ZombieSDK, mod discovery/toggle, custom weapon/skin/zombie/mutator, signed telemetry)
	var sdk = root.get_node_or_null("ZombieSDK")
	if sdk == null or not sdk.discovered_mods.has("campeonato_starter"):
		await _fail("ZombieSDK missing or campeonato_starter mod template not discovered")
		return
	main._on_sdk_pressed()
	await process_frame
	if not main.sdk_overlay.visible:
		await _fail("SdkOverlay failed to open")
		return
	main._on_sdk_toggle_mod("campeonato_starter", true)
	if not gd.WEAPONS.has("sdk_carbine") or not gd.WEAPON_SKINS.has("champ_gold") or not gd.ZOMBIES.has("champ_stalker") or not sdk.mutators.has("campeonato_pro"):
		await _fail("Enabling SDK starter mod failed to register custom weapon/skin/zombie/mutator")
		return
	main._on_sdk_select_mutator("pro_headshot")
	if sdk.get_active_mutator_id() != "pro_headshot":
		await _fail("SDK mutator selection failed")
		return
	var bad_map: Dictionary = sdk.register_map({"id": "bad_map", "scene": "res://scenes/world_hospital.tscn", "wall_buys": [], "doors": []})
	if bool(bad_map.get("ok", true)):
		await _fail("ZombieSDK.register_map must reject maps violating map rules")
		return
	var run_rep: Dictionary = sdk.record_match_end(4, 32, 4500)
	if not sdk.verify_run_signature(run_rep):
		await _fail("SDK signed championship run hash verification failed")
		return
	var tampered: Dictionary = run_rep.duplicate(true)
	tampered["points"] = 999999
	if sdk.verify_run_signature(tampered):
		await _fail("Tampered SDK run report must fail SHA-256 signature verification")
		return
	main._on_sdk_toggle_mod("campeonato_starter", false)
	main._on_sdk_select_mutator("standard")
	main._on_sdk_close()
	if gd.WEAPONS.size() != 29:
		await _fail("Disabling SDK mod did not restore base 29 weapons: %d" % gd.WEAPONS.size())
		return

	print("GODOT4_VERIFY_OK: Hospital + Escola + Tacos + Metro, Combate/Powerups/Penetração/Granadas, Caixas CS:GO 3D/x3, Login + Mercado P2P, Progressão/Passe, Inventário/TradeUp/Equipamento/Inspetor 3D, HUD e SDK de Campeonato validados!")
	await _finish(0)
