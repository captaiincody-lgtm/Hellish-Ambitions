extends Node2D
class_name VfxManager
## Real Godot 4 GPUParticles2D + ParticleProcessMaterial combat VFX manager.
## Provides crisp glowing spark bursts, Stomp flame eruptions, Dash-Punch fire trails,
## Parry golden starbursts, Bomb explosions, Heal sparkles, and sprint dust puffs.

var _glow_tex: Texture2D
var _smoke_tex: Texture2D


func _ready() -> void:
	_glow_tex = _make_radial_tex(32, Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0))
	_smoke_tex = _make_radial_tex(48, Color(1.0, 1.0, 1.0, 0.75), Color(1.0, 1.0, 1.0, 0.0))


func _make_radial_tex(sz: int, c_inner: Color, c_outer: Color) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, c_inner)
	grad.set_offset(1, 1.0)
	grad.set_color(1, c_outer)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = sz
	tex.height = sz
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	return tex


func _make_color_ramp(c0: Color, c1: Color, c2: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_offset(0, 0.0)
	g.set_color(0, c0)
	g.add_point(0.45, c1)
	g.set_offset(g.get_point_count() - 1, 1.0)
	g.set_color(g.get_point_count() - 1, c2)
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt


func _spawn_oneshot(
	pos: Vector2,
	amount: int,
	lifetime: float,
	mat: ParticleProcessMaterial,
	tex: Texture2D,
	additive: bool = true
) -> void:
	var p := GPUParticles2D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.88
	p.texture = tex
	p.process_material = mat
	if additive:
		var cm := CanvasItemMaterial.new()
		cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = cm
	add_child(p)
	p.emitting = true
	var timer := get_tree().create_timer(lifetime + 0.35)
	timer.timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


func spawn_hit_sparks(pos: Vector2, col: Color, intense: bool = false) -> void:
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(1.0, -0.35, 0.0)
	m.spread = 155.0 if intense else 120.0
	m.initial_velocity_min = 140.0 if not intense else 210.0
	m.initial_velocity_max = 310.0 if not intense else 440.0
	m.gravity = Vector3(0.0, 560.0, 0.0)
	m.damping_min = 60.0
	m.damping_max = 120.0
	m.scale_min = 0.22
	m.scale_max = 0.65 if intense else 0.45
	m.color_ramp = _make_color_ramp(Color(1.0, 0.98, 0.85, 1.0), col, Color(col.r, col.g, col.b, 0.0))
	_spawn_oneshot(pos, 26 if intense else 14, 0.42, m, _glow_tex, true)


func spawn_dash_fire(pos: Vector2) -> void:
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(-1.0, -0.15, 0.0)
	m.spread = 32.0
	m.initial_velocity_min = 160.0
	m.initial_velocity_max = 360.0
	m.gravity = Vector3(0.0, -90.0, 0.0)
	m.scale_min = 0.35
	m.scale_max = 0.95
	m.color_ramp = _make_color_ramp(Color(1.0, 0.92, 0.45, 1.0), Color(1.0, 0.35, 0.12, 0.9), Color(0.65, 0.05, 0.12, 0.0))
	_spawn_oneshot(pos, 24, 0.38, m, _glow_tex, true)


func spawn_stomp_eruption(pos: Vector2) -> void:
	# Volcanic crimson-gold upward ember fountain
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(135.0, 8.0, 0.0)
	m.direction = Vector3(0.0, -1.0, 0.0)
	m.spread = 35.0
	m.initial_velocity_min = 210.0
	m.initial_velocity_max = 460.0
	m.gravity = Vector3(0.0, 680.0, 0.0)
	m.scale_min = 0.35
	m.scale_max = 1.05
	m.color_ramp = _make_color_ramp(Color(1.0, 0.95, 0.55, 1.0), Color(1.0, 0.24, 0.14, 0.95), Color(0.45, 0.04, 0.10, 0.0))
	_spawn_oneshot(pos, 48, 0.58, m, _glow_tex, true)

	# Ground dust cloud
	var s := ParticleProcessMaterial.new()
	s.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	s.emission_box_extents = Vector3(110.0, 6.0, 0.0)
	s.direction = Vector3(0.0, -1.0, 0.0)
	s.spread = 75.0
	s.initial_velocity_min = 60.0
	s.initial_velocity_max = 160.0
	s.gravity = Vector3(0.0, -40.0, 0.0)
	s.scale_min = 0.65
	s.scale_max = 1.45
	s.color_ramp = _make_color_ramp(Color(0.55, 0.38, 0.42, 0.72), Color(0.28, 0.18, 0.22, 0.45), Color(0.15, 0.10, 0.14, 0.0))
	_spawn_oneshot(pos, 22, 0.62, s, _smoke_tex, false)


func spawn_parry_clang(pos: Vector2) -> void:
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0.0, -0.3, 0.0)
	m.spread = 180.0
	m.initial_velocity_min = 240.0
	m.initial_velocity_max = 520.0
	m.gravity = Vector3(0.0, 320.0, 0.0)
	m.damping_min = 120.0
	m.damping_max = 200.0
	m.scale_min = 0.30
	m.scale_max = 0.85
	m.color_ramp = _make_color_ramp(Color(1.0, 1.0, 0.92, 1.0), Color(1.0, 0.82, 0.22, 0.95), Color(1.0, 0.25, 0.16, 0.0))
	_spawn_oneshot(pos, 38, 0.46, m, _glow_tex, true)


func spawn_bomb_blast(pos: Vector2, col: Color) -> void:
	# Roaring fireball
	var f := ParticleProcessMaterial.new()
	f.spread = 180.0
	f.initial_velocity_min = 160.0
	f.initial_velocity_max = 480.0
	f.gravity = Vector3(0.0, 260.0, 0.0)
	f.damping_min = 140.0
	f.damping_max = 240.0
	f.scale_min = 0.55
	f.scale_max = 1.65
	f.color_ramp = _make_color_ramp(Color(1.0, 0.96, 0.72, 1.0), col, Color(0.55, 0.05, 0.08, 0.0))
	_spawn_oneshot(pos, 52, 0.60, f, _glow_tex, true)

	# Dark billowing smoke plume
	var s := ParticleProcessMaterial.new()
	s.spread = 180.0
	s.initial_velocity_min = 45.0
	s.initial_velocity_max = 185.0
	s.gravity = Vector3(0.0, -110.0, 0.0)
	s.scale_min = 0.90
	s.scale_max = 2.10
	s.color_ramp = _make_color_ramp(Color(0.32, 0.18, 0.16, 0.82), Color(0.14, 0.10, 0.12, 0.55), Color(0.08, 0.06, 0.08, 0.0))
	_spawn_oneshot(pos, 26, 0.85, s, _smoke_tex, false)


func spawn_heal_aura(pos: Vector2) -> void:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(34.0, 12.0, 0.0)
	m.direction = Vector3(0.0, -1.0, 0.0)
	m.spread = 22.0
	m.initial_velocity_min = 85.0
	m.initial_velocity_max = 185.0
	m.gravity = Vector3(0.0, -40.0, 0.0)
	m.scale_min = 0.28
	m.scale_max = 0.70
	m.color_ramp = _make_color_ramp(Color(0.85, 1.0, 0.90, 1.0), Color(0.24, 0.88, 0.48, 0.95), Color(0.10, 0.55, 0.30, 0.0))
	_spawn_oneshot(pos, 24, 0.55, m, _glow_tex, true)


func spawn_footstep_dust(pos: Vector2) -> void:
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(-1.0, -0.45, 0.0)
	m.spread = 28.0
	m.initial_velocity_min = 35.0
	m.initial_velocity_max = 90.0
	m.gravity = Vector3(0.0, -25.0, 0.0)
	m.scale_min = 0.28
	m.scale_max = 0.58
	m.color_ramp = _make_color_ramp(Color(0.62, 0.54, 0.58, 0.55), Color(0.42, 0.36, 0.40, 0.30), Color(0.25, 0.20, 0.24, 0.0))
	_spawn_oneshot(pos, 6, 0.35, m, _smoke_tex, false)


func create_overdrive_aura() -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.amount = 28
	p.lifetime = 0.55
	p.emitting = false
	p.texture = _glow_tex
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = cm

	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(36.0, 52.0, 0.0)
	m.direction = Vector3(0.0, -1.0, 0.0)
	m.spread = 24.0
	m.initial_velocity_min = 65.0
	m.initial_velocity_max = 155.0
	m.gravity = Vector3(0.0, -70.0, 0.0)
	m.scale_min = 0.25
	m.scale_max = 0.72
	m.color_ramp = _make_color_ramp(Color(1.0, 0.92, 0.42, 0.95), Color(1.0, 0.30, 0.12, 0.85), Color(0.55, 0.04, 0.10, 0.0))
	p.process_material = m
	return p
