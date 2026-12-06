extends Node2D
class_name VfxManager
## High-impact Skill VFX engine combining painted multi-frame AnimatedSprite2D spritesheets
## with hardware-accelerated Godot 4 GPUParticles2D ember/spark/smoke bursts and additive bloom!

var _glow_tex: Texture2D
var _smoke_tex: Texture2D
static var _frames_cache: Dictionary = {}

const VFX_SHEETS := {
	"punch": {"path": "res://assets/art/vfx/vfx_punch_impact.png", "frames": 6, "fps": 26.0, "additive": true},
	"dash": {"path": "res://assets/art/vfx/vfx_dash_comet.png", "frames": 8, "fps": 24.0, "additive": true},
	"flurry": {"path": "res://assets/art/vfx/vfx_flurry_slash.png", "frames": 8, "fps": 28.0, "additive": true},
	"stomp": {"path": "res://assets/art/vfx/vfx_stomp_shatter.png", "frames": 8, "fps": 22.0, "additive": true},
	"parry": {"path": "res://assets/art/vfx/vfx_parry_flare.png", "frames": 8, "fps": 26.0, "additive": true},
	"bomb": {"path": "res://assets/art/vfx/vfx_bomb_explosion.png", "frames": 8, "fps": 20.0, "additive": false},
	"socia": {"path": "res://assets/art/vfx/vfx_socia_cross.png", "frames": 6, "fps": 24.0, "additive": true}
}


func _ready() -> void:
	_glow_tex = _make_radial_tex(32, Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0))
	_smoke_tex = _make_radial_tex(48, Color(1.0, 1.0, 1.0, 0.78), Color(1.0, 1.0, 1.0, 0.0))


func _get_sprite_frames(key: String) -> SpriteFrames:
	if _frames_cache.has(key):
		return _frames_cache[key]
	var cfg: Dictionary = VFX_SHEETS[key]
	var path: String = cfg["path"]
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	if tex == null:
		return null
	var sf := SpriteFrames.new()
	sf.set_animation_speed(&"default", float(cfg["fps"]))
	sf.set_animation_loop(&"default", false)
	var count: int = int(cfg["frames"])
	var fw: float = float(tex.get_width()) / float(count)
	var fh: float = float(tex.get_height())
	for i in range(count):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(float(i) * fw, 0.0, fw, fh)
		sf.add_frame(&"default", at)
	_frames_cache[key] = sf
	return sf


func _spawn_anim_vfx(key: String, pos: Vector2, scale_vec: Vector2 = Vector2.ONE, rot: float = 0.0, mod: Color = Color.WHITE) -> void:
	var sf := _get_sprite_frames(key)
	if sf == null:
		return
	var sp := AnimatedSprite2D.new()
	sp.sprite_frames = sf
	sp.position = pos
	sp.scale = scale_vec
	sp.rotation = rot
	sp.modulate = mod
	sp.z_index = 4
	if bool(VFX_SHEETS[key]["additive"]):
		var cm := CanvasItemMaterial.new()
		cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		sp.material = cm
	add_child(sp)
	sp.animation_finished.connect(sp.queue_free)
	sp.play(&"default")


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


func _spawn_oneshot(pos: Vector2, amount: int, lifetime: float, mat: ParticleProcessMaterial, tex: Texture2D, additive: bool = true) -> void:
	var p := GPUParticles2D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.90
	p.texture = tex
	p.process_material = mat
	if additive:
		var cm := CanvasItemMaterial.new()
		cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = cm
	add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true


# ---------------- HIGH-IMPACT SKILL VFX CALLS ----------------

func spawn_hit_sparks(pos: Vector2, col: Color, intense: bool = false) -> void:
	_spawn_anim_vfx("punch", pos, Vector2(0.85, 0.85) if intense else Vector2(0.55, 0.55), randf_range(-0.4, 0.4))
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(1.0, -0.35, 0.0)
	m.spread = 160.0 if intense else 120.0
	m.initial_velocity_min = 160.0 if not intense else 240.0
	m.initial_velocity_max = 340.0 if not intense else 490.0
	m.gravity = Vector3(0.0, 560.0, 0.0)
	m.damping_min = 60.0
	m.damping_max = 120.0
	m.scale_min = 0.24
	m.scale_max = 0.72 if intense else 0.48
	m.color_ramp = _make_color_ramp(Color(1.0, 0.98, 0.88, 1.0), col, Color(col.r, col.g, col.b, 0.0))
	_spawn_oneshot(pos, 30 if intense else 16, 0.44, m, _glow_tex, true)


func spawn_dash_fire(pos: Vector2) -> void:
	_spawn_anim_vfx("dash", pos + Vector2(56, 0), Vector2(1.25, 1.15))
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(-1.0, -0.12, 0.0)
	m.spread = 36.0
	m.initial_velocity_min = 180.0
	m.initial_velocity_max = 420.0
	m.gravity = Vector3(0.0, -90.0, 0.0)
	m.scale_min = 0.40
	m.scale_max = 1.05
	m.color_ramp = _make_color_ramp(Color(1.0, 0.94, 0.50, 1.0), Color(1.0, 0.35, 0.12, 0.95), Color(0.65, 0.05, 0.12, 0.0))
	_spawn_oneshot(pos, 32, 0.42, m, _glow_tex, true)


func spawn_flurry_slash(pos: Vector2, is_finisher: bool) -> void:
	var sc := 1.22 if is_finisher else 0.88
	_spawn_anim_vfx("flurry", pos, Vector2(sc, sc), randf_range(-0.35, 0.35))
	spawn_hit_sparks(pos, HellTheme.COL_CRIMSON_BRIGHT if is_finisher else HellTheme.COL_GOLD, is_finisher)


func spawn_stomp_eruption(pos: Vector2) -> void:
	_spawn_anim_vfx("stomp", pos + Vector2(0, -108), Vector2(1.65, 1.45))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(155.0, 8.0, 0.0)
	m.direction = Vector3(0.0, -1.0, 0.0)
	m.spread = 38.0
	m.initial_velocity_min = 240.0
	m.initial_velocity_max = 520.0
	m.gravity = Vector3(0.0, 680.0, 0.0)
	m.scale_min = 0.38
	m.scale_max = 1.15
	m.color_ramp = _make_color_ramp(Color(1.0, 0.96, 0.60, 1.0), Color(1.0, 0.24, 0.14, 0.95), Color(0.45, 0.04, 0.10, 0.0))
	_spawn_oneshot(pos, 58, 0.62, m, _glow_tex, true)

	var s := ParticleProcessMaterial.new()
	s.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	s.emission_box_extents = Vector3(130.0, 6.0, 0.0)
	s.direction = Vector3(0.0, -1.0, 0.0)
	s.spread = 78.0
	s.initial_velocity_min = 65.0
	s.initial_velocity_max = 175.0
	s.gravity = Vector3(0.0, -40.0, 0.0)
	s.scale_min = 0.72
	s.scale_max = 1.65
	s.color_ramp = _make_color_ramp(Color(0.55, 0.38, 0.42, 0.76), Color(0.28, 0.18, 0.22, 0.48), Color(0.15, 0.10, 0.14, 0.0))
	_spawn_oneshot(pos, 26, 0.68, s, _smoke_tex, false)


func spawn_parry_clang(pos: Vector2) -> void:
	_spawn_anim_vfx("parry", pos, Vector2(1.45, 1.45))
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0.0, -0.3, 0.0)
	m.spread = 180.0
	m.initial_velocity_min = 260.0
	m.initial_velocity_max = 560.0
	m.gravity = Vector3(0.0, 320.0, 0.0)
	m.damping_min = 120.0
	m.damping_max = 200.0
	m.scale_min = 0.34
	m.scale_max = 0.92
	m.color_ramp = _make_color_ramp(Color(1.0, 1.0, 0.94, 1.0), Color(1.0, 0.82, 0.22, 0.98), Color(1.0, 0.25, 0.16, 0.0))
	_spawn_oneshot(pos, 46, 0.48, m, _glow_tex, true)


func spawn_socia_cross(pos: Vector2) -> void:
	_spawn_anim_vfx("socia", pos, Vector2(1.35, 1.35))
	spawn_hit_sparks(pos, Color(0.98, 0.26, 0.44), true)


func spawn_bomb_blast(pos: Vector2, col: Color) -> void:
	_spawn_anim_vfx("bomb", pos + Vector2(0, -40), Vector2(1.70, 1.70))
	var f := ParticleProcessMaterial.new()
	f.spread = 180.0
	f.initial_velocity_min = 180.0
	f.initial_velocity_max = 540.0
	f.gravity = Vector3(0.0, 260.0, 0.0)
	f.damping_min = 140.0
	f.damping_max = 240.0
	f.scale_min = 0.58
	f.scale_max = 1.75
	f.color_ramp = _make_color_ramp(Color(1.0, 0.96, 0.72, 1.0), col, Color(0.55, 0.05, 0.08, 0.0))
	_spawn_oneshot(pos, 60, 0.64, f, _glow_tex, true)

	var s := ParticleProcessMaterial.new()
	s.spread = 180.0
	s.initial_velocity_min = 50.0
	s.initial_velocity_max = 205.0
	s.gravity = Vector3(0.0, -110.0, 0.0)
	s.scale_min = 0.95
	s.scale_max = 2.25
	s.color_ramp = _make_color_ramp(Color(0.32, 0.18, 0.16, 0.85), Color(0.14, 0.10, 0.12, 0.55), Color(0.08, 0.06, 0.08, 0.0))
	_spawn_oneshot(pos, 30, 0.88, s, _smoke_tex, false)


func spawn_heal_aura(pos: Vector2) -> void:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(38.0, 14.0, 0.0)
	m.direction = Vector3(0.0, -1.0, 0.0)
	m.spread = 22.0
	m.initial_velocity_min = 95.0
	m.initial_velocity_max = 205.0
	m.gravity = Vector3(0.0, -40.0, 0.0)
	m.scale_min = 0.30
	m.scale_max = 0.78
	m.color_ramp = _make_color_ramp(Color(0.85, 1.0, 0.90, 1.0), Color(0.24, 0.88, 0.48, 0.95), Color(0.10, 0.55, 0.30, 0.0))
	_spawn_oneshot(pos, 28, 0.58, m, _glow_tex, true)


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
	p.amount = 34
	p.lifetime = 0.55
	p.emitting = false
	p.texture = _glow_tex
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = cm

	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(38.0, 56.0, 0.0)
	m.direction = Vector3(0.0, -1.0, 0.0)
	m.spread = 24.0
	m.initial_velocity_min = 75.0
	m.initial_velocity_max = 175.0
	m.gravity = Vector3(0.0, -75.0, 0.0)
	m.scale_min = 0.28
	m.scale_max = 0.78
	m.color_ramp = _make_color_ramp(Color(1.0, 0.94, 0.46, 0.96), Color(1.0, 0.30, 0.12, 0.88), Color(0.55, 0.04, 0.10, 0.0))
	p.process_material = m
	return p
