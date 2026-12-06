extends Node2D
class_name CharacterRig
## True Postknight 2-style Godot 4 Skeleton2D + Deformable Polygon2D Mesh + EasyIKManager
## + AnimationPlayer puppet for Neil, Socia, and every Layer 1 & Layer 2 monster!
## Knees & elbows genuinely bend via EasyIK TWO_BONE_IK, animations crossfade smoothly via
## AnimationPlayer, weapons mount onto the real Hand bone socket, and CanvasItem shaders handle
## hit-flash / Hellfire Overdrive / stagger / dodge!

@export var rig_type: String = "neil"
@export var facing: int = 1  # 1 = right, -1 = left

var anim_state: String = "idle"
var state_timer: float = 0.0
var flash_white: float = 0.0
var hellfire_aura: bool = false
var telegraph_ratio: float = 0.0
var jump_height: float = 0.0
var is_staggered: bool = false
var run_speed_mult: float = 1.0

var weapon_visual: String = "none"
var armor_visual: String = "jeans_only"

# Internal Godot 4 Skeletal Rig Nodes
var _rig_root: Node2D
var _skeleton: Skeleton2D
var _anim_player: AnimationPlayer
var _shader_mat: ShaderMaterial
var _meshes: Array[Polygon2D] = []
var _ik_managers: Array[EasyIKManager] = []
var _weapon_socket: Node2D
var _overdrive_gpu: GPUParticles2D
var _active_sprite_key: String = ""
var _current_played_anim: String = ""
var _rig_built: bool = false
var _anim_time: float = 0.0

static var _tex_cache: Dictionary = {}
static var _fx_shader: Shader = null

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

const HUMANOID_KEYS := ["neil_base", "neil_armored", "socia"]

const TARGET_HEIGHTS := {
	"neil": 152.0,
	"socia": 144.0,
	"hellrat": 92.0,
	"hell_raccoon": 106.0,
	"hell_gull": 118.0,
	"werewolf_scout": 148.0,
	"werewolf_brute": 164.0,
	"alpha_wolf": 178.0,
	"ash_hound": 116.0,
	"gothic_gargoyle": 148.0,
	"cinder_brute": 172.0,
	"iron_raider": 144.0,
	"spire_warden": 194.0
}


func _ready() -> void:
	if _fx_shader == null and ResourceLoader.exists("res://assets/shaders/character_fx.gdshader"):
		_fx_shader = load("res://assets/shaders/character_fx.gdshader")
	_shader_mat = ShaderMaterial.new()
	if _fx_shader != null:
		_shader_mat.shader = _fx_shader
	_rebuild_rig()


func set_anim(new_state: String, duration: float = 0.0) -> void:
	anim_state = new_state
	state_timer = duration
	_play_skeleton_anim(new_state, true)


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


func _rebuild_rig() -> void:
	if _rig_root != null:
		_rig_root.queue_free()
		_rig_root = null
	_meshes.clear()
	_ik_managers.clear()
	_weapon_socket = null
	_current_played_anim = ""

	_active_sprite_key = _get_active_key()
	_rig_root = Node2D.new()
	_rig_root.name = "RigRoot"
	add_child(_rig_root)

	if _active_sprite_key in HUMANOID_KEYS:
		_build_humanoid_skeleton_rig(_active_sprite_key)
	else:
		_build_monster_skeleton_rig(_active_sprite_key)

	if rig_type == "neil":
		var vfx_helper := VfxManager.new()
		vfx_helper._ready()
		_overdrive_gpu = vfx_helper.create_overdrive_aura()
		_overdrive_gpu.position = Vector2(0, -76.0)
		_overdrive_gpu.z_index = -1
		_rig_root.add_child(_overdrive_gpu)
		vfx_helper.free()

	_rig_built = true
	_play_skeleton_anim(anim_state, true)


# ---------------- HUMANOID SKELETON2D + EASYIK + DEFORMABLE POLYGON2D RIG ----------------

func _build_humanoid_skeleton_rig(key: String) -> void:
	var target_h: float = float(TARGET_HEIGHTS.get(rig_type, 150.0))
	var torso_tex := _load_tex("res://assets/art/sprites/parts/%s_torso.png" % key)
	var bleg_tex := _load_tex("res://assets/art/sprites/parts/%s_back_leg.png" % key)
	var fleg_tex := _load_tex("res://assets/art/sprites/parts/%s_front_leg.png" % key)
	var arm_tex := _load_tex("res://assets/art/sprites/parts/%s_front_arm.png" % key)
	if torso_tex == null or bleg_tex == null or fleg_tex == null or arm_tex == null:
		_build_monster_skeleton_rig(key)
		return

	var tw := float(torso_tex.get_width())
	var th := float(torso_tex.get_height())
	var fit := target_h / maxf(1.0, th)
	var draw_w := tw * fit
	var draw_h := th * fit

	# Anatomical joint positions in RigRoot local coordinates (feet at y = 0, centered on x = 0)
	var hip_pos := Vector2(-draw_w * 0.04, -draw_h * 0.37)
	var torso_top := Vector2(draw_w * 0.01, -draw_h * 0.62)
	var head_top := Vector2(draw_w * 0.02, -draw_h * 0.96)

	var b_knee := Vector2(-draw_w * 0.17, -draw_h * 0.21)
	var b_foot := Vector2(-draw_w * 0.28, -draw_h * 0.02)

	var f_knee := Vector2(draw_w * 0.14, -draw_h * 0.21)
	var f_foot := Vector2(draw_w * 0.26, -draw_h * 0.02)

	var shldr := Vector2(draw_w * 0.16, -draw_h * 0.58)
	var elbow := Vector2(draw_w * 0.24, -draw_h * 0.47)
	var fist := Vector2(draw_w * 0.42, -draw_h * 0.56)

	# 1. Build Skeleton2D Hierarchy
	_skeleton = Skeleton2D.new()
	_skeleton.name = "Skeleton2D"
	_rig_root.add_child(_skeleton)

	var b_hip := _make_bone("Hip", hip_pos, 18.0, -PI * 0.5)
	_skeleton.add_child(b_hip)

	var b_torso := _make_bone("Torso", Vector2.ZERO, (torso_top - hip_pos).length(), (torso_top - hip_pos).angle())
	b_hip.add_child(b_torso)

	var b_head := _make_bone("Head", torso_top - hip_pos, (head_top - torso_top).length(), (head_top - torso_top).angle())
	b_torso.add_child(b_head)

	# Back Leg chain (Hip -> BackThigh -> BackShin)
	var b_bthigh := _make_bone("BackThigh", Vector2.ZERO, (b_knee - hip_pos).length(), (b_knee - hip_pos).angle())
	b_hip.add_child(b_bthigh)
	var b_bshin := _make_bone("BackShin", b_knee - hip_pos, (b_foot - b_knee).length(), (b_foot - b_knee).angle())
	b_bthigh.add_child(b_bshin)

	# Front Leg chain (Hip -> FrontThigh -> FrontShin)
	var b_fthigh := _make_bone("FrontThigh", Vector2.ZERO, (f_knee - hip_pos).length(), (f_knee - hip_pos).angle())
	b_hip.add_child(b_fthigh)
	var b_fshin := _make_bone("FrontShin", f_knee - hip_pos, (f_foot - f_knee).length(), (f_foot - f_knee).angle())
	b_fthigh.add_child(b_fshin)

	# Front Arm chain (Torso -> FrontUpperArm -> FrontForearm -> WeaponSocket)
	var b_farm_u := _make_bone("FrontUpperArm", shldr - hip_pos, (elbow - shldr).length(), (elbow - shldr).angle())
	b_torso.add_child(b_farm_u)
	var b_farm_l := _make_bone("FrontForearm", elbow - shldr, (fist - elbow).length(), (fist - elbow).angle())
	b_farm_u.add_child(b_farm_l)

	_weapon_socket = Node2D.new()
	_weapon_socket.name = "WeaponSocket"
	_weapon_socket.position = fist - elbow
	b_farm_l.add_child(_weapon_socket)

	# Commit rest transforms on all Bone2Ds BEFORE binding meshes!
	for b in [b_hip, b_torso, b_head, b_bthigh, b_bshin, b_fthigh, b_fshin, b_farm_u, b_farm_l]:
		b.set_rest(b.transform)

	# 2. Build IK Targets + EasyIKManager (TWO_BONE_IK) nodes!
	var targets := Node2D.new()
	targets.name = "IKTargets"
	_rig_root.add_child(targets)

	var t_bfoot := Node2D.new()
	t_bfoot.name = "BackFoot"
	t_bfoot.position = b_foot
	targets.add_child(t_bfoot)

	var t_ffoot := Node2D.new()
	t_ffoot.name = "FrontFoot"
	t_ffoot.position = f_foot
	targets.add_child(t_ffoot)

	var t_fhand := Node2D.new()
	t_fhand.name = "FrontHand"
	t_fhand.position = fist
	targets.add_child(t_fhand)

	# Knees bend forward (toward +X -> flip_bend_direction = true), Elbow bends downward (false)
	_attach_easy_ik("IK_BackLeg", b_bthigh, b_bshin, t_bfoot, true, 0.14, 0.02)
	_attach_easy_ik("IK_FrontLeg", b_fthigh, b_fshin, t_ffoot, true, 0.14, 0.02)
	_attach_easy_ik("IK_FrontArm", b_farm_u, b_farm_l, t_fhand, false, 0.12, 0.02)

	# 3. Build 4 Weighted Deformable Polygon2D Triangle Meshes!
	var mesh_container := Node2D.new()
	mesh_container.name = "Meshes"
	_rig_root.add_child(mesh_container)

	var p_bleg := _make_weighted_mesh("Mesh_BackLeg", bleg_tex, draw_w, draw_h, 5, 7, [
		{"bone": b_bthigh, "a": hip_pos, "b": b_knee},
		{"bone": b_bshin, "a": b_knee, "b": b_foot}
	])
	mesh_container.add_child(p_bleg)

	var p_fleg := _make_weighted_mesh("Mesh_FrontLeg", fleg_tex, draw_w, draw_h, 5, 7, [
		{"bone": b_fthigh, "a": hip_pos, "b": f_knee},
		{"bone": b_fshin, "a": f_knee, "b": f_foot}
	])
	mesh_container.add_child(p_fleg)

	var p_torso := _make_weighted_mesh("Mesh_Torso", torso_tex, draw_w, draw_h, 5, 8, [
		{"bone": b_hip, "a": hip_pos + Vector2(0, 10), "b": hip_pos},
		{"bone": b_torso, "a": hip_pos, "b": torso_top},
		{"bone": b_head, "a": torso_top, "b": head_top}
	])
	mesh_container.add_child(p_torso)

	var p_arm := _make_weighted_mesh("Mesh_FrontArm", arm_tex, draw_w, draw_h, 5, 5, [
		{"bone": b_farm_u, "a": shldr, "b": elbow},
		{"bone": b_farm_l, "a": elbow, "b": fist}
	])
	mesh_container.add_child(p_arm)

	# 4. Author Smooth AnimationPlayer Keyframe Library driving Hip + Torso + Head + EasyIK Targets!
	_build_humanoid_animations(hip_pos, b_foot, f_foot, fist, draw_w, draw_h)


func _attach_easy_ik(
	ik_name: String,
	bone1: Bone2D,
	bone2: Bone2D,
	target_node: Node2D,
	flip_bend: bool,
	softness_val: float,
	delay_val: float
) -> void:
	var ik := EasyIKManager.new()
	ik.name = ik_name
	ik.modification_type = EasyIKEnums.ModificationType.TWO_BONE_IK
	ik.target = target_node
	ik.flip_bend_direction = flip_bend
	ik.softness = softness_val
	ik.target_tracking_delay = delay_val
	ik.gizmo_enabled = false
	_rig_root.add_child(ik)

	var j1 := ik.new_joint_dict()
	j1["bone"] = ik.get_path_to(bone1)
	var j2 := ik.new_joint_dict()
	j2["bone"] = ik.get_path_to(bone2)
	ik.set_joints([j1, j2])
	_ik_managers.append(ik)


func _build_humanoid_animations(
	hip_rest: Vector2,
	bfoot_rest: Vector2,
	ffoot_rest: Vector2,
	fist_rest: Vector2,
	dw: float,
	dh: float
) -> void:
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	_rig_root.add_child(_anim_player)

	var lib := AnimationLibrary.new()
	var p_hip := NodePath("Skeleton2D/Hip:position")
	var p_torso_r := NodePath("Skeleton2D/Hip/Torso:rotation")
	var p_head_r := NodePath("Skeleton2D/Hip/Torso/Head:rotation")
	var p_bf := NodePath("IKTargets/BackFoot:position")
	var p_ff := NodePath("IKTargets/FrontFoot:position")
	var p_fh := NodePath("IKTargets/FrontHand:position")

	# 1. IDLE (Planted feet via IK while knees flex & boxing guard bounces!)
	var a_idle := Animation.new()
	a_idle.length = 1.0
	a_idle.loop_mode = Animation.LOOP_LINEAR
	_add_track(a_idle, p_hip, [[0.0, hip_rest], [0.5, hip_rest + Vector2(0, 4.5)], [1.0, hip_rest]])
	_add_track(a_idle, p_torso_r, [[0.0, 0.0], [0.5, 0.04], [1.0, 0.0]])
	_add_track(a_idle, p_head_r, [[0.0, 0.0], [0.5, -0.04], [1.0, 0.0]])
	_add_track(a_idle, p_bf, [[0.0, bfoot_rest], [1.0, bfoot_rest]])
	_add_track(a_idle, p_ff, [[0.0, ffoot_rest], [1.0, ffoot_rest]])
	_add_track(a_idle, p_fh, [[0.0, fist_rest], [0.5, fist_rest + Vector2(3, 5)], [1.0, fist_rest]])
	lib.add_animation(&"idle", a_idle)

	# 2. RUN (True 8-keyframe athletic sprint with knee drive, foot plant & arm pump!)
	var a_run := Animation.new()
	a_run.length = 0.56
	a_run.loop_mode = Animation.LOOP_LINEAR
	var stride_x := dw * 0.34
	var lift_y := dh * 0.14
	var foot_y := bfoot_rest.y
	var cx := 0.0
	_add_track(a_run, p_hip, [
		[0.00, hip_rest + Vector2(0, -6)],
		[0.14, hip_rest + Vector2(0, 5)],
		[0.28, hip_rest + Vector2(0, -6)],
		[0.42, hip_rest + Vector2(0, 5)],
		[0.56, hip_rest + Vector2(0, -6)]
	])
	_add_track(a_run, p_torso_r, [
		[0.00, 0.17], [0.14, 0.21], [0.28, 0.17], [0.42, 0.21], [0.56, 0.17]
	])
	_add_track(a_run, p_head_r, [
		[0.00, -0.10], [0.14, -0.14], [0.28, -0.10], [0.42, -0.14], [0.56, -0.10]
	])
	# Front foot elliptical stride cycle
	_add_track(a_run, p_ff, [
		[0.00, Vector2(cx + stride_x, foot_y - 2)],
		[0.14, Vector2(cx, foot_y + 1)],
		[0.28, Vector2(cx - stride_x, foot_y - lift_y * 0.45)],
		[0.42, Vector2(cx, foot_y - lift_y)],
		[0.56, Vector2(cx + stride_x, foot_y - 2)]
	])
	# Back foot opposite phase elliptical stride cycle
	_add_track(a_run, p_bf, [
		[0.00, Vector2(cx - stride_x, foot_y - lift_y * 0.45)],
		[0.14, Vector2(cx, foot_y - lift_y)],
		[0.28, Vector2(cx + stride_x, foot_y - 2)],
		[0.42, Vector2(cx, foot_y + 1)],
		[0.56, Vector2(cx - stride_x, foot_y - lift_y * 0.45)]
	])
	# Pumping guard fist synced to sprint
	_add_track(a_run, p_fh, [
		[0.00, fist_rest + Vector2(-8, 6)],
		[0.28, fist_rest + Vector2(14, -4)],
		[0.56, fist_rest + Vector2(-8, 6)]
	])
	lib.add_animation(&"run", a_run)

	# 3. ATTACK (Regular Punch: wind-up -> explosive full-arm IK punch -> recovery!)
	var a_atk := Animation.new()
	a_atk.length = 0.28
	_add_track(a_atk, p_hip, [[0.0, hip_rest + Vector2(-6, 3)], [0.09, hip_rest + Vector2(14, -2)], [0.28, hip_rest]])
	_add_track(a_atk, p_torso_r, [[0.0, -0.12], [0.09, 0.22], [0.28, 0.0]])
	_add_track(a_atk, p_head_r, [[0.0, 0.06], [0.09, -0.14], [0.28, 0.0]])
	_add_track(a_atk, p_ff, [[0.0, ffoot_rest], [0.09, ffoot_rest + Vector2(10, 0)], [0.28, ffoot_rest]])
	_add_track(a_atk, p_bf, [[0.0, bfoot_rest], [0.28, bfoot_rest]])
	_add_track(a_atk, p_fh, [
		[0.00, fist_rest + Vector2(-18, 6)],
		[0.09, fist_rest + Vector2(42, -4)],
		[0.19, fist_rest + Vector2(30, -2)],
		[0.28, fist_rest]
	])
	lib.add_animation(&"attack", a_atk)

	# 4. DASH-PUNCH (Aerodynamic forward charge with full fist extension!)
	var a_dash := Animation.new()
	a_dash.length = 0.56
	_add_track(a_dash, p_hip, [[0.0, hip_rest + Vector2(12, 4)], [0.40, hip_rest + Vector2(20, 2)], [0.56, hip_rest]])
	_add_track(a_dash, p_torso_r, [[0.0, 0.34], [0.42, 0.36], [0.56, 0.05]])
	_add_track(a_dash, p_head_r, [[0.0, -0.22], [0.42, -0.24], [0.56, 0.0]])
	_add_track(a_dash, p_ff, [[0.0, ffoot_rest + Vector2(16, -6)], [0.42, ffoot_rest + Vector2(18, -8)], [0.56, ffoot_rest]])
	_add_track(a_dash, p_bf, [[0.0, bfoot_rest + Vector2(-24, -14)], [0.42, bfoot_rest + Vector2(-28, -16)], [0.56, bfoot_rest]])
	_add_track(a_dash, p_fh, [[0.0, fist_rest + Vector2(46, -6)], [0.42, fist_rest + Vector2(52, -8)], [0.56, fist_rest]])
	lib.add_animation(&"dash_punch", a_dash)

	# 5. FLURRY KICK (Planted back leg via IK + 4 rapid high/mid/low front-foot IK snap-kicks!)
	var a_flurry := Animation.new()
	a_flurry.length = 0.48
	_add_track(a_flurry, p_hip, [[0.0, hip_rest + Vector2(-6, -4)], [0.36, hip_rest + Vector2(6, -6)], [0.48, hip_rest]])
	_add_track(a_flurry, p_torso_r, [[0.0, -0.22], [0.36, -0.26], [0.48, 0.0]])
	_add_track(a_flurry, p_head_r, [[0.0, 0.16], [0.36, 0.18], [0.48, 0.0]])
	_add_track(a_flurry, p_bf, [[0.0, bfoot_rest + Vector2(8, 0)], [0.48, bfoot_rest]])
	_add_track(a_flurry, p_ff, [
		[0.00, ffoot_rest + Vector2(36, -44)],
		[0.07, ffoot_rest + Vector2(4, -22)],
		[0.14, ffoot_rest + Vector2(46, -58)],
		[0.21, ffoot_rest + Vector2(6, -24)],
		[0.28, ffoot_rest + Vector2(42, -32)],
		[0.36, ffoot_rest + Vector2(54, -68)],
		[0.48, ffoot_rest]
	])
	_add_track(a_flurry, p_fh, [[0.0, fist_rest + Vector2(-12, 8)], [0.48, fist_rest]])
	lib.add_animation(&"flurry_kick", a_flurry)

	# 6. STOMP (Crouch -> airborne knee-tuck -> crushing heel slam!)
	var a_stomp := Animation.new()
	a_stomp.length = 0.50
	_add_track(a_stomp, p_hip, [[0.0, hip_rest + Vector2(0, 12)], [0.22, hip_rest + Vector2(0, -10)], [0.42, hip_rest + Vector2(6, 14)], [0.50, hip_rest]])
	_add_track(a_stomp, p_torso_r, [[0.0, 0.22], [0.22, -0.14], [0.42, 0.26], [0.50, 0.0]])
	_add_track(a_stomp, p_ff, [[0.0, ffoot_rest], [0.20, ffoot_rest + Vector2(10, -34)], [0.42, ffoot_rest + Vector2(16, 4)], [0.50, ffoot_rest]])
	_add_track(a_stomp, p_bf, [[0.0, bfoot_rest], [0.20, bfoot_rest + Vector2(-8, -28)], [0.42, bfoot_rest + Vector2(-4, 2)], [0.50, bfoot_rest]])
	_add_track(a_stomp, p_fh, [[0.0, fist_rest + Vector2(8, 12)], [0.20, fist_rest + Vector2(14, -22)], [0.42, fist_rest + Vector2(22, 16)], [0.50, fist_rest]])
	lib.add_animation(&"stomp", a_stomp)

	# 7. PARRY (Braced guard stance with raised forearm barrier!)
	var a_parry := Animation.new()
	a_parry.length = 0.38
	_add_track(a_parry, p_hip, [[0.0, hip_rest + Vector2(-8, 6)], [0.38, hip_rest]])
	_add_track(a_parry, p_torso_r, [[0.0, -0.12], [0.38, 0.0]])
	_add_track(a_parry, p_ff, [[0.0, ffoot_rest + Vector2(8, 0)], [0.38, ffoot_rest]])
	_add_track(a_parry, p_bf, [[0.0, bfoot_rest + Vector2(-8, 0)], [0.38, bfoot_rest]])
	_add_track(a_parry, p_fh, [[0.0, fist_rest + Vector2(-6, -18)], [0.26, fist_rest + Vector2(6, -20)], [0.38, fist_rest]])
	lib.add_animation(&"parry", a_parry)

	# 8. DODGE & HURT
	var a_dodge := Animation.new()
	a_dodge.length = 0.26
	_add_track(a_dodge, p_hip, [[0.0, hip_rest + Vector2(-20, 14)], [0.26, hip_rest]])
	_add_track(a_dodge, p_torso_r, [[0.0, -0.26], [0.26, 0.0]])
	_add_track(a_dodge, p_ff, [[0.0, ffoot_rest + Vector2(-12, 0)], [0.26, ffoot_rest]])
	_add_track(a_dodge, p_bf, [[0.0, bfoot_rest + Vector2(-18, 0)], [0.26, bfoot_rest]])
	lib.add_animation(&"dodge", a_dodge)

	var a_hurt := Animation.new()
	a_hurt.length = 0.24
	_add_track(a_hurt, p_hip, [[0.0, hip_rest + Vector2(-12, 4)], [0.24, hip_rest]])
	_add_track(a_hurt, p_torso_r, [[0.0, -0.24], [0.24, 0.0]])
	_add_track(a_hurt, p_head_r, [[0.0, -0.18], [0.24, 0.0]])
	lib.add_animation(&"hurt", a_hurt)

	_anim_player.add_animation_library(&"", lib)


# ---------------- MONSTER DEFORMABLE SKELETON2D + POLYGON2D RIG ----------------

func _build_monster_skeleton_rig(key: String) -> void:
	var tex := _load_tex(SPRITE_PATHS.get(key, SPRITE_PATHS["hellrat"]))
	if tex == null:
		return
	var target_h: float = float(TARGET_HEIGHTS.get(rig_type, 132.0))
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var fit := target_h / maxf(1.0, th)
	var draw_w := tw * fit
	var draw_h := th * fit
	var is_flying := (rig_type == "hell_gull" or rig_type == "gothic_gargoyle")

	_skeleton = Skeleton2D.new()
	_skeleton.name = "Skeleton2D"
	_rig_root.add_child(_skeleton)

	var base_y := -draw_h * 0.25 if not is_flying else -draw_h * 0.78
	var root_p := Vector2(-draw_w * 0.08, base_y)
	var body_p := Vector2(draw_w * 0.04, base_y - draw_h * 0.26)
	var head_p := Vector2(draw_w * 0.26, base_y - draw_h * 0.42)

	var b_root := _make_bone("Root", root_p, (body_p - root_p).length(), (body_p - root_p).angle())
	_skeleton.add_child(b_root)
	var b_body := _make_bone("Body", body_p - root_p, (head_p - body_p).length(), (head_p - body_p).angle())
	b_root.add_child(b_body)
	var b_front := _make_bone("Front", head_p - body_p, draw_w * 0.24, 0.0)
	b_body.add_child(b_front)

	for b in [b_root, b_body, b_front]:
		b.set_rest(b.transform)

	var mesh_y_off := -62.0 if is_flying else 0.0
	var mesh := _make_weighted_mesh("Mesh_Monster", tex, draw_w, draw_h, 6, 6, [
		{"bone": b_root, "a": Vector2(-draw_w * 0.3, -draw_h * 0.1 + mesh_y_off), "b": root_p},
		{"bone": b_body, "a": root_p, "b": body_p},
		{"bone": b_front, "a": body_p, "b": head_p + Vector2(draw_w * 0.2, 0)}
	], mesh_y_off)
	_rig_root.add_child(mesh)

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	_rig_root.add_child(_anim_player)
	var lib := AnimationLibrary.new()
	var pr_p := NodePath("Skeleton2D/Root:position")
	var pb_r := NodePath("Skeleton2D/Root/Body:rotation")
	var pf_r := NodePath("Skeleton2D/Root/Body/Front:rotation")

	# Monster Idle
	var a_idle := Animation.new()
	a_idle.length = 0.9
	a_idle.loop_mode = Animation.LOOP_LINEAR
	if is_flying:
		_add_track(a_idle, pr_p, [[0.0, root_p + Vector2(0, -10)], [0.45, root_p + Vector2(0, 10)], [0.9, root_p + Vector2(0, -10)]])
		_add_track(a_idle, pb_r, [[0.0, -0.08], [0.45, 0.10], [0.9, -0.08]])
	else:
		_add_track(a_idle, pr_p, [[0.0, root_p], [0.45, root_p + Vector2(0, 5)], [0.9, root_p]])
		_add_track(a_idle, pb_r, [[0.0, 0.0], [0.45, 0.06], [0.9, 0.0]])
	lib.add_animation(&"idle", a_idle)

	# Monster Run / Swoop
	var a_run := Animation.new()
	a_run.length = 0.46
	a_run.loop_mode = Animation.LOOP_LINEAR
	if is_flying:
		_add_track(a_run, pr_p, [[0.0, root_p + Vector2(0, -12)], [0.23, root_p + Vector2(0, 8)], [0.46, root_p + Vector2(0, -12)]])
		_add_track(a_run, pb_r, [[0.0, 0.14], [0.23, -0.08], [0.46, 0.14]])
	else:
		_add_track(a_run, pr_p, [[0.0, root_p + Vector2(0, -10)], [0.23, root_p + Vector2(0, 4)], [0.46, root_p + Vector2(0, -10)]])
		_add_track(a_run, pb_r, [[0.0, 0.14], [0.23, -0.06], [0.46, 0.14]])
		_add_track(a_run, pf_r, [[0.0, -0.10], [0.23, 0.08], [0.46, -0.10]])
	lib.add_animation(&"run", a_run)

	# Monster Attack (Crouch anticipation -> Fierce lunge / aerial dive!)
	var a_atk := Animation.new()
	a_atk.length = 0.34
	var dive_off := Vector2(36, 44) if is_flying else Vector2(34, -4)
	_add_track(a_atk, pr_p, [[0.0, root_p + Vector2(-12, 4)], [0.12, root_p + dive_off], [0.34, root_p]])
	_add_track(a_atk, pb_r, [[0.0, -0.18], [0.12, 0.28], [0.34, 0.0]])
	_add_track(a_atk, pf_r, [[0.0, -0.14], [0.12, 0.24], [0.34, 0.0]])
	lib.add_animation(&"attack", a_atk)

	var a_hurt := Animation.new()
	a_hurt.length = 0.22
	_add_track(a_hurt, pr_p, [[0.0, root_p + Vector2(-12, 0)], [0.22, root_p]])
	_add_track(a_hurt, pb_r, [[0.0, -0.22], [0.22, 0.0]])
	lib.add_animation(&"hurt", a_hurt)

	_anim_player.add_animation_library(&"", lib)


# ---------------- MESH SKINNING & ANIMATION HELPERS ----------------

func _make_bone(bname: String, pos: Vector2, length: float, angle: float) -> Bone2D:
	var b := Bone2D.new()
	b.name = bname
	b.position = pos
	b.set_autocalculate_length_and_angle(false)
	b.set_length(maxf(4.0, length))
	b.set_bone_angle(angle)
	return b


func _make_weighted_mesh(
	mname: String,
	tex: Texture2D,
	draw_w: float,
	draw_h: float,
	cols: int,
	rows: int,
	bone_segments: Array,
	y_offset: float = 0.0
) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.name = mname
	poly.texture = tex
	poly.material = _shader_mat

	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()

	for r in range(rows + 1):
		var v := float(r) / float(rows)
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			verts.append(Vector2((u - 0.5) * draw_w, (v - 1.0) * draw_h + y_offset))
			uvs.append(Vector2(u * tw, v * th))

	var tris: Array = []
	var stride := cols + 1
	for r in range(rows):
		for c in range(cols):
			var i0 := r * stride + c
			var i1 := i0 + 1
			var i2 := i0 + stride
			var i3 := i2 + 1
			tris.append(PackedInt32Array([i0, i1, i3]))
			tris.append(PackedInt32Array([i0, i3, i2]))

	poly.polygon = verts
	poly.uv = uvs
	poly.polygons = tris
	poly.skeleton = poly.get_path_to(_skeleton) if poly.is_inside_tree() else NodePath("../../Skeleton2D")

	# Smooth inverse-distance-squared segment weights so knees & elbows bend seamlessly!
	var n_verts := verts.size()
	var n_bones := bone_segments.size()
	var raw_weights: Array = []
	for _bi in range(n_bones):
		var w_arr := PackedFloat32Array()
		w_arr.resize(n_verts)
		raw_weights.append(w_arr)

	for vi in range(n_verts):
		var p := verts[vi]
		var sum := 0.0
		var tmp: Array[float] = []
		for bi in range(n_bones):
			var seg: Dictionary = bone_segments[bi]
			var d := _dist_point_to_segment(p, seg["a"], seg["b"])
			var w := 1.0 / (d * d + 28.0)
			tmp.append(w)
			sum += w
		for bi in range(n_bones):
			raw_weights[bi][vi] = tmp[bi] / maxf(0.0001, sum)

	for bi in range(n_bones):
		var b: Bone2D = bone_segments[bi]["bone"]
		poly.add_bone(_skeleton.get_path_to(b), raw_weights[bi])

	_meshes.append(poly)
	return poly


func _dist_point_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _add_track(anim: Animation, path: NodePath, keys: Array) -> void:
	var idx := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(idx, path)
	anim.track_set_interpolation_type(idx, Animation.INTERPOLATION_CUBIC)
	for kv in keys:
		anim.track_insert_key(idx, float(kv[0]), kv[1])


func _play_skeleton_anim(state: String, force: bool = false) -> void:
	if _anim_player == null:
		return
	var target := state
	if not _anim_player.has_animation(target):
		target = "idle"
	if not force and _current_played_anim == target and _anim_player.is_playing():
		return
	_current_played_anim = target
	_anim_player.play(target, 0.09)


# ---------------- FRAME UPDATE & OVERLAY DRAWING ----------------

func _process(delta: float) -> void:
	_anim_time += delta
	if _rig_built and _get_active_key() != _active_sprite_key:
		_rebuild_rig()

	if state_timer > 0.0:
		state_timer -= delta
		if state_timer <= 0.0 and anim_state != "dead":
			anim_state = "idle"

	if flash_white > 0.0:
		flash_white = maxf(0.0, flash_white - delta * 5.2)

	if _anim_player != null:
		_anim_player.speed_scale = run_speed_mult if anim_state == "run" else 1.0
		_play_skeleton_anim(anim_state, false)

	if _rig_root != null:
		var shake := sin(_anim_time * 48.0) * 5.0 if is_staggered else 0.0
		_rig_root.position = Vector2(shake, -jump_height)
		_rig_root.scale = Vector2(float(facing), 1.0)

	if _shader_mat != null:
		_shader_mat.set_shader_parameter("flash_amount", flash_white)
		_shader_mat.set_shader_parameter("overdrive_amount", 1.0 if (hellfire_aura and rig_type == "neil") else 0.0)
		_shader_mat.set_shader_parameter("stagger_amount", 1.0 if is_staggered else 0.0)
		_shader_mat.set_shader_parameter("dodge_amount", 1.0 if anim_state == "dodge" else 0.0)

	if _overdrive_gpu != null:
		_overdrive_gpu.emitting = (hellfire_aura and rig_type == "neil")

	# Re-bind skeleton paths cleanly once meshes enter the SceneTree
	for m in _meshes:
		if m.is_inside_tree() and _skeleton != null and _skeleton.is_inside_tree():
			var p := m.get_path_to(_skeleton)
			if m.skeleton != p:
				m.skeleton = p

	queue_redraw()


func _draw() -> void:
	var target_h: float = float(TARGET_HEIGHTS.get(rig_type, 132.0))
	var is_flying := (rig_type == "hell_gull" or rig_type == "gothic_gargoyle")

	# Ground Shadow
	var air_y := jump_height + (66.0 if is_flying else 0.0)
	var shadow_scale := clampf(1.0 - air_y / 230.0, 0.38, 1.0)
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(shadow_scale, 0.28 * shadow_scale))
	draw_circle(Vector2.ZERO, target_h * 0.30, Color(0.0, 0.0, 0.0, 0.48))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Weapon mounted directly onto Neil's live animated FrontForearm WeaponSocket bone!
	if rig_type == "neil" and _weapon_socket != null and _weapon_socket.is_inside_tree():
		var w_local := to_local(_weapon_socket.global_position)
		draw_set_transform(w_local, 0.0, Vector2(float(facing), 1.0))
		_draw_mounted_weapon()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Parry energy barrier arc
	if rig_type == "neil" and anim_state == "parry":
		draw_set_transform(Vector2(0, -jump_height), 0.0, Vector2(float(facing), 1.0))
		draw_arc(Vector2(34, -target_h * 0.50), 58.0, -1.35, 1.35, 24, Color(1.0, 0.84, 0.26, 0.96), 8.0)
		draw_arc(Vector2(34, -target_h * 0.50), 44.0, -1.2, 1.2, 20, Color(1.0, 0.26, 0.30, 0.92), 4.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Telegraph parry ring on enemies!
	if telegraph_ratio > 0.0:
		var r := lerpf(68.0, 18.0, telegraph_ratio)
		var ring_col := Color(1.0, 0.20, 0.16, 0.95) if telegraph_ratio > 0.45 else Color(1.0, 0.84, 0.24, 0.92)
		var ring_y := -target_h * 0.58 - jump_height - (62.0 if is_flying else 0.0)
		draw_arc(Vector2(0, ring_y), r, 0.0, TAU, 30, ring_col, 5.2)
		draw_arc(Vector2(0, ring_y), 16.0, 0.0, TAU, 16, Color(1.0, 0.96, 0.65, 0.95), 3.0)


func _draw_mounted_weapon() -> void:
	match weapon_visual:
		"knuckles":
			draw_circle(Vector2(4, 0), 9.0, Color(0.95, 0.78, 0.22, 0.78))
		"rebar":
			draw_line(Vector2(-4, 6), Vector2(30, -30), Color(0.10, 0.06, 0.10), 11.0, true)
			draw_line(Vector2(-4, 6), Vector2(30, -30), Color(0.62, 0.58, 0.64), 6.0, true)
			draw_line(Vector2(20, -20), Vector2(32, -36), Color(0.95, 0.90, 0.82), 3.5, true)
		"gauntlets":
			draw_circle(Vector2(4, 0), 14.0, Color(1.0, 0.30, 0.14, 0.52))
			draw_circle(Vector2(4, 0), 6.5, Color(1.0, 0.82, 0.25, 0.85))
		"cleaver":
			var pts := PackedVector2Array([
				Vector2(0, 6), Vector2(48, -36),
				Vector2(54, -12), Vector2(14, 14)
			])
			draw_colored_polygon(pts, Color(0.76, 0.74, 0.82))
			var closed := PackedVector2Array(pts)
			closed.append(pts[0])
			draw_polyline(closed, Color(0.08, 0.05, 0.08), 3.5, true)
			draw_line(Vector2(14, -6), Vector2(46, -28), Color(0.98, 0.22, 0.28), 3.2)
