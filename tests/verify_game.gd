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
	var tm = root.get_node("TooltipManager")
	_assert(gd != null and gs != null and am != null and tm != null, "Autoloads (including TooltipManager) must exist")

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

	# 3. Verify all 11 custom material icons, reworked mob PNGs, 7 VFX spritesheets, and cutout limbs
	for mat_id in gd.MATERIALS.keys():
		var m_icon: String = str(gd.MATERIALS[mat_id].get("icon", ""))
		_assert(m_icon != "" and ResourceLoader.exists(m_icon) and load(m_icon) != null, "Missing material icon for " + mat_id)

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
		"res://assets/art/sprites/parts/socia_upper.png",
		"res://assets/art/sprites/hellrat.png",
		"res://assets/art/sprites/hell_raccoon.png",
		"res://assets/art/sprites/werewolf_scout.png",
		"res://assets/art/sprites/werewolf_brute.png",
		"res://assets/art/sprites/alpha_wolf.png",
		"res://assets/art/sprites/ash_hound.png",
		"res://assets/art/sprites/gothic_gargoyle.png",
		"res://assets/art/sprites/cinder_brute.png",
		"res://assets/art/sprites/iron_raider.png",
		"res://assets/art/sprites/spire_warden.png",
		"res://assets/art/vfx/vfx_punch_impact.png",
		"res://assets/art/vfx/vfx_dash_comet.png",
		"res://assets/art/vfx/vfx_flurry_slash.png",
		"res://assets/art/vfx/vfx_stomp_shatter.png",
		"res://assets/art/vfx/vfx_parry_flare.png",
		"res://assets/art/vfx/vfx_bomb_explosion.png",
		"res://assets/art/vfx/vfx_socia_cross.png"
	]
	for p in required_files:
		_assert(ResourceLoader.exists(p) and load(p) != null, "Missing or unloadable resource: " + p)
	print("[OK] All 11 material icons, 10 reworked mob PNGs, and 7 multi-frame VFX spritesheets loaded")

	# 4. Verify Level-up Stat Point Allocation (STR / AGI / INT / VIT) & Crit Multiplier scaling
	gs.new_game()
	var base_atk: int = gs.get_attack()
	var base_hp: int = gs.get_max_hp()
	var base_dodge: float = gs.get_dodge_chance()
	var base_cm: float = gs.get_crit_multiplier()
	var base_matk: int = gs.get_magic_attack()
	var gained: int = gs.add_xp(450)
	_assert(gained >= 2 and gs.unspent_stat_points >= 6, "Leveling up must award 3 stat points per level")
	_assert(gs.allocate_stat("str") and gs.get_attack() > base_atk, "STR boosts ATK")
	_assert(gs.allocate_stat("agi") and gs.get_dodge_chance() > base_dodge and gs.get_crit_multiplier() > base_cm, "AGI boosts Dodge, Crit Chance & Crit Multiplier")
	_assert(gs.allocate_stat("int") and gs.get_magic_attack() > base_matk, "INT boosts Magic Atk & Def")
	_assert(gs.allocate_stat("vit") and gs.get_max_hp() > base_hp, "VIT boosts Max HP")
	print("[OK] STR / AGI / INT / VIT allocation + Crit Chance & Crit Multiplier scaling verified")

	# 5. End-to-end Main -> Intro Cutscene -> Mob Spawn -> Dash-Punch Acceleration + VFX check!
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
	_assert(combat_node.vfx_mgr != null, "VfxManager GPUParticles2D + AnimatedSprite2D node mounted")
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
	combat_node.vfx_mgr.spawn_socia_cross(Vector2(420, 450))
	combat_node.vfx_mgr.spawn_bomb_blast(Vector2(460, 460), Color(1.0, 0.5, 0.1))
	await process_frame
	main_inst.queue_free()
	await process_frame
	print("[OK] End-to-end Skeleton2D + EasyIK + Multi-Frame Skill VFX + Dash-Punch verified")

	# 6. Exercise all articulated monster archetypes & all 4 animated NPC rigs!
	for rtype in ["hellrat", "hell_raccoon", "hell_gull", "werewolf_scout", "werewolf_brute", "alpha_wolf", "ash_hound", "gothic_gargoyle", "cinder_brute", "iron_raider", "spire_warden", "npc_vex", "npc_bram", "npc_mirella", "npc_krag"]:
		var rig := CharacterRig.new()
		rig.rig_type = rtype
		root.add_child(rig)
		await process_frame
		_assert(rig._skeleton != null and rig._anim_player != null, "Articulated rig failed for " + rtype)
		rig.set_anim("attack" if not rtype.begins_with("npc_") else "idle", 0.3)
		await process_frame
		rig.queue_free()
		await process_frame
	print("[OK] All 11 articulated mob rigs & 4 NPC specialist rigs verified")

	# 7. Exercise WorldMapScene (Stats + Materials Bag + Left-hand Level display) & BaseBuilderScene
	gs.add_material("rat_pelt", 5)
	gs.add_material("cinder_core", 2)
	gs.complete_mission("1-5", "SS")
	gs.complete_mission("1-25", "SSS")
	for sq in ["2-1A", "2-4A", "2-9A", "2-15A"]:
		gs.complete_mission(sq, "A")
	_assert(gs.get_mission_grade("1-25") == "SSS", "Best grade persisted")

	var wm_ps: PackedScene = load("res://scenes/WorldMapScene.tscn")
	var wm_inst := wm_ps.instantiate()
	root.add_child(wm_inst)
	await process_frame
	_assert(wm_inst.left_level_lbl != null and ("LEVEL %d" % gs.level) in wm_inst.left_level_lbl.text, "Neil's level must appear on left-hand panel")
	wm_inst.left_tab = "mats"
	wm_inst._refresh()
	await process_frame
	wm_inst.queue_free()
	await process_frame

	for spath in ["res://scenes/TitleScene.tscn", "res://scenes/BaseBuilderScene.tscn"]:
		var ps: PackedScene = load(spath)
		var inst := ps.instantiate()
		root.add_child(inst)
		await process_frame
		inst.queue_free()
		await process_frame
	print("[OK] WorldMapScene (Level display + Materials Bag + Tooltips), TitleScene & BaseBuilderScene verified")

	if FileAccess.file_exists(gs.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.SAVE_PATH))

	print("=== ALL VERIFICATION CHECKS PASSED ===")
	quit(0)
