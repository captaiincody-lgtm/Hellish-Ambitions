extends CanvasLayer
## Global mouse-tracking dark-fantasy TooltipManager autoload.
## Bind any Control (stat chip, material, weapon, armor, bomb, currency) via TooltipManager.bind().

var _panel: PanelContainer
var _icon: TextureRect
var _title_lbl: Label
var _cat_lbl: Label
var _body_lbl: Label
var _active_owner: Control = null


func _ready() -> void:
	layer = 100
	_build_ui()
	_panel.visible = false


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.custom_minimum_size = Vector2(260, 0)
	_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(
		Color(0.07, 0.03, 0.07, 0.97), HellTheme.COL_GOLD, 2, 10, 12, 10
	))
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 6)
	_panel.add_child(vb)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)

	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.custom_minimum_size = Vector2(30, 30)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(_icon)

	var title_box := VBoxContainer.new()
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 1)
	head.add_child(title_box)

	_title_lbl = HellTheme.make_label("", 15, HellTheme.COL_GOLD)
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(_title_lbl)

	_cat_lbl = HellTheme.make_label("", 11, HellTheme.COL_TEXT_DIM)
	_cat_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(_cat_lbl)

	var sep := HSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sep)

	_body_lbl = HellTheme.make_label("", 13, HellTheme.COL_TEXT)
	_body_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.custom_minimum_size = Vector2(240, 0)
	vb.add_child(_body_lbl)


func bind(
	ctrl: Control,
	title: String,
	category: String,
	body: String,
	icon_path: String = "",
	accent: Color = HellTheme.COL_GOLD
) -> void:
	if ctrl == null:
		return
	if ctrl.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	ctrl.mouse_entered.connect(func():
		show_tip(ctrl, title, category, body, icon_path, accent)
	)
	ctrl.mouse_exited.connect(func():
		if _active_owner == ctrl:
			hide_tip()
	)
	ctrl.tree_exiting.connect(func():
		if _active_owner == ctrl:
			hide_tip()
	)


func show_tip(
	owner_ctrl: Control,
	title: String,
	category: String,
	body: String,
	icon_path: String = "",
	accent: Color = HellTheme.COL_GOLD
) -> void:
	_active_owner = owner_ctrl
	_title_lbl.text = title
	_title_lbl.add_theme_color_override("font_color", accent)
	_cat_lbl.text = category.to_upper()
	_body_lbl.text = body
	_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(
		Color(0.07, 0.03, 0.07, 0.97), accent, 2, 10, 12, 10
	))
	if icon_path != "" and ResourceLoader.exists(icon_path):
		_icon.texture = load(icon_path)
		_icon.visible = true
	else:
		_icon.visible = false
	_panel.reset_size()
	_panel.visible = true
	_position_at_mouse()


func hide_tip() -> void:
	_active_owner = null
	_panel.visible = false


func _process(_delta: float) -> void:
	if _panel.visible:
		if _active_owner == null or not is_instance_valid(_active_owner) or not _active_owner.is_visible_in_tree():
			hide_tip()
			return
		_position_at_mouse()


func _position_at_mouse() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var mpos := vp.get_mouse_position()
	var vp_size := vp.get_visible_rect().size
	var psize := _panel.size
	var x := mpos.x + 18.0
	var y := mpos.y + 18.0
	if x + psize.x > vp_size.x - 10.0:
		x = maxf(10.0, mpos.x - psize.x - 16.0)
	if y + psize.y > vp_size.y - 10.0:
		y = maxf(10.0, mpos.y - psize.y - 16.0)
	_panel.position = Vector2(x, y)


# ---------------- DOMAIN TOOLTIP HELPERS ----------------

func bind_material(ctrl: Control, mat_id: String) -> void:
	if not GameData.MATERIALS.has(mat_id):
		return
	var m: Dictionary = GameData.MATERIALS[mat_id]
	var tier: int = int(m.get("tier", 1))
	var owned: int = GameState.get_material_count(mat_id)
	var body := "%s\n\nOwned: %d" % [str(m.get("desc", "")), owned]
	bind(ctrl, str(m["name"]), "Tier %d Material" % tier, body, str(m.get("icon", "")), HellTheme.COL_TOXIC)


func bind_currency(ctrl: Control, kind: String) -> void:
	match kind:
		"hc":
			bind(
				ctrl,
				"Hell Credits (HC)",
				"Currency",
				"The universal currency of Hell's layers. Dropped by monsters and awarded on mission clear (up to 3x with SSS grade). Spend HC in Sanctuary Base on buildings, gear, and bombs.",
				HellTheme.ICON_HC,
				HellTheme.COL_GOLD
			)
		"xp":
			bind(
				ctrl,
				"Experience (EXP)",
				"Progression",
				"Earned by defeating enemies and clearing missions. Leveling up grants +3 Stat Points to invest into Strength, Agility, Intelligence, or Vitality.",
				HellTheme.ICON_XP,
				HellTheme.COL_XP_CYAN
			)
		"pts":
			bind(
				ctrl,
				"Unspent Stat Points",
				"Level Up Bonus",
				"You earn +3 Stat Points every time Neil levels up. Click the [+] buttons on STR, AGI, INT, or VIT to customize Neil's build!",
				HellTheme.ICON_STR,
				HellTheme.COL_EMBER
			)
		"base_def":
			bind(
				ctrl,
				"Sanctuary Defense Rating",
				"Base Stat",
				"Combined fortification score of your Layer 2 buildings. Higher Defense reduces raid pressure and powers up Barricades and Watchtowers during raids.",
				HellTheme.ICON_DEF,
				HellTheme.COL_TOXIC
			)
		"raid_threat":
			bind(
				ctrl,
				"Raid Threat Meter",
				"Base Alert",
				"Rises as you clear Layer 2 missions. At 50%+ you can intercept raiders early; at 100% a full Hellish Raid assaults Sanctuary Base!",
				HellTheme.ICON_BOSS,
				HellTheme.COL_CRIMSON_BRIGHT
			)


func bind_stat(ctrl: Control, stat_key: String) -> void:
	match stat_key:
		"str":
			bind(ctrl, "Strength (STR)", "Core Stat", "Increases Neil's raw physical Attack Power (+3 ATK per point), boosting punches, Dash-Punch, Flurry Kick, and Stomp.", HellTheme.ICON_STR, HellTheme.COL_CRIMSON_BRIGHT)
		"agi":
			bind(ctrl, "Agility (AGI)", "Core Stat", "Increases Dodge Chance (+1.5%/pt), Crit Chance (+1.5%/pt), and Crit Multiplier (+3%/pt above base 5 AGI).", HellTheme.ICON_AGI, HellTheme.COL_GOLD)
		"int":
			bind(ctrl, "Intelligence (INT)", "Core Stat", "Increases Magic Attack (+3/pt), Magic Defense (+2/pt), and boosts Hellfire Overdrive, Bombs, Socia Assist, and Heal Flask potency (+5% Magic Mult/pt above 5).", HellTheme.ICON_INT, HellTheme.COL_ARCANE)
		"vit":
			bind(ctrl, "Vitality (VIT)", "Core Stat", "Increases Max HP (+18 HP per point) and adds +1 Physical Defense every 3 points, helping Neil survive bosses and raids.", HellTheme.ICON_VIT, HellTheme.COL_HP_GREEN)
		"max_hp":
			bind(ctrl, "Max HP", "Derived Stat", "Neil's total health pool in combat. Scales with Vitality (+18/pt), Level (+8/lv), Armor, and Sanctuary HQ.", HellTheme.ICON_VIT, HellTheme.COL_HP_GREEN)
		"atk":
			bind(ctrl, "Physical Attack (ATK)", "Derived Stat", "Base damage for punches, Dash-Punch, Flurry Kick, and Stomp. Scales with Strength (+3/pt), Level, and equipped Weapon.", HellTheme.ICON_STR, HellTheme.COL_EMBER)
		"def":
			bind(ctrl, "Physical Defense (DEF)", "Derived Stat", "Flat damage reduction against physical melee hits (Hellrats, Werewolves, Raiders, Brutes). Scales with Armor, Level, and Vitality.", HellTheme.ICON_DEF, HellTheme.COL_TEXT)
		"crit_chance":
			bind(ctrl, "Crit Chance", "Derived Stat", "Probability that an attack lands as a Critical Hit (capped at 75%). Scales with Agility (+1.5%/pt) and equipped Weapon.", HellTheme.ICON_AGI, HellTheme.COL_GOLD)
		"crit_mult":
			bind(ctrl, "Crit Multiplier", "Derived Stat", "Damage multiplier applied whenever Neil lands a Critical Hit (base 150%). Scales with Agility (+3%/pt above 5) and high-tier Weapons.", HellTheme.ICON_STR, HellTheme.COL_EMBER)
		"dodge":
			bind(ctrl, "Dodge Chance", "Derived Stat", "Chance to completely evade an incoming monster attack (capped at 45%). Scales with Agility (+1.5%/pt).", HellTheme.ICON_AGI, HellTheme.COL_XP_CYAN)
		"m_atk":
			bind(ctrl, "Magic Attack (M.ATK)", "Derived Stat", "Empowers Parry Counter damage, Socia Assist, Hellfire Overdrive, and Bomb blasts. Scales with Intelligence (+3/pt) and Level.", HellTheme.ICON_INT, HellTheme.COL_ARCANE)
		"m_def":
			bind(ctrl, "Magic Defense (M.DEF)", "Derived Stat", "Reduces incoming damage from magical and infernal monsters (Hell Gulls, Ash Hounds, Gargoyles, Bosses). Scales with Intelligence (+2/pt).", HellTheme.ICON_INT, HellTheme.COL_ARCANE)
		"magic":
			bind(ctrl, "Magic ATK / Magic DEF", "Derived Stat", "M.ATK powers up Parry Counters and Socia Assist; M.DEF reduces damage from magical/infernal foes (Hell Gulls, Ash Hounds, Gargoyles, Bosses). Scales with Intelligence.", HellTheme.ICON_INT, HellTheme.COL_ARCANE)


func bind_weapon(ctrl: Control, w: Dictionary) -> void:
	var crit_pct := int(round(float(w.get("crit", 0.0)) * 100.0))
	var cm_pct := int(round(float(w.get("crit_mult", 0.0)) * 100.0))
	var stats := "+%d ATK  |  +%d%% Crit Chance  |  +%d%% Crit Mult" % [int(w.get("atk", 0)), crit_pct, cm_pct]
	var body := "%s\n\n%s" % [stats, str(w.get("desc", ""))]
	bind(ctrl, str(w.get("name", "Weapon")), "Weapon", body, HellTheme.ICON_STR, HellTheme.COL_EMBER)


func bind_armor(ctrl: Control, a: Dictionary) -> void:
	var stats := "+%d DEF  |  +%d Max HP" % [int(a.get("def", 0)), int(a.get("hp", 0))]
	var body := "%s\n\n%s" % [stats, str(a.get("desc", ""))]
	bind(ctrl, str(a.get("name", "Armor")), "Armor", body, HellTheme.ICON_DEF, HellTheme.COL_GOLD)


func bind_bomb(ctrl: Control, b: Dictionary) -> void:
	var cnt := GameState.get_bomb_count(str(b.get("id", "")))
	var stats := "%d AoE DMG  |  Radius %d  |  Owned: x%d" % [int(b.get("dmg", 0)), int(b.get("radius", 0)), cnt]
	var body := "%s\n\n%s\nScaled by Krag's Bomb Shed level & Intelligence." % [stats, str(b.get("desc", ""))]
	bind(ctrl, str(b.get("name", "Bomb")), "Combat Bomb [E]", body, "res://assets/art/icons/mat_black_powder.svg", HellTheme.COL_CRIMSON_BRIGHT)

