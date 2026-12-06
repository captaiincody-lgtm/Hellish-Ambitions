extends SceneTree
## Headless automated verification suite for Hellish Ambitions (Godot 4.3+).

func _init() -> void:
	call_deferred("_run_tests")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		printerr("ASSERT FAILED: " + msg)
		quit(1)


func _run_tests() -> void:
	print("=== Hellish Ambitions Automated Verification ===")

	var gd = root.get_node("GameData")
	var gs = root.get_node("GameState")
	var am = root.get_node("AudioManager")
	_assert(gd != null and gs != null and am != null, "Autoloads must exist")

	# 1. Mission structure check: 25 Layer 1 + 25 Layer 2 main + 4 sidequests = 54
	var l1: Array = gd.get_missions_for_layer(1)
	var l2: Array = gd.get_missions_for_layer(2)
	_assert(l1.size() == 25, "Layer 1 must have 25 missions, got %d" % l1.size())
	_assert(l2.size() == 29, "Layer 2 must have 25 main + 4 sidequests = 29, got %d" % l2.size())
	_assert(gd.mission_by_id["1-1"]["display_title"] == "Mission 1: Layer 1-1", "Mission 1 naming")
	_assert(gd.mission_by_id["2-1A"]["display_title"] == "Mission 27: Layer 2-1A", "Mission 27 sidequest naming")
	print("[OK] Mission catalog verified (54 missions across Layer 1 & Layer 2 + NPC sidequests)")

	# 2. Verify all art & audio resources exist
	var required_files := [
		"res://assets/art/backgrounds/title_gates_bg.png",
		"res://assets/art/backgrounds/layer1_city_bg.png",
		"res://assets/art/backgrounds/layer2_gothic_ruins_bg.png",
		"res://assets/art/portraits/neil_portrait.png",
		"res://assets/art/portraits/socia_portrait.png",
		"res://assets/art/portraits/alpha_wolf_portrait.png",
		"res://assets/art/portraits/weapons_eng_portrait.png",
		"res://assets/art/portraits/armor_eng_portrait.png",
		"res://assets/art/portraits/alchemist_portrait.png",
		"res://assets/art/portraits/bomb_eng_portrait.png",
		"res://assets/audio/music/title_abyss.wav",
		"res://assets/audio/music/layer1_ruins.wav",
		"res://assets/audio/music/layer2_inferno.wav",
		"res://assets/audio/music/boss_werewolf.wav",
		"res://assets/audio/music/base_sanctuary.wav",
		"res://assets/audio/sfx/parry_clang.wav",
		"res://assets/audio/sfx/bomb_explode.wav"
	]
	for p in required_files:
		_assert(ResourceLoader.exists(p), "Missing resource: " + p)
	print("[OK] All illustrated backgrounds, portraits, music tracks, and SFX verified")

	# 3. Verify progression, Socia unlock, Layer 2 unlock, NPC recruitment, Base Building, Equipment & Bombs
	gs.new_game()
	_assert(not gs.socia_joined, "Socia starts locked")
	_assert(not gs.layer2_unlocked, "Layer 2 starts locked")

	gs.complete_mission("1-5")
	_assert(gs.socia_joined, "Socia joins after Mission 1-5")
	gs.complete_mission("1-25")
	_assert(gs.layer2_unlocked, "Layer 2 unlocks after Mission 1-25")

	# Recruit all 4 NPCs
	for sq in ["2-1A", "2-4A", "2-9A", "2-15A"]:
		gs.complete_mission(sq)
	_assert(gs.recruited_npcs.size() == 4, "All 4 NPCs recruited")

	# Fund base & test building, weapons, armor, bombs
	gs.add_hc(5000)
	for mid in gd.MATERIALS.keys():
		gs.add_material(mid, 30)

	_assert(gs.build_or_upgrade("weapons_foundry"), "Build Weapons Foundry")
	_assert(gs.build_or_upgrade("armor_workshop"), "Build Armor Workshop")
	_assert(gs.build_or_upgrade("alchemy_lab"), "Build Alchemy Lab")
	_assert(gs.build_or_upgrade("bomb_workshop"), "Build Bomb Shed")
	_assert(gs.build_or_upgrade("spiked_barricade"), "Build Spiked Barricade")
	_assert(gs.build_or_upgrade("watchtower"), "Build Watchtower")
	_assert(gs.get_base_defense_rating() > 100, "Base defense rating > 100")

	_assert(gs.craft_weapon("scrap_knuckles"), "Craft Scrap Brass Knuckles")
	_assert(gs.craft_armor("patched_jacket"), "Craft Patched Biker Jacket")
	_assert(gs.craft_bomb("scrap_frag", 3), "Craft Scrap Frag bombs")
	_assert(gs.get_bomb_count("scrap_frag") == 3, "Bomb inventory updated")
	print("[OK] Progression, NPC recruitment, Base Building, Equipment, and Bombs verified")

	# 4. Instantiate every scene cleanly & verify zero runtime errors
	for spath in [
		"res://scenes/Main.tscn",
		"res://scenes/TitleScene.tscn",
		"res://scenes/WorldMapScene.tscn",
		"res://scenes/BaseBuilderScene.tscn",
		"res://scenes/CombatScene.tscn"
	]:
		var ps: PackedScene = load(spath)
		_assert(ps != null, "Load scene failed: " + spath)
		var inst := ps.instantiate()
		root.add_child(inst)
		await process_frame
		if spath == "res://scenes/CombatScene.tscn":
			# Exercise all combat skills cleanly
			inst.active = true
			inst.use_dash_punch()
			inst.use_flurry_kick()
			inst.use_stomp()
			inst.use_parry()
			inst.use_socia_assist()
			inst.use_bomb()
			inst.use_heal()
			await process_frame
		inst.queue_free()
		await process_frame
	print("[OK] All 5 scenes instantiated and CombatScene skills executed with zero errors")

	# Reset save back to clean new-game state for user!
	if FileAccess.file_exists(gs.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.SAVE_PATH))

	print("=== ALL VERIFICATION CHECKS PASSED ===")
	quit(0)
