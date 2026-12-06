extends Node2D
## Postknight 2-inspired side-scrolling auto-runner combat scene for Hellish Ambitions.
## Features: Auto-punch, Dash-Punch [1], Flurry Kick [2], Stomp [3], Timed Parry + Hellfire Counter [Space],
## Socia Companion + Assist [Q], Bomb Throw [E], Heal Flask [R], and Layer 2 Base Raid Defense!

signal return_to_map(open_base: bool)
signal request_cutscene(cutscene_id: String)

const GROUND_Y := 520.0
const NEIL_BASE_X := 285.0
const SOCIA_OFFSET_X := -82.0
const VIEW_W := 1280.0
const VIEW_H := 720.0

var mission_data: Dictionary = {}
var is_raid: bool = false
var layer_num: int = 1
var active: bool = false
var combat_ended: bool = false
var waiting_cutscene: bool = false

# World scroll & feel
var scroll_x: float = 0.0
var shake_timer: float = 0.0
var shake_strength: float = 0.0
var hitstop_timer: float = 0.0
var bg_tex: Texture2D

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
var dash_offset_x: float = 0.0

# Cooldowns
var cd_dash: float = 0.0
var cd_flurry: float = 0.0
var cd_stomp: float = 0.0
var cd_parry: float = 0.0
var cd_socia: float = 0.0
var cd_bomb: float = 0.0
var cd_heal: float = 0.0
var socia_passive_timer: float = 2.8

const MAX_CD_DASH := 4.5
const MAX_CD_FLURRY := 6.5
const MAX_CD_STOMP := 8.0
const MAX_CD_PARRY := 1.4
const MAX_CD_SOCIA := 10.0
const MAX_CD_BOMB := 5.5

# Raid base defense state
var barricade_hp: int = 0
var barricade_max_hp: int = 0
var watchtower_timer: float = 0.0

# Waves & entities
var waves: Array = []
var current_wave: int = 0
var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var floaters: Array[Dictionary] = []
var wave_banner_timer: float = 0.0
var wave_banner_text: String = ""

# Earned rewards this run
var earned_hc: int = 0
var earned_xp: int = 0
var earned_mats: Dictionary = {}

# UI Nodes
var ui_layer: CanvasLayer
var hp_bar: ProgressBar
var hp_label: Label
var hf_bar: ProgressBar
var hf_label: Label
var wave_label: Label
var mission_title_label: Label
var raid_def_label: Label
var parry_prompt_label: Label

var skill_btns: Dictionary = {}
var result_panel: PanelContainer


var mission_started: bool = false


func _ready() -> void:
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
			"subtitle": "Defend Sanctuary Base from Hellish Raiders!",
			"layer": 2,
			"scale_mult": raid_tier,
			"waves": [
				["iron_raider", "ash_hound", "iron_raider"],
				["iron_raider", "gothic_gargoyle", "cinder_brute"],
				["cinder_brute", "iron_raider", "iron_raider", "ash_hound"]
			],
			"bonus_hc": 220 + GameState.raids_defended * 60,
			"bonus_xp": 180 + GameState.raids_defended * 45,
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

	var bg_path := "res://assets/art/backgrounds/layer1_city_bg.png" if layer_num == 1 else "res://assets/art/backgrounds/layer2_gothic_ruins_bg.png"
	if ResourceLoader.exists(bg_path):
		bg_tex = load(bg_path)

	AudioManager.play_music(mission_data.get("music", "layer1_ruins"))

	neil_max_hp = GameState.get_max_hp()
	neil_hp = neil_max_hp
	hellfire = 0.0
	waves = mission_data.get("waves", [["hellrat"]])
	current_wave = 0
	enemies.clear()
	projectiles.clear()
	particles.clear()
	floaters.clear()
	earned_hc = 0
	earned_xp = 0
	earned_mats.clear()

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
		wave_banner_text = "BOSS WAVE!"
	wave_banner_timer = 1.6

	for i in range(list.size()):
		var eid: String = list[i]
		var tmpl: Dictionary = GameData.ENEMIES[eid]
		var rig := CharacterRig.new()
		rig.rig_type = eid
		rig.facing = -1
		var sc: float = float(tmpl.get("scale", 1.0))
		rig.scale = Vector2(sc, sc)
		var spawn_x := VIEW_W - 60.0 + float(i) * 115.0
		rig.position = Vector2(spawn_x, GROUND_Y)
		add_child(rig)

		var max_hp := int(float(tmpl["hp"]) * scale_mult)
		var atk := int(float(tmpl["atk"]) * (0.85 + scale_mult * 0.35))
		enemies.append({
			"id": eid,
			"name": tmpl["name"],
			"rig": rig,
			"x": spawn_x,
			"hp": max_hp,
			"max_hp": max_hp,
			"atk": atk,
			"speed": float(tmpl["speed"]),
			"range": float(tmpl["range"]),
			"atk_cd": float(tmpl["atk_cd"]),
			"atk_timer": randf_range(0.5, 1.1),
			"telegraph_dur": float(tmpl["telegraph"]),
			"telegraph_timer": 0.0,
			"stagger_timer": 0.0,
			"flying": bool(tmpl.get("flying", false)),
			"boss": bool(tmpl.get("boss", false)),
			"xp": int(float(tmpl["xp"]) * (0.8 + scale_mult * 0.25)),
			"hc": int(float(tmpl["hc"]) * (0.8 + scale_mult * 0.25)),
			"drops": tmpl.get("drops", [])
		})


func _process(delta: float) -> void:
	if hitstop_timer > 0.0:
		hitstop_timer -= delta
		queue_redraw()
		return

	if shake_timer > 0.0:
		shake_timer = maxf(0.0, shake_timer - delta)
		position = Vector2(randf_range(-shake_strength, shake_strength), randf_range(-shake_strength, shake_strength))
	else:
		position = Vector2.ZERO

	if wave_banner_timer > 0.0:
		wave_banner_timer -= delta

	_update_particles_and_floaters(delta)

	if not active or combat_ended:
		queue_redraw()
		return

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

	dash_offset_x = lerpf(dash_offset_x, 0.0, delta * 8.0)

	# Stomp jump arc
	if stomp_air_timer > 0.0:
		stomp_air_timer = maxf(0.0, stomp_air_timer - delta)
		var p := 1.0 - (stomp_air_timer / 0.44)
		neil_rig.jump_height = sin(p * PI) * 145.0
		if stomp_air_timer <= 0.0 and stomp_pending_hit:
			stomp_pending_hit = false
			neil_rig.jump_height = 0.0
			_resolve_stomp_impact()
	else:
		neil_rig.jump_height = 0.0

	# Check if any enemy is within melee engagement distance
	var neil_x := NEIL_BASE_X + dash_offset_x
	var closest_dist := 9999.0
	var closest_idx := -1
	for i in range(enemies.size()):
		var dist: float = float(enemies[i]["x"]) - neil_x
		if dist < closest_dist:
			closest_dist = dist
			closest_idx = i

	var engaged := (closest_idx != -1 and closest_dist <= 118.0)
	if not engaged:
		var run_spd := 190.0
		scroll_x += run_spd * delta
		for e in enemies:
			e["x"] = float(e["x"]) - run_spd * delta
		if neil_rig.state_timer <= 0.0:
			neil_rig.anim_state = "run"
		if socia_rig != null and socia_rig.state_timer <= 0.0:
			socia_rig.anim_state = "run"
	else:
		if neil_rig.state_timer <= 0.0:
			neil_rig.anim_state = "idle"
		if socia_rig != null and socia_rig.state_timer <= 0.0:
			socia_rig.anim_state = "idle"

		# Postknight-style automatic regular punch when in melee range!
		auto_atk_timer -= delta
		if auto_atk_timer <= 0.0 and stomp_air_timer <= 0.0 and parry_active_timer <= 0.0:
			auto_atk_timer = 0.78
			_do_regular_punch(closest_idx)

	neil_rig.position = Vector2(neil_x, GROUND_Y)
	neil_rig.hellfire_aura = (hellfire >= 100.0)
	if socia_rig != null:
		socia_rig.position = Vector2(lerpf(socia_rig.position.x, NEIL_BASE_X + SOCIA_OFFSET_X, delta * 6.0), GROUND_Y)
		# Socia passive scrap-bolt support fire!
		if enemies.size() > 0:
			socia_passive_timer -= delta
			if socia_passive_timer <= 0.0:
				socia_passive_timer = 3.1
				_fire_projectile(socia_rig.position + Vector2(20, -48), 520.0, int(GameState.get_attack() * 0.55), Color(0.95, 0.80, 0.35), false, 0.0)
				socia_rig.set_anim("attack", 0.25)

	# Base Raid Watchtower support fire!
	if is_raid:
		var wt_lv := int(GameState.buildings.get("watchtower", 0))
		if wt_lv > 0 and enemies.size() > 0:
			watchtower_timer -= delta
			if watchtower_timer <= 0.0:
				watchtower_timer = maxf(1.2, 2.8 - float(wt_lv) * 0.55)
				var bolt_dmg := 26 + wt_lv * 22
				_fire_projectile(Vector2(115, GROUND_Y - 150), 580.0, bolt_dmg, Color(1.0, 0.48, 0.16), false, 0.0)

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

	# TIMED PARRY CHECK!
	if parry_active_timer > 0.0:
		AudioManager.play_sfx("parry_clang", 0.04, 2.0)
		hitstop_timer = 0.085
		_add_shake(0.22, 9.0)
		e["stagger_timer"] = 1.65
		hellfire = minf(100.0, hellfire + 35.0)
		var counter_dmg := int(float(GameState.get_attack()) * 1.45)
		_spawn_floater(Vector2(NEIL_BASE_X, GROUND_Y - 115), "PARRY! +35 HF", HellTheme.COL_GOLD, 24)
		_spawn_burst(Vector2(NEIL_BASE_X + 32, GROUND_Y - 52), HellTheme.COL_GOLD, 16)
		_damage_enemy(idx, counter_dmg, true, "COUNTER ")
		if hellfire >= 100.0:
			AudioManager.play_sfx("hellfire_burst", 0.03)
			_spawn_floater(Vector2(NEIL_BASE_X, GROUND_Y - 145), "HELLFIRE OVERDRIVE READY!", HellTheme.COL_CRIMSON_BRIGHT, 22)
		return

	# Barricade absorption during Layer 2 Base Raids!
	var raw_dmg: int = int(e["atk"])
	if is_raid and barricade_hp > 0:
		var absorbed := mini(barricade_hp, int(raw_dmg * 0.75))
		barricade_hp -= absorbed
		raw_dmg -= absorbed
		var thorn_dmg := 14 + int(GameState.buildings.get("spiked_barricade", 0)) * 12
		_damage_enemy(idx, thorn_dmg, false, "SPIKES ")

	var final_dmg := maxi(2, raw_dmg - GameState.get_defense())
	neil_hp = maxi(0, neil_hp - final_dmg)
	neil_rig.flash_white = 1.0
	neil_rig.set_anim("hurt", 0.24)
	AudioManager.play_sfx("player_hurt", 0.08)
	_add_shake(0.14, 6.0)
	_spawn_floater(Vector2(NEIL_BASE_X, GROUND_Y - 95), "-%d" % final_dmg, HellTheme.COL_CRIMSON_BRIGHT, 22)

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
		_spawn_burst(neil_rig.position + Vector2(20, -45), HellTheme.COL_EMBER, 22)
		_spawn_floater(neil_rig.position + Vector2(0, -130), "INFERNAL OVERDRIVE x2!", HellTheme.COL_EMBER, 24)
		return 2.0
	return 1.0


func _do_regular_punch(target_idx: int) -> void:
	neil_rig.set_anim("attack", 0.24)
	AudioManager.play_sfx("punch", 0.1)
	var is_crit := randf() < GameState.get_crit_chance()
	var dmg := int(float(GameState.get_attack()) * (1.5 if is_crit else 1.0))
	hellfire = minf(100.0, hellfire + 6.0)
	_damage_enemy(target_idx, dmg, is_crit)


func use_dash_punch() -> void:
	if not active or cd_dash > 0.0 or stomp_air_timer > 0.0:
		return
	cd_dash = MAX_CD_DASH
	var mult := _consume_overdrive()
	neil_rig.set_anim("dash_punch", 0.34)
	dash_offset_x = 92.0
	AudioManager.play_sfx("dash_punch", 0.06)
	_add_shake(0.16, 7.0)
	_spawn_burst(neil_rig.position + Vector2(56, -48), HellTheme.COL_EMBER, 14)

	var dmg := int(float(GameState.get_attack()) * 1.95 * mult)
	var hit_any := false
	for i in range(enemies.size() - 1, -1, -1):
		if float(enemies[i]["x"]) - NEIL_BASE_X <= 260.0:
			enemies[i]["x"] = float(enemies[i]["x"]) + 64.0
			_damage_enemy(i, dmg, mult > 1.0)
			hit_any = true
	if not hit_any:
		_spawn_floater(neil_rig.position + Vector2(30, -90), "DASH!", HellTheme.COL_EMBER, 18)


func use_flurry_kick() -> void:
	if not active or cd_flurry > 0.0 or stomp_air_timer > 0.0:
		return
	cd_flurry = MAX_CD_FLURRY
	var mult := _consume_overdrive()
	neil_rig.set_anim("flurry_kick", 0.45)
	AudioManager.play_sfx("flurry_kick", 0.05)
	_add_shake(0.18, 6.0)

	var per_hit := int(float(GameState.get_attack()) * 0.68 * mult)
	for hit_k in range(4):
		for i in range(enemies.size() - 1, -1, -1):
			if float(enemies[i]["x"]) - NEIL_BASE_X <= 175.0:
				_damage_enemy(i, per_hit, hit_k == 3)
				break


func use_stomp() -> void:
	if not active or cd_stomp > 0.0 or stomp_air_timer > 0.0:
		return
	cd_stomp = MAX_CD_STOMP
	neil_rig.set_anim("stomp", 0.50)
	stomp_air_timer = 0.44
	stomp_pending_hit = true


func _resolve_stomp_impact() -> void:
	var mult := _consume_overdrive()
	AudioManager.play_sfx("stomp", 0.05)
	_add_shake(0.28, 12.0)
	hitstop_timer = 0.055
	_spawn_burst(Vector2(NEIL_BASE_X + 60, GROUND_Y - 12), HellTheme.COL_CRIMSON_BRIGHT, 26)
	var dmg := int(float(GameState.get_attack()) * 2.25 * mult)
	for i in range(enemies.size() - 1, -1, -1):
		if float(enemies[i]["x"]) - NEIL_BASE_X <= 300.0:
			enemies[i]["stagger_timer"] = maxf(float(enemies[i]["stagger_timer"]), 0.75)
			_damage_enemy(i, dmg, true)


func use_parry() -> void:
	if not active or cd_parry > 0.0:
		return
	cd_parry = MAX_CD_PARRY
	parry_active_timer = 0.40
	neil_rig.set_anim("parry", 0.36)
	AudioManager.play_sfx("ui_click", 0.05)


func use_socia_assist() -> void:
	if not active or not GameState.socia_joined or cd_socia > 0.0:
		return
	cd_socia = MAX_CD_SOCIA
	AudioManager.play_sfx("socia_assist", 0.05)
	if socia_rig != null:
		socia_rig.position.x = NEIL_BASE_X + 65.0
		socia_rig.set_anim("attack", 0.40)
	var dmg := int(float(GameState.get_attack()) * 2.15)
	for i in range(enemies.size() - 1, -1, -1):
		if float(enemies[i]["x"]) - NEIL_BASE_X <= 290.0:
			_damage_enemy(i, dmg, true, "SOCIA ")
	var heal_amt := int(float(neil_max_hp) * 0.16)
	neil_hp = mini(neil_max_hp, neil_hp + heal_amt)
	_spawn_floater(neil_rig.position + Vector2(-10, -110), "SOCIA PATCH +%d" % heal_amt, HellTheme.COL_HP_GREEN, 19)


func use_bomb() -> void:
	if not active or cd_bomb > 0.0:
		return
	if int(GameState.buildings.get("bomb_workshop", 0)) <= 0:
		return
	if not GameState.consume_equipped_bomb():
		_spawn_floater(neil_rig.position + Vector2(0, -100), "NO BOMBS! Buy from Krag!", HellTheme.COL_TEXT_DIM, 18)
		return
	cd_bomb = MAX_CD_BOMB
	var bomb := GameData.get_bomb(GameState.equipped_bomb)
	var shed_bonus := 1.0 + float(int(GameState.buildings.get("bomb_workshop", 1)) - 1) * 0.25
	var dmg := int(float(bomb["dmg"]) * shed_bonus)
	_fire_projectile(
		neil_rig.position + Vector2(20, -68),
		420.0,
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
	var amt := GameState.get_heal_amount()
	neil_hp = mini(neil_max_hp, neil_hp + amt)
	AudioManager.play_sfx("potion_drink", 0.04)
	_spawn_burst(neil_rig.position + Vector2(0, -45), HellTheme.COL_HP_GREEN, 14)
	_spawn_floater(neil_rig.position + Vector2(0, -105), "+%d HP" % amt, HellTheme.COL_HP_GREEN, 22)


# ---------------- DAMAGE, PROJECTILES & LOOT ----------------

func _fire_projectile(start: Vector2, vx: float, dmg: int, col: Color, is_bomb: bool, radius: float) -> void:
	projectiles.append({
		"pos": start,
		"vel": Vector2(vx, -240.0 if is_bomb else 0.0),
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
		var pos: Vector2 = p["pos"] + vel * delta
		p["pos"] = pos

		var detonated := false
		if bool(p["is_bomb"]):
			if pos.y >= GROUND_Y - 12.0:
				detonated = true
			else:
				for e in enemies:
					if absf(float(e["x"]) - pos.x) < 42.0 and pos.y > GROUND_Y - 90.0:
						detonated = true
						break
			if detonated:
				AudioManager.play_sfx("bomb_explode", 0.06)
				_add_shake(0.30, 14.0)
				_spawn_burst(pos, p["col"], 30)
				var rad: float = float(p["radius"])
				for j in range(enemies.size() - 1, -1, -1):
					if absf(float(enemies[j]["x"]) - pos.x) <= rad:
						enemies[j]["stagger_timer"] = 0.85
						_damage_enemy(j, int(p["dmg"]), true, "BOOM ")
				projectiles.remove_at(i)
				continue
		else:
			for j in range(enemies.size() - 1, -1, -1):
				if absf(float(enemies[j]["x"]) - pos.x) < 34.0:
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
	var rig: CharacterRig = e["rig"]
	rig.flash_white = 1.0
	AudioManager.play_sfx("enemy_hit", 0.12, -3.0)
	_spawn_burst(Vector2(float(e["x"]), GROUND_Y - 46), HellTheme.COL_CRIMSON_BRIGHT if is_crit else Color(0.95, 0.85, 0.70), 8)
	_spawn_floater(
		Vector2(float(e["x"]), GROUND_Y - 92),
		"%s%d%s" % [prefix, dmg, "!" if is_crit else ""],
		HellTheme.COL_GOLD if is_crit else Color.WHITE,
		23 if is_crit else 18
	)

	if int(e["hp"]) <= 0:
		_on_enemy_killed(idx)


func _on_enemy_killed(idx: int) -> void:
	var e: Dictionary = enemies[idx]
	var ex: float = float(e["x"])
	earned_hc += int(e["hc"])
	earned_xp += int(e["xp"])
	_spawn_burst(Vector2(ex, GROUND_Y - 40), HellTheme.COL_CRIMSON, 18)
	AudioManager.play_sfx("coin_hc", 0.08, -5.0)

	# Roll material drops
	for drop in e["drops"]:
		var mat_id: String = drop[0]
		var chance: float = float(drop[1])
		if randf() <= chance:
			earned_mats[mat_id] = int(earned_mats.get(mat_id, 0)) + 1
			var m_name: String = GameData.MATERIALS[mat_id]["name"]
			_spawn_floater(Vector2(ex, GROUND_Y - 124), "+1 %s" % m_name, HellTheme.COL_TOXIC, 16)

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

	if victory:
		earned_hc += int(mission_data.get("bonus_hc", 0))
		earned_xp += int(mission_data.get("bonus_xp", 0))
		GameState.add_hc(earned_hc)
		GameState.add_xp(earned_xp)
		for mat_id in earned_mats.keys():
			GameState.add_material(mat_id, int(earned_mats[mat_id]))

		if is_raid:
			GameState.complete_raid()
		else:
			GameState.complete_mission(mission_data["id"])

		var post_cs: String = mission_data.get("post_cutscene", "")
		if post_cs != "" and not GameState.seen_cutscenes.has(post_cs):
			waiting_cutscene = true
			request_cutscene.emit(post_cs)
			return
	else:
		# Still keep half of scavenged HC & XP on defeat so grinding feels fair!
		var cons_hc := int(earned_hc / 2)
		var cons_xp := int(earned_xp / 2)
		if cons_hc > 0:
			GameState.add_hc(cons_hc)
		if cons_xp > 0:
			GameState.add_xp(cons_xp)
		GameState.save_game()

	_show_result_modal(victory)


# ---------------- VISUAL DRAWING (PARALLAX + FX) ----------------

func _add_shake(dur: float, strength: float) -> void:
	shake_timer = maxf(shake_timer, dur)
	shake_strength = maxf(shake_strength, strength)


func _spawn_burst(pos: Vector2, col: Color, count: int) -> void:
	for i in range(count):
		var ang := randf() * TAU
		var spd := randf_range(70.0, 260.0)
		particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 60.0),
			"col": col,
			"size": randf_range(3.0, 7.5),
			"life": randf_range(0.22, 0.55),
			"max_life": 0.55
		})


func _spawn_floater(pos: Vector2, text: String, col: Color, size: int = 18) -> void:
	floaters.append({"pos": pos, "text": text, "col": col, "size": size, "life": 0.95})


func _update_particles_and_floaters(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			particles.remove_at(i)
			continue
		var v: Vector2 = p["vel"]
		v.y += 420.0 * delta
		p["vel"] = v
		p["pos"] = p["pos"] + v * delta

	for i in range(floaters.size() - 1, -1, -1):
		var f: Dictionary = floaters[i]
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			floaters.remove_at(i)
			continue
		f["pos"] = f["pos"] + Vector2(0, -48.0 * delta)


func _draw() -> void:
	# Scrolling painted Layer 1 / Layer 2 background
	if bg_tex != null:
		var ox := -fmod(scroll_x * 0.25, VIEW_W)
		draw_texture_rect(bg_tex, Rect2(ox, 0, VIEW_W, VIEW_H), false)
		draw_texture_rect(bg_tex, Rect2(ox + VIEW_W, 0, VIEW_W, VIEW_H), false)
		# Darken slightly for crisp foreground readability
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.05, 0.02, 0.05, 0.24))
	else:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.12, 0.05, 0.09))

	# Scrolling cracked 90s asphalt / gothic rubble ground strip
	var ground_col := Color(0.15, 0.12, 0.16) if layer_num == 1 else Color(0.13, 0.09, 0.12)
	var curb_col := Color(0.28, 0.23, 0.28) if layer_num == 1 else Color(0.36, 0.16, 0.18)
	draw_rect(Rect2(0, GROUND_Y - 12, VIEW_W, VIEW_H - GROUND_Y + 12), ground_col)
	draw_line(Vector2(0, GROUND_Y - 12), Vector2(VIEW_W, GROUND_Y - 12), curb_col, 4.0)

	# Parallax road cracks, dumpsters (Layer 1) or gothic spikes & embers (Layer 2)
	var tile_w := 240.0
	var base_off := -fmod(scroll_x, tile_w)
	for k in range(-1, 8):
		var gx := base_off + float(k) * tile_w
		# Dashed faded 90s street line
		draw_rect(Rect2(gx + 30, GROUND_Y + 28, 84, 6), Color(0.65, 0.52, 0.22, 0.35))
		if layer_num == 1:
			# Cracked asphalt glow & rusted street curb prop
			draw_line(Vector2(gx + 150, GROUND_Y - 4), Vector2(gx + 185, GROUND_Y + 16), Color(0.95, 0.36, 0.14, 0.45), 2.5)
		else:
			# Gothic iron spikes lining the ruined road + ember glow
			var sp := PackedVector2Array([Vector2(gx + 140, GROUND_Y - 12), Vector2(gx + 152, GROUND_Y - 54), Vector2(gx + 164, GROUND_Y - 12)])
			draw_colored_polygon(sp, Color(0.14, 0.10, 0.14))
			draw_line(Vector2(gx + 100, GROUND_Y + 4), Vector2(gx + 160, GROUND_Y + 18), Color(1.0, 0.38, 0.12, 0.65), 3.0)

	# Raid Defense structures on the left side!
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

	# Enemy HP bars
	for e in enemies:
		var ex: float = float(e["x"])
		var ratio := clampf(float(e["hp"]) / maxf(1.0, float(e["max_hp"])), 0.0, 1.0)
		var bar_w := 92.0 if bool(e["boss"]) else 56.0
		var by := GROUND_Y - (145.0 if bool(e["boss"]) else (118.0 if bool(e["flying"]) else 98.0))
		draw_rect(Rect2(ex - bar_w * 0.5 - 2, by - 2, bar_w + 4, 11), Color(0.05, 0.02, 0.05, 0.9))
		draw_rect(Rect2(ex - bar_w * 0.5, by, bar_w * ratio, 7), HellTheme.COL_CRIMSON_BRIGHT if bool(e["boss"]) else HellTheme.COL_EMBER)

	# Projectiles
	for p in projectiles:
		var pos: Vector2 = p["pos"]
		if bool(p["is_bomb"]):
			draw_circle(pos, 10.0, Color(0.15, 0.12, 0.14))
			draw_circle(pos, 7.0, p["col"])
			draw_circle(pos + Vector2(0, -10), 4.0, HellTheme.COL_GOLD)
		else:
			draw_line(pos - Vector2(14, 0), pos + Vector2(10, 0), p["col"], 4.5)

	# Particles
	for p in particles:
		var alpha := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var c: Color = p["col"]
		c.a = alpha
		draw_circle(p["pos"], float(p["size"]) * alpha, c)

	# Floating combat text
	var font := ThemeDB.fallback_font
	for f in floaters:
		var alpha := clampf(float(f["life"]) / 0.95, 0.0, 1.0)
		var c: Color = f["col"]
		c.a = alpha
		draw_string(font, f["pos"] + Vector2(2, 2), f["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, int(f["size"]), Color(0, 0, 0, alpha * 0.8))
		draw_string(font, f["pos"], f["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, int(f["size"]), c)

	# Wave banner
	if wave_banner_timer > 0.0:
		var a := clampf(wave_banner_timer, 0.0, 1.0)
		draw_rect(Rect2(0, 215, VIEW_W, 56), Color(0.08, 0.02, 0.05, 0.72 * a))
		draw_string(font, Vector2(0, 254), wave_banner_text, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(1.0, 0.78, 0.25, a))


# ---------------- HUD & RESULT MODAL ----------------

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
	top_bar.anchor_bottom = 0.145
	top_bar.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.09, 0.05, 0.08, 0.92), HellTheme.COL_CRIMSON, 2, 10, 14, 8))
	root.add_child(top_bar)

	var thbox := HBoxContainer.new()
	thbox.add_theme_constant_override("separation", 18)
	top_bar.add_child(thbox)

	# Left: HP & Hellfire bars
	var bars_box := VBoxContainer.new()
	bars_box.custom_minimum_size = Vector2(340, 0)
	bars_box.add_theme_constant_override("separation", 6)
	thbox.add_child(bars_box)

	var hp_row := HBoxContainer.new()
	bars_box.add_child(hp_row)
	hp_label = HellTheme.make_label("HP 115 / 115", 15, HellTheme.COL_TEXT)
	hp_label.custom_minimum_size = Vector2(125, 0)
	hp_row.add_child(hp_label)
	hp_bar = ProgressBar.new()
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size = Vector2(0, 20)
	HellTheme.style_progress_bar(hp_bar, HellTheme.COL_HP_GREEN)
	hp_row.add_child(hp_bar)

	var hf_row := HBoxContainer.new()
	bars_box.add_child(hf_row)
	hf_label = HellTheme.make_label("HELLFIRE 0%", 14, HellTheme.COL_EMBER)
	hf_label.custom_minimum_size = Vector2(125, 0)
	hf_row.add_child(hf_label)
	hf_bar = ProgressBar.new()
	hf_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hf_bar.show_percentage = false
	hf_bar.custom_minimum_size = Vector2(0, 16)
	HellTheme.style_progress_bar(hf_bar, HellTheme.COL_EMBER)
	hf_row.add_child(hf_bar)

	# Center: Mission title & wave
	var mid_box := VBoxContainer.new()
	mid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thbox.add_child(mid_box)
	mission_title_label = HellTheme.make_label("Mission 1: Layer 1-1", 19, HellTheme.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	mid_box.add_child(mission_title_label)
	wave_label = HellTheme.make_label("Wave 1 / 3  |  Loot: 0 HC", 15, HellTheme.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	mid_box.add_child(wave_label)
	raid_def_label = HellTheme.make_label("Barricade HP: 0", 14, HellTheme.COL_TOXIC, HORIZONTAL_ALIGNMENT_CENTER)
	raid_def_label.visible = false
	mid_box.add_child(raid_def_label)

	# Right: Retreat button
	var retreat_btn := Button.new()
	retreat_btn.text = "Retreat"
	HellTheme.style_button(retreat_btn, HellTheme.COL_IRON, Color(0.15, 0.08, 0.11))
	retreat_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		return_to_map.emit(false)
	)
	thbox.add_child(retreat_btn)

	# Parry timing callout
	parry_prompt_label = HellTheme.make_label("[SPACE] PARRY INCOMING!", 22, HellTheme.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	parry_prompt_label.anchor_left = 0.25
	parry_prompt_label.anchor_right = 0.75
	parry_prompt_label.anchor_top = 0.17
	parry_prompt_label.anchor_bottom = 0.23
	parry_prompt_label.visible = false
	root.add_child(parry_prompt_label)

	# Bottom Skill Deck (Postknight 2 style big clickable action buttons!)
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
		["dash", "[1] Dash-Punch", HellTheme.COL_EMBER, use_dash_punch],
		["flurry", "[2] Flurry Kick", HellTheme.COL_CRIMSON_BRIGHT, use_flurry_kick],
		["stomp", "[3] Stomp", Color(0.88, 0.26, 0.42), use_stomp],
		["parry", "[SPACE] PARRY", HellTheme.COL_GOLD, use_parry],
		["socia", "[Q] Socia Assist", Color(0.95, 0.78, 0.36), use_socia_assist],
		["bomb", "[E] Throw Bomb", Color(1.0, 0.42, 0.16), use_bomb],
		["heal", "[R] Heal Flask", HellTheme.COL_HP_GREEN, use_heal]
	]

	for d in defs:
		var btn := Button.new()
		btn.text = d[1]
		btn.custom_minimum_size = Vector2(158, 86)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 15)
		HellTheme.style_button(btn, d[2], Color(0.15, 0.07, 0.10))
		btn.pressed.connect(d[3])
		s_row.add_child(btn)
		skill_btns[d[0]] = {"btn": btn, "label": d[1]}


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

	wave_label.text = "Wave %d / %d   |   Loot: %d HC   |   +%d XP" % [current_wave + 1, waves.size(), earned_hc, earned_xp]
	if is_raid:
		raid_def_label.text = "Barricade: %d / %d HP   |   Watchtower Lv.%d" % [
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
		btn.text = "[E] %s\n(x%d)%s" % [b_name.split(" ")[0], b_count, "" if cd_bomb <= 0.0 else " %.1fs" % cd_bomb]


func _set_btn_cd(key: String, cd: float) -> void:
	var btn: Button = skill_btns[key]["btn"]
	var base_lbl: String = skill_btns[key]["label"]
	if cd > 0.0:
		btn.disabled = true
		btn.text = "%s\n(%.1fs)" % [base_lbl, cd]
	else:
		btn.disabled = false
		btn.text = base_lbl


func _show_result_modal(victory: bool) -> void:
	if result_panel != null:
		result_panel.queue_free()

	result_panel = PanelContainer.new()
	result_panel.anchor_left = 0.24
	result_panel.anchor_right = 0.76
	result_panel.anchor_top = 0.18
	result_panel.anchor_bottom = 0.80
	result_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(
		Color(0.08, 0.04, 0.07, 0.98),
		HellTheme.COL_GOLD if victory else HellTheme.COL_CRIMSON,
		3, 14, 24, 20
	))
	ui_layer.add_child(result_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	result_panel.add_child(vbox)

	vbox.add_child(HellTheme.make_label(
		"VICTORY!" if victory else "DEFEATED — ESCAPED TO COVER",
		30,
		HellTheme.COL_GOLD if victory else HellTheme.COL_CRIMSON_BRIGHT,
		HORIZONTAL_ALIGNMENT_CENTER
	))
	vbox.add_child(HellTheme.make_label(mission_data["display_title"], 18, HellTheme.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))

	var loot_txt := ""
	if victory:
		loot_txt = "Hell Credits (HC): +%d\nExperience (XP): +%d   (Neil Lv.%d)\n" % [earned_hc, earned_xp, GameState.level]
		if earned_mats.is_empty():
			loot_txt += "Materials: None dropped this run."
		else:
			var parts: PackedStringArray = []
			for mat_id in earned_mats.keys():
				parts.append("%s x%d" % [GameData.MATERIALS[mat_id]["name"], int(earned_mats[mat_id])])
			loot_txt += "Materials: " + ", ".join(parts)
	else:
		loot_txt = "You scrambled away with half your scavenged haul:\n+%d HC   |   +%d XP\nTip: Watch for the flashing ring and hit [SPACE] to PARRY!" % [int(earned_hc / 2), int(earned_xp / 2)]

	var loot_lbl := HellTheme.make_label(loot_txt, 17, HellTheme.COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	loot_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loot_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(loot_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	var map_btn := Button.new()
	map_btn.text = "Return to Layer Map"
	map_btn.custom_minimum_size = Vector2(200, 48)
	HellTheme.style_button(map_btn, HellTheme.COL_CRIMSON)
	map_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		return_to_map.emit(false)
	)
	btn_row.add_child(map_btn)

	if GameState.layer2_unlocked:
		var base_btn := Button.new()
		base_btn.text = "Visit Sanctuary Base"
		base_btn.custom_minimum_size = Vector2(200, 48)
		HellTheme.style_button(base_btn, HellTheme.COL_EMBER)
		base_btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			return_to_map.emit(true)
		)
		btn_row.add_child(base_btn)
