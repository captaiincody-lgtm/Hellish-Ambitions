extends Node2D
class_name AnimatedBackdrop
## Living atmospheric backdrop renderer for Title Screen, Layer 1 (90s Ruins), and Layer 2 (Gothic Inferno).
## Adds animated GPUParticles2D ash/embers, swaying thorny vines, flickering 90s storefront neon,
## pulsing molten cracks, rising abyssal mist, and roaring background gothic hellfires!

@export var mode: String = "layer1"  # "title", "layer1", "layer2"

var scroll_x: float = 0.0
var _time: float = 0.0
var _bg_tex: Texture2D
var _ember_gpu: GPUParticles2D
var _mist_gpu: GPUParticles2D

const VIEW_W := 1280.0
const VIEW_H := 720.0


func _ready() -> void:
	configure(mode)


func configure(new_mode: String) -> void:
	mode = new_mode
	var path := "res://assets/art/backgrounds/layer1_city_bg.png"
	if mode == "layer2":
		path = "res://assets/art/backgrounds/layer2_gothic_ruins_bg.png"
	elif mode == "title":
		path = "res://assets/art/backgrounds/title_gates_bg.png"
	if ResourceLoader.exists(path):
		_bg_tex = load(path)
	_rebuild_particles()
	queue_redraw()


func _make_dot_tex(sz: int, c0: Color, c1: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_offset(0, 0.0)
	g.set_color(0, c0)
	g.set_offset(1, 1.0)
	g.set_color(1, c1)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = sz
	t.height = sz
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t


func _rebuild_particles() -> void:
	if _ember_gpu != null:
		_ember_gpu.queue_free()
		_ember_gpu = null
	if _mist_gpu != null:
		_mist_gpu.queue_free()
		_mist_gpu = null

	var glow := _make_dot_tex(20, Color(1, 1, 1, 1), Color(1, 1, 1, 0))
	var puff := _make_dot_tex(64, Color(1, 1, 1, 0.38), Color(1, 1, 1, 0))

	# 1. Floating Embers / Ash GPUParticles2D
	_ember_gpu = GPUParticles2D.new()
	_ember_gpu.position = Vector2(VIEW_W * 0.5, VIEW_H * 0.65)
	_ember_gpu.amount = 42 if mode == "layer2" else 28
	_ember_gpu.lifetime = 3.8
	_ember_gpu.preprocess = 2.0
	_ember_gpu.texture = glow
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_ember_gpu.material = cm

	var em := ParticleProcessMaterial.new()
	em.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	em.emission_box_extents = Vector3(VIEW_W * 0.55, VIEW_H * 0.45, 0.0)
	if mode == "layer1":
		# Drifting wind-blown ash & dim crimson sparks
		em.direction = Vector3(-1.0, -0.25, 0.0)
		em.spread = 28.0
		em.initial_velocity_min = 35.0
		em.initial_velocity_max = 95.0
		em.gravity = Vector3(-15.0, -12.0, 0.0)
		em.scale_min = 0.16
		em.scale_max = 0.42
		em.color = Color(1.0, 0.58, 0.34, 0.72)
	elif mode == "layer2":
		# Intense rising gothic inferno embers!
		em.direction = Vector3(-0.35, -1.0, 0.0)
		em.spread = 32.0
		em.initial_velocity_min = 65.0
		em.initial_velocity_max = 175.0
		em.gravity = Vector3(-20.0, -35.0, 0.0)
		em.scale_min = 0.22
		em.scale_max = 0.65
		em.color = Color(1.0, 0.45, 0.14, 0.90)
	else:
		# Title screen rising crimson abyss sparks
		em.direction = Vector3(0.0, -1.0, 0.0)
		em.spread = 24.0
		em.initial_velocity_min = 40.0
		em.initial_velocity_max = 110.0
		em.gravity = Vector3(0.0, -25.0, 0.0)
		em.scale_min = 0.20
		em.scale_max = 0.55
		em.color = Color(1.0, 0.30, 0.22, 0.85)
	_ember_gpu.process_material = em
	_ember_gpu.emitting = true
	add_child(_ember_gpu)

	# 2. Atmospheric Drifting Smoke / Abyssal Mist GPUParticles2D
	_mist_gpu = GPUParticles2D.new()
	_mist_gpu.position = Vector2(VIEW_W * 0.5, VIEW_H * (0.84 if mode == "title" else 0.42))
	_mist_gpu.amount = 18
	_mist_gpu.lifetime = 5.5
	_mist_gpu.preprocess = 3.0
	_mist_gpu.texture = puff
	var mm := ParticleProcessMaterial.new()
	mm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mm.emission_box_extents = Vector3(VIEW_W * 0.55, 110.0, 0.0)
	mm.direction = Vector3(-1.0 if mode != "title" else 0.0, -0.35, 0.0)
	mm.spread = 22.0
	mm.initial_velocity_min = 18.0
	mm.initial_velocity_max = 52.0
	mm.gravity = Vector3(0.0, -10.0, 0.0)
	mm.scale_min = 2.4
	mm.scale_max = 4.6
	if mode == "title":
		mm.color = Color(0.75, 0.10, 0.18, 0.36)
	elif mode == "layer2":
		mm.color = Color(0.28, 0.08, 0.10, 0.34)
	else:
		mm.color = Color(0.24, 0.12, 0.22, 0.28)
	_mist_gpu.process_material = mm
	_mist_gpu.emitting = true
	add_child(_mist_gpu)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	# 1. Painted Backdrop (scrolling seamlessly in combat, gentle atmospheric breathing on menus!)
	if _bg_tex != null:
		if mode == "title":
			var zoom := 1.02 + 0.02 * sin(_time * 0.55)
			var w := VIEW_W * zoom
			var h := VIEW_H * zoom
			draw_texture_rect(_bg_tex, Rect2((VIEW_W - w) * 0.5, (VIEW_H - h) * 0.5, w, h), false)
		else:
			var ox := -fmod(scroll_x * 0.25, VIEW_W)
			draw_texture_rect(_bg_tex, Rect2(ox, 0, VIEW_W, VIEW_H), false)
			draw_texture_rect(_bg_tex, Rect2(ox + VIEW_W, 0, VIEW_W, VIEW_H), false)
	else:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.10, 0.04, 0.08))

	# 2. Mode-Specific Living Environmental Animations!
	match mode:
		"title":
			_draw_title_atmosphere()
		"layer1":
			_draw_layer1_atmosphere()
		"layer2":
			_draw_layer2_atmosphere()


func _draw_title_atmosphere() -> void:
	# Pulsing abyssal red vortex glow beneath the open Gates of Hell
	var pulse := 0.55 + 0.45 * sin(_time * 2.2)
	draw_circle(Vector2(VIEW_W * 0.5, VIEW_H * 0.86), 290.0 + pulse * 38.0, Color(0.95, 0.12, 0.20, 0.14 + pulse * 0.08))
	draw_circle(Vector2(VIEW_W * 0.5, VIEW_H * 0.86), 170.0 + pulse * 22.0, Color(1.0, 0.32, 0.16, 0.12 + pulse * 0.07))
	# Chained pillar glowing rune pulse on left & right pillars
	for px in [185.0, 1095.0]:
		var gp := 0.5 + 0.5 * sin(_time * 3.1 + px * 0.01)
		draw_circle(Vector2(px, 370.0), 85.0, Color(1.0, 0.18, 0.22, 0.08 + gp * 0.08))


func _draw_layer1_atmosphere() -> void:
	# Subtle dark wash for foreground pop
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.05, 0.02, 0.06, 0.18))

	# Flickering broken late-90s storefront neon signs (scrolling with mid-layer!)
	var ox := -fmod(scroll_x * 0.25, VIEW_W)
	var signs := [
		{"x": 215.0, "y": 382.0, "w": 110.0, "h": 26.0, "col": Color(0.35, 0.92, 0.55), "seed": 1.1},
		{"x": 345.0, "y": 382.0, "w": 92.0, "h": 26.0, "col": Color(1.0, 0.42, 0.68), "seed": 3.7},
		{"x": 1020.0, "y": 386.0, "w": 84.0, "h": 24.0, "col": Color(1.0, 0.78, 0.30), "seed": 5.3}
	]
	for rep in [0.0, VIEW_W]:
		for s in signs:
			var sx: float = ox + rep + float(s["x"])
			if sx < -140.0 or sx > VIEW_W + 140.0:
				continue
			# Realistic buzzing faulty neon flicker!
			var flick := sin(_time * 17.0 + float(s["seed"])) * sin(_time * 4.3 + float(s["seed"]))
			var on_a := 0.26 if flick > -0.15 else 0.04
			var c: Color = s["col"]
			draw_rect(Rect2(sx - 6, float(s["y"]) - 6, float(s["w"]) + 12, float(s["h"]) + 12), Color(c.r, c.g, c.b, on_a * 0.45))
			draw_rect(Rect2(sx, float(s["y"]), float(s["w"]), float(s["h"])), Color(c.r, c.g, c.b, on_a))

	# Gently swaying thorny dark vines hanging along the top edges of ruins!
	var vx_off := -fmod(scroll_x * 0.45, 320.0)
	for k in range(-1, 6):
		var vx := vx_off + float(k) * 320.0 + 75.0
		var sway := sin(_time * 2.1 + float(k) * 1.4) * 16.0
		var pts := PackedVector2Array([
			Vector2(vx, 0.0),
			Vector2(vx + sway * 0.4, 52.0),
			Vector2(vx + sway, 108.0),
			Vector2(vx + sway * 1.25, 152.0)
		])
		draw_polyline(pts, Color(0.14, 0.07, 0.16, 0.72), 6.0, true)
		draw_polyline(pts, Color(0.32, 0.16, 0.30, 0.55), 2.5, true)


func _draw_layer2_atmosphere() -> void:
	# Pulsing fiery gothic sky wash
	var fire_pulse := 0.5 + 0.5 * sin(_time * 5.2)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.12, 0.02, 0.04, 0.18 + fire_pulse * 0.06))

	# Roaring animated distant gothic hellfires along the ruined skyline!
	var ox := -fmod(scroll_x * 0.30, 420.0)
	for k in range(-1, 5):
		var fx := ox + float(k) * 420.0 + 130.0
		var base_y := 495.0
		for flame_i in range(3):
			var ph := _time * (7.5 + float(flame_i) * 2.2) + float(k) * 1.9 + float(flame_i)
			var h := 58.0 + float(flame_i) * 18.0 + sin(ph) * 22.0
			var w := 28.0 + float(flame_i) * 6.0
			var bx := fx + float(flame_i - 1) * 24.0
			var tip_x := bx + cos(ph * 0.8) * 12.0
			# Soft fire bloom halo
			draw_circle(Vector2(bx, base_y - h * 0.35), w * 1.9, Color(1.0, 0.32, 0.08, 0.14))
			# Outer crimson-orange flame tongue
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx - w, base_y), Vector2(tip_x, base_y - h), Vector2(bx + w, base_y)
			]), Color(1.0, 0.34, 0.10, 0.42))
			# Inner bright gold core
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx - w * 0.5, base_y), Vector2(tip_x, base_y - h * 0.62), Vector2(bx + w * 0.5, base_y)
			]), Color(1.0, 0.82, 0.24, 0.45))
