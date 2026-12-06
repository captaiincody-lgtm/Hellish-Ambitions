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
	"hellrat": "res://assets/art/sprites/hellrat.png",
	"hell_raccoon": "res://assets/art/sprites/hell_raccoon.png",
	"werewolf_scout": "res://assets/art/sprites/werewolf_scout.png",
	"werewolf_brute": "res://assets/art/sprites/werewolf_brute.png",
	"alpha_wolf": "res://assets/art/sprites/alpha_wolf.png",
	"ash_hound": "res://assets/art/sprites/ash_hound.png",
	"gothic_gargoyle": "res://assets/art/sprites/gothic_gargoyle.png",
	"cinder_brute": "res://assets/art/sprites/cinder_brute.png",
	"iron_raider": "res://assets/art/sprites/iron_raider.png",
	"spire_warden": "res://assets/art/sprites/spire_warden.png",
	"npc_vex": "res://assets/art/sprites/npc_vex.svg",
	"npc_bram": "res://assets/art/sprites/npc_bram.svg",
	"npc_mirella": "res://assets/art/sprites/npc_mirella.svg",
	"npc_krag": "res://assets/art/sprites/npc_krag.svg"
}

const HUMANOID_KEYS := ["neil_base", "neil_armored", "socia"]
const NPC_KEYS := ["npc_vex", "npc_bram", "npc_mirella", "npc_krag"]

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
	"spire_warden": 194.0,
	"npc_vex": 134.0,
	"npc_bram": 142.0,
	"npc_mirella": 132.0,
	"npc_krag": 134.0
}


func _ready() -> void:
	if _fx_shader == null and ResourceLoader.exists("res://assets/shaders/character_fx.gdshader"):
		_fx_shader = load("res://assets/shaders/character_fx.gdshader")
	_shader_mat = ShaderMaterial.new()
	if _fx_shader != null:
		_shader_mat.shader = _fx_shader
		if rig_type in ["neil", "socia"]:
			# Brighten Neil & Socia slightly + add crisp warm rim highlight so they POP off dark backgrounds!
			_shader_mat.set_shader_parameter("brightness_boost", 1.22)
			_shader_mat.set_shader_parameter("contrast_boost", 1.07)
			_shader_mat.set_shader_parameter("rim_strength", 0.72)
			_shader_mat.set_shader_parameter("rim_color", Color(1.0, 0.88, 0.72, 1.0))
		else:
			_shader_mat.set_shader_parameter("brightness_boost", 1.08)
			_shader_mat.set_shader_parameter("contrast_boost", 1.04)
			_shader_mat.set_shader_parameter("rim_strength", 0.30)
			_shader_mat.set_shader_parameter("rim_color", Color(1.0, 0.48, 0.32, 1.0))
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
	elif _active_sprite_key in NPC_KEYS:
		_build_npc_skeleton_rig(_active_sprite_key)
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


# ---------------- SPECIES-SPECIFIC ARTICULATED MONSTER SKELETON2D RIGS ----------------

func _build_monster_skeleton_rig(key: String) -> void:
	var tex := _load_tex(SPRITE_PATHS.get(key, SPRITE_PATHS["hellrat"]))
	if tex == null:
		return
	var target_h: float = float(TARGET_HEIGHTS.get(rig_type, 132.0))
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var fit := target_h / maxf(1.0, th)
	var dw := tw * fit
	var dh := th * fit

	if rig_type in ["hell_gull", "gothic_gargoyle"]:
		_build_flying_monster_rig(tex, dw, dh)
	elif rig_type in ["hellrat", "hell_raccoon", "ash_hound"]:
		_build_quadruped_monster_rig(tex, dw, dh)
	elif rig_type in ["cinder_brute", "spire_warden"]:
		_build_juggernaut_monster_rig(tex, dw, dh)
	else:
		_build_biped_monster_rig(tex, dw, dh)


func _build_flying_monster_rig(tex: Texture2D, dw: float, dh: float) -> void:
	# 5-Bone Winged Flyer (Core -> BackWing, FrontWing, Head, Talons) with real deformable wingbeats!
	var y_off := -66.0
	_skeleton = Skeleton2D.new()
	_skeleton.name = "Skeleton2D"
	_rig_root.add_child(_skeleton)

	var core_p := Vector2(0.0, -dh * 0.45 + y_off)
	var bw_tip := Vector2(-dw * 0.42, -dh * 0.86 + y_off)
	var fw_tip := Vector2(dw * 0.24, -dh * 0.88 + y_off)
	var head_p := Vector2(dw * 0.34, -dh * 0.40 + y_off)
	var tal_p := Vector2(dw * 0.08, -dh * 0.08 + y_off)

	var b_core := _make_bone("Core", core_p, 16.0, 0.0)
	_skeleton.add_child(b_core)
	var b_bw := _make_bone("BackWing", Vector2(-dw * 0.08, -dh * 0.08), (bw_tip - core_p).length(), (bw_tip - core_p).angle())
	var b_fw := _make_bone("FrontWing", Vector2(dw * 0.04, -dh * 0.08), (fw_tip - core_p).length(), (fw_tip - core_p).angle())
	var b_head := _make_bone("Head", Vector2(dw * 0.14, 0.0), (head_p - core_p).length() * 0.6, 0.0)
	var b_tal := _make_bone("Talons", Vector2(0.0, dh * 0.14), (tal_p - core_p).length() * 0.65, PI * 0.5)
	for ch in [b_bw, b_fw, b_head, b_tal]:
		b_core.add_child(ch)
	for b in [b_core, b_bw, b_fw, b_head, b_tal]:
		b.set_rest(b.transform)

	var mesh := _make_weighted_mesh("Mesh_Flyer", tex, dw, dh, 8, 8, [
		{"bone": b_core, "a": core_p + Vector2(-dw * 0.12, 0), "b": core_p + Vector2(dw * 0.12, 0)},
		{"bone": b_bw, "a": core_p + Vector2(-dw * 0.08, -dh * 0.08), "b": bw_tip},
		{"bone": b_fw, "a": core_p + Vector2(dw * 0.04, -dh * 0.08), "b": fw_tip},
		{"bone": b_head, "a": core_p + Vector2(dw * 0.14, 0), "b": head_p},
		{"bone": b_tal, "a": core_p + Vector2(0, dh * 0.14), "b": tal_p}
	], y_off)
	_rig_root.add_child(mesh)

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	_rig_root.add_child(_anim_player)
	var lib := AnimationLibrary.new()
	var pc := NodePath("Skeleton2D/Core:position")
	var pcr := NodePath("Skeleton2D/Core:rotation")
	var pbw := NodePath("Skeleton2D/Core/BackWing:rotation")
	var pfw := NodePath("Skeleton2D/Core/FrontWing:rotation")
	var phd := NodePath("Skeleton2D/Core/Head:rotation")
	var ptl := NodePath("Skeleton2D/Core/Talons:rotation")

	# Hover Idle with full beating wings!
	var a_idle := Animation.new()
	a_idle.length = 0.68
	a_idle.loop_mode = Animation.LOOP_LINEAR
	_add_track(a_idle, pc, [[0.0, core_p + Vector2(0, -10)], [0.34, core_p + Vector2(0, 12)], [0.68, core_p + Vector2(0, -10)]])
	_add_track(a_idle, pbw, [[0.0, -0.42], [0.34, 0.48], [0.68, -0.42]])
	_add_track(a_idle, pfw, [[0.0, 0.38], [0.34, -0.44], [0.68, 0.38]])
	_add_track(a_idle, ptl, [[0.0, -0.18], [0.34, 0.22], [0.68, -0.18]])
	lib.add_animation(&"idle", a_idle)

	# Aggressive Flight Swoop Run
	var a_run := Animation.new()
	a_run.length = 0.46
	a_run.loop_mode = Animation.LOOP_LINEAR
	_add_track(a_run, pc, [[0.0, core_p + Vector2(0, -12)], [0.23, core_p + Vector2(0, 10)], [0.46, core_p + Vector2(0, -12)]])
	_add_track(a_run, pcr, [[0.0, 0.14], [0.23, 0.04], [0.46, 0.14]])
	_add_track(a_run, pbw, [[0.0, -0.56], [0.23, 0.56], [0.46, -0.56]])
	_add_track(a_run, pfw, [[0.0, 0.48], [0.23, -0.52], [0.46, 0.48]])
	_add_track(a_run, ptl, [[0.0, -0.25], [0.23, 0.20], [0.46, -0.25]])
	lib.add_animation(&"run", a_run)

	# Steep Aerial Dive-Bomb Attack!
	var a_atk := Animation.new()
	a_atk.length = 0.40
	_add_track(a_atk, pc, [[0.0, core_p + Vector2(-14, -22)], [0.16, core_p + Vector2(46, 56)], [0.40, core_p]])
	_add_track(a_atk, pcr, [[0.0, -0.22], [0.16, 0.36], [0.40, 0.0]])
	_add_track(a_atk, pbw, [[0.0, -0.62], [0.16, 0.52], [0.40, 0.0]])
	_add_track(a_atk, pfw, [[0.0, 0.55], [0.16, -0.45], [0.40, 0.0]])
	_add_track(a_atk, phd, [[0.0, -0.15], [0.16, 0.26], [0.40, 0.0]])
	_add_track(a_atk, ptl, [[0.0, -0.35], [0.16, 0.45], [0.40, 0.0]])
	lib.add_animation(&"attack", a_atk)

	var a_hurt := Animation.new()
	a_hurt.length = 0.22
	_add_track(a_hurt, pc, [[0.0, core_p + Vector2(-16, -8)], [0.22, core_p]])
	_add_track(a_hurt, pcr, [[0.0, -0.28], [0.22, 0.0]])
	lib.add_animation(&"hurt", a_hurt)

	_anim_player.add_animation_library(&"", lib)


func _build_quadruped_monster_rig(tex: Texture2D, dw: float, dh: float) -> void:
	# 6-Bone Quadruped Beast (Pelvis -> Tail, RearLeg, Spine -> Head, FrontPaw)
	_skeleton = Skeleton2D.new()
	_skeleton.name = "Skeleton2D"
	_rig_root.add_child(_skeleton)

	var pelv_p := Vector2(-dw * 0.14, -dh * 0.36)
	var tail_tip := Vector2(-dw * 0.46, -dh * 0.54)
	var rear_foot := Vector2(-dw * 0.24, -dh * 0.04)
	var spine_p := Vector2(dw * 0.12, -dh * 0.44)
	var head_tip := Vector2(dw * 0.44, -dh * 0.46)
	var front_paw := Vector2(dw * 0.28, -dh * 0.06)

	var b_pelv := _make_bone("Pelvis", pelv_p, 16.0, 0.0)
	_skeleton.add_child(b_pelv)
	var b_tail := _make_bone("Tail", Vector2(-dw * 0.08, -dh * 0.04), (tail_tip - pelv_p).length(), (tail_tip - pelv_p).angle())
	var b_rleg := _make_bone("RearLeg", Vector2(-dw * 0.04, dh * 0.06), (rear_foot - pelv_p).length(), (rear_foot - pelv_p).angle())
	var b_spine := _make_bone("Spine", spine_p - pelv_p, (spine_p - pelv_p).length(), (spine_p - pelv_p).angle())
	b_pelv.add_child(b_tail)
	b_pelv.add_child(b_rleg)
	b_pelv.add_child(b_spine)
	var b_head := _make_bone("Head", Vector2(dw * 0.12, -dh * 0.04), (head_tip - spine_p).length() * 0.75, 0.0)
	var b_fpaw := _make_bone("FrontPaw", Vector2(dw * 0.06, dh * 0.08), (front_paw - spine_p).length(), (front_paw - spine_p).angle())
	b_spine.add_child(b_head)
	b_spine.add_child(b_fpaw)

	for b in [b_pelv, b_tail, b_rleg, b_spine, b_head, b_fpaw]:
		b.set_rest(b.transform)

	var mesh := _make_weighted_mesh("Mesh_Quad", tex, dw, dh, 8, 7, [
		{"bone": b_pelv, "a": pelv_p + Vector2(-dw * 0.08, 0), "b": spine_p},
		{"bone": b_tail, "a": pelv_p + Vector2(-dw * 0.10, -dh * 0.04), "b": tail_tip},
		{"bone": b_rleg, "a": pelv_p + Vector2(-dw * 0.04, dh * 0.06), "b": rear_foot},
		{"bone": b_spine, "a": pelv_p, "b": spine_p + Vector2(dw * 0.10, -dh * 0.04)},
		{"bone": b_head, "a": spine_p + Vector2(dw * 0.12, -dh * 0.04), "b": head_tip},
		{"bone": b_fpaw, "a": spine_p + Vector2(dw * 0.06, dh * 0.08), "b": front_paw}
	])
	_rig_root.add_child(mesh)

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	_rig_root.add_child(_anim_player)
	var lib := AnimationLibrary.new()
	var pp := NodePath("Skeleton2D/Pelvis:position")
	var pr := NodePath("Skeleton2D/Pelvis:rotation")
	var pt := NodePath("Skeleton2D/Pelvis/Tail:rotation")
	var prl := NodePath("Skeleton2D/Pelvis/RearLeg:rotation")
	var ps := NodePath("Skeleton2D/Pelvis/Spine:rotation")
	var ph := NodePath("Skeleton2D/Pelvis/Spine/Head:rotation")
	var pfp := NodePath("Skeleton2D/Pelvis/Spine/FrontPaw:rotation")

	# Idle breathing + tail twitch!
	var a_idle := Animation.new()
	a_idle.length = 0.85
	a_idle.loop_mode = Animation.LOOP_LINEAR
	_add_track(a_idle, pp, [[0.0, pelv_p], [0.42, pelv_p + Vector2(0, 4)], [0.85, pelv_p]])
	_add_track(a_idle, pt, [[0.0, -0.22], [0.42, 0.28], [0.85, -0.22]])
	_add_track(a_idle, ph, [[0.0, 0.0], [0.42, 0.08], [0.85, 0.0]])
	lib.add_animation(&"idle", a_idle)

	# Bounding Quadruped Gallop!
	var a_run := Animation.new()
	a_run.length = 0.42
	a_run.loop_mode = Animation.LOOP_LINEAR
	_add_track(a_run, pp, [[0.0, pelv_p + Vector2(0, -12)], [0.21, pelv_p + Vector2(0, 5)], [0.42, pelv_p + Vector2(0, -12)]])
	_add_track(a_run, pr, [[0.0, -0.14], [0.21, 0.16], [0.42, -0.14]])
	_add_track(a_run, ps, [[0.0, 0.20], [0.21, -0.18], [0.42, 0.20]])
	_add_track(a_run, pt, [[0.0, 0.35], [0.21, -0.35], [0.42, 0.35]])
	_add_track(a_run, prl, [[0.0, 0.45], [0.21, -0.45], [0.42, 0.45]])
	_add_track(a_run, pfp, [[0.0, -0.50], [0.21, 0.42], [0.42, -0.50]])
	lib.add_animation(&"run", a_run)

	# Species-Distinct Attack (Raccoon double trash-claw swipe vs Rat/Hound coiled jaw lunge!)
	var a_atk := Animation.new()
	a_atk.length = 0.36
	if rig_type == "hell_raccoon":
		_add_track(a_atk, pp, [[0.0, pelv_p + Vector2(-6, 4)], [0.12, pelv_p + Vector2(18, -14)], [0.24, pelv_p + Vector2(24, -6)], [0.36, pelv_p]])
		_add_track(a_atk, pr, [[0.0, -0.25], [0.12, -0.35], [0.24, 0.15], [0.36, 0.0]])
		_add_track(a_atk, pfp, [[0.0, -0.65], [0.12, 0.55], [0.22, -0.45], [0.28, 0.58], [0.36, 0.0]])
		_add_track(a_atk, pt, [[0.0, 0.40], [0.18, -0.45], [0.36, 0.0]])
	else:
		_add_track(a_atk, pp, [[0.0, pelv_p + Vector2(-14, 8)], [0.14, pelv_p + Vector2(36, -12)], [0.36, pelv_p]])
		_add_track(a_atk, ps, [[0.0, -0.24], [0.14, 0.32], [0.36, 0.0]])
		_add_track(a_atk, ph, [[0.0, -0.22], [0.14, 0.36], [0.36, 0.0]])
		_add_track(a_atk, pfp, [[0.0, -0.40], [0.14, 0.55], [0.36, 0.0]])
		_add_track(a_atk, pt, [[0.0, -0.40], [0.14, 0.50], [0.36, 0.0]])
	lib.add_animation(&"attack", a_atk)

	var a_hurt := Animation.new()
	a_hurt.length = 0.22
	_add_track(a_hurt, pp, [[0.0, pelv_p + Vector2(-14, -4)], [0.22, pelv_p]])
	_add_track(a_hurt, ps, [[0.0, -0.26], [0.22, 0.0]])
	lib.add_animation(&"hurt", a_hurt)
	_anim_player.add_animation_library(&"", lib)


func _build_biped_monster_rig(tex: Texture2D, dw: float, dh: float) -> void:
	# 7-Bone Bipedal Werewolf / Alpha / Raider Rig (Hip -> Tail, BackLeg, FrontLeg, Torso -> Head, ClawArm)
	_skeleton = Skeleton2D.new()
	_skeleton.name = "Skeleton2D"
	_rig_root.add_child(_skeleton)

	var hip_p := Vector2(-dw * 0.04, -dh * 0.36)
	var torso_p := Vector2(dw * 0.04, -dh * 0.68)
	var head_p := Vector2(dw * 0.24, -dh * 0.84)
	var claw_p := Vector2(dw * 0.42, -dh * 0.44)
	var tail_p := Vector2(-dw * 0.40, -dh * 0.44)
	var bleg_p := Vector2(-dw * 0.22, -dh * 0.04)
	var fleg_p := Vector2(dw * 0.20, -dh * 0.04)

	var b_hip := _make_bone("Hip", hip_p, 16.0, -PI * 0.5)
	_skeleton.add_child(b_hip)
	var b_torso := _make_bone("Torso", Vector2.ZERO, (torso_p - hip_p).length(), (torso_p - hip_p).angle())
	var b_tail := _make_bone("Tail", Vector2(-dw * 0.12, 0.0), (tail_p - hip_p).length(), (tail_p - hip_p).angle())
	var b_bleg := _make_bone("BackLeg", Vector2(-dw * 0.08, dh * 0.04), (bleg_p - hip_p).length(), (bleg_p - hip_p).angle())
	var b_fleg := _make_bone("FrontLeg", Vector2(dw * 0.08, dh * 0.04), (fleg_p - hip_p).length(), (fleg_p - hip_p).angle())
	for ch in [b_torso, b_tail, b_bleg, b_fleg]:
		b_hip.add_child(ch)
	var b_head := _make_bone("Head", torso_p - hip_p, (head_p - torso_p).length(), (head_p - torso_p).angle())
	var b_arm := _make_bone("ClawArm", Vector2(dw * 0.12, -dh * 0.20), (claw_p - torso_p).length(), (claw_p - torso_p).angle())
	b_torso.add_child(b_head)
	b_torso.add_child(b_arm)

	for b in [b_hip, b_torso, b_tail, b_bleg, b_fleg, b_head, b_arm]:
		b.set_rest(b.transform)

	var mesh := _make_weighted_mesh("Mesh_Biped", tex, dw, dh, 8, 8, [
		{"bone": b_hip, "a": hip_p, "b": hip_p + Vector2(0, -dh * 0.08)},
		{"bone": b_torso, "a": hip_p, "b": torso_p},
		{"bone": b_head, "a": torso_p, "b": head_p},
		{"bone": b_arm, "a": torso_p + Vector2(dw * 0.08, dh * 0.10), "b": claw_p},
		{"bone": b_tail, "a": hip_p + Vector2(-dw * 0.12, 0), "b": tail_p},
		{"bone": b_bleg, "a": hip_p + Vector2(-dw * 0.08, dh * 0.04), "b": bleg_p},
		{"bone": b_fleg, "a": hip_p + Vector2(dw * 0.08, dh * 0.04), "b": fleg_p}
	])
	_rig_root.add_child(mesh)

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	_rig_root.add_child(_anim_player)
	var lib := AnimationLibrary.new()
	var ph := NodePath("Skeleton2D/Hip:position")
	var pt := NodePath("Skeleton2D/Hip/Torso:rotation")
	var phd := NodePath("Skeleton2D/Hip/Torso/Head:rotation")
	var pa := NodePath("Skeleton2D/Hip/Torso/ClawArm:rotation")
	var ptl := NodePath("Skeleton2D/Hip/Tail:rotation")
	var pbl := NodePath("Skeleton2D/Hip/BackLeg:rotation")
	var pfl := NodePath("Skeleton2D/Hip/FrontLeg:rotation")

	# Predatory Breathing Idle
	var a_idle := Animation.new()
	a_idle.length = 0.9
	a_idle.loop_mode = Animation.LOOP_LINEAR
	_add_track(a_idle, ph, [[0.0, hip_p], [0.45, hip_p + Vector2(0, 5)], [0.9, hip_p]])
	_add_track(a_idle, pt, [[0.0, 0.0], [0.45, 0.08], [0.9, 0.0]])
	_add_track(a_idle, pa, [[0.0, -0.06], [0.45, 0.10], [0.9, -0.06]])
	_add_track(a_idle, ptl, [[0.0, -0.20], [0.45, 0.24], [0.9, -0.20]])
	lib.add_animation(&"idle", a_idle)

	# Predatory Stalking Sprint!
	var a_run := Animation.new()
	a_run.length = 0.50
	a_run.loop_mode = Animation.LOOP_LINEAR
	_add_track(a_run, ph, [[0.0, hip_p + Vector2(0, -8)], [0.13, hip_p + Vector2(0, 5)], [0.25, hip_p + Vector2(0, -8)], [0.38, hip_p + Vector2(0, 5)], [0.50, hip_p + Vector2(0, -8)]])
	_add_track(a_run, pt, [[0.0, 0.18], [0.25, 0.24], [0.50, 0.18]])
	_add_track(a_run, pbl, [[0.0, -0.48], [0.25, 0.48], [0.50, -0.48]])
	_add_track(a_run, pfl, [[0.0, 0.48], [0.25, -0.48], [0.50, 0.48]])
	_add_track(a_run, pa, [[0.0, -0.35], [0.25, 0.35], [0.50, -0.35]])
	_add_track(a_run, ptl, [[0.0, 0.30], [0.25, -0.30], [0.50, 0.30]])
	lib.add_animation(&"run", a_run)

	# Fierce Claw-Rend / Valkra Alpha Lunge!
	var a_atk := Animation.new()
	a_atk.length = 0.38
	_add_track(a_atk, ph, [[0.0, hip_p + Vector2(-12, 6)], [0.14, hip_p + Vector2(36, -6)], [0.38, hip_p]])
	_add_track(a_atk, pt, [[0.0, -0.24], [0.14, 0.32], [0.38, 0.0]])
	_add_track(a_atk, phd, [[0.0, -0.18], [0.14, 0.22], [0.38, 0.0]])
	_add_track(a_atk, pa, [[0.0, -0.82], [0.14, 0.72], [0.38, 0.0]])
	_add_track(a_atk, pfl, [[0.0, -0.25], [0.14, 0.35], [0.38, 0.0]])
	lib.add_animation(&"attack", a_atk)

	var a_hurt := Animation.new()
	a_hurt.length = 0.22
	_add_track(a_hurt, ph, [[0.0, hip_p + Vector2(-14, 2)], [0.22, hip_p]])
	_add_track(a_hurt, pt, [[0.0, -0.26], [0.22, 0.0]])
	lib.add_animation(&"hurt", a_hurt)
	_anim_player.add_animation_library(&"", lib)


func _build_juggernaut_monster_rig(tex: Texture2D, dw: float, dh: float) -> void:
	# 6-Bone Heavy Gothic Juggernaut (Cinder Brute / Spire Warden) with massive overhead weapon swing!
	_skeleton = Skeleton2D.new()
	_skeleton.name = "Skeleton2D"
	_rig_root.add_child(_skeleton)

	var hip_p := Vector2(-dw * 0.02, -dh * 0.34)
	var torso_p := Vector2(dw * 0.02, -dh * 0.70)
	var head_p := Vector2(dw * 0.08, -dh * 0.90)
	var weap_p := Vector2(dw * 0.44, -dh * 0.74)
	var bleg_p := Vector2(-dw * 0.20, -dh * 0.04)
	var fleg_p := Vector2(dw * 0.18, -dh * 0.04)

	var b_hip := _make_bone("Hip", hip_p, 18.0, -PI * 0.5)
	_skeleton.add_child(b_hip)
	var b_torso := _make_bone("Torso", Vector2.ZERO, (torso_p - hip_p).length(), (torso_p - hip_p).angle())
	var b_bleg := _make_bone("BackLeg", Vector2(-dw * 0.10, dh * 0.04), (bleg_p - hip_p).length(), (bleg_p - hip_p).angle())
	var b_fleg := _make_bone("FrontLeg", Vector2(dw * 0.10, dh * 0.04), (fleg_p - hip_p).length(), (fleg_p - hip_p).angle())
	for ch in [b_torso, b_bleg, b_fleg]:
		b_hip.add_child(ch)
	var b_head := _make_bone("Head", torso_p - hip_p, (head_p - torso_p).length(), (head_p - torso_p).angle())
	var b_weap := _make_bone("WeaponArm", Vector2(dw * 0.16, -dh * 0.18), (weap_p - torso_p).length(), (weap_p - torso_p).angle())
	b_torso.add_child(b_head)
	b_torso.add_child(b_weap)

	for b in [b_hip, b_torso, b_bleg, b_fleg, b_head, b_weap]:
		b.set_rest(b.transform)

	var mesh := _make_weighted_mesh("Mesh_Juggernaut", tex, dw, dh, 8, 8, [
		{"bone": b_hip, "a": hip_p, "b": hip_p + Vector2(0, -dh * 0.08)},
		{"bone": b_torso, "a": hip_p, "b": torso_p},
		{"bone": b_head, "a": torso_p, "b": head_p},
		{"bone": b_weap, "a": torso_p + Vector2(dw * 0.16, dh * 0.12), "b": weap_p},
		{"bone": b_bleg, "a": hip_p + Vector2(-dw * 0.10, dh * 0.04), "b": bleg_p},
		{"bone": b_fleg, "a": hip_p + Vector2(dw * 0.10, dh * 0.04), "b": fleg_p}
	])
	_rig_root.add_child(mesh)

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	_rig_root.add_child(_anim_player)
	var lib := AnimationLibrary.new()
	var ph := NodePath("Skeleton2D/Hip:position")
	var pt := NodePath("Skeleton2D/Hip/Torso:rotation")
	var pw := NodePath("Skeleton2D/Hip/Torso/WeaponArm:rotation")
	var pbl := NodePath("Skeleton2D/Hip/BackLeg:rotation")
	var pfl := NodePath("Skeleton2D/Hip/FrontLeg:rotation")

	var a_idle := Animation.new()
	a_idle.length = 1.15
	a_idle.loop_mode = Animation.LOOP_LINEAR
	_add_track(a_idle, ph, [[0.0, hip_p], [0.58, hip_p + Vector2(0, 6)], [1.15, hip_p]])
	_add_track(a_idle, pw, [[0.0, -0.08], [0.58, 0.08], [1.15, -0.08]])
	lib.add_animation(&"idle", a_idle)

	# Heavy Earth-Shaking Stomp Walk
	var a_run := Animation.new()
	a_run.length = 0.72
	a_run.loop_mode = Animation.LOOP_LINEAR
	_add_track(a_run, ph, [[0.0, hip_p + Vector2(0, -6)], [0.18, hip_p + Vector2(0, 7)], [0.36, hip_p + Vector2(0, -6)], [0.54, hip_p + Vector2(0, 7)], [0.72, hip_p + Vector2(0, -6)]])
	_add_track(a_run, pt, [[0.0, 0.12], [0.36, -0.06], [0.72, 0.12]])
	_add_track(a_run, pbl, [[0.0, -0.36], [0.36, 0.36], [0.72, -0.36]])
	_add_track(a_run, pfl, [[0.0, 0.36], [0.36, -0.36], [0.72, 0.36]])
	_add_track(a_run, pw, [[0.0, -0.22], [0.36, 0.22], [0.72, -0.22]])
	lib.add_animation(&"run", a_run)

	# Menacing Overhead Halberd/Club Slam!
	var a_atk := Animation.new()
	a_atk.length = 0.44
	_add_track(a_atk, ph, [[0.0, hip_p + Vector2(-10, -4)], [0.18, hip_p + Vector2(28, 10)], [0.44, hip_p]])
	_add_track(a_atk, pt, [[0.0, -0.26], [0.18, 0.34], [0.44, 0.0]])
	_add_track(a_atk, pw, [[0.0, -0.88], [0.18, 0.92], [0.44, 0.0]])
	lib.add_animation(&"attack", a_atk)

	var a_hurt := Animation.new()
	a_hurt.length = 0.22
	_add_track(a_hurt, ph, [[0.0, hip_p + Vector2(-10, 2)], [0.22, hip_p]])
	_add_track(a_hurt, pt, [[0.0, -0.20], [0.22, 0.0]])
	lib.add_animation(&"hurt", a_hurt)
	_anim_player.add_animation_library(&"", lib)


# ---------------- ANIMATED SANCTUARY NPC SPECIALIST RIGS ----------------

func _build_npc_skeleton_rig(key: String) -> void:
	var tex := _load_tex(SPRITE_PATHS[key])
	if tex == null:
		return
	var target_h: float = float(TARGET_HEIGHTS.get(key, 134.0))
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var fit := target_h / maxf(1.0, th)
	var dw := tw * fit
	var dh := th * fit

	_skeleton = Skeleton2D.new()
	_skeleton.name = "Skeleton2D"
	_rig_root.add_child(_skeleton)

	var hip_p := Vector2(0.0, -dh * 0.34)
	var torso_p := Vector2(0.0, -dh * 0.64)
	var head_p := Vector2(0.0, -dh * 0.90)
	var arm_p := Vector2(dw * 0.40, -dh * 0.54)
	var leg_p := Vector2(0.0, -dh * 0.04)

	var b_hip := _make_bone("Hip", hip_p, 14.0, -PI * 0.5)
	_skeleton.add_child(b_hip)
	var b_torso := _make_bone("Torso", Vector2.ZERO, (torso_p - hip_p).length(), (torso_p - hip_p).angle())
	var b_legs := _make_bone("Legs", Vector2(0, dh * 0.06), (leg_p - hip_p).length(), PI * 0.5)
	b_hip.add_child(b_torso)
	b_hip.add_child(b_legs)
	var b_head := _make_bone("Head", torso_p - hip_p, (head_p - torso_p).length(), -PI * 0.5)
	var b_arm := _make_bone("WorkArm", Vector2(dw * 0.12, -dh * 0.16), (arm_p - torso_p).length(), 0.0)
	b_torso.add_child(b_head)
	b_torso.add_child(b_arm)

	for b in [b_hip, b_torso, b_legs, b_head, b_arm]:
		b.set_rest(b.transform)

	var mesh := _make_weighted_mesh("Mesh_NPC", tex, dw, dh, 7, 8, [
		{"bone": b_legs, "a": hip_p + Vector2(0, dh * 0.06), "b": leg_p},
		{"bone": b_torso, "a": hip_p, "b": torso_p},
		{"bone": b_head, "a": torso_p, "b": head_p},
		{"bone": b_arm, "a": torso_p + Vector2(dw * 0.12, dh * 0.14), "b": arm_p}
	])
	_rig_root.add_child(mesh)

	# Unique Live Work GPUParticles2D per Specialist!
	var gpu := GPUParticles2D.new()
	gpu.position = arm_p + Vector2(10.0, -10.0)
	gpu.amount = 14
	gpu.lifetime = 0.75
	gpu.emitting = true
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	var dt := GradientTexture2D.new()
	dt.gradient = g
	dt.width = 18
	dt.height = 18
	dt.fill = GradientTexture2D.FILL_RADIAL
	dt.fill_from = Vector2(0.5, 0.5)
	dt.fill_to = Vector2(0.5, 0.0)
	gpu.texture = dt
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	gpu.material = cm

	var pm := ParticleProcessMaterial.new()
	if key == "npc_mirella":
		# Rising glowing emerald alchemy bubbles!
		pm.direction = Vector3(0.0, -1.0, 0.0)
		pm.spread = 25.0
		pm.initial_velocity_min = 24.0
		pm.initial_velocity_max = 65.0
		pm.gravity = Vector3(0.0, -35.0, 0.0)
		pm.scale_min = 0.30
		pm.scale_max = 0.65
		pm.color = Color(0.32, 0.96, 0.56, 0.90)
	elif key == "npc_krag":
		# Wild sizzling bomb fuse sparks!
		pm.direction = Vector3(0.4, -1.0, 0.0)
		pm.spread = 85.0
		pm.initial_velocity_min = 55.0
		pm.initial_velocity_max = 135.0
		pm.gravity = Vector3(0.0, 260.0, 0.0)
		pm.scale_min = 0.22
		pm.scale_max = 0.52
		pm.color = Color(1.0, 0.75, 0.18, 0.95)
	else:
		# Vex & Bram — hot orange/gold forge hammer sparks!
		pm.direction = Vector3(0.6, -0.7, 0.0)
		pm.spread = 65.0
		pm.initial_velocity_min = 45.0
		pm.initial_velocity_max = 120.0
		pm.gravity = Vector3(0.0, 240.0, 0.0)
		pm.scale_min = 0.20
		pm.scale_max = 0.48
		pm.color = Color(1.0, 0.48, 0.16, 0.92)
	gpu.process_material = pm
	_rig_root.add_child(gpu)

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	_rig_root.add_child(_anim_player)
	var lib := AnimationLibrary.new()
	var ph := NodePath("Skeleton2D/Hip:position")
	var pt := NodePath("Skeleton2D/Hip/Torso:rotation")
	var phd := NodePath("Skeleton2D/Hip/Torso/Head:rotation")
	var pa := NodePath("Skeleton2D/Hip/Torso/WorkArm:rotation")

	# Looping bespoke idle/work animation per NPC!
	var a_work := Animation.new()
	a_work.loop_mode = Animation.LOOP_LINEAR
	if key in ["npc_vex", "npc_bram"]:
		# Rhythmic forge/wrench hammering!
		a_work.length = 0.85 if key == "npc_vex" else 1.10
		var m := a_work.length * 0.42
		var h2 := a_work.length * 0.62
		_add_track(a_work, ph, [[0.0, hip_p], [m, hip_p + Vector2(0, -4)], [h2, hip_p + Vector2(0, 6)], [a_work.length, hip_p]])
		_add_track(a_work, pt, [[0.0, -0.06], [m, -0.14], [h2, 0.18], [a_work.length, -0.06]])
		_add_track(a_work, pa, [[0.0, -0.25], [m, -0.62], [h2, 0.52], [a_work.length, -0.25]])
	elif key == "npc_mirella":
		# Gentle bubbling flask swirl & curious head tilt!
		a_work.length = 1.4
		_add_track(a_work, ph, [[0.0, hip_p], [0.7, hip_p + Vector2(0, 4)], [1.4, hip_p]])
		_add_track(a_work, phd, [[0.0, -0.08], [0.7, 0.10], [1.4, -0.08]])
		_add_track(a_work, pa, [[0.0, -0.18], [0.35, 0.18], [0.7, -0.18], [1.05, 0.18], [1.4, -0.18]])
	else:
		# Krag excitedly bouncing & tossing his sizzling bomb!
		a_work.length = 0.70
		_add_track(a_work, ph, [[0.0, hip_p], [0.35, hip_p + Vector2(0, -8)], [0.70, hip_p]])
		_add_track(a_work, pt, [[0.0, -0.08], [0.35, 0.10], [0.70, -0.08]])
		_add_track(a_work, phd, [[0.0, 0.08], [0.35, -0.12], [0.70, 0.08]])
		_add_track(a_work, pa, [[0.0, 0.15], [0.35, -0.52], [0.70, 0.15]])
	lib.add_animation(&"idle", a_work)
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
