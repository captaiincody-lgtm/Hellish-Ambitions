extends Node2D
class_name CharacterRig
## Stylized cutesy-yet-edgy dark-fantasy 2D rigged character & monster renderer.
## Supports visible equipment swaps on Neil, Socia's distinct outfit, and unique enemy attack animations.

@export var rig_type: String = "neil"
@export var facing: int = 1  # 1 = right, -1 = left

var anim_state: String = "idle"  # idle, run, attack, dash_punch, flurry_kick, stomp, parry, hurt, dead, telegraph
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

const INK := Color(0.08, 0.05, 0.08, 1.0)


func set_anim(new_state: String, duration: float = 0.0) -> void:
	anim_state = new_state
	state_timer = duration
	if new_state in ["attack", "dash_punch", "flurry_kick", "stomp", "parry", "hurt"]:
		anim_time = 0.0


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
	# Ground shadow
	var shadow_scale := clampf(1.0 - jump_height / 180.0, 0.4, 1.0)
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(shadow_scale, 0.35 * shadow_scale))
	draw_circle(Vector2.ZERO, 28.0, Color(0.0, 0.0, 0.0, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Hellfire overdrive aura behind Neil
	if hellfire_aura and rig_type == "neil":
		var pulse := 1.0 + 0.12 * sin(anim_time * 14.0)
		draw_circle(Vector2(0, -44 - jump_height), 42.0 * pulse, Color(1.0, 0.25, 0.12, 0.24))
		draw_circle(Vector2(0, -44 - jump_height), 28.0 * pulse, Color(1.0, 0.65, 0.15, 0.26))

	# Flip for facing & apply jump height
	var stagger_shake := sin(anim_time * 45.0) * 4.0 if is_staggered else 0.0
	draw_set_transform(Vector2(stagger_shake, -jump_height), 0.0, Vector2(facing, 1.0))

	match rig_type:
		"neil":
			_draw_neil()
		"socia":
			_draw_socia()
		"hellrat":
			_draw_hellrat()
		"hell_raccoon":
			_draw_hell_raccoon()
		"hell_gull":
			_draw_hell_gull()
		"werewolf_scout":
			_draw_werewolf(false, false)
		"werewolf_brute":
			_draw_werewolf(true, false)
		"alpha_wolf":
			_draw_werewolf(true, true)
		"ash_hound":
			_draw_ash_hound()
		"gothic_gargoyle":
			_draw_gargoyle()
		"cinder_brute":
			_draw_cinder_brute()
		"iron_raider":
			_draw_iron_raider()
		"spire_warden":
			_draw_spire_warden()
		_:
			_draw_hellrat()

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Telegraph parry ring!
	if telegraph_ratio > 0.0:
		var r := lerpf(58.0, 18.0, telegraph_ratio)
		var ring_col := Color(1.0, 0.22, 0.16, 0.92) if telegraph_ratio > 0.45 else Color(1.0, 0.78, 0.22, 0.85)
		draw_arc(Vector2(0, -52 - jump_height), r, 0.0, TAU, 28, ring_col, 4.5)
		draw_arc(Vector2(0, -52 - jump_height), 14.0, 0.0, TAU, 16, Color(1.0, 0.95, 0.6, 0.95), 2.5)


func _tint(c: Color) -> Color:
	if flash_white > 0.0:
		return c.lerp(Color.WHITE, flash_white * 0.85)
	if is_staggered:
		return c.lerp(Color(0.85, 0.72, 1.0), 0.35)
	return c


func _pill(a: Vector2, b: Vector2, r: float, fill: Color) -> void:
	draw_line(a, b, INK, r * 2.0 + 4.5, true)
	draw_circle(a, r + 2.2, INK)
	draw_circle(b, r + 2.2, INK)
	var c := _tint(fill)
	draw_line(a, b, c, r * 2.0, true)
	draw_circle(a, r, c)
	draw_circle(b, r, c)


func _outlined_circle(pos: Vector2, r: float, fill: Color) -> void:
	draw_circle(pos, r + 2.4, INK)
	draw_circle(pos, r, _tint(fill))


func _outlined_rect(rect: Rect2, fill: Color) -> void:
	var outer := Rect2(rect.position - Vector2(2.2, 2.2), rect.size + Vector2(4.4, 4.4))
	draw_rect(outer, INK)
	draw_rect(rect, _tint(fill))


func _outlined_poly(pts: PackedVector2Array, fill: Color) -> void:
	draw_colored_polygon(pts, _tint(fill))
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, INK, 2.6, true)


# ---------------- NEIL ----------------
func _draw_neil() -> void:
	var skin := Color(0.90, 0.74, 0.63)
	var jeans := Color(0.24, 0.36, 0.56)
	var hair := Color(0.11, 0.10, 0.13)

	var stride := sin(anim_time * 13.0) if anim_state == "run" else 0.0
	var bob := absf(sin(anim_time * 13.0)) * 4.5 if anim_state == "run" else sin(anim_time * 3.5) * 1.8
	var lean := 0.0
	var punch_ext := 0.0
	var kick_ext := 0.0

	match anim_state:
		"attack":
			punch_ext = sin(clampf(anim_time * 14.0, 0.0, PI)) * 28.0
			lean = 6.0
		"dash_punch":
			punch_ext = 36.0
			lean = 14.0
		"flurry_kick":
			kick_ext = absf(sin(anim_time * 28.0)) * 34.0
			lean = -5.0
		"stomp":
			lean = 4.0
			bob = -6.0
		"parry":
			lean = -6.0
		"hurt":
			lean = -10.0

	var hip := Vector2(lean * 0.4, -30.0 - bob)
	var chest := Vector2(lean, -54.0 - bob)
	var head := Vector2(lean + 2.0, -78.0 - bob)

	# Back leg (torn jeans + barefoot or armored boots)
	var boot_col := skin if armor_visual == "jeans_only" else Color(0.18, 0.14, 0.16)
	var back_foot := Vector2(-8.0 - stride * 14.0, -4.0)
	_pill(hip + Vector2(-4, 2), back_foot + Vector2(0, -10), 6.2, jeans.darkened(0.18))
	_outlined_circle(back_foot, 5.2, boot_col.darkened(0.1))

	# Front leg (with Flurry Kick extension!)
	var front_foot := Vector2(10.0 + stride * 14.0, -4.0)
	if kick_ext > 1.0:
		front_foot = hip + Vector2(26.0 + kick_ext, -2.0 + sin(anim_time * 35.0) * 10.0)
	elif anim_state == "stomp":
		front_foot = hip + Vector2(14.0, 22.0)
	_pill(hip + Vector2(4, 2), front_foot + Vector2(0, -8 if kick_ext < 1.0 else 0.0), 6.5, jeans)
	# Torn jeans fray accent
	draw_line(front_foot + Vector2(-5, -9), front_foot + Vector2(5, -7), Color(0.75, 0.80, 0.90), 2.0)
	_outlined_circle(front_foot, 5.5, boot_col)

	# Torso (bare-chested in Layer 1 jeans_only, visibly upgrades in Layer 2!)
	var torso_col := skin
	match armor_visual:
		"jacket":
			torso_col = Color(0.22, 0.16, 0.18)
		"chain_vest":
			torso_col = Color(0.45, 0.47, 0.52)
		"gothic_plate":
			torso_col = Color(0.20, 0.16, 0.24)
		"infernal_armor":
			torso_col = Color(0.32, 0.10, 0.14)

	_pill(hip, chest, 11.5, torso_col)
	if armor_visual == "jeans_only":
		# Subtle chest line & torn denim waistband
		draw_rect(Rect2(hip.x - 11, hip.y - 5, 22, 9), _tint(jeans))
		draw_line(chest + Vector2(-4, 6), chest + Vector2(7, 6), Color(0.68, 0.50, 0.42), 1.8)
	elif armor_visual == "jacket":
		draw_line(chest + Vector2(3, -8), hip + Vector2(3, 2), Color(0.78, 0.20, 0.24), 3.0)
	elif armor_visual == "gothic_plate" or armor_visual == "infernal_armor":
		# Spiked dark-fantasy shoulder pauldron!
		var p_col := Color(0.32, 0.30, 0.36) if armor_visual == "gothic_plate" else Color(0.75, 0.18, 0.20)
		_outlined_poly(PackedVector2Array([
			chest + Vector2(-14, -10), chest + Vector2(-4, -22), chest + Vector2(4, -10)
		]), p_col)
		if armor_visual == "infernal_armor":
			draw_line(chest + Vector2(-4, -2), hip + Vector2(2, 0), Color(1.0, 0.55, 0.15), 2.5)

	# Back arm
	_pill(chest + Vector2(-6, -2), chest + Vector2(-14 + stride * 8.0, 14), 5.0, skin.darkened(0.1) if armor_visual == "jeans_only" else torso_col.darkened(0.1))

	# Head (cutesy-edgy chunky proportions)
	_outlined_circle(head, 15.5, skin)
	# Messy dark spiky hair
	_outlined_poly(PackedVector2Array([
		head + Vector2(-16, -2), head + Vector2(-18, -14), head + Vector2(-9, -20),
		head + Vector2(-2, -16), head + Vector2(5, -22), head + Vector2(14, -15),
		head + Vector2(16, -5), head + Vector2(8, -10), head + Vector2(-4, -9)
	]), hair)
	# Determined eyes & cheek bandage
	draw_circle(head + Vector2(7, -1), 2.3, INK)
	draw_circle(head + Vector2(7.6, -1.6), 0.9, Color.WHITE)
	draw_line(head + Vector2(3, -5), head + Vector2(11, -3), INK, 2.2)
	draw_rect(Rect2(head.x - 1, head.y + 4, 6, 3), Color(0.95, 0.92, 0.85))

	# Front arm + Equipped Weapon!
	var fist_pos := chest + Vector2(16.0 + punch_ext, 4.0 - punch_ext * 0.15)
	if anim_state == "parry":
		fist_pos = chest + Vector2(18.0, -8.0)
	var sleeve_col := skin if armor_visual == "jeans_only" else torso_col
	_pill(chest + Vector2(4, -2), fist_pos, 5.2, sleeve_col)

	match weapon_visual:
		"knuckles":
			_outlined_circle(fist_pos + Vector2(4, 0), 6.5, Color(0.85, 0.68, 0.25))
		"rebar":
			_pill(fist_pos, fist_pos + Vector2(22, -16), 3.6, Color(0.45, 0.42, 0.44))
			draw_line(fist_pos + Vector2(14, -10), fist_pos + Vector2(22, -20), Color(0.95, 0.90, 0.80), 2.5)
		"gauntlets":
			_outlined_circle(fist_pos + Vector2(5, 0), 9.0, Color(0.52, 0.16, 0.20))
			draw_circle(fist_pos + Vector2(7, 0), 3.2, Color(1.0, 0.58, 0.18))
		"cleaver":
			_outlined_poly(PackedVector2Array([
				fist_pos + Vector2(2, 4), fist_pos + Vector2(34, -22),
				fist_pos + Vector2(38, -8), fist_pos + Vector2(12, 10)
			]), Color(0.75, 0.72, 0.78))
			draw_line(fist_pos + Vector2(12, -4), fist_pos + Vector2(33, -18), Color(0.95, 0.24, 0.28), 2.5)
		_:
			_outlined_circle(fist_pos + Vector2(2, 0), 5.6, skin)

	# Skill VFX arcs
	if anim_state == "dash_punch":
		draw_arc(fist_pos + Vector2(6, 0), 24.0, -0.9, 0.9, 12, Color(1.0, 0.45, 0.18, 0.9), 5.0)
	elif anim_state == "flurry_kick":
		for k in range(3):
			var oy := -14.0 + k * 14.0
			draw_line(hip + Vector2(20, oy), hip + Vector2(56, oy - 4), Color(1.0, 0.72, 0.26, 0.85), 3.5)
	elif anim_state == "parry":
		draw_arc(chest + Vector2(22, -4), 34.0, -1.15, 1.15, 18, Color(1.0, 0.78, 0.25, 0.95), 5.5)
		draw_arc(chest + Vector2(22, -4), 26.0, -1.0, 1.0, 14, Color(1.0, 0.25, 0.28, 0.9), 3.0)


# ---------------- SOCIA ----------------
func _draw_socia() -> void:
	var skin := Color(0.93, 0.78, 0.68)
	var hair := Color(0.74, 0.62, 0.36)  # Dirty blonde
	var shirt := Color(0.48, 0.49, 0.52)  # Torn grey long-sleeved t-shirt
	var pants := Color(0.14, 0.13, 0.16)  # Black pants
	var sneakers := Color(0.86, 0.18, 0.22)  # Red sneakers!

	var stride := sin(anim_time * 13.5) if anim_state == "run" else 0.0
	var bob := absf(sin(anim_time * 13.5)) * 4.0 if anim_state == "run" else sin(anim_time * 3.8) * 1.5
	var slash := sin(clampf(anim_time * 16.0, 0.0, PI)) * 28.0 if anim_state == "attack" else 0.0

	var hip := Vector2(0, -28.0 - bob)
	var chest := Vector2(2, -50.0 - bob)
	var head := Vector2(3, -72.0 - bob)

	# Legs (black pants + red sneakers!)
	var bf := Vector2(-7 - stride * 12.0, -4)
	var ff := Vector2(8 + stride * 12.0, -4)
	_pill(hip + Vector2(-3, 2), bf + Vector2(0, -8), 5.2, pants)
	_outlined_rect(Rect2(bf.x - 5, bf.y - 4, 13, 7), sneakers)
	draw_line(bf + Vector2(-4, 2), bf + Vector2(7, 2), Color.WHITE, 2.0)

	_pill(hip + Vector2(3, 2), ff + Vector2(0, -8), 5.4, pants)
	_outlined_rect(Rect2(ff.x - 5, ff.y - 4, 13, 7), sneakers)
	draw_line(ff + Vector2(-4, 2), ff + Vector2(7, 2), Color.WHITE, 2.0)

	# Torn grey long-sleeved t-shirt
	_pill(hip, chest, 9.5, shirt)
	draw_line(hip + Vector2(-7, -2), hip + Vector2(-2, -6), INK, 2.0)  # torn hem detail

	# Back dirty-blonde hair locks
	_outlined_poly(PackedVector2Array([
		head + Vector2(-15, -4), head + Vector2(-18, 15), head + Vector2(-6, 14), head + Vector2(-5, -4)
	]), hair.darkened(0.15))

	# Head
	_outlined_circle(head, 14.0, skin)
	# Messy dirty-blonde hair bangs
	_outlined_poly(PackedVector2Array([
		head + Vector2(-15, 2), head + Vector2(-14, -14), head + Vector2(-2, -18),
		head + Vector2(11, -14), head + Vector2(15, -3), head + Vector2(6, -8), head + Vector2(-6, -6)
	]), hair)
	draw_circle(head + Vector2(6.5, -1), 2.1, INK)
	draw_circle(head + Vector2(7.0, -1.5), 0.8, Color(0.95, 0.90, 0.55))

	# Long-sleeved grey arm + scrap pipe blade
	var hand := chest + Vector2(15 + slash, 5)
	_pill(chest + Vector2(3, -2), hand, 4.4, shirt)
	_outlined_circle(hand, 4.0, skin)
	_pill(hand, hand + Vector2(16, -10), 2.6, Color(0.70, 0.72, 0.76))
	if slash > 4.0:
		draw_arc(hand + Vector2(8, -4), 22.0, -1.1, 0.9, 12, Color(0.95, 0.25, 0.35, 0.9), 4.0)


# ---------------- LAYER 1 MONSTERS ----------------
func _draw_hellrat() -> void:
	var fur := Color(0.32, 0.24, 0.28)
	var lunge := sin(clampf(anim_time * 12.0, 0.0, PI)) * 22.0 if anim_state == "attack" else 0.0
	var scurry := sin(anim_time * 16.0) * 5.0
	# Whip tail
	draw_polyline(PackedVector2Array([
		Vector2(-20, -14), Vector2(-34, -22 + scurry * 0.5), Vector2(-46, -12 - scurry * 0.4)
	]), Color(0.75, 0.32, 0.36), 4.0, true)
	# Hunched body
	_pill(Vector2(-16 + lunge * 0.3, -18), Vector2(12 + lunge, -20), 14.0, fur)
	# Legs
	_pill(Vector2(-12, -10), Vector2(-15 - scurry, -2), 4.0, fur.darkened(0.2))
	_pill(Vector2(10 + lunge * 0.5, -10), Vector2(14 + scurry + lunge * 0.6, -2), 4.0, fur.darkened(0.2))
	# Head & snout
	var h := Vector2(22 + lunge, -23)
	_outlined_circle(h - Vector2(6, 11), 6.5, Color(0.55, 0.25, 0.30))
	_outlined_poly(PackedVector2Array([h + Vector2(-10, -10), h + Vector2(16, -2), h + Vector2(-8, 8)]), fur.lightened(0.08))
	# Glowing crimson eye & fang
	draw_circle(h + Vector2(2, -4), 3.0, Color(1.0, 0.18, 0.16))
	draw_line(h + Vector2(8, 2), h + Vector2(11, 8), Color.WHITE, 2.4)


func _draw_hell_raccoon() -> void:
	var fur := Color(0.36, 0.34, 0.38)
	var pounce := sin(clampf(anim_time * 11.0, 0.0, PI)) * 24.0 if anim_state == "attack" else 0.0
	var hop := absf(sin(anim_time * 12.0)) * 5.0
	# Ringed fluffy tail
	for i in range(4):
		var col := Color(0.14, 0.12, 0.15) if i % 2 == 0 else Color(0.60, 0.55, 0.52)
		_outlined_circle(Vector2(-20 - i * 8, -22 - i * 3 + hop * 0.5), 7.5 - i * 0.6, col)
	# Body
	_pill(Vector2(-12 + pounce * 0.3, -22 - hop), Vector2(10 + pounce * 0.8, -28 - hop), 15.0, fur)
	# Bandit mask head
	var h := Vector2(20 + pounce, -34 - hop)
	_outlined_circle(h, 13.0, fur.lightened(0.1))
	draw_rect(Rect2(h.x - 4, h.y - 6, 15, 7), Color(0.10, 0.08, 0.12))
	draw_circle(h + Vector2(5, -3), 2.8, Color(1.0, 0.62, 0.14))
	# Pointy ears
	_outlined_poly(PackedVector2Array([h + Vector2(-8, -10), h + Vector2(-4, -20), h + Vector2(2, -11)]), fur)
	# Slashing trash claws!
	var claw := Vector2(24 + pounce * 1.2, -16 - hop)
	_pill(Vector2(10 + pounce * 0.6, -24 - hop), claw, 4.5, Color(0.20, 0.18, 0.22))
	if pounce > 4.0:
		for k in range(3):
			draw_line(claw, claw + Vector2(14, -8 + k * 7), Color(1.0, 0.45, 0.22), 2.5)


func _draw_hell_gull() -> void:
	var body_col := Color(0.76, 0.72, 0.74)
	var wing_col := Color(0.26, 0.22, 0.28)
	var dive := sin(clampf(anim_time * 10.0, 0.0, PI)) if anim_state == "attack" else 0.0
	var hover_y := -74.0 + sin(anim_time * 6.5) * 9.0 + dive * 42.0
	var dive_x := dive * 28.0
	var flap := sin(anim_time * 16.0) * 20.0

	var c := Vector2(dive_x, hover_y)
	# Back wing
	_outlined_poly(PackedVector2Array([c, c + Vector2(-26, -16 + flap), c + Vector2(-8, 6)]), wing_col.darkened(0.15))
	# Body
	_pill(c + Vector2(-14, 2), c + Vector2(12, -2), 11.0, body_col)
	# Front wing
	_outlined_poly(PackedVector2Array([c + Vector2(-2, -2), c + Vector2(-18, -24 - flap), c + Vector2(10, -8)]), wing_col)
	# Head & jagged glowing beak
	var h := c + Vector2(16, -6)
	_outlined_circle(h, 9.0, body_col)
	_outlined_poly(PackedVector2Array([h + Vector2(6, -3), h + Vector2(24, 3), h + Vector2(5, 5)]), Color(0.95, 0.55, 0.14))
	draw_circle(h + Vector2(3, -2), 2.5, Color(1.0, 0.15, 0.15))


func _draw_werewolf(is_heavy: bool, is_alpha: bool) -> void:
	var fur := Color(0.56, 0.58, 0.64) if is_alpha else (Color(0.24, 0.21, 0.26) if is_heavy else Color(0.35, 0.31, 0.36))
	var leather := Color(0.28, 0.14, 0.14)
	var stride := sin(anim_time * 11.0) if anim_state == "run" else 0.0
	var slash := sin(clampf(anim_time * 11.0, 0.0, PI)) * 30.0 if anim_state == "attack" else 0.0
	var h_scale := 1.18 if is_alpha else (1.12 if is_heavy else 1.0)

	var hip := Vector2(-4, -36 * h_scale)
	var chest := Vector2(6, -66 * h_scale)
	var head := Vector2(16, -86 * h_scale)

	# Tail
	_pill(hip + Vector2(-8, 2), hip + Vector2(-28, -10), 6.0, fur.darkened(0.1))
	# Muscular legs
	_pill(hip, Vector2(-12 - stride * 12, -4), 7.5, fur.darkened(0.15))
	_pill(hip + Vector2(6, 2), Vector2(12 + stride * 12, -4), 8.0, fur)
	# Muscular torso + dark fantasy leather harness for Valkra
	_pill(hip, chest, 16.0 if is_heavy or is_alpha else 13.0, fur)
	if is_alpha:
		draw_line(chest + Vector2(-12, -10), hip + Vector2(10, 4), leather, 6.0)
		draw_line(chest + Vector2(12, -10), hip + Vector2(-10, 4), leather, 6.0)
		_outlined_circle(chest + Vector2(0, -14), 5.0, Color(0.90, 0.85, 0.72))  # bone trophy
	# Wolf head & snarling snout
	_outlined_circle(head, 15.0, fur)
	_outlined_poly(PackedVector2Array([head + Vector2(6, -6), head + Vector2(26, 2), head + Vector2(6, 10)]), fur.lightened(0.08))
	_outlined_poly(PackedVector2Array([head + Vector2(-10, -10), head + Vector2(-14, -28), head + Vector2(-1, -13)]), fur)
	_outlined_poly(PackedVector2Array([head + Vector2(2, -11), head + Vector2(6, -26), head + Vector2(11, -10)]), fur)
	draw_circle(head + Vector2(7, -3), 3.2, Color(1.0, 0.76, 0.14))
	# Clawed arm
	var claw := chest + Vector2(24 + slash, 8 - slash * 0.2)
	_pill(chest + Vector2(4, -2), claw, 6.8, fur)
	for k in range(3):
		draw_line(claw, claw + Vector2(13, -7 + k * 7), Color(0.95, 0.90, 0.85), 2.6)
	if slash > 6.0:
		draw_arc(claw + Vector2(8, 0), 28.0, -1.2, 1.0, 14, Color(1.0, 0.22, 0.20, 0.92), 5.0)


# ---------------- LAYER 2 MONSTERS ----------------
func _draw_ash_hound() -> void:
	var body := Color(0.20, 0.16, 0.20)
	var lunge := sin(clampf(anim_time * 13.0, 0.0, PI)) * 26.0 if anim_state == "attack" else 0.0
	var run := sin(anim_time * 15.0) * 10.0
	_pill(Vector2(-18 + lunge * 0.3, -24), Vector2(14 + lunge, -28), 12.0, body)
	_pill(Vector2(-14, -18), Vector2(-18 - run, -3), 4.5, body)
	_pill(Vector2(10 + lunge * 0.5, -18), Vector2(14 + run + lunge * 0.6, -3), 4.5, body)
	# Flaming ember mane
	_outlined_poly(PackedVector2Array([
		Vector2(4 + lunge * 0.7, -38), Vector2(12 + lunge * 0.8, -54), Vector2(20 + lunge * 0.9, -36)
	]), Color(1.0, 0.42, 0.12))
	var h := Vector2(24 + lunge, -32)
	_outlined_poly(PackedVector2Array([h + Vector2(-10, -10), h + Vector2(18, -2), h + Vector2(-8, 9)]), body.lightened(0.08))
	draw_circle(h + Vector2(4, -3), 3.0, Color(1.0, 0.55, 0.12))


func _draw_gargoyle() -> void:
	var stone := Color(0.36, 0.34, 0.40)
	var dive := sin(clampf(anim_time * 10.0, 0.0, PI)) if anim_state == "attack" else 0.0
	var cy := -66.0 + sin(anim_time * 5.2) * 8.0 + dive * 34.0
	var cx := dive * 24.0
	var flap := sin(anim_time * 12.0) * 16.0
	var c := Vector2(cx, cy)
	# Gothic bat-stone wings
	_outlined_poly(PackedVector2Array([c, c + Vector2(-34, -26 - flap), c + Vector2(-24, 8), c + Vector2(-6, 4)]), stone.darkened(0.2))
	_pill(c + Vector2(-4, 10), c + Vector2(6, -12), 13.0, stone)
	# Horned head
	var h := c + Vector2(10, -24)
	_outlined_circle(h, 11.0, stone.lightened(0.08))
	_outlined_poly(PackedVector2Array([h + Vector2(-6, -8), h + Vector2(-14, -24), h + Vector2(0, -11)]), Color(0.22, 0.18, 0.24))
	_outlined_poly(PackedVector2Array([h + Vector2(4, -8), h + Vector2(14, -24), h + Vector2(9, -6)]), Color(0.22, 0.18, 0.24))
	draw_circle(h + Vector2(5, -2), 2.8, Color(1.0, 0.32, 0.16))


func _draw_cinder_brute() -> void:
	var armor := Color(0.24, 0.18, 0.22)
	var swing := sin(clampf(anim_time * 9.0, 0.0, PI)) if anim_state == "attack" else 0.0
	var stride := sin(anim_time * 8.0) * 8.0 if anim_state == "run" else 0.0
	var hip := Vector2(-4, -36)
	var chest := Vector2(4, -74)
	_pill(hip, Vector2(-14 - stride, -4), 9.5, armor.darkened(0.15))
	_pill(hip + Vector2(8, 0), Vector2(14 + stride, -4), 9.5, armor)
	_pill(hip, chest, 22.0, armor)
	# Glowing cinder chest core
	draw_circle(chest + Vector2(6, 6), 8.0, Color(1.0, 0.38, 0.12))
	_outlined_circle(chest + Vector2(8, -24), 13.5, armor.lightened(0.1))
	draw_circle(chest + Vector2(14, -26), 3.0, Color(1.0, 0.72, 0.18))
	# Spiked iron club
	var hand := chest + Vector2(20 + swing * 24, 6 + swing * 18)
	_pill(chest + Vector2(6, -4), hand, 8.0, armor)
	_pill(hand, hand + Vector2(20, -28 + swing * 48), 7.5, Color(0.38, 0.32, 0.36))


func _draw_iron_raider() -> void:
	var coat := Color(0.26, 0.20, 0.22)
	var stride := sin(anim_time * 12.0) * 11.0 if anim_state == "run" else 0.0
	var swing := sin(clampf(anim_time * 12.0, 0.0, PI)) * 28.0 if anim_state == "attack" else 0.0
	var hip := Vector2(0, -30)
	var chest := Vector2(3, -56)
	_pill(hip, Vector2(-10 - stride, -4), 6.0, coat.darkened(0.2))
	_pill(hip, Vector2(10 + stride, -4), 6.0, coat.darkened(0.1))
	_pill(hip, chest, 12.0, coat)
	# Hooded metal mask head
	var head := Vector2(5, -76)
	_outlined_circle(head, 13.5, Color(0.16, 0.13, 0.16))
	draw_rect(Rect2(head.x + 1, head.y - 4, 10, 4), Color(1.0, 0.28, 0.20))
	var hand := chest + Vector2(16 + swing, 4)
	_pill(chest + Vector2(4, -2), hand, 5.0, coat)
	_outlined_poly(PackedVector2Array([hand, hand + Vector2(26, -14), hand + Vector2(28, -2), hand + Vector2(8, 8)]), Color(0.62, 0.60, 0.64))


func _draw_spire_warden() -> void:
	var plate := Color(0.18, 0.14, 0.22)
	var trim := Color(0.88, 0.20, 0.26)
	var swing := sin(clampf(anim_time * 9.5, 0.0, PI)) if anim_state == "attack" else 0.0
	var hip := Vector2(-4, -44)
	var chest := Vector2(4, -88)
	# Tattered cloak
	_outlined_poly(PackedVector2Array([chest + Vector2(-14, -8), Vector2(-38, -8), Vector2(-10, -14)]), Color(0.35, 0.08, 0.12))
	_pill(hip, Vector2(-14, -4), 9.0, plate)
	_pill(hip + Vector2(8, 0), Vector2(14, -4), 9.0, plate)
	_pill(hip, chest, 21.0, plate)
	# Gothic spiked crown helmet
	var head := chest + Vector2(4, -28)
	_outlined_circle(head, 15.0, plate.lightened(0.08))
	for sx in [-10, 0, 10]:
		_outlined_poly(PackedVector2Array([head + Vector2(sx - 4, -12), head + Vector2(sx, -30), head + Vector2(sx + 4, -12)]), trim)
	draw_line(head + Vector2(2, -2), head + Vector2(13, -2), Color(1.0, 0.65, 0.15), 4.0)
	# Hell-halberd
	var hand := chest + Vector2(24 + swing * 22, 6)
	_pill(chest + Vector2(8, -4), hand, 7.5, plate)
	_pill(hand + Vector2(-12, 24), hand + Vector2(24, -48 + swing * 58), 4.2, Color(0.45, 0.42, 0.48))
	_outlined_poly(PackedVector2Array([
		hand + Vector2(20, -44 + swing * 58), hand + Vector2(44, -30 + swing * 58), hand + Vector2(24, -14 + swing * 58)
	]), trim)
