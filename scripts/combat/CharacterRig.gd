extends Node2D
class_name CharacterRig
## Illustrated 2D sprite & cutout-limb animator for Hellish Ambitions.
## Neil & Socia use illustrated upper/leg cutout layers for genuine alternating sprint cycles,
## high flurry kicks, stomp tucks, and dash-punch afterimage trails without wobbling!

@export var rig_type: String = "neil"
@export var facing: int = 1  # 1 = right, -1 = left

var anim_state: String = "idle"  # idle, run, attack, dash_punch, flurry_kick, stomp, parry, hurt, dodge, dead
var anim_time: float = 0.0
var state_timer: float = 0.0
var flash_white: float = 0.0
var hellfire_aura: bool = false
var telegraph_ratio: float = 0.0
var jump_height: float = 0.0
var is_staggered: bool = false
var run_speed_mult: float = 1.0

# Neil equipment visuals
var weapon_visual: String = "none"
var armor_visual: String = "jeans_only"

static var _tex_cache: Dictionary = {}

const SPRITE_PATHS := {
	"neil_base": "res://assets/art/sprites/neil_base.png",
	"neil_armored": "res://assets/art/sprites/neil_armored.png",
	"socia": "res://assets/art/sprites/socia.png",
	"hell_gull": "res://assets/art/sprites/hell_gull.png",
	"hellrat": "res://assets/art/sprites/hellrat.svg",
	"hell_raccoon": "res://assets/art/sprites/hell_raccoon.svg",
	"werewolf_scout": "res://assets/art/sprites/werewolf_scout.svg",
	"werewolf_brute": "res://assets/art/sprites/werewolf_brute.svg",
	"alpha_wolf": "res://assets/art/sprites/alpha_wolf.svg",
	"ash_hound": "res://assets/art/sprites/ash_hound.svg",
	"gothic_gargoyle": "res://assets/art/sprites/gothic_gargoyle.svg",
	"cinder_brute": "res://assets/art/sprites/cinder_brute.svg",
	"iron_raider": "res://assets/art/sprites/iron_raider.svg",
	"spire_warden": "res://assets/art/sprites/spire_warden.svg"
}

const CUTOUT_META := {
	"neil_base": {"hip_y": 0.635, "hip_x": 0.46},
	"neil_armored": {"hip_y": 0.615, "hip_x": 0.45},
	"socia": {"hip_y": 0.59, "hip_x": 0.44}
}

const TARGET_HEIGHTS := {
	"neil": 148.0,
	"socia": 140.0,
	"hellrat": 92.0,
	"hell_raccoon": 106.0,
	"hell_gull": 116.0,
	"werewolf_scout": 146.0,
	"werewolf_brute": 162.0,
	"alpha_wolf": 176.0,
	"ash_hound": 114.0,
	"gothic_gargoyle": 146.0,
	"cinder_brute": 170.0,
	"iron_raider": 142.0,
	"spire_warden": 192.0
}


func set_anim(new_state: String, duration: float = 0.0) -> void:
	anim_state = new_state
	state_timer = duration
	if new_state in ["attack", "dash_punch", "flurry_kick", "stomp", "parry", "hurt", "dodge"]:
		anim_time = 0.0


func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		_tex_cache[path] = tex
		return tex
	return null


func _get_active_key() -> String:
	if rig_type == "neil":
		return "neil_base" if armor_visual == "jeans_only" else "neil_armored"
	return rig_type


func _process(delta: float) -> void:
	anim_time += delta * (run_speed_mult if anim_state == "run" else 1.0)
	if state_timer > 0.0:
		state_timer -= delta
		if state_timer <= 0.0 and anim_state != "dead":
			anim_state = "idle"
	if flash_white > 0.0:
		flash_white = maxf(0.0, flash_white - delta * 5.0)
	queue_redraw()


func _draw() -> void:
	var key := _get_active_key()
	var target_h: float = float(TARGET_HEIGHTS.get(rig_type, 132.0))
	var is_flying := (rig_type == "hell_gull" or rig_type == "gothic_gargoyle")
	var stagger_shake := sin(anim_time * 45.0) * 5.0 if is_staggered else 0.0

	# Ground shadow
	var air_y := jump_height + (66.0 if is_flying else 0.0)
	var shadow_scale := clampf(1.0 - air_y / 230.0, 0.38, 1.0)
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(shadow_scale, 0.28 * shadow_scale))
	draw_circle(Vector2.ZERO, target_h * 0.30, Color(0.0, 0.0, 0.0, 0.48))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Hellfire Overdrive swirling aura behind Neil
	if hellfire_aura and rig_type == "neil":
		var pulse := 1.0 + 0.14 * sin(anim_time * 15.0)
		var cy := -target_h * 0.48 - jump_height
		draw_circle(Vector2(0, cy), 68.0 * pulse, Color(1.0, 0.18, 0.08, 0.24))
		draw_circle(Vector2(0, cy), 46.0 * pulse, Color(1.0, 0.56, 0.14, 0.30))
		for k in range(5):
			var ang := anim_time * 6.5 + float(k) * (TAU / 5.0)
			var flame_p := Vector2(cos(ang) * 44.0, cy + sin(ang) * 32.0 - absf(sin(anim_time * 9.0 + k)) * 12.0)
			draw_circle(flame_p, 7.0, Color(1.0, 0.78, 0.22, 0.72))

	# Infernal armor ember glow
	if rig_type == "neil" and armor_visual == "infernal_armor":
		draw_circle(Vector2(0, -target_h * 0.46 - jump_height), 52.0, Color(0.95, 0.16, 0.14, 0.18))

	var mod := _compute_modulate()

	if CUTOUT_META.has(key):
		_draw_cutout_character(key, target_h, stagger_shake, mod)
	else:
		_draw_monster_sprite(key, target_h, is_flying, stagger_shake, mod)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Telegraph parry ring!
	if telegraph_ratio > 0.0:
		var r := lerpf(68.0, 18.0, telegraph_ratio)
		var ring_col := Color(1.0, 0.20, 0.16, 0.95) if telegraph_ratio > 0.45 else Color(1.0, 0.84, 0.24, 0.92)
		var ring_y := -target_h * 0.58 - jump_height - (62.0 if is_flying else 0.0)
		draw_arc(Vector2(0, ring_y), r, 0.0, TAU, 30, ring_col, 5.2)
		draw_arc(Vector2(0, ring_y), 16.0, 0.0, TAU, 16, Color(1.0, 0.96, 0.65, 0.95), 3.0)


func _compute_modulate() -> Color:
	if flash_white > 0.0:
		return Color(1.0 + flash_white * 1.8, 1.0 + flash_white * 1.8, 1.0 + flash_white * 1.8, 1.0)
	if anim_state == "dodge":
		return Color(0.70, 0.95, 1.15, 0.72)
	if is_staggered:
		return Color(0.88, 0.76, 1.0, 1.0)
	if rig_type == "neil" and armor_visual == "infernal_armor":
		return Color(1.06, 0.92, 0.90, 1.0)
	return Color.WHITE


func _draw_cutout_character(key: String, target_h: float, stagger_shake: float, mod: Color) -> void:
	var base_tex := _load_tex(SPRITE_PATHS[key])
	var upper_tex := _load_tex("res://assets/art/sprites/parts/%s_upper.png" % key)
	var back_leg_tex := _load_tex("res://assets/art/sprites/parts/%s_back_leg.png" % key)
	var front_leg_tex := _load_tex("res://assets/art/sprites/parts/%s_front_leg.png" % key)

	if upper_tex == null or back_leg_tex == null or front_leg_tex == null:
		_draw_monster_sprite(key, target_h, false, stagger_shake, mod)
		return

	var tw := float(upper_tex.get_width())
	var th := float(upper_tex.get_height())
	var fit := target_h / maxf(1.0, th)
	var draw_w := tw * fit
	var draw_h := th * fit
	var full_rect := Rect2(-draw_w * 0.5, -draw_h, draw_w, draw_h)

	var meta: Dictionary = CUTOUT_META[key]
	var hip_pivot := Vector2((float(meta["hip_x"]) - 0.5) * draw_w, -(1.0 - float(meta["hip_y"])) * draw_h)

	# Compute smooth biomechanical limb angles & body stride
	var body_x := 0.0
	var body_y := 0.0
	var upper_rot := 0.0
	var back_leg_rot := 0.0
	var front_leg_rot := 0.0
	var back_leg_lift := 0.0
	var front_leg_lift := 0.0
	var upper_sx := 1.0
	var upper_sy := 1.0

	match anim_state:
		"idle":
			var b := sin(anim_time * 3.8)
			body_y = -b * 1.8
			upper_sy = 1.0 + b * 0.022
			upper_sx = 1.0 - b * 0.015
		"run":
			# Authentic forward sprint cycle — NO side-to-side wobbling!
			var phase := anim_time * 13.5
			var s := sin(phase)
			var c := cos(phase)
			body_y = -absf(c) * 6.5 - 2.0
			upper_rot = 0.14 + c * 0.025  # steady forward sprint lean
			# Alternating hip-pivoted leg strides + knee lift on swing phase!
			back_leg_rot = -s * 0.54
			front_leg_rot = s * 0.54
			back_leg_lift = maxf(0.0, -s) * 9.0
			front_leg_lift = maxf(0.0, s) * 9.0
		"attack":
			var p := sin(clampf(anim_time * 13.5, 0.0, PI))
			body_x = p * 26.0
			upper_rot = p * 0.16
			front_leg_rot = -p * 0.24
			back_leg_rot = p * 0.22
			upper_sx = 1.0 + p * 0.12
		"dash_punch":
			var s := sin(anim_time * 24.0)
			body_x = 30.0
			body_y = -5.0
			upper_rot = 0.28
			back_leg_rot = 0.55 + s * 0.18
			front_leg_rot = -0.38 - s * 0.18
			upper_sx = 1.16
			upper_sy = 0.90
		"flurry_kick":
			var k := sin(anim_time * 36.0)
			body_x = 14.0
			body_y = -10.0
			upper_rot = -0.18
			front_leg_rot = -0.78 + k * 0.44
			front_leg_lift = 14.0 + absf(k) * 8.0
			back_leg_rot = 0.26
		"stomp":
			body_y = -6.0
			upper_rot = 0.20
			front_leg_rot = -0.45
			back_leg_rot = 0.35
			front_leg_lift = 12.0
			back_leg_lift = 10.0
		"parry":
			body_x = -8.0
			upper_rot = -0.09
			front_leg_rot = -0.18
			back_leg_rot = 0.20
		"dodge":
			body_x = -24.0
			body_y = -8.0
			upper_rot = -0.22
			front_leg_rot = 0.28
		"hurt":
			body_x = -14.0
			upper_rot = -0.18

	# Dash-Punch blazing crimson afterimages
	if anim_state == "dash_punch" and base_tex != null:
		for g_idx in [1, 2, 3]:
			var gx := -float(g_idx) * 26.0 * float(facing)
			draw_set_transform(Vector2(stagger_shake + gx + body_x * 0.5 * float(facing), -jump_height + body_y), 0.22 * float(facing), Vector2(float(facing) * 1.12, 0.92))
			draw_texture_rect(base_tex, full_rect, false, Color(1.0, 0.32, 0.14, 0.42 / float(g_idx)))

	var root_pos := Vector2(stagger_shake + body_x * float(facing), -jump_height + body_y)

	# 1. Draw Back Leg pivoted cleanly at hip_pivot
	var b_hip_world := root_pos + Vector2(hip_pivot.x * float(facing), hip_pivot.y - back_leg_lift)
	draw_set_transform(b_hip_world, back_leg_rot * float(facing), Vector2(float(facing), 1.0))
	draw_texture_rect(back_leg_tex, Rect2(full_rect.position - hip_pivot, full_rect.size), false, mod.darkened(0.06))

	# 2. Draw Front Leg pivoted cleanly at hip_pivot
	var f_hip_world := root_pos + Vector2(hip_pivot.x * float(facing), hip_pivot.y - front_leg_lift)
	draw_set_transform(f_hip_world, front_leg_rot * float(facing), Vector2(float(facing), 1.0))
	draw_texture_rect(front_leg_tex, Rect2(full_rect.position - hip_pivot, full_rect.size), false, mod)

	# 3. Draw Upper Body on top covering the hip joint seamlessly!
	var u_hip_world := root_pos + Vector2(hip_pivot.x * float(facing), hip_pivot.y)
	draw_set_transform(u_hip_world, upper_rot * float(facing), Vector2(float(facing) * upper_sx, upper_sy))
	draw_texture_rect(upper_tex, Rect2(full_rect.position - hip_pivot, full_rect.size), false, mod)

	# 4. Weapon & Skill VFX overlays anchored to upper body!
	draw_set_transform(root_pos, upper_rot * float(facing), Vector2(float(facing), 1.0))
	if rig_type == "neil":
		_draw_neil_weapon_and_vfx(draw_w, draw_h)
	elif rig_type == "socia" and anim_state == "attack":
		draw_arc(Vector2(draw_w * 0.48, -draw_h * 0.48), 38.0, -1.2, 1.0, 16, Color(0.98, 0.25, 0.38, 0.94), 6.0)
		draw_arc(Vector2(draw_w * 0.42, -draw_h * 0.48), 28.0, -1.0, 0.9, 14, Color(1.0, 0.85, 0.45, 0.90), 3.0)


func _draw_monster_sprite(key: String, target_h: float, is_flying: bool, stagger_shake: float, mod: Color) -> void:
	var tex := _load_tex(SPRITE_PATHS.get(key, SPRITE_PATHS["hellrat"]))
	if tex == null:
		return
	var offset_x := 0.0
	var offset_y := 0.0
	var rot := 0.0
	var sx := 1.0
	var sy := 1.0

	if is_flying:
		offset_y = -66.0 + sin(anim_time * 6.5) * 10.0
		if anim_state == "attack":
			var dive := sin(clampf(anim_time * 10.0, 0.0, PI))
			offset_x = dive * 34.0
			offset_y += dive * 46.0
			rot = dive * 0.28
	else:
		match anim_state:
			"idle":
				var b := sin(anim_time * 4.0)
				sx = 1.0 - b * 0.03
				sy = 1.0 + b * 0.03
			"run":
				var p := anim_time * 12.0
				var hop := absf(sin(p))
				offset_y = -hop * 10.0
				rot = 0.06
				sx = 1.0 + (0.5 - hop) * 0.08
				sy = 1.0 - (0.5 - hop) * 0.08
			"attack":
				var p := sin(clampf(anim_time * 12.5, 0.0, PI))
				offset_x = p * 30.0
				rot = p * 0.16
				sx = 1.0 + p * 0.16
				sy = 1.0 - p * 0.08

	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var fit := target_h / maxf(1.0, th)
	var draw_w := tw * fit
	var draw_h := th * fit
	var rect := Rect2(-draw_w * 0.5, -draw_h, draw_w, draw_h)

	draw_set_transform(
		Vector2(stagger_shake + offset_x * float(facing), -jump_height + offset_y),
		rot * float(facing),
		Vector2(float(facing) * sx, sy)
	)
	draw_texture_rect(tex, rect, false, mod)

	if anim_state == "attack":
		draw_arc(Vector2(draw_w * 0.44, -draw_h * 0.46), 36.0, -1.1, 1.0, 14, Color(1.0, 0.24, 0.18, 0.88), 5.5)


func _draw_neil_weapon_and_vfx(draw_w: float, draw_h: float) -> void:
	var fist := Vector2(draw_w * 0.38, -draw_h * 0.54)
	match weapon_visual:
		"knuckles":
			draw_circle(fist, 9.0, Color(0.95, 0.78, 0.22, 0.72))
		"rebar":
			draw_line(fist + Vector2(-4, 6), fist + Vector2(28, -28), Color(0.10, 0.06, 0.10), 11.0, true)
			draw_line(fist + Vector2(-4, 6), fist + Vector2(28, -28), Color(0.62, 0.58, 0.64), 6.0, true)
			draw_line(fist + Vector2(18, -18), fist + Vector2(30, -34), Color(0.95, 0.90, 0.82), 3.5, true)
		"gauntlets":
			draw_circle(fist, 14.0, Color(1.0, 0.30, 0.14, 0.48))
			draw_circle(fist, 6.0, Color(1.0, 0.82, 0.25, 0.80))
		"cleaver":
			var pts := PackedVector2Array([
				fist + Vector2(0, 6), fist + Vector2(46, -34),
				fist + Vector2(52, -12), fist + Vector2(14, 14)
			])
			draw_colored_polygon(pts, Color(0.76, 0.74, 0.82))
			var closed := PackedVector2Array(pts)
			closed.append(pts[0])
			draw_polyline(closed, Color(0.08, 0.05, 0.08), 3.5, true)
			draw_line(fist + Vector2(14, -6), fist + Vector2(45, -27), Color(0.98, 0.22, 0.28), 3.2)

	match anim_state:
		"attack":
			draw_arc(fist + Vector2(14, 0), 28.0, -1.0, 1.0, 14, Color(1.0, 0.82, 0.45, 0.90), 5.0)
		"dash_punch":
			# Blazing comet cone + shock arcs!
			var cone := PackedVector2Array([
				fist + Vector2(54, 0), fist + Vector2(-8, -32), fist + Vector2(-24, 0), fist + Vector2(-8, 32)
			])
			draw_colored_polygon(cone, Color(1.0, 0.42, 0.12, 0.34))
			draw_arc(fist + Vector2(22, 0), 42.0, -1.15, 1.15, 18, Color(1.0, 0.45, 0.16, 0.95), 7.5)
			draw_arc(fist + Vector2(12, 0), 28.0, -1.0, 1.0, 14, Color(1.0, 0.90, 0.42, 0.95), 4.0)
		"flurry_kick":
			for k in range(4):
				var oy := -draw_h * (0.22 + float(k) * 0.12)
				var ang := -0.9 + float(k) * 0.2
				draw_arc(Vector2(28, oy), 42.0 + float(k) * 5.0, ang, ang + 1.35, 14, Color(1.0, 0.74, 0.24, 0.88), 4.5)
		"parry":
			draw_arc(Vector2(30, -draw_h * 0.50), 58.0, -1.35, 1.35, 24, Color(1.0, 0.84, 0.26, 0.96), 8.0)
			draw_arc(Vector2(30, -draw_h * 0.50), 44.0, -1.2, 1.2, 20, Color(1.0, 0.26, 0.30, 0.92), 4.5)
			draw_arc(Vector2(30, -draw_h * 0.50), 30.0, -1.0, 1.0, 16, Color(1.0, 0.98, 0.80, 0.85), 2.5)
