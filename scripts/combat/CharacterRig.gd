extends Node2D
class_name CharacterRig
## Illustrated 2D sprite renderer & Postknight 2-style dynamic animator for Hellish Ambitions.
## Uses illustrated RGBA sprites for Neil, Socia, and all Layer 1 & 2 monsters with squash-and-stretch,
## dash afterimages, skill VFX arcs, weapon accents, hit-flash, and parry telegraph rings.

@export var rig_type: String = "neil"
@export var facing: int = 1  # 1 = right, -1 = left

var anim_state: String = "idle"  # idle, run, attack, dash_punch, flurry_kick, stomp, parry, hurt, dead
var anim_time: float = 0.0
var state_timer: float = 0.0
var flash_white: float = 0.0
var hellfire_aura: bool = false
var telegraph_ratio: float = 0.0  # >0 shows crimson/gold parry ring
var jump_height: float = 0.0
var is_staggered: bool = false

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

const TARGET_HEIGHTS := {
	"neil": 144.0,
	"socia": 138.0,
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
	if new_state in ["attack", "dash_punch", "flurry_kick", "stomp", "parry", "hurt"]:
		anim_time = 0.0


func _get_sprite_texture() -> Texture2D:
	var key := rig_type
	if rig_type == "neil":
		key = "neil_base" if armor_visual == "jeans_only" else "neil_armored"
	if _tex_cache.has(key):
		return _tex_cache[key]
	var path: String = SPRITE_PATHS.get(key, SPRITE_PATHS["hellrat"])
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		_tex_cache[key] = tex
		return tex
	return null


func _process(delta: float) -> void:
	anim_time += delta
	if state_timer > 0.0:
		state_timer -= delta
		if state_timer <= 0.0 and anim_state != "dead":
			anim_state = "idle"
	if flash_white > 0.0:
		flash_white = maxf(0.0, flash_white - delta * 5.0)
	queue_redraw()


func _draw() -> void:
	var tex := _get_sprite_texture()
	var is_flying := (rig_type == "hell_gull" or rig_type == "gothic_gargoyle")
	var target_h: float = float(TARGET_HEIGHTS.get(rig_type, 132.0))

	# Dynamic Postknight-style procedural sprite transform
	var offset_x := 0.0
	var offset_y := 0.0
	var rot := 0.0
	var sx := 1.0
	var sy := 1.0

	if is_flying:
		var hover := -68.0 + sin(anim_time * 6.5) * 10.0
		offset_y = hover
		if anim_state == "attack":
			var dive := sin(clampf(anim_time * 10.0, 0.0, PI))
			offset_x = dive * 34.0
			offset_y += dive * 46.0
			rot = dive * 0.28
			sx = 1.0 + dive * 0.14
			sy = 1.0 - dive * 0.08
	else:
		match anim_state:
			"idle":
				var breath := sin(anim_time * 4.0)
				sx = 1.0 - breath * 0.025
				sy = 1.0 + breath * 0.03
			"run":
				var phase := anim_time * 14.0
				var hop := absf(sin(phase))
				offset_y = -hop * 12.0
				rot = 0.08 + sin(phase) * 0.05
				sx = 1.0 + (0.5 - hop) * 0.09
				sy = 1.0 - (0.5 - hop) * 0.09
			"attack":
				var p := sin(clampf(anim_time * 13.5, 0.0, PI))
				offset_x = p * 28.0
				rot = p * 0.14
				sx = 1.0 + p * 0.16
				sy = 1.0 - p * 0.09
			"dash_punch":
				offset_x = 34.0
				rot = 0.22
				sx = 1.24
				sy = 0.86
			"flurry_kick":
				var cyc := sin(anim_time * 32.0)
				offset_x = 16.0 + absf(cyc) * 18.0
				offset_y = -10.0 - absf(cyc) * 8.0
				rot = -0.14 + cyc * 0.18
				sx = 1.14
				sy = 0.94
			"stomp":
				rot = sin(anim_time * 10.0) * 0.22
				sx = 0.92
				sy = 1.14
			"parry":
				offset_x = -6.0
				rot = -0.10
				sx = 0.94
				sy = 1.06
			"hurt":
				offset_x = -14.0
				rot = -0.18
				sx = 0.90
				sy = 1.10

	var stagger_shake := sin(anim_time * 45.0) * 5.0 if is_staggered else 0.0

	# Ground shadow
	var shadow_scale := clampf(1.0 - (jump_height + absf(minf(0.0, offset_y))) / 220.0, 0.42, 1.0)
	var shadow_r := target_h * 0.30
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(shadow_scale, 0.30 * shadow_scale))
	draw_circle(Vector2.ZERO, shadow_r, Color(0.0, 0.0, 0.0, 0.48))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Hellfire overdrive aura behind Neil
	if hellfire_aura and rig_type == "neil":
		var pulse := 1.0 + 0.12 * sin(anim_time * 14.0)
		draw_circle(Vector2(0, -target_h * 0.48 - jump_height), 64.0 * pulse, Color(1.0, 0.22, 0.10, 0.26))
		draw_circle(Vector2(0, -target_h * 0.48 - jump_height), 42.0 * pulse, Color(1.0, 0.68, 0.16, 0.30))

	# Infernal Hauberk subtle ember halo for endgame armor
	if rig_type == "neil" and armor_visual == "infernal_armor":
		var ep := 1.0 + 0.08 * sin(anim_time * 8.0)
		draw_circle(Vector2(0, -target_h * 0.45 - jump_height), 52.0 * ep, Color(0.95, 0.18, 0.14, 0.18))

	if tex != null:
		var tw := float(tex.get_width())
		var th := float(tex.get_height())
		var fit := target_h / maxf(1.0, th)
		var draw_w := tw * fit
		var draw_h := th * fit
		var rect := Rect2(-draw_w * 0.5, -draw_h, draw_w, draw_h)

		# Dash-punch crimson afterimage ghosts!
		if anim_state == "dash_punch":
			for g_idx in [1, 2]:
				var gx := -float(g_idx) * 26.0 * float(facing)
				draw_set_transform(Vector2(stagger_shake + gx, -jump_height + offset_y), rot * float(facing), Vector2(float(facing) * sx, sy))
				draw_texture_rect(tex, rect, false, Color(1.0, 0.35, 0.16, 0.38 / float(g_idx)))

		# Main sprite draw with hit-flash / stagger tint
		var mod := Color.WHITE
		if flash_white > 0.0:
			mod = Color(1.0 + flash_white * 1.8, 1.0 + flash_white * 1.8, 1.0 + flash_white * 1.8, 1.0)
		elif is_staggered:
			mod = Color(0.88, 0.78, 1.0, 1.0)
		elif rig_type == "neil" and armor_visual == "chain_vest":
			mod = Color(0.94, 0.96, 1.0, 1.0)
		elif rig_type == "neil" and armor_visual == "infernal_armor":
			mod = Color(1.06, 0.92, 0.90, 1.0)

		draw_set_transform(
			Vector2(stagger_shake + offset_x * float(facing), -jump_height + offset_y),
			rot * float(facing),
			Vector2(float(facing) * sx, sy)
		)
		draw_texture_rect(tex, rect, false, mod)

		# Neil equipped weapon visual overlay & combat slash/impact VFX
		if rig_type == "neil":
			_draw_neil_weapon_and_vfx(draw_w, draw_h)
		elif rig_type == "socia" and anim_state == "attack":
			draw_arc(Vector2(draw_w * 0.45, -draw_h * 0.48), 34.0, -1.1, 0.95, 14, Color(0.95, 0.25, 0.38, 0.92), 5.0)
		elif anim_state == "attack":
			draw_arc(Vector2(draw_w * 0.44, -draw_h * 0.46), 34.0, -1.1, 1.0, 14, Color(1.0, 0.24, 0.18, 0.85), 5.5)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Telegraph parry ring!
	if telegraph_ratio > 0.0:
		var r := lerpf(66.0, 18.0, telegraph_ratio)
		var ring_col := Color(1.0, 0.20, 0.16, 0.95) if telegraph_ratio > 0.45 else Color(1.0, 0.82, 0.22, 0.90)
		var ring_y := -target_h * 0.56 - jump_height + (offset_y if is_flying else 0.0)
		draw_arc(Vector2(0, ring_y), r, 0.0, TAU, 30, ring_col, 5.0)
		draw_arc(Vector2(0, ring_y), 16.0, 0.0, TAU, 16, Color(1.0, 0.96, 0.65, 0.95), 3.0)


func _draw_neil_weapon_and_vfx(draw_w: float, draw_h: float) -> void:
	var fist := Vector2(draw_w * 0.36, -draw_h * 0.54)
	match weapon_visual:
		"knuckles":
			draw_circle(fist, 9.0, Color(0.95, 0.76, 0.22, 0.68))
		"rebar":
			draw_line(fist + Vector2(-4, 6), fist + Vector2(28, -28), Color(0.10, 0.06, 0.10), 11.0, true)
			draw_line(fist + Vector2(-4, 6), fist + Vector2(28, -28), Color(0.62, 0.58, 0.64), 6.0, true)
			draw_line(fist + Vector2(18, -18), fist + Vector2(30, -34), Color(0.95, 0.90, 0.82), 3.5, true)
		"gauntlets":
			draw_circle(fist, 13.0, Color(1.0, 0.30, 0.14, 0.45))
			draw_circle(fist, 6.0, Color(1.0, 0.78, 0.25, 0.75))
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
			draw_arc(fist + Vector2(14, 0), 26.0, -0.95, 0.95, 14, Color(1.0, 0.82, 0.45, 0.88), 4.5)
		"dash_punch":
			draw_arc(fist + Vector2(18, 0), 38.0, -1.1, 1.1, 16, Color(1.0, 0.45, 0.16, 0.95), 6.5)
			draw_arc(fist + Vector2(10, 0), 26.0, -0.9, 0.9, 12, Color(1.0, 0.86, 0.35, 0.92), 3.5)
		"flurry_kick":
			for k in range(4):
				var oy := -draw_h * (0.24 + float(k) * 0.12)
				draw_line(Vector2(18, oy), Vector2(72, oy - 6), Color(1.0, 0.74, 0.24, 0.90), 4.2)
		"parry":
			draw_arc(Vector2(28, -draw_h * 0.50), 54.0, -1.25, 1.25, 22, Color(1.0, 0.82, 0.24, 0.96), 7.0)
			draw_arc(Vector2(28, -draw_h * 0.50), 42.0, -1.1, 1.1, 18, Color(1.0, 0.25, 0.28, 0.90), 4.0)
