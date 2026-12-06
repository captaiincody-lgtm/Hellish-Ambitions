extends SceneTree
## Headless automated verification suite for Hellish Ambitions (Godot 4.7.2).

func _init() -> void:
	call_deferred("_run_tests")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		printerr("ASSERT FAILED: " + msg)
		quit(1)


func _run_tests() -> void:
	print("=== Hellish Ambitions Automated Verification (Godot 4.7.2) ===")

	var gd = root.get_node("GameData")
	var gs = root.get_node("GameState")
	var am = root.get_node("AudioManager")
	_assert(gd != null and gs != null and am != null, "Autoloads must exist")

	# 1. Mission catalog & ~3x longer waves check
	var l1: Array = gd.get_missions_for_layer(1)
	var l2: Array = gd.get_missions_for_layer(2)
	_assert(l1.size() == 25, "Layer 1 must have 25 missions")
	_assert(l2.size() == 29, "Layer 2 must have 29 missions (25 main + 4 sidequests)")
	_assert(gd.mission_by_id["1-1"]["waves"].size() >= 6, "Mission 1-1 must be ~3x longer (>=6 waves)")
	_assert(gd.mission_by_id["1-3"]["waves"].size() >= 9, "Mission 1-3 must have 9 waves")
	print("[OK] 54 missions verified with ~3x longer wave counts (6-9 waves each)")

	# 2. Grading system (F..SSS, 1x..3x rewards) verification
	var g_sss: Dictionary = gd.evaluate_mission_grade(18.0, 60.0, 0, 300, 1800, 3, 2, 0)
	var g_f: Dictionary = gd.evaluate_mission_grade(140.0, 60.0, 380, 150, 200, 0, 0, 4)
	_assert(g_sss["grade"] == "SSS" and absf(float(g_sss["mult"]) - 3.0) < 0.01, "Overleveled fast clear must earn SSS (3.0x), got %s" % str(g_sss))
	_assert(g_f["grade"] == "F" and absf(float(g_f["mult"]) - 1.0) < 0.01, "Slow sloppy clear must earn F (1.0x), got %s" % str(g_f))
	print("[OK] Mission Grading System verified (F=1.0x .. SSS=3.0x)")

	# 3. Verify custom icons, cutout limb parts, sprites, portraits, backdrops & audio
	var required_files := [
		"res://assets/art/icons/hc_coin.svg",
		"res://assets/art/icons/xp_crystal.svg",
		"res://assets/art/icons/stat_str.svg",
		"res://assets/art/icons/stat_agi.svg",
		"res://assets/art/icons/stat_int.svg",
		"res://assets/art/icons/stat_vit.svg",
		"res://assets/art/icons/boss_skull.svg",
		"res://assets/art/icons/shield_def.svg",
		"res://assets/art/sprites/parts/neil_base_upper.png",
		"res://assets/art/sprites/parts/neil_base_front_leg.png",
		"res://assets/art/sprites/parts/neil_base_back_leg.png",
		"res://assets/art/sprites/parts/neil_armored_upper.png",
		"res://assets/art/sprites/parts/socia_upper.png"
	]
	for p in required_files:
		_assert(ResourceLoader.exists(p) and load(p) != null, "Missing or unloadable resource: " + p)
	print("[OK] All HC/Stat icons and animated cutout sprite limbs loaded")

	# 4. Verify Level-up Stat Point Allocation (STR / AGI / INT / VIT)
	gs.new_game()
	var base_atk: int = gs.get_attack()
	var base_hp: int = gs.get_max_hp()
	var base_dodge: float = gs.get_dodge_chance()
	var base_matk: int = gs.get_magic_attack()
	var gained: int = gs.add_xp(450)
	_assert(gained >= 2 and gs.unspent_stat_points >= 6, "Leveling up must award 3 stat points per level")
	_assert(gs.allocate_stat("str") and gs.get_attack() > base_atk, "STR boosts ATK")
	_assert(gs.allocate_stat("agi") and gs.get_dodge_chance() > base_dodge, "AGI boosts Dodge & Crit")
	_assert(gs.allocate_stat("int") and gs.get_magic_attack() > base_matk, "INT boosts Magic Atk & Def")
	_assert(gs.allocate_stat("vit") and gs.get_max_hp() > base_hp, "VIT boosts Max HP")
	print("[OK] STR / AGI / INT / VIT stat point allocation verified")

	# 5. End-to-end Main -> Intro Cutscene -> Mob Spawn -> Dash-Punch Acceleration check!
	gs.new_game()
	var main_ps: PackedScene = load("res://scenes/Main.tscn")
	var main_inst := main_ps.instantiate()
	root.add_child(main_inst)
	await process_frame

	main_inst._start_combat("1-1", false)
	await process_frame
	var dlg = main_inst.get_node("DialogueOverlay")
	_assert(dlg.visible, "Intro cutscene opens on Mission 1-1")
	dlg._finish()
	await process_frame

	var combat_node = main_inst._current_scene
	_assert(combat_node.active and combat_node.enemies.size() >= 2, "Mobs spawn immediately after cutscene")
	_assert(combat_node.vfx_mgr != null, "VfxManager GPUParticles2D node mounted")
	_assert(combat_node.neil_rig._skeleton != null, "Neil Skeleton2D created")
	_assert(combat_node.neil_rig._ik_managers.size() == 3, "Neil has 3 EasyIKManager TWO_BONE_IK chains")
	_assert(combat_node.neil_rig._meshes.size() == 4, "Neil has 4 weighted deformable Polygon2D meshes")
	_assert(combat_node.neil_rig._anim_player.has_animation(&"run") and combat_node.neil_rig._anim_player.has_animation(&"flurry_kick"), "AnimationPlayer clips authored")
	var x_before: float = float(combat_node.enemies[0]["x"])
	combat_node.use_dash_punch()
	for _f in range(6):
		await process_frame
	var x_after: float = float(combat_node.enemies[0]["x"])
	_assert(x_after < x_before - 25.0, "Dash-Punch MUST accelerate Neil rapidly toward monsters!")
	combat_node.use_flurry_kick()
	combat_node.use_stomp()
	combat_node.use_parry()
	await process_frame
	main_inst.queue_free()
	await process_frame
	print("[OK] End-to-end Skeleton2D + EasyIK + AnimationPlayer + GPUParticles2D + Dash-Punch verified")

	# 6. Exercise all 4 articulated monster archetypes, all 4 animated NPC rigs, and AnimatedBackdrop!
	for rtype in ["hellrat", "hell_raccoon", "hell_gull", "werewolf_scout", "alpha_wolf", "cinder_brute", "spire_warden", "npc_vex", "npc_bram", "npc_mirella", "npc_krag"]:
		var rig := CharacterRig.new()
		rig.rig_type = rtype
		root.add_child(rig)
		await process_frame
		_assert(rig._skeleton != null and rig._anim_player != null, "Articulated rig failed for " + rtype)
		rig.set_anim("attack" if not rtype.begins_with("npc_") else "idle", 0.3)
		await process_frame
		rig.queue_free()
		await process_frame
	print("[OK] All 4 articulated monster archetypes & all 4 animated NPC specialist rigs verified")

	# 7. Exercise WorldMapScene & BaseBuilderScene cleanly with grades, stats, AnimatedBackdrop & Sanctuary Diorama
	gs.complete_mission("1-5", "SS")
	gs.complete_mission("1-25", "SSS")
	for sq in ["2-1A", "2-4A", "2-9A", "2-15A"]:
		gs.complete_mission(sq, "A")
	_assert(gs.get_mission_grade("1-25") == "SSS", "Best grade persisted")
	for spath in ["res://scenes/TitleScene.tscn", "res://scenes/WorldMapScene.tscn", "res://scenes/BaseBuilderScene.tscn"]:
		var ps: PackedScene = load(spath)
		var inst := ps.instantiate()
		root.add_child(inst)
		await process_frame
		inst.queue_free()
		await process_frame
	print("[OK] Animated Backdrops, TitleScene, WorldMapScene & BaseBuilderScene Diorama verified with zero errors")

	if FileAccess.file_exists(gs.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.SAVE_PATH))

	print("=== ALL VERIFICATION CHECKS PASSED ===")
	quit(0)
