extends Node2D
## Postknight 2-inspired side-scrolling auto-runner combat scene for Hellish Ambitions.
## Features:
## - True Dash-Punch forward charge acceleration into monsters!
## - 3x longer missions (7-9 waves) with top Stage Runner Progress Track
## - Full particle/shockwave/flame-pillar/spark/dust VFX engine
## - STR / AGI (Dodge+Crit) / INT (Magic Atk+Def) / VIT stat integration
## - Mission Grading (F..SSS, 1x..3x rewards) + Animated EXP Bar + Inline Level-Up Stat Allocator!

signal return_to_map(open_base: bool)
signal request_cutscene(cutscene_id: String)

const GROUND_Y := 520.0
const NEIL_BASE_X := 285.0
const SOCIA_OFFSET_X := -84.0
const VIEW_W := 1280.0
const VIEW_H := 720.0

var mission_data: Dictionary = {}
var is_raid: bool = false
var layer_num: int = 1
var active: bool = false
var combat_ended: bool = false
var waiting_cutscene: bool = false
var mission_started: bool = false

# World scroll & feel
var scroll_x: float = 0.0
var shake_timer: float = 0.0
var shake_strength: float = 0.0
var impact_zoom: float = 1.0
var flash_alpha: float = 0.0
var flash_color: Color = Color.WHITE
var hitstop_timer: float = 0.0
var footstep_timer: float = 0.0
var bg_tex: Texture2D
var hc_icon_tex: Texture2D

# Neil combat state
var neil_rig: CharacterRig
var socia_rig: CharacterRig
var neil_hp: int = 100
var neil_max_hp: int = 100
var hellfire: float = 0.0  # 0..100
var auto_atk_timer: float = 0.0
var parry_active_timer: float = 0.0
var stomp_air_timer: float = 0.0
var stomp_pending_hit: bool = false

# True Dash-Punch acceleration charge state!
var dash_charge_timer: float = 0.0
var dash_mult: float = 1.0
var dash_hit_done: bool = false
var dash_offset_x: float = 0.0

# Staggered Flurry Kick multi-hit state!
var flurry_hits_left: int = 0
var flurry_hit_timer: float = 0.0
var flurry_mult: float = 1.0

# Cooldowns
var cd_dash: float = 0.0
var cd_flurry: float = 0.0
var cd_stomp: float = 0.0
var cd_parry: float = 0.0
var cd_socia: float = 0.0
var cd_bomb: float = 0.0
var cd_heal: float = 0.0
var socia_passive_timer: float = 2.6

const MAX_CD_DASH := 4.2
const MAX_CD_FLURRY := 6.2
const MAX_CD_STOMP := 7.8
const MAX_CD_PARRY := 1.35
const MAX_CD_SOCIA := 9.5
const MAX_CD_BOMB := 5.2

# Raid base defense state
var barricade_hp: int = 0
var barricade_max_hp: int = 0
var watchtower_timer: float = 0.0

# Waves & entities
var waves: Array = []
var current_wave: int = 0
var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []

# High-effort VFX pools
var sparks: Array[Dictionary] = []      # velocity-stretched glowing sparks & embers
var shock_rings: Array[Dictionary] = [] # expanding ground/radial shockwave rings
var smoke_puffs: Array[Dictionary] = [] # dust, explosion smoke, flame pillars
var slash_arcs: Array[Dictionary] = []  # glowing directional crescent slashes
var floaters: Array[Dictionary] = []
var wave_banner_timer: float = 0.0
var wave_banner_text: String = ""

# Grading & Performance Tracking
var mission_elapsed: float = 0.0
var total_damage_taken: int = 0
var total_damage_dealt: int = 0
var parries_landed: int = 0
var dodges_triggered: int = 0
var heals_used: int = 0
var last_grade_result: Dictionary = {}

# Rewards & Animated EXP state
var earned_hc: int = 0
var earned_xp: int = 0
var final_hc: int = 0
var final_xp: int = 0
var earned_mats: Dictionary = {}

var xp_anim_active: bool = false
var xp_anim_level: int = 1
var xp_anim_cur: float = 0.0
var xp_anim_remaining: float = 0.0
var xp_anim_bar: ProgressBar
var xp_anim_lbl: Label
var stat_alloc_container: VBoxContainer

# HUD Nodes
var ui_layer: CanvasLayer
var hp_bar: ProgressBar
var hp_label: Label
var hf_bar: ProgressBar
var hf_label: Label
var stage_bar: ProgressBar
var stage_label: Label
var timer_label: Label
var hc_loot_label: Label
var mission_title_label: Label
var raid_def_label: Label
var parry_prompt_label: Label
var vfx_mgr: VfxManager
var backdrop: AnimatedBackdrop
var skill_btns: Dictionary = {}
var result_panel: PanelContainer


func _ready() -> void:
	if ResourceLoader.exists(HellTheme.ICON_HC):
		hc_icon_tex = load(HellTheme.ICON_HC)
	backdrop = AnimatedBackdrop.new()
	backdrop.name = "AnimatedBackdrop"
	backdrop.z_index = -10
	add_child(backdrop)
	vfx_mgr = VfxManager.new()
	vfx_mgr.name = "VfxManager"
	vfx_mgr.z_index = 5
	add_child(vfx_mgr)
	_build_hud()
	call_deferred("_ensure_started")


func _ensure_started() -> void:
	if not mission_started:
		start_mission()


func start_mission() -> void:
	if mission_started:
		return
	mission_started = true
	_setup_mission()


func _setup_mission() -> void:
	is_raid = GameState.active_is_raid
	if is_raid:
		layer_num = 2
		var raid_tier := 1.0 + float(GameState.raids_defended) * 0.16
		mission_data = {
			"id": "raid",
			"display_title": "BASE RAID DEFENSE #%d" % (GameState.raids_defended + 1),
			"subtitle": "Defend Sanctuary Base!",
			"layer": 2,
			"scale_mult": raid_tier,
			"waves": [
				["iron_raider", "ash_hound", "iron_raider"],
				["iron_raider", "gothic_gargoyle", "ash_hound"],
				["cinder_brute", "iron_raider", "ash_hound"],
				["iron_raider", "gothic_gargoyle", "cinder_brute"],
				["cinder_brute", "iron_raider", "gothic_gargoyle", "ash_hound"]
			],
			"par_time": 62.0,
			"bonus_hc": 260 + GameState.raids_defended * 70,
			"bonus_xp": 210 + GameState.raids_defended * 55,
			"music": "boss_werewolf",
			"pre_cutscene": "raid_intro" if GameState.raids_defended == 0 else "",
			"post_cutscene": ""
		}
		var b_lv := int(GameState.buildings.get("spiked_barricade", 0))
		barricade_max_hp = b_lv * 160
		barricade_hp = barricade_max_hp
		AudioManager.play_sfx("raid_horn", 0.02)
	else:
		mission_data = GameData.mission_by_id.get(GameState.active_mission_id, GameData.missions[0])
		layer_num = int(mission_data.get("layer", 1))

	if backdrop != null:
		backdrop.configure("layer1" if layer_num == 1 else "layer2")

	AudioManager.play_music(mission_data.get("music", "layer1_ruins"))

	neil_max_hp = GameState.get_max_hp()
	neil_hp = neil_max_hp
	hellfire = 0.0
	waves = mission_data.get("waves", [["hellrat"]])
	current_wave = 0
	enemies.clear()
	projectiles.clear()
	sparks.clear()
	shock_rings.clear()
	smoke_puffs.clear()
	slash_arcs.clear()
	floaters.clear()
	earned_hc = 0
	earned_xp = 0
	earned_mats.clear()
	mission_elapsed = 0.0
	total_damage_taken = 0
	total_damage_dealt = 0
	parries_landed = 0
	dodges_triggered = 0
	heals_used = 0

	# Spawn Neil & optional Socia
	neil_rig = CharacterRig.new()
	neil_rig.rig_type = "neil"
	neil_rig.facing = 1
	neil_rig.position = Vector2(NEIL_BASE_X, GROUND_Y)
	neil_rig.weapon_visual = GameData.get_weapon(GameState.equipped_weapon).get("visual", "none")
	neil_rig.armor_visual = GameData.get_armor(GameState.equipped_armor).get("visual", "jeans_only")
	add_child(neil_rig)

	if GameState.socia_joined:
		socia_rig = CharacterRig.new()
		socia_rig.rig_type = "socia"
		socia_rig.facing = 1
		socia_rig.position = Vector2(NEIL_BASE_X + SOCIA_OFFSET_X, GROUND_Y)
		add_child(socia_rig)

	mission_title_label.text = "%s — %s" % [mission_data["display_title"], mission_data["subtitle"]]
	raid_def_label.visible = is_raid
	_update_skill_visibility()

	var pre_cs: String = mission_data.get("pre_cutscene", "")
	if pre_cs != "" and not GameState.seen_cutscenes.has(pre_cs) and request_cutscene.get_connections().size() > 0:
		waiting_cutscene = true
		active = false
		request_cutscene.emit(pre_cs)
	else:
		_begin_combat()


func on_cutscene_completed() -> void:
	if waiting_cutscene:
		waiting_cutscene = false
		if not combat_ended:
			_begin_combat()
		else:
			_show_result_modal(true)


func _begin_combat() -> void:
	active = true
	_spawn_wave(0)


func _spawn_wave(idx: int) -> void:
	current_wave = idx
	var list: Array = waves[idx]
	var scale_mult: float = float(mission_data.get("scale_mult", 1.0))
	wave_banner_text = "WAVE %d / %d" % [idx + 1, waves.size()]
	if bool(mission_data.get("is_boss", false)) and idx == waves.size() - 1:
		wave_banner_text = "BOSS ENCOUNTER!"
	wave_banner_timer = 1.35

	for i in range(list.size()):
		var eid: String = list[i]
		var tmpl: Dictionary = GameData.ENEMIES[eid]
		var rig := CharacterRig.new()
		rig.rig_type = eid
		rig.facing = -1
		var sc: float = float(tmpl.get("scale", 1.0))
		rig.scale = Vector2(sc, sc)
		var spawn_x := VIEW_W - 40.0 + float(i) * 112.0
		rig.position = Vector2(spawn_x, GROUND_Y)
		add_child(rig)

		var max_hp := int(float(tmpl["hp"]) * scale_mult)
		var atk := int(float(tmpl["atk"]) * (0.85 + scale_mult * 0.35))
		var is_magic_mob := eid in ["hell_gull", "ash_hound", "gothic_gargoyle", "spire_warden", "alpha_wolf"]
		enemies.append({
			"id": eid,
			"name": tmpl["name"],
			"rig": rig,
			"x": spawn_x,
			"hp": max_hp,
			"max_hp": max_hp,
			"atk": atk,
			"is_magic": is_magic_mob,
			"speed": float(tmpl["speed"]),
			"range": float(tmpl["range"]),
			"atk_cd": float(tmpl["atk_cd"]),
			"atk_timer": randf_range(0.45, 1.0),
			"telegraph_dur": float(tmpl["telegraph"]),
			"telegraph_timer": 0.0,
			"stagger_timer": 0.0,
			"flying": bool(tmpl.get("flying", false)),
			"boss": bool(tmpl.get("boss", false)),
			"xp": int(float(tmpl["xp"]) * (0.65 + scale_mult * 0.22)),
			"hc": int(float(tmpl["hc"]) * (0.65 + scale_mult * 0.22)),
			"drops": tmpl.get("drops", [])
		})


func _process(delta: float) -> void:
	if xp_anim_active:
		_tick_xp_bar_anim(delta)

	if hitstop_timer > 0.0:
		hitstop_timer -= delta
		queue_redraw()
		return

	impact_zoom = lerpf(impact_zoom, 1.0, minf(1.0, delta * 12.0))
	flash_alpha = maxf(0.0, flash_alpha - delta * 4.5)
	var shake_off := Vector2.ZERO
	if shake_timer > 0.0:
		shake_timer = maxf(0.0, shake_timer - delta)
		shake_off = Vector2(randf_range(-shake_strength, shake_strength), randf_range(-shake_strength, shake_strength))
	scale = Vector2(impact_zoom, impact_zoom)
	var zoom_center := Vector2(VIEW_W * 0.42, GROUND_Y - 70.0)
	position = zoom_center * (1.0 - impact_zoom) + shake_off

	if wave_banner_timer > 0.0:
		wave_banner_timer -= delta

	_update_vfx(delta)

	if not active or combat_ended:
		queue_redraw()
		return

	mission_elapsed += delta

	# Tick cooldowns
	cd_dash = maxf(0.0, cd_dash - delta)
	cd_flurry = maxf(0.0, cd_flurry - delta)
	cd_stomp = maxf(0.0, cd_stomp - delta)
	cd_parry = maxf(0.0, cd_parry - delta)
	cd_socia = maxf(0.0, cd_socia - delta)
	cd_bomb = maxf(0.0, cd_bomb - delta)
	cd_heal = maxf(0.0, cd_heal - delta)
	if parry_active_timer > 0.0:
		parry_active_timer = maxf(0.0, parry_active_timer - delta)

	# Tick staggered Flurry Kick multi-hits!
	if flurry_hits_left > 0:
		flurry_hit_timer -= delta
		if flurry_hit_timer <= 0.0:
			flurry_hit_timer = 0.095
			flurry_hits_left -= 1
			_resolve_flurry_single_hit(flurry_hits_left == 0)

	# Stomp jump arc + fiery trail
	if stomp_air_timer > 0.0:
		stomp_air_timer = maxf(0.0, stomp_air_timer - delta)
		var p := 1.0 - (stomp_air_timer / 0.44)
		neil_rig.jump_height = sin(p * PI) * 155.0
		if randf() < 0.65:
			_spawn_sparks(Vector2(NEIL_BASE_X, GROUND_Y - 30.0 - neil_rig.jump_height), HellTheme.COL_CRIMSON_BRIGHT, 2, 110.0)
		if stomp_air_timer <= 0.0 and stomp_pending_hit:
			stomp_pending_hit = false
			neil_rig.jump_height = 0.0
			_resolve_stomp_impact()
	else:
		neil_rig.jump_height = 0.0

	# Check closest enemy distance
	var neil_x := NEIL_BASE_X + dash_offset_x
	var closest_dist := 9999.0
	var closest_idx := -1
	for i in range(enemies.size()):
		var dist: float = float(enemies[i]["x"]) - neil_x
		if dist < closest_dist:
			closest_dist = dist
			closest_idx = i

	# TRUE DASH-PUNCH CHARGE ACCELERATION!
	if dash_charge_timer > 0.0:
		dash_charge_timer = maxf(0.0, dash_charge_timer - delta)
		dash_offset_x = lerpf(dash_offset_x, 78.0, delta * 14.0)
		var dash_speed := 780.0  # 4x sprint speed — rockets straight into the pack!
		scroll_x += dash_speed * delta
		for e in enemies:
			e["x"] = float(e["x"]) - dash_speed * delta
		# Continuous blazing speed streaks & sparks while dashing!
		if randf() < 0.85:
			_spawn_sparks(Vector2(neil_x - 28.0, GROUND_Y - randf_range(24.0, 95.0)), HellTheme.COL_EMBER, 2, 240.0, Vector2(-1.0, 0.0))
			_spawn_smoke(Vector2(neil_x - 36.0, GROUND_Y - 8.0), Color(0.95, 0.55, 0.22, 0.45), 14.0)
		# Re-check distance after surge
		closest_dist = 9999.0
		closest_idx = -1
		for i in range(enemies.size()):
			var d2: float = float(enemies[i]["x"]) - neil_x
			if d2 < closest_dist:
				closest_dist = d2
				closest_idx = i
		if (closest_idx != -1 and closest_dist <= 125.0) or dash_charge_timer <= 0.0:
			dash_charge_timer = 0.0
			if not dash_hit_done:
				dash_hit_done = true
				_resolve_dash_punch_impact()
	else:
		dash_offset_x = lerpf(dash_offset_x, 0.0, delta * 9.0)
		var engaged := (closest_idx != -1 and closest_dist <= 118.0)
		if not engaged:
			var run_spd := 210.0
			scroll_x += run_spd * delta
			for e in enemies:
				e["x"] = float(e["x"]) - run_spd * delta
			neil_rig.run_speed_mult = 1.0
			if neil_rig.state_timer <= 0.0:
				neil_rig.anim_state = "run"
			if socia_rig != null and socia_rig.state_timer <= 0.0:
				socia_rig.anim_state = "run"
			# Footstep asphalt dust puffs synced to sprint stride!
			footstep_timer -= delta
			if footstep_timer <= 0.0:
				footstep_timer = 0.22
				_spawn_smoke(Vector2(NEIL_BASE_X - 18.0, GROUND_Y - 4.0), Color(0.55, 0.48, 0.52, 0.42), 11.0)
				if vfx_mgr != null:
					vfx_mgr.spawn_footstep_dust(Vector2(NEIL_BASE_X - 18.0, GROUND_Y - 2.0))
		else:
			if neil_rig.state_timer <= 0.0:
				neil_rig.anim_state = "idle"
			if socia_rig != null and socia_rig.state_timer <= 0.0:
				socia_rig.anim_state = "idle"

			auto_atk_timer -= delta
			if auto_atk_timer <= 0.0 and stomp_air_timer <= 0.0 and parry_active_timer <= 0.0 and flurry_hits_left <= 0:
				auto_atk_timer = 0.74
				_do_regular_punch(closest_idx)

	neil_rig.position = Vector2(neil_x, GROUND_Y)
	neil_rig.hellfire_aura = (hellfire >= 100.0)
	if hellfire >= 100.0 and randf() < 0.35:
		_spawn_sparks(Vector2(neil_x + randf_range(-28, 28), GROUND_Y - randf_range(12, 90)), HellTheme.COL_EMBER, 1, 80.0, Vector2(0.0, -1.0))

	if socia_rig != null:
		socia_rig.position = Vector2(lerpf(socia_rig.position.x, NEIL_BASE_X + SOCIA_OFFSET_X, delta * 6.0), GROUND_Y)
		if enemies.size() > 0:
			socia_passive_timer -= delta
			if socia_passive_timer <= 0.0:
				socia_passive_timer = 2.9
				var bolt_dmg := int((float(GameState.get_attack()) * 0.55) * GameState.get_magic_mult())
				_fire_projectile(socia_rig.position + Vector2(24, -54), 560.0, bolt_dmg, Color(0.98, 0.82, 0.36), false, 0.0)
				socia_rig.set_anim("attack", 0.25)

	if is_raid:
		var wt_lv := int(GameState.buildings.get("watchtower", 0))
		if wt_lv > 0 and enemies.size() > 0:
			watchtower_timer -= delta
			if watchtower_timer <= 0.0:
				watchtower_timer = maxf(1.2, 2.8 - float(wt_lv) * 0.55)
				var bolt_dmg := 28 + wt_lv * 24
				_fire_projectile(Vector2(115, GROUND_Y - 150), 600.0, bolt_dmg, Color(1.0, 0.48, 0.16), false, 0.0)

	_update_enemies(delta, neil_x)
	_update_projectiles(delta)
	_update_hud()
	queue_redraw()


func _update_enemies(delta: float, neil_x: float) -> void:
	var any_telegraph := false
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var rig: CharacterRig = e["rig"]
		if float(e["stagger_timer"]) > 0.0:
			e["stagger_timer"] = maxf(0.0, float(e["stagger_timer"]) - delta)
			rig.is_staggered = true
			rig.telegraph_ratio = 0.0
			rig.position = Vector2(float(e["x"]), GROUND_Y)
			continue
		rig.is_staggered = false

		var dist: float = float(e["x"]) - neil_x
		var atk_range: float = float(e["range"])
		if dist > atk_range:
			e["x"] = float(e["x"]) - float(e["speed"]) * delta
			if rig.state_timer <= 0.0:
				rig.anim_state = "run"
		else:
			if float(e["telegraph_timer"]) > 0.0:
				any_telegraph = true
				e["telegraph_timer"] = float(e["telegraph_timer"]) - delta
				var ratio := 1.0 - clampf(float(e["telegraph_timer"]) / float(e["telegraph_dur"]), 0.0, 1.0)
				rig.telegraph_ratio = ratio
				if float(e["telegraph_timer"]) <= 0.0:
					rig.telegraph_ratio = 0.0
					_resolve_enemy_attack(i)
			else:
				rig.telegraph_ratio = 0.0
				e["atk_timer"] = float(e["atk_timer"]) - delta
				if float(e["atk_timer"]) <= 0.0:
					e["telegraph_timer"] = float(e["telegraph_dur"])
					e["atk_timer"] = float(e["atk_cd"])
					AudioManager.play_sfx("enemy_telegraph", 0.06, -5.0)
					any_telegraph = true
		rig.position = Vector2(float(e["x"]), GROUND_Y)

	parry_prompt_label.visible = any_telegraph and cd_parry <= 0.0


func _resolve_enemy_attack(idx: int) -> void:
	if idx < 0 or idx >= enemies.size():
		return
	var e: Dictionary = enemies[idx]
	var rig: CharacterRig = e["rig"]
	rig.set_anim("attack", 0.34)

	# 1. TIMED PARRY CHECK!
	if parry_active_timer > 0.0:
		parries_landed += 1
		AudioManager.play_sfx("parry_clang", 0.04, 2.0)
		hitstop_timer = 0.095
		_add_shake(0.24, 11.0)
		_add_impact_juice(1.048, HellTheme.COL_GOLD, 0.24)
		e["stagger_timer"] = 1.75
		hellfire = minf(100.0, hellfire + 35.0)
		var counter_dmg := int((float(GameState.get_attack()) * 1.35 + float(GameState.get_magic_attack()) * 0.75) * GameState.get_magic_mult())
		var p_pos := Vector2(NEIL_BASE_X + 36, GROUND_Y - 64)
		_spawn_shock_ring(p_pos, 18.0, 140.0, HellTheme.COL_GOLD, 7.0, 0.32)
		_spawn_shock_ring(p_pos, 10.0, 92.0, HellTheme.COL_CRIMSON_BRIGHT, 5.0, 0.25)
		_spawn_sparks(p_pos, HellTheme.COL_GOLD, 26, 360.0)
		if vfx_mgr != null:
			vfx_mgr.spawn_parry_clang(p_pos)
		_spawn_floater(Vector2(NEIL_BASE_X, GROUND_Y - 125), "PARRY! +35 HF", HellTheme.COL_GOLD, 25)
		_damage_enemy(idx, counter_dmg, true, "COUNTER ")
		if hellfire >= 100.0:
			AudioManager.play_sfx("hellfire_burst", 0.03)
			_spawn_shock_ring(Vector2(NEIL_BASE_X, GROUND_Y - 64), 20.0, 165.0, HellTheme.COL_EMBER, 8.0, 0.38)
			_spawn_floater(Vector2(NEIL_BASE_X, GROUND_Y - 158), "HELLFIRE OVERDRIVE READY!", HellTheme.COL_CRIMSON_BRIGHT, 22)
		return

	# 2. AGILITY DODGE CHECK!
	if randf() < GameState.get_dodge_chance():
		dodges_triggered += 1
		neil_rig.set_anim("dodge", 0.26)
		AudioManager.play_sfx("ui_click", 0.15)
		_spawn_sparks(Vector2(NEIL_BASE_X, GROUND_Y - 58), HellTheme.COL_XP_CYAN, 10, 200.0)
		_spawn_floater(Vector2(NEIL_BASE_X, GROUND_Y - 115), "DODGE!", HellTheme.COL_XP_CYAN, 22)
		return

	# 3. Barricade absorption during Layer 2 Base Raids
	var raw_dmg: int = int(e["atk"])
	if is_raid and barricade_hp > 0:
		var absorbed := mini(barricade_hp, int(raw_dmg * 0.75))
		barricade_hp -= absorbed
		raw_dmg -= absorbed
		var thorn_dmg := 14 + int(GameState.buildings.get("spiked_barricade", 0)) * 12
		_damage_enemy(idx, thorn_dmg, false, "SPIKES ")

	# 4. Physical DEF vs INT Magic DEF mitigation!
	var mit := GameState.get_magic_defense() if bool(e.get("is_magic", false)) else GameState.get_defense()
	var final_dmg := maxi(2, raw_dmg - mit)
	neil_hp = maxi(0, neil_hp - final_dmg)
	total_damage_taken += final_dmg
	neil_rig.flash_white = 1.0
	neil_rig.set_anim("hurt", 0.24)
	AudioManager.play_sfx("player_hurt", 0.08)
	_add_shake(0.14, 6.5)
	_spawn_sparks(Vector2(NEIL_BASE_X, GROUND_Y - 56), HellTheme.COL_CRIMSON_BRIGHT, 12, 220.0)
	_spawn_floater(Vector2(NEIL_BASE_X, GROUND_Y - 98), "-%d" % final_dmg, HellTheme.COL_CRIMSON_BRIGHT, 22)

	if neil_hp <= 0:
		_end_combat(false)


# ---------------- PLAYER SKILLS & INPUT ----------------

func _unhandled_input(event: InputEvent) -> void:
	if not active or combat_ended:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				use_dash_punch()
			KEY_2:
				use_flurry_kick()
			KEY_3:
				use_stomp()
			KEY_SPACE:
				use_parry()
			KEY_Q:
				use_socia_assist()
			KEY_E:
				use_bomb()
			KEY_R:
				use_heal()


func _consume_overdrive() -> float:
	if hellfire >= 100.0:
		hellfire = 0.0
		AudioManager.play_sfx("hellfire_burst", 0.05)
		var c := neil_rig.position + Vector2(20, -56)
		_spawn_shock_ring(c, 24.0, 210.0, HellTheme.COL_CRIMSON_BRIGHT, 9.0, 0.42)
		_spawn_sparks(c, HellTheme.COL_EMBER, 34, 380.0)
		if vfx_mgr != null:
			vfx_mgr.spawn_stomp_eruption(c)
		_spawn_floater(neil_rig.position + Vector2(0, -140), "INFERNAL OVERDRIVE x2!", HellTheme.COL_EMBER, 24)
		return 2.0 * GameState.get_magic_mult()
	return 1.0


func _do_regular_punch(target_idx: int) -> void:
	neil_rig.set_anim("attack", 0.24)
	AudioManager.play_sfx("punch", 0.1)
	var is_crit := randf() < GameState.get_crit_chance()
	var dmg := int(float(GameState.get_attack()) * (GameState.get_crit_multiplier() if is_crit else 1.0))
	if is_crit:
		_add_impact_juice(1.022, HellTheme.COL_GOLD, 0.10)
	hellfire = minf(100.0, hellfire + 6.5)
	_damage_enemy(target_idx, dmg, is_crit)


func use_dash_punch() -> void:
	if not active or cd_dash > 0.0 or stomp_air_timer > 0.0 or dash_charge_timer > 0.0:
		return
	cd_dash = MAX_CD_DASH
	dash_mult = _consume_overdrive()
	dash_charge_timer = 0.52
	dash_hit_done = false
	neil_rig.set_anim("dash_punch", 0.56)
	AudioManager.play_sfx("dash_punch", 0.06)
	_spawn_shock_ring(Vector2(NEIL_BASE_X, GROUND_Y - 54), 12.0, 88.0, HellTheme.COL_EMBER, 5.5, 0.24)
	_spawn_sparks(Vector2(NEIL_BASE_X - 18, GROUND_Y - 54), HellTheme.COL_EMBER, 18, 280.0, Vector2(-1.0, 0.0))
	if vfx_mgr != null:
		vfx_mgr.spawn_dash_fire(Vector2(NEIL_BASE_X - 24, GROUND_Y - 54))


func _resolve_dash_punch_impact() -> void:
	hitstop_timer = 0.06
	_add_shake(0.22, 11.0)
	_add_impact_juice(1.042, HellTheme.COL_EMBER, 0.20)
	var impact_pos := Vector2(NEIL_BASE_X + dash_offset_x + 48.0, GROUND_Y - 58.0)
	_spawn_shock_ring(impact_pos, 16.0, 155.0, HellTheme.COL_EMBER, 8.0, 0.30)
	_spawn_shock_ring(impact_pos, 10.0, 100.0, HellTheme.COL_GOLD, 4.5, 0.22)
	_spawn_sparks(impact_pos, HellTheme.COL_EMBER, 30, 390.0, Vector2(0.7, -0.3))
	_spawn_smoke(Vector2(impact_pos.x, GROUND_Y - 12.0), Color(0.95, 0.45, 0.16, 0.55), 24.0)
	if vfx_mgr != null:
		vfx_mgr.spawn_dash_fire(impact_pos - Vector2(46.0, 0.0))
		vfx_mgr.spawn_hit_sparks(impact_pos, HellTheme.COL_EMBER, true)

	var base_dmg := float(GameState.get_attack()) * 2.15 * dash_mult
	var hit_any := false
	for i in range(enemies.size() - 1, -1, -1):
		if float(enemies[i]["x"]) - NEIL_BASE_X <= 265.0:
			enemies[i]["x"] = float(enemies[i]["x"]) + 62.0
			var is_crit := dash_mult > 1.0 or randf() < GameState.get_crit_chance()
			var dmg := int(base_dmg * (GameState.get_crit_multiplier() if is_crit else 1.0))
			_damage_enemy(i, dmg, is_crit)
			hit_any = true
	if not hit_any:
		_spawn_floater(neil_rig.position + Vector2(36, -98), "SURGE!", HellTheme.COL_EMBER, 20)


func use_flurry_kick() -> void:
	if not active or cd_flurry > 0.0 or stomp_air_timer > 0.0 or flurry_hits_left > 0:
		return
	cd_flurry = MAX_CD_FLURRY
	flurry_mult = _consume_overdrive()
	flurry_hits_left = 4
	flurry_hit_timer = 0.01
	neil_rig.set_anim("flurry_kick", 0.48)
	AudioManager.play_sfx("flurry_kick", 0.05)


func _resolve_flurry_single_hit(is_finisher: bool) -> void:
	_add_shake(0.10 if not is_finisher else 0.20, 5.0 if not is_finisher else 10.0)
	var kick_pos := Vector2(NEIL_BASE_X + 74.0, GROUND_Y - randf_range(34.0, 82.0))
	var col := HellTheme.COL_CRIMSON_BRIGHT if is_finisher else HellTheme.COL_GOLD
	_spawn_sparks(kick_pos, col, 16 if is_finisher else 10, 320.0, Vector2(0.8, -0.2))
	if vfx_mgr != null:
		vfx_mgr.spawn_flurry_slash(kick_pos, is_finisher)
	if is_finisher:
		_add_impact_juice(1.036, HellTheme.COL_CRIMSON_BRIGHT, 0.17)
		_spawn_shock_ring(kick_pos, 14.0, 125.0, HellTheme.COL_CRIMSON_BRIGHT, 6.5, 0.28)

	var base_hit := float(GameState.get_attack()) * (1.05 if is_finisher else 0.65) * flurry_mult
	for i in range(enemies.size() - 1, -1, -1):
		if float(enemies[i]["x"]) - NEIL_BASE_X <= 195.0:
			var is_crit := is_finisher or randf() < GameState.get_crit_chance()
			var per_hit := int(base_hit * (GameState.get_crit_multiplier() if is_crit else 1.0))
			_damage_enemy(i, per_hit, is_crit)
			if is_finisher and i < enemies.size():
				enemies[i]["x"] = float(enemies[i]["x"]) + 38.0
			break


func use_stomp() -> void:
	if not active or cd_stomp > 0.0 or stomp_air_timer > 0.0:
		return
	cd_stomp = MAX_CD_STOMP
	neil_rig.set_anim("stomp", 0.52)
	stomp_air_timer = 0.44
	stomp_pending_hit = true
	_spawn_smoke(Vector2(NEIL_BASE_X, GROUND_Y - 6.0), Color(0.75, 0.65, 0.70, 0.55), 22.0)


func _resolve_stomp_impact() -> void:
	var mult := _consume_overdrive()
	AudioManager.play_sfx("stomp", 0.05)
	_add_shake(0.32, 14.0)
	_add_impact_juice(1.056, HellTheme.COL_EMBER, 0.26)
	hitstop_timer = 0.065

	# Full Stomp Shockwave + GPU Volcanic Ground Eruption!
	var center := Vector2(NEIL_BASE_X + 54.0, GROUND_Y - 8.0)
	_spawn_shock_ring(center, 22.0, 285.0, HellTheme.COL_CRIMSON_BRIGHT, 9.0, 0.42, true)
	_spawn_shock_ring(center, 14.0, 195.0, HellTheme.COL_GOLD, 6.0, 0.34, true)
	_spawn_sparks(center, HellTheme.COL_EMBER, 38, 420.0, Vector2(0.0, -1.0))
	if vfx_mgr != null:
		vfx_mgr.spawn_stomp_eruption(center)
	for px in [-90.0, -30.0, 35.0, 100.0, 170.0]:
		_spawn_smoke(Vector2(center.x + px, GROUND_Y - 12.0), Color(1.0, 0.32, 0.14, 0.72), 28.0, true)

	var dmg := int(float(GameState.get_attack()) * 2.40 * mult)
	for i in range(enemies.size() - 1, -1, -1):
		if float(enemies[i]["x"]) - NEIL_BASE_X <= 330.0:
			enemies[i]["stagger_timer"] = maxf(float(enemies[i]["stagger_timer"]), 0.90)
			_damage_enemy(i, dmg, true)


func use_parry() -> void:
	if not active or cd_parry > 0.0:
		return
	cd_parry = MAX_CD_PARRY
	parry_active_timer = 0.42
	neil_rig.set_anim("parry", 0.38)
	AudioManager.play_sfx("ui_click", 0.05)
	_spawn_shock_ring(Vector2(NEIL_BASE_X + 26.0, GROUND_Y - 62.0), 16.0, 68.0, HellTheme.COL_GOLD, 4.0, 0.22)


func use_socia_assist() -> void:
	if not active or not GameState.socia_joined or cd_socia > 0.0:
		return
	cd_socia = MAX_CD_SOCIA
	AudioManager.play_sfx("socia_assist", 0.05)
	_add_impact_juice(1.038, Color(0.98, 0.24, 0.40), 0.18)
	if socia_rig != null:
		socia_rig.position.x = NEIL_BASE_X + 78.0
		socia_rig.set_anim("attack", 0.42)
	var slash_p := Vector2(NEIL_BASE_X + 110.0, GROUND_Y - 64.0)
	_spawn_sparks(slash_p, Color(0.98, 0.30, 0.42), 26, 340.0)
	if vfx_mgr != null:
		vfx_mgr.spawn_socia_cross(slash_p)
	var dmg := int((float(GameState.get_attack()) * 1.9 + float(GameState.get_magic_attack()) * 1.1) * GameState.get_magic_mult())
	for i in range(enemies.size() - 1, -1, -1):
		if float(enemies[i]["x"]) - NEIL_BASE_X <= 320.0:
			_damage_enemy(i, dmg, true, "SOCIA ")
	var heal_amt := int(float(neil_max_hp) * 0.16)
	neil_hp = mini(neil_max_hp, neil_hp + heal_amt)
	_spawn_floater(neil_rig.position + Vector2(-10, -120), "SOCIA PATCH +%d" % heal_amt, HellTheme.COL_HP_GREEN, 19)


func use_bomb() -> void:
	if not active or cd_bomb > 0.0:
		return
	if int(GameState.buildings.get("bomb_workshop", 0)) <= 0:
		return
	if not GameState.consume_equipped_bomb():
		_spawn_floater(neil_rig.position + Vector2(0, -108), "NO BOMBS! Buy from Krag!", HellTheme.COL_TEXT_DIM, 18)
		return
	cd_bomb = MAX_CD_BOMB
	var bomb := GameData.get_bomb(GameState.equipped_bomb)
	var shed_bonus := 1.0 + float(int(GameState.buildings.get("bomb_workshop", 1)) - 1) * 0.25
	var dmg := int(float(bomb["dmg"]) * shed_bonus * GameState.get_magic_mult())
	_fire_projectile(
		neil_rig.position + Vector2(24, -74),
		430.0,
		dmg,
		bomb["color"],
		true,
		float(bomb["radius"])
	)
	neil_rig.set_anim("attack", 0.22)


func use_heal() -> void:
	if not active or cd_heal > 0.0 or neil_hp >= neil_max_hp:
		return
	cd_heal = GameState.get_heal_cooldown()
	heals_used += 1
	var amt := GameState.get_heal_amount()
	neil_hp = mini(neil_max_hp, neil_hp + amt)
	AudioManager.play_sfx("potion_drink", 0.04)
	_spawn_shock_ring(neil_rig.position + Vector2(0, -56), 14.0, 95.0, HellTheme.COL_HP_GREEN, 5.0, 0.34)
	_spawn_sparks(neil_rig.position + Vector2(0, -48), HellTheme.COL_HP_GREEN, 20, 210.0, Vector2(0.0, -1.0))
	if vfx_mgr != null:
		vfx_mgr.spawn_heal_aura(neil_rig.position + Vector2(0, -40))
	_spawn_floater(neil_rig.position + Vector2(0, -112), "+%d HP" % amt, HellTheme.COL_HP_GREEN, 22)


# ---------------- DAMAGE, PROJECTILES & LOOT ----------------

func _fire_projectile(start: Vector2, vx: float, dmg: int, col: Color, is_bomb: bool, radius: float) -> void:
	projectiles.append({
		"pos": start,
		"vel": Vector2(vx, -250.0 if is_bomb else 0.0),
		"dmg": dmg,
		"col": col,
		"is_bomb": is_bomb,
		"radius": radius,
		"life": 2.4
	})


func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		p["life"] = float(p["life"]) - delta
		var vel: Vector2 = p["vel"]
		if bool(p["is_bomb"]):
			vel.y += 660.0 * delta
			p["vel"] = vel
			if randf() < 0.7:
				_spawn_sparks(p["pos"], HellTheme.COL_GOLD, 1, 90.0)
		var pos: Vector2 = p["pos"] + vel * delta
		p["pos"] = pos

		var detonated := false
		if bool(p["is_bomb"]):
			if pos.y >= GROUND_Y - 12.0:
				detonated = true
			else:
				for e in enemies:
					if absf(float(e["x"]) - pos.x) < 42.0 and pos.y > GROUND_Y - 96.0:
						detonated = true
						break
			if detonated:
				AudioManager.play_sfx("bomb_explode", 0.06)
				_add_shake(0.36, 16.0)
				_add_impact_juice(1.06, HellTheme.COL_EMBER, 0.28)
				var rad: float = float(p["radius"])
				_spawn_shock_ring(pos, 20.0, rad, p["col"], 10.0, 0.42)
				_spawn_shock_ring(pos, 12.0, rad * 0.65, HellTheme.COL_GOLD, 6.0, 0.30)
				_spawn_sparks(pos, p["col"], 42, 460.0)
				if vfx_mgr != null:
					vfx_mgr.spawn_bomb_blast(pos, p["col"])
				for s in range(6):
					_spawn_smoke(pos + Vector2(randf_range(-40, 40), randf_range(-25, 10)), Color(0.22, 0.14, 0.16, 0.72), randf_range(26.0, 44.0))
				for j in range(enemies.size() - 1, -1, -1):
					if absf(float(enemies[j]["x"]) - pos.x) <= rad:
						enemies[j]["stagger_timer"] = 0.95
						_damage_enemy(j, int(p["dmg"]), true, "BOOM ")
				projectiles.remove_at(i)
				continue
		else:
			for j in range(enemies.size() - 1, -1, -1):
				if absf(float(enemies[j]["x"]) - pos.x) < 36.0:
					_damage_enemy(j, int(p["dmg"]), false)
					detonated = true
					break
			if detonated or float(p["life"]) <= 0.0 or pos.x > VIEW_W + 60.0:
				projectiles.remove_at(i)


func _damage_enemy(idx: int, dmg: int, is_crit: bool, prefix: String = "") -> void:
	if idx < 0 or idx >= enemies.size():
		return
	var e: Dictionary = enemies[idx]
	e["hp"] = int(e["hp"]) - dmg
	total_damage_dealt += dmg
	var rig: CharacterRig = e["rig"]
	rig.flash_white = 1.0
	AudioManager.play_sfx("enemy_hit", 0.12, -3.0)
	var hit_p := Vector2(float(e["x"]), GROUND_Y - 52.0)
	_spawn_sparks(hit_p, HellTheme.COL_GOLD if is_crit else HellTheme.COL_EMBER, 14 if is_crit else 8, 300.0 if is_crit else 210.0)
	if vfx_mgr != null:
		vfx_mgr.spawn_hit_sparks(hit_p, HellTheme.COL_GOLD if is_crit else HellTheme.COL_EMBER, is_crit)
	if is_crit:
		_spawn_shock_ring(hit_p, 8.0, 56.0, HellTheme.COL_GOLD, 3.5, 0.18)
	_spawn_floater(
		Vector2(float(e["x"]), GROUND_Y - 104),
		"%s%d%s" % [prefix, dmg, "!" if is_crit else ""],
		HellTheme.COL_GOLD if is_crit else Color.WHITE,
		24 if is_crit else 18
	)

	if int(e["hp"]) <= 0:
		_on_enemy_killed(idx)


func _on_enemy_killed(idx: int) -> void:
	var e: Dictionary = enemies[idx]
	var ex: float = float(e["x"])
	earned_hc += int(e["hc"])
	earned_xp += int(e["xp"])
	var death_p := Vector2(ex, GROUND_Y - 46.0)
	_spawn_shock_ring(death_p, 12.0, 82.0, HellTheme.COL_CRIMSON_BRIGHT, 5.0, 0.28)
	_spawn_sparks(death_p, HellTheme.COL_CRIMSON_BRIGHT, 22, 320.0)
	_spawn_smoke(death_p, Color(0.18, 0.08, 0.12, 0.65), 26.0)
	AudioManager.play_sfx("coin_hc", 0.08, -5.0)

	for drop in e["drops"]:
		var mat_id: String = drop[0]
		var chance: float = float(drop[1])
		if randf() <= chance:
			earned_mats[mat_id] = int(earned_mats.get(mat_id, 0)) + 1
			var m_name: String = GameData.MATERIALS[mat_id]["name"]
			_spawn_floater(Vector2(ex, GROUND_Y - 134), "+1 %s" % m_name, HellTheme.COL_TOXIC, 16)

	var rig: CharacterRig = e["rig"]
	rig.queue_free()
	enemies.remove_at(idx)

	if enemies.is_empty():
		if current_wave + 1 < waves.size():
			_spawn_wave(current_wave + 1)
		else:
			_end_combat(true)


func _end_combat(victory: bool) -> void:
	if combat_ended:
		return
	combat_ended = true
	active = false
	parry_prompt_label.visible = false

	# Snapshot pre-reward XP & level for smooth animated EXP bar!
	xp_anim_level = GameState.level
	xp_anim_cur = float(GameState.xp)

	if victory:
		var base_hc := earned_hc + int(mission_data.get("bonus_hc", 0))
		var base_xp := earned_xp + int(mission_data.get("bonus_xp", 0))

		var par_sec := float(mission_data.get("par_time", float(waves.size()) * 9.5))
		last_grade_result = GameData.evaluate_mission_grade(
			mission_elapsed, par_sec, total_damage_taken, neil_max_hp,
			total_damage_dealt, parries_landed, dodges_triggered, heals_used
		)
		var mult: float = float(last_grade_result["mult"])
		final_hc = int(round(float(base_hc) * mult))
		final_xp = int(round(float(base_xp) * mult))
		xp_anim_remaining = float(final_xp)

		GameState.add_hc(final_hc)
		GameState.add_xp(final_xp)
		for mat_id in earned_mats.keys():
			var mat_count := int(earned_mats[mat_id])
			if mult >= 2.25:
				mat_count += 1  # Bonus material drop on S / SS / SSS!
			earned_mats[mat_id] = mat_count
			GameState.add_material(mat_id, mat_count)

		if is_raid:
			GameState.complete_raid()
		else:
			GameState.complete_mission(mission_data["id"], str(last_grade_result["grade"]))

		var post_cs: String = mission_data.get("post_cutscene", "")
		if post_cs != "" and not GameState.seen_cutscenes.has(post_cs):
			waiting_cutscene = true
			request_cutscene.emit(post_cs)
			return
	else:
		last_grade_result = {"grade": "F", "mult": 1.0, "color": HellTheme.COL_IRON, "desc": "RETREATED", "score": 0, "dps": 0}
		final_hc = int(earned_hc / 2)
		final_xp = int(earned_xp / 2)
		xp_anim_remaining = float(final_xp)
		if final_hc > 0:
			GameState.add_hc(final_hc)
		if final_xp > 0:
			GameState.add_xp(final_xp)
		GameState.save_game()

	_show_result_modal(victory)


# ---------------- FULL PARTICLE & VFX ENGINE ----------------

func _add_shake(dur: float, strength: float) -> void:
	shake_timer = maxf(shake_timer, dur)
	shake_strength = maxf(shake_strength, strength)


func _add_impact_juice(zoom_amt: float, col: Color, alpha: float) -> void:
	impact_zoom = maxf(impact_zoom, zoom_amt)
	flash_color = col
	flash_alpha = maxf(flash_alpha, alpha)


func _spawn_sparks(pos: Vector2, col: Color, count: int, speed: float = 260.0, bias_dir: Vector2 = Vector2.ZERO) -> void:
	for i in range(count):
		var ang := randf() * TAU
		var dir := Vector2(cos(ang), sin(ang))
		if bias_dir != Vector2.ZERO:
			dir = (dir * 0.55 + bias_dir.normalized() * 0.85).normalized()
		var spd := randf_range(speed * 0.45, speed * 1.15)
		var life := randf_range(0.18, 0.46)
		sparks.append({
			"pos": pos,
			"vel": dir * spd + Vector2(0, -45.0),
			"col": col,
			"width": randf_range(2.5, 5.2),
			"life": life,
			"max_life": life
		})


func _spawn_shock_ring(pos: Vector2, r0: float, r1: float, col: Color, width: float, dur: float, flat_ground: bool = false) -> void:
	shock_rings.append({
		"pos": pos, "r0": r0, "r1": r1, "col": col,
		"width": width, "life": dur, "max_life": dur, "flat": flat_ground
	})


func _spawn_smoke(pos: Vector2, col: Color, size: float, is_flame_pillar: bool = false) -> void:
	smoke_puffs.append({
		"pos": pos,
		"vel": Vector2(randf_range(-28, 28), -160.0 if is_flame_pillar else randf_range(-48, -18)),
		"col": col,
		"size": size,
		"pillar": is_flame_pillar,
		"life": 0.42 if is_flame_pillar else 0.48,
		"max_life": 0.42 if is_flame_pillar else 0.48
	})


func _spawn_slash_arc(pos: Vector2, radius: float, col: Color) -> void:
	slash_arcs.append({
		"pos": pos, "radius": radius, "col": col,
		"rot": randf_range(-0.4, 0.4), "life": 0.20, "max_life": 0.20
	})


func _spawn_floater(pos: Vector2, text: String, col: Color, size: int = 18) -> void:
	floaters.append({"pos": pos, "text": text, "col": col, "size": size, "life": 0.95})


func _update_vfx(delta: float) -> void:
	for i in range(sparks.size() - 1, -1, -1):
		var s: Dictionary = sparks[i]
		s["life"] = float(s["life"]) - delta
		if float(s["life"]) <= 0.0:
			sparks.remove_at(i)
			continue
		var v: Vector2 = s["vel"]
		v.y += 520.0 * delta
		v *= 0.96
		s["vel"] = v
		s["pos"] = s["pos"] + v * delta

	for i in range(shock_rings.size() - 1, -1, -1):
		var r: Dictionary = shock_rings[i]
		r["life"] = float(r["life"]) - delta
		if float(r["life"]) <= 0.0:
			shock_rings.remove_at(i)

	for i in range(smoke_puffs.size() - 1, -1, -1):
		var m: Dictionary = smoke_puffs[i]
		m["life"] = float(m["life"]) - delta
		if float(m["life"]) <= 0.0:
			smoke_puffs.remove_at(i)
			continue
		m["pos"] = m["pos"] + m["vel"] * delta

	for i in range(slash_arcs.size() - 1, -1, -1):
		var a: Dictionary = slash_arcs[i]
		a["life"] = float(a["life"]) - delta
		if float(a["life"]) <= 0.0:
			slash_arcs.remove_at(i)

	for i in range(floaters.size() - 1, -1, -1):
		var f: Dictionary = floaters[i]
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			floaters.remove_at(i)
			continue
		f["pos"] = f["pos"] + Vector2(0, -52.0 * delta)


func _draw() -> void:
	if backdrop != null:
		backdrop.scroll_x = scroll_x

	var ground_col := Color(0.15, 0.12, 0.16) if layer_num == 1 else Color(0.13, 0.09, 0.12)
	var curb_col := Color(0.28, 0.23, 0.28) if layer_num == 1 else Color(0.36, 0.16, 0.18)
	draw_rect(Rect2(0, GROUND_Y - 12, VIEW_W, VIEW_H - GROUND_Y + 12), ground_col)
	draw_line(Vector2(0, GROUND_Y - 12), Vector2(VIEW_W, GROUND_Y - 12), curb_col, 4.0)

	var tile_w := 240.0
	var base_off := -fmod(scroll_x, tile_w)
	var glow_pulse := 0.55 + 0.45 * sin(mission_elapsed * 4.2)
	for k in range(-1, 8):
		var gx := base_off + float(k) * tile_w
		draw_rect(Rect2(gx + 30, GROUND_Y + 28, 84, 6), Color(0.65, 0.52, 0.22, 0.35))
		if layer_num == 1:
			draw_line(Vector2(gx + 150, GROUND_Y - 4), Vector2(gx + 185, GROUND_Y + 16), Color(1.0, 0.40, 0.14, 0.28 + glow_pulse * 0.38), 3.0)
		else:
			var sp := PackedVector2Array([Vector2(gx + 140, GROUND_Y - 12), Vector2(gx + 152, GROUND_Y - 54), Vector2(gx + 164, GROUND_Y - 12)])
			draw_colored_polygon(sp, Color(0.14, 0.10, 0.14))
			draw_line(Vector2(gx + 100, GROUND_Y + 4), Vector2(gx + 160, GROUND_Y + 18), Color(1.0, 0.42, 0.12, 0.45 + glow_pulse * 0.42), 3.5)

	if is_raid:
		var wt_lv := int(GameState.buildings.get("watchtower", 0))
		if wt_lv > 0:
			draw_rect(Rect2(88, GROUND_Y - 175, 48, 175), Color(0.18, 0.14, 0.20))
			draw_rect(Rect2(78, GROUND_Y - 190, 68, 22), HellTheme.COL_CRIMSON)
		if barricade_max_hp > 0 and barricade_hp > 0:
			draw_rect(Rect2(342, GROUND_Y - 64, 24, 64), Color(0.32, 0.24, 0.22))
			for sy in range(3):
				var y0 := GROUND_Y - 56 + sy * 18
				draw_line(Vector2(366, y0), Vector2(384, y0 - 6), Color(0.85, 0.80, 0.82), 4.0)

	# Smoke puffs & Flame pillars
	for m in smoke_puffs:
		var t := clampf(float(m["life"]) / float(m["max_life"]), 0.0, 1.0)
		var c: Color = m["col"]
		c.a *= t
		var sz := float(m["size"]) * (1.45 - t * 0.45)
		if bool(m["pillar"]):
			draw_rect(Rect2(m["pos"].x - sz * 0.45, m["pos"].y - sz * 1.4, sz * 0.9, sz * 1.8), c)
			draw_circle(m["pos"] + Vector2(0, -sz * 0.6), sz * 0.55, Color(1.0, 0.84, 0.32, c.a * 0.9))
		else:
			draw_circle(m["pos"], sz, c)

	# Expanding Shockwave Rings
	for r in shock_rings:
		var p := 1.0 - clampf(float(r["life"]) / float(r["max_life"]), 0.0, 1.0)
		var rad := lerpf(float(r["r0"]), float(r["r1"]), 1.0 - pow(1.0 - p, 2.0))
		var c: Color = r["col"]
		c.a = (1.0 - p) * 0.92
		if bool(r["flat"]):
			draw_set_transform(r["pos"], 0.0, Vector2(1.0, 0.32))
			draw_arc(Vector2.ZERO, rad, 0.0, TAU, 32, c, float(r["width"]) * (1.0 - p * 0.5))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_arc(r["pos"], rad, 0.0, TAU, 28, c, float(r["width"]) * (1.0 - p * 0.5))

	# Glowing Crescent Slash Arcs
	for a in slash_arcs:
		var t := clampf(float(a["life"]) / float(a["max_life"]), 0.0, 1.0)
		var c: Color = a["col"]
		c.a = t
		draw_arc(a["pos"], float(a["radius"]), -1.2 + float(a["rot"]), 1.1 + float(a["rot"]), 18, c, 9.0 * t)
		draw_arc(a["pos"], float(a["radius"]) * 0.88, -1.0 + float(a["rot"]), 0.9 + float(a["rot"]), 16, Color(1.0, 0.98, 0.85, t * 0.9), 4.0 * t)

	# Enemy HP bars
	for e in enemies:
		var ex: float = float(e["x"])
		var ratio := clampf(float(e["hp"]) / maxf(1.0, float(e["max_hp"])), 0.0, 1.0)
		var bar_w := 98.0 if bool(e["boss"]) else 58.0
		var by := GROUND_Y - (195.0 if bool(e["boss"]) else (165.0 if bool(e["flying"]) else 128.0))
		draw_rect(Rect2(ex - bar_w * 0.5 - 2, by - 2, bar_w + 4, 11), Color(0.05, 0.02, 0.05, 0.9))
		draw_rect(Rect2(ex - bar_w * 0.5, by, bar_w * ratio, 7), HellTheme.COL_CRIMSON_BRIGHT if bool(e["boss"]) else HellTheme.COL_EMBER)

	# Projectiles
	for p in projectiles:
		var pos: Vector2 = p["pos"]
		if bool(p["is_bomb"]):
			draw_circle(pos, 11.0, Color(0.14, 0.11, 0.14))
			draw_circle(pos, 7.5, p["col"])
			draw_circle(pos + Vector2(0, -11), 4.5, HellTheme.COL_GOLD)
		else:
			draw_line(pos - Vector2(18, 0), pos + Vector2(12, 0), p["col"], 5.0)
			draw_circle(pos + Vector2(12, 0), 4.0, Color.WHITE)

	# Velocity-stretched glowing sparks & embers
	for s in sparks:
		var t := clampf(float(s["life"]) / float(s["max_life"]), 0.0, 1.0)
		var c: Color = s["col"]
		c.a = t
		var pos: Vector2 = s["pos"]
		var tail: Vector2 = pos - s["vel"] * 0.045
		draw_line(tail, pos, c, float(s["width"]) * t, true)
		draw_circle(pos, float(s["width"]) * 0.55 * t, Color(1.0, 0.98, 0.85, t))

	# Floating combat text
	var font := ThemeDB.fallback_font
	for f in floaters:
		var alpha := clampf(float(f["life"]) / 0.95, 0.0, 1.0)
		var c: Color = f["col"]
		c.a = alpha
		draw_string(font, f["pos"] + Vector2(2, 2), f["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, int(f["size"]), Color(0, 0, 0, alpha * 0.85))
		draw_string(font, f["pos"], f["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, int(f["size"]), c)

	# Wave banner
	if wave_banner_timer > 0.0:
		var a := clampf(wave_banner_timer, 0.0, 1.0)
		draw_rect(Rect2(0, 210, VIEW_W, 56), Color(0.08, 0.02, 0.05, 0.72 * a))
		draw_string(font, Vector2(0, 249), wave_banner_text, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(1.0, 0.78, 0.25, a))

	# Subtle tactile impact screen flash
	if flash_alpha > 0.01:
		draw_rect(Rect2(-80, -80, VIEW_W + 160, VIEW_H + 160), Color(flash_color.r, flash_color.g, flash_color.b, flash_alpha))


# ---------------- SLEEK COMBAT HUD ----------------

func _build_hud() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root)

	# Top HUD bar
	var top_bar := PanelContainer.new()
	top_bar.anchor_left = 0.015
	top_bar.anchor_right = 0.985
	top_bar.anchor_top = 0.015
	top_bar.anchor_bottom = 0.155
	top_bar.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.09, 0.05, 0.08, 0.92), HellTheme.COL_CRIMSON, 2, 10, 14, 8))
	root.add_child(top_bar)

	var thbox := HBoxContainer.new()
	thbox.add_theme_constant_override("separation", 18)
	top_bar.add_child(thbox)

	# Left: HP & Hellfire bars
	var bars_box := VBoxContainer.new()
	bars_box.custom_minimum_size = Vector2(335, 0)
	bars_box.add_theme_constant_override("separation", 6)
	thbox.add_child(bars_box)

	var hp_row := HBoxContainer.new()
	bars_box.add_child(hp_row)
	hp_label = HellTheme.make_label("HP 115 / 115", 14, HellTheme.COL_TEXT)
	hp_label.custom_minimum_size = Vector2(122, 0)
	hp_row.add_child(hp_label)
	hp_bar = ProgressBar.new()
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size = Vector2(0, 20)
	HellTheme.style_progress_bar(hp_bar, HellTheme.COL_HP_GREEN)
	hp_row.add_child(hp_bar)

	var hf_row := HBoxContainer.new()
	bars_box.add_child(hf_row)
	hf_label = HellTheme.make_label("HELLFIRE 0%", 13, HellTheme.COL_EMBER)
	hf_label.custom_minimum_size = Vector2(122, 0)
	hf_row.add_child(hf_label)
	hf_bar = ProgressBar.new()
	hf_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hf_bar.show_percentage = false
	hf_bar.custom_minimum_size = Vector2(0, 16)
	HellTheme.style_progress_bar(hf_bar, HellTheme.COL_EMBER)
	hf_row.add_child(hf_bar)

	# Center: Mission Title + Visual Stage Progress Track
	var mid_box := VBoxContainer.new()
	mid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_box.add_theme_constant_override("separation", 4)
	thbox.add_child(mid_box)

	mission_title_label = HellTheme.make_label("Mission 1: Layer 1-1", 17, HellTheme.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	mid_box.add_child(mission_title_label)

	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 8)
	mid_box.add_child(prog_row)
	stage_label = HellTheme.make_label("Wave 1/6", 13, HellTheme.COL_TEXT_DIM)
	prog_row.add_child(stage_label)
	stage_bar = ProgressBar.new()
	stage_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_bar.show_percentage = false
	stage_bar.custom_minimum_size = Vector2(0, 14)
	HellTheme.style_progress_bar(stage_bar, HellTheme.COL_CRIMSON_BRIGHT)
	prog_row.add_child(stage_bar)
	prog_row.add_child(HellTheme.make_icon_rect(HellTheme.ICON_BOSS, 18))

	raid_def_label = HellTheme.make_label("Barricade HP: 0", 13, HellTheme.COL_TOXIC, HORIZONTAL_ALIGNMENT_CENTER)
	raid_def_label.visible = false
	mid_box.add_child(raid_def_label)

	# Right: HC Loot Pill + Elapsed Timer + Retreat
	var right_box := HBoxContainer.new()
	right_box.add_theme_constant_override("separation", 10)
	thbox.add_child(right_box)

	var hc_pill := HellTheme.make_icon_pill(HellTheme.ICON_HC, "0", HellTheme.COL_GOLD, 16)
	hc_loot_label = hc_pill.get_node("HBoxContainer/ValueLabel") if hc_pill.has_node("HBoxContainer/ValueLabel") else hc_pill.find_child("ValueLabel", true, false)
	TooltipManager.bind_currency(hc_pill, "hc")
	right_box.add_child(hc_pill)

	timer_label = HellTheme.make_label("00:00", 16, HellTheme.COL_TEXT_DIM)
	timer_label.custom_minimum_size = Vector2(56, 0)
	right_box.add_child(timer_label)

	var retreat_btn := Button.new()
	retreat_btn.text = "Retreat"
	HellTheme.style_button(retreat_btn, HellTheme.COL_IRON, Color(0.15, 0.08, 0.11))
	retreat_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		return_to_map.emit(false)
	)
	right_box.add_child(retreat_btn)

	# Parry timing callout
	parry_prompt_label = HellTheme.make_label("[SPACE] PARRY INCOMING!", 22, HellTheme.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	parry_prompt_label.anchor_left = 0.25
	parry_prompt_label.anchor_right = 0.75
	parry_prompt_label.anchor_top = 0.175
	parry_prompt_label.anchor_bottom = 0.235
	parry_prompt_label.visible = false
	root.add_child(parry_prompt_label)

	# Bottom Skill Deck
	var skill_dock := PanelContainer.new()
	skill_dock.anchor_left = 0.03
	skill_dock.anchor_right = 0.97
	skill_dock.anchor_top = 0.805
	skill_dock.anchor_bottom = 0.98
	skill_dock.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.08, 0.04, 0.07, 0.94), HellTheme.COL_CRIMSON, 2, 12, 12, 10))
	root.add_child(skill_dock)

	var s_row := HBoxContainer.new()
	s_row.alignment = BoxContainer.ALIGNMENT_CENTER
	s_row.add_theme_constant_override("separation", 10)
	skill_dock.add_child(s_row)

	var defs := [
		["dash", "[1] Dash-Punch", "Charge!", HellTheme.COL_EMBER, use_dash_punch],
		["flurry", "[2] Flurry Kick", "4x Combo", HellTheme.COL_CRIMSON_BRIGHT, use_flurry_kick],
		["stomp", "[3] Stomp", "AoE Slam", Color(0.88, 0.26, 0.42), use_stomp],
		["parry", "[SPACE] PARRY", "Counter", HellTheme.COL_GOLD, use_parry],
		["socia", "[Q] Socia Assist", "Slash+Heal", Color(0.95, 0.78, 0.36), use_socia_assist],
		["bomb", "[E] Throw Bomb", "Blast", Color(1.0, 0.42, 0.16), use_bomb],
		["heal", "[R] Heal Flask", "Recover", HellTheme.COL_HP_GREEN, use_heal]
	]

	for d in defs:
		var btn := Button.new()
		btn.text = "%s\n%s" % [d[1], d[2]]
		btn.custom_minimum_size = Vector2(154, 86)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 15)
		HellTheme.style_button(btn, d[3], Color(0.15, 0.07, 0.10))
		btn.pressed.connect(d[4])
		s_row.add_child(btn)
		skill_btns[d[0]] = {"btn": btn, "title": d[1], "sub": d[2]}


func _update_skill_visibility() -> void:
	skill_btns["socia"]["btn"].visible = GameState.socia_joined
	skill_btns["bomb"]["btn"].visible = int(GameState.buildings.get("bomb_workshop", 0)) > 0


func _update_hud() -> void:
	hp_bar.max_value = neil_max_hp
	hp_bar.value = neil_hp
	hp_label.text = "HP %d / %d" % [neil_hp, neil_max_hp]

	hf_bar.max_value = 100
	hf_bar.value = hellfire
	hf_label.text = "OVERDRIVE!" if hellfire >= 100.0 else "HELLFIRE %d%%" % int(hellfire)

	stage_bar.max_value = max(1, waves.size())
	stage_bar.value = current_wave + 1
	stage_label.text = "Wave %d / %d" % [current_wave + 1, waves.size()]
	if hc_loot_label != null:
		hc_loot_label.text = str(earned_hc)
	var mins := int(mission_elapsed / 60.0)
	var secs := int(fmod(mission_elapsed, 60.0))
	timer_label.text = "%02d:%02d" % [mins, secs]

	if is_raid:
		raid_def_label.text = "Barricade: %d/%d HP  |  Watchtower Lv.%d" % [
			barricade_hp, barricade_max_hp, int(GameState.buildings.get("watchtower", 0))
		]

	_set_btn_cd("dash", cd_dash)
	_set_btn_cd("flurry", cd_flurry)
	_set_btn_cd("stomp", cd_stomp)
	_set_btn_cd("parry", cd_parry)
	_set_btn_cd("socia", cd_socia)
	_set_btn_cd("heal", cd_heal)

	if skill_btns["bomb"]["btn"].visible:
		var b_count := GameState.get_bomb_count()
		var b_name: String = GameData.get_bomb(GameState.equipped_bomb)["name"]
		var btn: Button = skill_btns["bomb"]["btn"]
		btn.disabled = (cd_bomb > 0.0 or b_count <= 0)
		btn.text = "[E] %s (x%d)\n%s" % [b_name.split(" ")[0], b_count, "READY" if cd_bomb <= 0.0 else "%.1fs" % cd_bomb]


func _set_btn_cd(key: String, cd: float) -> void:
	var btn: Button = skill_btns[key]["btn"]
	var t_lbl: String = skill_btns[key]["title"]
	var sub_lbl: String = skill_btns[key]["sub"]
	if cd > 0.0:
		btn.disabled = true
		btn.text = "%s\n(%.1fs)" % [t_lbl, cd]
	else:
		btn.disabled = false
		btn.text = "%s\n%s" % [t_lbl, sub_lbl]


# ---------------- VISUAL VICTORY MODAL: GRADE STAMP + ANIMATED EXP + STAT ALLOCATOR ----------------

func _show_result_modal(victory: bool) -> void:
	if result_panel != null:
		result_panel.queue_free()

	var grade: String = str(last_grade_result.get("grade", "F"))
	var g_col: Color = last_grade_result.get("color", HellTheme.COL_GOLD)
	var mult: float = float(last_grade_result.get("mult", 1.0))

	result_panel = PanelContainer.new()
	result_panel.anchor_left = 0.14
	result_panel.anchor_right = 0.86
	result_panel.anchor_top = 0.08
	result_panel.anchor_bottom = 0.92
	result_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(
		Color(0.08, 0.04, 0.07, 0.98),
		g_col if victory else HellTheme.COL_CRIMSON,
		3, 14, 22, 16
	))
	ui_layer.add_child(result_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	result_panel.add_child(vbox)

	# Top Banner: Victory + Big Grade Stamp
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	vbox.add_child(top_row)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title_col)
	title_col.add_child(HellTheme.make_label(
		"MISSION CLEARED!" if victory else "DEFEATED — ESCAPED",
		28, g_col if victory else HellTheme.COL_CRIMSON_BRIGHT
	))
	title_col.add_child(HellTheme.make_label(mission_data["display_title"] + "  —  " + str(last_grade_result.get("desc", "")), 15, HellTheme.COL_TEXT_DIM))

	if victory:
		var grade_card := PanelContainer.new()
		grade_card.custom_minimum_size = Vector2(150, 74)
		grade_card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.14, 0.05, 0.09), g_col, 3, 10, 12, 6))
		top_row.add_child(grade_card)
		var gvb := VBoxContainer.new()
		gvb.alignment = BoxContainer.ALIGNMENT_CENTER
		grade_card.add_child(gvb)
		gvb.add_child(HellTheme.make_label(grade, 34, g_col, HORIZONTAL_ALIGNMENT_CENTER))
		gvb.add_child(HellTheme.make_label("x%.2f REWARDS" % mult, 12, HellTheme.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER))

	# 4 Compact Performance Chips
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	vbox.add_child(chips)
	var c_defs := [
		["TIME", "%ds / %ds" % [int(mission_elapsed), int(mission_data.get("par_time", 60.0))], HellTheme.COL_TEXT],
		["DMG TAKEN", str(total_damage_taken), HellTheme.COL_CRIMSON_BRIGHT if total_damage_taken > neil_max_hp / 2 else HellTheme.COL_HP_GREEN],
		["PARRIES / DODGES", "%d / %d" % [parries_landed, dodges_triggered], HellTheme.COL_GOLD],
		["AVG DPS", str(last_grade_result.get("dps", 0)), HellTheme.COL_EMBER]
	]
	for cd in c_defs:
		var chip := HellTheme.make_stat_chip(cd[0], cd[1], cd[2])
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chips.add_child(chip)

	# Reward Pills (HC Coin Icon + XP Crystal + Custom Material Icons with Tooltips!)
	var rew_row := HFlowContainer.new()
	rew_row.add_theme_constant_override("h_separation", 10)
	rew_row.add_theme_constant_override("v_separation", 6)
	vbox.add_child(rew_row)
	var hc_rew := HellTheme.make_icon_pill(HellTheme.ICON_HC, "+%d HC" % final_hc, HellTheme.COL_GOLD, 16)
	TooltipManager.bind_currency(hc_rew, "hc")
	rew_row.add_child(hc_rew)
	var xp_rew := HellTheme.make_icon_pill(HellTheme.ICON_XP, "+%d XP" % final_xp, HellTheme.COL_XP_CYAN, 16)
	TooltipManager.bind_currency(xp_rew, "xp")
	rew_row.add_child(xp_rew)
	for mat_id in earned_mats.keys():
		var m_info: Dictionary = GameData.MATERIALS[mat_id]
		var chip := HellTheme.make_material_chip(str(m_info.get("icon", "")), str(m_info["name"]), "x%d" % int(earned_mats[mat_id]), HellTheme.COL_TOXIC)
		TooltipManager.bind_material(chip, mat_id)
		rew_row.add_child(chip)

	# Animated Neil EXP Bar Card!
	var xp_card := PanelContainer.new()
	xp_card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.11, 0.06, 0.10), HellTheme.COL_XP_CYAN, 2, 8, 12, 8))
	vbox.add_child(xp_card)
	var xvb := VBoxContainer.new()
	xvb.add_theme_constant_override("separation", 5)
	xp_card.add_child(xvb)

	xp_anim_lbl = HellTheme.make_label("NEIL Lv.%d   —   EXP %d / %d" % [xp_anim_level, int(xp_anim_cur), GameState.xp_for_level(xp_anim_level)], 15, HellTheme.COL_XP_CYAN)
	xvb.add_child(xp_anim_lbl)
	xp_anim_bar = ProgressBar.new()
	xp_anim_bar.custom_minimum_size = Vector2(0, 22)
	xp_anim_bar.show_percentage = false
	xp_anim_bar.max_value = GameState.xp_for_level(xp_anim_level)
	xp_anim_bar.value = xp_anim_cur
	HellTheme.style_progress_bar(xp_anim_bar, HellTheme.COL_XP_CYAN)
	xvb.add_child(xp_anim_bar)
	xp_anim_active = (xp_anim_remaining > 0.0)

	# Inline Level-Up Stat Allocation Panel!
	stat_alloc_container = VBoxContainer.new()
	stat_alloc_container.add_theme_constant_override("separation", 6)
	stat_alloc_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(stat_alloc_container)
	_refresh_result_stat_allocator()

	# Bottom Buttons
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	var map_btn := Button.new()
	map_btn.text = "Return to Layer Map"
	map_btn.custom_minimum_size = Vector2(210, 46)
	HellTheme.style_button(map_btn, HellTheme.COL_CRIMSON)
	map_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		return_to_map.emit(false)
	)
	btn_row.add_child(map_btn)

	if GameState.layer2_unlocked:
		var base_btn := Button.new()
		base_btn.text = "Visit Sanctuary Base"
		base_btn.custom_minimum_size = Vector2(210, 46)
		HellTheme.style_button(base_btn, HellTheme.COL_EMBER)
		base_btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			return_to_map.emit(true)
		)
		btn_row.add_child(base_btn)


func _tick_xp_bar_anim(delta: float) -> void:
	if xp_anim_bar == null or not is_instance_valid(xp_anim_bar):
		xp_anim_active = false
		return
	var needed := float(GameState.xp_for_level(xp_anim_level))
	var step := maxf(45.0, float(final_xp) * 0.85) * delta
	var add := minf(step, xp_anim_remaining)
	xp_anim_cur += add
	xp_anim_remaining -= add
	while xp_anim_cur >= needed and xp_anim_level < GameState.level:
		xp_anim_cur -= needed
		xp_anim_level += 1
		needed = float(GameState.xp_for_level(xp_anim_level))
		AudioManager.play_sfx("level_up", 0.02)
	xp_anim_bar.max_value = needed
	xp_anim_bar.value = xp_anim_cur
	var lv_tag := "   [LEVEL UP!]" if xp_anim_level > 1 and GameState.unspent_stat_points > 0 else ""
	xp_anim_lbl.text = "NEIL Lv.%d   —   EXP %d / %d%s" % [xp_anim_level, int(xp_anim_cur), int(needed), lv_tag]
	if xp_anim_remaining <= 0.0:
		xp_anim_active = false
		xp_anim_level = GameState.level
		xp_anim_cur = float(GameState.xp)
		xp_anim_bar.max_value = GameState.xp_for_next_level()
		xp_anim_bar.value = GameState.xp
		xp_anim_lbl.text = "NEIL Lv.%d   —   EXP %d / %d" % [GameState.level, GameState.xp, GameState.xp_for_next_level()]
		_refresh_result_stat_allocator()


func _refresh_result_stat_allocator() -> void:
	if stat_alloc_container == null or not is_instance_valid(stat_alloc_container):
		return
	for c in stat_alloc_container.get_children():
		c.queue_free()

	if GameState.unspent_stat_points <= 0:
		return

	stat_alloc_container.add_child(HellTheme.make_label(
		"LEVEL UP! ALLOCATE STAT POINTS (%d Remaining)" % GameState.unspent_stat_points,
		16, HellTheme.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER
	))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	stat_alloc_container.add_child(grid)

	var defs := [
		["str", "STRENGTH", GameState.stat_str, "+3 ATK", HellTheme.ICON_STR, HellTheme.COL_CRIMSON_BRIGHT],
		["agi", "AGILITY", GameState.stat_agi, "Dodge, Crit Chance & Mult", HellTheme.ICON_AGI, HellTheme.COL_GOLD],
		["int", "INTELLIGENCE", GameState.stat_int, "+Magic Atk & Def", HellTheme.ICON_INT, HellTheme.COL_ARCANE],
		["vit", "VITALITY", GameState.stat_vit, "+18 Max HP", HellTheme.ICON_VIT, HellTheme.COL_HP_GREEN]
	]
	for d in defs:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.12), d[5], 2, 8, 10, 6))
		TooltipManager.bind_stat(card, d[0])
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)
		hb.add_child(HellTheme.make_icon_rect(d[4], 28))
		var iv := VBoxContainer.new()
		iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(iv)
		iv.add_child(HellTheme.make_label("%s: %d" % [d[1], int(d[2])], 14, d[5]))
		iv.add_child(HellTheme.make_label(d[3], 12, HellTheme.COL_TEXT_DIM))
		var plus := Button.new()
		plus.text = "+1"
		plus.custom_minimum_size = Vector2(48, 34)
		HellTheme.style_button(plus, d[5])
		var skey: String = d[0]
		plus.pressed.connect(func():
			if GameState.allocate_stat(skey):
				_refresh_result_stat_allocator()
		)
		hb.add_child(plus)
		grid.add_child(card)
